class_name Demo
extends Control

func _ready() -> void:
	InputHandler.init()
	InputHandler.push_context(InputHandler.INPUT_STATE.MENU)
