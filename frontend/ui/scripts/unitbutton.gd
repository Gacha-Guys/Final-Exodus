@tool
extends Control

signal pressed(who: Node)

const MAX_FONT_SIZE := 16
const MIN_FONT_SIZE := 8

var held := false

@export var unit_dict: Dictionary = {}:
	set(value):
		unit_dict = value
		if is_node_ready():
			_refresh()


func _ready() -> void:
	var label: Label = $unitLabel

	if label.label_settings and not Engine.is_editor_hint():
		label.label_settings = label.label_settings.duplicate()

	label.resized.connect(_fit_text.bind(label))
	_refresh()


func _refresh() -> void:
	if unit_dict.is_empty():
		return

	var unit_name: String = unit_dict.get("name", "")
	var unit_id: int = int(unit_dict.get("id", 0))

	$NinePatchRect/MarginContainer/TextureRect.texture = Art.get_unit_icon(unit_name)

	var label: Label = $unitLabel
	label.text = unit_name
	_fit_text(label)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.is_pressed():
			held = true
			$NinePatchRect.modulate = Color(1.1, 1.1, 1.1, 1.0)

		elif event.is_released():
			if held and Rect2(Vector2.ZERO, size).has_point(event.position):
				_on_click()

			held = false
			$NinePatchRect.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _fit_text(label: Label) -> void:
	if not label.is_inside_tree():
		return

	for font_size in range(MAX_FONT_SIZE, MIN_FONT_SIZE - 1, -1):
		_set_font_size(label, font_size)

		if label.get_line_count() <= label.get_visible_line_count():
			return


func _set_font_size(label: Label, font_size: int) -> void:
	if label.label_settings:
		label.label_settings.font_size = font_size
	else:
		label.add_theme_font_size_override("font_size", font_size)


func _on_click() -> void:
	if unit_dict.is_empty():
		return

	pressed.emit(self)
