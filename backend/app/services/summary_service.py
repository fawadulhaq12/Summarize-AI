from datetime import datetime, timezone
import json
import logging
from typing import Any, Dict, List, Optional
import uuid
from app.core.supabase_client import get_supabase_admin_client, is_supabase_configured
from app.core.config import settings
from fastapi import HTTPException
from app.schemas.summary import DefinitionItem, FormulaItem, SummaryResponse, SummarySchema

logger = logging.getLogger(__name__)

# In-memory storage cache for summaries (guarantees fast responsiveness and dev/test persistence)
_mock_summaries: Dict[str, Dict[str, Any]] = {}
_mock_documents: Dict[str, Dict[str, Any]] = {}


class SummaryStorageService:
    """Durable Supabase storage; isolated in-memory storage is reserved for tests."""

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
        existing_document_id: Optional[str] = None,
        document_kind: Optional[str] = None,
        summary_type: str = "detailedSummary",
    ) -> SummaryResponse:
        """Saves extracted document and generated summary into database/storage."""
        doc_id = existing_document_id or str(uuid.uuid4())
        summary_id = str(uuid.uuid4())
        now = datetime.now(timezone.utc)
        word_count = len(extracted_text.split())
        original_title = (file_path.replace("\\", "/").rsplit("/", 1)[-1] if file_path else title)

        definitions_dicts = [d.model_dump() for d in summary_data.definitions]
        formulas_dicts = [f.model_dump() for f in summary_data.formulas]

        # 1. In-memory record
        doc_record = {
            "id": doc_id,
            "user_id": user_id,
            "title": original_title,
            "source_type": source_type,
            "file_path": file_path,
            "source_url": source_url,
            "extracted_text": extracted_text,
            "word_count": word_count,
            "created_at": now.isoformat(),
        }

        summary_record = {
            "id": summary_id,
            "document_id": doc_id,
            "user_id": user_id,
            "title": summary_data.title or title,
            "source_type": source_type,
            "length_mode": length_mode,
            "difficulty": difficulty,
            "summary_type": summary_type,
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

        # 2. Remote Supabase persistence
        if is_supabase_configured():
            try:
                admin_client = get_supabase_admin_client()
                # Insert document
                try:
                    if not existing_document_id:
                        admin_client.table("documents").insert({
                        "id": doc_id,
                        "user_id": user_id,
                        "title": original_title,
                        "type": document_kind or source_type,
                        "source_type": source_type,
                        "word_count": word_count,
                        "size_bytes": len(extracted_text.encode("utf-8")),
                        "status": "ready",
                        "extracted_text": extracted_text,
                        "created_at": now.isoformat(),
                        }).execute()
                except Exception as doc_err:
                    logger.warning("Document persistence failed (%s)", type(doc_err).__name__)
                    raise

                # Insert summary
                full_summary_payload = {
                    "id": summary_id,
                    "document_id": doc_id,
                    "user_id": user_id,
                    "title": summary_data.title or title,
                    "source_type": source_type,
                    "length_mode": length_mode,
                    "difficulty": difficulty,
                    "summary_type": summary_type,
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
                    "created_at": now.isoformat(),
                }
                try:
                    admin_client.table("summaries").insert(full_summary_payload).execute()
                except Exception:
                    # The document was created for this operation only. If the summary insert
                    # reached the server but its response failed, keep the associated source.
                    try:
                        saved = admin_client.table("summaries").select("id").eq("id", summary_id).eq("user_id", user_id).execute()
                        if not saved.data:
                            if not existing_document_id:
                                admin_client.table("documents").delete().eq("id", doc_id).eq("user_id", user_id).execute()
                            raise HTTPException(503, "The summary could not be saved. Please retry.")
                    except Exception:
                        raise
            except Exception as exc:
                logger.warning("Summary storage unavailable (%s)", type(exc).__name__)
                raise HTTPException(503, "The summary could not be saved. Please retry.") from None
        elif settings.canonical_env == "test":
            if not existing_document_id:
                _mock_documents[doc_id] = doc_record
            _mock_summaries[summary_id] = summary_record
        else:
            raise HTTPException(503, "Summary storage is unavailable. Please retry.")

        return SummaryResponse(
            id=summary_id,
            document_id=doc_id,
            title=summary_data.title or title,
            source_type=source_type,
            length_mode=length_mode,
            difficulty=difficulty,
            summary_type=summary_type,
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
                        sum_id = row["id"]
                        cached_item = _mock_summaries.get(sum_id, {})

                        defs_raw = row.get("definitions") or cached_item.get("definitions") or []
                        defs = [
                            DefinitionItem.model_validate(d) if isinstance(d, dict) else DefinitionItem(term=str(d), definition="")
                            for d in defs_raw
                        ]

                        forms_raw = row.get("formulas") or cached_item.get("formulas") or []
                        forms = [
                            FormulaItem.model_validate(f) if isinstance(f, dict) else FormulaItem(formula=str(f), explanation="")
                            for f in forms_raw
                        ]

                        exam_raw = row.get("exam_points") or cached_item.get("exam_points") or []
                        exam_points = [str(x) for x in exam_raw]

                        simple_exp = row.get("simple_explanation") or cached_item.get("simple_explanation")

                        step_raw = row.get("step_by_step") or cached_item.get("step_by_step") or []
                        step_by_step = [str(x) for x in step_raw]

                        focus_raw = row.get("focus_areas") or cached_item.get("focus_areas") or []
                        focus_areas = [str(x) for x in focus_raw]

                        diff = row.get("difficulty") or cached_item.get("difficulty") or "intermediate"

                        results.append(
                            SummaryResponse(
                                id=sum_id,
                                document_id=row.get("document_id"),
                                title=row.get("title") or "Study Summary",
                                source_type=row.get("source_type") or "document",
                                length_mode=row.get("length_mode") or "medium",
                                difficulty=diff,
                                summary_type=row.get("summary_type") or "detailedSummary",
                                overview=row.get("overview") or "",
                                key_points=row.get("key_points") or [],
                                definitions=defs,
                                formulas=forms,
                                exam_points=exam_points,
                                simple_explanation=simple_exp,
                                step_by_step=step_by_step,
                                focus_areas=focus_areas,
                                word_count=row.get("word_count") or 0,
                                created_at=datetime.fromisoformat(row["created_at"]) if isinstance(row["created_at"], str) else row["created_at"],
                                is_saved=bool(row.get("is_saved", False)),
                            )
                        )
            except Exception as e:
                logger.warning("Summary retrieval failed (%s)", type(e).__name__)
                raise HTTPException(503, "Your summaries could not be loaded. Please retry.") from None
            return results

        if settings.canonical_env != "test":
            raise HTTPException(503, "Summary storage is unavailable. Please retry.")

        # Include successful generations that could not be persisted remotely.
        remote_ids = {summary.id for summary in results}
        for item in _mock_summaries.values():
            if item.get("user_id") == user_id and item["id"] not in remote_ids:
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
                        summary_type=item.get("summary_type") or "detailedSummary",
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

    @staticmethod
    def get_complete_document(user_id: str, document_id: str) -> Optional[dict]:
        if settings.canonical_env == "test" and not is_supabase_configured():
            row = _mock_documents.get(document_id)
            if row and row.get("user_id") == user_id:
                return row if row.get("extracted_text") else None
            return None
        try:
            if not is_supabase_configured():
                raise RuntimeError("Storage is unavailable")
            result = (get_supabase_admin_client().table("documents")
                      .select("id,title,type,source_type,extracted_text,size_bytes")
                      .eq("id", document_id).eq("user_id", user_id).limit(1).execute())
            row = result.data[0] if result.data else None
            text = row.get("extracted_text") if row else None
            return row if text and row.get("size_bytes", 0) <= len(text.encode("utf-8")) else None
        except Exception:
            raise HTTPException(503, "The original document could not be loaded. Please retry.") from None

    @staticmethod
    def get_document_text(user_id: str, document_id: str, *, require_complete: bool = False) -> Optional[str]:
        cached = _mock_documents.get(document_id)
        if settings.canonical_env == "test" and cached and cached.get("user_id") == user_id:
            return cached.get("extracted_text")
        if is_supabase_configured():
            try:
                response = (
                    get_supabase_admin_client().table("documents")
                    .select("extracted_text,size_bytes")
                    .eq("id", document_id)
                    .eq("user_id", user_id)
                    .execute()
                )
                if response.data:
                    row = response.data[0]
                    text = row.get("extracted_text")
                    if require_complete and text and row.get("size_bytes", 0) > len(text.encode("utf-8")):
                        return None
                    return text
            except Exception:
                logger.warning("Unable to read original summary material from Supabase")
                raise HTTPException(503, "The original document could not be loaded. Please retry.") from None
        return None

    @classmethod
    def toggle_saved(cls, user_id: str, summary_id: str) -> Optional[SummaryResponse]:
        """Toggles the is_saved status of a summary and persists the updated state."""
        resolved_id: Optional[str] = None
        new_saved_state: Optional[bool] = None

        # 1. Update remote Supabase if configured
        if is_supabase_configured():
            try:
                admin_client = get_supabase_admin_client()
                resp = (
                    admin_client.table("summaries")
                    .select("id, is_saved")
                    .eq("id", summary_id)
                    .eq("user_id", user_id)
                    .execute()
                )
                if not resp.data:
                    resp = (
                        admin_client.table("summaries")
                        .select("id, is_saved")
                        .eq("document_id", summary_id)
                        .eq("user_id", user_id)
                        .execute()
                    )
                if resp.data and len(resp.data) > 0:
                    resolved_id = str(resp.data[0]["id"])
                    current = bool(resp.data[0].get("is_saved", False))
                    new_saved_state = not current
                    admin_client.table("summaries").update(
                        {"is_saved": new_saved_state}
                    ).eq("id", resolved_id).eq("user_id", user_id).execute()
            except Exception as e:
                logger.warning("Summary saved status update failed (%s)", type(e).__name__)
                raise HTTPException(503, "The saved status could not be updated. Please retry.") from None
            return cls.get_summary_by_id(user_id, resolved_id) if resolved_id else None

        if settings.canonical_env != "test":
            raise HTTPException(503, "Summary storage is unavailable. Please retry.")

        # 2. Update in-memory cache so fallback & remote stay synchronized
        for key, item in _mock_summaries.items():
            if item.get("user_id") != user_id:
                continue
            if key == summary_id or item.get("document_id") == summary_id or (resolved_id and key == resolved_id):
                if new_saved_state is None:
                    new_saved_state = not bool(item.get("is_saved", False))
                item["is_saved"] = new_saved_state
                resolved_id = resolved_id or key
                break

        if resolved_id is None:
            return None

        return cls.get_summary_by_id(user_id, resolved_id)

    @classmethod
    def delete_summary(cls, user_id: str, summary_id: str) -> bool:
        """Deletes a summary by ID."""
        if is_supabase_configured():
            try:
                admin_client = get_supabase_admin_client()
                result = admin_client.table("summaries").delete().eq("id", summary_id).eq("user_id", user_id).execute()
                return bool(result.data)
            except Exception as e:
                logger.warning("Summary deletion failed (%s)", type(e).__name__)
                raise HTTPException(503, "The summary could not be deleted. Please retry.") from None
        if settings.canonical_env != "test":
            raise HTTPException(503, "Summary storage is unavailable. Please retry.")
        cached = _mock_summaries.get(summary_id)
        if cached and cached.get("user_id") == user_id:
            del _mock_summaries[summary_id]
            return True
        return False


summary_storage_service = SummaryStorageService()
