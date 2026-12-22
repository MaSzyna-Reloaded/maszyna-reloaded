class_name SettingPlugin
extends SettingToggle

## The switch of a plugin taken at run time (RuntimePluginServer): on or off from the next start, with
## an info button asking for everything the plugin says of itself

## The info button was pressed: the screen shows the plugin's manifest
signal info_requested

## The plugin as RuntimePluginServer.plugin_get_list() has it
var plugin: Dictionary = {}


func _on_info_button_pressed() -> void:
    info_requested.emit()
