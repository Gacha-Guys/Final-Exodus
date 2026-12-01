extends Control

var unit_dict: Dictionary = {}

signal back_requested(window: Node)

@onready var back_button: Control = $GridContainer/MarginContainer/GridContainer/GridContainer/Back
@onready var icon: TextureRect = $GridContainer/Icon
@onready var name_label: Label = $GridContainer/MarginContainer/GridContainer/Name
@onready var lvl_label: Label = $GridContainer/MarginContainer/GridContainer/Lvl
@onready var hp_label: Label = $GridContainer/MarginContainer/GridContainer/HP
@onready var atk_label: Label = $GridContainer/MarginContainer/GridContainer/ATK
@onready var def_label: Label = $GridContainer/MarginContainer/GridContainer/DEF
@onready var spd_label: Label = $GridContainer/MarginContainer/GridContainer/SPD


func _ready() -> void:
	back_button.pressed.connect(_on_back_pressed)
	_refresh()

func _on_back_pressed() -> void:
	back_requested.emit(self)

func _refresh() -> void:
	if unit_dict.is_empty():
		return

	var unit_name: String = unit_dict.get("name", "")

	name_label.text = unit_name
	lvl_label.text = "Lv. %d" % int(unit_dict.get("level", 0))
	icon.texture = Art.get_unit_icon(unit_name)

	var level = int(unit_dict.get("level", 0))

	var hp = (unit_dict.get("health", 0)) + int(unit_dict.get("healthUp", 0)) * level * int(unit_dict.get("multiplier"))
	var atk = (unit_dict.get("attack", 0)) + int(unit_dict.get("attackUp", 0)) * level * int(unit_dict.get("multiplier"))
	var def = (unit_dict.get("defense", 0)) + int(unit_dict.get("defenseUp", 0)) * level * int(unit_dict.get("multiplier"))
	var spd = (unit_dict.get("speed", 0)) + int(unit_dict.get("speedUp", 0)) * level * int(unit_dict.get("multiplier"))

	hp_label.text = "HP: %d" % hp
	atk_label.text = "ATK: %d" % atk
	def_label.text = "DEF: %d" % def
	spd_label.text = "SPD: %d" % spd
