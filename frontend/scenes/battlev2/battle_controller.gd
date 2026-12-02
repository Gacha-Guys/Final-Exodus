class_name BattleEngine
extends Node


var TURN: int = 0
var SEED: String = ""
var units: Array[Unit]
var enemies: Array[Unit]

func send_state(units: Array[Unit], enemies: Array[Unit], seed: int, turn: int):
	var http := HTTPRequest.new()
	http.timeout = 6.0
	http.max_redirects = 0
	http.body_size_limit = 524288
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var payload = {
		"body": {
			"units": [],
			"enemies": []
		},
		"data": {
			"seed": seed,
			"turn": turn
		}
	}
	for u in units:
		payload["body"]["units"].append(u.toDict())
	for e in enemies:
		payload["body"]["enemies"].append(e.toDict())
	var err := http.request("http://127.0.0.1:22567/calculate", headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		http.queue_free()
		return {}
	var response = await http.request_completed
	http.queue_free()
	
	if response[0] != HTTPRequest.RESULT_SUCCESS or response[1] != 200:
		return {}
	var parsed = JSON.parse_string(response[3].get_string_from_utf8())
	return parsed if parsed is Dictionary else {}

func startBattle(stage_id: int) -> Dictionary:
	# Tell server we want to initialize a battle and get the stage/party information.
	var response = await GameSession.request("/battles/init", HTTPClient.METHOD_POST, {stage_id=stage_id})
	if not response.ok:
		return {}
	SEED = response["data"]["seed"]
	TURN = 0

	for u in response["data"]["state"]["units"]:
		units.append(Unit.new(u))
	for u in response["data"]["state"]["enemies"]:
		enemies.append(Unit.new(u))
	return {
		"units": units,
		"enemies": enemies
	}

# 1: Basic
# 2: Special
# 3: Guard/Pass
func doMove(unit_index: int, move_type: int):
	for u in units:
		if u.index == unit_index:
			u.move_type = move_type
			return
	push_error("Unable to find unit of index ", unit_index)

func finishTurn() -> Dictionary:
	# Keep the last confirmed party until both services accept the turn.
	var prediction: Dictionary = await send_state(units, enemies, int(SEED), TURN)
	if not prediction.has("units") or not prediction.has("enemies"):
		return {}
	var response = await GameSession.request("/battles/submit_turn", HTTPClient.METHOD_POST, prediction)
	if not response.ok:
		return {}
	var confirmed: Dictionary = response.data.state
	var unit_actions := []
	var enemy_actions := []
	for i in units.size():
		var next_unit := Unit.new(confirmed.units[i])
		unit_actions.append(Action.new(next_unit.move_type, next_unit.target, units[i].health - next_unit.health, next_unit.dealt))
		units[i] = next_unit
	for i in enemies.size():
		var next_enemy := Unit.new(confirmed.enemies[i])
		enemy_actions.append(Action.new(next_enemy.move_type, next_enemy.target, enemies[i].health - next_enemy.health, next_enemy.dealt))
		enemies[i] = next_enemy
	TURN = int(response.data.turn)
	return {"delta": {"units": unit_actions, "enemies": enemy_actions}}

func phase() -> GamePhase.Phase:
	if enemies[0].health == 0:
		return GamePhase.Phase.WIN
	var count := 0
	for unit in units:
		if unit.health == 0:
			count = count + 1
	if count == 3:
		return GamePhase.Phase.LOSE
	return GamePhase.Phase.ONGOING


func get_enemy_name() -> String:
	if enemies.is_empty():
		return ""
	return enemies[0].name
