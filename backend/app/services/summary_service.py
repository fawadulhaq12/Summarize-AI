from datetime import datetime, timezone
import json
import logging
from typing import Any, Dict, List, Optional
import uuid
from app.core.supabase_client import get_supabase_admin_client, is_supabase_configured
from app.schemas.summary import DefinitionItem, FormulaItem, SummaryResponse, SummarySchema

logger = logging.getLogger(__name__)

# In-memory storage cache for summaries (guarantees fast responsiveness and dev/test persistence)
_mock_summaries: Dict[str, Dict[str, Any]] = {}
_mock_documents: Dict[str, Dict[str, Any]] = {}


class SummaryStorageService:
    """Handles persistence of documents and summaries in Supabase with resilient in-memory fallback."""

    @classmethod
    def get_user_summary_length_preference(cls, user_id: str) -> str:
        """Fetch user's saved summary_length preference from public.profiles or default to 'medium'."""
        if not is_supabase_configured():
            return "medium"
        try:
            admin_client = get_supabase_admin_client()
            resp = admin_client.table("profiles").select("summary_length").eq("id", user_id).execute()
            if resp.data and len(resp.data) > 0:
                pref = resp.data[0].get("summary_length")
                if pref in ("short", "medium", "lengthy"):
                    return pref
        except Exception as e:
            logger.debug(f"Could not load summary_length preference for {user_id}: {e}")
        return "medium"

    @classmethod
    def save_document_and_summary(
        cls,
        user_id: str,
        title: str,
        source_type: str,
        length_mode: str,
        difficulty: str,
        extracted_text: str,
        summary_data: SummarySchema,
        file_path: Optional[str] = None,
        source_url: Optional[str] = None,
    ) -> SummaryResponse:
        """Saves extracted document and generated summary into database/storage."""
        doc_id = str(uuid.uuid4())
        summary_id = str(uuid.uuid4())
        now = datetime.now(timezone.utc)
        word_count = len(extracted_text.split())

        definitions_dicts = [d.model_dump() for d in summary_data.definitions]
        formulas_dicts = [f.model_dump() for f in summary_data.formulas]

        # 1. In-memory record
        doc_record = {
            "id": doc_id,
            "user_id": user_id,
            "title": title,
            "source_type": source_type,
            "file_path": file_path,
            "source_url": source_url,
            "word_count": word_count,
            "created_at": now.isoformat(),
        }
        _mock_documents[doc_id] = doc_record

        summary_record = {
            "id": summary_id,
            "document_id": doc_id,
            "user_id": user_id,
            "title": summary_data.title or title,
            "source_type": source_type,
            "length_mode": length_mode,
            "difficulty": difficulty,
            "overview": summary_data.overview,
            "key_points": summary_data.key_points,
            "definitions": definitions_dicts,
            "formulas": formulas_dicts,
            "exam_points": summary_data.exam_points,
            "simple_explanation": summary_data.simple_explanation,
            "step_by_step": summary_data.step_by_step,
            "focus_areas": summary_data.focus_areas,
            "word_count": len(summary_data.overview.split()),
            "is_saved": False,
            "created_at": now,
        }
        _mock_summaries[summary_id] = summary_record

        # 2. Remote Supabase persistence
        if is_supabase_configured():
            try:
                admin_client = get_supabase_admin_client()
                # Insert document
                try:
                    admin_client.table("documents").insert({
                        "id": doc_id,
                        "user_id": user_id,
                        "title": title,
                        "type": source_type,
                        "size_bytes": len(extracted_text.encode("utf-8")),
                        "status": "ready",
                        "extracted_text": extracted_text[:100000],  # cap to avoid oversized payloads
                        "created_at": now.isoformat(),
                    }).execute()
                except Exception as doc_err:
                    logger.debug(f"Document Supabase insert error: {doc_err}")

                # Insert summary
                try:
                    admin_client.table("summaries").insert({
                        "id": summary_id,
                        "document_id": doc_id,
                        "user_id": user_id,
                        "title": summary_data.title or title,
                        "source_type": source_type,
                        "length_mode": length_mode,
                        "overview": summary_data.overview,
                        "key_points": summary_data.key_points,
                        "definitions": definitions_dicts,
                        "word_count": len(summary_data.overview.split()),
                        "is_saved": False,
                        "created_at": now.isoformat(),
                    }).execute()
                except Exception as sum_err:
                    logger.debug(f"Summary Supabase insert error: {sum_err}")
            except Exception as exc:
                logger.debug(f"Remote Supabase persistence error: {exc}")

        return SummaryResponse(
            id=summary_id,
            document_id=doc_id,
            title=summary_data.title or title,
            source_type=source_type,
            length_mode=length_mode,
            difficulty=difficulty,
            overview=summary_data.overview,
            key_points=summary_data.key_points,
            definitions=summary_data.definitions,
            formulas=summary_data.formulas,
            exam_points=summary_data.exam_points,
            simple_explanation=summary_data.simple_explanation,
            step_by_step=summary_data.step_by_step,
            focus_areas=summary_data.focus_areas,
            word_count=len(summary_data.overview.split()),
            created_at=now,
            is_saved=False,
        )

    @classmethod
    def get_user_summaries(cls, user_id: str) -> List[SummaryResponse]:
        """Fetch all saved summaries for the current user ordered by creation date desc."""
        results: List[SummaryResponse] = []

        # Try Supabase first
        if is_supabase_configured():
            try:
                admin_client = get_supabase_admin_client()
                resp = admin_client.table("summaries").select("*").eq("user_id", user_id).order("created_at", desc=True).execute()
                if resp.data and len(resp.data) > 0:
                    for row in resp.data:
                        defs = [
                            DefinitionItem.model_validate(d) if isinstance(d, dict) else DefinitionItem(term=str(d), definition="")
                            for d in (row.get("definitions") or [])
                        ]
                        results.append(
                            SummaryResponse(
                                id=row["id"],
                                document_id=row.get("document_id"),
                                title=row.get("title") or "Study Summary",
                                source_type=row.get("source_type") or "document",
                                length_mode=row.get("length_mode") or "medium",
                                difficulty=row.get("difficulty") or "intermediate",
                                overview=row.get("overview") or "",
                                key_points=row.get("key_points") or [],
                                definitions=defs,
                                formulas=[],
                                exam_points=[],
                                simple_explanation=None,
                                step_by_step=[],
                                focus_areas=[],
                                word_count=row.get("word_count") or 0,
                                created_at=datetime.fromisoformat(row["created_at"]) if isinstance(row["created_at"], str) else row["created_at"],
                                is_saved=bool(row.get("is_saved", False)),
                            )
                        )
                    return results
            except Exception as e:
                logger.debug(f"Error reading summaries from Supabase for {user_id}: {e}")

        # Fallback to in-memory store
        for item in _mock_summaries.values():
            if item.get("user_id") == user_id:
                defs = [
                    DefinitionItem.model_validate(d) if isinstance(d, dict) else DefinitionItem(term=str(d), definition="")
                    for d in (item.get("definitions") or [])
                ]
                formulas = [
                    FormulaItem.model_validate(f) if isinstance(f, dict) else FormulaItem(formula=str(f), explanation="")
                    for f in (item.get("formulas") or [])
                ]
                results.append(
                    SummaryResponse(
                        id=item["id"],
                        document_id=item.get("document_id"),
                        title=item.get("title") or "Study Summary",
                        source_type=item.get("source_type") or "document",
                        length_mode=item.get("length_mode") or "medium",
                        difficulty=item.get("difficulty") or "intermediate",
                        overview=item.get("overview") or "",
                        key_points=item.get("key_points") or [],
                        definitions=defs,
                        formulas=formulas,
                        exam_points=item.get("exam_points") or [],
                        simple_explanation=item.get("simple_explanation"),
                        step_by_step=item.get("step_by_step") or [],
                        focus_areas=item.get("focus_areas") or [],
                        word_count=item.get("word_count") or 0,
                        created_at=item["created_at"],
                        is_saved=bool(item.get("is_saved", False)),
                    )
                )

        results.sort(key=lambda s: s.created_at, reverse=True)
        return results

    @classmethod
    def get_summary_by_id(cls, user_id: str, summary_id: str) -> Optional[SummaryResponse]:
        """Retrieve a single summary by ID."""
        summaries = cls.get_user_summaries(user_id)
        for s in summaries:
            if s.id == summary_id or s.document_id == summary_id:
                return s
        return None

    @classmethod
    def toggle_saved(cls, user_id: str, summary_id: str) -> Optional[SummaryResponse]:
        """Toggles the is_saved status of a summary."""
        # 1. Update in-memory
        if summary_id in _mock_summaries:
            current = _mock_summaries[summary_id].get("is_saved", False)
            _mock_summaries[summary_id]["is_saved"] = not current

        # 2. Update remote
        if is_supabase_configured():
            try:
                admin_client = get_supabase_admin_client()
                resp = admin_client.table("summaries").select("is_saved").eq("id", summary_id).execute()
                if resp.data and len(resp.data) > 0:
                    current = resp.data[0].get("is_saved", False)
                    admin_client.table("summaries").update({"is_saved": not current}).eq("id", summary_id).execute()
            except Exception as e:
                logger.debug(f"Error toggling saved state in Supabase: {e}")

        return cls.get_summary_by_id(user_id, summary_id)

    @classmethod
    def delete_summary(cls, user_id: str, summary_id: str) -> bool:
        """Deletes a summary by ID."""
        deleted = False
        if summary_id in _mock_summaries:
            del _mock_summaries[summary_id]
            deleted = True

        if is_supabase_configured():
            try:
                admin_client = get_supabase_admin_client()
                admin_client.table("summaries").delete().eq("id", summary_id).execute()
                deleted = True
            except Exception as e:
                logger.debug(f"Error deleting summary from Supabase: {e}")

        return deleted


summary_storage_service = SummaryStorageService()
