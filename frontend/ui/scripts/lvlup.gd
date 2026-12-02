@tool
extends Control



@export var n: String:
	set(value):
		n = value;
		if is_node_ready():
			%Name.text =value

@export var dXP: int:
	set(value):
		dXP = value
		if is_node_ready():
			%DeltaXP.text = "        +" + str(value) + " XP" 

@export var lvl: int:
	set(value):
		lvl = value
		if is_node_ready():
			%Level.text = "LVL: " + str(lvl) + _compute_spaces(2 - str(lvl).length())

@export var modulate_bg: bool = false:
	set(value):
		modulate_bg = value
		if is_node_ready():
			_apply_bg()


@export var top: bool = false: 
	set(value):
		top = value
		if is_node_ready():
			_apply_bg()

@export var bottom: bool = false:
	set(value):
		bottom = value
		if is_node_ready():
			_apply_bg()

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


func _apply_bg() -> void:
	var sbf: StyleBoxFlat = StyleBoxFlat.new()
	sbf.bg_color = Color("0e1a33").lerp(Color("1b2d55"), 0.3) if modulate_bg else Color("0e1a33").lerp(Color("1b2d55"), 0.7)
	if top:
		sbf.corner_radius_top_left = 15
		sbf.corner_radius_top_right = 15	
	if bottom:
		sbf.corner_radius_bottom_left = 15
		sbf.corner_radius_bottom_right = 15	
	%BG.add_theme_stylebox_override("panel", sbf)


func _compute_spaces(d) -> String:
	var l = d + 10
	var s = ""
	for i in l:
		s = s + " "
	return s
