extends GutTest

## The vehicle browser (vehicle_browser_window.gd): the categories of the catalogue's types of vehicle
## (VehicleCatalogServer.class_list()) as their provider names them, the types by their
## manufacturer's or their carriers' designation, as "Group by" chooses, and the vehicle chosen
## handed on in its livery. The vehicles come from a
## catalogue provider of the test's own, the only one registered while it runs - no game directory
## is read.

const BROWSER: PackedScene = preload("res://scenery_selector/vehicle_browser_window.tscn")
const PROVIDER_NAME: StringName = &"browser_test"
## The provider's types: a manufacturer's designation, the carriers' and the livery of its vehicle;
## a type of several carriers' designations, a type of none
const DIESEL_TYPES: Array[Array] = [
    ["6D", ["SM42"], "green"],
    ["6Dg", ["SM42", "SP42"], "red"],
    ["411D", [], "plain"],
]
const FREIGHT_TYPE: Array = ["Fals", [], "brown"]
## The provider's categories, in its order, and their names in English
const FREIGHT_CATEGORY: String = "freight"
const DIESEL_CATEGORY: String = "diesel"
const CATEGORY_NAMES: Dictionary[String, String] = {FREIGHT_CATEGORY: "Wagons", DIESEL_CATEGORY: "Diesels"}


## The types of FREIGHT_TYPE and DIESEL_TYPES, in their categories, a vehicle of one livery each
class TestProvider extends VehicleCatalogProvider:
    func class_list() -> Array[VehicleClass]:
        var classes: Array[VehicleClass] = []
        var types: Array[Array] = [FREIGHT_TYPE]
        types.append_array(DIESEL_TYPES)
        for type: Array in types:
            var vehicle_class: VehicleClass = VehicleClass.new()
            vehicle_class.vehicle_provider = PROVIDER_NAME
            vehicle_class.manufacturer_designation = type[0]
            vehicle_class.designations = PackedStringArray(type[1])
            vehicle_class.category = FREIGHT_CATEGORY if type == FREIGHT_TYPE else DIESEL_CATEGORY
            vehicle_class.category_lang.assign({"en": CATEGORY_NAMES[vehicle_class.category]})
            var vehicle: VehicleData = VehicleData.new()
            vehicle.vehicle_provider = PROVIDER_NAME
            vehicle.vehicle = "test/%s" % type[0]
            vehicle.livery = type[2]
            vehicle.name = type[2]
            vehicle_class.vehicles.append(vehicle)
            classes.append(vehicle_class)
        return classes


var _provider: TestProvider = null
## The catalogue providers registered before the test, by name - back after it
var _registered: Dictionary[StringName, int] = {}
var _browser: VehicleBrowserWindow = null


func before_each() -> void:
    for provider_name: String in VehicleCatalogServer.provider_get_list():
        _registered[StringName(provider_name)] = VehicleCatalogServer.provider_get(provider_name)
        VehicleCatalogServer.provider_unregister(provider_name)
    _provider = TestProvider.new()
    add_child_autofree(_provider)
    VehicleCatalogServer.provider_register(PROVIDER_NAME, _provider.get_instance_id())
    _browser = BROWSER.instantiate()
    add_child_autofree(_browser)
    _browser.open()


func after_each() -> void:
    VehicleCatalogServer.provider_unregister(PROVIDER_NAME)
    for provider_name: StringName in _registered:
        VehicleCatalogServer.provider_register(provider_name, _registered[provider_name])
    _registered.clear()


## The titles of [param column]'s rows, top first - those of [param titles] it shows
func _rows(titles: Array[String], column: String = "%GroupList") -> Array[String]:
    var shown: Array[String] = []
    for label: Label in _browser.get_node(column).find_children("*", "Label", true, false):
        if not label.is_queued_for_deletion() and label.text in titles:
            shown.append(label.text)
    return shown


func test_the_categories_are_listed_by_their_providers_name_in_its_order() -> void:
    assert_eq(_rows(["Wagons", "Diesels"] as Array[String], "%CategoryList"), ["Wagons", "Diesels"] as Array[String])


func test_the_types_are_listed_by_their_manufacturers_designation_as_written_in_natural_order() -> void:
    _browser.switch_group_by()
    # the rows replaced go at the end of the frame
    await get_tree().process_frame

    assert_eq(_rows(["6D", "6Dg", "411D", "Fals"] as Array[String]), ["6D", "6Dg", "411D", "Fals"] as Array[String])


## The carriers' designations are what "Group by" shows first
func test_a_type_is_under_each_of_its_carriers_designations_and_one_of_none_first() -> void:
    var none: String = tr("No designation")

    assert_eq(_rows([none, "SM42", "SP42", "6D"] as Array[String]), [none, "SM42", "SP42"] as Array[String])


func test_the_vehicle_chosen_is_handed_on_in_its_livery() -> void:
    watch_signals(_browser)
    _browser.get_node("%VehicleGrid").select(0)

    _browser.choose_selected_vehicle()

    assert_signal_emitted(_browser, "vehicle_chosen")
    var chosen: VehicleData = get_signal_parameters(_browser, "vehicle_chosen")[0]
    # the first row is the types of no carriers' designation, the freight car first
    assert_eq([chosen.vehicle_provider, chosen.vehicle, chosen.livery], [PROVIDER_NAME, "test/Fals", "brown"])
