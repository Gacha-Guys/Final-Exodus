extends Node

const items = "res://assets/Item Icons/"
const units = "res://assets/Units/"

var textures := {
	1: "res://assets/outer.svg",
	2: "res://assets/logo3.png",
}


func get_texture(i_id: int) -> Texture2D:
	return load(textures.get(i_id, "res://assets/gem.png"))

func get_item_icon(item_name: String) -> Texture2D:
	var file_name := item_name

	if item_name.ends_with("Coin Purse"): # yeah I didn't make "art" for each size of coin bag
		file_name = "Coin Sack"

	var path := items + file_name + ".png"

	if not ResourceLoader.exists(path):
		print("No icon found at ", path)
		return null

	return load(path)
	
	
func get_unit_icon(unit_name: String) -> Texture2D:
	var path = "res://assets/Units/" + unit_name + "Icon.png"

	if not ResourceLoader.exists(path):
		print("Missing unit icon: ", path)
		return null

	return load(path)
