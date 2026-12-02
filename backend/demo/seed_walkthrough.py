"""Seed the account walkthrough in a local demo database initialized by setup_demo.py."""
import argparse
import getpass
from pathlib import Path
import sys

from dotenv import load_dotenv

BACKEND = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(BACKEND))
from src.account_routes import password_hash
from src.game_store import transaction
from src.local_test_target import require_local_test_database


def seed(password):
    require_local_test_database()
    if not 1 <= len(password) <= 128:
        raise ValueError("Choose a test password between 1 and 128 characters.")
    with transaction(identity_write=True) as cursor:
        for name, dob in (("AdultShop", "2000-01-01"), ("ReturningPlayer", None), ("YoungPlayer", "2016-01-01")):
            email = name.lower() + "@example.com"
            cursor.execute("SELECT name,email FROM Users WHERE name=%s OR email=%s", (name, email))
            matches = cursor.fetchall()
            if matches:
                if len(matches) == 1 and matches[0]["name"] == name and matches[0]["email"] == email:
                    continue
                raise ValueError(f"Username or email already in use for {name}.")
            cursor.execute("INSERT INTO Users (name,email,password,Dob) VALUES (%s,%s,%s,%s)",
                           (name, email, password_hash.hash(password), dob))
            uid = cursor.lastrowid
            cursor.execute("UPDATE Currency SET count=500 WHERE u_id=%s AND Type IN ('free','paid')", (uid,))
            if name == "YoungPlayer":
                cursor.execute("INSERT INTO Currency (Type,count,u_id) VALUES ('earned_gems',100,%s)", (uid,))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--env-file", type=Path, default=BACKEND / ".env.demo")
    args = parser.parse_args()
    load_dotenv(args.env_file, override=True)
    seed(getpass.getpass("Password for newly created walkthrough accounts: "))
    print("Walkthrough accounts ready. Existing accounts retain their saved progress and password.")
