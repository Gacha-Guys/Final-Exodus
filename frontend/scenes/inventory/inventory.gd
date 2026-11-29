extends CanvasLayer

var itemButton = preload("res://ui/itembutton.tscn")
var texture = preload("res://assets/gem.png") # Remove this with actual implementation

@onready
var grid = $MarginContainer/ScrollContainer/ItemGrid

func refresh():
	for child in grid.get_children():
		child.queue_free()

func addItem(name: String, count: int, texture: Texture2D):
	var item = itemButton.instantiate()
	item.item_name = name
	item.item_count = count
	item.texture = texture
	grid.add_child(item)

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	PlayerData.items_success.connect(_build_inventory)
	_build_inventory()
	# Remove this loop with actual implementation
#	for i in range(100):
#		addItem("Test", i, texture)

func _test() -> void:
	if grid.get_child_count() > 0:
		for child in grid.get_children():
			child.queue_free()
	
	for i in range(100):
		addItem("Test", i, texture)

func _build_inventory() -> void:
	#Clear the inventory before
	if grid.get_child_count() > 0:
		for child in grid.get_children():
			child.queue_free()
			
	#if it is empty blow up
	if PlayerData.items.is_empty():
		print("Yo there is nothing here")
		return
	
	#loop through and add each thing
	for item in PlayerData.items:
		addItem(item["name"], item["count"], Art.get_texture(item["i_id"]))
