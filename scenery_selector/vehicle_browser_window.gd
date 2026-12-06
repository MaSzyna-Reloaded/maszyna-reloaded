class_name VehicleBrowserWindow
extends Control

## Every vehicle of the game (MaszynaVehiclesBank) in a window of the game (UIWindow) over the
## screen that opened it, as the launcher of the original lists them: the category in the first
## column (MaszynaVehiclesBank.Category), then the texture groups of its skins - or its vehicles,
## as "Group by" chooses - and the side views of the skins of the group or the vehicle chosen,
## PAGE_SIZE of them at a time, that the search keeps. Enter or "Select vehicle" chooses the
## selected skin, Escape or the close button leaves without; what the choice means is its owner's.
## The categories, "Group by", the groups, the grid and the buttons are its sections, Tab goes
## round them.

## A vehicle was chosen - its directory as a scenery names it ("dynamic/pkp/en57_v1"), its file
## name and the skin chosen
signal vehicle_chosen(data_path: String, file_name: String, skin: String)
## The window went, with a vehicle chosen or without
signal closed

## What the second column lists, in the order of the "Group by" choice
enum GroupBy {
    ## the texture groups of the index's skin lines ("EN57"), whatever vehicle a skin is of
    TEXTURE_GROUP,
    ## the vehicles, each with every skin of its own
    VEHICLE,
}

## The part of the game's window it takes, each way
const WINDOW_RATIO: float = 0.8
## Skins on one page of the grid - as many as the editor's vehicles panel shows
const PAGE_SIZE: int = 50
## The sidebar's first row, every category together
const ALL_CATEGORIES: int = -1
## The categories' names on the sidebar, as msgids
const CATEGORY_NAMES: Dictionary[MaszynaVehiclesBank.Category, String] = {
    MaszynaVehiclesBank.Category.ELECTRIC_LOCOS: "Electric locos",
    MaszynaVehiclesBank.Category.DIESEL_LOCOS: "Diesel locos",
    MaszynaVehiclesBank.Category.STEAM_LOCOS: "Steam locos",
    MaszynaVehiclesBank.Category.RAILCARS: "Railcars",
    MaszynaVehiclesBank.Category.EMU: "EMU",
    MaszynaVehiclesBank.Category.UTILITY: "Utility",
    MaszynaVehiclesBank.Category.DRAISINES: "Draisines",
    MaszynaVehiclesBank.Category.TRAMS: "Trams",
    MaszynaVehiclesBank.Category.TRUCKS: "Trucks",
    MaszynaVehiclesBank.Category.BUSES: "Buses",
    MaszynaVehiclesBank.Category.CARS: "Cars",
    MaszynaVehiclesBank.Category.PEOPLE: "People",
    MaszynaVehiclesBank.Category.ANIMALS: "Animals",
    MaszynaVehiclesBank.Category.CARRIAGES: "Carriages",
    MaszynaVehiclesBank.Category.UNKNOWN: "Unknown",
}


## A skin of the index with the vehicle it is of
class VehicleSkin:
    var vehicle: MaszynaVehiclesBank.Vehicle
    var skin: MaszynaVehiclesBank.SkinSet

    func _init(p_vehicle: MaszynaVehiclesBank.Vehicle, p_skin: MaszynaVehiclesBank.SkinSet) -> void:
        vehicle = p_vehicle
        skin = p_skin


## Every vehicle of the game directory they were read from - read once per directory, a scan of
## the whole dynamic/ is no work for every opening - and every skin of them, in their order
var _vehicles: Array[MaszynaVehiclesBank.Vehicle] = []
var _vehicles_game_dir: String = ""
var _skins: Array[VehicleSkin] = []
## The category of each sidebar row - ALL_CATEGORIES first, then those the vehicles have - and the
## one chosen
var _listed_categories: Array[int] = []
var _category: int = ALL_CATEGORIES
## The skins of each row of the second column, and the row chosen
var _row_skins: Array[Array] = []
var _row: int = -1
## The skins of the row chosen the search kept, and the page of them the grid shows
var _found: Array[VehicleSkin] = []
var _page: int = 0


## Shown as it was left - the search, the page, the selected skin and the scroll stay; only
## another game directory has other vehicles to read and search anew
func open() -> void:
    var game_dir: String = MaszynaGameDirectory.get_game_dir()
    if not game_dir == _vehicles_game_dir:
        _vehicles = MaszynaVehiclesBank.scan(game_dir)
        _vehicles_game_dir = game_dir
        _skins.clear()
        for vehicle: MaszynaVehiclesBank.Vehicle in _vehicles:
            for skin: MaszynaVehiclesBank.SkinSet in vehicle.skins:
                _skins.append(VehicleSkin.new(vehicle, skin))
        _list_categories()
    visible = true
    %Window.show_part(WINDOW_RATIO)
    %SearchInput.grab_typing_focus()
    focus_vehicles()


func close() -> void:
    for section: FocusSection in _get_sections():
        section.release_section_focus()
    %SearchInput.release_typing_focus()
    %Window.hide()
    visible = false
    closed.emit()


## The categories the vehicles have, in their order; the list selects the first row - every
## vehicle - and reports it back, so the second column follows from there
func _list_categories() -> void:
    var categories: Dictionary[int, bool] = {}
    for vehicle: MaszynaVehiclesBank.Vehicle in _vehicles:
        categories[vehicle.category] = true
    _listed_categories.assign([ALL_CATEGORIES])
    var names: PackedStringArray = [tr("All vehicles")]
    for category: MaszynaVehiclesBank.Category in CATEGORY_NAMES:
        if categories.has(category):
            _listed_categories.append(category)
            names.append(tr(CATEGORY_NAMES[category]))
    var notes: PackedStringArray = []
    notes.resize(names.size())
    %CategoryList.set_rows(names, notes)


func _on_category_list_item_selected(index: int) -> void:
    _category = _listed_categories[index] if index >= 0 else ALL_CATEGORIES
    list_rows()


func _on_group_by_item_selected(_index: int) -> void:
    list_rows()


## Left and right on "Group by": the other of its two choices
func switch_group_by() -> void:
    %GroupBy.select(wrapi(%GroupBy.selected + 1, 0, %GroupBy.item_count))
    list_rows()


## The second column for the chosen category: its texture groups in the order of their names, as
## the index writes them - a skin of no group under "No group", first - or its vehicles in their
## order. The list selects the first row and reports it back, so the search follows from there.
func list_rows() -> void:
    var by_group: bool = %GroupBy.selected == GroupBy.TEXTURE_GROUP
    # a vehicle by its directory and name, as the skins come - in the vehicles' order
    var rows: Dictionary[String, Array] = {}
    for listed: VehicleSkin in _skins:
        if not _category == ALL_CATEGORIES and not listed.vehicle.category == _category:
            continue
        var key: String = (
            listed.skin.group if by_group else listed.vehicle.data_path.path_join(listed.vehicle.file_name)
        )
        if not rows.has(key):
            rows[key] = []
        rows[key].append(listed)
    var keys: Array[String] = []
    keys.assign(rows.keys())
    if by_group:
        keys.sort()
    var titles: PackedStringArray = []
    _row_skins.clear()
    for key: String in keys:
        titles.append((key if key else tr("No group")) if by_group else key.get_file())
        _row_skins.append(rows[key])
    var notes: PackedStringArray = []
    notes.resize(titles.size())
    %GroupList.set_rows(titles, notes)


func _on_group_list_item_selected(index: int) -> void:
    _row = index
    search_vehicles()


## The skins of the chosen row that the search keeps (MaszynaVehiclesBank.parse_search()), from
## their first page. Every category and every row counts what the search kept in it, so the
## columns tell where else it found something.
func search_vehicles() -> void:
    var terms: Array[MaszynaVehiclesBank.SearchTerm] = MaszynaVehiclesBank.parse_search(%SearchInput.get_text())
    var kept: Dictionary[VehicleSkin, bool] = {}
    var counts: Dictionary[int, int] = {ALL_CATEGORIES: 0}
    for listed: VehicleSkin in _skins:
        if not MaszynaVehiclesBank.skin_matches(listed.skin, terms):
            continue
        kept[listed] = true
        counts[ALL_CATEGORIES] += 1
        counts[listed.vehicle.category] = counts.get(listed.vehicle.category, 0) + 1
    for row: int in _listed_categories.size():
        %CategoryList.set_row_note(row, str(counts.get(_listed_categories[row], 0)))
    var is_kept: Callable = func(listed: VehicleSkin) -> bool: return kept.has(listed)
    for row: int in _row_skins.size():
        %GroupList.set_row_note(row, str(_row_skins[row].filter(is_kept).size()))
    _found.clear()
    if _row >= 0:
        _found.assign(_row_skins[_row].filter(is_kept))
    show_page(0)


func show_page(page: int) -> void:
    var page_count: int = maxi(ceili(float(_found.size()) / PAGE_SIZE), 1)
    _page = clampi(page, 0, page_count - 1)
    %PageLabel.text = "%d/%d" % [_page + 1, page_count]
    %PreviousPageButton.disabled = _page <= 0
    %NextPageButton.disabled = _page >= page_count - 1
    %SelectButton.disabled = not _found
    var tiles: Array[TileGrid.Tile] = []
    for listed: VehicleSkin in _found.slice(_page * PAGE_SIZE, (_page + 1) * PAGE_SIZE):
        tiles.append(TileGrid.Tile.new(
            SelectorVehicle.of(listed.vehicle.data_path, listed.vehicle.file_name, listed.skin.name, ""),
            listed.vehicle.data_path.path_join(listed.vehicle.file_name),
            listed.skin.title if listed.skin.title else listed.skin.name
        ))
    # an empty grid hides itself; the column keeps its room and says so, with the way back from a
    # search that found nothing
    %VehicleGrid.set_tiles(tiles)
    %NoneFound.visible = not tiles
    %ClearSearchButton.visible = not tiles and not %SearchInput.get_text() == ""


## The next page; past the last one the keyboard steps down to the buttons
func show_next_page() -> void:
    if _page * PAGE_SIZE + PAGE_SIZE >= _found.size():
        focus_actions()
        return
    show_page(_page + 1)


func show_previous_page() -> void:
    show_page(_page - 1)


## Up from the first row of a page: the page before, its last skin selected - the one right above
## where the keyboard was
func _on_vehicle_grid_navigate_up() -> void:
    if _page <= 0:
        return
    show_previous_page()
    %VehicleGrid.select(PAGE_SIZE - 1)


## The skin the grid has selected goes to the owner with its vehicle, and the window closes
func choose_selected_vehicle() -> void:
    var index: int = %VehicleGrid.get_selected()
    if index < 0:
        return
    var listed: VehicleSkin = _found[_page * PAGE_SIZE + index]
    # the bank names the directory as a "dynamic" line does, with a slash first; a scenery does not
    vehicle_chosen.emit(listed.vehicle.data_path.trim_prefix("/"), listed.vehicle.file_name, listed.skin.name)
    close()


## The sections are exclusive; every way between them ends in one of these
func focus_categories() -> void:
    _focus_section(%CategoryList)


func focus_group_by() -> void:
    _focus_section(%GroupBySection)


func focus_groups() -> void:
    _focus_section(%GroupList)


func focus_vehicles() -> void:
    if not %VehicleGrid.visible:
        focus_actions()
        return
    _focus_section(%VehicleGrid)


func focus_actions() -> void:
    _focus_section(%ActionsSection)


func _focus_section(focused: FocusSection) -> void:
    for section: FocusSection in _get_sections():
        if not section == focused:
            section.release_section_focus()
    focused.grab_section_focus()


## The sections in the order Tab goes round them
func _get_sections() -> Array[FocusSection]:
    return [%CategoryList, %GroupBySection, %GroupList, %VehicleGrid, %ActionsSection]


## The search waits for the typing to stop - a page of side views is no work for every key
func _on_search_input_typed(_text: String) -> void:
    %SearchDebounce.start()


## Tab and Shift+Tab: the next or the previous section
func _on_window_window_input(event: InputEvent) -> void:
    var step: int = (
        1 if event.is_action_pressed("menu_next_section", true, true)
        else -1 if event.is_action_pressed("menu_previous_section", true, true)
        else 0
    )
    if step == 0:
        return
    %Window.set_input_as_handled()
    var sections: Array[FocusSection] = _get_sections()
    var at: int = sections.find_custom(func(section: FocusSection) -> bool: return section.focused)
    [focus_categories, focus_group_by, focus_groups, focus_vehicles, focus_actions][
        wrapi(at + step, 0, sections.size())
    ].call()
