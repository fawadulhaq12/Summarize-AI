import io
import logging
import re
from typing import Optional, Tuple
from urllib.parse import urlparse
from xml.etree import ElementTree
from zipfile import BadZipFile, ZipFile
from bs4 import BeautifulSoup
from fastapi import HTTPException, UploadFile, status
import httpx
from pypdf import PdfReader
from pypdf.errors import FileNotDecryptedError
from pptx import Presentation
import trafilatura

logger = logging.getLogger(__name__)

# Minimum words required for meaningful AI summarization
MIN_WORDS = 30
_MATH_TEXT = "{http://schemas.openxmlformats.org/officeDocument/2006/math}t"


class TextExtractorService:
    """Service to cleanly extract text from PDFs, PowerPoint decks, plain text, and web links."""

    @staticmethod
    def normalize_whitespace(text: str) -> str:
        """Clean excessive blank lines, normalize spacing, and remove broken hyphenations."""
        if not text:
            return ""
        # Fix hyphenation across line breaks: e.g., 'inter-\nmediate' -> 'intermediate'
        text = re.sub(r"(\w+)-\n\s*(\w+)", r"\1\2", text)
        # Normalize line endings to \n
        text = text.replace("\r\n", "\n").replace("\r", "\n")
        # Collapse multiple empty lines into at most two newlines
        text = re.sub(r"\n{3,}", "\n\n", text)
        # Collapse non-newline multiple whitespace
        text = re.sub(r"[ \t]+", " ", text)
        return text.strip()

    @staticmethod
    def count_words(text: str) -> int:
        """Accurately count words in cleaned text."""
        return len(re.findall(r"\b\w+\b", text))

    @classmethod
    def validate_content_length(cls, text: str) -> str:
        """Ensures extracted text meets the minimum content length threshold."""
        cleaned = cls.normalize_whitespace(text)
        word_count = cls.count_words(cleaned)
        if word_count < MIN_WORDS:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Please provide a valid document, link, or text with enough content to summarize (at least {MIN_WORDS} words required, found {word_count}).",
            )
        return cleaned

    @classmethod
    def extract_from_pdf(cls, file_bytes: bytes, filename: str = "document.pdf", *,
                         preserve_pages: bool = False) -> Tuple[str, str]:
        """
        Extract clean text from a PDF file.
        Returns (extracted_text, document_title).
        """
        try:
            reader = PdfReader(io.BytesIO(file_bytes))
            total_pages = len(reader.pages)
        except FileNotDecryptedError:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="This PDF is password-protected. Upload an unlocked copy.",
            ) from None
        except Exception as e:
            logger.warning(f"Error parsing PDF {filename}: {e}")
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Could not read this PDF. Open it and save a new copy before retrying.",
            ) from None

        if total_pages == 0:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="The uploaded PDF contains no pages.",
            )

        extracted_pages = []
        for i, page in enumerate(reader.pages):
            try:
                page_text = page.extract_text() or ""
                # Strip common standalone footer/header page number lines (e.g. "Page 1 of 12" or "1")
                lines = page_text.splitlines()
                cleaned_lines = []
                for line in lines:
                    trimmed = line.strip()
                    if re.match(r"^(page\s+\d+(\s+of\s+\d+)?|\d+)$", trimmed, re.IGNORECASE):
                        continue
                    cleaned_lines.append(line)
                clean_page = "\n".join(cleaned_lines).strip()
                if clean_page:
                    extracted_pages.append((i + 1, clean_page))
            except Exception as page_err:
                logger.warning(f"Error extracting page {i + 1} of PDF {filename}: {page_err}")

        full_text = "\n\n".join(text for _, text in extracted_pages).strip()
        if not full_text:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="No readable text found in this PDF. Please upload a text-based PDF (not an image-only scan).",
            )

        # Title from PDF metadata if available, otherwise filename without extension
        title = filename.rsplit(".", 1)[0]
        try:
            if reader.metadata and reader.metadata.title:
                meta_title = str(reader.metadata.title).strip()
                if len(meta_title) > 2:
                    title = meta_title
        except Exception:
            pass

        clean = cls.validate_content_length(full_text)
        if preserve_pages:
            clean = cls.normalize_whitespace("\n\n".join(f"Page {page}\n{text}" for page, text in extracted_pages))
        return clean, title

    @classmethod
    def _extract_shape_text(cls, shape) -> list[str]:
        """Recursively extract text items from a shape, including text frames, tables, and group shapes."""
        texts = []
        try:
            if shape.has_text_frame:
                for paragraph in shape.text_frame.paragraphs:
                    p_text = paragraph.text.strip()
                    equation = "".join(node.text or "" for node in paragraph._p.iter(_MATH_TEXT))
                    if equation and equation not in p_text:
                        p_text = f"{p_text} {equation}".strip()
                    if p_text:
                        texts.append(p_text)
            elif shape.has_table:
                for row in shape.table.rows:
                    row_cells = [cell.text.strip() for cell in row.cells if cell.text.strip()]
                    if row_cells:
                        texts.append(" | ".join(row_cells))
            elif hasattr(shape, "shapes"):  # Group shapes
                for sub_shape in shape.shapes:
                    texts.extend(cls._extract_shape_text(sub_shape))
        except Exception as shape_err:
            logger.debug(f"Non-fatal error extracting shape text: {shape_err}")
        return texts

    @classmethod
    def extract_from_pptx(cls, file_bytes: bytes, filename: str = "presentation.pptx") -> Tuple[str, str]:
        """
        Extract structured slide content (Title, Bullets, Tables, Speaker Notes) from PowerPoint.
        Guarantees all slides (1 to N) are extracted in full without cutoff.
        Returns (extracted_text, presentation_title).
        """
        try:
            prs = Presentation(io.BytesIO(file_bytes))
        except Exception as e:
            logger.warning(f"Error parsing PPTX {filename}: {e}")
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Could not read this PowerPoint file. Upload an unlocked, readable .pptx copy.",
            ) from None

        slide_texts = []
        doc_title: Optional[str] = None

        for idx, slide in enumerate(prs.slides, start=1):
            slide_title = ""
            slide_body_parts = []
            notes_text = ""

            # Check title placeholder directly first
            try:
                if slide.shapes.title and slide.shapes.title.has_text_frame:
                    t_text = slide.shapes.title.text_frame.text.strip()
                    if t_text:
                        slide_title = t_text
                        if not doc_title:
                            doc_title = slide_title
            except Exception:
                pass

            # Extract from all shapes
            for shape in slide.shapes:
                # Skip title placeholder if already extracted as slide_title
                if shape == getattr(slide.shapes, "title", None) and slide_title:
                    continue

                shape_paragraphs = cls._extract_shape_text(shape)
                for p_text in shape_paragraphs:
                    # Ignore pure page numbers like '1', '2 of 17', etc.
                    if re.match(r"^(slide\s+\d+|\d+(\s*(of|/)\s*\d+)?)$", p_text, re.IGNORECASE):
                        continue
                    # If slide title was not found via placeholder, assign first meaningful line
                    if not slide_title and len(p_text) <= 80:
                        slide_title = p_text
                        if not doc_title:
                            doc_title = slide_title
                    else:
                        slide_body_parts.append(f"• {p_text}")

            # 2. Speaker Notes
            if slide.has_notes_slide and slide.notes_slide.notes_text_frame:
                raw_notes = slide.notes_slide.notes_text_frame.text.strip()
                if raw_notes:
                    notes_text = f"Speaker Notes: {raw_notes}"

            # Assemble clean slide block
            header = f"Slide {idx}: {slide_title}" if slide_title else f"Slide {idx}"
            content_block = [header]
            if slide_body_parts:
                content_block.extend(slide_body_parts)
            if notes_text:
                content_block.append(notes_text)

            slide_texts.append("\n".join(content_block))

        full_text = "\n\n".join(slide_texts).strip()
        if not full_text:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="No readable text or lecture slides found in this PowerPoint presentation.",
            )

        title = doc_title or filename.rsplit(".", 1)[0]
        return cls.validate_content_length(full_text), title

    @classmethod
    def extract_from_docx(cls, file_bytes: bytes, filename: str, *, preserve_structure=False) -> Tuple[str, str]:
        namespace = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"
        try:
            with ZipFile(io.BytesIO(file_bytes)) as document:
                part = document.getinfo("word/document.xml")
                if part.file_size > 50 * 1024 * 1024:
                    raise ValueError("Word document text exceeds the size limit")
                root = ElementTree.fromstring(document.read(part))
        except (BadZipFile, KeyError, ElementTree.ParseError, RuntimeError, ValueError):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Unable to read this Word document. Open it in Word and save a new .docx copy.",
            ) from None

        def text_of(paragraph):
            return "".join(node.text or "" for node in paragraph.iter()
                           if node.tag in {f"{namespace}t", _MATH_TEXT})

        paragraphs = []
        if preserve_structure:
            body = root.find(f".//{namespace}body")
            for node in body if body is not None else root:
                if node.tag == f"{namespace}tbl":
                    for row in node.iter(f"{namespace}tr"):
                        paragraphs.append(" | ".join(
                            " ".join(text_of(p) for p in cell.iter(f"{namespace}p"))
                            for cell in row.findall(f"{namespace}tc")
                        ))
                else:
                    for paragraph in node.iter(f"{namespace}p"):
                        value = text_of(paragraph)
                        style = paragraph.find(f"{namespace}pPr/{namespace}pStyle")
                        if style is not None and style.get(f"{namespace}val", "").startswith("Heading"):
                            value = f"\nHeading: {value}"
                        paragraphs.append(value)
        else:
            paragraphs = [text_of(paragraph) for paragraph in root.iter(f"{namespace}p")]
        return cls.validate_content_length("\n".join(paragraphs)), filename.rsplit(".", 1)[0]

    @classmethod
    def extract_from_txt(cls, file_bytes: bytes, filename: str = "notes.txt") -> Tuple[str, str]:
        """
        Extract clean text from plain text bytes with robust encoding fallback.
        Returns (extracted_text, document_title).
        """
        for enc in ("utf-8", "utf-8-sig", "latin-1", "cp1252"):
            try:
                decoded = file_bytes.decode(enc)
                title = filename.rsplit(".", 1)[0]
                return cls.validate_content_length(decoded), title
            except UnicodeDecodeError:
                continue

        decoded = file_bytes.decode("utf-8", errors="replace")
        title = filename.rsplit(".", 1)[0]
        return cls.validate_content_length(decoded), title

    @classmethod
    def extract_from_raw_text(cls, text: str, default_title: str = "Pasted Study Notes") -> Tuple[str, str]:
        """
        Extract and validate directly pasted text.
        Returns (extracted_text, generated_title).
        """
        if not text or not text.strip():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Provided text is empty. Please paste your study notes or document text.",
            )

        cleaned = cls.validate_content_length(text)

        # Derive a concise, relevant title from first non-empty line
        lines = [line.strip() for line in cleaned.splitlines() if line.strip()]
        title = default_title
        if lines:
            first_line = lines[0]
            # Strip markdown headers if any
            first_line = re.sub(r"^#+\s*", "", first_line)
            if 3 <= len(first_line) <= 60:
                title = first_line
            elif len(first_line) > 60:
                words = first_line.split()
                title = " ".join(words[:6]) + "..."

        return cleaned, title

    @classmethod
    def extract_from_url(cls, url: str) -> Tuple[str, str]:
        """
        Fetch web link and extract main article content using trafilatura and BeautifulSoup fallback.
        Returns (extracted_text, page_title).
        """
        clean_url = url.strip()
        parsed = urlparse(clean_url)
        if not parsed.scheme or parsed.scheme not in ("http", "https") or not parsed.netloc:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Please provide a valid web link starting with http:// or https://",
            )

        headers = {
            "User-Agent": (
                "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
                "AppleWebKit/537.36 (KHTML, like Gecko) "
                "Chrome/124.0.0.0 Safari/537.36"
            ),
            "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
            "Accept-Language": "en-US,en;q=0.9",
        }

        try:
            with httpx.Client(timeout=15.0, follow_redirects=True) as client:
                resp = client.get(clean_url, headers=headers)
                resp.raise_for_status()
                html_text = resp.text
        except httpx.HTTPStatusError as http_err:
            logger.warning(f"HTTP error fetching {clean_url}: {http_err}")
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Could not access web link (HTTP {http_err.response.status_code}). Please check the link permissions or paste the text directly.",
            )
        except Exception as exc:
            logger.warning(f"Network error fetching {clean_url}: {exc}")
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Unable to reach web link: {exc}. Please verify the URL or paste the text directly.",
            )

        # 1. Primary extraction using trafilatura (high-signal article content filter)
        extracted = trafilatura.extract(
            html_text,
            url=clean_url,
            include_comments=False,
            include_tables=True,
            no_fallback=False,
        )

        # 2. Extract page title via BeautifulSoup
        soup = BeautifulSoup(html_text, "html.parser")
        title = ""
        if soup.title and soup.title.string:
            title = soup.title.string.strip()
        elif soup.find("h1"):
            title = soup.find("h1").get_text(strip=True)
        if not title:
            title = parsed.netloc

        # 3. Fallback extraction if trafilatura returned empty/insufficient content
        if not extracted or cls.count_words(extracted) < MIN_WORDS:
            for tag in soup(["script", "style", "nav", "header", "footer", "aside", "form", "svg", "noscript"]):
                tag.decompose()
            # Target main content containers
            main_element = soup.find("main") or soup.find("article") or soup.find(id=re.compile(r"content|main", re.I)) or soup.body
            if main_element:
                extracted = main_element.get_text(separator="\n", strip=True)

        if not extracted or cls.count_words(extracted) < MIN_WORDS:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Unable to extract readable article content from this web link. Please verify the URL or paste the text directly.",
            )

        return cls.validate_content_length(extracted), title

    @classmethod
    def extract_from_upload(cls, file: UploadFile, *, preserve_structure=False) -> Tuple[str, str, str]:
        """
        Unified extractor for uploaded files.
        Returns (extracted_text, document_title, file_extension).
        """
        filename = (file.filename or "uploaded_file").strip()
        lower_name = filename.lower()

        content = file.file.read()
        if not content:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="The uploaded file is empty.",
            )

        if lower_name.endswith(".pdf"):
            text, title = cls.extract_from_pdf(content, filename, preserve_pages=preserve_structure)
            return text, title, "pdf"
        elif lower_name.endswith(".pptx"):
            text, title = cls.extract_from_pptx(content, filename)
            return text, title, "pptx"
        elif lower_name.endswith(".txt") or lower_name.endswith(".md"):
            text, title = cls.extract_from_txt(content, filename)
            return text, title, "txt"
        elif lower_name.endswith(".docx"):
            text, title = cls.extract_from_docx(content, filename, preserve_structure=preserve_structure)
            return text, title, "docx"
        elif lower_name.endswith((".doc", ".ppt")):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Legacy .doc and .ppt files are unsupported. Save the file as .docx or .pptx and retry.",
            )
        else:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Unsupported file format. Use a PDF, DOCX, PPTX, TXT, or Markdown file.",
            )


extractor_service = TextExtractorService()
