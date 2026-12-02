"""Compatibility routes preserve the session boundary without a real database."""
from contextlib import contextmanager
from unittest.mock import MagicMock
from fastapi import HTTPException
from fastapi.testclient import TestClient
import pytest
from src.main import app
from src import compatibility as compat, account_routes as accounts


@pytest.fixture
def cursor(monkeypatch):
    cursor = MagicMock()
    @contextmanager
    def transaction():
        yield cursor
    monkeypatch.setattr(compat, "transaction", transaction)
    def authenticate(_, authorization):
        if authorization != "Bearer valid":
            raise HTTPException(401, "Session required")
        return 7
    monkeypatch.setattr(compat, "authenticate", authenticate)
    return cursor


def test_currency_needs_session_and_refuses_other_account(cursor):
    client = TestClient(app)
    assert client.get("/currency?u_id=7").status_code == 401
    assert client.get("/currency?u_id=8", headers={"Authorization": "Bearer valid"}).status_code == 403
    cursor.execute.assert_not_called()


def test_currency_returns_only_session_account(cursor):
    cursor.fetchall.return_value = [{"Type": "free", "count": 12}, {"Type": "paid", "count": 0}]
    response = TestClient(app).get("/currency", headers={"Authorization": "Bearer valid"})
    assert response.status_code == 200 and response.json() == {"free": 12, "paid": 0}
    assert cursor.execute.call_args.args[1] == (7,)


def test_currency_write_route_is_retired(cursor, monkeypatch):
    monkeypatch.setenv("FINAL_EXODUS_ENABLE_CURRENCY_PROTOTYPE", "1")
    client = TestClient(app)
    body = {"u_id": 7, "amount": 500, "type": "paid"}
    assert client.post("/currency/update", json=body).status_code == 404
    assert client.post("/currency/update", json=body, headers={"Authorization": "Bearer valid"}).status_code == 404
    cursor.execute.assert_not_called()


def test_legacy_login_issues_session_not_bare_id(cursor, monkeypatch):
    monkeypatch.setattr(compat, "verify_password", lambda *args, **kwargs: 7)
    monkeypatch.setattr(compat, "issue_session", lambda *args: {"access_token": "signed", "token_type": "bearer", "expires_in": 900})
    response = TestClient(app).post("/login", json={"name": "player", "password": "validpassword"})
    assert response.status_code == 200
    assert response.json()["access_token"] == "signed" and response.json()["id"] == 7


@pytest.mark.parametrize("extra", [{"dob": "1800-01-01"}, {"password": ""}, {"name": " "}])
def test_signup_rejects_invalid_fields(extra, monkeypatch):
    create = MagicMock()
    monkeypatch.setattr(compat, "register", create)
    body = {"name": "Player", "email": "player@example.com", "password": "validpassword", "dob": "2000-01-01", **extra}
    assert TestClient(app).post("/signup", json=body).status_code == 422
    create.assert_not_called()


@pytest.mark.parametrize("route", ["/accounts", "/signup", "/auth/google/register"])
@pytest.mark.parametrize("extra", [{}, {"dob": None}, {"dob": ""}, {"dob": 0}, {"dob": "2001-02-29"}, {"dob": "2999-01-01"}])
def test_signup_requires_calendar_date(route, extra, monkeypatch):
    from src import main
    from src.rate_limit import RegistrationLimiter
    monkeypatch.setattr(main, "limiter", RegistrationLimiter())
    body = {"display_name": "Player", "email": "player@example.com", "password": "short"}
    if route == "/signup":
        body["name"] = body.pop("display_name")
    elif route == "/auth/google/register":
        body = {"display_name": "Player", "flow_id": "f" * 40, "poll_secret": "s" * 40}
    response = TestClient(app).post(route, json=body | extra)
    assert response.status_code == 422
    assert [field["loc"] for field in response.json()["detail"]] == [["body", "dob"]]


def test_signup_preserves_name_and_password_contract_with_dob(monkeypatch):
    create = MagicMock(return_value={"id": 7})
    monkeypatch.setattr(compat, "register", create)
    body = {"name": "Player" * 40, "email": "player@example.com", "password": "short", "dob": "2008-02-29"}
    assert TestClient(app).post("/signup", json=body).status_code == 201
    registration = create.call_args.args[0]
    assert registration.dob.isoformat() == body["dob"]
    assert registration.display_name == body["name"]
    assert registration.password.get_secret_value() == "short"


@pytest.mark.parametrize("route", ["/account/inventory", "/account/units", "/unit"])
def test_teammate_extension_points_remain_explicit_placeholders(route):
    assert TestClient(app).get(route).status_code == 501


def test_plaintext_password_is_not_accepted_as_hash():
    cursor = MagicMock()
    cursor.fetchall.return_value = [{"id": 7, "password": "the-old-password"}]
    with pytest.raises(HTTPException) as error:
        accounts.verify_password(cursor, "Player", "the-old-password")
    assert error.value.status_code == 401


def test_ambiguous_username_is_rejected():
    cursor = MagicMock()
    cursor.fetchall.return_value = [{"id": 7, "password": "x"}, {"id": 8, "password": "y"}]
    with pytest.raises(HTTPException) as error:
        accounts.verify_password(cursor, "same name", "password")
    assert error.value.status_code == 401
