extends Control

var pages: Array[String] = [
	"Once upon a time there lived a man in a leather jacket.",
	"His swag was unmatched and his wallet was full.",
	"He was CEO and loved by all.",
	"But that was the problem.",
	"He was loved a little too much.",
	"And so begins the FIRST AFFAIR"
]

var page_scene = preload("res://scenes/story/story_page.tscn")
var page_index: int = 0
var page: Control

@export_multiline var title: String:
	set(value):
		title = value
		$Label.text = value

@export var level_key: int:
	set(value):
		level_key = value

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	
	pass # Replace with function body.

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.is_pressed():
			page = page_scene.instantiate()
			add_child(page)
			var button := page.get_node("%Next")
			button.pressed.connect(_next_page)
			_next_page()
			#wait for next button press

func set_page_index(i: int) -> void:
	page_index = i


func _next_page():
	var content = page.get_node("%Content")
	if page_index < pages.size():
		content.text = pages[page_index]
		page_index = page_index + 1
	else:
		page_index = 0
		content.text = ""
		enter_battle()


func enter_battle() -> void:
	if GameSession.token.is_empty():
		GameSession.notice = "Log in to start or resume a battle."
		get_tree().change_scene_to_file("res://scenes/account/title_screen.tscn")
		return
	PlayerData.set_level(level_key)
	get_tree().change_scene_to_file("res://scenes/battlev2/battlev2.tscn")
