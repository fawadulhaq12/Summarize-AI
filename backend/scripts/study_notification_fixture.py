"""Create and remove isolated, hand-authored study notification test plans."""
import argparse
from datetime import datetime, timedelta, timezone
from io import BytesIO
import json
from pathlib import Path
from secrets import token_urlsafe
import sys
from uuid import UUID, uuid4
from zoneinfo import ZoneInfo

from fastapi import UploadFile
import httpx
from pptx import Presentation

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.api.v1.endpoints.study_plans import create_plan, prepare_source, row
from app.core.config import settings
from app.schemas.study_plan import CreateStudyPlan
from app.services.study_material import build_sessions, schedule
from app.services.study_web_push import enabled

LECTURE = (
    ("Current", "Definition: Electric current is the rate at which electric charge flows through a conductor.",
     "It is measured in amperes, and an ammeter is installed in series with the conductor.",
     "What does electric current measure?", "The rate of electric charge flow",
     ["Electric charge stored over time", "Energy transferred per unit charge", "Resistance along the conductor"]),
    ("Circuits", "In series the current is the same through each component, whereas parallel branches share the same voltage.",
     "Household circuits use parallel branches so one appliance can operate independently of another.",
     "What differs between series and parallel circuits?", "Series components share current, while parallel branches share voltage",
     ["Series components share voltage equally", "All parallel branches carry identical current", "Both arrangements force equal current through every component"]),
    ("Resistance", "Formula: V = I × R relates voltage in volts, current in amperes, and resistance in ohms.",
     "For a fixed resistance, doubling the current doubles the voltage across that resistor.",
     "Which equation gives the voltage across an ohmic resistor?", "V = I × R",
     ["V = I ÷ R", "V = R ÷ I", "V = I + R"]),
)
MODES = ("quiz", "flashcards", "summary", "keyPoints")


def lecture():
    presentation = Presentation()
    for index, (heading, essential, supporting, *_) in enumerate(LECTURE):
        slide = presentation.slides.add_slide(presentation.slide_layouts[1])
        slide.shapes.title.text = f"Fixture — {heading}" if index == 0 else heading
        slide.placeholders[1].text = f"{essential}\n{supporting}"
    data = BytesIO()
    presentation.save(data)
    data.seek(0)
    return data


def authored_bank(mode, sections):
    result = []
    for index, (section, (_, essential, supporting, question, answer, distractors)) in enumerate(
        zip(sections, LECTURE, strict=True)
    ):
        common = {"evidence": essential.split(": ", 1)[-1], "reference": section["label"]}
        material = {
            "quiz": [{"question": question, "options": [*distractors[:2], answer, distractors[2]],
                      "correct": [2], "difficulty": "Medium", "explanation": essential}],
            "flashcards": [{"front": question, "back": essential},
                           {"front": "Give a practical detail about " + section["label"].split(" · ")[0].split(": ")[-1],
                            "back": supporting}],
            "summary": [{"title": question.rstrip("?"),
                         "paragraphs": [essential + " " + supporting] if index == 1 else [essential]}],
            "keyPoints": [{"point": essential}],
        }[mode]
        for item in material:
            if common["evidence"] not in section["text"]:
                raise RuntimeError("Fixture item is not supported by the extracted lecture.")
        result.append({"mode": mode, "items": [{**common, **item} for item in material]})
    return result


def create_fixture_plans(owner, timezone_name="UTC"):
    """Save the source-checked circuit lesson and four scheduled fixture plans."""
    if not enabled():
        raise RuntimeError('Notification fixtures require the local development backend.')
    uploaded = prepare_source(owner, UploadFile(lecture(), filename="Fixture — Electric circuits.pptx"),
                              raw_text=None, document_id=None, summary_id=None)
    source = row("study_sources", owner, uploaded["id"])
    now = datetime.now(timezone.utc)
    first = (now.replace(second=0, microsecond=0) + timedelta(minutes=8)).astimezone(ZoneInfo(timezone_name))
    if first.hour == 23 and first.minute > 52:
        first = (first + timedelta(days=1)).replace(hour=0, minute=1)
    minute = first.hour * 60 + first.minute
    plans = {}
    for mode in MODES:
        config = CreateStudyPlan(id=uuid4(), source_id=source["id"], timezone=timezone_name, content_type=mode,
                                 weekdays=[first.isoweekday()], start_date=first.date(), end_date=first.date(),
                                 window_start=minute, window_end=minute + 6, interval=2, frequency=3,
                                 reminders=True, topics=[s["id"] for s in source["sections"]],
                                 quiz_count=1, flashcard_count=2, key_point_count=1, summary_length="Short")
        slots = schedule(config, now, require_confirmation=True)
        bank = authored_bank(mode, source["sections"])
        # The normal allocator and coverage validator review authored, extractively checked material.
        sessions = build_sessions(config.id, config, source["sections"], slots, previous_sessions=bank)
        saved = create_plan(config, owner, stage=lambda *_, **__: None, checkpoint=sessions)
        plans[mode] = {"plan": saved["id"], "sessions": [
            {"id": s["id"], "at": s["at"], "units": [item.get("learning_units", []) for item in s["items"]]}
            for s in saved["sessions"]]}
    return {"word_count": uploaded["word_count"], "plans": plans}


def main():
    if not enabled():
        raise SystemExit("Notification fixtures require the local development backend.")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--remove", type=UUID)
    parser.add_argument("--source-only", action="store_true", help="Create a disposable upload-test account")
    args = parser.parse_args()
    base = settings.SUPABASE_URL.rstrip("/") + "/auth/v1/admin/users"
    key = settings.SUPABASE_SERVICE_ROLE_KEY
    with httpx.Client(timeout=18, headers={"apikey": key, "Authorization": f"Bearer {key}"}) as client:
        if args.remove:
            endpoint = f"{base}/{args.remove}"
            user = client.get(endpoint)
            user.raise_for_status()
            if user.json().get("app_metadata", {}).get("study_fixture") != "electric-circuits-v1":
                raise SystemExit("Only the dedicated notification fixture account can be removed.")
            client.delete(endpoint).raise_for_status()
            print("Removed isolated notification fixture account.")
            return
        email = f"study-notification-fixture-{uuid4().hex}@example.com"
        password = token_urlsafe(24) + "Aa1!"
        created = client.post(base, json={"email": email, "password": password, "email_confirm": True,
                                          "app_metadata": {"study_fixture": "electric-circuits-v1"}})
        created.raise_for_status()
        owner = created.json()["id"]
        try:
            if args.source_only:
                print(json.dumps({"id": owner, "email": email, "password": password}))
                return
            result = create_fixture_plans(owner)
            print(json.dumps({"id": owner, "email": email, "password": password, **result}))
        except BaseException:
            client.delete(f"{base}/{owner}").raise_for_status()
            raise


if __name__ == "__main__":
    main()
