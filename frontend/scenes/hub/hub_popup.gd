extends CanvasLayer

signal birth_date_requested


const AccountSettingsDialog := preload("res://scenes/hub/account_settings_dialog.tscn")
const BirthDatePicker := preload("res://scenes/account/birth_date_dialog.gd")
const CSS := preload("res://scenes/story/story_select.tscn")

var account_dialog: ConfirmationDialog
var username_input: LineEdit
var account_status: Label
var sign_out_button: Button
var account_request_pending := false
var birthday_view := 0


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$BattleButton.pressed.connect(enter_battle)
	$SettingsButton.pressed.connect(open_account_settings)
	%StoryButton.pressed.connect(_open_story_select)

	
	

func open_account_settings() -> void:
	if GameSession.token.is_empty():
		get_tree().change_scene_to_file("res://scenes/account/title_screen.tscn")
		return
	if not is_instance_valid(account_dialog):
		account_dialog = AccountSettingsDialog.instantiate()
		username_input = account_dialog.get_node("Content/Username")
		account_status = account_dialog.get_node("Content/Status")
		sign_out_button = account_dialog.add_button("Sign out", true, "sign_out")
		account_dialog.custom_action.connect(_on_account_action)
		account_dialog.confirmed.connect(save_username)
		add_child(account_dialog)
		account_dialog.visibility_changed.connect(clear_hidden_birthday)
		account_dialog.get_node("Content/AddBirthDate").pressed.connect(func():
			account_dialog.hide()
			birth_date_requested.emit()
		)
	if account_request_pending:
		return
	username_input.text = GameSession.account.get("display_name", "")
	account_dialog.get_node("Content/AddBirthDate").visible = GameSession.account.get("needs_dob", false)
	account_status.text = "Use your new username the next time you sign in with a password."
	account_dialog.popup_centered_clamped(Vector2i(520, 250), 0.95)
	show_saved_birthday()

func clear_hidden_birthday() -> void:
	if not account_dialog.visible:
		birthday_view += 1
		account_dialog.get_node("%Birthday").text = ""

func show_saved_birthday() -> void:
	var label: Label = account_dialog.get_node("%Birthday")
	if GameSession.account.get("needs_dob", false):
		label.text = "Date of birth: Not added"
		return
	label.text = "Date of birth: Saved"
	birthday_view += 1
	var view := birthday_view
	var generation := GameSession.generation
	var result: Dictionary = await GameSession.request("/me/dob")
	if not is_instance_valid(account_dialog) or not account_dialog.visible or view != birthday_view or generation != GameSession.generation:
		return
	if not result.ok:
		label.text = "Birthday saved. Reopen Settings to load the date."
		return
	var raw_value = result.data.get("dob")
	if raw_value is String:
		var formatted := BirthDatePicker.formatted_date(raw_value)
		if not formatted.is_empty():
			label.text = "Date of birth: " + formatted + " (read-only)"


func _on_account_action(action: StringName) -> void:
	if action == &"sign_out":
		await sign_out()

func set_account_request_pending(pending: bool) -> void:
	account_request_pending = pending
	username_input.editable = not pending
	account_dialog.get_ok_button().disabled = pending
	sign_out_button.disabled = pending
	account_dialog.get_node("Content/AddBirthDate").disabled = pending

func save_username() -> void:
	if account_request_pending or GameSession.token.is_empty():
		return
	var requested_name := username_input.text.strip_edges()
	if requested_name.is_empty():
		account_status.text = "Enter a username."
		return
	set_account_request_pending(true)
	account_status.text = "Saving username…"
	var session_generation := GameSession.generation
	var account_id := int(GameSession.account.get("id", 0))
	var result: Dictionary = await GameSession.request("/me", HTTPClient.METHOD_PATCH, {"display_name": requested_name})
	set_account_request_pending(false)
	if session_generation != GameSession.generation:
		return
	if not result.ok:
		account_status.text = result.error
		return
	if not GameSession.valid_account(result.data) or int(result.data.id) != account_id:
		account_status.text = "Unexpected account response. Try again."
		return
	GameSession.account = result.data
	GameSession.account_changed.emit(GameSession.account)
	username_input.text = GameSession.account.display_name
	account_status.text = "Username saved."

func sign_out() -> void:
	if account_request_pending:
		return
	set_account_request_pending(true)
	var session_generation := GameSession.generation
	var result: Dictionary = await GameSession.request("/sessions/current", HTTPClient.METHOD_DELETE)
	set_account_request_pending(false)
	# A 401 already clears and redirects. Leave any replacement session alone.
	if session_generation != GameSession.generation:
		return
	GameSession.clear()
	if not result.ok:
		GameSession.notice = "Signed out on this device. Server sign-out could not be confirmed."
	get_tree().change_scene_to_file("res://scenes/account/title_screen.tscn")




func enter_battle() -> void:
	if GameSession.token.is_empty():
		GameSession.notice = "Log in to start or resume a battle."
		get_tree().change_scene_to_file("res://scenes/account/title_screen.tscn")
		return
	#emit a signal carrying the level key
	get_tree().change_scene_to_file("res://scenes/battlev2/battlev2.tscn")
	

func _open_story_select() -> void:
	var story_select = CSS.instantiate()
	add_child(story_select)
