extends CanvasLayer

signal consume_unit_type

var itemButton = preload("res://ui/itembutton.tscn")
var check = preload("res://ui/transaction_check.tscn")

@onready
var grid = $MarginContainer/ScrollContainer/ItemGrid

func refresh():
	for child in grid.get_children():
		child.queue_free()

func addItem(d: Dictionary):
	var item = itemButton.instantiate()
	item.item_dict = d
	item.pressed.connect(_pop_check)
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
		return
	
	#loop through and add each thing
	for item in PlayerData.items:
		addItem(item)

func _pop_check(item: Node) -> void:
	var c = check.instantiate()
	c.accept.connect(item.handle_consume)
	add_child(c)
