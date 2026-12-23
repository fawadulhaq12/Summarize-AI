from time import time
from typing import Literal
from uuid import UUID

from fastapi import APIRouter, BackgroundTasks, HTTPException, Request, Response
from pydantic import BaseModel, Field

from app.api.v1.endpoints.study_plans import Owner, active_notification, locate, plan, save_session_progress, revise_future_material
from app.schemas.study_plan import StudyProgress
from app.services import study_web_push as push

router = APIRouter()


class Subscription(BaseModel):
    owner: UUID
    endpoint: str = Field(max_length=1200)
    keys: dict[Literal["auth", "p256dh"], str]
    revision: UUID
    policy_version: Literal[1, 2] = 1


class Removal(BaseModel):
    endpoint: str = Field(max_length=1200)


class Receipt(BaseModel):
    state: Literal["received", "discarded", "failed", "presented", "interacted"]


@router.post("/receipt/{receipt_id}", status_code=204)
def receipt(request: Request, receipt_id: UUID, data: Receipt):
    # The random receipt identifies only this dispatch and grants no access to study content.
    require_local(request)
    push.acknowledge(str(receipt_id), data.state)
    return Response(status_code=204)


class QuizAnswer(BaseModel):
    item: UUID
    answer: Literal[0, 1, 2, 3]


@router.put("/answer/{plan_id}/{session_id}")
def answer(request: Request, plan_id: UUID, session_id: UUID, response: QuizAnswer, tasks: BackgroundTasks):
    require_local(request)
    grant = request.headers.get("X-Study-Progress-Grant", "")
    item_id = str(response.item)
    def load():
        data, session = active_notification(plan_id, session_id, grant)
        item = next((item for item in session["items"] if item["id"] == item_id), None)
        if (session["mode"] != "quiz" or not push.single_choice(session, data) or not item
                or len(item["options"]) != 4 or len(item["correct"]) != 1):
            raise HTTPException(422, "Open the study session to answer this question.")
        return data, session

    saved, session, newly_completed = save_session_progress(
        load, StudyProgress(answers={item_id: [response.answer]}), from_notification=True)
    item = next(item for item in session["items"] if item["id"] == item_id)
    progress = saved["progress"][session["id"]]
    if newly_completed and not saved["config"].get("quiz_session_policy"):
        tasks.add_task(revise_future_material, saved["user_id"], plan_id)
    accepted = progress.get("answers", {}).get(item_id)
    if not accepted:
        raise HTTPException(409, "Open the quiz to review your answers.")
    next_item = next((candidate for candidate in session["items"]
                      if candidate["id"] not in progress["answers"]), None)
    next_question = None
    if next_item and len(next_item["options"]) == 4 and len(next_item["correct"]) == 1:
        next_question = {key: next_item[key] for key in ("id", "question", "options")}
    return {"accepted": accepted[0], "correct": item["correct"][0],
            "explanation": item["explanation"], "completed": progress["completed"],
            "score": progress["score"], "out_of": progress["out_of"], "next": next_question}


def require_local(request):
    if not push.enabled() or request.client is None or request.client.host not in {"127.0.0.1", "::1"}:
        raise HTTPException(404, "Chrome study reminders are unavailable here.")


@router.get("/key")
def key(request: Request, owner: Owner):
    require_local(request)
    return {"key": push.public_key()}


@router.put("/subscription", status_code=204)
def subscribe(request: Request, owner: Owner, subscription: Subscription):
    require_local(request)
    if str(subscription.owner) != owner:
        raise HTTPException(403, "The signed-in account changed. Reopen Settings.")
    data = subscription.model_dump(exclude={"owner", "revision", "policy_version"})
    if not push.valid_subscription(data):
        raise HTTPException(422, "Chrome returned an unsupported push subscription.")
    push.register(owner, data, str(subscription.revision), subscription.policy_version)
    return Response(status_code=204)


@router.delete("/subscription", status_code=204)
def unsubscribe(request: Request, owner: Owner, removal: Removal):
    require_local(request)
    push.remove(owner, removal.endpoint)
    return Response(status_code=204)


@router.post("/subscription/status")
def subscription_status(request: Request, owner: Owner, device: Removal):
    require_local(request)
    return {"registered": push.registered(owner, device.endpoint)}


@router.post("/preview/{plan_id}/{session_id}")
def preview(request: Request, owner: Owner, plan_id: UUID, session_id: UUID):
    require_local(request)
    row = plan(owner, plan_id)
    session = locate(row, session_id)
    if not session["items"]:
        raise HTTPException(409, "This session has no learning content.")
    devices = push.subscriptions(owner)
    if not devices:
        raise HTTPException(409, "Enable Chrome study reminders before testing.")
    bucket = int(time() // 20)
    states = [push.dispatch(sub, f'preview/{owner}/{session["mode"]}/{bucket}',
                            push.preview_material(row, session, sub, test=True)) for sub in devices]
    if "accepted" not in states:
        raise HTTPException(503 if "failed" in states else 429,
                            "Chrome could not accept another test notification yet.")
    return {"dispatch": "accepted"}
