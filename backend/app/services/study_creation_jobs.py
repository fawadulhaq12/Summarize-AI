"""Small durable queue for Study Planner creation on a single backend host."""

import json
import os
import sqlite3
from contextlib import closing, contextmanager
from threading import Event
from time import time

from app.core.config import settings

LEASE_SECONDS = 210
MAX_ATTEMPTS = 2
RETENTION_SECONDS = 24 * 60 * 60
wake_worker = Event()


@contextmanager
def connection():
    path = settings.STUDY_CREATION_DB_PATH
    try:
        os.close(os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600))
    except FileExistsError:
        pass
    except OSError as error:
        raise sqlite3.OperationalError("Could not open study creation storage") from error
    with closing(sqlite3.connect(path, timeout=5)) as db:
        db.row_factory = sqlite3.Row
        with db:
            db.execute("""
                CREATE TABLE IF NOT EXISTS study_creation (
                    owner TEXT NOT NULL, id TEXT NOT NULL,
                    request TEXT NOT NULL, config TEXT NOT NULL,
                    stage TEXT NOT NULL, updated REAL NOT NULL,
                    lease REAL NOT NULL DEFAULT 0, attempts INTEGER NOT NULL DEFAULT 0,
                    error TEXT, error_code INTEGER, sessions TEXT,
                    PRIMARY KEY (owner, id)
                )
            """)
            yield db


def read(db, owner, plan_id):
    return db.execute(
        "SELECT * FROM study_creation WHERE owner = ? AND id = ?", (owner, plan_id),
    ).fetchone()


def get(owner, plan_id):
    with connection() as db:
        return read(db, owner, plan_id)


def states(owner):
    with connection() as db:
        return {row["id"]: (row["stage"], row["error"], row["error_code"]) for row in db.execute(
            "SELECT id, stage, error, error_code FROM study_creation WHERE owner = ?", (owner,),
        )}


def recover_legacy_verification_failures(detail, summary_assignment_detail):
    # Only this legacy error confused provider verification with source capacity.
    # New verification failures have a different code and cannot re-enter here.
    with connection() as db:
        return db.execute("""
            UPDATE study_creation SET stage='pending', updated=?, lease=0,
              attempts=0, error=NULL, error_code=NULL
            WHERE stage='failed' AND error_code=422 AND (
                error=? OR (error=? AND json_extract(request, '$.content_type')='summary')
            )
        """, (time(), detail, summary_assignment_detail)).rowcount


def enqueue(owner, plan_id, request, config, content_settings):
    now = time()
    serialized = json.dumps(config, sort_keys=True, separators=(",", ":"))
    with connection() as db:
        db.execute("BEGIN IMMEDIATE")
        db.execute("DELETE FROM study_creation WHERE stage IN ('completed', 'failed') AND updated < ? AND lease < ?",
                   (now - RETENTION_SECONDS, now))
        existing = read(db, owner, plan_id)
        if existing and existing["stage"] != "failed":
            return existing if existing["config"] == serialized else None
        reusable = (existing["sessions"] if existing and
                    content_settings(json.loads(existing["config"])) == content_settings(config) else None)
        db.execute("""
            INSERT INTO study_creation (owner, id, request, config, stage, updated, sessions)
            VALUES (?, ?, ?, ?, 'pending', ?, ?)
            ON CONFLICT (owner, id) DO UPDATE SET
              request=excluded.request, config=excluded.config, stage='pending',
              updated=excluded.updated, sessions=excluded.sessions,
              lease=0, attempts=0, error=NULL, error_code=NULL
        """, (owner, plan_id, json.dumps(request), serialized, now, reusable))
        return read(db, owner, plan_id)


def can_start(job):
    return job["stage"] not in {"completed", "failed"} and job["lease"] <= time()


def runnable(limit=8):
    with connection() as db:
        return [(row["owner"], row["id"]) for row in db.execute(
            """SELECT owner, id FROM study_creation
               WHERE stage NOT IN ('completed', 'failed') AND lease <= ?
               ORDER BY COALESCE(json_extract(request, '$.confirmed_slots[0]'), 9007199254740991), updated LIMIT ?""",
            (time(), limit),
        )]


def defer_retry(job):
    now = time()
    if job["attempts"] >= MAX_ATTEMPTS:
        return False
    with connection() as db:
        return db.execute("""
            UPDATE study_creation SET stage='pending', updated=?, lease=?, error=NULL, error_code=NULL
            WHERE owner=? AND id=? AND lease=? AND attempts=? AND lease>?
        """, (now, now + 3, job["owner"], job["id"], job["lease"], job["attempts"], now)).rowcount == 1


def claim(owner, plan_id):
    with connection() as db:
        db.execute("BEGIN IMMEDIATE")
        job = read(db, owner, plan_id)
        if job is None or not can_start(job):
            return None
        now = time()
        if job["attempts"] >= MAX_ATTEMPTS:
            db.execute("""
                UPDATE study_creation SET stage='failed', updated=?, lease=0, error_code=503,
                  error='Study plan preparation was interrupted. Please retry.'
                WHERE owner=? AND id=?
            """, (now, owner, plan_id))
            return None
        db.execute("""
            UPDATE study_creation SET stage='validating', updated=?, lease=?, attempts=attempts+1
            WHERE owner=? AND id=?
        """, (now, now + LEASE_SECONDS, owner, plan_id))
        return read(db, owner, plan_id)


def set_stage(job, stage, *, error=None, error_code=None, sessions=None):
    now = time()
    terminal = stage in {"completed", "failed"}
    with connection() as db:
        return db.execute("""
            UPDATE study_creation SET stage=?, updated=?, error=?, error_code=?,
              sessions=CASE WHEN ? = 'completed' THEN NULL ELSE COALESCE(?, sessions) END,
              lease=CASE WHEN ? THEN 0 ELSE lease END
            WHERE owner=? AND id=? AND lease=? AND attempts=? AND lease>?
        """, (stage, now, error, error_code, stage,
              json.dumps(sessions) if sessions is not None else None, terminal,
              job["owner"], job["id"], job["lease"], job["attempts"], now)).rowcount == 1
