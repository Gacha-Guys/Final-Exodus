@tool
class_name StoryEntry
extends Resource

@export_multiline var text: String = "":
	set(value):
		text = value
		emit_changed()
