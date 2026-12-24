class_name InputDeviceUiCard
extends Control

@export var device: int:
	get:
		return device
	set(value):
		device = value
		if device_id: device_id.text = str(device)
		if device_icon: device_icon.texture = InputHandler.get_controller_glyph(device)

@export_category("Dependencies")
@export var device_icon: TextureRect
@export var device_id: Label
@export var button: Button

func _ready() -> void:
	button.pressed.connect(_on_pressed)
	


func _on_pressed() -> void:
	if InputHandler.get_active_controllers().has(device):
		InputHandler.remove_active_controller(device)
	else:
		InputHandler.add_active_controller(device)
