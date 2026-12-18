"""Send a labeled Chrome preview for an existing, dedicated test plan."""
import argparse
from getpass import getpass
import json
from pathlib import Path
import subprocess
import sys
from uuid import UUID

import httpx


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("plan", type=UUID, nargs="?", help="ID of the dedicated test study plan")
    parser.add_argument("--email", help="Email for the account that owns the plan")
    parser.add_argument("--fixture", action="store_true", help="Create an isolated circuit lecture and preview all modes")
    args = parser.parse_args()
    fixture = None
    script = Path(__file__).with_name("study_notification_fixture.py")
    if args.fixture:
        result = subprocess.run([sys.executable, str(script)], capture_output=True, text=True, check=True)
        fixture = json.loads(result.stdout)
    try:
        preview(args, fixture)
    finally:
        if fixture:
            subprocess.run([sys.executable, str(script), "--remove", fixture["id"]], check=True)


def preview(args, fixture):
    if fixture:
        print("Temporary notification demo account")
        print(f"Email: {fixture['email']}\nPassword: {fixture['password']}")
        print("In Chrome, open http://127.0.0.1:7357, sign into the demo account, and enable study reminders in Settings.")
        print("If reminders are already on, turn them off and on to register this browser.")
        input("Press Enter after Chrome allows notifications. ")
        email, password = fixture["email"], fixture["password"]
    else:
        email = args.email or input("Email: ").strip()
        password = getpass("Password: ")
    with httpx.Client(base_url="http://127.0.0.1:8000/api/v1/", timeout=20) as client:
        login = client.post("auth/login", json={"email": email, "password": password})
        if not login.is_success:
            raise SystemExit(f"Sign-in failed (HTTP {login.status_code}).")
        client.headers["Authorization"] = f"Bearer {login.json()['access_token']}"
        if fixture:
            for mode, plan in fixture["plans"].items():
                preview = client.post(f"study-push/preview/{plan['plan']}/{plan['sessions'][0]['id']}")
                print(f"{mode}: {'accepted by the push service' if preview.is_success else preview.json().get('detail', 'preview failed')}")
            input("Press Enter after reviewing the previews and scheduled sessions to remove the demo account. ")
            return
        if args.plan:
            response = client.get(f"study-plans/{args.plan}")
            events = response.json().get("events", []) if response.is_success else []
        else:
            response = client.get("study-plans/events")
            events = response.json() if response.is_success else []
        if not events:
            raise SystemExit("The test plan is unavailable or contains no saved sessions.")
        if args.plan:
            event = events[0]
            plan_id = args.plan
        else:
            plans = {}
            for event in events:
                plans.setdefault(event["plan_id"], event)
            choices = list(plans.values())
            for index, option in enumerate(choices, 1):
                print(f"{index}. {option['title']} ({option['mode']})")
            choice = input("Choose the dedicated test plan number: ").strip()
            if not choice.isdecimal() or not 1 <= int(choice) <= len(choices):
                raise SystemExit("Choose a number from the listed test plans.")
            event = choices[int(choice) - 1]
            plan_id = event["plan_id"]
        result = client.post(f"study-push/preview/{plan_id}/{event['id']}")
        if not result.is_success:
            raise SystemExit(result.json().get("detail", f"Preview failed (HTTP {result.status_code})."))
        print("Chrome push service accepted the test notification. Check Windows notifications.")


if __name__ == "__main__":
    main()
