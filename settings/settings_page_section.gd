class_name SettingsPageSection
extends FocusSection

## The settings of one section of the settings screen (libreloaded's SettingsPage, get_page()) as a
## section the keyboard walks. Up and down walk the page's items (SettingsPage.get_items()) - the
## rows, the advanced title, and the advanced rows while it is unfolded - and left leaves as
## navigate_left, to the sections; Enter on the title folds or unfolds it, switches a switch, and
## puts any other row into editing, where left and right change its value until Enter or Escape
## ends it; Tab and Shift+Tab go from a slider to its value field to type it and back. Down from the
## last item leaves as navigate_down, Escape (not editing) as cancelled.

## The bank this page plays from - it has to name "keystroke" and "change_focus"
@export var sounds: SfxBank = null

## The item the keyboard is on - a row or the advanced title
var _selected: Control = null
## Left and right change the selected row's value instead of leaving the page
var _editing: bool = false
var _ui_sounds: SfxPlayer


func _ready() -> void:
    super()
    _ui_sounds = SfxPlayer.new()
    _ui_sounds.bank = sounds
    add_child(_ui_sounds)
    focus_taken.connect(_ui_sounds.play.bind(&"change_focus"))
    # the first row, or the advanced title of a page of advanced rows alone
    var items: Array[Control] = %Page.get_items()
    if items:
        _selected = items[0]


## The section's settings
func get_page() -> SettingsPage:
    return %Page


## Only the rows found are shown (SettingsPage.filter_rows()); the keyboard goes to the first one
## shown when its row went
func filter_rows(text: String) -> void:
    %Page.filter_rows(text)
    var items: Array[Control] = %Page.get_items()
    if items and not _selected in items:
        _select(items[0])


## The selected item is lit only while the page has the focus, and nothing is edited without it
func _process_dirty() -> void:
    super()
    if not focused:
        _set_editing(false)
    %Page.set_item_selected(_selected, focused)


## A row is being edited - its keys are its own, Tab included, which goes between its control and
## its value field, or is bound by a row waiting for a key (the screen's Tab walks the sections only
## while no row is edited)
func is_editing() -> bool:
    return _editing or (_selected is SettingRow and (_selected as SettingRow).is_taking_keys())


func _input(event: InputEvent) -> void:
    if not is_visible_in_tree():
        return
    # a click on an item - its slider, its field, its switch - chooses it, as the keyboard would,
    # and asks for the page's focus; the control under it takes the click itself, and whatever was
    # being edited is left
    # (only inside the list's view: a row scrolled away keeps its place under what is shown there)
    var click: InputEventMouseButton = event as InputEventMouseButton
    if click and click.pressed:
        if not %Page.get_global_rect().has_point(click.position):
            return
        # bottom up: "Advanced" spans its own rows, which come after it, so a row is found first
        var items: Array[Control] = %Page.get_items()
        items.reverse()
        for item: Control in items:
            if item.get_global_rect().has_point(click.position):
                if not item == _selected:
                    _set_editing(false)
                    _select(item)
                focus_requested.emit()
                return
        return
    if not focused:
        return
    var row: SettingRow = _selected as SettingRow
    # a value typed into a row's field takes every key until the field is left - Tab and Shift+Tab
    # go back to the control, Escape ends the editing
    if get_viewport().gui_get_focus_owner() is LineEdit:
        if (
            event.is_action_pressed("menu_next_section", true, true)
            or event.is_action_pressed("menu_previous_section", true, true)
        ):
            row.toggle_value_typing()
        elif event.is_action_pressed("menu_back", false, true):
            row.toggle_value_typing()
            _set_editing(false)
        else:
            return
        get_viewport().set_input_as_handled()
        return
    if _editing:
        if (
            event.is_action_pressed("menu_next_section", true, true)
            or event.is_action_pressed("menu_previous_section", true, true)
        ):
            row.toggle_value_typing()
        elif event.is_action_pressed("menu_right", true, true):
            row.step_up()
        elif event.is_action_pressed("menu_left", true, true):
            row.step_down()
        elif (
            event.is_action_pressed("menu_activate", false, true)
            or event.is_action_pressed("menu_back", false, true)
        ):
            _set_editing(false)
        else:
            return
        get_viewport().set_input_as_handled()
        return
    var items: Array[Control] = %Page.get_items()
    # nothing found by the search: down leaves the page, the rest is the section's
    if items.is_empty():
        if event.is_action_pressed("menu_down", true, true):
            navigate_down.emit()
            get_viewport().set_input_as_handled()
        else:
            super(event)
        return
    var at: int = items.find(_selected)
    if event.is_action_pressed("menu_down", true, true):
        if at == items.size() - 1:
            navigate_down.emit()
        else:
            _go_to(items[at + 1])
    elif event.is_action_pressed("menu_up", true, true):
        _go_to(items[maxi(at - 1, 0)])
    elif event.is_action_pressed("menu_activate", false, true):
        # a row that is not available takes nothing, editing included
        if not row:
            %Page.toggle_advanced()
        elif not row.available:
            pass
        elif row.is_edited_by_steps():
            _set_editing(true)
        else:
            row.activate()
    else:
        super(event)
        return
    get_viewport().set_input_as_handled()


## A click anywhere on the page asks for its focus; the control under it takes the click itself
func _gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed:
        focus_requested.emit()


func _set_editing(editing: bool) -> void:
    if editing == _editing:
        return
    _editing = editing
    (_selected as SettingRow).set_editing(_editing)


func _go_to(item: Control) -> void:
    if item == _selected:
        return
    _ui_sounds.play(&"keystroke")
    _select(item)
    scroll_to_item(%Page, _selected)


## The keyboard's item moves, lit only while the page has the focus - where the list stands is the
## caller's: the keyboard brings it into view, a click is on one in view already
func _select(item: Control) -> void:
    %Page.set_item_selected(_selected, false)
    _selected = item
    %Page.set_item_selected(_selected, focused)


## Folded under a chosen advanced row - a click on the title, the page hidden: the keyboard goes up
## to the title
func _on_page_advanced_folded(title: Control) -> void:
    if _selected is SettingRow and (_selected as SettingRow).advanced:
        _select(title)
