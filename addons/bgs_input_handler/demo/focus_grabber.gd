class_name FocusGrabber
extends Node

func _ready() -> void:
	get_parent().grab_focus()
