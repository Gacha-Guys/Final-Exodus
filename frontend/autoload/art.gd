extends Node

var textures := {
	1: "res://assets/outer.svg",
	2: "res://assets/logo3.png",
}


func get_texture(i_id: int) -> Texture2D:
	return load(textures.get(i_id, "res://assets/gem.png"))
