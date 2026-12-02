extends SceneTree

var checks := 0
var failures := 0
var session: Node
var small := "--small" in OS.get_cmdline_user_args()
var username := ""
var email := ""
const PASSWORD := "Team!42"

func _initialize() -> void:
	create_timer(40.0).timeout.connect(func() -> void: push_error("Restored team flow timed out"); quit(1))
	call_deferred("run")

func expect(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func wait_scene(suffix: String) -> Node:
	for step in range(200):
		await create_timer(0.02).timeout
		if is_instance_valid(current_scene) and current_scene.scene_file_path.ends_with(suffix):
			return current_scene
	push_error("Scene not loaded: " + suffix)
	quit(1)
	return null

func screenshot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var directory := OS.get_environment("FINAL_EXODUS_TEST_ARTIFACT_DIR")
	if directory.is_empty():
		directory = "user://team-restoration"
	DirAccess.make_dir_recursive_absolute(directory)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join(name + ("-small" if small else "") + ".png"))

func wait_idle(battle: Node) -> void:
	for step in range(250):
		if not battle.pending:
			return
		await create_timer(0.02).timeout
	expect(false, "Battle request completed")

func ready_battle() -> Node:
	var battle := await wait_scene("/team_battle.tscn")
	await wait_idle(battle)
	return battle

func click_button(button: Control) -> void:
	var center := button.get_global_transform_with_canvas() * (button.size / 2)
	var motion := InputEventMouseMotion.new()
	motion.position = center
	root.push_input(motion, true)
	var click := start_click()
	click.position = center
	root.push_input(click, true)
	click = click.duplicate()
	click.pressed = false
	root.push_input(click, true)

func start_click() -> InputEventMouseButton:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	return click

func run() -> void:
	root.size = Vector2i(390, 744) if small else Vector2i(480, 854)
	session = root.get_node("GameSession")
	var legacy: Node = root.get_node("PlayerData")
	var title: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(title)
	current_scene = title
	await process_frame
	var availability: Dictionary = await session.request("/auth/google/status", HTTPClient.METHOD_GET, {}, false)
	expect(availability.ok and title.popup.get_node("%GoogleButton").visible == availability.data.enabled, "Team login follows the local provider configuration")
	title.popup.queue_free()
	await process_frame
	title._start_input(start_click())
	var hub: Node = await wait_scene("hub.tscn")
	expect(session.token.is_empty() and legacy.user_id == 0, "Team Start still permits a guest preview without an account")
	expect(not hub.get_node("%ShopButton").visible, "Guest hub hides the shop")
	expect(hub.popup.get_node("%StoryButton").visible, "Guest hub retains Story")
	click_button(hub.popup.get_node("BattleButton"))
	title = await wait_scene("title_screen.tscn")
	expect(title.popup.message.text.contains("Log in"), "Guest battle entry explains the sign-in requirement")
	title._pop_signup()
	await process_frame
	var signup: Node = title.popup
	var birth_dialog = signup.get_node("BirthDateDialog")
	expect(not birth_dialog.visible, "The DOB step follows the account details")
	username = "Team" + session.uuid().left(8)
	email = "restore-%s@example.com" % session.uuid().left(8)
	signup.get_node("%EmailInput").text = email
	signup.get_node("%UsernameInput").text = username
	signup.get_node("%PasswordInput").text = PASSWORD
	signup.get_node("%PasswordConfirmation").text = "different"
	await signup.submit()
	expect(signup.get_node("%ErrorMessage").text.contains("match"), "Password confirmation remains enforced")
	signup.get_node("%PasswordConfirmation").text = PASSWORD
	await signup.submit()
	expect(birth_dialog.visible, "Continue opens the required birth date step")
	birth_dialog.confirm_date()
	expect(birth_dialog.visible, "A blank DOB keeps signup open")
	birth_dialog.month.select(1)
	birth_dialog.month.item_selected.emit(1)
	birth_dialog.day.select(18)
	birth_dialog.day.item_selected.emit(18)
	birth_dialog.year.text = "2004"
	birth_dialog.year.text_changed.emit("2004")
	expect(birth_dialog.message.text == "January 18, 2004", "DOB preview spells out the selected month")
	birth_dialog.confirm_date()
	for step in range(200):
		if not is_instance_valid(signup):
			break
		await create_timer(0.02).timeout
	await process_frame
	expect(is_instance_valid(title.popup) and title.popup != signup, "Signup with DOB preserves the team's password rules")
	var duplicate: Dictionary = await session.request("/signup", HTTPClient.METHOD_POST, {"name": username, "email": "duplicate-%s@example.com" % session.uuid().left(8), "password": PASSWORD, "dob": "2000-01-01"}, false)
	expect(duplicate.status == 409, "Mihai's duplicate username rejection is restored")
	var login: Node = title.popup
	login.fields.get_node("UsernameInput").text = email
	login.fields.get_node("PasswordInput").text = PASSWORD
	await login.submit()
	expect(session.token.is_empty(), "Email cannot act as a username alias")
	login.fields.get_node("UsernameInput").text = username
	login.fields.get_node("PasswordInput").text = "wrong"
	await login.submit()
	expect(login.message.text.contains("Incorrect") and session.token.is_empty(), "Wrong password stays on login")
	await screenshot("team-login")
	login.fields.get_node("UsernameInput").text = username
	login.fields.get_node("PasswordInput").text = PASSWORD
	await login.submit()
	await process_frame
	expect(current_scene == title and not session.token.is_empty(), "Successful login closes popup and keeps the team's Start flow")
	expect(legacy.user_id == int(session.account.id) and legacy.paid_currency == 0, "PlayerData signals carry the actual account and balances")
	title._start_input(start_click())
	hub = await wait_scene("hub.tscn")
	await create_timer(0.2).timeout
	if "--accounts-only" in OS.get_cmdline_user_args():
		expect(hub.get_node("%ShopButton").visible, "Adult account can open the shop")
		hub.popup.open_account_settings()
		hub.popup.username_input.text = username + "Renamed"
		await hub.popup.save_username()
		expect(session.account.display_name == username + "Renamed", "Settings persists the new username")
		await hub.popup.sign_out()
		await wait_scene("title_screen.tscn")
		expect(session.token.is_empty() and session.account.is_empty(), "Sign-out clears the session")
		print("Password account walkthrough: %d passed, %d failed" % [checks - failures, failures])
		quit(1 if failures else 0)
		return
	expect(hub.get_node("StoryButton").visible and not hub.has_method("open_battle"), "Authenticated hub keeps team controls and no demo overlay")
	expect(hub.get_node(hub.RANK_PATH).text == "Rank\n1", "Hub rank uses the saved account instead of the layout placeholder")
	for name in ["UnitsButton", "SummonButton"]:
		expect(not hub.get_node(name).target_scene.is_empty(), "Team %s destination is retained" % name)
	await screenshot("team-hub")
	hub.open_account_settings()
	var renamed_username := username + "Renamed"
	hub.username_input.text = "   "
	await hub.save_username()
	expect(hub.account_status.text == "Enter a username." and session.account.display_name == username,
		"Blank username leaves the signed-in account intact")
	hub.username_input.text = renamed_username
	hub.account_dialog.confirmed.emit()
	for step in range(250):
		if not hub.account_request_pending:
			break
		await create_timer(0.02).timeout
	expect(session.account.display_name == renamed_username and hub.account_status.text == "Username saved.",
		"Settings saves the new username and updates the current account")
	var account_after_rename: Dictionary = await session.request("/me")
	expect(account_after_rename.ok and account_after_rename.data.display_name == renamed_username,
		"The server persists the renamed account")
	var old_name: Dictionary = await session.request("/sessions", HTTPClient.METHOD_POST,
		{"name": username, "password": PASSWORD}, false)
	expect(old_name.status == 401, "The previous username can no longer sign in")
	var new_name: Dictionary = await session.request("/sessions", HTTPClient.METHOD_POST,
		{"name": renamed_username, "password": PASSWORD}, false)
	expect(new_name.ok, "The renamed account can sign in")
	if new_name.ok:
		await session.request("/sessions/current", HTTPClient.METHOD_DELETE, {}, true)
		session.token = new_name.data.access_token
	hub.account_dialog.hide()
	click_button(hub.get_node("BattleButton"))
	var battle: Node = await ready_battle()
	var battle_id: String = battle.state.id
	# Rowan swings slowly. A later Vale tap makes the two hits land together.
	click_button(battle.attack_buttons[1])
	await create_timer(0.45).timeout
	click_button(battle.attack_buttons[2])
	await wait_idle(battle)
	var saved_hp := int(battle.state.enemy.hp)
	expect(saved_hp == 63 and battle.state.last_round.hits[1].combo, "Two timed portrait taps land a combo")
	expect(battle.state.party[1].hp == 92 and battle.state.version == 1, "One enemy response per squad round")
	await screenshot("team-battle")
	click_button(battle.back_button)
	hub = await wait_scene("/hub.tscn")
	click_button(hub.get_node("BattleButton"))
	battle = await ready_battle()
	expect(battle.state.id == battle_id and int(battle.state.enemy.hp) == saved_hp, "Re-entry resumes the same encounter and HP")
	for turn in range(12):
		if battle.state.status != "active":
			break
		battle.attack_buttons[turn % 3].pressed.emit()
		await wait_idle(battle)
	expect(battle.state.status == "won", "Team battle reaches server-confirmed victory")
	var victory_line := "Victory! The gate is clear."
	var visible_log: String = battle.log_label.text
	expect(visible_log.ends_with(victory_line), "Battle log shows the new victory text")
	print("Visible victory log: %s" % visible_log.get_slice("\n", visible_log.get_slice_count("\n") - 1))
	await screenshot("team-victory")
	click_button(battle.back_button)
	hub = await wait_scene("/hub.tscn")
	var saved: Dictionary = await session.request("/battles/current")
	expect(saved.ok and saved.data.id == battle_id and saved.data.status == "won", "Victory is saved after returning to the team hub")
	expect(saved.ok and saved.data.log.back() == victory_line, "Saved victory uses the new text")
	# Use Riley's actual menu event, not a direct scene switch.
	var release := start_click()
	release.pressed = false
	hub.get_node("ShopButton")._gui_input(release)
	var shop: Node = await wait_scene("shop.tscn")
	expect(shop.get_node("GridContainer").get_child_count() == 5, "Shop has Riley's original five offers")
	expect(shop.get_node("GridContainer/CurrencyButton5/HBoxContainer2/Title").text.contains("Gamepass"), "Fifth offer remains gamepass")
	expect(shop.get_node(shop.RANK_PATH).text == "Rank\n1", "Shop rank agrees with the saved account")
	expect(not shop.get_node("GridContainer").visible and shop.get_node("PurchaseStatus").visible, "Shop shows purchases are unavailable without a popup")
	expect(shop.get_node("%Currency").val == 0, "Shop displays the saved balance")
	await screenshot("team-shop")
	shop.get_node("HomeButton")._gui_input(release)
	hub = await wait_scene("hub.tscn")
	expect(hub.get_node("%Currency").val == 0, "Home navigation retains the saved balance")
	# Reload through the API, proving the display is not only a local counter.
	var fetched: Dictionary = await session.refresh_account()
	expect(fetched.ok and int(fetched.data.paid_currency) == 0, "Currency balance is saved on the server")
	var result: Dictionary = await session.request("/sessions/current", HTTPClient.METHOD_DELETE)
	expect(result.ok, "Authenticated logout revokes the session")
	click_button(hub.get_node("BattleButton"))
	title = await wait_scene("/title_screen.tscn")
	expect(title.popup.message.text.contains("expired"), "Expired battle session returns to team login")
	expect(legacy.user_id == 0 and legacy.paid_currency == 0, "Account clearing removes private HUD data")
	print("Team restoration checks: %d passed, %d failed; test account: %s" % [checks - failures, failures, email])
	current_scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
