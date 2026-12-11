class_name Info
extends VBoxContainer

@export var id: Label
@export var action_sets: Label
@export var manifest_path: Label
@export var digital_actions: Label
@export var analog_actions: Label

func _ready() -> void:
	id.text = str(InputHandler.EDITOR_APP_ID)
	action_sets.text = str(InputHandler.ACTION_SETS)
	manifest_path.text = InputHandler.MANIFEST_PATH
	digital_actions.text = str(InputHandler.DIGITAL_ACTIONS)
	analog_actions.text = str(InputHandler.ANALOG_ACTIONS)
