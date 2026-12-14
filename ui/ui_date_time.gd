class_name UIDateTime
extends FocusSection

## A date and a time of day the player sets field by field - day, month, year, hour and minute, as
## UIButtons in a row, with "-" and "+" after them. A keyboard-navigable section of its screen: left
## and right choose the field (past the first or the last one the keyboard leaves the section), up
## and down change it, and the chosen field is lit and framed as a chosen button. A click chooses a
## field, the mouse wheel over it and "-" / "+" change it. A day past the end of its month is moved
## back to the month's last.

## The player changed a field
signal changed

## The fields in the order they stand
enum Field { DAY, MONTH, YEAR, HOUR, MINUTE }

## The years it offers
const YEAR_MIN: int = 1900
const YEAR_MAX: int = 2100
const MONTHS_PER_YEAR: int = 12
## How each field is written: two digits, four for the year
const FIELD_FORMATS: Dictionary[Field, String] = {
    Field.DAY: "%02d",
    Field.MONTH: "%02d",
    Field.YEAR: "%04d",
    Field.HOUR: "%02d",
    Field.MINUTE: "%02d",
}
## The keys of Time's date-time dictionary (Time.get_datetime_dict_from_system()) of each field
const FIELD_KEYS: Dictionary[Field, String] = {
    Field.DAY: "day",
    Field.MONTH: "month",
    Field.YEAR: "year",
    Field.HOUR: "hour",
    Field.MINUTE: "minute",
}

## The value of each field, by Field
var _values: Array[int] = [1, 1, YEAR_MIN, 0, 0]
## The field the keyboard and "-" / "+" change
var _field: Field = Field.HOUR


## The fields are written once they stand, whatever date they hold
func _ready() -> void:
    super()
    _dirty = true
    set_process(true)


## The date and time shown, as Time's date-time dictionary has them ("year", "month", "day",
## "hour", "minute"); what the player does from there is announced by `changed`
func set_datetime(datetime: Dictionary) -> void:
    for field: Field in FIELD_KEYS:
        _values[field] = int(datetime[FIELD_KEYS[field]])
    _dirty = true
    set_process(true)


## The date and time set, as Time's date-time dictionary has them
func get_datetime() -> Dictionary:
    var datetime: Dictionary = {}
    for field: Field in FIELD_KEYS:
        datetime[FIELD_KEYS[field]] = _values[field]
    return datetime


## The field the keyboard, "-" and "+" change from now on
func choose_field(field: Field) -> void:
    _field = field
    _dirty = true
    set_process(true)


## The chosen field `step` up (1) or down (-1): the day, the month, the hour and the minute go round,
## the year stops at YEAR_MIN and YEAR_MAX
func step_field(step: int) -> void:
    match _field:
        Field.DAY:
            _values[Field.DAY] = wrapi(_values[Field.DAY] - 1 + step, 0, _days_in_month()) + 1
        Field.MONTH:
            _values[Field.MONTH] = wrapi(_values[Field.MONTH] - 1 + step, 0, MONTHS_PER_YEAR) + 1
        Field.YEAR:
            _values[Field.YEAR] = clampi(_values[Field.YEAR] + step, YEAR_MIN, YEAR_MAX)
        Field.HOUR:
            _values[Field.HOUR] = wrapi(_values[Field.HOUR] + step, 0, Units.HOURS_PER_DAY)
        Field.MINUTE:
            _values[Field.MINUTE] = wrapi(_values[Field.MINUTE] + step, 0, Units.MINUTES_PER_HOUR)
    _values[Field.DAY] = mini(_values[Field.DAY], _days_in_month())
    _dirty = true
    set_process(true)
    changed.emit()


## Left and right choose the field and leave the section past its ends, up and down change it; the
## rest are the keys of every section
func _input(event: InputEvent) -> void:
    if not focused or not is_visible_in_tree():
        return
    if event.is_action_pressed("menu_left", true, true) and _field > 0:
        choose_field((_field - 1) as Field)
    elif event.is_action_pressed("menu_right", true, true) and _field < Field.MINUTE:
        choose_field((_field + 1) as Field)
    elif event.is_action_pressed("menu_up", true, true):
        step_field(1)
    elif event.is_action_pressed("menu_down", true, true):
        step_field(-1)
    else:
        super(event)
        return
    get_viewport().set_input_as_handled()


func _process_dirty() -> void:
    super()
    var buttons: Array[UIButton] = [%Day, %Month, %Year, %Hour, %Minute]
    for field: Field in FIELD_FORMATS:
        buttons[field].text = FIELD_FORMATS[field] % _values[field]
        buttons[field].set_chosen(focused and field == _field)


## A click on a field chooses it, and asks the section's focus for it
func _on_field_pressed(field: Field) -> void:
    choose_field(field)
    focus_requested.emit()


## The mouse wheel over a field changes it
func _on_field_gui_input(event: InputEvent, field: Field) -> void:
    var button: InputEventMouseButton = event as InputEventMouseButton
    if not button or not button.pressed:
        return
    if button.button_index == MOUSE_BUTTON_WHEEL_UP:
        choose_field(field)
        step_field(1)
    elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
        choose_field(field)
        step_field(-1)
    else:
        return
    get_viewport().set_input_as_handled()


## The days of the month and year set: the day before the 1st of the next month
func _days_in_month() -> int:
    var december: bool = _values[Field.MONTH] == MONTHS_PER_YEAR
    var next_month: int = Time.get_unix_time_from_datetime_dict({
        "year": _values[Field.YEAR] + (1 if december else 0),
        "month": 1 if december else _values[Field.MONTH] + 1,
        "day": 1,
    })
    return Time.get_date_dict_from_unix_time(next_month - Units.SECONDS_PER_DAY)["day"]
