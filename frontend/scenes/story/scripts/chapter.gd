@tool
extends Control



var page_scene = preload("res://scenes/story/story_page.tscn")
var page: Control

@export var chap_num: int = 0:
	set(value):
		chap_num = value
		_set_title()

@export var title: String:
	set(value):
		title = value
		_set_title()

@export_multiline var pages: Array[String] = []

func _ready() -> void:
	if Engine.is_editor_hint():
		return	
	if PlayerData.page_index > 0:
		page = page_scene.instantiate()
		add_child(page)
		var button := page.get_node("%Next")
		button.pressed.connect(next_page)
		next_page()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.is_pressed():
			page = page_scene.instantiate()
			add_child(page)
			var button := page.get_node("%Next")
			button.pressed.connect(next_page)
			next_page()
			#wait for next button press



func next_page():
	var content = page.get_node("%Content")
	
	var next = page.get_node("%Next")
	var back = page.get_node("%Back")
	
	next.visible = true
	back.visible = false
	
	if PlayerData.page_index < pages.size():
		if int(pages[PlayerData.page_index]) == 0:
			content.text = pages[PlayerData.page_index]
			PlayerData.page_index = PlayerData.page_index + 1
		else:
			var temp = int(pages[PlayerData.page_index])
			PlayerData.page_index = PlayerData.page_index + 1
			enter_battle(temp)
	else:
		PlayerData.page_index = 0
		next.visible = false
		back.visible = true
		content.text = "END OF CHAPTER " + str(chap_num)


func enter_battle(level_key) -> void:
	if GameSession.token.is_empty():
		GameSession.notice = "Log in to start or resume a battle."
		get_tree().change_scene_to_file("res://scenes/account/title_screen.tscn")
		return
	PlayerData.set_stage(level_key)
	get_tree().change_scene_to_file("res://scenes/battlev2/battlev2.tscn")

func _set_title() -> void:
	if is_node_ready():
			%Title.text = "chapter " + str(chap_num) + "\n" + title
