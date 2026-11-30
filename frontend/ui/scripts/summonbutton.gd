extends Button

var is_pulling := false

const ICON_FOLDER := "res://assets/Item Icons/"

# Result button text fitting
const MAX_FONT_SIZE := 25
const MIN_FONT_SIZE := 8
const TEXT_PADDING := 10
const ICON_TEXT_HEIGHT_FRACTION := 0.3 # percentage of the button that is text
const RESULT_BUTTON_SIZE := Vector2(183, 136)


func _ready() -> void:
	pressed.connect(_on_pressed)

	# Clean slate start
	hide_results()
	owner.visibility_changed.connect(hide_results)
	tree_exiting.connect(hide_results)


func hide_results() -> void:
	owner.get_node("Single pull").visible = false
	owner.get_node("Multi Pull").visible = false


func _on_pressed() -> void:
	# Stop double charges because... The summon takes a while...
	if is_pulling:
		return
	is_pulling = true

	match str(name):
		"SinglePull":
			await _single_pull()
		"BonusPull":
			await _bonus_pull()
		_:
			push_warning("Technically impossible but I'm an anxious bean okay '%s'" % name)

	is_pulling = false


func _single_pull() -> void:
	var pulls = await pull(1)
	if pulls.size() == 0:
		return

	owner.get_node("Multi Pull").visible = false
	owner.get_node("Single pull").visible = true
	show_result(%"Single Pull Result", pulls[0])


func _bonus_pull() -> void:
	var pulls = await pull(12)
	if pulls.size() == 0:
		return

	owner.get_node("Single pull").visible = false
	owner.get_node("Multi Pull").visible = true

	var buttons = owner.get_node("Multi Pull/AspectRatioContainer/GridContainer").get_children()
	for i in range(pulls.size()):
		show_result(buttons[i], pulls[i])


# Server gives result of shape: {"name": ..., "type": "item" or "character", "id": ...}
func show_result(button: Button, entry: Dictionary) -> void:
	button.clip_text = true
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size = RESULT_BUTTON_SIZE

	# Characters don't have art for now so issa only item land out here buster
	var icon_texture: Texture2D = null
	if entry.type == "item":
		icon_texture = get_item_icon(entry.name)

	var height_fraction := 1.0
	if icon_texture != null:
		button.expand_icon = true # Picture scaled to fit the button
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP # Picture on top, text underneath
		height_fraction = ICON_TEXT_HEIGHT_FRACTION
	button.icon = icon_texture # cleanup

	button.text = entry.name
	fit_font_size(button, entry.name, height_fraction)


func get_item_icon(item_name: String) -> Texture2D:
	var file_name := item_name
	if item_name.ends_with("Coin Purse"):
		file_name = "Coin Sack" # yeah I didn't make "art" for each size of coin bag

	var path := ICON_FOLDER + file_name + ".png"
	if not ResourceLoader.exists(path):
		print("No icon found at ", path)
		return null
	return load(path)


func fit_font_size(button: Button, text: String, height_fraction: float) -> void:
	# Fixed button size to avoid stinky going off screen
	var font: Font = button.get_theme_font("font")
	var box: Vector2 = button.custom_minimum_size
	var max_width: float = box.x - TEXT_PADDING
	var max_height: float = (box.y - TEXT_PADDING) * height_fraction

	# Shrink text till it fits in that button
	var font_size := MAX_FONT_SIZE
	while font_size > MIN_FONT_SIZE:
		var text_size: Vector2 = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, max_width, font_size)
		if text_size.x <= max_width and text_size.y <= max_height:
			break
		font_size -= 1

	button.add_theme_font_size_override("font_size", font_size)


# Gets a list of results from the serber
func pull(count: int) -> Array:
	var result: Dictionary = await GameSession.request("/me/summon", HTTPClient.METHOD_POST, {"count": count}, true)
	if not result.ok:
		print("pull failed: ", result.error)
		return []

	print("Pull x", count, " succeeded, results:")
	for entry in result.data.results:
		print("  ", entry.name, " (", entry.type, ", id ", entry.id, ")")

	GameSession.refresh_account()
	return result.data.results
