extends CanvasLayer


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	%Chap1.pressed.connect(_chapter_one)
	pass # Replace with function body.



func _chapter_one() -> void:
	get_tree().change_scene_to_file("res://scenes/story/chapter1/chapter1.tscn")
