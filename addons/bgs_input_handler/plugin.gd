@tool
extends EditorPlugin

const AUTOLOAD_NAME: String = "InputHandler"
const AUTOLOAD_PATH: String = "res://addons/bgs_input_handler/input_handler.gd"


func _enable_plugin() -> void:
	add_autoload_singleton(AUTOLOAD_NAME, AUTOLOAD_PATH)


func _disable_plugin() -> void:
	remove_autoload_singleton(AUTOLOAD_NAME)


func _enter_tree() -> void:
	# Initialization of the plugin goes here.
	pass


func _exit_tree() -> void:
	# Clean-up of the plugin goes here.
	pass
