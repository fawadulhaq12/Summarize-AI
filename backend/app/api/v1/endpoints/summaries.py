import json
import logging
from typing import Any, Dict, List, Optional
from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile, status
from app.core.security import get_current_user
from app.schemas.summary import SummaryResponse
from app.services.extractor_service import extractor_service
from app.services.summarizer_service import summarizer_service
from app.services.summary_service import summary_storage_service

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post("/generate", response_model=SummaryResponse)
def generate_summary(
    file: Optional[UploadFile] = File(None),
    url: Optional[str] = Form(None),
    raw_text: Optional[str] = Form(None),
    source_summary_id: Optional[str] = Form(None),
    source_document_id: Optional[str] = Form(None),
    length: Optional[str] = Form(None),
    difficulty: Optional[str] = Form("intermediate"),
    summary_type: Optional[str] = Form(None),
    focus_areas: Optional[str] = Form(None),
    focus: Optional[str] = Form(None),
    current_user: Dict[str, Any] = Depends(get_current_user),
):
    """
    Extract text from uploaded PDF/PPTX/TXT, web URL, or pasted text,
    and generate a strictly source-grounded, simple-language AI summary using Gemini.
    """
    user_id = str(current_user.get("id") or current_user.get("sub") or "")
    if not user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authenticated user ID not found in session.",
        )

    # 1. Determine requested length mode (fallback to user's saved profile preference)
    if length and length.strip():
        chosen_length = summarizer_service.normalize_length_mode(length)
    else:
        saved_pref = summary_storage_service.get_user_summary_length_preference(user_id)
        chosen_length = summarizer_service.normalize_length_mode(saved_pref)

    # 2. Extract clean content based on provided input
    extracted_text = ""
    title_hint = "Study Material"
    source_type = "document"
    file_path = None
    source_url = None
    existing_document_id = None
    document_kind = None

    inputs = [file is not None, bool(url and url.strip()), bool(raw_text and raw_text.strip()),
              bool(source_summary_id), bool(source_document_id)]
    if sum(inputs) > 1:
        raise HTTPException(400, "Choose exactly one document, link, or text source.")

    if file and file.filename:
        if file.size is not None and file.size > 50 * 1024 * 1024:
            raise HTTPException(413, "The document exceeds the 50 MB upload limit.")
        source_type = "document"
        extracted_text, title_hint, ext = extractor_service.extract_from_upload(file, preserve_structure=True)
        document_kind = ext
        file_path = file.filename
    elif url and url.strip():
        source_type = "url"
        source_url = url.strip()
        extracted_text, title_hint = extractor_service.extract_from_url(source_url)
    elif raw_text and raw_text.strip():
        source_type = "pasted_text"
        extracted_text, title_hint = extractor_service.extract_from_raw_text(raw_text)
    elif source_summary_id:
        original = summary_storage_service.get_summary_by_id(user_id, source_summary_id)
        original_text = (
            summary_storage_service.get_document_text(user_id, original.document_id, require_complete=True)
            if original and original.document_id
            else None
        )
        if not original_text:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="The original material is unavailable. Reopen it in the summarizer to regenerate.",
            )
        extracted_text = extractor_service.validate_content_length(original_text)
        title_hint = original.title
        source_type = original.source_type
        existing_document_id = original.document_id
    elif source_document_id:
        document = summary_storage_service.get_complete_document(user_id, source_document_id)
        original_text = document["extracted_text"] if document else None
        if not original_text:
            raise HTTPException(404, "The original document is unavailable.")
        extracted_text = extractor_service.validate_content_length(original_text)
        title_hint = document["title"]
        document_kind = document.get("type")
        source_type = document.get("source_type") or "document"
        existing_document_id = source_document_id
    else:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Please provide an uploaded document (.pdf, .docx, .pptx, .txt), a web link, or pasted study text.",
        )

    # Parse focus_areas if provided as JSON or comma-separated
    parsed_focus: Optional[List[str]] = None
    if focus_areas and focus_areas.strip():
        try:
            loaded = json.loads(focus_areas)
            if isinstance(loaded, list):
                parsed_focus = [str(x) for x in loaded]
        except Exception:
            parsed_focus = [x.strip() for x in focus_areas.split(",") if x.strip()]

    # 3. Generate structured grounded summary via Gemini engine
    summary_data = summarizer_service.generate_summary(
        text=extracted_text,
        title_hint=title_hint,
        length=chosen_length,
        difficulty=difficulty,
        summary_type=summary_type,
        focus_areas=parsed_focus,
        focus=focus,
    )
    if not summary_data.overview.strip():
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="The AI returned an empty summary. Please try again.",
        )

    # 4. Save document and summary into database and return response
    saved_summary = summary_storage_service.save_document_and_summary(
        user_id=user_id,
        title=summary_data.title or title_hint,
        source_type=source_type,
        length_mode=chosen_length,
        difficulty=summarizer_service.normalize_difficulty(difficulty),
        extracted_text=extracted_text,
        summary_data=summary_data,
        file_path=file_path,
        source_url=source_url,
        existing_document_id=existing_document_id,
        document_kind=document_kind,
        summary_type=summary_type or "detailedSummary",
    )

    return saved_summary


@router.get("", response_model=List[SummaryResponse])
def get_summaries(
    current_user: Dict[str, Any] = Depends(get_current_user),
):
    """Fetch all saved summaries for the authenticated user, newest first."""
    user_id = str(current_user.get("id") or current_user.get("sub") or "")
    if not user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User ID not found in session.",
        )

    return summary_storage_service.get_user_summaries(user_id)


@router.get("/{summary_id}", response_model=SummaryResponse)
def get_summary_by_id(
    summary_id: str,
    current_user: Dict[str, Any] = Depends(get_current_user),
):
    """Retrieve a single summary by ID."""
    user_id = str(current_user.get("id") or current_user.get("sub") or "")
    summary = summary_storage_service.get_summary_by_id(user_id, summary_id)
    if not summary:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Summary not found.",
        )
    return summary


@router.delete("/{summary_id}")
def delete_summary(
    summary_id: str,
    current_user: Dict[str, Any] = Depends(get_current_user),
):
    """Delete a summary by ID."""
    user_id = str(current_user.get("id") or current_user.get("sub") or "")
    deleted = summary_storage_service.delete_summary(user_id, summary_id)
    if not deleted:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Summary not found.",
        )
    return {"message": "Summary deleted successfully.", "id": summary_id}


@router.post("/{summary_id}/toggle-save")
def toggle_save_summary(
    summary_id: str,
    current_user: Dict[str, Any] = Depends(get_current_user),
):
    """Toggle is_saved status for a summary."""
    user_id = str(current_user.get("id") or current_user.get("sub") or "")
    updated = summary_storage_service.toggle_saved(user_id, summary_id)
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Summary not found.",
        )
    return {"id": updated.id, "is_saved": updated.is_saved}
