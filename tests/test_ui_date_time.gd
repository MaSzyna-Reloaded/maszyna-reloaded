extends GutTest

## The date and time set field by field (UIDateTime): a field goes round, the year stops at its
## ends, and a day past the end of its month is moved back to the month's last

const UI_DATE_TIME: PackedScene = preload("res://ui/ui_date_time.tscn")
## The 31st of January, a leap year
const START: Dictionary = {"year": 2024, "month": 1, "day": 31, "hour": 23, "minute": 59}

var _date_time: UIDateTime = null


func before_each() -> void:
    _date_time = UI_DATE_TIME.instantiate()
    add_child_autofree(_date_time)
    _date_time.set_datetime(START)


func test_it_gives_back_the_date_and_time_it_was_set_to() -> void:
    assert_eq(_date_time.get_datetime(), START)


func test_a_month_with_fewer_days_takes_the_day_back_to_its_last() -> void:
    watch_signals(_date_time)
    _date_time.choose_field(UIDateTime.Field.MONTH)
    _date_time.step_field(1)

    assert_eq(_date_time.get_datetime()["month"], 2)
    assert_eq(_date_time.get_datetime()["day"], 29, "the 29th of February of a leap year")
    assert_signal_emitted(_date_time, "changed")


func test_the_minute_and_the_hour_go_round() -> void:
    _date_time.choose_field(UIDateTime.Field.MINUTE)
    _date_time.step_field(1)
    _date_time.choose_field(UIDateTime.Field.HOUR)
    _date_time.step_field(1)

    assert_eq(_date_time.get_datetime()["minute"], 0)
    assert_eq(_date_time.get_datetime()["hour"], 0)


func test_the_year_stops_at_its_last() -> void:
    var last: Dictionary = START.duplicate()
    last["year"] = UIDateTime.YEAR_MAX
    _date_time.set_datetime(last)
    _date_time.choose_field(UIDateTime.Field.YEAR)
    _date_time.step_field(1)

    assert_eq(_date_time.get_datetime()["year"], UIDateTime.YEAR_MAX)
