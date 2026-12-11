# What is this?
SteamInput is annoying to interface with. After many hours of work I present I put together a pretty good InputHandler that properly interfaces with [GodotSteam](https://codeberg.org/godotsteam/godotsteam) and [SteamInput](https://partner.steamgames.com/doc/features/steam_controller) to allow you to use [SteamInput's In-Game Actions](https://partner.steamgames.com/doc/features/steam_controller/iga_file) easily in any Godot project +4.x.

<img width="853" height="316" alt="2026_12_11-13:21:59" src="https://github.com/user-attachments/assets/9378f8d7-d818-4a2c-b166-f0b788a55ed5"/>

# Features
- In-Game Action support
- Action Set support
- Automatic Action Set Switching
- Keyboard Fallback
- Dynamic `In-Game Action` Control Glyphs
- Input Device Glyphs


# Requirements
- Steam App ID
- [GodotSteam](https://codeberg.org/godotsteam/godotsteam)
- steam_input_manifest file that includes your actions (template can be found [here](https://github.com/Bnuey/godot-steam-input-handler/tree/main/addons/bgs_input_handler/steam_input))
- controller mapping vdf (template can be found [here](https://github.com/Bnuey/godot-steam-input-handler/tree/main/addons/bgs_input_handler/steam_input))

# Installation
- Grab the latest version from the [Releases](https://github.com/Bnuey/godot-steam-input-handler/releases) tab and drop bgs_input_handler into your Godot Project's addons folder.
- Enable the addon in Project Settings > Plugins

# Setup
Ensure your steam_input_manifest is properly set in Steamworks/Application/SteamInput
(I recommend uploading a folder alongside your game executable called steam_input and SteamInput related files in there)
<img width="1394" height="283" alt="2026_12_11-13:40:57" src="https://github.com/user-attachments/assets/a5599a1b-b6bf-457f-8b14-e8414ba93a65" />
<img width="769" height="353" alt="2026_12_11-13:31:05" src="https://github.com/user-attachments/assets/2231ba8d-80d4-4837-a969-ed026bac6e1c" />
<img width="649" height="169" alt="2026_12_11-13:31:57" src="https://github.com/user-attachments/assets/ca0848f6-4798-491f-ba09-9401dbc49cf1" />

<img width="382" height="177" alt="2026_12_11-14:30:11" src="https://github.com/user-attachments/assets/39875367-2f21-44e3-a883-eb323d1dda70" />

Make a second steam_input folder INSIDE your Godot Project that contains the same files.
When running the Godot Editor, Steam doesn't know where to find the steam_input_manifest so you have to create a second version of it in the project and direct steam to it via the MANIFEST_PATH (see below)

Open InputHandler.gd which was automatically added in the ProjectSettings > Globals tab when you enabled the plugin. Set all of the following constants:
- EDITOR_APP_ID = Your game's AppID
- MANIFEST_PATH = (your steam_input folder inside your Godot Project (IE res://steam_input/steam_input_manifest.vdf)
- ACTION_SETS = Any action sets you have defined, by default you need at least one
- DIGITAL_ACTIONS = Your digital actions (Interact, Reload, Jump, Crouch)
- ANALOG_ACTIONS = Your Analog actions (Move, Look)
- STEAM_UI_MAP = The steam actions that are intended to control the menus. These inputs will be forwarded to Godot's built in UI actions. This allows you to rebind menu navigation if you want to

## Godot Controls
Ensure that all of your actions inside of Godot do not have controls for controllers, only keyboard.
Keyboard controls are handled through Godot directly and Controllers are handled through SteamInput

# Usage
The `Public Functions` code region in InputHandler.gd has everything you should need to interface with SteamInput.

The InputHandler will only accept input from devices that are in the _active_input_devices list. 


### add_active_controller(handle: int)
Adds a given controller handle to active_input_devices

### remove_active_controller(handle: int)
Removes a given controller handle from active_input_devices

### change_action_set(action_set_name: String)
Changes the action set to a different one defined in your input_manifest

### show_binding_panel(device: int = -10) -> bool
Opens Steam's controller binding screen for the active controller (needs the Steam overlay).
Returns false if there's no controller, Steam isn't initialised, or the overlay isn't available.

### get_glyph(action: String, action_set_name: String) -> Texture2D
Get the input icon for a given `action` on a given `action_set`

### get_controller_glyph(handle: int) -> Texture2D
Gets the proper controller icon based on the inputted controller handle

# Demo.tscn
If you open the demo.tscn scene (res://addons/bgs_input_handler/demo/demo.tscn) you can see if Steam is detecting your controllers, add them to the active controllers, and see if Input Glyphs are working properly

Input Glyphs are the last thing in the chain, so if those are working that means everything is set up correctly (steamworks, input_manifest, action sets, actions, **actions bound to buttons**, glyph params are set properly)

# Roadmap
This is definitely not a perfect solution that can be improved in many different ways. It's more so a great starting point for someone trying to use Game Actions in their own project. The features listed below would bring my InputHandler closer to my finalized vision.

- [ ] Support for multiple players
- [ ] Better Error Handling
- [ ] Option for Menu Navigation Forwarding
- [ ] Automatic Action Sets and Game Actions
- [ ] Keyboard glyphs that work
