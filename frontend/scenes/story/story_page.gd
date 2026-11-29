extends Control

signal page_done


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	%Next.pressed.connect(page_done.emit)
