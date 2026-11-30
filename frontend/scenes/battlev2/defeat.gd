extends Control


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	%TryAgain.pressed.connect(_again)


func _again() -> void:
	if GameSession.token.is_empty():
		GameSession.notice = "Log in to start or resume a battle."
		get_tree().change_scene_to_file("res://scenes/account/title_screen.tscn")
		return
	get_tree().change_scene_to_file("res://scenes/battlev2/battlev2.tscn")
