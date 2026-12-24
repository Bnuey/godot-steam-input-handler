class_name AvaliableControllersUi 
extends HBoxContainer

@export_category("Paramaters")
@export var debug: bool = true
@export var active_devices_only: bool

@export_category("References")

@export_category("Dependencies")
@export var device_card_scene: PackedScene

var redraw_button: bool:
	get:
		return redraw_button
	set(value):
		_redraw()
		redraw_button = value

func _print(text: String) -> void:
	if debug: print_rich("[color=light_blue]Avaliable Devices: [/color]" + text)

func _ready() -> void:
	_redraw()
	InputHandler.active_input_devices_changed.connect(_redraw)

func _redraw() -> void:
	if not InputHandler._steam_ready: return
	var device_list: Array = InputHandler.get_active_controllers() if active_devices_only else InputHandler.get_all_controllers()
	
	_print("Active controllers: " + str(device_list))
	
	for n in get_children():
		n.queue_free()
	
	for c in device_list:
		var device_card: InputDeviceUiCard = device_card_scene.instantiate()
		device_card.device = c
		add_child(device_card)
