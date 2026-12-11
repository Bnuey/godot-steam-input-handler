class_name DevicePromptOverride 
extends HBoxContainer

@export_category("Paramaters")

@export_category("References")

@export_category("Dependencies")
@export var buttons: Array[Button]

func _ready() -> void:
	var i = 0
	for n in buttons:
		n.pressed.connect(_on_button_pressed.bind(i))
		i += 1

func _on_button_pressed(button: int = 0) -> void:
	print("BUTTON: " + str(button))
	print("BUTTON: " + str(InputHandler.INPUT_GLYPH_OVERRIDE.keys()[button]))
	InputHandler.glyph_override = button as InputHandler.INPUT_GLYPH_OVERRIDE
