extends Control

## The loading screen of a scenery: the name large on the left, the stages as bars (the board,
## loading_layout.gd). The screen keeps the time of the load and notices the progress standing;
## the board shows it.

## Seconds the progress may stand before the screen says the load is still going - a large
## include holds the files stage for a while, and a standing bar reads as a hang
const STALL_SEC: float = 1.5
const MSEC_PER_SEC: float = 1000.0
## Height of the window the board is laid out for; in a window of another height it is scaled
## whole, so it keeps its proportions in a resized window as on any screen
const REFERENCE_HEIGHT: float = 1080.0

var _progress: float = 0.0
var _started_msec: int = 0
var _progressed_msec: int = 0
## The player was told that the caches a new build cleared are built anew - on the session's first
## load, which builds them
var _cache_rebuilding_told: bool = false


func _ready() -> void:
    visible = false
    # sized and scaled from the top-left by the window below, not by its anchors; grow from the
    # end so set_size() never shifts the board off (0, 0) when the scene's full-rect preset had
    # GROW_DIRECTION_BOTH
    %Board.grow_horizontal = Control.GROW_DIRECTION_END
    %Board.grow_vertical = Control.GROW_DIRECTION_END
    %Board.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    _on_viewport_size_changed()


func _enter_tree() -> void:
    get_viewport().size_changed.connect(_on_viewport_size_changed)


func _exit_tree() -> void:
    get_viewport().size_changed.disconnect(_on_viewport_size_changed)


## "Galicja · Linia 107 Objazdy" (SceneryInfo.title): the scenery's name, then what tells the
## scenario apart
func show_loading(display_name: String) -> void:
    var parts: PackedStringArray = display_name.split(SceneryInfo.TITLE_PART_SEPARATOR, false)
    %Board.show_title(parts[0] if parts else display_name, SceneryInfo.TITLE_PART_SEPARATOR.join(parts.slice(1)))
    _progress = 0.0
    _started_msec = Time.get_ticks_msec()
    _progressed_msec = _started_msec
    %Board.show_progress(0.0, SceneryContentNode.LoadStage.FILES, "")
    %Board.show_elapsed(0)
    %Board.show_stalled(false)
    %Board.show_cache_rebuilding(GameDataServer.cache_is_cleared_for_build() and not _cache_rebuilding_told)
    _cache_rebuilding_told = true
    visible = true
    %Clock.start()


func set_progress(progress: float, stage: SceneryContentNode.LoadStage, message: String) -> void:
    if progress > _progress:
        _progress = progress
        _progressed_msec = Time.get_ticks_msec()
    %Board.show_progress(progress, stage, message)


func set_files(count: int, filename: String) -> void:
    %Board.show_files(count, filename)


func _on_clock_timeout() -> void:
    var now: int = Time.get_ticks_msec()
    %Board.show_elapsed(floori((now - _started_msec) / MSEC_PER_SEC))
    %Board.show_stalled(now - _progressed_msec > STALL_SEC * MSEC_PER_SEC)


## The board laid out at REFERENCE_HEIGHT, scaled to the window
func _on_viewport_size_changed() -> void:
    var window_size: Vector2 = get_viewport_rect().size
    if window_size.y <= 0.0:
        return
    var factor: float = window_size.y / REFERENCE_HEIGHT
    %Board.position = Vector2.ZERO
    %Board.scale = Vector2(factor, factor)
    %Board.size = window_size / factor


func _on_visibility_changed() -> void:
    if not visible:
        %Clock.stop()
