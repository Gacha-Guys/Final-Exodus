extends Control


@export var dXP: Dictionary:
	set(value):
		dXP = value


@export var rewards: Dictionary:
	set(value):
		rewards = value


@export var enemy_name: String:
	set(value):
		enemy_name = value
		if is_node_ready():
			%YouBeat.text = "congratuations, your team beat " + enemy_name





# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	enemy_name = enemy_name
	var lvlup_arr = [%Lvlup1, %Lvlup2, %Lvlup3, %LvlupPlayer]
	_set_lvlup(lvlup_arr)
	%Rewards.reward_dict = rewards
	%Continue.pressed.connect(_on_continue)
	
	
func _set_lvlup(arr) -> void:
	var i = 0
	for id in dXP:
		var lvlup = arr[i]
		lvlup.modulate_bg = i % 2 == 0
		lvlup.top = i == 0
		lvlup.bottom = i == 3
		lvlup.n = dXP[id]["name"]
		lvlup.dXP = dXP[id]["xp"]
		lvlup.lvl = dXP[id]["lvl"]
		i = i + 1

	
func _on_continue() -> void:
	get_tree().change_scene_to_file("res://scenes/story/chapter1/chapter1.tscn")
