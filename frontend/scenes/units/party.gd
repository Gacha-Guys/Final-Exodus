extends CanvasLayer

signal unit_selected(unit_dict: Dictionary)

@export var challenger_id: int:
	set(value):
		challenger_id = value

var unitButton = preload("res://ui/unitbutton.tscn")
var unitWindow = preload("res://scenes/units/unit_window.tscn")

@onready var grid = $MarginContainer/ScrollContainer/UnitGrid
@onready var units_container = $MarginContainer

func refresh() -> void:
	for child in grid.get_children():
		child.queue_free()


func addUnit(d: Dictionary) -> void:
	if d["in_team"] == 0:
		return
	var unit = unitButton.instantiate()
	unit.unit_dict = d
	unit.pressed.connect(_on_unit_pressed.bind(d))
	grid.add_child(unit)


func _ready() -> void:
	_build_units()


func _build_units() -> void:
	if grid.get_child_count() > 0:
		refresh()

	if PlayerData.units.is_empty():
		print("There are no units")
		return

	for unit in PlayerData.units:
		addUnit(unit)


func _on_unit_pressed(who: Node, d: Dictionary) -> void:
	hide()
	var result = await GameSession.request("/me/team", HTTPClient.METHOD_PATCH, {"replace_id": d["id"], "challenger_id": challenger_id})
	if not result.ok:
		print("something went wrong w/ team")
		print(result)
		return
	var refresh = await GameSession.refresh_account()
	if not refresh.ok:
		print("team refresh went wrong")
	# request /me/item, body: item_id, unit_id, type, onUse
	queue_free()


func _on_back_requested(window: Node) -> void:
	units_container.show()
	window.queue_free()
