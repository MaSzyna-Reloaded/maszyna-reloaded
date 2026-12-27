extends Control

## The settings, over the screen that opened it, in a window of the game (UIWindow): the graphics
## quality preset on top, the sections on the left, the settings of the selected one on the right,
## built from settings.json. A
## change is in effect at once; "Save" writes the changes to the file and closes; "Discard
## changes", once the player confirms it, puts back what the file holds - what there was when the
## screen opened - and closes; the close button and Escape ask whether to save or to discard, or
## close at once when nothing was changed. Tab
## and Shift+Tab walk the preset, the sidebar, the page and the buttons. The project's settings that a server
## reads at its init take effect on the next start (setting_row.gd). The window (UIWindow) keeps
## the keys and the mouse to itself.
##
## settings.json lists "sections", each with a "title" and its "settings"; the plugins add their own
## through UserSettings (UserSettingsProvider), a section of a title the file has adding its settings to it. A setting has a "title",
## a "store" ("project": "key" is the full name of a project setting; "user": "section" and "key"
## of UserSettings), a "type" ("bool", "int", "float", "String" - a text typed into a field), a
## "default" for a "user" one (a project setting has the project's own: SettingRow.get_default_value())
## and, for a number, a "hint"
## with its "hint_string" as a property hint of that kind has it: "range" "min,max,step,suffix:m",
## "enum" "Name:value,Name:value"; "hint": "resolution" is the window's size, its choices made from
## the screen, and "folder" a project setting naming a file, shown as its folder with a button that
## opens it in the file manager, and "game_dir" the game directory (a "user" String), changed in the
## GameDirWindow, and "cache_size" the caches' maximum size in bytes, its choices the core's
## (ResourceCacheServer.max_size_get_choices()). Titles and choice names are msgids. "advanced":
## true puts a setting under the section's folded "Advanced". "excludes" names the keys of the section's settings that
## cannot be switched on while this one is on (TAA or MSAA and FXAA); "depends_on" the key of the
## one that has to be on for this one to be changed; "disabled_by" the key of the one that keeps it
## from being changed while it is on - or, with "disabled_by_values", while it has one of them
## (TAA while the upscaling is FSR 2.2). "restart_required": true marks one that takes effect only after
## the game restarts - a change of it lights the note above the buttons, and Save asks whether to
## restart.
##
## settings.json's "presets" (UserSettings.preset_list(), each a "name", a "title" and its "values"
## by section and key) are chosen above every section, at the top of the window (SettingPreset):
## every value of the chosen one is set at once and shown on every page (apply_preset()).
##
## A section with "runtime_plugins" in place of its "settings" holds a switch for each plugin the
## game found in the plugin directories (RuntimePluginServer.plugin_get_list()), the player's choice kept in
## UserSettings, section "plugins", a key per plugin's directory; a switch takes effect at the next start.
##
## A section with a "repeat_group" besides its "settings" has the group's settings once for each of
## the things the section counts - monitors, say: "count_section" and "count_key" name the setting of
## the section that says how many, "section_template" the UserSettings section of each ("%d" its
## number from 0) and "instance_title" the name of each ("%d" its number from 1), put before the
## title of every setting. The rows of every instance up to the count's largest are there; one beyond
## the count set is unavailable.
##
## A section with an "input_group" in place of its "settings" holds the keys of the input actions
## of that group (InputBindings.GROUPS), a row each (setting_input.gd): the player's binding of an
## action is in effect at once, saved and discarded as any setting. A keyboard preset chosen above
## any key section sets the keys of every key section at once.

const PAGE: PackedScene = preload("settings_page.tscn")
const TOGGLE: PackedScene = preload("setting_toggle.tscn")
## A plugin's switch, with its info button
const PLUGIN: PackedScene = preload("setting_plugin.tscn")
const SLIDER: PackedScene = preload("setting_slider.tscn")
const OPTION: PackedScene = preload("setting_option.tscn")
const RESOLUTION: PackedScene = preload("setting_resolution.tscn")
const CACHE_SIZE: PackedScene = preload("setting_cache_size.tscn")
const FOLDER: PackedScene = preload("setting_folder.tscn")
const GAME_DIR: PackedScene = preload("setting_game_dir.tscn")
const TEXT: PackedScene = preload("setting_text.tscn")
const INPUT: PackedScene = preload("setting_input.tscn")
## Above a key section's rows: the search of its actions and the titles of their keyboard's and
## pad's columns
const INPUT_HEADER: PackedScene = preload("setting_input_header.tscn")

## The upscaling the player chooses (settings.json "upscaling"): off, or the viewport's mode
const UPSCALING_OFF: int = 0
const UPSCALING_MODES: Array[Viewport.Scaling3DMode] = [
    # off is bilinear at full scale, which scales nothing
    Viewport.SCALING_3D_MODE_BILINEAR,
    Viewport.SCALING_3D_MODE_BILINEAR,
    Viewport.SCALING_3D_MODE_FSR,
    Viewport.SCALING_3D_MODE_FSR2,
]
## The 3D render scale is set in percent, Viewport.scaling_3d_scale is a fraction
const PERCENT: float = 100.0
## Godot's own FSR sharpness (Viewport.fsr_sharpness)
const FSR_SHARPNESS_DEFAULT: float = 0.2
## Part of the screen the settings window takes
const WINDOW_RATIO: float = 0.76
## The note above the buttons, shown while a change of a setting that takes effect after a restart
## waits for one - every other setting takes effect at once

## The bank the screen and its pages play from
@export var sounds: SfxBank = null
## The window the settings stand in, a window of its own so the keys stay in it - none for a panel
## beside the game, which keeps the keys from the game itself (settings_panel.gd)
@export var window: UIWindow = null

## One page per section, in the order of the sidebar, and the sections' titles in the same order
var _pages: Array[SettingsPage] = []
var _titles: PackedStringArray = []
## The rows of every key section - a keyboard preset sets them all
var _input_rows: Array[SettingInput] = []
## Page the sidebar has selected
var _page: int = 0
var _ui_sounds: SfxPlayer


func _ready() -> void:
    _ui_sounds = SfxPlayer.new()
    _ui_sounds.bank = sounds
    add_child(_ui_sounds)
    UserSettings.config_changed.connect(_apply_graphics)
    UserSettings.config_changed.connect(_update_restart_note)
    _apply_graphics()
    var notes: PackedStringArray = []
    # the game's settings (settings.json) with the sections the plugins added to them - those taken at
    # run time (RuntimePluginServer) too, whose library registers its own as it is loaded
    var sections: Array = UserSettings.get_declarations()["sections"]
    # a key row names the section of an action in conflict with its own, any section's
    var group_titles: Dictionary[String, String] = {}
    for section: Dictionary in sections:
        if section.has("input_group"):
            group_titles[section["input_group"]] = section["title"]
    for section: Dictionary in sections:
        var settings: Array = section.get("settings", [])
        # a key section: a row per action of the group, its value the action's events
        if section.has("input_group"):
            for action: String in InputBindings.get_actions(section["input_group"]):
                settings.append({
                    "title": action.capitalize(),
                    "store": "user",
                    "section": InputBindings.SETTINGS_SECTION,
                    "key": action,
                    "type": "input",
                    "default": InputBindings.get_default_events(action),
                })
        # a plugins section: a switch per plugin found, one that cannot be turned on saying why
        if section.get("runtime_plugins", false):
            for plugin: Dictionary in RuntimePluginServer.plugin_get_list():
                var title: String = "%s %s" % [plugin["name"], plugin["version"]]
                if plugin["reasons"]:
                    title += " (%s)" % ", ".join(plugin["reasons"])
                settings.append({
                    "title": title,
                    "store": "user",
                    "section": RuntimePluginServer.plugin_get_settings_section(),
                    "key": plugin["dir_name"],
                    "type": "bool",
                    "hint": "plugin",
                    "plugin": plugin,
                    "default": false,
                    "restart_required": true,
                })
        # a repeat group: the group's settings once for each instance the count can reach
        if section.has("repeat_group"):
            var group: Dictionary = section["repeat_group"]
            var count_setting: Dictionary = settings.filter(
                func(setting: Dictionary) -> bool: return setting["key"] == group["count_key"]
            )[0]
            var most: int = int(count_setting["hint_string"].split(",")[1])
            for instance: int in most:
                for group_setting: Dictionary in group["settings"]:
                    var instance_setting: Dictionary = group_setting.duplicate()
                    instance_setting["title"] = "%s: %s" % [group["instance_title"] % (instance + 1), group_setting["title"]]
                    instance_setting["store"] = "user"
                    instance_setting["section"] = group["section_template"] % instance
                    instance_setting["instance"] = instance
                    instance_setting["count_key"] = group["count_key"]
                    instance_setting["row_id"] = "%s#%d" % [group_setting["key"], instance]
                    settings.append(instance_setting)
        var page: SettingsPage = PAGE.instantiate()
        page.sounds = sounds
        page.visible = false
        if section.has("input_group"):
            var header: SettingInputHeader = INPUT_HEADER.instantiate()
            header.search_changed.connect(page.filter_rows)
            header.keyboard_preset_chosen.connect(apply_keyboard_preset)
            page.add_header(header)
        # a setting names the ones it excludes or depends on by their key; the rows are known once
        # all are built
        var rows: Dictionary[String, SettingRow] = {}
        for setting: Dictionary in settings:
            var row: SettingRow = (
                PLUGIN if setting.get("hint") == "plugin"
                else TOGGLE if setting["type"] == "bool"
                else INPUT if setting["type"] == "input"
                else SLIDER if setting.get("hint") == "range"
                else RESOLUTION if setting.get("hint") == "resolution"
                else CACHE_SIZE if setting.get("hint") == "cache_size"
                else FOLDER if setting.get("hint") == "folder"
                else GAME_DIR if setting.get("hint") == "game_dir"
                else TEXT if setting["type"] == "String"
                else OPTION
            ).instantiate()
            row.title = setting["title"]
            row.store = SettingRow.STORES[setting["store"]]
            row.section = setting.get("section", "")
            row.key = setting["key"]
            row.default_value = SettingRow.get_default_value(setting)
            row.hint_string = setting.get("hint_string", "")
            row.restart_required = setting.get("restart_required", false)
            if setting.get("advanced", false):
                page.add_advanced_row(row)
            else:
                page.add_row(row)
            rows[setting.get("row_id", row.key)] = row
            if row is SettingPlugin:
                row.plugin_assign(setting["plugin"])
                row.info_requested.connect(show_plugin_info.bind(row))
                row.warning_requested.connect(show_plugin_duplicates.bind(row))
            if row is SettingGameDir:
                row.game_dir_chosen.connect(choose_game_dir.bind(row))
            if row is SettingInput:
                row.group_titles = group_titles
                _input_rows.append(row)
        for setting: Dictionary in settings:
            var row: SettingRow = rows[setting.get("row_id", setting["key"])]
            # an instance beyond the first is available while the count reaches it
            if setting.get("instance", 0) > 0:
                var count_row: SettingRow = rows[setting["count_key"]]
                row.disabling_rows.append(count_row)
                row.disabling_values = range(1, setting["instance"] + 1)
                count_row.affected_rows.append(row)
            for excluded: String in setting.get("excludes", []):
                rows[excluded].excluding_rows.append(row)
                row.affected_rows.append(rows[excluded])
            if setting.has("depends_on"):
                row.required_rows.append(rows[setting["depends_on"]])
                rows[setting["depends_on"]].affected_rows.append(row)
            if setting.has("disabled_by"):
                row.disabling_rows.append(rows[setting["disabled_by"]])
                rows[setting["disabled_by"]].affected_rows.append(row)
                row.disabling_values = setting.get("disabled_by_values", [])
        page.cancelled.connect(ask_save_or_discard)
        page.navigate_down.connect(focus_actions)
        page.navigate_left.connect(focus_section_list)
        page.focus_requested.connect(focus_page)
        %Content.add_child(page)
        _pages.append(page)
        _titles.append(section["title"])
        notes.append(str(settings.filter(
            func(setting: Dictionary) -> bool: return not setting.get("advanced", false)
        ).size()))
    for page: SettingsPage in _pages:
        page.remember_values()
    # the list selects its first row and reports it back, so the first page shows from here on
    %SectionList.set_rows(_titles, notes)


## Shows what is in effect now
func open() -> void:
    _ui_sounds.play(&"list_item_click")
    %Preset.revert()
    for page: SettingsPage in _pages:
        page.revert()
        page.remember_values()
    _update_restart_note()
    visible = true
    if window:
        window.show_part(WINDOW_RATIO)
    focus_section_list()


## Saved; a change that takes effect after a restart asks whether to restart now
func save() -> void:
    _ui_sounds.play(&"load_scenery")
    UserSettings.save_config()
    if _pages.any(func(page: SettingsPage) -> bool: return page.needs_restart()):
        %RestartDialog.ask()
        return
    _close()


## The game starts again with what it was started with - the saved settings are read then
func restart() -> void:
    var arguments: PackedStringArray = OS.get_cmdline_args()
    var user_arguments: PackedStringArray = OS.get_cmdline_user_args()
    if user_arguments:
        arguments.append("--")
        arguments.append_array(user_arguments)
    OS.set_restart_on_exit(true, arguments)
    get_tree().quit()


## Every setting back to the default, in effect at once like any change - "Save" keeps it,
## "Discard changes" brings back what the file holds
func restore_defaults() -> void:
    _ui_sounds.play(&"list_item_click")
    for page: SettingsPage in _pages:
        page.restore_defaults()


## The keys of every key section set for a keyboard - an InputBindings.KeyboardPreset - in effect at
## once like any change, applied and drawn once for all the rows; the pad's bindings stay
func apply_keyboard_preset(preset: int) -> void:
    _ui_sounds.play(&"list_item_click")
    InputBindings.change_at_once(
        func() -> void:
            for row: SettingInput in _input_rows:
                row.apply_keyboard_preset(preset)
    )


## Every value of the preset set at once (UserSettings.preset_set()), in effect at once like any
## change, and every page shows them - a preset holds settings of many sections
func apply_preset(preset: String) -> void:
    _ui_sounds.play(&"list_item_click")
    UserSettings.preset_set(preset)
    for page: SettingsPage in _pages:
        page.revert()


## "Discard changes": the changes go once the player confirms it
func cancel() -> void:
    %DiscardDialog.ask()


## The close button and Escape, wherever the focus is (editing a value aside, which Escape ends):
## the player chooses whether the changes are saved or discarded - with nothing changed it closes
func ask_save_or_discard() -> void:
    if not UserSettings.is_config_changed():
        _ui_sounds.play(&"back_button")
        _close()
        return
    %CloseDialog.ask()


## Nothing is saved while the screen is open, so the file still holds what there was when it opened
func discard() -> void:
    _ui_sounds.play(&"back_button")
    UserSettings.load_config()
    for page: SettingsPage in _pages:
        page.revert()
    _close()


## In the menu the directory chosen on its page is set at once, like any other setting
func choose_game_dir(path: String, row: SettingGameDir) -> void:
    row.set_game_dir(path)


## The preset, the sidebar, the page and the buttons are exclusive; every way between them ends
## here. Left and right on the preset choose it, Enter goes to the next one (the scene's wiring).
func focus_preset() -> void:
    %SectionList.release_section_focus()
    _pages[_page].release_section_focus()
    %ActionsSection.release_section_focus()
    %ActionButtons.release_button_focus()
    %PresetSection.grab_section_focus()


func focus_section_list() -> void:
    %PresetSection.release_section_focus()
    _pages[_page].release_section_focus()
    %ActionsSection.release_section_focus()
    %ActionButtons.release_button_focus()
    %SectionList.grab_section_focus()


## Everything a plugin says of itself - what its manifest holds and what it requires - in a notice
func show_plugin_info(row: SettingPlugin) -> void:
    var plugin: Dictionary = row.plugin
    var lines: PackedStringArray = []
    if plugin["description"]:
        lines.append(plugin["description"])
        lines.append("")
    lines.append("%s: %s" % [tr("Version"), plugin["version"]])
    lines.append("%s: %s" % [tr("Author"), plugin["author"] if plugin["author"] else "-"])
    lines.append("%s: %s" % [tr("Directory"), plugin["dir_path"]])
    lines.append("%s:" % tr("Requires") if plugin["requirements"] else "%s: -" % tr("Requires"))
    %PluginInfoDialog.title = plugin["name"]
    %PluginInfoDialog.message = "\n".join(lines)
    %PluginInfoDialog.details = plugin["requirements"]
    %PluginInfoDialog.ask()


## Where a plugin of one name was found, which of them it is loaded from first
func show_plugin_duplicates(row: SettingPlugin) -> void:
    var paths: PackedStringArray = []
    for path: String in row.plugin["dir_paths"]:
        paths.append("• %s" % _plugin_directory_name(path))
    %PluginInfoDialog.title = row.plugin["name"]
    %PluginInfoDialog.message = tr("The plugin was found in several directories. It is loaded from the first of them:")
    %PluginInfoDialog.details = paths
    %PluginInfoDialog.ask()


## A directory of a plugin as the player knows it: what the game carries itself (res://) is its built-in
## plugins, user:// is the place on the disk it stands in
func _plugin_directory_name(path: String) -> String:
    if path.begins_with("res://"):
        return tr("<Builtin>")
    return ProjectSettings.globalize_path(path)


func focus_page() -> void:
    %PresetSection.release_section_focus()
    %SectionList.release_section_focus()
    %ActionsSection.release_section_focus()
    %ActionButtons.release_button_focus()
    _pages[_page].grab_section_focus()


## The buttons take the keys themselves (UIActionButtons): left and right choose, Enter presses
func focus_actions() -> void:
    %PresetSection.release_section_focus()
    %SectionList.release_section_focus()
    _pages[_page].release_section_focus()
    %ActionsSection.grab_section_focus()
    %ActionButtons.grab_button_focus()


func _update_restart_note() -> void:
    %Note.visible = _pages.any(func(page: SettingsPage) -> bool: return page.needs_restart())


func _close() -> void:
    %PresetSection.release_section_focus()
    %SectionList.release_section_focus()
    _pages[_page].release_section_focus()
    %ActionsSection.release_section_focus()
    %ActionButtons.release_button_focus()
    if window:
        window.hide()
    visible = false


## Tab and Shift+Tab walk the preset, the sidebar, the page and the buttons, round; none of them
## takes Tab itself (the buttons' row has tab_walks_buttons off), so the key does nothing more there
func _on_settings_window_window_input(event: InputEvent) -> void:
    var step: int = 0
    if event.is_action_pressed("menu_next_section", true, true):
        step = 1
    elif event.is_action_pressed("menu_previous_section", true, true):
        step = -1
    else:
        return
    # an edited row takes Tab itself, between its control and its value field
    if _pages[_page].is_editing():
        return
    window.set_input_as_handled()
    # a value being typed is left - and taken - with the section
    window.gui_release_focus()
    var sections: Array[Callable] = [focus_preset, focus_section_list, focus_page, focus_actions]
    var at: int = 1
    if %PresetSection.focused:
        at = 0
    elif _pages[_page].focused:
        at = 2
    elif %ActionsSection.focused:
        at = 3
    sections[wrapi(at + step, 0, sections.size())].call()


func _on_section_list_item_selected(index: int) -> void:
    if index < 0:
        return
    _pages[_page].visible = false
    _page = index
    _pages[_page].visible = true


## The Graphics section's values that live on the viewport, not in a reader of their own (the
## window's are GameWindow's) - the sky takes its own from UserSettings (SkyEnvironment). The defaults
## are the project's own, so nothing changes until the player sets it.
func _apply_graphics() -> void:
    var viewport: Viewport = get_tree().root.get_viewport()
    viewport.msaa_3d = UserSettings.get_setting("render", "msaa_3d", Viewport.MSAA_DISABLED)
    viewport.screen_space_aa = UserSettings.get_setting(
        "render", "screen_space_aa", Viewport.SCREEN_SPACE_AA_DISABLED
    )
    viewport.use_taa = UserSettings.get_setting("render", "use_taa", true)
    # FSR 2.2 turns TAA off by itself (renderer_viewport.cpp)
    var upscaling: int = UserSettings.get_setting("render", "upscaling", UPSCALING_OFF)
    viewport.scaling_3d_mode = UPSCALING_MODES[upscaling]
    # off renders at full scale, whatever the scale set
    viewport.scaling_3d_scale = (
        1.0 if upscaling == UPSCALING_OFF
        else UserSettings.get_setting("render", "scaling_3d_scale_percent", PERCENT) / PERCENT
    )
    viewport.fsr_sharpness = UserSettings.get_setting(
        "render", "fsr_sharpness", FSR_SHARPNESS_DEFAULT
    )
