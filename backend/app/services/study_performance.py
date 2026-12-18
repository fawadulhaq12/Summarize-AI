"""Learning evidence derived from persisted answers, never from missed sessions."""
from collections import defaultdict
from datetime import datetime, timedelta


def assessment(plan, now):
    topics = defaultdict(list)
    for session in plan["sessions"]:
        if session["mode"] != "quiz":
            continue
        progress = plan["progress"].get(session["id"], {})
        for item in session["items"]:
            answer = progress.get("answers", {}).get(item["id"])
            topic = item.get("reference") or item.get("topic")
            if answer is None or not topic:
                continue
            at = progress.get("item_recorded_at", {}).get(item["id"], progress.get("recorded_at", session["at"]))
            topics[topic].append((datetime.fromisoformat(at), set(answer) == set(item["correct"])))
    result = []
    for topic, attempts in topics.items():
        recent = sorted(attempts)[-6:]
        correct = sum(answer for _, answer in recent)
        errors = len(recent) - correct
        weak = len(recent) >= 3 and errors >= 2 and correct / len(recent) < .7
        interval_days = 1 if weak else 3 if correct >= 3 else 2
        if len(recent) >= 5 and correct == len(recent):
            interval_days = 7
        next_revision = recent[-1][0] + timedelta(days=interval_days)
        result.append({"topic": topic, "attempts": len(recent), "correct": correct,
                       "incorrect": errors, "weak": weak, "next_revision": next_revision.isoformat(),
                       "due": next_revision <= now})
    return sorted(result, key=lambda topic: (not topic["weak"], not topic["due"], -topic["incorrect"], topic["topic"]))


def recommended_difficulty(plan, evidence):
    selected = plan["config"].get("quiz_difficulty", "Medium")
    if selected == "Mixed" or plan["config"].get("difficulty_locked"):
        return selected
    count = sum(topic["attempts"] for topic in evidence)
    if count < 5:
        return selected
    correct = sum(topic["correct"] for topic in evidence)
    levels = ("Easy", "Medium", "Hard")
    index = levels.index(selected)
    if correct / count >= .85:
        return levels[min(index + 1, 2)]
    if correct / count <= .50:
        return levels[max(index - 1, 0)]
    return selected


def notification_priority(plan, session, now, prefer_weak=True, evidence=None):
    """Prioritize validated instructional units and evidenced weaknesses at equal times."""
    weak = {item["topic"] for item in (assessment(plan, now) if evidence is None else evidence)
            if item["weak"] and item["due"]} if prefer_weak else set()
    essentials = {unit for item in session["items"] for unit in item.get("learning_units", [])}
    weak_items = sum((item.get("reference") or item.get("topic")) in weak for item in session["items"])
    return 3 * weak_items + len(essentials)


def should_yield_daily_capacity(plan_id, plans, records, preferences, now, zone):
    """Give under-served active plans a chance when today's shared capacity is scarce."""
    limit = preferences["daily_limit"]
    if limit is None or not preferences["enabled"]:
        return False
    today = now.astimezone(zone).date()
    recent = defaultdict(int)
    used = 0
    for record in records.values():
        if record["state"] == "suppressed":
            continue
        at = datetime.fromisoformat(record["attempted_at"])
        if at >= now - timedelta(days=7):
            recent[record["plan_id"]] += 1
        if at.astimezone(zone).date() == today:
            used += 1
    capacity = limit - used
    if capacity <= 0:
        return False  # The durable reservation function records the actual limit conflict.
    choices = []
    for plan in plans:
        if plan["status"] != "active" or not plan["config"]["reminders"]:
            continue
        available = []
        for session in plan["sessions"]:
            instant = datetime.fromisoformat(session["at"])
            if (instant < now - timedelta(minutes=2) or instant.astimezone(zone).date() != today
                    or plan["progress"].get(session["id"], {}).get("completed")
                    or (plan["id"], session["id"], instant) in records):
                continue
            local = instant.astimezone(zone)
            minute = local.hour * 60 + local.minute
            start, end = preferences["quiet_start"], preferences["quiet_end"]
            if preferences["quiet_enabled"] and (start <= minute < end if start < end else minute >= start or minute < end):
                continue
            available.append(session)
        if available:
            evidence = assessment(plan, now) if preferences["smart_revision"] else []
            choices.append((recent[plan["id"]], -max(notification_priority(plan, session, now, preferences["smart_revision"], evidence) for session in available),
                            min(datetime.fromisoformat(session["at"]) for session in available), plan["id"]))
    if len(choices) <= capacity or not any(item[-1] == plan_id for item in choices):
        return False
    return plan_id not in {item[-1] for item in sorted(choices)[:capacity]}


def daily_statistics(plans, day, zone, now, event_status):
    stats = dict(scheduled=0, completed=0, remaining=0, missed=0, correct=0, incorrect=0,
                 flashcards=0, summaries=0, key_points=0)
    for plan in plans:
        for session in plan["sessions"]:
            progress = plan["progress"].get(session["id"], {})
            status = event_status(plan, session, now)
            if datetime.fromisoformat(session["at"]).astimezone(zone).date() == day:
                if status not in {"paused", "cancelled", "suppressed", "failed"}:
                    stats["scheduled"] += 1
                    stats["completed" if status == "completed" else "missed" if status == "missed" else "remaining"] += 1
            for item in session["items"]:
                was_answered = item["id"] in progress.get("answers", {})
                was_reviewed = item["id"] in progress.get("reviewed", [])
                timestamp = progress.get("item_recorded_at", {}).get(item["id"], progress.get("recorded_at"))
                if not timestamp or datetime.fromisoformat(timestamp).astimezone(zone).date() != day:
                    continue
                if was_answered:
                    correct = set(progress["answers"][item["id"]]) == set(item["correct"])
                    stats["correct" if correct else "incorrect"] += 1
                elif was_reviewed:
                    key = {"flashcards": "flashcards", "summary": "summaries", "keyPoints": "key_points"}.get(session["mode"])
                    if key:
                        stats[key] += 1
    stats["completion_percentage"] = round(100 * stats["completed"] / stats["scheduled"]) if stats["scheduled"] else 0
    attempted = stats["correct"] + stats["incorrect"]
    stats["quiz_accuracy"] = round(100 * stats["correct"] / attempted) if attempted else None
    return stats
