@tool
extends Control

@export var Name: String = "?":
	set(value):
		Name = value
		if has_node("NinePatchRect/MarginContainer/Name"):
			$NinePatchRect/MarginContainer/Name.text = value
			
@export var Health: int = 0:
	set(value):
		Health = value
		if has_node("NinePatchRect/MarginContainer2/Health"):
			$NinePatchRect/MarginContainer2/Health.text = "HP: " + str(value) + "/" + str(maxHealth)

@export var maxHealth: int = 0:
	set(value):
		maxHealth = value
		if has_node("NinePatchRect/MarginContainer2/Health"):
			$NinePatchRect/MarginContainer2/Health.text = "HP: " + str(value) + "/" + str(maxHealth)

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$NinePatchRect/MarginContainer/Name.text = Name
	$NinePatchRect/MarginContainer2/Health.text = str(Health)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
