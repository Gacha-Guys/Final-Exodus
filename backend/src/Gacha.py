from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict

from .banner import roll
from .game_store import transaction
from .session_tokens import authenticate, authorization_header

router = APIRouter()

# Hardcoded server side presets for summons, count + cost
PULL_COSTS = {1: 100, 12: 1000}

CACHE = {}


class Pull(BaseModel):
    model_config = ConfigDict(extra="forbid")
    count: int


def load_cache(cursor):
    if "data" in CACHE:
        return

    character_names = {}
    cursor.execute("SELECT id, name FROM Characters")
    for row in cursor.fetchall():
        character_names[row["id"]] = row["name"]

    valid_characters = []
    cursor.execute("SELECT id FROM Characters WHERE is_enemy=0")
    for row in cursor.fetchall():
        valid_characters.append(row["id"])

    item_names = {}
    cursor.execute("SELECT id, name FROM Items")
    for row in cursor.fetchall():
        item_names[row["id"]] = row["name"]

    CACHE["data"] = {"characters": character_names, "valid_characters": valid_characters, "items": item_names}


def get_name(rolled_type, unit_id):
    if rolled_type == "character":
        names = CACHE["data"]["characters"]
    else:
        names = CACHE["data"]["items"]

    if unit_id not in names:
        # Rollback in case of error
        raise HTTPException(503, "Summon data is missing")
    return names[unit_id]


def award_results(cursor, user_id, results): #roll handles duplicate logic now, so checks here are superfluous
    new_characters = []
    item_counts = {}
    for result in results:
        unit_id = result[0]

        if result[1] == "character":
            new_characters.append((user_id, unit_id))
        else:
            if unit_id in item_counts:
                item_counts[unit_id] += 1
            else:
                item_counts[unit_id] = 1

    if len(new_characters) > 0:
        cursor.executemany("INSERT INTO C_owned (u_id, c_id) VALUES (%s, %s)", new_characters)

    item_rows = []
    for item_id in item_counts:
        item_rows.append((user_id, item_id, item_counts[item_id]))

    if len(item_rows) > 0:
        cursor.executemany("INSERT INTO I_owned (u_id, i_id, count) VALUES (%s, %s, %s) ON DUPLICATE KEY UPDATE count = count + VALUES(count)", item_rows)


@router.post("/me/summon")
def summon(body: Pull, authorization: str | None = Depends(authorization_header)):
    if body.count not in PULL_COSTS: # protection against people trying to change the count that godot passes
        raise HTTPException(400, "Invalid pull count")
    cost = PULL_COSTS[body.count]

    with transaction() as cursor:
        user_id = authenticate(cursor, authorization)

        cursor.execute("SELECT count FROM Currency WHERE u_id=%s AND Type='paid' FOR UPDATE",(user_id,)) # Concurrency control
        balance = cursor.fetchone()
        if balance is None or balance["count"] is None:
            raise HTTPException(503, "Account balances unavailable")
        if balance["count"] < cost:
            raise HTTPException(409, "Insufficient Gems")

        cursor.execute("SELECT c_id FROM C_owned WHERE u_id=%s", (user_id,))
        owned_characters = []
        for owned in cursor.fetchall():
            owned_characters.append(owned["c_id"])

        load_cache(cursor)
        valid_characters = CACHE["data"]["valid_characters"]

        results = roll(body.count, valid_characters, owned_characters)

        cursor.execute("UPDATE Currency SET count = count - %s WHERE u_id=%s AND Type='paid'",(cost, user_id))
        award_results(cursor, user_id, results)

        pulls = []
        for result in results:
            name = get_name(result[1], result[0])
            pulls.append({"name": name, "type": result[1], "id": result[0]})

        return {"results": pulls}