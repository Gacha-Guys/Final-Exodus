extends Control

signal page_done


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	%Next.pressed.connect(page_done.emit)
	%Back.pressed.connect(_cleanup)
	
func _cleanup() -> void:
	queue_free()
	get_tree().change_scene_to_file("res://scenes/hub/hub.tscn")
