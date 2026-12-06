class_name VehicleBrowserWindow
extends Control

## Every vehicle of the catalogue (VehicleCatalogServer) in a window of the game (UIWindow) over the
## screen that opened it: the kind in the first column (VehicleInfo.VehicleCategory), then the types
## of vehicle of that kind (VehicleClass) by their manufacturer's designation ("6D") or by their
## carriers' ("SM42"), as "Group by" chooses, and the side views of the vehicles of the row chosen,
## PAGE_SIZE of them at a time, that the search keeps (VehicleCatalogServer.vehicle_search()). Enter
## or "Select vehicle" chooses the selected vehicle, Escape or the close button leaves without; what
## the choice means is its owner's. The categories, "Group by", the groups, the grid and the buttons
## are its sections, Tab goes round them.

## A vehicle was chosen, in its livery - the browser's own copy, the owner's to keep
signal vehicle_chosen(vehicle: VehicleData)
## The window went, with a vehicle chosen or without
signal closed

## What the second column lists, in the order of the "Group by" choice
enum GroupBy {
    ## the manufacturer's designations of the types ("6D")
    MANUFACTURER_DESIGNATION,
    ## the carriers' designations ("SM42"); a type of several under each of them, a type of none
    ## under "No designation"
    DESIGNATION,
}

## The part of the game's window it takes, each way
const WINDOW_RATIO: float = 0.8
## Vehicles on one page of the grid - as many as the editor's vehicles panel shows
const PAGE_SIZE: int = 50
## The sidebar's first row, every category together
const ALL_CATEGORIES: int = -1
## The categories' names on the sidebar, as msgids, in their order there
const CATEGORY_NAMES: Dictionary[VehicleInfo.VehicleCategory, String] = {
    VehicleInfo.VehicleCategory.ELECTRIC_LOCOMOTIVE: "Electric locos",
    VehicleInfo.VehicleCategory.DIESEL_LOCOMOTIVE: "Diesel locos",
    VehicleInfo.VehicleCategory.STEAM_LOCOMOTIVE: "Steam locos",
    VehicleInfo.VehicleCategory.RAILCAR: "Railcars",
    VehicleInfo.VehicleCategory.MULTIPLE_UNIT: "EMU",
    VehicleInfo.VehicleCategory.UTILITY_VEHICLE: "Utility",
    VehicleInfo.VehicleCategory.DRAISINE: "Draisines",
    VehicleInfo.VehicleCategory.TRAM: "Trams",
    VehicleInfo.VehicleCategory.ROAD_TRUCK: "Trucks",
    VehicleInfo.VehicleCategory.ROAD_BUS: "Buses",
    VehicleInfo.VehicleCategory.ROAD_CAR: "Cars",
    VehicleInfo.VehicleCategory.PASSENGER_CAR: "Passenger cars",
    VehicleInfo.VehicleCategory.FREIGHT_CAR: "Freight cars",
    VehicleInfo.VehicleCategory.SPECIAL: "Special vehicles",
    VehicleInfo.VehicleCategory.OTHER: "Other vehicles",
}


## The catalogue's types of vehicle, by category in the sidebar's order - read at the first opening
## and again at the next one after the game's data was asked to be read again - and the category of
## each of their vehicles, in their order
var _classes: Array[VehicleClass] = []
var _classes_read: bool = false
var _vehicle_categories: Dictionary[VehicleData, VehicleInfo.VehicleCategory] = {}
## The category of each sidebar row - ALL_CATEGORIES first, then those the types are of - and the
## one chosen
var _listed_categories: Array[int] = []
var _category: int = ALL_CATEGORIES
## The vehicles of each row of the second column, and the row chosen
var _row_vehicles: Array[Array] = []
var _row: int = -1
## The vehicles of the row chosen the search kept, and the page of them the grid shows
var _found: Array[VehicleData] = []
var _page: int = 0


func _ready() -> void:
    GameDataServer.data_reload_requested.connect(_on_data_reload_requested)


func _exit_tree() -> void:
    GameDataServer.data_reload_requested.disconnect(_on_data_reload_requested)


## The game's data is read again: so are the types of vehicle, as the window opens next
func _on_data_reload_requested() -> void:
    _classes_read = false


## Shown as it was left - the search, the page, the selected vehicle and the scroll stay; only the
## game's data read again has other types of vehicle to list and search anew
func open() -> void:
    if not _classes_read:
        read_classes()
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


## The catalogue's types of vehicle and the categories they are of, in the sidebar's order; the list
## selects the first row - every vehicle - and reports it back, so the second column follows from
## there
func read_classes() -> void:
    _classes.clear()
    _vehicle_categories.clear()
    _listed_categories.assign([ALL_CATEGORIES])
    var names: PackedStringArray = [tr("All vehicles")]
    for category: VehicleInfo.VehicleCategory in CATEGORY_NAMES:
        var of_category: Array[VehicleClass] = VehicleCatalogServer.class_list(category)
        if not of_category:
            continue
        _listed_categories.append(category)
        names.append(tr(CATEGORY_NAMES[category]))
        _classes.append_array(of_category)
        for vehicle_class: VehicleClass in of_category:
            for vehicle: VehicleData in vehicle_class.vehicles:
                _vehicle_categories[vehicle] = category
    _classes_read = true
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


## The second column for the chosen category: the designations its types are of, as their provider
## writes them, in their natural order - the types of no carriers' designation under
## "No designation", first. The list selects the first row and reports it back, so the search
## follows from there.
func list_rows() -> void:
    var by_designation: bool = %GroupBy.selected == GroupBy.DESIGNATION
    var rows: Dictionary[String, Array] = {}
    for vehicle_class: VehicleClass in _classes:
        if not _category == ALL_CATEGORIES and not vehicle_class.category == _category:
            continue
        var keys: PackedStringArray = (
            vehicle_class.designations if by_designation else PackedStringArray([vehicle_class.manufacturer_designation])
        )
        if not keys:
            keys = PackedStringArray([""])
        for key: String in keys:
            if not rows.has(key):
                rows[key] = []
            rows[key].append_array(vehicle_class.vehicles)
    var keys: Array[String] = []
    keys.assign(rows.keys())
    keys.sort_custom(func(first: String, second: String) -> bool: return first.naturalnocasecmp_to(second) < 0)
    var titles: PackedStringArray = []
    _row_vehicles.clear()
    for key: String in keys:
        titles.append(key if key else tr("No designation"))
        _row_vehicles.append(rows[key])
    var notes: PackedStringArray = []
    notes.resize(titles.size())
    %GroupList.set_rows(titles, notes)


func _on_group_list_item_selected(index: int) -> void:
    _row = index
    search_vehicles()


## The vehicles of the chosen row that the search keeps (VehicleCatalogServer.vehicle_search()),
## from their first page. Every category and every row counts what the search kept in it, so the
## columns tell where else it found something.
func search_vehicles() -> void:
    var vehicles: Array[VehicleData] = []
    vehicles.assign(_vehicle_categories.keys())
    var kept: Dictionary[VehicleData, bool] = {}
    var counts: Dictionary[int, int] = {ALL_CATEGORIES: 0}
    for vehicle: VehicleData in VehicleCatalogServer.vehicle_search(vehicles, %SearchInput.get_text()):
        kept[vehicle] = true
        counts[ALL_CATEGORIES] += 1
        counts[_vehicle_categories[vehicle]] = counts.get(_vehicle_categories[vehicle], 0) + 1
    for row: int in _listed_categories.size():
        %CategoryList.set_row_note(row, str(counts.get(_listed_categories[row], 0)))
    var is_kept: Callable = func(vehicle: VehicleData) -> bool: return kept.has(vehicle)
    for row: int in _row_vehicles.size():
        %GroupList.set_row_note(row, str(_row_vehicles[row].filter(is_kept).size()))
    _found.clear()
    if _row >= 0:
        _found.assign(_row_vehicles[_row].filter(is_kept))
    show_page(0)


func show_page(page: int) -> void:
    var page_count: int = maxi(ceili(float(_found.size()) / PAGE_SIZE), 1)
    _page = clampi(page, 0, page_count - 1)
    %PageLabel.text = "%d/%d" % [_page + 1, page_count]
    %PreviousPageButton.disabled = _page <= 0
    %NextPageButton.disabled = _page >= page_count - 1
    %SelectButton.disabled = not _found
    var tiles: Array[TileGrid.Tile] = []
    for vehicle: VehicleData in _found.slice(_page * PAGE_SIZE, (_page + 1) * PAGE_SIZE):
        tiles.append(TileGrid.Tile.new(vehicle, vehicle.vehicle, vehicle.name))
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


## Up from the first row of a page: the page before, its last vehicle selected - the one right above
## where the keyboard was
func _on_vehicle_grid_navigate_up() -> void:
    if _page <= 0:
        return
    show_previous_page()
    %VehicleGrid.select(PAGE_SIZE - 1)


## The vehicle the grid has selected goes to the owner - a copy, the type's own stays as it is - and
## the window closes
func choose_selected_vehicle() -> void:
    var index: int = %VehicleGrid.get_selected()
    if index < 0:
        return
    vehicle_chosen.emit(_found[_page * PAGE_SIZE + index].duplicate())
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
