extends Node

## The game, registered with the plugins taken at run time (RuntimePluginServer) as the component a
## plugin requires by `maszyna-reloaded`. An autoload before RuntimePlugins, which loads the plugins and
## checks what they require.

const NAME: String = "maszyna-reloaded"
## The game's own version, major.minor.patch, as a plugin's requirement bounds it
const VERSION: String = "1.0.0"
## The author a plugin of the game's own team names in its plugin.json: only the plugins of any other
## author raise the warning of running their code
const OFFICIAL_AUTHOR: String = "MaSzyna Reloaded"


func _init() -> void:
    RuntimePluginServer.component_register(NAME, VERSION)
