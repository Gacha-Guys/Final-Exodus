"""
Rewards logic from story battles
"""

import random
from enum import Enum

RANGES = [ 3, 2, 1, 1, 1, 3, 2, 1, 1, 1, 1, 3, 1, 3, 1, 3, 1, 3, 1, 1, 1, 1, 1 ]
TYPE_CAP = 3

class TYPE(Enum):
    XP = range(10)
    HEALTH = range(10,12)
    ATK = range(12,14)
    DEF = range(14,16)
    COIN = range(18,23)


def get_rewards():

    s = set()
    rewards = {}

    while (len(s) < 3):
        s.add(random.choice(list(TYPE)))

    for type in s:
        key = random.choice(type.value)
        rewards[key] = {"count": random.randint(1, RANGES[key-1])}
        
    return rewards

# One-time welcome item for the Game Pass. Item 11 is Health Fruit in the shop catalog.
GAMEPASS_REWARD_ITEM_ID = 11
GAMEPASS_REWARD_QUANTITY = 5


def grant_gamepass_reward(cursor, user_id):
    cursor.execute("SELECT name FROM Items WHERE id=%s", (GAMEPASS_REWARD_ITEM_ID,))
    item = cursor.fetchone()
    if not item:
        return None
    cursor.execute(
        "INSERT INTO I_owned (u_id, i_id, count) VALUES (%s, %s, %s) "
        "ON DUPLICATE KEY UPDATE count = count + %s",
        (user_id, GAMEPASS_REWARD_ITEM_ID, GAMEPASS_REWARD_QUANTITY, GAMEPASS_REWARD_QUANTITY),
    )
    return {"id": GAMEPASS_REWARD_ITEM_ID, "name": item["name"], "count": GAMEPASS_REWARD_QUANTITY}
