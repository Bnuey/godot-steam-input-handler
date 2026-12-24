extends Node

#region USER MUST DEFINE
# You have to change some of this stuff
const EDITOR_APP_ID: int = 4761440 # Only used when running from the Godot editor.
## You need to have steam_input_manifest somewhere in your project, this currently points to the template one
## in the addon folder
const MANIFEST_PATH: String = "res://addons/bgs_input_handler/steam_input/steam_input_manifest.vdf" 
## List all of your Steam Actions Sets listed in your manifest file
const ACTION_SETS: PackedStringArray = ["Game", "Menu"]
## List all of your Digial Actions listed in your manifest file
const DIGITAL_ACTIONS: PackedStringArray = [
	"interact", "action_1", "action_2", "action_3",
	"menu_up", "menu_down", "menu_left", "menu_right", "menu_accept", "menu_cancel"
]
## List all of your Analog Actions listed in your manifest file
const ANALOG_ACTIONS: PackedStringArray = ["move", "look"]

## UI Input Events are forwarded by the InputHandler when ui actions are recieved from steam [br]
## This forwarding can cause double inputs if Godot also recognizes your controller Inputs [br]
## This can be fixed by removing controller actions for [ui_left, ui_right, ui_up, ui_down, ui_accept, etc] [br]
## This is mostly a problem when running the game through the Godot Editor [br]
const STEAM_UI_MAP: Dictionary = {
	"menu_up": &"ui_up",
	"menu_down": &"ui_down",
	"menu_left": &"ui_left",
	"menu_right": &"ui_right",
	"menu_accept": &"ui_accept",
	"menu_cancel": &"ui_cancel",
}

enum INPUT_STATE {MENU, GAMEPLAY, DIALOGUE, CONSOLE}

## This is used for automatic action set swapping when InputState changes
const STATE_ACTION_SETS: Dictionary = {
	INPUT_STATE.GAMEPLAY: "Game",
	INPUT_STATE.MENU: "Menu"
	}

const LOOK_FLIP_Y: bool = false  # Set to true if controller look up/down feels inverted.
#endregion

#region Variables and Signals
const KEYBOARD_MOUSE_DEVICE: int = -16
const CONTROLLER_GLYPHS_PATH: String = "res://addons/bgs_input_handler/controller_icons/"
const GLYPH_SIZE: int = Steam.INPUT_GLYPH_SIZE_MEDIUM
const GLYPH_FLAGS: int = 0

const MOUSE_LOOK_SENSITIVITY: float = 2.0
const PAD_LOOK_SENSITIVITY: float = 1.0

enum INPUT_GLYPH_OVERRIDE {AUTO, KEYBOARD, XBOX, SWITCH, PLAYSTATION, STEAM}

signal input_state_changed(state: INPUT_STATE)
signal last_device_changed(last_device: int)
signal prompt_override_changed
signal preferred_input_prompts_changed(device: int)
signal active_input_devices_changed
signal action_set_changed(action_set_name: String)

var debug: bool = true

var input_state: INPUT_STATE = INPUT_STATE.GAMEPLAY:
	get:
		return input_state
	set(value):
		if debug: _print("New Input State: " + INPUT_STATE.keys()[value])

		_input_state_exit(input_state)
		input_state = value
		_input_state_enter(input_state)
		input_state_changed.emit(input_state)

var input_context_stack: Array[INPUT_STATE] = []
var glyph_override: INPUT_GLYPH_OVERRIDE = INPUT_GLYPH_OVERRIDE.SWITCH:
	get:
		return glyph_override
	set(value):
		_print("Prompt Override is now: " + INPUT_GLYPH_OVERRIDE.keys()[value])
		glyph_override = value
		prompt_override_changed.emit()
	
var _action_sets: Dictionary = {}  # set name -> handle
var current_action_set: String 
var keyboard_mouse_enabled: bool = true

var preferred_input_prompts: int:
	get: return glyph_override if glyph_override != INPUT_GLYPH_OVERRIDE.AUTO else _last_used_device


var _steam_ready: bool = false
var _resolve_attempts: int = 0
var _last_used_device: int = 0:
	get:
		return _last_used_device
	set(value):
		_last_used_device = value
		last_device_changed.emit(_last_used_device)
		_print("Active Controller: " + str(_last_used_device))


## The inputhandler will only listen out for Input Events from devices in this array
## Call add_active_controller or remove_active_controller to interfrace with it
var _active_input_devices: Array[int]

## These are the controllers that steam recognizes which includes devices that
## are and are not in the _active_input_devices.
var _steam_controllers: Array[int] = []


var _native_joypad_seen: bool = false # Prevents double firing when using the godot editor
var _digital_handles: Dictionary = {}  # action name -> handle
var _analog_handles: Dictionary = {}   # action name -> handle
var _digital_now: Dictionary = {}      # action name -> bool
var _digital_prev: Dictionary = {}     # action name -> bool
var _analog_now: Dictionary = {}       # action name -> Vector2

var _controller_glyphs: Dictionary = {} 
var _controller_glyph_dict: Dictionary[String, CompressedTexture2D]

var _mouse_delta: Vector2 = Vector2.ZERO
var _look_this_frame: Vector2 = Vector2.ZERO
#endregion

#region Godot callbacks
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	_register_controller_glyphs()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_delta += (event as InputEventMouseMotion).relative
	
	if event is InputEventKey or event is InputEventMouseButton:
		_set_last_used_device(KEYBOARD_MOUSE_DEVICE)

func _process(_delta: float) -> void:
	# Autoloads process before the rest of the scene, so read get_look() from _process() in your player code.
	_look_this_frame = _mouse_delta
	_mouse_delta = Vector2.ZERO
	_poll_steam()

func _print(text: String) -> void:
	print_rich("[b][color=light_blue]InputHandler: [/color][/b]" + text)
#endregion

#region Public Functions
func add_active_controller(handle: int) -> void:
	if _active_input_devices.has(handle) or not _steam_controllers.has(handle):
		return
	_active_input_devices.append(handle)
	Steam.activateActionSet(handle, _current_set_handle())
	active_input_devices_changed.emit()

func remove_active_controller(handle: int) -> void:
	_active_input_devices.erase(handle)
	_fix_last_used_device()
	active_input_devices_changed.emit()

func change_action_set(action_set_name: String) -> void:
	if not ACTION_SETS.has(action_set_name): return
	current_action_set = action_set_name
	_apply_steam_action_set()
	action_set_changed.emit(action_set_name)

func push_context(state: INPUT_STATE) -> void:
	input_context_stack.append(input_state)
	input_state = state

func pop_context() -> void:
	if input_context_stack.is_empty(): return
	input_state = input_context_stack.pop_back()

## Opens Steam's controller binding screen for the active controller (needs the Steam overlay).
## Returns false if there's no controller, Steam isn't initialised, or the overlay isn't available.
func show_binding_panel(device: int = -10) -> bool:
	if device == -10:
		device = _last_used_device
	
	if not is_controller_connected:
		return false
	return bool(Steam.showBindingPanel(device))

func get_active_controllers() -> Array:
	return _active_input_devices

func get_all_controllers() -> Array:
	return _steam_controllers

## Returns true if there are any _steam_controllers
var is_controller_connected: bool:
	get:
		return _steam_controllers.size() > 0

## Returns true if there are any _active_input_devices
var is_active_controller: bool:
	get:
		return _active_input_devices.size() > 0
	

func get_glyph(action: String, action_set_name: String) -> Texture2D:
	var target: int = _override_to_input_type(glyph_override)
	if target == -1 and _last_used_device == -16:
		target = 0
	if target == 0:
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey:
				return _get_key_glyph(_resolve_key(event as InputEventKey))
			return null
	
	
	var handle: int = _glyph_handle()
	if handle == 0 or not _digital_handles.has(action):
		return null
	var origin: int = _origin_for(action, handle, _resolve_set_handle(action_set_name))
	if target == -1:
		target = Steam.getInputTypeForHandle(handle) as int

	var translated: int = Steam.translateActionOrigin(target, origin) as int
	if translated != 0:
		origin = translated
	return _texture_for(origin) if origin != 0 else null

func _get_key_glyph(key: Key) -> Texture2D:
	var key_name: String = OS.get_keycode_string(key).to_lower()
	print("KEY NAME: " + key_name)
	var path: String = "res://addons/bgs_input_handler/keyboard_glyphs/keyboard_%s.svg" % key_name
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

func _resolve_key(event: InputEventKey) -> Key:
	if event.physical_keycode != KEY_NONE:
		return DisplayServer.keyboard_get_keycode_from_physical(event.physical_keycode)
	return event.keycode

func get_controller_glyph(handle: int) -> Texture2D:
	if handle == 0:
		return null
	if handle == KEYBOARD_MOUSE_DEVICE:
		return _controller_glyphs.get(KEYBOARD_MOUSE_DEVICE) as Texture2D
	if not _steam_ready:
		return null
	var input_type: int = Steam.getInputTypeForHandle(handle) as int
	return _controller_glyphs.get(input_type) as Texture2D

#endregion

#region Glyph Helpers
func _glyph_handle() -> int:
	if _active_input_devices.has(_last_used_device):
		return _last_used_device
	return _active_input_devices[0] as int if not _active_input_devices.is_empty() else 0

func _origin_for(action: String, handle: int, set_handle: int) -> int:
	var origins: Array = Steam.getDigitalActionOrigins(
		handle, set_handle, _digital_handles[action] as int) as Array
	return origins[0] as int if not origins.is_empty() else 0

func _texture_for(origin: int) -> Texture2D:
	var path: String = Steam.getGlyphPNGForActionOrigin(
		origin, GLYPH_SIZE as Steam.InputGlyphSize, GLYPH_FLAGS) as String
	print("glyph path: ", path)
	var img: Image = Image.load_from_file(path) if not path.is_empty() else null
	return ImageTexture.create_from_image(img) if img != null else null


func _override_to_input_type(type: INPUT_GLYPH_OVERRIDE) -> int:
	match type:
		INPUT_GLYPH_OVERRIDE.AUTO:
			return -1
		INPUT_GLYPH_OVERRIDE.KEYBOARD:
			return 0
		INPUT_GLYPH_OVERRIDE.XBOX:
			return Steam.INPUT_TYPE_XBOXONE_CONTROLLER
		INPUT_GLYPH_OVERRIDE.SWITCH:
			return Steam.INPUT_TYPE_SWITCH_PRO_CONTROLLER
		INPUT_GLYPH_OVERRIDE.PLAYSTATION:
			return Steam.INPUT_TYPE_PS4_CONTROLLER
		INPUT_GLYPH_OVERRIDE.STEAM:
			return Steam.INPUT_TYPE_STEAM_CONTROLLER
	return -1

func _register_controller_glyphs() -> void:
	_controller_glyph_dict = _load_glyph_svgs(CONTROLLER_GLYPHS_PATH)
	
	_controller_glyphs[Steam.InputType.INPUT_TYPE_GENERIC_XINPUT] =_controller_glyph_dict["generic"]
	_controller_glyphs[Steam.InputType.INPUT_TYPE_STEAM_CONTROLLER2] = _controller_glyph_dict["steam"]
	_controller_glyphs[Steam.InputType.INPUT_TYPE_STEAM_CONTROLLER] = _controller_glyph_dict["steam_old"]
	_controller_glyphs[Steam.InputType.INPUT_TYPE_STEAM_DECK_CONTROLLER] = _controller_glyph_dict["steamdeck"]
	_controller_glyphs[Steam.InputType.INPUT_TYPE_PS3_CONTROLLER] = _controller_glyph_dict["playstation3"]
	_controller_glyphs[Steam.InputType.INPUT_TYPE_PS4_CONTROLLER] = _controller_glyph_dict["playstation4"]
	_controller_glyphs[Steam.InputType.INPUT_TYPE_PS5_CONTROLLER] = _controller_glyph_dict["playstation5"]
	_controller_glyphs[Steam.InputType.INPUT_TYPE_SWITCH_PRO_CONTROLLER] = _controller_glyph_dict["playstation5"]
	_controller_glyphs[Steam.InputType.INPUT_TYPE_SWITCH2_PRO_CONTROLLER] = _controller_glyph_dict["playstation5"]
	_controller_glyphs[Steam.InputType.INPUT_TYPE_XBOX360_CONTROLLER] = _controller_glyph_dict["xbox360"]
	_controller_glyphs[Steam.InputType.INPUT_TYPE_XBOXONE_CONTROLLER] = _controller_glyph_dict["xboxone"]
	_controller_glyphs[KEYBOARD_MOUSE_DEVICE] = _controller_glyph_dict["keyboard"]

func _load_glyph_svgs(folder: String) -> Dictionary[String, CompressedTexture2D]:
	var result: Dictionary[String, CompressedTexture2D] = {}

	var dir: DirAccess = DirAccess.open(folder)
	if dir == null:
		push_error("Can't open %s: %s" % [folder, error_string(DirAccess.get_open_error())])
		return result

	for file_name: String in dir.get_files():
		# "controller_generic.svg.import" / "controller_generic.svg.remap" -> "controller_generic.svg"
		var clean_name: String = file_name.trim_suffix(".remap").trim_suffix(".import")
		if clean_name.get_extension().to_lower() != "svg":
			continue

		var key: StringName = StringName(clean_name.get_basename().trim_prefix("controller_"))
		if result.has(key):
			continue  # editor lists both foo.svg and foo.svg.import

		var texture: CompressedTexture2D = load(folder.path_join(clean_name)) as CompressedTexture2D
		if texture == null:
			push_warning("Failed to load %s as CompressedTexture2D" % clean_name)
			continue

		result[key] = texture

	return result
#endregion

#region Input.is_action Replacement
## Replacement for Input.is_action_pressed [br]
## Returns true when a designated Input Action is currently being pressed
func is_action_pressed(action: StringName) -> bool:
	return (InputMap.has_action(action) and Input.is_action_pressed(action)) or _steam_down(String(action))


## Replacement for Input.is_action_released [br]
## Returns true when a designated Input Action is not currently being pressed
func is_action_released(action: StringName) -> bool:
	return not is_action_pressed(action)

## Replacement for Input.is_action_just_pressed [br]
## Returns whether a designated Input Action was just pressed
func is_action_just_pressed(action: StringName) -> bool:
	return (InputMap.has_action(action) and Input.is_action_just_pressed(action)) \
		or (_steam_down(String(action)) and not _steam_was_down(String(action)))

## Replacement for Input.is_action_just_released [br]
## Returns whether a designated Input Action was just released
func is_action_just_released(action: StringName) -> bool:
	return (InputMap.has_action(action) and Input.is_action_just_released(action)) \
		or (not _steam_down(String(action)) and _steam_was_down(String(action)))


func get_move() -> Vector2:
	var keyboard: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var pad: Vector2 = _analog_now.get("move", Vector2.ZERO) as Vector2
	return (keyboard + pad).limit_length(1.0)


## Per-frame look delta (mouse motion plus controller look). Don't multiply by delta time.
func get_look() -> Vector2:
	var pad: Vector2 = _analog_now.get("look", Vector2.ZERO) as Vector2
	return _look_this_frame * MOUSE_LOOK_SENSITIVITY + pad * PAD_LOOK_SENSITIVITY
#endregion

#region Input State Machine
func _input_state_enter(state: INPUT_STATE) -> void:
	match state:
		INPUT_STATE.GAMEPLAY:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		INPUT_STATE.MENU:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		INPUT_STATE.DIALOGUE:
			Input.mouse_mode = Input.MOUSE_MODE_CONFINED
		INPUT_STATE.CONSOLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	
	change_action_set(STATE_ACTION_SETS[state])

func _input_state_exit(state: INPUT_STATE) -> void:
	match state:
		INPUT_STATE.GAMEPLAY:
			pass
#endregion

#region Complicated Steam Logic
## Starts Steam and Steam Input. Safe to call more than once. Returns true when Steam Input is ready.
## If Steam isn't running it only warns, and keyboard/mouse input keeps working.
func init() -> bool:
	if _steam_ready:
		return true

	var in_editor: bool = OS.has_feature("editor")

	# Editor: pretend to be Spacewar (480). Exported build: pass 0 so Steam uses the App ID it launched
	# the game with. Hardcoding 480 in a shipped build makes Steam treat it as Spacewar and ignore your
	# Steamworks Steam Input settings.
	var app_id: int = EDITOR_APP_ID if in_editor else 0

	# embed_callbacks = true lets GodotSteam run Steam's callbacks (and Steam Input's RunFrame) for you.
	# If your game already initialises Steam somewhere else, delete this block.
	var init_result: Dictionary = Steam.steamInitEx(app_id, true)
	if int(init_result.get("status", -1)) != 0:
		push_warning("Steam init failed: %s" % str(init_result))
		return false

	if not Steam.inputInit(false):
		push_warning("Steam Input failed to initialise.")
		return false

	if in_editor:
		# Steam needs a real file-system path, not res://, and this only works from the editor.
		# In a build launched through Steam, the manifest path set in Steamworks is used instead.
		var manifest: String = ProjectSettings.globalize_path(MANIFEST_PATH)
		if OS.get_name() == "Windows":
			manifest = manifest.replace("/", "\\")
		if not Steam.setInputActionManifestFilePath(manifest):
			push_warning("Steam rejected the manifest path: %s" % manifest)
			return false

	# Action set and action handles are resolved in _poll_steam() once the manifest has loaded.
	# Controllers are picked up and added to _active_controllers by the first _refresh_steam_controllers().
	_steam_ready = true
	
	_fix_last_used_device()
	return true

func _poll_steam() -> void:
	if not _steam_ready:
		return

	_refresh_steam_controllers()

	# Handles can come back as 0 until Steam has finished loading the manifest, so retry until they're valid.
	if _current_set_handle() == 0:
		_resolve_handles()
		if _current_set_handle() == 0:
			_resolve_attempts += 1
			if _resolve_attempts == 300:
				_print("Action set '%s' still has no handle. The manifest isn't loading (wrong path in Steamworks, unpublished settings, or a parse error)." % current_action_set)
			return
		# Controllers added before the handles were valid couldn't activate a set yet.
		_apply_steam_action_set()

	_digital_prev = _digital_now.duplicate()
	for action: String in DIGITAL_ACTIONS:
		var action_handle: int = _digital_handles[action] as int
		var presser: int = 0
		for handle: int in _active_input_devices:
			var data: Dictionary = Steam.getDigitalActionData(handle, action_handle) as Dictionary
			if (data.get("active", false) as bool) and (data.get("state", false) as bool):
				presser = handle
				break

		var down: bool = presser != 0
		var was_down: bool = _digital_prev.get(action, false) as bool
		_digital_now[action] = down

		if down and not was_down:
			_set_last_used_device(presser)
		if down != was_down and STEAM_UI_MAP.has(action):
			_emit_ui_action(STEAM_UI_MAP[action] as StringName, down)

	for action: String in ANALOG_ACTIONS:
		var action_handle: int = _analog_handles[action] as int
		var strongest: Vector2 = Vector2.ZERO
		for handle: int in _active_input_devices:
			var data: Dictionary = Steam.getAnalogActionData(handle, action_handle) as Dictionary
			var value: Vector2 = Vector2(data.get("x", 0.0) as float, data.get("y", 0.0) as float)
			if value.length_squared() > strongest.length_squared():
				strongest = value
		# "move" is a joystick: Steam reports +Y as up, Godot's convention is -Y as up, so flip it.
		# "look" is absolute_mouse: values are mouse-style per-frame deltas. Flip Y only if your camera feels inverted.
		if action == "move" or LOOK_FLIP_Y:
			strongest.y = -strongest.y
		_analog_now[action] = strongest

func _resolve_handles() -> void:
	if not _steam_ready: return
	
	for action_set: String in ACTION_SETS:
		_action_sets[action_set] = Steam.getActionSetHandle(action_set) as int
	
	for action: String in DIGITAL_ACTIONS:
		_digital_handles[action] = int(Steam.getDigitalActionHandle(action))
	for action: String in ANALOG_ACTIONS:
		_analog_handles[action] = int(Steam.getAnalogActionHandle(action))
	

func _apply_steam_action_set() -> void:
	if not _steam_ready:
		return
	var set_handle: int = _current_set_handle()
	if set_handle == 0: return
	for handle: int in _active_input_devices:
		Steam.activateActionSet(handle, set_handle)

func _resolve_set_handle(action_set_name: String) -> int:
	if action_set_name.is_empty():
		return _current_set_handle()
	if not _action_sets.has(action_set_name):
		push_warning("Unknown action set '%s'" % action_set_name)
	return _action_sets.get(action_set_name, 0) as int

func _current_set_handle() -> int:
	return _action_sets.get(current_action_set, 0) as int

func _steam_down(action: String) -> bool:
	return bool(_digital_now.get(action, false))


func _steam_was_down(action: String) -> bool:
	return bool(_digital_prev.get(action, false))
#endregion

#region Controller Management
## Get all the controllers that Steam currently detects
func _refresh_steam_controllers() -> void:
	var raw: Array = Steam.getConnectedControllers() as Array
	var handles: Array[int] = []
	for handle: int in raw:
		handles.append(handle)
	if handles == _steam_controllers:
		return
	var previous: Array[int] = _steam_controllers
	_steam_controllers = handles
	_sync_active_controllers(previous)

## Erase old controllers and add new ones to _active_input_devices when necessary
func _sync_active_controllers(previous: Array[int]) -> void:
	for handle: int in previous:
		if not _steam_controllers.has(handle):
			_active_input_devices.erase(handle)
	for handle: int in _steam_controllers:
		if not previous.has(handle):
			add_active_controller(handle)
	_fix_last_used_device()


func _fix_last_used_device() -> void:
	if _last_used_device == KEYBOARD_MOUSE_DEVICE and keyboard_mouse_enabled:
		return
	if _active_input_devices.has(_last_used_device):
		return
	if not _active_input_devices.is_empty():
		_set_last_used_device(_active_input_devices[0])
	elif keyboard_mouse_enabled:
		_set_last_used_device(KEYBOARD_MOUSE_DEVICE)

func _set_last_used_device(device: int) -> void:
	if device == _last_used_device:
		return
	var before: int = preferred_input_prompts
	_last_used_device = device
	if preferred_input_prompts != before:
		preferred_input_prompts_changed.emit(preferred_input_prompts)
#endregion

## Forwards Steam actions to Godot's UI Actions. Forwarding them is necessary
## so that you can define UI actions in your Steam Manifest and have everything work as expected
## they just need to be defined in STEAM_UI_MAP
func _emit_ui_action(action: StringName, pressed: bool) -> void:
	if _native_joypad_seen: return
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = pressed
	event.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(event)
