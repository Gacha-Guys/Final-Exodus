extends CanvasLayer

signal accept


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	%Yes.pressed.connect(_on_click.bind(accept))
	%No.pressed.connect(_on_click)
	

func _on_click(s: Signal = Signal()) -> void:
	if not s.is_null():
		s.emit()
	queue_free()
