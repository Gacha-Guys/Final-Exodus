extends Control

var battleEngine = BattleEngine.new()

#func _ready():
#    $AttackButton.pressed.connect(_on_move_pressed.bind(0))
#    $SpecialButton.pressed.connect(_on_move_pressed.bind(1))
#    $GuardButton.pressed.connect(_on_move_pressed.bind(2))

var t: int = 0

var u1: Array[Button]
var u2: Array[Button]
var u3: Array[Button]

var alive: int = 3

var u1StartPos: Vector2
var u2StartPos: Vector2
var u3StartPos: Vector2
var eStartPos: Vector2

func disableGroup(b: Array[Button]):
	for but in b:
		but.disabled = true

func enableGroup(b: Array[Button]):
	for but in b:
		but.disabled = false

func _on_move_pressed(unit_index: int, move_type: int):
	print("Unit ", unit_index, " doing ", move_type)
	match unit_index:
		0:
			disableGroup(u1)
			if move_type != 2:
				$Unit1.play("attack")
				var tween = create_tween()
				tween.tween_property($Unit1, "position", u1StartPos + Vector2(32, 0), 0.3)
			else:
				$Unit1.statusPopup("GUARD")
		1:
			disableGroup(u2)
			if move_type != 2:
				$Unit2.play("attack")
				var tween = create_tween()
				tween.tween_property($Unit2, "position", u2StartPos + Vector2(32, 0), 0.3)
			else:
				$Unit2.statusPopup("GUARD")
		2:
			disableGroup(u3)
			if move_type != 2:
				$Unit3.play("attack")
				var tween = create_tween()
				tween.tween_property($Unit3, "position", u3StartPos + Vector2(32, 0), 0.3)
			else:
				$Unit3.statusPopup("GUARD")
	battleEngine.doMove(unit_index, move_type)
	t += 1
	if (t >= alive):
		t = 0
		var state = await battleEngine.finishTurn()
		if state.is_empty():
			show_battle_error()
			return
		if (state["delta"]["enemies"][0].move_type == 2):
			$Enemy.statusPopup("GUARD")
		var sprites := [$Unit1, $Unit2, $Unit3]
		for i in sprites.size():
			var unit = sprites[i]
			if state["delta"]["units"][i].move_type == -1:
				continue
			if state["delta"]["units"][i].move_type != 2:
				var tween = create_tween()
				tween.tween_property(unit, "position", eStartPos - Vector2(64, 0), 0.3)
				await tween.finished

				var return_tween = create_tween()
				if unit == $Unit1:
					print(state["delta"]["units"][0].dealt)
					$Enemy.statusPopup(str(state["delta"]["units"][0].dealt))
					return_tween.tween_property(unit, "position", u1StartPos, 0.3)
				if unit == $Unit2:
					print(state["delta"]["units"][1].dealt)
					$Enemy.statusPopup(str(state["delta"]["units"][1].dealt))
					return_tween.tween_property(unit, "position", u2StartPos, 0.3)
				if unit == $Unit3:
					print(state["delta"]["units"][2].dealt)
					$Enemy.statusPopup(str(state["delta"]["units"][2].dealt))
					return_tween.tween_property(unit, "position", u3StartPos, 0.3)
				await return_tween.finished
			unit.play("idle")
		
		if (state["delta"]["enemies"][0].move_type != 2 && state["delta"]["enemies"][0].move_type != -1):
			$Enemy.play("attack")
			var tween = create_tween()
			tween.tween_property($Enemy, "position", [u1StartPos, u2StartPos, u3StartPos][state["delta"]["enemies"][0].targetIndex] + Vector2(64, 0), 0.3)
			await tween.finished
			[$Unit1, $Unit2, $Unit3][state["delta"]["enemies"][0].targetIndex].statusPopup(str(state["delta"]["enemies"][0].dealt))
			[$GridContainer/Unitstatus, $GridContainer/Unitstatus2, $GridContainer/Unitstatus3][state["delta"]["enemies"][0].targetIndex].Health = ceili(battleEngine.units[state["delta"]["enemies"][0].targetIndex].health)
			tween = create_tween()
			tween.tween_property($Enemy, "position", eStartPos, 0.3)
			await tween.finished
			$Enemy.play("idle")
		
		var phase := battleEngine.phase()
		if phase != GamePhase.Phase.ONGOING:
			await _gameover_check(phase)
			return
		alive = 0
		if battleEngine.units[0].health > 0:
			enableGroup(u1)
			alive += 1
		else:
			$Unit1.visible = false
		if battleEngine.units[1].health > 0:
			enableGroup(u2)
			alive += 1
		else:
			$Unit2.visible = false
		if battleEngine.units[2].health > 0:
			enableGroup(u3)
			alive += 1
		else:
			$Unit3.visible = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	u1StartPos = $Unit1.position
	u2StartPos = $Unit2.position
	u3StartPos = $Unit3.position
	eStartPos = $Enemy.position
	$Enemy.flip_h = true

	
	$GridContainer/basic1.pressed.connect(_on_move_pressed.bind(0, 0))
	$GridContainer/basic2.pressed.connect(_on_move_pressed.bind(1, 0))
	$GridContainer/basic3.pressed.connect(_on_move_pressed.bind(2, 0))
	
	$GridContainer/special1.pressed.connect(_on_move_pressed.bind(0, 1))
	$GridContainer/special2.pressed.connect(_on_move_pressed.bind(1, 1))
	$GridContainer/special3.pressed.connect(_on_move_pressed.bind(2, 1))
	
	$GridContainer/guard1.pressed.connect(_on_move_pressed.bind(0, 2))
	$GridContainer/guard2.pressed.connect(_on_move_pressed.bind(1, 2))
	$GridContainer/guard3.pressed.connect(_on_move_pressed.bind(2, 2))
	
	
	u1 = [$GridContainer/basic1, $GridContainer/special1, $GridContainer/guard1]
	u2 = [$GridContainer/basic2, $GridContainer/special2, $GridContainer/guard2]
	u3 = [$GridContainer/basic3, $GridContainer/special3, $GridContainer/guard3]
	
	$Unit1.play("idle")
	$Unit2.play("idle")
	$Unit3.play("idle")
	$Enemy.play("idle")
	
	
	add_child(battleEngine)
	disableGroup(u1)
	disableGroup(u2)
	disableGroup(u3)
	if not PlayerData.stage:
		PlayerData.set_stage(1)
	var initial = await battleEngine.startBattle(PlayerData.stage)
	if initial.is_empty():
		show_battle_error()
		return
	print("Ready!")
	enableGroup(u1)
	enableGroup(u2)
	enableGroup(u3)
	$GridContainer/Unitstatus.Name = initial["units"][0].name
	$GridContainer/Unitstatus2.Name = initial["units"][1].name
	$GridContainer/Unitstatus3.Name = initial["units"][2].name
	
	$GridContainer/Unitstatus.Health = initial["units"][0].health
	$GridContainer/Unitstatus2.Health = initial["units"][1].health
	$GridContainer/Unitstatus3.Health = initial["units"][2].health
	
	$GridContainer/Unitstatus.maxHealth = initial["units"][0].health
	$GridContainer/Unitstatus2.maxHealth = initial["units"][1].health
	$GridContainer/Unitstatus3.maxHealth = initial["units"][2].health
	
	"""
	var response = await GameSession.request("/battles/init", HTTPClient.METHOD_POST, {stage_id=1})
	print(response)
	
	var SEED = int(response["data"]["seed"])
	var turn = 0
	
	var units: Array[Unit] = []
	var enemies: Array[Unit] = []
	for u in response["data"]["state"]["units"]:
		units.append(Unit.new(u))
	units[0].move_type = 0
	units[1].move_type = 2
	units[2].move_type = 2
	
	for u in response["data"]["state"]["enemies"]:
		enemies.append(Unit.new(u))
	
	response = await send_state(units, enemies, SEED, turn)
	print("\nClient Calculated State:")
	print(response)
	
	print("\nServer Response:")
	var payload = {"units": response["units"], "enemies": response["enemies"]}
	response = await GameSession.request("/battles/submit_turn", HTTPClient.METHOD_POST, payload)
	print(response)
	"""
	
	
	"""
	var response = await GameSession.request("/battles/init", HTTPClient.METHOD_POST)
	print(response)
	response = await GameSession.request("/battles/query", HTTPClient.METHOD_POST, {index=0, unitid=1, move_type=0})
	print(response)
	response = await GameSession.request("/battles/query", HTTPClient.METHOD_POST, {index=0, unitid=1, move_type=0})
	print(response)
	response = await GameSession.request("/battles/end_query", HTTPClient.METHOD_POST, {turn=1})
	print(response)
	"""


func show_battle_error() -> void:
	if not is_inside_tree() or GameSession.token.is_empty():
		return
	var dialog := AcceptDialog.new()
	dialog.title = "Battle interrupted"
	dialog.dialog_text = "The battle server could not finish this request. Restart this stage to try again."
	dialog.ok_button_text = "Restart stage"
	add_child(dialog)
	dialog.confirmed.connect(get_tree().reload_current_scene)
	dialog.canceled.connect(get_tree().reload_current_scene)
	dialog.popup_centered()

func _gameover_check(phase: GamePhase.Phase) -> void:
	match phase:
			GamePhase.Phase.WIN:
				await _onWin()
			GamePhase.Phase.LOSE:
				_onLose()



func _onWin() -> void:
	print("So I gotta switch the scene to victory and process battle rewards")
	
	#process rewards
	# giveXP returns (name, dXP, lvl) ||| takes in u_id
			# u_id gives player info along with the team which can be leveled
	# giveRewards returns items gained (name, id, count) -> for rewards scree
			# takes u_id and level_key, beam items into u_id and use it by level_key
	var rewards = await _give_rewards()
	var dXP = await _giveXP()
	GameSession.refresh_account()

	#pass values into victory
	var victory = preload("res://scenes/battlev2/victory.tscn").instantiate()
	victory.dXP = dXP
	victory.rewards = rewards
	victory.enemy_name = battleEngine.get_enemy_name()
	get_tree().change_scene_to_node(victory)


func _onLose() -> void:
	get_tree().change_scene_to_file("res://scenes/battlev2/defeat.tscn")
	
	
	
	
func _giveXP() -> Dictionary:
	var result = await GameSession.request("/battles/lvlup", HTTPClient.METHOD_POST)
	if not result.ok:
		print("yeah something blew up")
		print(result.err)
		return {}
	return result.data
	
func _give_rewards() -> Dictionary:
	var result = await GameSession.request("/battles/rewards", HTTPClient.METHOD_POST)
	if not result.ok:
		print("yeah it blew up")
		print(result.err)
		return {}
	return result.data
	
	
func _give_gems() -> void:
	var result = await GameSession.request("/me/currency", HTTPClient.METHOD_PATCH, {"transaction_type": "currency", "count": 5, "currency_type": "paid"})
	if not result.ok:
		print("yeah it blew up")
		print(result.err)
