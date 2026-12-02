"""Values sent by the local calculator must survive validation and server replay."""
from dataclasses import asdict
from pathlib import Path
from runpy import run_path

import pytest

from src import battleengine
from src.battle_routes_v2 import State


@pytest.mark.parametrize("move,damage", [(0, 6.6), (1, 24.2)])
def test_fractional_battle_turn_round_trip(move, damage):
    local = run_path(str(Path(__file__).resolve().parents[2] / "frontend/python/battleengine.py"))
    fighter = dict(id=1, name="Guard", index=0, health=110, attack=22, defense=11,
                   speed=11, level=1, experience=0, multiplier=1, move_type=move,
                   target=-1, dealt=0)
    enemy = dict(fighter, id=-1, name="Opponent", health=132)
    initial = {"units": [fighter], "enemies": [enemy]}
    calculated = {key: [local["Unit"](**rows[0])] for key, rows in initial.items()}
    local["advanceState"](calculated, 1, 0)
    submitted = State.model_validate({key: [asdict(rows[0])] for key, rows in calculated.items()})
    assert submitted.units[0].dealt == pytest.approx(damage)
    authoritative = State.model_validate(initial)
    battleengine.advanceState({"units": authoritative.units, "enemies": authoritative.enemies}, 1, 0)
    assert submitted == authoritative
