extends CanvasLayer

signal login_signal
var pending := false

func _ready() -> void:
	%CloseButton.pressed.connect(queue_free)
	%LoginButton.pressed.connect(func() -> void:
		login_signal.emit()
		queue_free()
	)
	%SignUpButton.pressed.connect(submit)
	$BirthDateDialog.date_chosen.connect(create_account)
	$BirthDateDialog.canceled.connect(%SignUpButton.grab_focus, CONNECT_DEFERRED)

func set_busy(value: bool) -> void:
	pending = value
	for name in ["SignUpButton", "LoginButton", "CloseButton"]:
		get_node("%" + name).disabled = value
	for name in ["EmailInput", "UsernameInput", "PasswordInput", "PasswordConfirmation"]:
		get_node("%" + name).editable = not value

func submit() -> void:
	if pending or $BirthDateDialog.visible:
		return
	if %PasswordInput.text != %PasswordConfirmation.text:
		%ErrorMessage.text = "Passwords do not match."
		return
	if %EmailInput.text.strip_edges().is_empty() or %UsernameInput.text.strip_edges().is_empty():
		%ErrorMessage.text = "Enter your email and username."
		return
	if %PasswordInput.text.is_empty() or %PasswordInput.text.length() > 128:
		%ErrorMessage.text = "Enter a password (up to 128 characters)."
		return
	%ErrorMessage.text = ""
	$BirthDateDialog.open_for_signup()

func create_account(birth_date: String) -> void:
	if pending:
		return
	var body := {"email": %EmailInput.text.strip_edges(), "name": %UsernameInput.text, "password": %PasswordInput.text, "dob": birth_date}
	%PasswordInput.clear()
	%PasswordConfirmation.clear()
	set_busy(true)
	%ErrorMessage.text = "Creating account…"
	var result: Dictionary = await GameSession.request("/signup", HTTPClient.METHOD_POST, body, false)
	body.clear()
	set_busy(false)
	if result.ok and result.status == 201 and result.data is Dictionary and result.data.has("id"):
		GameSession.notice = "Account created. Log in with your username."
		login_signal.emit()
		queue_free()
	else:
		%ErrorMessage.text = result.get("error", "Unexpected registration response.")
