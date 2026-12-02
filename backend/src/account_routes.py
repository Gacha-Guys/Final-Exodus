"""Users/Currency account access for the isolated demo."""
from datetime import UTC, date, datetime
import re
import secrets
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Response
from pydantic import BaseModel, ConfigDict, EmailStr, Field, SecretStr, field_validator
from pwdlib import PasswordHash
from pwdlib.exceptions import UnknownHashError
from .game_store import transaction
from .rewards import grant_gamepass_reward
from .session_tokens import authenticate, authorization_header, issue_session, token_hash
from .leveling import UnitXpGain, Unit, levelUnit

router = APIRouter()
password_hash = PasswordHash.recommended()
DUMMY_HASH = password_hash.hash(secrets.token_urlsafe(32))


class Body(BaseModel):
    model_config = ConfigDict(extra="forbid")


class Name(Body):
    display_name: str = Field(min_length=1, max_length=255)

    @field_validator("display_name", mode="before")
    @classmethod
    def trim_name(cls, value):
        return value.strip() if isinstance(value, str) else value


class Currency(BaseModel):
    transaction_type: Literal["gamepass", "currency", "item"]
    count: int = Field(default=0, ge=0, le=1000)
    has_gamepass: bool = False
    price: int = Field(default=0, ge=0)
    currency_type: Literal["free", "paid"] | None = None
    item_id: int | None = None

class Item(BaseModel):
    unit_id: int = Field(default=1, ge=1, le=10)
    item_id: int = Field(default=1, ge=1, le=23)
    item_type: Literal["xp", "atk", "health", "def", "spd"]
    on_use: int = Field(default=0, ge=0, le=1000)
    level: int
    xp: int

class Party(BaseModel):
    replace_id: int = Field(default=1, ge=1, le=10)
    challenger_id: int = Field(default=1, ge=1, le=10)
    
class BirthDate(Body):
    dob: date

    @field_validator("dob", mode="before")
    @classmethod
    def valid_birth_date(cls, value):
        if not isinstance(value, str) or not re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}", value):
            raise ValueError("Enter a birth date as YYYY-MM-DD")
        birth_date = date.fromisoformat(value)
        if not date(1900, 1, 1) <= birth_date <= datetime.now(UTC).date():
            raise ValueError("Enter a valid birth date from 1900 through today")
        return birth_date


class Registration(Name, BirthDate):
    email: EmailStr
    password: SecretStr = Field(min_length=1, max_length=128)


class Login(Body):
    name: str = Field(min_length=1, max_length=255)
    password: SecretStr = Field(min_length=1, max_length=128)

    @field_validator("name", mode="before")
    @classmethod
    def trim_username(cls, value):
        return value.strip() if isinstance(value, str) else value


def verify_password(cursor, name, password):
    cursor.execute("SELECT id,password FROM Users WHERE name=%s LIMIT 2", (name,))
    rows = cursor.fetchall()
    account = rows[0] if len(rows) == 1 else None
    try:
        valid = password_hash.verify(password, account["password"] if account else DUMMY_HASH)
    except (UnknownHashError, ValueError):
        valid = False
    if not account or not valid:
        raise HTTPException(401, "Incorrect username or password")
    return account["id"]


def has_valid_dob(dob: date | None, today: date) -> bool:
    return isinstance(dob, date) and date(1900, 1, 1) <= dob <= today


def can_access_shop(dob: date | None, today: date) -> bool:
    if not has_valid_dob(dob, today):
        return False
    birthday_pending = (today.month, today.day) < (dob.month, dob.day)
    return today.year - dob.year - birthday_pending >= 18


def locked_birth_date(cursor, user_id):
    cursor.execute("SELECT Dob AS dob FROM Users WHERE id=%s FOR UPDATE", (user_id,))
    account = cursor.fetchone()
    if not account:
        raise HTTPException(401, "Please log in again")
    return account["dob"]


def require_shop_access(cursor, user_id):
    if not can_access_shop(locked_birth_date(cursor, user_id), datetime.now(UTC).date()):
        raise HTTPException(403, "Purchases are available to players 18 and older")


def profile(cursor, user_id):
    cursor.execute("SELECT id,email,name AS display_name,level,exp AS experience,gamepass,Dob AS dob FROM Users WHERE id=%s", (user_id,))
    account = cursor.fetchone()
    if not account:
        raise HTTPException(401, "Please log in again")
    dob = account.pop("dob")
    account["needs_dob"] = dob is None
    today = datetime.now(UTC).date()
    account["can_access_shop"] = can_access_shop(dob, today)
    account["can_summon"] = has_valid_dob(dob, today)
    cursor.execute("SELECT Type,count FROM Currency WHERE u_id=%s", (user_id,))
    balances = {row["Type"]: row["count"] for row in cursor.fetchall()}
    if any(kind not in balances or balances[kind] is None for kind in ("free", "paid")):
        raise HTTPException(503, "Account balances unavailable")
    account.update(free_currency=balances["free"], paid_currency=balances["paid"],
                   earned_gems=balances.get("earned_gems", 0) or 0)
    account["gamepass"] = bool(account["gamepass"])
    cursor.execute("SELECT I_owned.i_id, I_owned.count, Items.type, Items.on_use, Items.name FROM I_owned INNER JOIN Items ON I_owned.i_id = Items.id WHERE I_owned.u_id=%s", (user_id,))
    account["items"] = cursor.fetchall()
    cursor.execute("SELECT C_owned.c_id AS id, C_owned.u_id, C_owned.healthUp, C_owned.attackUp, C_owned.defenseUp, C_owned.speedUp, C_owned.g_id, C_owned.level, C_owned.exp, C_owned.in_team, Characters.name, Characters.health, Characters.attack, Characters.defense, Characters.speed, Characters.rarity, Characters.multiplier, Characters.is_enemy FROM C_owned INNER JOIN Characters ON C_owned.c_id = Characters.id WHERE C_owned.u_id=%s", (user_id,)) #I'm starting to regret making the healthUp etc. entries
    account["units"] = cursor.fetchall()
    return account


def require_available_name(cursor, name, user_id=None):
    """Run inside an identity-write transaction; comparison follows DB collation."""
    cursor.execute("SELECT id FROM Users WHERE name=%s AND (%s IS NULL OR id<>%s) LIMIT 1",
                   (name, user_id, user_id))
    if cursor.fetchone():
        raise HTTPException(409, "That username already has an account")


@router.post("/accounts", status_code=201)
def register(body: Registration):
    hashed = password_hash.hash(body.password.get_secret_value())
    with transaction(identity_write=True) as cursor:
        require_available_name(cursor, body.display_name)
        cursor.execute("INSERT INTO Users(name,email,password,Dob) VALUES(%s,%s,%s,%s)",
                       (body.display_name, str(body.email).lower(), hashed, body.dob))
        return profile(cursor, cursor.lastrowid)


@router.post("/sessions")
def login(body: Login):
    with transaction() as cursor:
        user_id = verify_password(cursor, body.name, body.password.get_secret_value())
        return issue_session(cursor, user_id)


@router.get("/me")
def me(authorization: str | None = Depends(authorization_header)):
    with transaction() as cursor:
        return profile(cursor, authenticate(cursor, authorization))


@router.patch("/me")
def update_name(body: Name, authorization: str | None = Depends(authorization_header)):
    with transaction(identity_write=True) as cursor:
        user_id = authenticate(cursor, authorization)
        require_available_name(cursor, body.display_name, user_id)
        cursor.execute("UPDATE Users SET name=%s WHERE id=%s", (body.display_name, user_id))
        return profile(cursor, user_id)


@router.get("/me/dob")
def read_own_birth_date(response: Response, authorization: str | None = Depends(authorization_header)):
    with transaction() as cursor:
        user_id = authenticate(cursor, authorization)
        cursor.execute("SELECT Dob AS dob FROM Users WHERE id=%s", (user_id,))
        row = cursor.fetchone()
        if row is None:
            raise HTTPException(401, "Please log in again")
        response.headers["Cache-Control"] = "no-store"
        return {"dob": row["dob"]}


@router.patch("/me/dob")
def set_missing_birth_date(body: BirthDate, authorization: str | None = Depends(authorization_header)):
    with transaction() as cursor:
        user_id = authenticate(cursor, authorization)
        cursor.execute("UPDATE Users SET Dob=%s WHERE id=%s AND Dob IS NULL", (body.dob, user_id))
        if cursor.rowcount != 1:
            raise HTTPException(409, "This account already has a saved date of birth")
        return profile(cursor, user_id)


def redeem_coin_purse(cursor, user_id, item_id):
    cursor.execute(
        "SELECT owned.count, item.on_use FROM I_owned AS owned JOIN Items AS item ON item.id=owned.i_id "
        "WHERE owned.u_id=%s AND owned.i_id=%s AND owned.count>0 AND item.type='coin' FOR UPDATE",
        (user_id, item_id),
    )
    purse = cursor.fetchone()
    if not purse or not purse["on_use"] or purse["on_use"] < 0:
        raise HTTPException(400, "No redeemable coin purse")
    if purse["count"] == 1:
        cursor.execute("DELETE FROM I_owned WHERE u_id=%s AND i_id=%s", (user_id, item_id))
    else:
        cursor.execute("UPDATE I_owned SET count=count-1 WHERE u_id=%s AND i_id=%s", (user_id, item_id))
    cursor.execute("UPDATE Currency SET count=count+%s WHERE u_id=%s AND Type='free'", (purse["on_use"], user_id))
    if cursor.rowcount != 1:
        raise HTTPException(503, "Account balance unavailable")


@router.patch("/me/currency")
def update_currency(body: Currency, authorization: str | None = Depends(authorization_header)):
    with transaction() as cursor:
        user_id = authenticate(cursor, authorization)
        if body.transaction_type == "currency" and body.currency_type == "free" and body.item_id is not None:
            redeem_coin_purse(cursor, user_id, body.item_id)
            return profile(cursor, user_id)
        require_shop_access(cursor, user_id)
        if body.transaction_type == "gamepass":
            if not body.has_gamepass:
                raise HTTPException(400, "A purchased Game Pass cannot be removed here")
            cursor.execute("UPDATE Users SET gamepass=TRUE WHERE id=%s AND COALESCE(gamepass,FALSE)=FALSE", (user_id,))
            reward = None
            if cursor.rowcount:
                reward = grant_gamepass_reward(cursor, user_id)
                if reward is None:
                    raise HTTPException(503, "Game Pass reward is unavailable. Try again later.")
            return {**profile(cursor, user_id), "gamepass_reward": reward}
        elif body.transaction_type == "currency":
            if body.item_id is not None:
                raise HTTPException(400, "Coin purses grant free coins only")
            cursor.execute("UPDATE Currency SET `count` = `count` + %s WHERE u_id=%s AND `Type`=%s", (body.count, user_id, body.currency_type,))
            if cursor.rowcount == 0:
                raise HTTPException(404, "Currency record not found")
        elif body.transaction_type == "item":
            cursor.execute("UPDATE Currency SET `count` = `count` - %s WHERE u_id=%s AND `Type`=%s AND `count` >= %s", (body.price, user_id, body.currency_type, body.price))
            if cursor.rowcount == 0:
                raise HTTPException(400, "Balance too low")
            cursor.execute(
                "INSERT INTO I_owned (u_id, i_id, `count`) VALUES (%s, %s, %s) "
                "ON DUPLICATE KEY UPDATE `count` = `count` + VALUES(`count`)",
                (user_id, body.item_id, body.count))
        return profile(cursor, user_id)


@router.delete("/sessions/current", status_code=204)
def logout(authorization: str | None = Depends(authorization_header)):
    with transaction() as cursor:
        authenticate(cursor, authorization)
        cursor.execute("DELETE FROM DemoSessions WHERE token_hash=%s", (token_hash(authorization[7:]),))


@router.patch("/me/item")
def use_item(body: Item, authorization: str | None = Depends(authorization_header)):
    with transaction() as cursor:
        user_id = authenticate(cursor, authorization)
        type_dict = {
            "health": "healthUp",
            "atk": 'attackUp',
            "def": 'defenseUp',
            "spd": 'speedUp',
        }
        ex_dict = {
            1: UnitXpGain.TOWI,
            2: UnitXpGain.TOWII,
            3: UnitXpGain.TOWIII,
            4: UnitXpGain.TOWIV,
            5: UnitXpGain.TOWV,
            6: UnitXpGain.POWI,
            7: UnitXpGain.POWII,
            8: UnitXpGain.POWIII,
            9: UnitXpGain.POWIV,
            10: UnitXpGain.POWV,
        }
        
        cursor.execute("DELETE FROM I_owned WHERE u_id=%s AND i_id=%s AND count<=1", (user_id, body.item_id,))
        if cursor.rowcount == 0:
            cursor.execute("UPDATE I_owned SET count = count - 1 WHERE u_id=%s AND i_id=%s AND count > 1", (user_id, body.item_id))
            if cursor.rowcount == 0:
                raise HTTPException(400, "Item not owned")
        if body.item_type == "xp": 
            u = Unit(body.unit_id, "", 1, 1, 1, 1, body.level, body.xp, 1)
            levelUnit(u, ex_dict[body.item_id])
            cursor.execute("UPDATE C_owned SET exp = %s, level = %s WHERE u_id = %s AND c_id = %s", (u.experience, u.level, user_id, body.unit_id))
        else:
            column = type_dict[body.item_type]
            cursor.execute(f"UPDATE C_owned SET `{column}` = `{column}` + %s WHERE u_id=%s AND c_id=%s", (body.on_use, user_id, body.unit_id))
            
        

@router.patch("/me/team")
def party(body: Party, authorization: str | None = Depends(authorization_header)):
    with transaction() as cursor:
        user_id = authenticate(cursor, authorization)
        cursor.execute("UPDATE C_owned SET in_team = 0 WHERE u_id=%s AND c_id=%s", (user_id, body.replace_id))
        cursor.execute("UPDATE C_owned SET in_team = 1 WHERE u_id=%s AND c_id=%s", (user_id, body.challenger_id))
                

