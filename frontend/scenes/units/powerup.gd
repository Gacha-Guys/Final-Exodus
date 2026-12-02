extends CanvasLayer

signal consume_unit_type

var itemButton = preload("res://ui/itembutton.tscn")
var check = preload("res://ui/transaction_check.tscn")


@export var unit_d: Dictionary = {}:
	set(value):
		unit_d = value

@onready
var grid = $MarginContainer/ScrollContainer/ItemGrid

func refresh():
	for child in grid.get_children():
		child.queue_free()

func addItem(d: Dictionary):
	if d["type"] == "coin":
		return
	var item = itemButton.instantiate()
	item.item_dict = d
	item.pressed.connect(_handle_click.bind(item))
	item.to_units.connect(consume_unit_type.emit)
	grid.add_child(item)

func _ready() -> void:
	PlayerData.items_success.connect(_build_inventory)
	_build_inventory()


func _build_inventory() -> void:
	#Clear the inventory before
	if grid.get_child_count() > 0:
		refresh()

	#if it is empty blow up
	if PlayerData.items.is_empty():
		print("Yo there is nothing here")
		queue_free()
		return
	
	#loop through and add each thing
	for item in PlayerData.items:
		addItem(item)

func _handle_click(who: Node, item: Node) -> void:
	hide()
	item.power_up(unit_d)
	queue_free()
