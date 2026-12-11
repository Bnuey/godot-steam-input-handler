class_name InputGlyph 
extends TextureRect

@export var action: String = "Jump"
@export var action_set: String = "Game"

func _ready() -> void:
	InputHandler.prompt_override_changed.connect(_update_graphic)
	InputHandler.last_device_changed.connect(_update_graphic.unbind(1))
	await get_tree().create_timer(.1).timeout
	_update_graphic()

func _update_graphic() -> void:
	texture = InputHandler.get_glyph(action, action_set)
