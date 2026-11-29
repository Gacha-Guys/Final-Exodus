extends Control

signal page_done

@export_multiline var content: String:
	set(value):
		content = value
		if is_node_ready():
			%Label.text = value





# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	%Next.pressed.connect(page_done.emit)
