@tool
extends Control

const itemButton = preload("res://ui/itembutton.tscn")

@export var reward_dict: Dictionary = {}:
	set(value):
		reward_dict = value
		if is_node_ready():
			if %ItemGrid.get_child_count() > 0:
				_refresh(%ItemGrid)
			for id in reward_dict:
				var reward = reward_dict[id]
				_addItem(reward["name"], reward["count"], Art.get_item_icon(reward["name"]), %ItemGrid)



func _addItem(name: String, count: int, texture: Texture2D, grid: GridContainer):
	var item = itemButton.instantiate()
	item.item_name = name
	item.item_count = count
	item.texture = texture
	grid.add_child(item)
	
	
func _refresh(grid: GridContainer):
	for child in grid.get_children():
		child.queue_free()
	
