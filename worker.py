import os
import sys
import uuid
import psycopg
import requests

BASE_URL = os.getenv("PR_SOCIAL_BASE_URL", "https://pr.social").rstrip("/")
API_TOKEN = os.environ["PR_SOCIAL_API_TOKEN"]
DB_URL = os.environ["NEON_DATABASE_URL"]
DRY_RUN = os.getenv("DRY_RUN", "true").lower() == "true"
RUN_ID = os.getenv("GITHUB_RUN_ID", str(uuid.uuid4())[:8])

HEADERS = {
    "Authorization": f"Bearer {API_TOKEN}",
    "Accept": "application/json",
}


def log_action(conn, endpoint, http_status, outcome, message, account_id=None, order_id=None):
    with conn.cursor() as cur:
        cur.execute(
            """
            INSERT INTO pr_social.action_logs
                (run_id, account_id, order_id, endpoint, http_status, outcome, message)
            VALUES (%s, %s, %s, %s, %s, %s, %s)
            """,
            (RUN_ID, account_id, order_id, endpoint, http_status, outcome, message[:1000]),
        )


def apply_schema(conn):
    with open("sql/schema.sql", "r", encoding="utf-8") as f:
        sql = f.read()
    with conn.cursor() as cur:
        cur.execute(sql)


def check_api(conn):
    r_health = requests.get(f"{BASE_URL}/api/v1/health", headers=HEADERS, timeout=20)
    log_action(conn, "/api/v1/health", r_health.status_code, "health_check", r_health.text)
    r_health.raise_for_status()
    print("HEALTH:", r_health.status_code, r_health.text)

    r_services = requests.get(f"{BASE_URL}/api/v1/services", headers=HEADERS, timeout=20)
    log_action(conn, "/api/v1/services", r_services.status_code, "services_check", r_services.text)
    r_services.raise_for_status()

    data = r_services.json()
    services = data if isinstance(data, list) else data.get("services") or data.get("data") or []
    follow_services = [
        s for s in services
        if str(s.get("action", "")).lower() == "follow"
    ]
    print(f"FOLLOW_SERVICES_COUNT: {len(follow_services)}")
    for s in follow_services:
        print("SERVICE:", s)


def main():
    with psycopg.connect(DB_URL, autocommit=True) as conn:
        apply_schema(conn)
        check_api(conn)

        with conn.cursor() as cur:
            cur.execute(
                """
                SELECT platform, username, warmup_status, daily_limit, cooldown_until
                FROM pr_social.accounts
                ORDER BY id
                """
            )
            rows = cur.fetchall()
            print("ACCOUNTS_IN_DB:")
            for row in rows:
                print(" ", row)

        if DRY_RUN:
            print("DRY_RUN=true -> skip order claim & auto-follow execution.")
            return


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print("WORKER_ERROR:", exc, file=sys.stderr)
        sys.exit(1)