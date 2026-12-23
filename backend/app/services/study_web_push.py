"""Durable Chrome subscriptions and dispatch receipts for the FastAPI host."""
import base64
import json
import logging
from hashlib import sha256
from uuid import uuid4
from datetime import datetime, timedelta, timezone
from time import time
from urllib.parse import urlsplit

from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import ec
from pywebpush import WebPushException, webpush
from requests import Session

from app.core.config import settings
from app.services.study_creation_jobs import connection
from app.services.study_coverage import tokens
from app.services.study_material import schedule_zone

logger = logging.getLogger("uvicorn.error.study_push")


def enabled():
    return settings.STUDY_WEB_PUSH_ENABLED and settings.canonical_env.lower() in {"dev", "development", "local"}


def tables(db):
    ensure_inbox_flags(db)
    db.execute("CREATE TABLE IF NOT EXISTS study_push_key (id INTEGER PRIMARY KEY, pem BLOB NOT NULL)")
    db.execute("""CREATE TABLE IF NOT EXISTS study_push_subscriptions (
        endpoint TEXT PRIMARY KEY, owner TEXT NOT NULL, subscription TEXT NOT NULL,
        registered REAL NOT NULL, revision TEXT NOT NULL)""")
    db.execute("""CREATE TABLE IF NOT EXISTS study_push_protocol (
        endpoint TEXT PRIMARY KEY, revision TEXT NOT NULL, version INTEGER NOT NULL)""")
    db.execute("""CREATE TABLE IF NOT EXISTS study_push_delivery (
        endpoint TEXT NOT NULL, slot TEXT NOT NULL, state TEXT NOT NULL, updated REAL NOT NULL,
        PRIMARY KEY (endpoint, slot))""")
    db.execute("""CREATE TABLE IF NOT EXISTS study_push_receipts (
        id TEXT PRIMARY KEY, mode TEXT NOT NULL, state TEXT NOT NULL, created REAL NOT NULL,
        presented REAL, interacted REAL)""")
    db.execute("""CREATE TABLE IF NOT EXISTS task_push_receipts (
        receipt_id TEXT PRIMARY KEY, owner TEXT NOT NULL, task_id TEXT NOT NULL, due_ms INTEGER NOT NULL)""")
    db.execute("CREATE INDEX IF NOT EXISTS task_push_receipts_owner ON task_push_receipts(owner, due_ms)")
    db.execute("""CREATE TABLE IF NOT EXISTS native_task_receipts (
        owner TEXT NOT NULL, id TEXT NOT NULL, task_id TEXT NOT NULL,
        received_at TEXT NOT NULL, read INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY(owner,id))""")


def ensure_inbox_flags(db):
    db.execute("""CREATE TABLE IF NOT EXISTS inbox_flags (
        owner TEXT NOT NULL, id TEXT NOT NULL, read INTEGER, hidden INTEGER,
        PRIMARY KEY (owner, id))""")


def acknowledge(receipt, state):
    with connection() as db:
        tables(db)
        if state == "interacted":
            now = time()
            task = db.execute("""SELECT owner,task_id,due_ms FROM task_push_receipts
                JOIN study_push_receipts ON receipt_id=id WHERE receipt_id=? AND interacted IS NULL""", (receipt,)).fetchone()
            changed = db.execute("""UPDATE study_push_receipts
                SET interacted=COALESCE(interacted, ?), presented=COALESCE(presented, ?)
                WHERE id=? AND (presented IS NOT NULL OR mode='task')
            """, (now, now, receipt)).rowcount
            if task and changed:
                mark_task_receipt_read(db, task["owner"], f"task:{task['task_id']}:{task['due_ms']}")
            return changed
        return db.execute("""UPDATE study_push_receipts SET state=?,
            presented=CASE WHEN ?='presented' THEN ? ELSE presented END
            WHERE id=? AND presented IS NULL""", (state, state, time(), receipt)).rowcount


def task_reminder_history(owner):
    with connection() as db:
        tables(db)
        web = [
            {"id": f"task:{row['task_id']}:{row['due_ms']}", "task_id": row["task_id"],
             "received_at": datetime.fromtimestamp(row["presented"], timezone.utc).isoformat(),
             "read": row["interacted"] is not None}
            for row in db.execute("""
                SELECT task_id, due_ms, MAX(interacted) AS interacted, MAX(presented) AS presented
                FROM task_push_receipts
                JOIN study_push_receipts ON receipt_id=id
                WHERE owner=? AND presented IS NOT NULL
                GROUP BY task_id, due_ms
            """, (owner,))
        ]
        combined = {item["id"]: item for item in web}
        for row in db.execute("SELECT id,task_id,received_at,read FROM native_task_receipts WHERE owner=?", (owner,)):
            item = dict(row)
            previous = combined.get(item["id"])
            item["read"] = bool(item["read"] or (previous and previous["read"]))
            if previous and previous["received_at"] > item["received_at"]:
                item["received_at"] = previous["received_at"]
            combined[item["id"]] = item
        return list(combined.values())


def save_native_task_receipts(owner, receipts):
    with connection() as db:
        tables(db)
        for item in receipts:
            previous = db.execute("SELECT read FROM native_task_receipts WHERE owner=? AND id=?", (owner, item.id)).fetchone()
            if item.read and (previous is None or not previous["read"]):
                mark_task_receipt_read(db, owner, item.id)
        db.executemany("""INSERT INTO native_task_receipts(owner,id,task_id,received_at,read) VALUES (?,?,?,?,?)
            ON CONFLICT(owner,id) DO UPDATE SET read=MAX(read,excluded.read)""",
            [(owner, item.id, str(item.task_id), item.received_at.astimezone(timezone.utc).isoformat(), item.read) for item in receipts])


def mark_task_receipt_read(db, owner, key):
    db.execute("""INSERT INTO inbox_flags(owner,id,read) VALUES (?,?,1)
        ON CONFLICT(owner,id) DO UPDATE SET read=1""", (owner, key))


def key():
    with connection() as db:
        tables(db)
        row = db.execute("SELECT pem FROM study_push_key WHERE id=1").fetchone()
        if row is None:
            pem = ec.generate_private_key(ec.SECP256R1()).private_bytes(
                serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                serialization.NoEncryption(),
            )
            db.execute("INSERT OR IGNORE INTO study_push_key VALUES (1, ?)", (pem,))
            row = db.execute("SELECT pem FROM study_push_key WHERE id=1").fetchone()
        return serialization.load_pem_private_key(row["pem"], password=None)


def encoded(value):
    return base64.urlsafe_b64encode(value).decode().rstrip("=")


def public_key():
    return encoded(key().public_key().public_bytes(
        serialization.Encoding.X962, serialization.PublicFormat.UncompressedPoint,
    ))


def valid_subscription(subscription):
    try:
        endpoint = urlsplit(subscription["endpoint"])
        return (endpoint.scheme == "https" and endpoint.netloc == "fcm.googleapis.com"
                and endpoint.path.startswith("/fcm/send/") and not endpoint.query and not endpoint.fragment
                and len(base64.urlsafe_b64decode(subscription["keys"]["p256dh"] + "==")) == 65
                and len(base64.urlsafe_b64decode(subscription["keys"]["auth"] + "==")) == 16)
    except (ValueError, KeyError, TypeError):
        return False


def register(owner, subscription, revision, policy_version=2):
    with connection() as db:
        tables(db)
        db.execute("""INSERT INTO study_push_subscriptions VALUES (?, ?, ?, ?, ?)
            ON CONFLICT(endpoint) DO UPDATE SET owner=excluded.owner, subscription=excluded.subscription,
            registered=CASE WHEN owner=excluded.owner THEN registered ELSE excluded.registered END,
            revision=excluded.revision""",
                   (subscription["endpoint"], owner, json.dumps(subscription), time(), revision))
        db.execute("INSERT OR REPLACE INTO study_push_protocol VALUES (?, ?, ?)",
                   (subscription["endpoint"], revision, policy_version))


def remove(owner, endpoint):
    with connection() as db:
        tables(db)
        db.execute("DELETE FROM study_push_protocol WHERE endpoint IN (SELECT endpoint FROM study_push_subscriptions WHERE endpoint=? AND owner=?)", (endpoint, owner))
        db.execute("DELETE FROM study_push_subscriptions WHERE endpoint=? AND owner=?", (endpoint, owner))


def registered(owner, endpoint):
    with connection() as db:
        tables(db)
        return db.execute("SELECT 1 FROM study_push_subscriptions s JOIN study_push_protocol p ON s.endpoint=p.endpoint AND s.revision=p.revision WHERE s.owner=? AND s.endpoint=? AND p.version>=2",
                          (owner, endpoint)).fetchone() is not None


class PushSession(Session):
    def post(self, url, **kwargs):
        return super().post(url, **{**kwargs, "allow_redirects": False})


def dispatch(sub, slot, payload):
    with connection() as db:
        tables(db)
        active = db.execute("SELECT owner, revision FROM study_push_subscriptions WHERE endpoint=?",
                            (sub["endpoint"],)).fetchone()
        if active is None or tuple(active) != (sub["owner"], sub["revision"]):
            return "cancelled"
        inserted = db.execute("INSERT OR IGNORE INTO study_push_delivery VALUES (?, ?, 'attempted', ?)",
                              (sub["endpoint"], slot, time())).rowcount
        retry = not inserted and db.execute(
            "UPDATE study_push_delivery SET state='attempted', updated=? "
            "WHERE endpoint=? AND slot=? AND state='retry' AND updated<=?",
            (time(), sub["endpoint"], slot, time())).rowcount
        if not inserted and not retry:
            return "duplicate"
        receipt = str(uuid4())
        if payload.get("mode"):
            db.execute("INSERT INTO study_push_receipts (id, mode, state, created) VALUES (?, ?, 'sent-to-provider', ?)",
                       (receipt, payload["mode"], time()))
            if payload["mode"] == "task":
                due_ms = round(datetime.fromisoformat(payload["at"]).timestamp() * 1000)
                db.execute("INSERT INTO task_push_receipts VALUES (?, ?, ?, ?)",
                           (receipt, sub["owner"], payload["task"], due_ms))
            payload = {**payload, "receipt": receipt}
    state = "failed"
    next_attempt = None
    try:
        wire = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
        if len(wire.encode()) > 3900:
            state = "payload-too-large"
            return state
        ttl = 90
        if payload.get("deliverUntil"):
            remaining = datetime.fromisoformat(payload["deliverUntil"]).timestamp() - time()
            if remaining < 1:
                state = "expired"
                return state
            ttl = min(ttl, int(remaining))
        private_key = encoded(key().private_numbers().private_value.to_bytes(32, "big"))
        with PushSession() as session:
            response = webpush(json.loads(sub["subscription"]),
                               data=wire,
                               vapid_private_key=private_key,
                               vapid_claims={"sub": "https://localhost"},
                               headers={"Urgency": "high", "Topic": encoded(sha256(slot.encode()).digest()[:24])},
                               ttl=ttl, timeout=8, requests_session=session)
        if 200 <= response.status_code < 300:
            state = "accepted"
    except WebPushException as error:
        code = getattr(error.response, "status_code", None)
        if code in {404, 410}:
            remove(sub["owner"], sub["endpoint"])
        if code in {429, 503} and not retry and payload.get("deliverUntil"):
            hint = error.response.headers.get("Retry-After", "")
            delay = max(5, int(hint)) if hint.isascii() and hint.isdecimal() and len(hint) < 7 else 10
            next_attempt = time() + delay
            if next_attempt < datetime.fromisoformat(payload["deliverUntil"]).timestamp():
                state = "retry"
        logger.warning("study_web_push failed status=%s", code)
    except Exception as error:
        logger.warning("study_web_push failed type=%s", type(error).__name__)
    finally:
        with connection() as db:
            db.execute("UPDATE study_push_delivery SET state=?, updated=? WHERE endpoint=? AND slot=?",
                       (state, next_attempt if state == "retry" else time(), sub["endpoint"], slot))
            db.execute("UPDATE study_push_receipts SET state=? WHERE id=? AND state='sent-to-provider'",
                       (state, receipt))
    return state


def subscriptions(owner=None, *, current_policy=False):
    with connection() as db:
        tables(db)
        db.execute("DELETE FROM study_push_delivery WHERE updated<?", (time() - 86400 * 7,))
        db.execute("DELETE FROM study_push_receipts WHERE created<?", (time() - 86400 * 7,))
        if current_policy:
            return db.execute("SELECT s.* FROM study_push_subscriptions s JOIN study_push_protocol p ON s.endpoint=p.endpoint AND s.revision=p.revision WHERE p.version>=2").fetchall()
        if owner:
            return db.execute("SELECT * FROM study_push_subscriptions WHERE owner=?", (owner,)).fetchall()
        return db.execute("SELECT * FROM study_push_subscriptions").fetchall()


def single_choice(session, row):
    return session.get("quiz_type", row["config"].get("quiz_type")) in {None, "Single-Answer Multiple Choice"}


def clip_text(value, limit):
    if len(value.encode()) <= limit:
        return value
    clipped = value.encode()[:limit - 3].decode(errors="ignore")
    if " " in clipped:
        clipped = clipped.rsplit(" ", 1)[0]
    return clipped.rstrip() + "…"


def preview_material(plan_row, session, sub, *, test=False):
    # Send a compact preview. Full assigned material always remains available in the session.
    mode = session["mode"]
    fields = {
        "flashcards": ("id", "front", "back"), "quiz": ("id", "question", "options"),
        "summary": ("id", "title", "paragraphs"), "keyPoints": ("id", "point"),
    }[mode]
    limit = 3 if mode in {"keyPoints", "flashcards"} else 2 if mode == "quiz" else 1
    originals = session["items"]
    if mode == "quiz" and not test:
        answers = plan_row["progress"].get(session["id"], {}).get("answers", {})
        originals = [item for item in originals if item["id"] not in answers]
        limit = 1
    items = []
    for item in originals[:limit]:
        if mode == "quiz":
            question = {field: item[field] for field in fields}
            # Keep complete questions whenever the encrypted push payload can fit them.
            if len(json.dumps(question, ensure_ascii=False).encode()) <= 1200:
                items.append(question)
                continue
        slim = {}
        for field in fields:
            if field not in item:
                continue
            value = item[field]
            if isinstance(value, list):
                if mode == "summary" and len(value) > 1:
                    anchors = set(tokens(" ".join(item.get("learning_claims") or [item.get("evidence", "")])))
                    value = sorted(value, key=lambda paragraph: len(set(tokens(paragraph)) & anchors), reverse=True)
                slim[field] = [clip_text(part, 145) for part in value[:4]]
            else:
                slim[field] = clip_text(value, 260)
        items.append(slim)
    direct_quiz = False
    if mode == "quiz":
        direct_quiz = bool(items) and single_choice(session, plan_row) and all(
            len(original["options"]) == 4 and len(original["correct"]) == 1
            and all(item.get(field) == original.get(field) for field in fields)
            for item, original in zip(items, originals)
        )
        if test and direct_quiz:
            for item, original in zip(items, session["items"]):
                item["demoFeedback"] = {"correct": original["correct"][0],
                                        "explanation": original["explanation"].encode()[:180].decode(errors="ignore")}
    from app.api.v1.endpoints.study_plans import event, notification_payload
    entry = event(plan_row, session, datetime.now(timezone.utc))
    complete_preview = len(items) == len(session["items"]) and all(
        all(item.get(field) == original.get(field) for field in fields)
        for item, original in zip(items, session["items"])
    )
    if mode == "summary" and any(len(item.get("paragraphs", [])) != 1 for item in items):
        complete_preview = False
    scoped = {} if test else notification_payload(sub["owner"], plan_row, session, entry["expires_at"])
    from app.services.study_notification_grants import issue
    delivery_grant = None if test else issue(sub["owner"], plan_row["id"], session["id"], session["at"],
                                              entry["expires_at"], purpose="delivery-web")
    grant = scoped.get("grant") if direct_quiz or (mode != "quiz" and complete_preview) else None
    return {"owner": sub["owner"], "revision": sub["revision"], "mode": mode,
            "title": str(plan_row["title"])[:70], "items": items, "test": test,
            "plan": plan_row["id"], "session": session["id"], "at": session["at"],
            "expires": entry["expires_at"], "grant": grant, "deliveryGrant": delivery_grant, "directQuiz": direct_quiz,
            "completePreview": complete_preview}


def subscribed_owners():
    by_owner = {}
    for sub in subscriptions(current_policy=True):
        by_owner.setdefault(sub["owner"], []).append(sub)
    return by_owner


def sweep_tasks():
    for owner, devices in subscribed_owners().items():
        try:
            sweep_task_reminders(owner, devices, datetime.now(timezone.utc))
        except Exception as error:
            logger.warning("Task reminder dispatch unavailable (%s)", type(error).__name__)


def pending_devices(devices, slot, due):
    with connection() as db:
        tables(db)
        now = time()
        pending = []
        for sub in devices:
            if due.timestamp() < sub["registered"]:
                continue
            latest = db.execute(
                "SELECT state, updated FROM study_push_delivery WHERE endpoint=? AND slot=?",
                (sub["endpoint"], slot),
            ).fetchone()
            if latest is None or (latest["state"] == "retry" and latest["updated"] <= now):
                pending.append(sub)
        return pending


def sweep():
    from app.api.v1.endpoints.study_plans import event, user_plans
    from app.services.study_performance import notification_priority
    for owner, devices in subscribed_owners().items():
        now = datetime.now(timezone.utc)
        candidates = []
        for plan_row in user_plans(owner):
            if plan_row["status"] != "active" or not plan_row["config"]["reminders"]:
                continue
            for session in plan_row["sessions"]:
                due = datetime.fromisoformat(session["at"])
                if not 0 <= (now - due).total_seconds() <= 120:
                    continue
                entry = event(plan_row, session, now)
                if entry["status"] == "completed" or not entry["reminders"] or not session["items"]:
                    continue
                zone = schedule_zone(plan_row["config"].get("timezone", "UTC"))
                window_end = plan_row["config"]["window_end"]
                end_of_window = due.astimezone(zone).replace(
                    hour=window_end // 60, minute=window_end % 60, second=0, microsecond=0, fold=0,
                ).astimezone(timezone.utc) + timedelta(minutes=1)
                deliver_until = min(end_of_window, due + timedelta(minutes=2),
                                    datetime.fromisoformat(entry["expires_at"]))
                if now >= deliver_until:
                    continue
                slot = f'{session["id"]}/{session["at"]}'
                targets = pending_devices(devices, slot, due)
                if targets:
                    candidates.append((due, plan_row, session, deliver_until, targets, slot))
        if not candidates:
            continue
        from app.api.v1.endpoints.study_plans import delivery_records, delivery_preferences
        from collections import Counter
        preferences = delivery_preferences(owner)
        recent = Counter(item["plan_id"] for item in delivery_records(owner).values()
                         if item["state"] != "suppressed" and datetime.fromisoformat(item["attempted_at"]) > now - timedelta(days=7))
        candidates.sort(key=lambda candidate: (candidate[0], recent[candidate[1]["id"]],
                        -notification_priority(candidate[1], candidate[2], now, preferences["smart_revision"]), candidate[1]["id"]))
        for due, plan_row, session, deliver_until, targets, slot in candidates:
            for sub in targets:
                if datetime.now(timezone.utc) >= deliver_until:
                    break
                payload = preview_material(plan_row, session, sub) | {"deliverUntil": deliver_until.isoformat()}
                status = dispatch(sub, slot, payload)
                if status != "duplicate":
                    logger.info("study_web_push mode=%s scheduled_at=%s state=%s elapsed_from_due_ms=%d",
                                session["mode"], session["at"], status,
                                (datetime.now(timezone.utc) - due).total_seconds() * 1000)


def sweep_task_reminders(owner, devices, now):
    from app.core.supabase_client import get_supabase_admin_client
    from app.api.v1.endpoints.tasks import REMINDER_FIELDS
    from app.services.study_notification_grants import issue
    tasks = get_supabase_admin_client().table("tasks").select(REMINDER_FIELDS).eq("user_id", owner) \
        .eq("is_completed", False).gte("reminder_at", (now - timedelta(minutes=2)).isoformat()) \
        .lte("reminder_at", now.isoformat()).execute().data
    for task in tasks:
        due = datetime.fromisoformat(task["reminder_at"])
        deadline = due + timedelta(minutes=2)
        if now >= deadline:
            continue
        task_id = task["id"]
        for sub in devices:
            if due.timestamp() < sub["registered"]:
                continue
            payload = {"mode": "task", "owner": owner, "revision": sub["revision"], "session": task_id,
                       "task": task_id, "title": task["title"], "at": due.isoformat(), "deliverUntil": deadline.isoformat(),
                       "expires": (due + timedelta(days=1)).isoformat(),
                       "grant": issue(owner, task_id, task_id, due.isoformat(), deadline.isoformat(), purpose="task-reminder")}
            dispatch(sub, f'task/{task_id}/{due.isoformat()}', payload)
