extends CanvasLayer

func _ready() -> void:
	GameSession.account_changed.connect(show_balance)
	%SinglePull.pull_failed.connect(show_error)
	%BonusPull.pull_failed.connect(show_error)
	show_balance(GameSession.account)

func show_balance(profile: Dictionary) -> void:
	var earned := int(profile.get("earned_gems", 0))
	var adult: bool = profile.get("can_access_shop", false)
	var available := earned + int(profile.get("paid_currency", 0)) if adult else earned
	$Balance.text = ("%d gems available" if adult else "%d earned gems available") % available
	%SinglePull.disabled = available < 100
	%BonusPull.disabled = available < 1000

func show_error(message: String) -> void:
	$Balance.text = message
