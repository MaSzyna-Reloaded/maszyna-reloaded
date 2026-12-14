extends GutTest

## The date and time a scenario starts at in the scenery selector (scenery_selector_screen.gd): the
## ones the scenery declares, as its provider describes them, changed by the player and handed on
## with the scenery (scenery_selected) - and the weather, the scenery's own unless the player chose
## one. The sceneries come from a provider of the test's own, the
## only one registered while it runs.

const SCREEN: PackedScene = preload("res://scenery_selector/scenery_selector_screen.tscn")
const PROVIDER_NAME: StringName = &"selector_start_test"
const SCENERY_ID: String = "selector_start_test.scn"
## 18:45 on the 1st of February 2025
const START_TIME: float = 18.75
const START_DATE: Dictionary = {"year": 2025, "month": 2, "day": 1}
const START: Dictionary = {"year": 2025, "month": 2, "day": 1, "hour": 18, "minute": 45}


## A scenery of one trainset, declaring its start at START
class TestProvider extends SceneryProvider:
    func list() -> Array[SceneryInfo]:
        var info: SceneryInfo = SceneryInfo.new()
        info.provider = PROVIDER_NAME
        info.id = SCENERY_ID
        info.title = "Selector start test"
        var sceneries: Array[SceneryInfo] = [info]
        return sceneries

    func describe(info: SceneryInfo) -> SceneryInfo:
        # a trainset the player can drive, which "Load" needs
        var vehicle: VehicleData = VehicleData.new()
        vehicle.vehicle_id = "loco"
        vehicle.vehicle = "dynamic/test/loco"
        vehicle.driver_type = VehicleData.DRIVER_HEAD
        var member: TrainsetMemberData = TrainsetMemberData.new()
        member.vehicle = vehicle
        var trainset: TrainsetData = TrainsetData.new()
        trainset.members.append(member)
        info.trainsets.assign([trainset])
        info.start_time = START_TIME
        info.start_date = START_DATE
        return info


var _provider: TestProvider = null
## The providers registered before the test, by name - back after it
var _registered: Dictionary[StringName, int] = {}
var _screen: Control = null


func before_each() -> void:
    for provider_name: String in SceneryServer.provider_get_list():
        _registered[StringName(provider_name)] = SceneryServer.provider_get(provider_name)
        SceneryServer.provider_unregister(provider_name)
    _provider = TestProvider.new()
    _provider.title = "Test"
    add_child_autofree(_provider)
    SceneryServer.provider_register(PROVIDER_NAME, _provider.get_instance_id())
    _screen = SCREEN.instantiate()
    add_child_autofree(_screen)
    _screen.list_sceneries()


func after_each() -> void:
    SceneryServer.provider_unregister(PROVIDER_NAME)
    for provider_name: StringName in _registered:
        SceneryServer.provider_register(provider_name, _registered[provider_name])
    _registered.clear()


func test_it_shows_the_start_the_scenery_declares() -> void:
    assert_eq(_screen.get_node("%StartDateTime").get_datetime(), START)


func test_the_start_the_player_chose_goes_with_the_scenery() -> void:
    var date_time: UIDateTime = _screen.get_node("%StartDateTime")
    date_time.choose_field(UIDateTime.Field.HOUR)
    date_time.step_field(-1)
    var chosen: Dictionary = START.duplicate()
    chosen["hour"] -= 1
    watch_signals(_screen)

    _screen.load_selected_scenery()

    assert_signal_emitted(_screen, "scenery_selected", "the scenery is loaded")
    var parameters: Array = get_signal_parameters(_screen, "scenery_selected")
    assert_eq(parameters[3] if parameters else {}, chosen)


func test_the_scenery_s_own_weather_goes_unless_one_is_chosen() -> void:
    assert_eq(_loaded_weather(), SceneryWorld.StartWeather.DECLARED)


func test_the_weather_the_player_chose_goes_with_the_scenery() -> void:
    _screen.select_next_weather()

    assert_eq(_loaded_weather(), SceneryWorld.StartWeather.CLEAR)


## The weather the selector loads the scenery in, as scenery_selected hands it on
func _loaded_weather() -> int:
    watch_signals(_screen)
    _screen.load_selected_scenery()
    var parameters: Array = get_signal_parameters(_screen, "scenery_selected")
    return parameters[4] if parameters else -1
