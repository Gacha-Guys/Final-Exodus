class_name Action
extends RefCounted

var move_type: int
var targetIndex: int
var damage: float
var dealt: float

func _init(m: int, t: int, d: float, dt: float):
	move_type = m
	targetIndex = t
	damage = d
	dealt = dt
