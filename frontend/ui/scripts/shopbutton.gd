@tool
extends Control

signal popup_transaction_success(type, latest_purchase: String, i_text)
signal popup_failure

var is_paid_shop

var paid_pressed = preload("res://assets/blue_pressed.png")
var paid_normal = preload("res://assets/blue.png")

var free_pressed = preload("res://assets/grey_pressed.png")
var free_normal = preload("res://assets/grey.png")

var gamepass = preload("res://assets/inner_gold.png")
var gem = preload("res://assets/gem.png")

var count = 0
var type := ""

var item_id = null

var item_cost = 0
var premium = false

var transaction := {
	"Gem": _purchase_gem,
	"Logo": _purchase_gamepass,
	"Item": _purchase_item,
}

@export var button_texture: Texture2D:
	set(value):
		button_texture = value
		if is_node_ready():
			%ShopButton.texture = value

@export_multiline var pricetag_text: String:
	set(value):
		pricetag_text = value
		if is_node_ready():
			%Pricetag.text = value

@export var font_size: int:
	set(value):
		font_size = value
		if is_node_ready():
			%Pricetag.add_theme_font_size_override("font_size", value)

@export var pricetag_margin: float:
	set(value):
		pricetag_margin = value
		if is_node_ready():
			%PricetagMargin.add_theme_constant_override("margin_right", value)

@export var item_texture: Texture2D:
	set(value):
		item_texture = value
		if is_node_ready():
			if item_texture == gamepass:
				%LogoMargin.visible = true
				%GemMargin.visible = false
				%ItemMargin.visible = false
				type = "Logo"
			elif item_texture == gem:
				%LogoMargin.visible = false
				%GemMargin.visible = true
				%ItemMargin.visible = false
				_gem()
				type = "Gem"
			else:
				%LogoMargin.visible = false
				%GemMargin.visible = false
				%ItemMargin.visible = true
				%ItemTexture.texture = value
				type = "Item"

@export var bottom_item_margin: float:
	set(value):
		bottom_item_margin = value
		if is_node_ready():
			_margin("margin_bottom", value)
			

@export var left_item_margin: float:
	set(value):
		left_item_margin = value
		if is_node_ready():
			_margin("margin_left", value)

@export var top_item_margin: float:
	set(value):
		top_item_margin = value
		if is_node_ready():
			_margin("margin_top", value)

@export var set_count: int = 0:
	set(value):
		set_count = value
		count = value
		if type == "Gem":
			_gem()

@export var set_item_id: int:
	set(value):
		set_item_id = value
		item_id = value

@export var set_paid_shop: bool:
	set(value):
		set_paid_shop = value;
		is_paid_shop = value
		if is_node_ready():
			if (value):
				button_texture = paid_normal
				%Pricetag.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
			else:
				button_texture = free_normal
				%Pricetag.add_theme_color_override("font_color", Color())

@export var set_cost: int:
	set(value):
		set_cost = value
		item_cost = value

@export var is_premium: bool:
	set(value):
		is_premium = value
		premium = value
		
@export var texture_size: Vector2 = Vector2(64, 64):
	set(value):
		texture_size = value
		if is_node_ready():
			_apply_texture_size()

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	button_texture = button_texture
	_update_pricetag_color()
	pricetag_text = pricetag_text
	font_size = font_size
	pricetag_margin = pricetag_margin
	item_texture = item_texture          
	bottom_item_margin = bottom_item_margin
	left_item_margin = left_item_margin
	top_item_margin = top_item_margin
	set_count = set_count
	set_cost = set_cost
	is_premium = is_premium
	_apply_texture_size()
	


func _update_pricetag_color() -> void:
	if is_node_ready():
		%Pricetag.add_theme_color_override("font_color", Color.WHITE if is_paid_shop else Color.BLACK)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.is_pressed():
			button_texture = paid_pressed if is_paid_shop else free_pressed
		if event.is_released():
			button_texture = paid_normal if is_paid_shop else free_normal
			transaction[type].call()



func _margin(side: String, val):
	match (type):
		"Logo":
			%LogoMargin.add_theme_constant_override(side, val)
		"Gem":
			%GemMargin.add_theme_constant_override(side, val)
		"Item":
			%ItemMargin.add_theme_constant_override(side, val)

func _gem():
	%Gem1.visible = count == 1
	%Gem2.visible = count == 2
	%Gem3.visible = count == 3
	%Gem4.visible = count == 4


func _apply_texture_size() -> void:
	%ItemTexture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	%ItemTexture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	%ItemTexture.custom_minimum_size = texture_size

func _purchase_gem() -> void:
	var gem_dict := {
		1: 50,
		2: 200,
		3: 500,
		4: 1000
	}
	var result: Dictionary = await GameSession.request("/me/currency", HTTPClient.METHOD_PATCH, {"transaction_type": "currency", "count": gem_dict[count], "currency_type": "paid"}, true)
	if not result.ok:
		print("somethign went wrong w/ gem")
		print(count)
		print(gem_dict[count])
		print(result)
		return
	var refresh = await GameSession.refresh_account()
	if not refresh.ok:
		print("gem refresh went wrong")
		return
	popup_transaction_success.emit("Gem", " some Gems!", null)


var pass_request_pending := false

func _purchase_gamepass() -> void:
	if PlayerData.has_gamepass or pass_request_pending:
		return
	pass_request_pending = true
	var result: Dictionary = await GameSession.request("/me/currency", HTTPClient.METHOD_PATCH, {"transaction_type": "gamepass", "has_gamepass": true })
	if not result.ok:
		pass_request_pending = false
		popup_failure.emit()
		return
	var refresh = await GameSession.refresh_account()
	pass_request_pending = false
	if not refresh.ok:
		popup_failure.emit()
		return
	var reward = result.data.get("gamepass_reward")
	if reward is Dictionary:
		popup_transaction_success.emit("Logo", " the Game Pass!\nReward: %d × %s" % [int(reward["count"]), reward["name"]], null)
		
func _purchase_item() -> void:
	var result: Dictionary = await GameSession.request("/me/currency", HTTPClient.METHOD_PATCH, {"transaction_type": "item", "count": count, "price": item_cost, "currency_type": "paid" if premium else "free", "item_id": item_id })
	if not result.ok:
		if result.error == "Balance too low":
			popup_failure.emit()
		return
	var refresh = await GameSession.refresh_account()
	if not refresh.ok:
		print("item refresh went wrong")
		return
	var item_name := _get_name(pricetag_text)
	var msg := " %d %s" % [count, item_name] if count > 1 else " a %s" % item_name
	popup_transaction_success.emit("Item", msg, item_texture)


func _get_name(s) -> String:
	var arr = s.split("\n")
	if count > 1:
		var split = Array(arr[0].split("")).filter(func(c): return not c.is_valid_int())
		var result = "".join(split)
		return result.strip_edges()
	else:
		return arr[0].strip_edges()
	
