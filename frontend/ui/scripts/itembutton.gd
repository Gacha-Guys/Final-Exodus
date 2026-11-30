@tool
extends Control

signal pressed

const MAX_FONT_SIZE := 16
const MIN_FONT_SIZE := 8

var held := false

@export var item_name: String = "ItemName":
	set(value):
		item_name = value
		_update_label()

@export var item_count: int = 0:
	set(value):
		item_count = value
		_update_label()

@export var texture: Texture2D = null:
	set(value):
		texture = value
		if has_node("NinePatchRect/MarginContainer/TextureRect"):
			$NinePatchRect/MarginContainer/TextureRect.texture = texture


func _ready() -> void:
	# Give each button its own LabelSettings so resizing one doesn't resize all of them
	var label: Label = $itemLabel
	if label.label_settings and not Engine.is_editor_hint():
		label.label_settings = label.label_settings.duplicate()

	texture = texture
	_update_label.call_deferred()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.is_pressed():
			held = true
			$NinePatchRect.modulate = Color(1.1, 1.1, 1.1, 1.0)
		elif event.is_released():
			if held and Rect2(Vector2.ZERO, size).has_point(event.position):
				pressed.emit()
			held = false
			$NinePatchRect.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _update_label() -> void:
	if not has_node("itemLabel"):
		return
	var label: Label = $itemLabel
	label.text = item_name + " x" + str(item_count)
	_fit_text(label)


func _fit_text(label: Label) -> void:
	for font_size in range(MAX_FONT_SIZE, MIN_FONT_SIZE - 1, -1):
		_set_font_size(label, font_size)
		if label.get_line_count() <= label.get_visible_line_count():
			return


func _set_font_size(label: Label, font_size: int) -> void:
	if label.label_settings:
		label.label_settings.font_size = font_size
	else:
		label.add_theme_font_size_override("font_size", font_size)
