extends CanvasLayer
## Free camera. The normal mode leaves the game's camera alone. In the free one Q and E turn without jumps, and
## SHIFT with the middle button turns and tilts. In both the wheel zooms towards the mouse, if the player wants it.
## It only moves the view: the fog hides the same as always.

const _KEYS := preload("mod_keys.gd")
const _SETTINGS := preload("mod_settings.gd")
const _MODULES := preload("modules.gd")
const _ZOOM := preload("camera_zoom.gd")
const BATTLE := ^"Main/Command"
const NEEDED := ["_cam_yaw", "cam_pitch", "_cam_pivot"]
const START_VIEW := &"defilade_es_start_view"  # kept on the battle: the module can be switched off and on during it
const QUARTER := 90.0
const FIRST_QUARTER := 45.0
const LOWEST := 20.0
const HIGHEST := 80.0
const PUSH := 5.0  # how many times a second it could reach the turning speed
const DRAG_TURN := 0.3  # degrees per pixel
const DRAG_TILT := 0.2
const GLIDE := 12.0
const AFTER_THE_GAME := 100  # same frame, once the game has moved its camera: otherwise the view shakes
const ARRIVED := 0.05
const LONGEST_FRAME := 0.05
const NOTICE_SECONDS := 1.6
const HELP_SECONDS := 4.0
const NOTICE_FADE := 0.4

var _game: Node = null
var _battle: Node = null
var _free := false
var _yaw := 0.0
var _pitch := 0.0
var _start_yaw := 0.0
var _start_pitch := 0.0
var _turning := 0.0  # 1 left, -1 right
var _speed := 0.0
var _gliding := false
var _goal_yaw := 0.0
var _goal_pitch := 0.0
var _dragging := false
var _drag_from := Vector2.ZERO
var _drag_place := Vector3.ZERO
var _zoom := _ZOOM.new()
var _notice: Label
var _notice_left := 0.0


func _ready() -> void:
	name = "DefiladeEsFreeCamera"
	layer = 119
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = AFTER_THE_GAME
	_free = _SETTINGS.value(_MODULES.CAMERA, "libre", false)
	_build_notice()


func _input(event: InputEvent) -> void:
	if not _on_the_map():
		return
	_zoom.hear(event)
	if _KEYS.pressed(event, _KEYS.CAMERA_MODE, get_tree()):
		_set_free(not _free)
	elif _KEYS.pressed(event, _KEYS.CAMERA_RESET, get_tree()):
		_glide_to(_start_yaw, _start_pitch)
		_say("CÁMARA ORIGINAL")


func _process(delta: float) -> void:
	_fade_notice(delta)
	_find_battle()
	_zoom.step(_on_the_map() and _MODULES.setting(_MODULES.CAMERA, "zoom_al_raton"))
	if _on_the_map() and (_free or _gliding):
		_step(minf(delta, LONGEST_FRAME))
	elif is_instance_valid(_game):
		_stop()
		_yaw = _game.get("_cam_yaw")


## Turning the module off in the middle of a battle gives the game's camera back.
func _exit_tree() -> void:
	if _on_the_map() and _free:
		_yaw = nearest_quarter(_game.get("_cam_yaw"))
		_pitch = _start_pitch
		_show()


func _set_free(on: bool) -> void:
	_free = on
	_SETTINGS.put(_MODULES.CAMERA, "libre", on)
	if on:
		_stop()
		_yaw = _game.get("_cam_yaw")
		_pitch = _game.get("cam_pitch")
	else:
		_glide_to(nearest_quarter(_game.get("_cam_yaw")), _start_pitch)
	if on:
		_say("CÁMARA LIBRE\n%s: girar  ·  %s: girar e inclinar  ·  %s: vista original" % [_KEYS.camera_turn_keys(), _KEYS.CAMERA_DRAG, _KEYS.label(_KEYS.CAMERA_RESET)], HELP_SECONDS)
	else:
		_say("CÁMARA NORMAL")


func _step(delta: float) -> void:
	_follow_the_game()
	if _free:
		_drag()
		_turn(delta)
	if _gliding:
		_glide(delta)
	_show()


## The game turns a quarter only when Q or E really mean "turn", not while typing or placing something.
## That jump is undone here and starts the smooth turn; any other change of view is the game's and stays.
func _follow_the_game() -> void:
	var jump := wrapf(float(_game.get("_cam_yaw")) - _yaw, -180.0, 180.0)
	if absf(jump) < 0.01:
		return
	if _free and absf(absf(jump) - QUARTER) < 0.01 and _turn_key_held(signf(jump)):
		_turning = signf(jump)
		_gliding = false
	else:
		_stop()
		_yaw = _game.get("_cam_yaw")


func _turn(delta: float) -> void:
	if _turning != 0.0 and not _turn_key_held(_turning):
		_turning = 0.0
	var fastest: float = _MODULES.setting(_MODULES.CAMERA, "velocidad_giro")
	_speed = move_toward(_speed, _turning * _way() * fastest, fastest * PUSH * delta)
	_yaw += _speed * delta


## 1, or -1 when the player likes the view to turn the other way round.
func _way() -> float:
	return -1.0 if _MODULES.setting(_MODULES.CAMERA, "giro_invertido") else 1.0


func _turn_key_held(side: float) -> bool:
	return _KEYS.game_key_held(&"turn_left", KEY_Q) if side > 0.0 else _KEYS.game_key_held(&"turn_right", KEY_E)


func _drag() -> void:
	if not (Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) and Input.is_key_pressed(KEY_SHIFT)):
		_dragging = false
		return
	var pivot: Node3D = _game.get("_cam_pivot")
	var mouse := get_viewport().get_mouse_position()
	if _dragging:
		var moved := mouse - _drag_from
		_yaw -= moved.x * DRAG_TURN * _way()
		_pitch = clampf(_pitch + moved.y * DRAG_TILT, LOWEST, HIGHEST)
		pivot.position = _drag_place  # the game pans with the same button
	else:
		_dragging = true
		_gliding = false
		_drag_place = pivot.position
	_drag_from = mouse


func _glide_to(yaw: float, pitch: float) -> void:
	_stop()
	_yaw = _game.get("_cam_yaw")
	_pitch = _game.get("cam_pitch")
	_goal_yaw = yaw
	_goal_pitch = pitch
	_gliding = true


func _glide(delta: float) -> void:
	var share := 1.0 - exp(-GLIDE * delta)
	var yaw_left := wrapf(_goal_yaw - _yaw, -180.0, 180.0)
	_yaw += yaw_left * share
	_pitch = lerpf(_pitch, _goal_pitch, share)
	if absf(yaw_left) < ARRIVED and absf(_goal_pitch - _pitch) < ARRIVED:
		_yaw = _goal_yaw
		_pitch = _goal_pitch
		_gliding = false


func _show() -> void:
	_yaw = fposmod(_yaw, 360.0)
	if _game.get("cam_pitch") != _pitch:
		_game.call("set_cam_pitch", _pitch)
	if _game.get("_cam_yaw") != _yaw:
		_game.set("_cam_yaw", _yaw)
		_game.call("_apply_camera")


func _stop() -> void:
	_turning = 0.0
	_speed = 0.0
	_gliding = false
	_dragging = false


static func nearest_quarter(yaw: float) -> float:
	return fposmod(roundf((yaw - FIRST_QUARTER) / QUARTER) * QUARTER + FIRST_QUARTER, 360.0)


## Every battle starts from the game's own view, however the last one ended.
func _find_battle() -> void:
	var battle := get_tree().root.get_node_or_null(BATTLE)
	if battle == _battle and is_instance_valid(_battle):
		return
	_battle = battle
	_game = null
	_zoom.watch(null if battle == null else battle.get_parent())
	_stop()
	if battle == null or not _has_the_camera(battle.get_parent()):
		return
	_game = battle.get_parent()
	_yaw = _game.get("_cam_yaw")
	_pitch = _game.get("cam_pitch")
	if not _game.has_meta(START_VIEW):
		_game.set_meta(START_VIEW, [_yaw, _pitch])
	_start_yaw = _game.get_meta(START_VIEW)[0]
	_start_pitch = _game.get_meta(START_VIEW)[1]


func _has_the_camera(game: Node) -> bool:
	return NEEDED.all(func(field: String) -> bool: return game.get(field) != null) \
		and game.has_method("set_cam_pitch") and game.has_method("_apply_camera")


## Looking through a man or a scope is not the map's camera, and the front end has a battle of its own behind it.
func _on_the_map() -> bool:
	if not is_instance_valid(_game) or _game.has_node(^"TesterMenu"):
		return false
	for asked: String in ["unit_view_active", "scope_view_active"]:
		if _game.has_method(asked) and _game.call(asked):
			return false
	return true


func _build_notice() -> void:
	_notice = Label.new()
	_notice.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.offset_top = 128.0  # below the score and its tags
	_notice.add_theme_font_size_override(&"font_size", 15)
	_notice.add_theme_constant_override(&"outline_size", 6)
	_notice.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.7))
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.visible = false
	add_child(_notice)


func _say(text: String, seconds := NOTICE_SECONDS) -> void:
	_notice.text = text
	_notice.visible = true
	_notice_left = seconds


func _fade_notice(delta: float) -> void:
	if _notice_left > 0.0:
		_notice_left -= delta
		_notice.modulate.a = clampf(_notice_left / NOTICE_FADE, 0.0, 1.0)
		_notice.visible = _notice_left > 0.0
