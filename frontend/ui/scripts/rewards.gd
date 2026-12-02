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
				_addItem(reward_dict[id], %ItemGrid)



func _addItem(d: Dictionary, grid: GridContainer):
	var item = itemButton.instantiate()
	item.item_dict = d
	grid.add_child(item)
	
	
func _refresh(grid: GridContainer):
	for child in grid.get_children():
		child.queue_free()
	
