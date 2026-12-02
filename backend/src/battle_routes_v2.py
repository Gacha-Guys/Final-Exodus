import json
from uuid import UUID, uuid4
from typing import Annotated
from dataclasses import asdict

from fastapi import APIRouter, Depends, HTTPException, Response
from pydantic import Field, model_validator
from .account_routes import Body, authenticate
from .session_tokens import authorization_header
from .game_store import transaction

from .battleengine import Unit as BattleUnit, advanceState
from .leveling import UnitXpGain, UserXpGain, levelUnit, levelUser
from lib.struct import User, Unit
from .rewards import get_rewards

import time
import hashlib
import random
import copy

    

router = APIRouter()

# { <user id> : { "units/enemies" : <Unit> } }
_ongoing_battles: dict[int, dict[str, BattleUnit]] = {}
# We need to store seeds for every battle to sync server and client battle engine rng
_seed: dict[int, int] = {}
# we also should store the turns
_turn: dict[int, int] = {}

# Initiate an ongoing battle for the user
class Start(Body):
    stage_id: int


# Move 0 = Basic
# Move 1 = Special
# Move 2 = Guard/Pass
# Move -1 = Invalid/Dead
class State(Body):
    enemies: list[BattleUnit]
    units: list[BattleUnit]


# { <stage id>, <enemy name>, <health>, <attack>, <defense>, <speed>, <multiplier> }
def getStage(s_id: int, cursor) -> dict:
    cursor.execute("SELECT * FROM enemy_stage_info WHERE stage_id = %s;", s_id)
    return cursor.fetchone()

def getParty(u_id: int, cursor) -> list:
    cursor.execute("SELECT * FROM battle_team_summary WHERE user_id = %s;", u_id)
    return cursor.fetchall()

def convert(u: BattleUnit) -> Unit: # convert a battle unit to a unit
    return Unit(
        id=u.id,
        name=u.name,
        health=u.health,
        attack=u.attack,
        defense=u.defense,
        speed=u.speed,
        level=u.level,
        experience=u.experience,
        rarity=1)



# Create an ongoing battle for this user
@router.post("/battles/init")
def init(body: Start, authorization: str | None = Depends(authorization_header)):
    with transaction() as cursor:
        user_id = authenticate(cursor, authorization)
        _ongoing_battles[user_id] = {
            "units": [],
            "enemies": []
        }

        # load stage enemy info
        stage_info = getStage(body.stage_id, cursor)
        if not stage_info:
            raise HTTPException(404, "Stage not found")

        _ongoing_battles[user_id]["enemies"].append(
            BattleUnit(
                id=-1,
                name=stage_info["name"],
                health=int(stage_info["health"] * (1 + stage_info["level"] * 0.1)),
                attack=int(stage_info["attack"] * (1 + stage_info["level"] * 0.1)),
                defense=int(stage_info["defense"] * (1 + stage_info["level"] * 0.1)),
                speed=int(stage_info["speed"] * (1 + stage_info["level"] * 0.1)),
                level=stage_info["level"],
                experience=1,
                multiplier=stage_info["multiplier"],
                move_type=-1,
                index=0,
                target=-1,
                dealt=-1
                )
            )

        # load party info
        party_info = getParty(user_id, cursor)
        if len(party_info) != 3:
            raise HTTPException(400, "Party must have 3 units")
        for i in range(len(party_info)):
            _ongoing_battles[user_id]["units"].append(
                BattleUnit(
                    id=party_info[i]["c_id"],
                    name=party_info[i]["name"],
                    health=int(party_info[i]["health"] * (1 + party_info[i]["level"] * 0.1)),
                    attack=int(stage_info["attack"] * (1 + party_info[i]["level"] * 0.1)),
                    defense=int(party_info[i]["defense"] * (1 + party_info[i]["level"] * 0.1)),
                    speed=int(party_info[i]["speed"] * (1 + party_info[i]["level"] * 0.1)),
                    level=party_info[i]["level"],
                    experience=party_info[i]["exp"],
                    multiplier=party_info[i]["multiplier"],
                    move_type=-1,
                    index=i,
                    target=-1,
                    dealt=-1
                    )
                )
        _seed[user_id] = str(time.time_ns())
        _turn[user_id] = 0
    return {"seed": _seed[user_id], "state": _ongoing_battles[user_id]}


def hashState(state: dict):
    normalized = json.dumps(normalize_numbers(state), sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(normalized.encode()).hexdigest()

def normalize_numbers(obj):
    if isinstance(obj, dict):
        return {k: normalize_numbers(v) for k, v in obj.items()}
    elif isinstance(obj, list):
        return [normalize_numbers(v) for v in obj]
    elif isinstance(obj, int) and not isinstance(obj, bool):
        return float(obj)
    return obj

# client sends local state to server
@router.post("/battles/submit_turn")
def submit_turn(body: State, authorization: str | None = Depends(authorization_header)):
    with transaction() as cursor:
        user_id = authenticate(cursor, authorization)
        # set the move types on server equal to the client side
        for i in range(len(_ongoing_battles[user_id]["units"])):
            _ongoing_battles[user_id]["units"][i].move_type = body.units[i].move_type
        advanceState(_ongoing_battles[user_id], int(_seed[user_id]), _turn[user_id])
    server_state = {
        "units": [asdict(unit) for unit in _ongoing_battles[user_id]["units"]],
        "enemies": [asdict(enemy) for enemy in _ongoing_battles[user_id]["enemies"]]
    }
    if (hashState(server_state) == hashState(body.model_dump())):
        print("All is well!")
    else:
        print("Yeah blow this guy up.")
    _turn[user_id] += 1
    return {"turn": _turn[user_id], "state": _ongoing_battles[user_id]}

        
@router.post("/battles/lvlup")
def lvlup(authorization: str | None = Depends(authorization_header)):
    with transaction() as cursor:
        user_id = authenticate(cursor, authorization) # grab the u_id and authenticate
        if user_id not in _ongoing_battles:
            raise HTTPException(404, "No battle found")
        # set up the unit info and post level unit info
        units = list(map(convert, _ongoing_battles[user_id]["units"])) 
        new_units = list(map(lambda u: copy.deepcopy(u), units))
        for unit in new_units:
            levelUnit(unit, random.choice(list(UnitXpGain)))

        # set up return dict
        dXP = {}
        for i in range(3):
            ele = {}
            ele["xp"] = (new_units[i].experience - units[i].experience) # store dXP becuase we display taht
            ele["lvl"] = (new_units[i].level) #store level because dispaly elvel 
            ele["name"] = units[i].name
            dXP[units[i].id] = ele
        
        # do the sql change for each unit
        for c_id, dPair in dXP.items():
            cursor.execute("UPDATE C_owned SET exp = exp + %s, level = %s WHERE u_id = %s AND c_id = %s", (dPair["xp"], dPair["lvl"], user_id, c_id))
        
        # grab the user information and store it in a user
        cursor.execute("SELECT id, name AS username, email, level, exp AS experience FROM Users WHERE id=%s", (user_id))
        user_info = cursor.fetchone()
        current_user: User = User(
            id=user_info["id"],
            username=user_info["username"],
            email=user_info["email"],
            level=user_info["level"],
            experience=user_info["experience"]
        )

        #level up the user and store new values in dXP
        levelUser(current_user, UserXpGain.QUEST)
        dXP["player"] = {
            "xp":  current_user.experience - user_info["experience"],
            "lvl": current_user.level,
            "name": current_user.username
        }

        # make sql change for user
        cursor.execute("UPDATE Users SET exp = exp + %s, level=%s WHERE id=%s", (dXP["player"]["xp"], dXP["player"]["lvl"], user_id))

        return dXP


@router.post("/battles/rewards")
def rewards(authorization: str | None = Depends(authorization_header)):
    with transaction() as cursor:
        user_id = authenticate(cursor, authorization) # grab user id
        if user_id not in _ongoing_battles:
            raise HTTPException(404, "No battle found")
        # grab general rewards
        rewards = get_rewards()

        # add them to the user
        for id, c in rewards.items():
            count = c["count"]
            cursor.execute(
                "INSERT INTO I_owned (u_id, i_id, `count`) VALUES (%s, %s, %s) "
                "ON DUPLICATE KEY UPDATE `count` = `count` + VALUES(`count`)",
                (user_id, id, count))
            cursor.execute("SELECT name FROM Items WHERE id=%s", (id))
            c["name"] = cursor.fetchone()["name"]

        return rewards


@router.post("/battles/cleanup")
def cleanup(authorization: str | None = Depends(authorization_header)):
    with transaction() as cursor:
            user_id = authenticate(cursor, authorization) # grab user id
            if user_id in _ongoing_battles:
                del _ongoing_battles[user_id]
    



# TODO: make it so that when the client sends a request to initiate a battle, the server sends back a 
# random integer/id for a seed, so that both the client and the server and synced up in terms of rng aswell.
# the battleengine.py module can be used on both server and client. client needs to start a local python server
# that godot can access so the python module can be used.