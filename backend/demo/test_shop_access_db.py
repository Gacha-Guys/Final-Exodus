from concurrent.futures import ThreadPoolExecutor

from test_demo_integration import isolated_test_accounts, signed_in
from src.game_store import transaction


def test_settings_only_reads_the_signed_in_players_birthday(isolated_test_accounts):
    client, first, first_account = signed_in(isolated_test_accounts)
    _, second, second_account = signed_in(isolated_test_accounts)
    with transaction() as cursor:
        cursor.execute("UPDATE Users SET Dob='2016-01-01' WHERE id=%s", (second_account["id"],))
    assert first_account["id"] != second_account["id"]
    assert client.get("/me/dob", headers=first).json() == {"dob": "2000-01-01"}
    assert client.get("/me/dob", headers=second).json() == {"dob": "2016-01-01"}
    assert client.delete("/sessions/current", headers=first).status_code == 204
    assert client.get("/me/dob", headers=first).status_code == 401
    assert client.get("/me/dob", headers=second).status_code == 200


def test_minor_redeems_an_owned_purse_once(isolated_test_accounts):
    client, headers, account = signed_in(isolated_test_accounts)
    with transaction() as cursor:
        cursor.execute("UPDATE Users SET Dob='2016-01-01' WHERE id=%s", (account["id"],))
        cursor.execute("INSERT INTO I_owned (u_id,i_id,count) VALUES (%s,22,1)", (account["id"],))
        cursor.execute("SELECT on_use FROM Items WHERE id=22")
        coins = cursor.fetchone()["on_use"]
    body = {"transaction_type":"currency", "currency_type":"free", "item_id":22, "count":1}
    redeemed = client.patch("/me/currency", headers=headers, json=body)
    assert redeemed.status_code == 200
    assert redeemed.json()["free_currency"] == account["free_currency"] + coins
    assert client.patch("/me/currency", headers=headers, json=body).status_code == 400
    assert client.get("/me", headers=headers).json() == redeemed.json()


def test_existing_account_sets_dob_once_even_with_two_windows(isolated_test_accounts):
    client, headers, account = signed_in(isolated_test_accounts)
    with transaction() as cursor:
        cursor.execute("UPDATE Users SET Dob=NULL WHERE id=%s", (account["id"],))

    assert client.get("/me/dob").status_code == 401
    missing = client.get("/me/dob", headers=headers)
    assert missing.json() == {"dob": None}
    assert missing.headers["Cache-Control"] == "no-store"
    profile = client.get("/me", headers=headers).json()
    assert profile["needs_dob"] and not profile["can_access_shop"]
    assert client.patch("/me/dob", json={"dob": "2001-02-29"}, headers=headers).status_code == 422
    assert client.patch("/me/dob", json={"dob": "2000-01-01"}).status_code == 401
    def save(dob):
        return client.patch("/me/dob", json={"dob": dob}, headers=headers)

    with ThreadPoolExecutor(2) as pool:
        results = list(pool.map(save, ["2000-01-01", "2020-01-01"]))
    assert sorted(r.status_code for r in results) == [200, 409]
    saved = client.get("/me", headers=headers).json()
    assert not saved["needs_dob"] and "dob" not in {name.lower() for name in saved}
    assert saved["can_access_shop"] == (results[0].status_code == 200)
    assert save("2002-01-01").status_code == 409
    expected = "2000-01-01" if results[0].status_code == 200 else "2020-01-01"
    assert client.get("/me/dob", headers=headers).json() == {"dob": expected}


def test_restricted_accounts_cannot_spend_and_adult_can_buy_pass(isolated_test_accounts):
    client, headers, account = signed_in(isolated_test_accounts)
    purchases = [
        {"transaction_type": "gamepass", "has_gamepass": True},
        {"transaction_type": "currency", "currency_type": "paid", "count": 100},
        {"transaction_type": "item", "item_id": 1, "currency_type": "paid", "price": 1, "count": 1},
        {"transaction_type": "item", "item_id": 1, "currency_type": "free", "price": 1, "count": 1},
    ]
    with transaction() as cursor:
        cursor.execute("UPDATE Currency SET count=5000 WHERE u_id=%s", (account["id"],))
    for dob in (None, "2020-01-01"):
        with transaction() as cursor:
            cursor.execute("UPDATE Users SET Dob=%s WHERE id=%s", (dob, account["id"]))
        before = client.get("/me", headers=headers).json()
        for body in purchases:
            assert client.patch("/me/currency", headers=headers, json=body).status_code == 403
        for count in (1, 12):
            response = client.post("/me/summon", headers=headers, json={"count": count})
            assert response.status_code == (403 if dob is None else 409)
        assert client.get("/me", headers=headers).json() == before
    with transaction() as cursor:
        cursor.execute("UPDATE Users SET Dob='2000-01-01' WHERE id=%s", (account["id"],))
    accepted = client.patch("/me/currency", headers=headers, json=purchases[0])
    assert accepted.status_code == 200 and accepted.json()["gamepass"]

def test_minor_spends_only_earned_gems_once_with_competing_pulls(isolated_test_accounts):
    client, headers, account = signed_in(isolated_test_accounts)
    uid = account["id"]
    with transaction() as cursor:
        cursor.execute("UPDATE Users SET Dob='2016-01-01' WHERE id=%s", (uid,))
        cursor.execute("UPDATE Currency SET count=500 WHERE u_id=%s AND Type='paid'", (uid,))
        cursor.execute("INSERT INTO Currency (Type,count,u_id) VALUES ('earned_gems',100,%s)", (uid,))
    with ThreadPoolExecutor(2) as pool:
        responses = list(pool.map(lambda _: client.post("/me/summon", headers=headers, json={"count": 1}), range(2)))
    assert sorted(r.status_code for r in responses) == [200, 409]
    saved = client.get("/me", headers=headers).json()
    assert saved["can_summon"] and not saved["can_access_shop"]
    assert (saved["earned_gems"], saved["paid_currency"]) == (0, 500)
    assert client.patch("/me/currency", headers=headers, json={
        "transaction_type":"currency", "currency_type":"earned_gems", "count":100,
    }).status_code == 422


def test_gamepass_grants_fixed_item_once_and_rejects_reset(isolated_test_accounts):
    client, headers, account = signed_in(isolated_test_accounts)
    purchase = {"transaction_type": "gamepass", "has_gamepass": True}
    with ThreadPoolExecutor(2) as pool:
        responses = list(pool.map(lambda _: client.patch("/me/currency", headers=headers, json=purchase), range(2)))
    assert all(r.status_code == 200 for r in responses)
    grants = [r.json()["gamepass_reward"] for r in responses if r.json()["gamepass_reward"]]
    assert grants == [{"id": 11, "name": "Health Fruit", "count": 5}]
    assert client.patch("/me/currency", headers=headers, json={**purchase, "has_gamepass": False}).status_code == 400
    profile = client.get("/me", headers=headers).json()
    assert profile["gamepass"]
    assert next(item["count"] for item in profile["items"] if item["i_id"] == 11) == 5


def test_missing_pass_item_rolls_back_entitlement(isolated_test_accounts, monkeypatch):
    from src import rewards
    client, headers, account = signed_in(isolated_test_accounts)
    monkeypatch.setattr(rewards, "GAMEPASS_REWARD_ITEM_ID", -999)
    purchase = {"transaction_type": "gamepass", "has_gamepass": True}
    assert client.patch("/me/currency", headers=headers, json=purchase).status_code == 503
    assert client.get("/me", headers=headers).json() == account
