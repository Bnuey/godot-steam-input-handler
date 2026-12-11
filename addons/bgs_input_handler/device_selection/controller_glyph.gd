class_name DeviceGlyph
extends TextureRect

## Loop over InputHandler._active_input_devices [br]
## or InputHandler._steam_controllers
## and set the device there
var device: int:
	get:
		return device
	set(value):
		device = value
		texture = InputHandler.get_controller_glyph(device)
