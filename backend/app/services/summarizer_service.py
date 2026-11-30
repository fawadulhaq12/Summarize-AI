import json
import logging
import re
from typing import List, Literal, Optional
from fastapi import HTTPException, status
from google import genai
from google.genai import types
from app.core.config import settings
from app.schemas.summary import DefinitionItem, FormulaItem, SummarySchema

logger = logging.getLogger(__name__)

LengthMode = Literal["short", "medium", "lengthy"]
DifficultyMode = Literal["beginner", "intermediate", "advanced"]

SYSTEM_INSTRUCTION = """You are RecallAI, an expert academic study partner and intelligent summarization engine.

YOUR CORE MANDATES:
1. 100% SOURCE-GROUNDED (ZERO HALLUCINATIONS):
   - Every single sentence, fact, definition, and takeaway MUST come strictly from the provided source text.
   - NEVER add outside knowledge, assumptions, hypothetical scenarios, external historical facts, or subjective commentary not found directly in the source.
   - If a topic or detail is absent from the provided text, DO NOT invent or infer it.

2. SIMPLE, PLAIN-ENGLISH LANGUAGE:
   - Write in plain, clear, easy-to-understand English so students and learners can grasp every concept immediately.
   - Rewrite fragmented slide bullets and complex academic clauses into natural, well-crafted, coherent sentences.
   - Keep essential technical terms from the source, but define or explain them simply in context.

3. FULL-DOCUMENT COVERAGE:
   - Synthesize concepts across the ENTIRE provided document (from the opening slide/page, through the middle, to the concluding sections).
   - NEVER stop halfway, truncate early, or drop later slides, case studies, or topics.

4. NO RAW DUMP RULE:
   - NEVER output "Slide 1:", "Slide 2:", "Page 1:", or copy raw slide titles and unedited bullet fragments verbatim.
   - Synthesize ideas into flowing paragraphs and polished key takeaways.
"""

LENGTH_INSTRUCTIONS = {
    "short": (
        "TARGET DEPTH: SHORT (~100 to 160 words total)\n"
        "- Overview: Exactly 1 concise, punchy, crystal-clear paragraph summarizing the main subject and purpose.\n"
        "- Key Points: Exactly 3 to 5 highest-priority bullet points capturing the core essence across the whole document."
    ),
    "medium": (
        "TARGET DEPTH: MEDIUM (~250 to 450 words total)\n"
        "- Overview: 1 to 2 well-structured, coherent paragraphs providing balanced conceptual coverage.\n"
        "- Key Points: 6 to 10 organized, high-yield bullet points covering every major section and mechanism."
    ),
    "lengthy": (
        "TARGET DEPTH: DETAILED / LENGTHY (~600 to 900 words total)\n"
        "- Overview: 3 to 4 detailed paragraphs thoroughly unpacking every section, mechanism, nuance, and conclusion.\n"
        "- Key Points: 10 to 16 comprehensive, in-depth bullet points spanning every topic, case, and formula from start to finish."
    ),
}

DIFFICULTY_INSTRUCTIONS = {
    "beginner": (
        "DIFFICULTY LEVEL: BEGINNER\n"
        "- Use simple, everyday language, clear analogies, and accessible explanations suitable for someone learning the topic for the first time.\n"
        "- Avoid obscure jargon without immediate plain-English explanation."
    ),
    "intermediate": (
        "DIFFICULTY LEVEL: INTERMEDIATE\n"
        "- Use balanced academic and exam-ready clarity, keeping standard technical terms clearly explained in context."
    ),
    "advanced": (
        "DIFFICULTY LEVEL: ADVANCED\n"
        "- Preserve rigorous academic/technical terminology, nuanced mechanisms, and precise depth without oversimplification."
    ),
}

# Candidate models in priority order to guarantee resilience against temporary 503 load spikes and 429 quota limits
DEFAULT_CANDIDATE_MODELS = [
    "gemini-flash-latest",
    "gemini-flash-lite-latest",
    "gemini-3.5-flash-lite",
    "gemini-3.8-flash",
    "gemini-3.1-flash-lite",
    "gemini-2.5-flash",
]


class SummarizerService:
    """Multi-source AI summarization engine using Google Gemini API with Pydantic structured output."""

    def __init__(self, client: Optional[genai.Client] = None):
        self._client = client

    def _get_client(self) -> genai.Client:
        if self._client:
            return self._client
        api_key = (settings.GEMINI_API_KEY or "").strip()
        if not api_key or api_key.startswith("your_") or api_key == "AQ.placeholder":
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="AI summarization service temporarily busy or unavailable. Please try again.",
            )
        try:
            return genai.Client(
                api_key=api_key,
                http_options={"api_version": "v1beta"},
            )
        except Exception as e:
            logger.error(f"Failed to initialize Gemini Client with v1beta: {e}")
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="AI summarization service temporarily busy or unavailable. Please try again.",
            )

    @staticmethod
    def _chunk_text_if_needed(text: str, max_chunk_chars: int = 60000) -> List[str]:
        """
        Splits very large documents (>80,000 characters) on slide or paragraph boundaries.
        Normal lecture decks (5-100 slides) and standard PDFs (<80,000 chars) are kept intact.
        """
        if len(text) <= 80000:
            return [text]

        chunks: List[str] = []
        blocks = re.split(r"(?=\n\n(?:Slide \d+|#|\f))|\n\n", text)
        current_chunk: List[str] = []
        current_len = 0

        for block in blocks:
            b_len = len(block)
            if current_len + b_len > max_chunk_chars and current_chunk:
                chunks.append("\n\n".join(current_chunk))
                current_chunk = [block]
                current_len = b_len
            else:
                current_chunk.append(block)
                current_len += b_len

        if current_chunk:
            chunks.append("\n\n".join(current_chunk))
        return chunks

    def normalize_length_mode(self, length: Optional[str]) -> LengthMode:
        """Normalize varied length aliases (e.g. detailed, long, quick, short) to canonical schema values."""
        clean = str(length or "").strip().lower()
        if clean in ("short", "quick", "brief"):
            return "short"
        elif clean in ("lengthy", "long", "detailed", "in-depth", "comprehensive"):
            return "lengthy"
        return "medium"

    def normalize_difficulty(self, difficulty: Optional[str]) -> DifficultyMode:
        """Normalize difficulty level to beginner, intermediate, or advanced."""
        clean = str(difficulty or "").strip().lower()
        if clean in ("beginner", "easy", "basic"):
            return "beginner"
        elif clean in ("advanced", "hard", "expert"):
            return "advanced"
        return "intermediate"

    def normalize_focus_areas(
        self,
        focus_areas: Optional[List[str]] = None,
        focus: Optional[str] = None,
    ) -> List[str]:
        """Normalize user focus options to canonical keys: key_definitions, formulas_math, exam_high_yield, simple_explanation, step_by_step."""
        valid_keys = {"key_definitions", "formulas_math", "exam_high_yield", "simple_explanation", "step_by_step"}
        result: List[str] = []

        raw_items: List[str] = []
        if focus_areas:
            raw_items.extend(focus_areas)
        if focus:
            # Check if focus is a JSON-encoded array
            try:
                loaded = json.loads(focus)
                if isinstance(loaded, list):
                    raw_items.extend(str(x) for x in loaded)
                else:
                    raw_items.extend(focus.split(","))
            except Exception:
                raw_items.extend(focus.split(","))

        for item in raw_items:
            clean = str(item).strip().lower().replace(" ", "_").replace("-", "_")
            if not clean:
                continue
            if clean in valid_keys and clean not in result:
                result.append(clean)
            elif "definition" in clean and "key_definitions" not in result:
                result.append("key_definitions")
            elif ("formula" in clean or "math" in clean) and "formulas_math" not in result:
                result.append("formulas_math")
            elif ("exam" in clean or "yield" in clean) and "exam_high_yield" not in result:
                result.append("exam_high_yield")
            elif ("simple" in clean or "plain" in clean) and "simple_explanation" not in result:
                result.append("simple_explanation")
            elif "step" in clean and "step_by_step" not in result:
                result.append("step_by_step")

        return result

    @staticmethod
    def enforce_focus_post_filter(result: SummarySchema, focus_areas: List[str]) -> SummarySchema:
        """
        Enforces deterministic filtering: explicitly clears any fields whose focus
        option was NOT selected by the user, regardless of what Gemini generated.
        """
        selected = set(focus_areas)
        if "key_definitions" not in selected:
            result.definitions = []
        if "formulas_math" not in selected:
            result.formulas = []
        if "exam_high_yield" not in selected:
            result.exam_points = []
        if "simple_explanation" not in selected:
            result.simple_explanation = None
        if "step_by_step" not in selected:
            result.step_by_step = []
        result.focus_areas = list(focus_areas)
        return result

    def generate_summary(
        self,
        text: str,
        title_hint: Optional[str] = None,
        length: Optional[str] = "medium",
        difficulty: Optional[str] = "intermediate",
        summary_type: Optional[str] = None,
        focus_areas: Optional[List[str]] = None,
        focus: Optional[str] = None,
    ) -> SummarySchema:
        """
        Generates a strictly source-grounded, simple-language structured summary using Gemini.
        Raises an explicit HTTP 502/503 exception if the AI service fails rather than returning raw text.
        """
        normalized_length = self.normalize_length_mode(length)
        normalized_difficulty = self.normalize_difficulty(difficulty)
        normalized_focus_areas = self.normalize_focus_areas(focus_areas=focus_areas, focus=focus)

        length_guide = LENGTH_INSTRUCTIONS[normalized_length]
        difficulty_guide = DIFFICULTY_INSTRUCTIONS[normalized_difficulty]

        # Explicit instructions for Focus & Concepts Extraction
        if normalized_focus_areas:
            focus_parts = [
                "USER-SELECTED FOCUS AREAS (STRICT MANDATE: Generate content ONLY for these selected focus fields):",
                f"Selected Focus Keys: {', '.join(normalized_focus_areas)}",
            ]
            if "key_definitions" in normalized_focus_areas:
                focus_parts.append("- 'definitions': Extract key terms and their plain-English explanations directly from the source.")
            else:
                focus_parts.append("- 'definitions': DO NOT extract. Leave strictly as an empty list [].")

            if "formulas_math" in normalized_focus_areas:
                focus_parts.append("- 'formulas': Extract critical equations/formulas with clear parameter explanations directly from the source.")
            else:
                focus_parts.append("- 'formulas': DO NOT extract. Leave strictly as an empty list [].")

            if "exam_high_yield" in normalized_focus_areas:
                focus_parts.append("- 'exam_points': Extract critical high-yield exam takeaways, memory anchors, and likely test questions.")
            else:
                focus_parts.append("- 'exam_points': DO NOT extract. Leave strictly as an empty list [].")

            if "simple_explanation" in normalized_focus_areas:
                focus_parts.append("- 'simple_explanation': Provide a plain-English, analogy-rich intuitive explanation for conceptual clarity.")
            else:
                focus_parts.append("- 'simple_explanation': DO NOT generate. Set strictly to null.")

            if "step_by_step" in normalized_focus_areas:
                focus_parts.append("- 'step_by_step': Provide a numbered sequential workflow or cause-and-effect mechanism breakdown.")
            else:
                focus_parts.append("- 'step_by_step': DO NOT extract. Leave strictly as an empty list [].")

            focus_guide = "\n".join(focus_parts)
        else:
            focus_guide = (
                "FOCUS AREAS: NONE SELECTED.\n"
                "STRICT MANDATE: The user selected zero focus areas. Populate ONLY the core summary fields ('title', 'overview', 'key_points').\n"
                "Leave 'definitions' as [], 'formulas' as [], 'exam_points' as [], 'simple_explanation' as null, and 'step_by_step' as []."
            )

        prompt_parts = [
            f"SOURCE DOCUMENT / LECTURE TITLE: {title_hint or 'Study Material'}",
            length_guide,
            difficulty_guide,
            focus_guide,
        ]

        # For normal lecture decks (5-100 slides) and standard PDFs (<80,000 chars), process full document directly.
        # Only partition if document exceeds ~80,000 characters.
        source_text = text
        if len(text) > 80000:
            chunks = self._chunk_text_if_needed(text)
            if len(chunks) > 1:
                logger.info(f"Document exceeds 80,000 characters ({len(text)} chars); applying structured section condensation across {len(chunks)} chunks.")
                condensed_sections = []
                for idx, chunk in enumerate(chunks, 1):
                    condensed_sections.append(f"--- Section {idx} ---\n{chunk}")
                source_text = "\n\n".join(condensed_sections)

        prompt_parts.append(
            f"SOURCE TEXT TO SUMMARIZE (FULL COVERAGE REQUIRED - SYNTHESIZE ALL SLIDES/SECTIONS):\n\"\"\"\n{source_text}\n\"\"\"\n\n"
            "Generate a strictly source-grounded summary adhering strictly to the JSON schema."
        )

        prompt = "\n\n".join(prompt_parts)

        client = self._get_client()

        # Build candidate model priority list starting with the configured model
        candidate_models: List[str] = []
        if settings.GEMINI_MODEL and settings.GEMINI_MODEL.strip():
            candidate_models.append(settings.GEMINI_MODEL.strip())
        for m in DEFAULT_CANDIDATE_MODELS:
            if m not in candidate_models:
                candidate_models.append(m)

        last_error: Optional[Exception] = None

        for model_name in candidate_models:
            try:
                logger.info(f"Invoking Gemini model '{model_name}' (length_mode: {normalized_length}, difficulty: {normalized_difficulty}, focus: {normalized_focus_areas})...")
                response = client.models.generate_content(
                    model=model_name,
                    contents=prompt,
                    config=types.GenerateContentConfig(
                        system_instruction=SYSTEM_INSTRUCTION,
                        response_mime_type="application/json",
                        response_schema=SummarySchema,
                        temperature=0.2,
                    ),
                )

                parsed_result: Optional[SummarySchema] = None
                if hasattr(response, "parsed") and response.parsed:
                    if isinstance(response.parsed, SummarySchema):
                        parsed_result = response.parsed
                    elif isinstance(response.parsed, dict):
                        parsed_result = SummarySchema.model_validate(response.parsed)

                if parsed_result is None and response.text and response.text.strip():
                    parsed_result = SummarySchema.model_validate_json(response.text)

                if parsed_result is not None:
                    # Deterministic post-filter: strictly clear any unselected focus fields
                    return self.enforce_focus_post_filter(parsed_result, normalized_focus_areas)

                raise ValueError(f"Model '{model_name}' returned an empty response.")
            except HTTPException:
                raise
            except Exception as exc:
                last_error = exc
                err_str = str(exc)
                logger.warning(f"Gemini model '{model_name}' failed: {err_str}")
                # If model is unavailable (503), rate-limited/quota-exhausted (429), deprecated/not found (404), or busy, try next candidate model
                if (
                    "503" in err_str
                    or "429" in err_str
                    or "404" in err_str
                    or "UNAVAILABLE" in err_str
                    or "RESOURCE_EXHAUSTED" in err_str
                    or "NOT_FOUND" in err_str
                    or "busy" in err_str.lower()
                    or "overloaded" in err_str.lower()
                    or "timeout" in err_str.lower()
                ):
                    continue
                # For bad requests or auth errors, break to raise immediately
                break

        # If all candidates fail, raise explicit HTTP error rather than returning corrupt/raw text
        err_msg = str(last_error or "Unknown error")
        logger.error(f"All Gemini summarization attempts failed: {err_msg}")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="AI summarization service temporarily busy or unavailable. Please try again.",
        )


summarizer_service = SummarizerService()
