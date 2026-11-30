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

