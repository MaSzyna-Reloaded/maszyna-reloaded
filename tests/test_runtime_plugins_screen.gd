extends MaszynaGutTest

## The settings' Plugins section holds a switch per plugin found (the core's
## RuntimePluginServer), kept in the section the core names, in effect at the next start; one that
## cannot be turned on says why in its title

const SETTINGS_SCREEN: PackedScene = preload("res://settings/settings_screen.tscn")
const PLUGINS_DIR: String = "user://plugins"
const RES_PLUGINS_DIR: String = "res://plugins"
const GOOD: String = "tests_screen_good"
const BROKEN: String = "tests_screen_broken"
const THIRD_PARTY: String = "tests_screen_third_party"
const PROVIDED_SECTION: String = "Tests provided section"
const PROVIDED_KEY: String = "tests_provided_key"
const REPEAT_SECTION: String = "Tests repeated section"
const REPEAT_COUNT_SECTION: String = "tests_repeat"
const REPEAT_COUNT_KEY: String = "tests_repeat_count"
const REPEAT_KEY: String = "tests_repeat_value"
const REPEAT_MOST: int = 3
const SELECTOR: PackedScene = preload("res://scenery_selector/scenery_selector_screen.tscn")
const ENTRY: String = "entry.gd"
const MANIFEST: Dictionary = {
    "name": "Good",
    "version": "1.2.3",
    "entry": ENTRY,
    "platforms": ["linux.x86_64", "windows.x86_64", "macos.arm64", "android.arm64"],
}


## The settings a plugin adds through UserSettings, as a plugin taken at run time does as its library loads
class SectionProvider extends UserSettingsProvider:
    func _get_sections() -> Array:
        return [{
            "title": PROVIDED_SECTION,
            "settings": [{
                "title": "Provided",
                "store": "user",
                "section": "tests_provided",
                "key": PROVIDED_KEY,
                "type": "bool",
                "default": false,
            }],
        }]


## A section whose group repeats for each of up to REPEAT_MOST things its count says, as a plugin's does
class RepeatProvider extends UserSettingsProvider:
    func _get_sections() -> Array:
        return [{
            "title": REPEAT_SECTION,
            "settings": [{
                "title": "Count",
                "store": "user",
                "section": REPEAT_COUNT_SECTION,
                "key": REPEAT_COUNT_KEY,
                "type": "int",
                "hint": "range",
                "hint_string": "1,%d,1" % REPEAT_MOST,
                "default": 1,
            }],
            "repeat_group": {
                "count_section": REPEAT_COUNT_SECTION,
                "count_key": REPEAT_COUNT_KEY,
                "section_template": "tests_repeat_%d",
                "instance_title": "Thing %d",
                "settings": [{"title": "Value", "key": REPEAT_KEY, "type": "bool", "default": false}],
            },
        }]


func _find_rows(node: Node, key: String, rows: Array[SettingRow]) -> void:
    if node is SettingRow and (node as SettingRow).key == key:
        rows.append(node)
    for child: Node in node.get_children():
        _find_rows(child, key, rows)


func _write(dir_name: String, manifest: String, root: String = PLUGINS_DIR) -> void:
    var dir: String = root.path_join(dir_name)
    DirAccess.make_dir_recursive_absolute(dir)
    FileAccess.open(dir.path_join("plugin.json"), FileAccess.WRITE).store_string(manifest)
    FileAccess.open(dir.path_join(ENTRY), FileAccess.WRITE).store_string("extends RuntimePlugin\n")


func _find_row(node: Node, key: String) -> SettingRow:
    if node is SettingRow and (node as SettingRow).key == key:
        return node
    for child: Node in node.get_children():
        var found: SettingRow = _find_row(child, key)
        if found:
            return found
    return null


func after_each() -> void:
    for root: String in [PLUGINS_DIR, RES_PLUGINS_DIR]:
        for dir_name: String in [GOOD, BROKEN, THIRD_PARTY]:
            var dir: String = root.path_join(dir_name)
            for file: String in DirAccess.get_files_at(dir):
                DirAccess.remove_absolute(dir.path_join(file))
            DirAccess.remove_absolute(dir)
    DirAccess.remove_absolute(RES_PLUGINS_DIR)
    # the scan drops the switches of the plugins gone and saves the settings
    RuntimePluginServer.plugins_scan()


func test_a_plugin_has_a_switch_of_the_next_start() -> void:
    _write(GOOD, JSON.stringify(MANIFEST))
    RuntimePluginServer.plugins_scan()
    var screen: Control = SETTINGS_SCREEN.instantiate()
    add_child_autofree(screen)
    var row: SettingRow = _find_row(screen, GOOD)
    assert_not_null(row, "the plugin has a row")
    assert_eq(row.section, RuntimePluginServer.plugin_get_settings_section())
    assert_true(row.restart_required)
    assert_true(row.title.begins_with("Good 1.2.3"))


func test_a_plugin_found_in_several_directories_has_the_warning() -> void:
    _write(GOOD, JSON.stringify(MANIFEST))
    _write(GOOD, JSON.stringify(MANIFEST), RES_PLUGINS_DIR)
    _write(THIRD_PARTY, JSON.stringify(MANIFEST))
    RuntimePluginServer.plugins_scan()
    var screen: Control = SETTINGS_SCREEN.instantiate()
    add_child_autofree(screen)
    assert_true(_find_row(screen, GOOD).get_node("%WarningButton").visible, "found twice")
    assert_false(_find_row(screen, THIRD_PARTY).get_node("%WarningButton").visible, "found once")


func test_a_plugin_that_cannot_be_turned_on_says_why() -> void:
    _write(BROKEN, "{}")
    RuntimePluginServer.plugins_scan()
    var screen: Control = SETTINGS_SCREEN.instantiate()
    add_child_autofree(screen)
    var row: SettingRow = _find_row(screen, BROKEN)
    assert_not_null(row)
    assert_true(row.title.contains("("), row.title)


func _load_plugin(dir_name: String, author: String) -> void:
    var manifest: Dictionary = MANIFEST.duplicate()
    manifest["author"] = author
    _write(dir_name, JSON.stringify(manifest))
    RuntimePluginServer.plugins_scan()
    RuntimePluginServer.plugin_set_enabled(dir_name, true)
    for entry: Node in RuntimePluginServer.plugins_load():
        entry.free()


func test_a_running_plugin_that_is_not_signed_raises_the_warning() -> void:
    var selector: Control = SELECTOR.instantiate()
    add_child_autofree(selector)
    selector.update_plugins_notice()
    assert_false(selector.get_node("%PluginsNotice").visible, "no plugin runs")
    _load_plugin(GOOD, "Whoever")
    assert_false(RuntimePluginServer.plugin_is_signed(GOOD))
    selector.update_plugins_notice()
    assert_true(selector.get_node("%PluginsNotice").visible, "a plugin that is not signed")


func test_the_settings_a_plugin_adds_have_a_row() -> void:
    UserSettings.provider_add(SectionProvider.new())
    var screen: Control = SETTINGS_SCREEN.instantiate()
    add_child_autofree(screen)
    assert_not_null(_find_row(screen, PROVIDED_KEY), "the plugin's section has its row")


func test_a_repeat_group_has_its_rows_for_each_instance_the_count_reaches() -> void:
    UserSettings.provider_add(RepeatProvider.new())
    var screen: Control = SETTINGS_SCREEN.instantiate()
    add_child_autofree(screen)
    var rows: Array[SettingRow] = []
    _find_rows(screen, REPEAT_KEY, rows)
    assert_eq(rows.size(), REPEAT_MOST, "a row for each instance up to the most")
    assert_eq(rows[1].section, "tests_repeat_1")
    assert_true(rows[1].title.begins_with("Thing 2"), rows[1].title)
    assert_true(rows[0].available, "the first is always there")
    assert_false(rows[1].available, "beyond the count of 1")


func test_the_info_of_a_plugin_is_in_a_notice() -> void:
    _write(GOOD, JSON.stringify(MANIFEST.merged({"author": "Someone", "requires": ["libreloaded >= 1.0.0"]})))
    RuntimePluginServer.plugins_scan()
    var screen: Control = SETTINGS_SCREEN.instantiate()
    add_child_autofree(screen)
    var row: SettingPlugin = _find_row(screen, GOOD)
    assert_not_null(row)
    row.info_requested.emit()
    var dialog: UIDialog = screen.get_node("%PluginInfoDialog")
    assert_eq(dialog.title, "Good")
    assert_true(dialog.visible)
    assert_true(dialog.message.contains("Someone"), dialog.message)
    assert_eq(dialog.details, PackedStringArray(["libreloaded >= 1.0.0"]))


func test_the_directories_of_a_plugin_found_twice_are_told_as_the_player_knows_them() -> void:
    var manifest: String = JSON.stringify(MANIFEST)
    _write(GOOD, manifest, PLUGINS_DIR)
    _write(GOOD, manifest, RES_PLUGINS_DIR)
    RuntimePluginServer.plugins_scan()
    var screen: Control = SETTINGS_SCREEN.instantiate()
    add_child_autofree(screen)
    var row: SettingPlugin = _find_row(screen, GOOD)
    assert_not_null(row)
    row.warning_requested.emit()
    var dialog: UIDialog = screen.get_node("%PluginInfoDialog")
    assert_eq(dialog.details.size(), 2, "a row for each directory")
    assert_eq(dialog.details[0], "• %s" % ProjectSettings.globalize_path(PLUGINS_DIR.path_join(GOOD)), "user:// as a path of the disk")
    assert_eq(dialog.details[1], "• %s" % tr("<Builtin>"), "res:// as the built-in, in one row")
