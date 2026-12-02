extends Control

const RANK_PATH := "MarginContainer/NinePatchRect/MarginContainer/AspectRatioContainer/TextureProgressBar2/Label"
const FREE_LOGO := preload("res://assets/inner.png")
const PAID_LOGO := preload("res://assets/inner_gold.png")
const BirthDateDialog := preload("res://scenes/account/birth_date_dialog.tscn")


var popup: CanvasLayer
var current_popup_key: String = "Home"
var popup_dict: Dictionary
var birth_dialog := BirthDateDialog.instantiate()
var dob_generation := -1
var saving_dob := false


func _ready() -> void:
	
	popup_dict = {
		"Shop": %ShopButton,
		"Home": %HomeButton,
		"Summon": %SummonButton,
		"Units": %UnitsButton,
		"Items": %InventoryButton
	}
	
	for p in popup_dict:
		popup_dict[p].menu_button_pressed.connect(replace_popup.bind(p, popup_dict))
	
	#automatically go to the hub bg
	replace_popup(preload("res://scenes/hub/hub_popup.tscn"), "Home", popup_dict)
	
	PlayerData.currency_success.connect(_on_currency_changed)
	PlayerData.gamepass_success.connect(_on_gamepass_changed)
	PlayerData.level_success.connect(_on_level_changed)
	_on_currency_changed()
	_on_gamepass_changed()
	add_child(birth_dialog)
	birth_dialog.date_chosen.connect(save_missing_dob)
	GameSession.account_changed.connect(update_account_access)
	update_account_access(GameSession.account)
	if not GameSession.token.is_empty():
		await PlayerData.getCurrency(PlayerData.user_id)

func update_account_access(profile: Dictionary) -> void:
	var allowed: bool = not GameSession.token.is_empty() and profile.get("can_access_shop", false) == true
	%ShopButton.visible = allowed
	%SummonButton.visible = not GameSession.token.is_empty() and profile.get("can_summon", false) == true
	if (current_popup_key == "Shop" and not allowed) or (current_popup_key == "Summon" and not %SummonButton.visible):
		replace_popup(preload("res://scenes/hub/hub_popup.tscn"), "Home", popup_dict)
	if GameSession.token.is_empty() or not profile.get("needs_dob", false):
		birth_dialog.hide()
	elif not GameSession.dob_prompt_shown:
		open_missing_dob.call_deferred()

func open_missing_dob() -> void:
	if saving_dob or birth_dialog.visible or GameSession.token.is_empty() or not GameSession.account.get("needs_dob", false):
		return
	GameSession.dob_prompt_shown = true
	dob_generation = GameSession.generation
	birth_dialog.open_for_existing_account()

func save_missing_dob(value: String) -> void:
	if saving_dob or dob_generation != GameSession.generation or not GameSession.account.get("needs_dob", false):
		return
	var started_generation := GameSession.generation
	var user_id := int(GameSession.account.id)
	saving_dob = true
	var result: Dictionary = await GameSession.request("/me/dob", HTTPClient.METHOD_PATCH, {"dob": value})
	saving_dob = false
	if started_generation != GameSession.generation:
		return
	if result.ok and GameSession.valid_account(result.data) and int(result.data.id) == user_id:
		GameSession.profile_revision += 1
		GameSession.account = result.data
		GameSession.account_changed.emit(result.data)
		return
	# A lost reply can follow a committed write. Fetch the saved state before retrying.
	await GameSession.refresh_account()
	if started_generation == GameSession.generation and GameSession.account.get("needs_dob", false):
		birth_dialog.open_for_existing_account("Could not save. Check the date and retry.")
	
func _on_currency_changed() -> void:
	var profile := GameSession.account
	%Currency.val = PlayerData.paid_currency if profile.get("can_access_shop", false) else int(profile.get("earned_gems", 0))
	%FreeCurrency.val = PlayerData.free_currency
	#get_node(RANK_PATH).text = "Rank\n%d" % int(GameSession.account.level) if not GameSession.account.is_empty() else "Rank\n—"

func _on_gamepass_changed() -> void:
	%Logo.texture_progress = PAID_LOGO if PlayerData.has_gamepass else FREE_LOGO

func _on_level_changed() -> void:
	%Lvl.text = "Rank\n" + str(PlayerData.level)

func replace_popup(scene: PackedScene, popup_key: String, buttons: Dictionary) -> CanvasLayer:
	if popup_key in ["Shop", "Summon"]:
		var permission := "can_summon" if popup_key == "Summon" else "can_access_shop"
		if GameSession.token.is_empty() or GameSession.account.get(permission, false) != true:
			return popup
	if is_instance_valid(popup):
		popup.hide()
		popup.queue_free()
		buttons[current_popup_key].unselect()
		
	if scene:
		popup = scene.instantiate()
		if popup_key == "Home":
			popup.birth_date_requested.connect(open_missing_dob)
		if popup_key == "Items":
			popup.consume_unit_type.connect(replace_popup.bind(preload("res://scenes/units/units.tscn"), "Units", buttons))
		add_child(popup)
	
	buttons[popup_key].select()
	
	current_popup_key = popup_key
	
	return popup
