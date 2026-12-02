"""Exercise the current summon pool, inventory writes and transaction boundary."""
from unittest.mock import MagicMock, Mock

import pytest
from fastapi import HTTPException

from src import Gacha, banner, game_store


@pytest.mark.parametrize("draw,kind,expected_id", [
    (1, "item", 23), (95, "item", 23),
    (96, "character", 8), (100, "character", 8),
])
def test_banner_boundaries(monkeypatch, draw, kind, expected_id):
    # Category uses a 1..100 draw. Items use a second draw from the catalog.
    monkeypatch.setattr(banner.random, "randint", lambda lo, hi: draw if hi == 100 else hi)
    monkeypatch.setattr(banner.random, "choice", lambda choices: choices[-1])
    assert banner.roll(1, [7, 8], []) == [[expected_id, kind]]


@pytest.mark.parametrize("available,owned", [([], []), ([7], [7])])
def test_character_roll_without_an_available_unit_falls_back_to_item(monkeypatch, available, owned):
    monkeypatch.setattr(banner.random, "randint", lambda lo, hi: hi)
    assert banner.roll(1, available, owned) == [[23, "item"]]


def test_multi_pull_does_not_duplicate_characters(monkeypatch):
    monkeypatch.setattr(banner.random, "randint", lambda lo, hi: hi)
    assert banner.roll(2, [7], []) == [[7, "character"], [23, "item"]]


def test_catalog_loads_names_and_only_playable_character_ids(monkeypatch):
    monkeypatch.setattr(Gacha, "CACHE", {})
    cursor = Mock()
    cursor.fetchall.side_effect = [
        [{"id": 7, "name": "Knight"}, {"id": 8, "name": "Enemy"}],
        [{"id": 7}], [{"id": 1, "name": "Potion"}],
    ]
    Gacha.load_cache(cursor)
    Gacha.load_cache(cursor)
    assert cursor.execute.call_count == 3
    assert "is_enemy=0" in cursor.execute.call_args_list[1].args[0]
    assert Gacha.CACHE["data"]["valid_characters"] == [7]
    assert Gacha.get_name("character", 7) == "Knight"
    assert Gacha.get_name("item", 1) == "Potion"


def test_failed_catalog_read_can_be_retried(monkeypatch):
    monkeypatch.setattr(Gacha, "CACHE", {})
    cursor = Mock()
    cursor.fetchall.side_effect = OSError("read interrupted")
    with pytest.raises(OSError):
        Gacha.load_cache(cursor)
    assert "data" not in Gacha.CACHE


def test_inventory_awards_bind_owner_and_stack_repeat_items():
    cursor = Mock()
    Gacha.award_results(cursor, 42, [[7, "character"], [1, "item"], [1, "item"]])
    character_write, item_write = cursor.executemany.call_args_list
    assert character_write.args[0].startswith("INSERT INTO C_owned")
    assert character_write.args[1] == [(42, 7)]
    assert item_write.args[0].startswith("INSERT INTO I_owned")
    assert "ON DUPLICATE KEY UPDATE" in item_write.args[0]
    assert item_write.args[1] == [(42, 1, 2)]


@pytest.mark.parametrize("failure", ["read", "write", "missing_item", "commit", None])
def test_summon_commits_only_a_complete_award(monkeypatch, failure):
    db = MagicMock()
    cursor = db.cursor.return_value.__enter__.return_value
    monkeypatch.setenv("FINAL_EXODUS_STORAGE_PROFILE", "local-demo")
    monkeypatch.setenv("FINAL_EXODUS_DB_HOST", "localhost")
    monkeypatch.setenv("FINAL_EXODUS_DB", "final_exodus_tyler_demo")
    monkeypatch.setattr(game_store.database, "connect", lambda: db)
    monkeypatch.setattr(Gacha, "authenticate", lambda cursor, token: 42)
    spend = Mock()
    monkeypatch.setattr(Gacha, "spend_summon_gems", spend)
    monkeypatch.setattr(Gacha, "CACHE", {"data": {
        "valid_characters": [], "characters": {}, "items": {1: "Potion"},
    }})
    monkeypatch.setattr(Gacha, "roll", lambda count, valid, owned: [[2 if failure == "missing_item" else 1, "item"]])
    cursor.fetchall.return_value = []
    if failure == "read":
        cursor.execute.side_effect = OSError()
    if failure == "write":
        cursor.executemany.side_effect = OSError()
    if failure == "commit":
        db.commit.side_effect = OSError()
    if failure:
        with pytest.raises(HTTPException) as error:
            Gacha.summon(Gacha.Pull(count=1), "test")
        assert error.value.status_code == 503
        db.rollback.assert_called_once()
    else:
        assert Gacha.summon(Gacha.Pull(count=1), "test") == {
            "results": [{"name": "Potion", "type": "item", "id": 1}]
        }
        db.commit.assert_called_once()
        db.rollback.assert_not_called()
    spend.assert_called_once_with(cursor, 42, 100)
    db.cursor.return_value.__exit__.assert_called_once()
    db.close.assert_called_once()
