# The functions regarding dynamic front size and placement are AI generated
@tool
extends Control

signal pressed(who: Node)
signal to_units

const MAX_FONT_SIZE := 16
const MIN_FONT_SIZE := 8

var held := false

@export var item_dict: Dictionary = {}:
	set(value):
		item_dict = value
		if is_node_ready():
			_refresh()


func _ready() -> void:
	var label: Label = $itemLabel
	if label.label_settings and not Engine.is_editor_hint():
		label.label_settings = label.label_settings.duplicate()
	# Re-fit whenever layout changes the label's size (e.g. the GridContainer sorting)
	label.resized.connect(_fit_text.bind(label))
	_refresh()


func _refresh() -> void:
	if item_dict.is_empty():
		return
	var item_name: String = item_dict.get("name", "")
	$NinePatchRect/MarginContainer/TextureRect.texture = Art.get_item_icon(item_name)
	var label: Label = $itemLabel
	label.text = "%s x%d" % [item_name, int(item_dict.get("count", 0))]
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
	# Rewards don't have a "type", so they aren't clickable
	if "type" not in item_dict:
		return
	pressed.emit(self)


func handle_consume() -> void:
	if item_dict["type"] == "coin":
		_use_coin_bag()
	else:
		to_units.emit()


func power_up(u: Dictionary) -> void:
	var result: Dictionary = await GameSession.request("/me/item", HTTPClient.METHOD_PATCH, {"unit_id": u["id"], "item_id": item_dict["i_id"], "item_type": item_dict["type"], "on_use": item_dict["on_use"], "level": u["level"], "xp": u["exp"]}, true)
	if not result.ok:
		print("something went wrong w/ item")
		print(result)
		return
	var refresh = await GameSession.refresh_account()
	if not refresh.ok:
		print("item refresh went wrong")
	# request /me/item, body: item_id, unit_id, type, onUse

func _use_coin_bag() -> void:
	var result: Dictionary = await GameSession.request("/me/currency", HTTPClient.METHOD_PATCH, {"transaction_type": "currency", "count": item_dict["on_use"], "currency_type": "free", "item_id": item_dict["i_id"]}, true)
	if not result.ok:
		print("something went wrong w/ coin purse")
		print(result)
		return
	var refresh = await GameSession.refresh_account()
	if not refresh.ok:
		print("coin purse refresh went wrong")
