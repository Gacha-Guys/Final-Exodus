extends CanvasLayer

signal unit_selected(unit_dict: Dictionary)

var unitButton = preload("res://ui/unitbutton.tscn")
var unitWindow = preload("res://scenes/units/unit_window.tscn")

@onready var grid = $MarginContainer/ScrollContainer/UnitGrid
@onready var units_container = $MarginContainer

func refresh() -> void:
	for child in grid.get_children():
		child.queue_free()


func addUnit(d: Dictionary) -> void:
	var unit = unitButton.instantiate()
	unit.unit_dict = d
	unit.pressed.connect(_on_unit_pressed)
	grid.add_child(unit)


func _ready() -> void:
	PlayerData.units_success.connect(_build_units)
	_build_units()


func _build_units() -> void:
	if grid.get_child_count() > 0:
		refresh()

	if PlayerData.units.is_empty():
		print("There are no units")
		return

	for unit in PlayerData.units:
		addUnit(unit)


func _on_unit_pressed(button: Node) -> void:
	var selected_unit: Dictionary = button.unit_dict
	unit_selected.emit(selected_unit)

	units_container.hide()

	var window = unitWindow.instantiate()
	window.unit_dict = selected_unit

	window.back_requested.connect(_on_back_requested)

	add_child(window)


func _on_back_requested(window: Node) -> void:
	units_container.show()
	window.queue_free()
