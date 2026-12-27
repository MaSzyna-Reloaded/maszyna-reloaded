class_name SettingPlugin
extends SettingToggle

## The switch of a plugin taken at run time (RuntimePluginServer): on or off from the next start, with
## an info button asking for everything the plugin says of itself

## The info button was pressed: the screen shows the plugin's manifest
signal info_requested

## The warning button was pressed: the screen shows where the plugin was found
signal warning_requested

## The plugin as RuntimePluginServer.plugin_get_list() has it
var plugin: Dictionary = {}


## Takes the plugin as RuntimePluginServer.plugin_get_list() has it; one found in several directories
## gets the warning button
func plugin_assign(listed: Dictionary) -> void:
    plugin = listed
    %WarningButton.visible = listed["dir_paths"].size() > 1


func _on_warning_button_pressed() -> void:
    warning_requested.emit()


func _on_info_button_pressed() -> void:
    info_requested.emit()
