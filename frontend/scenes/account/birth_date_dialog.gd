extends ConfirmationDialog

signal date_chosen(birth_date: String)

const MONTHS := ["January", "February", "March", "April", "May", "June",
		"July", "August", "September", "October", "November", "December"]
const MONTH_LENGTHS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

@onready var month: OptionButton = %Month
@onready var day: OptionButton = %Day
@onready var year: LineEdit = %Year
@onready var message: Label = %Message

@onready var save_button: Button = %SaveAndContinue
var returning_player := false
var submitting := false

static func formatted_date(value: String) -> String:
	var parts := value.split("-")
	if parts.size() != 3:
		return ""
	var m := parts[1].to_int()
	if m < 1 or m > 12:
		return ""
	return "%s %d, %s" % [MONTHS[m - 1], parts[2].to_int(), parts[0]]

func _ready() -> void:
	month.add_item("Month", 0)
	month.set_item_disabled(0, true)
	for i in MONTHS.size():
		month.add_item(MONTHS[i], i + 1)
	month.item_selected.connect(func(_index): refresh_days())
	year.text_changed.connect(func(_text): refresh_days())
	day.item_selected.connect(func(_index): update_preview())
	year.text_submitted.connect(func(_text): confirm_date())
	confirmed.connect(confirm_date)
	save_button.pressed.connect(confirm_date)
	%Later.pressed.connect(hide)
	get_ok_button().custom_minimum_size.y = 54
	get_cancel_button().custom_minimum_size.y = 54

func open_for_signup() -> void:
	open_picker()

func open_for_existing_account(feedback: String = "") -> void:
	returning_player = true
	submitting = false
	title = "Add your date of birth"
	$Fields/Prompt.text = "You can save your birthday once."
	$Fields.add_theme_constant_override("separation", 8)
	get_ok_button().hide()
	get_cancel_button().hide()
	%ReturningActions.show()
	month.disabled = false
	year.editable = true
	%Later.disabled = false
	open_picker(feedback)

func open_picker(feedback: String = "") -> void:
	if feedback.is_empty():
		month.select(0)
		day.clear()
		year.clear()
	refresh_days()
	if not feedback.is_empty():
		message.text = feedback
	if returning_player:
		popup_centered_clamped(Vector2i(550, 230), 0.95)
		# Keep the form above the space normally covered by a phone keyboard.
		var parent_height := get_parent().get_viewport().get_visible_rect().size.y
		position.y = maxi(36, roundi((parent_height - size.y) * 0.23))
	else:
		popup_centered_clamped(Vector2i(550, 340), 0.95)
	month.grab_focus()

func refresh_days() -> void:
	var previous := day.get_selected_id()
	var m := month.get_selected_id()
	var count := 0
	if m > 0:
		count = MONTH_LENGTHS[m - 1]
		var y := year.text.to_int()
		if m == 2 and (year.text.length() != 4 or (y % 4 == 0 and (y % 100 != 0 or y % 400 == 0))):
			count = 29
	if day.item_count != count + 1:
		day.clear()
		day.add_item("Day", 0)
		day.set_item_disabled(0, true)
		for d in range(1, count + 1):
			day.add_item(str(d), d)
		day.select(previous if previous > 0 and previous <= count else 0)
	day.disabled = count == 0
	update_preview()
	if previous > count and count > 0:
		message.text = "Choose a day from 1 to %d for %s." % [count, MONTHS[m - 1]]

func selected_date() -> String:
	var m := month.get_selected_id()
	var d := day.get_selected_id()
	var y := year.text.to_int()
	if m < 1 or d < 1 or year.text.length() != 4 or not year.text.is_valid_int() or y < 1900:
		return ""
	return "%04d-%02d-%02d" % [y, m, d]

func update_preview() -> void:
	var value := selected_date()
	var today := Time.get_date_string_from_system(true)
	get_ok_button().disabled = submitting or value.is_empty() or value > today
	save_button.disabled = get_ok_button().disabled
	if year.text.length() == 4 and (not year.text.is_valid_int() or year.text.to_int() < 1900):
		message.text = "Enter a four-digit year from 1900 onward."
	elif (not value.is_empty() and value > today) or (year.text.length() == 4 and year.text.to_int() > today.left(4).to_int()):
		message.text = "Choose today or an earlier birth date."
	elif not value.is_empty():
		message.text = formatted_date(value)
	else:
		message.text = "Choose your month, day, and year."

func confirm_date() -> void:
	if not visible or submitting:
		return
	update_preview()
	if get_ok_button().disabled:
		return
	var value := selected_date()
	if returning_player:
		submitting = true
		year.release_focus()
		year.editable = false
		month.disabled = true
		day.disabled = true
		save_button.disabled = true
		%Later.disabled = true
		message.text = "Saving your birthday..."
	else:
		hide()
	date_chosen.emit(value)
