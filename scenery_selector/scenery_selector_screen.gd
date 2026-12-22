extends Control

## Full screen scenario selector: the sceneries of every provider (SceneryServer.scenery_list()) on
## the left, each labelled with its provider and filtered by them (all by default), details of the
## selected one (SceneryProvider.describe()) on the right, with the trainsets it declares. The vehicles of the shown
## trainset can be changed, taken out, added (VehicleBrowserWindow), moved (Ctrl+Left/Right, a
## drag) and turned round (Ctrl+R), and their skins picked - kept while the game runs, until the
## trainset is restored. After "Load" the background dissolves into the
## loading screen below. Escape asks to quit (quit_requested).

## info: the scenery as its provider described it, which loads it (SceneryProvider.create_scenery());
## trainset: the shown trainset as arranged here (SceneryContentNode.trainset_override)
## start: the date and time the scenario starts at, as Time's date-time dictionary has them
## (SceneryContentNode.start_datetime_override); weather: the weather it starts in, DECLARED for the
## scenery's own
signal scenery_selected(
    info: SceneryInfo,
    vehicle_id: String,
    trainset: Array[TrainsetMemberData],
    start: Dictionary,
    weather: SceneryWorld.StartWeather
)
## Escape - the game fades out and quits
signal quit_requested
## The gear - the settings are the game's, not this screen's
signal settings_requested

const DISSOLVE_TIME: float = 1.0
## Project Setting: sceneries listed in folded groups by the first part of their title
const GROUP_SETTING: String = "maszyna/starter/group_sceneries"

## UI feedback of the startup screens. Events are named after what happened, not after the
## sample - what each one sounds like is the bank's decision, not this screen's.
const UI_SOUNDS: SfxBank = preload("res://startup/ui_sounds.tres")

const VehicleViewer = preload("res://scenery_selector/vehicle_viewer.gd")
## Sections the keyboard walks through with Tab. The focus is virtual - the search field keeps the
## Godot focus, so typing filters the list whichever section is current.
enum Section { PROVIDER_FILTER, SCENERY, TRAINSETS, VEHICLES, TRAINSET_EDIT, VEHICLE_ACTIONS, SKINS, WEATHER, START, ACTIONS }
## What the vehicle chosen in the browser is for: the place of the vehicle open in the viewer, or
## a new one after the selected vehicle
enum VehicleChoice { CHANGE, ADD }

## Where "back" from the scenery list leads while there is nothing better to come back to: one step
## deeper, the trainsets of the scenery
const DEFAULT_PREVIOUS_SECTION: int = Section.TRAINSETS

## The sceneries of every provider, by provider and id
var _sceneries: Array[SceneryInfo] = []
## The providers the filter offers, in its order: all of them first (&""), then each one listed
var _filter_providers: Array[StringName] = []
## The sceneries the list shows, of the provider the filter chose
var _listed: Array[SceneryInfo] = []
var _ui_sounds: SfxPlayer
## The scenery selected, as its provider described it
var _info: SceneryInfo = null
## The trainsets of the scenery the list shows, in its order - the occupied ones, or all of them
## while the check box asks for those that cannot be driven as well
var _listed_trainsets: Array[TrainsetData] = []
## How a member couples to the next one, as the player reads it (TrainsetMemberData.coupling_mode -
## read from the scenery, changed here)
const COUPLING_MODE_NAMES: Dictionary[RailVehicleController.CouplingMode, String] = {
    RailVehicleController.COUPLING_MODE_NONE: "Not coupled",
    RailVehicleController.COUPLING_MODE_COUPLER: "Coupler",
    RailVehicleController.COUPLING_MODE_BRAKE: "Coupler and brake",
    RailVehicleController.COUPLING_MODE_FULL: "Fully coupled",
    RailVehicleController.COUPLING_MODE_PERMANENT: "Permanently coupled",
}
## How a member couples to the next one, as its joint between the tiles draws it
const COUPLING_MODE_ICONS: Dictionary[RailVehicleController.CouplingMode, Texture2D] = {
    RailVehicleController.COUPLING_MODE_NONE: preload("couplings/coupling_none.svg"),
    RailVehicleController.COUPLING_MODE_COUPLER: preload("couplings/coupling_coupler.svg"),
    RailVehicleController.COUPLING_MODE_BRAKE: preload("couplings/coupling_brake.svg"),
    RailVehicleController.COUPLING_MODE_FULL: preload("couplings/coupling_full.svg"),
    RailVehicleController.COUPLING_MODE_PERMANENT: preload("couplings/coupling_permanent.svg"),
}

## The members of the shown trainset, in the order they run - the arranged ones of _arranged_trainsets
var _members: Array[TrainsetMemberData] = []
## The trainsets as the player arranged them - copies of the scenery's members, by scenery and
## trainset (_get_trainset_key()), kept while the game runs, so going to another scenery and back
## finds them as they were left
var _arranged_trainsets: Dictionary[String, Array] = {}
## Vehicle whose viewer is open
var _shown_index: int = -1
## What the vehicle browser was opened for, and for CHANGE the vehicle whose place it fills
var _vehicle_choice: VehicleChoice = VehicleChoice.CHANGE
var _changed_index: int = -1
## The vehicle the remove question asks about
var _removed_index: int = -1
## Fade of the scenery list under the viewer, killed when the other fade starts
var _list_fade_tween: Tween = null
## Section the keyboard is on - one of Section, kept as int so no enum cast is needed, and -1 until
## the screen is opened
var _section: int = -1
## Section the focus came from, so a jump to another column can be stepped out of the way it was
## entered: left from the vehicles and right from the sceneries land back on each other
var _previous_section: int = DEFAULT_PREVIOUS_SECTION
## The development notice was asked this launch - it comes once, after the game directory problem
var _development_notice_shown: bool = false
## The four sections in the order of Section, so one takes the focus and the rest give it up
var _sections: Array[FocusSection] = []



func _ready() -> void:
    _ui_sounds = SfxPlayer.new()
    _ui_sounds.bank = UI_SOUNDS
    add_child(_ui_sounds)
    _sections.assign([
        %ProviderFilterSection, %SceneryList, %TrainsetList, %TrainsetGrid, %TrainsetEditSection,
        %VehicleViewer.get_vehicle_actions_section(), %VehicleViewer.get_skins_section(), %WeatherSection,
        %StartDateTime,
        %ActionsSection
    ])
    # the viewer's sections live in another scene, so the screen wires them here, and the rows of
    # buttons have no player of their own to play their focus with
    %VehicleViewer.get_skins_section().focus_requested.connect(focus_skins)
    %VehicleViewer.get_skins_section().navigate_up.connect(focus_vehicle_actions)
    %VehicleViewer.get_vehicle_actions_section().navigate_down.connect(focus_skins)
    %VehicleViewer.get_vehicle_actions_section().navigate_up.connect(focus_trainset_vehicles)
    %VehicleViewer.get_vehicle_actions_section().focus_taken.connect(_ui_sounds.play.bind(&"change_focus"))
    %ActionsSection.focus_taken.connect(_ui_sounds.play.bind(&"change_focus"))
    %WeatherSection.focus_taken.connect(_ui_sounds.play.bind(&"change_focus"))
    %StartDateTime.focus_taken.connect(_ui_sounds.play.bind(&"change_focus"))
    %TrainsetEditSection.focus_taken.connect(_ui_sounds.play.bind(&"change_focus"))
    MaszynaGameDirectory.game_dir_changed.connect(list_sceneries)
    MaszynaGameDirectory.game_dir_changed.connect(update_game_dir_warning)
    update_game_dir_warning()
    update_plugins_notice()
    # without the game's data the development notice says nothing yet - the problem goes first
    if MaszynaGameDirectory.is_game_dir_valid():
        show_development_notice()
    else:
        %GameDirProblem.ask()


## The sceneries of every provider - read again whenever the game directory changes, the screen
## opens or the refresh button asks. The search typed, the filter and the scenery selected stay,
## while they are still there.
func list_sceneries() -> void:
    var selected: int = %SceneryList.get_selected()
    var selected_info: SceneryInfo = _listed[selected] if selected >= 0 else null
    var filtered: StringName = _filter_providers[%ProviderFilter.selected] if %ProviderFilter.selected >= 0 else &""
    _sceneries = SceneryServer.scenery_list()
    _sceneries.sort_custom(func(left: SceneryInfo, right: SceneryInfo) -> bool: return left.id < right.id)
    _filter_providers.assign([&""])
    %ProviderFilter.clear()
    %ProviderFilter.add_item(tr("All sceneries"))
    for info: SceneryInfo in _sceneries:
        if not _filter_providers.has(info.provider):
            _filter_providers.append(info.provider)
            %ProviderFilter.add_item(_get_provider(info.provider).title)
    %ProviderFilter.select(maxi(_filter_providers.find(filtered), 0))
    _show_list(selected_info)


## The sceneries of the provider the filter chose on the list, `selected` selected when it is there
func _show_list(selected: SceneryInfo) -> void:
    var provider: StringName = _filter_providers[%ProviderFilter.selected]
    _listed.clear()
    for info: SceneryInfo in _sceneries:
        if not provider or info.provider == provider:
            _listed.append(info)
    var titles: PackedStringArray = []
    var notes: PackedStringArray = []
    var selected_row: int = -1
    for info: SceneryInfo in _listed:
        if selected and info.provider == selected.provider and info.id == selected.id:
            selected_row = titles.size()
        titles.append(info.title)
        # the provider's label and the id the provider knows the scenery by
        notes.append("%s%s%s" % [_get_provider(info.provider).title.to_upper(),
                SceneryInfo.TITLE_PART_SEPARATOR, info.id.get_basename().to_upper()])
    var groups: PackedStringArray = []
    if ProjectSettings.get_setting(GROUP_SETTING):
        # "Bałtyk · SKM1" goes under "Bałtyk"
        var names: PackedStringArray = []
        for title: String in titles:
            names.append(title.get_slice(SceneryInfo.TITLE_PART_SEPARATOR, 0))
        # and one scenery written as "Całkowo V2 Towarowe" goes under "Całkowo V2" when there is
        # one - the shortest name of the others its own begins with, as whole words
        for scenery_name: String in names:
            var group_name: String = scenery_name
            for other: String in names:
                if scenery_name.begins_with(other + " ") and other.length() < group_name.length():
                    group_name = other
            groups.append(group_name)
    %SceneryList.title_separator = SceneryInfo.TITLE_PART_SEPARATOR
    # the list selects the scenery and reports it back, so the details follow from here on
    %SceneryList.set_rows(titles, notes, groups, selected_row)


## The filter chose another provider - by a click or a key (select_next_provider())
func _on_provider_filter_item_selected(_index: int) -> void:
    var selected: int = %SceneryList.get_selected()
    _show_list(_listed[selected] if selected >= 0 else null)


## Left and right on the filter: the provider before or after the chosen one, wrapping around
func select_previous_provider() -> void:
    _select_provider(-1)


func select_next_provider() -> void:
    _select_provider(1)


func _select_provider(step: int) -> void:
    %ProviderFilter.select(wrapi(%ProviderFilter.selected + step, 0, _filter_providers.size()))
    _on_provider_filter_item_selected(%ProviderFilter.selected)


## Left and right on the weather: the one before or after the chosen one, wrapping around
func select_previous_weather() -> void:
    %WeatherSelect.select(wrapi(%WeatherSelect.selected - 1, 0, %WeatherSelect.item_count))


func select_next_weather() -> void:
    %WeatherSelect.select(wrapi(%WeatherSelect.selected + 1, 0, %WeatherSelect.item_count))


## The build caption is composed, not a msgid a Label translates itself; the tree sends this on
## entering it as well as on every change of the language
func _notification(what:int) -> void:
    if not what == NOTIFICATION_TRANSLATION_CHANGED:
        return
    # Both halves come from the file the build writes (cmake/write_build_number.cmake, stamped
    # "%Y%m%d%H%M%S"), so the label names the library that is actually loaded. A date typed into
    # project.godot cannot do that - it kept showing 2026-09-19 through every build after it.
    var stamp:String = GameDataServer.build_get_number()
    %BuildLabel.text = (tr("Alpha Demo Release %s-%s-%s (build %s)") % [
        stamp.substr(0, 4), stamp.substr(4, 2), stamp.substr(6, 2), stamp
    ]) if stamp else tr("Alpha Demo Release (unbuilt)")


## Shown at the start and on every way back from a game - with the sceneries read again, as files
## may have come or changed meanwhile
func open() -> void:
    list_sceneries()
    (%Background.material as ShaderMaterial).set_shader_parameter("dissolve", 0.0)
    %Content.visible = true
    visible = true
    # activating the list puts the keyboard in its search field
    activate_section(Section.SCENERY)


## Escape on the scenery list is wired straight to this - the list is the first section, so there
## is nothing left to step back to
func request_quit() -> void:
    quit_requested.emit()


func request_settings() -> void:
    settings_requested.emit()


## Tab alone: every section takes its own keys, Escape included, while it has the focus. F11 opens
## the settings, as the gear does.
func _input(event: InputEvent) -> void:
    if not visible or not %Content.visible:
        return
    if event.is_action_pressed("settings_open", false, true):
        request_settings()
    elif event.is_action_pressed("menu_next_section", false, true):
        _change_section(1)
    elif event.is_action_pressed("menu_previous_section", false, true):
        _change_section(-1)
    else:
        return
    get_viewport().set_input_as_handled()


## Sections that have something to walk right now: the scenery list is gone under the viewer, the
## trainsets need a scenery, the vehicles and "+" a trainset, the vehicle's buttons and skins an
## open viewer, and the scenario's weather, start and "Load" need a scenery to load
func _available_sections() -> Array[int]:
    var sections: Array[int] = []
    if %ListPanel.visible:
        sections.append(Section.PROVIDER_FILTER)
        sections.append(Section.SCENERY)
    if %TrainsetList.visible:
        sections.append(Section.TRAINSETS)
    if not %AddVehicleButton.disabled:
        sections.append(Section.TRAINSET_EDIT)
    if %TrainsetGrid.visible:
        sections.append(Section.VEHICLES)
    if %VehicleViewer.visible:
        sections.append(Section.VEHICLE_ACTIONS)
        sections.append(Section.SKINS)
    if %WeatherRow.visible:
        sections.append(Section.WEATHER)
    if %StartDateTime.visible:
        sections.append(Section.START)
    if not %LoadButton.disabled:
        sections.append(Section.ACTIONS)
    return sections


## Tab: the next section that is there, wrapping around. A section change never moves a selection.
func _change_section(step: int) -> void:
    var sections: Array[int] = _available_sections()
    if not sections:
        return
    # a section that went away leaves find() at -1, which lands on the first one
    activate_section(sections[wrapi(sections.find(_section) + step, 0, sections.size())])


## The one way the focus moves on this screen. The sections are exclusive, so none of them takes
## the focus for itself: a click asks with focus_requested, a key leaves with navigate_*, and every
## one of those is wired to one of the focus_* methods below, which all end up here. A section that
## has nothing to walk right now is not activated at all.
func activate_section(section: int) -> void:
    if section == _section or not _available_sections().has(section):
        return
    # -1 is "nothing focused yet", which is no section to come back to
    if _section >= 0:
        _previous_section = _section
    _section = section
    for index: int in _sections.size():
        if index == section:
            _sections[index].grab_section_focus()
        else:
            _sections[index].release_section_focus()


## Where the focus can be asked to go - one per section, so a scene can wire a signal straight to
## the place it means
func focus_provider_filter() -> void:
    activate_section(Section.PROVIDER_FILTER)


func focus_scenery_list() -> void:
    activate_section(Section.SCENERY)


func focus_trainset_list() -> void:
    activate_section(Section.TRAINSETS)


func focus_trainset_edit() -> void:
    activate_section(Section.TRAINSET_EDIT)


func focus_trainset_vehicles() -> void:
    activate_section(Section.VEHICLES)


func focus_vehicle_actions() -> void:
    activate_section(Section.VEHICLE_ACTIONS)


func focus_skins() -> void:
    activate_section(Section.SKINS)


func focus_weather() -> void:
    activate_section(Section.WEATHER)


func focus_start() -> void:
    activate_section(Section.START)


func focus_actions() -> void:
    activate_section(Section.ACTIONS)


## Back where the focus came from: the scenery list is left to whichever section jumped to it, so
## coming from the vehicles goes back to the vehicles and not to the trainsets above them. A section
## that has gone away since - a trainset change takes its vehicles with it - falls back to the
## trainsets, which is the step deeper from the sceneries anyway.
func focus_previous_section() -> void:
    if _available_sections().has(_previous_section):
        activate_section(_previous_section)
        return
    activate_section(DEFAULT_PREVIOUS_SECTION)


## The sections under the scenery list were rebuilt, so what the focus came from is gone with them
func reset_focus_history() -> void:
    _previous_section = DEFAULT_PREVIOUS_SECTION


## A scenery came up on the list - by key, by click or as the first result of a search
func _on_scenery_list_item_selected(index: int) -> void:
    _show_details(index)


func _on_trainset_list_item_selected(index: int) -> void:
    _show_trainset(index)


## Loads the scenery the list has selected, and does nothing while "Load" is disabled - no scenery
## selected, or a trainset nobody can drive. The "Load" button and Enter on a row are both wired
## straight to this, in the scene.
func load_selected_scenery() -> void:
    if %LoadButton.disabled:
        return
    _ui_sounds.play(&"load_scenery")
    %Content.visible = false
    scenery_selected.emit(
        _info,
        _get_selected_vehicle_id(),
        _get_arranged_trainset(),
        %StartDateTime.get_datetime(),
        %WeatherSelect.get_selected_id() as SceneryWorld.StartWeather
    )
    var tween: Tween = create_tween()
    tween.tween_property(%Background.material, "shader_parameter/dissolve", 1.0, DISSOLVE_TIME)
    tween.tween_callback(hide)


## The scenery is loaded with the trainset as the grid shows it - its vehicles, their order, their
## liveries and directions; a declared vehicle goes with its place in the declared trainset, by which
## the scenery pairs it (ids repeat), an added one has no place and no name of the scenery
func _get_arranged_trainset() -> Array[TrainsetMemberData]:
    var trainset: Array[TrainsetMemberData] = []
    for member: TrainsetMemberData in _members:
        trainset.append(_copy_member(member))
    return trainset


## A member of its own, its vehicle with it - an arranged trainset changes neither the scenery's
## members nor the ones the scenery is loaded with
static func _copy_member(member: TrainsetMemberData) -> TrainsetMemberData:
    var copy: TrainsetMemberData = member.duplicate() as TrainsetMemberData
    copy.vehicle = member.vehicle.duplicate() as VehicleData
    return copy


## The player starts in the headdriver vehicle of the selected trainset
func _get_selected_vehicle_id() -> String:
    var index: int = %TrainsetList.get_selected()
    if not _info or index < 0:
        return ""
    var driver: VehicleData = _listed_trainsets[index].get_driver_vehicle()
    return driver.vehicle_id if driver else ""


func _show_details(index: int) -> void:
    # another scenery brings other trainsets and other vehicles
    reset_focus_history()
    %Image.texture = null
    %Image.visible = false
    _info = null
    if index < 0:
        %Title.text = ""
        %FileName.text = ""
        %Description.text = ""
        %TrainsetsHeader.visible = false
        %AllTrainsetsSwitch.visible = false
        %TrainsetList.visible = false
        %StartLabel.visible = false
        %StartDateTime.visible = false
        %WeatherRow.visible = false
        _listed_trainsets.clear()
        # an empty list reports no selection, which takes the vehicles and "Load" down with it
        %TrainsetList.set_rows(PackedStringArray(), PackedStringArray())
        return
    _info = _get_provider(_listed[index].provider).describe(_listed[index])
    %Title.text = _listed[index].title
    %FileName.text = _listed[index].id.get_basename().to_upper()
    %Description.text = _info.description
    if _info.image_path:
        var image: Image = Image.load_from_file(_info.image_path)
        if image:
            %Image.texture = ImageTexture.create_from_image(image)
            %Image.visible = true
    # the date and time the scenery declares its scenario to start at, for the player to change: its
    # clock, and its date - today's where it declares none, as the original starts it
    var start: Dictionary = _info.start_date.duplicate() if _info.start_date else Time.get_date_dict_from_system()
    var minutes: int = roundi(_info.start_time * Units.MINUTES_PER_HOUR)
    start["hour"] = floori(float(minutes) / Units.MINUTES_PER_HOUR) % Units.HOURS_PER_DAY
    start["minute"] = minutes % Units.MINUTES_PER_HOUR
    %StartDateTime.set_datetime(start)
    %StartLabel.visible = true
    %StartDateTime.visible = true
    # the weather chosen stays from one scenery to the next
    %WeatherRow.visible = true
    var has_trainsets: bool = _info.trainsets.size() > 0
    %TrainsetsHeader.visible = has_trainsets
    %AllTrainsetsSwitch.visible = has_trainsets
    _list_trainsets()


## The trainsets of the scenery on the list: the occupied ones the scenario offers, and while the
## check box is on all the others - its AI and decoration trainsets, and those that cannot be
## driven, which can be looked at and reskinned, not loaded
func _list_trainsets() -> void:
    _listed_trainsets.clear()
    var names: PackedStringArray = []
    var notes: PackedStringArray = []
    for trainset: TrainsetData in _info.trainsets:
        # the player drives an occupied trainset the scenario offers
        if not (trainset.is_occupied() and trainset.player_drivable) and not %AllTrainsetsSwitch.button_pressed:
            continue
        _listed_trainsets.append(trainset)
        names.append(_get_trainset_name(trainset))
        notes.append(_format_trainset_note(trainset))
    %TrainsetList.visible = names.size() > 0
    # the list selects its first trainset and reports it back, so the vehicles follow from here on
    %TrainsetList.set_rows(names, notes)


func _on_all_trainsets_switch_toggled(_toggled_on: bool) -> void:
    _list_trainsets()


## The vehicles of the trainset go to the preview, its mission description to the details; "Load"
## takes a scenery, and refuses a trainset nobody can drive - a scenery without a trainset listed
## is loaded to walk around it
func _show_trainset(index: int) -> void:
    %LoadButton.disabled = not _info or (index >= 0 and not _listed_trainsets[index].is_occupied())
    # the viewer shows a vehicle of the trainset that is going away
    if %VehicleViewer.visible:
        %VehicleViewer.close()
    _shown_index = -1
    var members: Array[TrainsetMemberData] = []
    _members = members
    if _info and index >= 0:
        var trainset: TrainsetData = _listed_trainsets[index]
        %Description.text = (
            "%s\n\n%s" % [trainset.description, _info.description]
            if trainset.description
            else _info.description
        )
        # copies: the scenery's own members are read again with every scenery shown
        var key: String = _get_trainset_key(trainset)
        if not _arranged_trainsets.has(key):
            for member: TrainsetMemberData in trainset.members:
                members.append(_copy_member(member))
            _arranged_trainsets[key] = members
        _members = _arranged_trainsets[key]
    _show_vehicles(0)


## The vehicles of the trainset in the grid, the one at `selected` selected and the open one
## marked, and "+" with them
func _show_vehicles(selected: int) -> void:
    # the tiles are built typed: an untyped [] is refused by a typed parameter, and the refusal is
    # a runtime error - the grid would keep the vehicles of the scenery before
    var tiles: Array[TileGrid.Tile] = []
    for member: TrainsetMemberData in _members:
        var vehicle: VehicleData = member.vehicle
        var tile: TileGrid.Tile = TileGrid.Tile.new(vehicle, "%s (%s)" % [_vehicle_name(vehicle), vehicle.vehicle])
        # the coupling with the next one on their meeting, changed there - the grid shows none after
        # the last vehicle, wherever it is moved
        tile.joint_icon = COUPLING_MODE_ICONS[member.coupling_mode]
        tile.joint_tooltip = tr(COUPLING_MODE_NAMES[member.coupling_mode])
        tile.flipped = member.direction == TrackServer.DIRECTION_REVERSED
        tile.removable = _is_removable(tiles.size())
        tiles.append(tile)
    %TrainsetGrid.set_tiles(tiles)
    # the buttons at the end of the row keep their room while they cannot be used, so nothing moves
    %AddVehicleButton.disabled = not tiles
    %TrainsetEditSection.modulate.a = 1.0 if tiles else 0.0
    _show_trainset_changes()
    if not tiles:
        return
    %TrainsetGrid.select(selected)
    %TrainsetGrid.set_marked(_shown_index)
    if _shown_index >= 0:
        %VehicleViewer.set_removable(_is_removable(_shown_index))
        _show_coupling(_shown_index)


## Whether the trainset is arranged otherwise than the scenario gives it: its note on the list says
## so, and the restore button can take it back
func _show_trainset_changes() -> void:
    var index: int = %TrainsetList.get_selected()
    var modified: bool = index >= 0 and _is_trainset_modified(_listed_trainsets[index])
    %RestoreTrainsetButton.disabled = not modified
    if index >= 0:
        %TrainsetList.set_row_note(index, _format_trainset_note(_listed_trainsets[index]))


## The trainset's own vehicles and the arranged ones differ in their number, order, files or skins
## - the same vehicle is the one of the scenery at the same place in the declared trainset, in the
## same livery and direction, coupled the same way
func _is_trainset_modified(trainset: TrainsetData) -> bool:
    var arranged: Array = _arranged_trainsets.get(_get_trainset_key(trainset), trainset.members)
    if not arranged.size() == trainset.members.size():
        return true
    for index: int in arranged.size():
        var member: TrainsetMemberData = arranged[index]
        var declared: TrainsetMemberData = trainset.members[index]
        var vehicle: VehicleData = member.vehicle
        if not (vehicle.vehicle_id == declared.vehicle.vehicle_id and member.trainset_index == declared.trainset_index
                and vehicle.vehicle_provider == declared.vehicle.vehicle_provider
                and vehicle.vehicle == declared.vehicle.vehicle and vehicle.livery == declared.vehicle.livery
                and member.direction == declared.direction and member.coupling_mode == declared.coupling_mode):
            return true
    return false


## A trainset of the scenery shown, as _arranged_trainsets knows it: the scenery's provider and id
## and its place among the scenery's trainsets
func _get_trainset_key(trainset: TrainsetData) -> String:
    return "%s/%s/%d" % [_info.provider, _info.id, _info.trainsets.find(trainset)]


## The restore button asks first - what was arranged goes for good
func ask_restore_trainset() -> void:
    %RestoreTrainsetQuestion.ask()


## The trainset as the scenario gives it, the arranged one dropped
func restore_trainset() -> void:
    var index: int = %TrainsetList.get_selected()
    if index < 0:
        return
    _arranged_trainsets.erase(_get_trainset_key(_listed_trainsets[index]))
    _show_trainset(index)


## The trash takes neither the vehicle with a driver - the player's - nor the last one
func _is_removable(index: int) -> bool:
    return _members.size() > 1 and _members[index].vehicle.driver_type == VehicleData.DriverType.DRIVER_NOBODY


## "Change vehicle" in the viewer or on a tile: the browser chooses another vehicle for its place
func open_vehicle_browser_to_change(index: int) -> void:
    _vehicle_choice = VehicleChoice.CHANGE
    _changed_index = index
    %VehicleBrowser.open()


func _on_vehicle_viewer_change_requested() -> void:
    open_vehicle_browser_to_change(_shown_index)


func _on_vehicle_viewer_remove_requested() -> void:
    ask_remove_vehicle(_shown_index)


## The trash, in the viewer or on a tile, asks first - the vehicle is named in the question
func ask_remove_vehicle(index: int) -> void:
    if index < 0 or not _is_removable(index):
        return
    _removed_index = index
    %RemoveVehicleQuestion.message = tr("%s leaves the trainset.") % _vehicle_name(_members[index].vehicle)
    %RemoveVehicleQuestion.ask()


func _on_remove_vehicle_question_confirmed() -> void:
    remove_vehicle(_removed_index)


func _on_vehicle_viewer_reverse_requested() -> void:
    reverse_vehicle(_shown_index)


func _on_vehicle_viewer_coupling_change_requested() -> void:
    change_coupling(_shown_index)


## The viewer's coupling button: how the vehicle at `index` couples to the next one
func _show_coupling(index: int) -> void:
    %VehicleViewer.set_coupling(tr(COUPLING_MODE_NAMES[_members[index].coupling_mode]), index < _members.size() - 1)


## The joint between two tiles, or the viewer's button: the vehicle at `index` couples to the next one
## by the next coupling mode, the last mode followed by the first - the trainset is loaded so
## (SceneryContentNode.trainset_override)
func change_coupling(index: int) -> void:
    if index < 0 or index >= _members.size() - 1:
        return
    var modes: Array = COUPLING_MODE_NAMES.keys()
    var member: TrainsetMemberData = _members[index]
    member.coupling_mode = modes[(modes.find(member.coupling_mode) + 1) % modes.size()]
    %TrainsetGrid.set_tile_joint(
            index, COUPLING_MODE_ICONS[member.coupling_mode], tr(COUPLING_MODE_NAMES[member.coupling_mode]))
    _show_trainset_changes()
    if index == _shown_index:
        _show_coupling(index)


## "+": the browser chooses a vehicle to go at the end of the trainset
func open_vehicle_browser_to_add() -> void:
    _vehicle_choice = VehicleChoice.ADD
    %VehicleBrowser.open()


## The browser chooses among the catalogue's vehicles (VehicleCatalogServer), in their livery
func _on_vehicle_browser_vehicle_chosen(chosen: VehicleData) -> void:
    match _vehicle_choice:
        VehicleChoice.CHANGE:
            change_vehicle(chosen)
        VehicleChoice.ADD:
            add_vehicle(chosen)


## The vehicle the browser was opened for becomes `chosen`, in its livery and named after it - the
## scenery's name was the other vehicle's; its place, id, direction and crew stay, and the viewer
## shows the new one when it was open on it
func change_vehicle(chosen: VehicleData) -> void:
    if _changed_index < 0:
        return
    var vehicle: VehicleData = _members[_changed_index].vehicle
    vehicle.vehicle_provider = chosen.vehicle_provider
    vehicle.vehicle = chosen.vehicle
    vehicle.livery = chosen.livery
    vehicle.name = chosen.livery
    _show_vehicles(_changed_index)
    if _changed_index == _shown_index:
        %VehicleViewer.show_vehicle(vehicle as MaszynaVehicleData)


## `chosen` at the end of the trainset, with nobody aboard, no name of the scenery and no place in
## the declared trainset
func add_vehicle(chosen: VehicleData) -> void:
    var index: int = _members.size()
    var member: TrainsetMemberData = TrainsetMemberData.new()
    member.vehicle = chosen
    member.coupling_mode = RailVehicleController.COUPLING_MODE_FULL
    # the joint it makes - the last vehicle's to it, none before - couples fully until the player
    # says otherwise
    if index > 0:
        _members[index - 1].coupling_mode = RailVehicleController.COUPLING_MODE_FULL
    _members.insert(index, member)
    if _shown_index >= index:
        _shown_index += 1
    _show_vehicles(index)


## The vehicle leaves the trainset - asked and answered (ask_remove_vehicle()); the viewer closes
## when it was open on it
func remove_vehicle(index: int) -> void:
    if index < 0 or not _is_removable(index):
        return
    _members.remove_at(index)
    if index == _shown_index:
        %VehicleViewer.close()
    elif _shown_index > index:
        _shown_index -= 1
    _show_vehicles(mini(index, _members.size() - 1))


## Ctrl+R or the tile's button: the vehicle stands the other way round, and its side view with it
func reverse_vehicle(index: int) -> void:
    if index < 0:
        return
    var reversed: bool = not _members[index].direction == TrackServer.DIRECTION_REVERSED
    _members[index].direction = TrackServer.DIRECTION_REVERSED if reversed else TrackServer.DIRECTION_NORMAL
    %TrainsetGrid.set_tile_flipped(index, reversed)
    _show_trainset_changes()


## Ctrl+Left and Ctrl+Right, or the tile's buttons: the vehicle one place that way
func move_vehicle_left(index: int) -> void:
    move_vehicle(index, index - 1)


func move_vehicle_right(index: int) -> void:
    move_vehicle(index, index + 1)


## The vehicle at `from` goes to the place `to` - a key, or a tile dragged onto another - and the
## ones between close up; the open one stays open wherever it went
func move_vehicle(from: int, to: int) -> void:
    if from < 0 or to < 0 or to >= _members.size() or from == to:
        return
    var shown: TrainsetMemberData = _members[_shown_index] if _shown_index >= 0 else null
    _members.insert(to, _members.pop_at(from))
    _shown_index = _members.find(shown) if shown else -1
    # the tile moves as it is - a rebuilt row would render and scroll anew
    %TrainsetGrid.move_tile(from, to)
    %TrainsetGrid.select(to)
    _show_trainset_changes()


## A skin accepted in the viewer: the trainset shows it and the scenery is loaded with it, named
## after it
func _on_vehicle_viewer_skin_applied(skin: String) -> void:
    _ui_sounds.play(&"apply_skin")
    if _shown_index < 0:
        return
    var vehicle: VehicleData = _members[_shown_index].vehicle
    vehicle.name = skin
    vehicle.livery = skin
    %TrainsetGrid.reload_tile(_shown_index, skin)
    _show_trainset_changes()


## A vehicle of the preview was opened - the viewer takes the place of the scenery list, the two
## cross-fade
func _on_trainset_grid_item_activated() -> void:
    var index: int = %TrainsetGrid.get_selected()
    # Enter again on the vehicle already open only walks into its skins: building its model anew
    # would restart the turntable it is rotating on
    if not index == _shown_index:
        _shown_index = index
        %TrainsetGrid.set_marked(index)
        _fade_list_panel(0.0)
        %VehicleViewer.show_vehicle(_members[index].vehicle as MaszynaVehicleData)
        %VehicleViewer.set_removable(_is_removable(index))
        _show_coupling(index)
    activate_section(Section.SKINS)


## Emitted when the viewer starts fading out
func _on_vehicle_viewer_closed() -> void:
    # Escape in the viewer closed it, so the keyboard steps back to the vehicle it was opened from -
    # the same way in as the way out
    if _section == Section.SKINS or _section == Section.VEHICLE_ACTIONS:
        activate_section(Section.VEHICLES)
    _shown_index = -1
    %TrainsetGrid.set_marked(-1)
    _fade_list_panel(1.0)


## The scenery list and the viewer cross-fade in the same slot. Always from the alpha the panel has
## right now and with the tween of the other direction killed first: setting the alpha back to 0 on
## every open, while a fade-in was still running, is what made the two flap.
func _fade_list_panel(to_alpha: float) -> void:
    if _list_fade_tween:
        _list_fade_tween.kill()
    %ListPanel.visible = true
    _list_fade_tween = create_tween()
    _list_fade_tween.tween_property(%ListPanel, "modulate:a", to_alpha, VehicleViewer.FADE_TIME)
    if to_alpha == 0.0:
        _list_fade_tween.tween_callback(%ListPanel.hide)


## A trainset is named by the vehicle the player starts in - the "trainset" line carries the
## starting track, not a name; the vehicles are named in "node <x> <y> <name> dynamic"
static func _get_trainset_name(trainset: TrainsetData) -> String:
    var driver: VehicleData = trainset.get_driver_vehicle()
    return _vehicle_name(driver) if driver else ""


## A vehicle's name for the player: as the scenery writes it, else its id, else what the catalogue
## finds it by
static func _vehicle_name(vehicle: VehicleData) -> String:
    if vehicle.name:
        return vehicle.name
    return vehicle.vehicle_id if vehicle.vehicle_id else vehicle.vehicle.get_file()


## Its vehicles as arranged, and whether that is not as the scenario gives them
func _format_trainset_note(trainset: TrainsetData) -> String:
    var arranged: Array = _arranged_trainsets.get(_get_trainset_key(trainset), trainset.members)
    var note: String = "%d POJAZDÓW" % arranged.size()
    if _is_trainset_modified(trainset):
        note += " · " + tr("modified").to_upper()
    return note


## The warning stays over the screen while the game directory holds no game data
func update_game_dir_warning() -> void:
    %GameDirWarning.visible = not MaszynaGameDirectory.is_game_dir_valid()
    %WarningDir.text = MaszynaGameDirectory.get_game_dir()


## The running plugins of other authors than the game's are named, with the risk of running their
## code - the game's own are no cause for a warning
func update_plugins_notice() -> void:
    var names: PackedStringArray = []
    for plugin: Dictionary in RuntimePluginServer.plugin_get_list():
        if plugin["loaded"] and not plugin["author"] == GameComponent.OFFICIAL_AUTHOR:
            names.append(plugin["name"])
    %PluginsNotice.visible = not names.is_empty()
    %PluginsLabel.text = tr("Plugins of other authors on: %s. Used at your own risk, no technical support is given for a modded game.") % ", ".join(names)


## The directory was changed in a game, which ended for it - the data is the new one's now
func show_game_dir_changed() -> void:
    %GameDirChangedNotice.message = (
        tr("The game's data is now read from %s.") % MaszynaGameDirectory.get_game_dir()
    )
    %GameDirChangedNotice.ask()


## Chosen here, the directory is the game's at once - saved, as the settings' "Save" would
func _on_game_dir_window_game_dir_chosen(path: String) -> void:
    MaszynaGameDirectory.save_game_dir(path)


## Shown over the screen once on every launch, until the player acknowledges it - after the game
## directory problem, when there is one
func show_development_notice() -> void:
    if _development_notice_shown:
        return
    _development_notice_shown = true
    %DevelopmentNotice.ask()


## The development notice is acknowledged - its button, Enter or Escape
func _on_development_notice_acknowledged() -> void:
    _ui_sounds.play(&"notice_acknowledged")


## The provider of the sceneries listed as [param provider_name]
func _get_provider(provider_name:StringName) -> SceneryProvider:
    return instance_from_id(SceneryServer.provider_get(provider_name)) as SceneryProvider
