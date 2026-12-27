extends SceneTree
## Tests of the free camera and the mod's keys and settings, against a stand-in for the game's camera.
## Run with: node tools/check-features.js

const Camera := preload("res://defilade_zh/free_camera.gd")
const Keys := preload("res://defilade_zh/mod_keys.gd")
const Settings := preload("res://defilade_zh/mod_settings.gd")
const Modules := preload("res://defilade_zh/modules.gd")
const FRAME := 1.0 / 60.0
var _failed := 0


## What the mod uses of the game's Main node: Q and E turn a quarter at once.
class FakeGame extends Node3D:
	var _cam_yaw := 45.0
	var cam_pitch := 35.264
	var _cam_zoom := 40.0
	var _zoom_to := 40.0
	var following := false
	var eye := Camera3D.new()
	var _cam_pivot := Node3D.new()
	func _init() -> void:
		name = "Main"
		add_child(_cam_pivot)
		_cam_pivot.add_child(eye)
		eye.projection = Camera3D.PROJECTION_ORTHOGONAL
		eye.rotation_degrees.x = -40.0
		eye.position = eye.basis.z * 50.0
		zoom_to(40.0)
		var interface := Node.new()
		interface.name = "Command"
		add_child(interface)
	func zoom_to(size: float) -> void:
		_zoom_to = size
		_cam_zoom = size
		eye.size = size
	func camera_following() -> bool:
		return following
	func set_cam_pitch(degrees: float) -> void:
		cam_pitch = degrees
	func _apply_camera() -> void:
		_cam_pivot.rotation_degrees.y = _cam_yaw


var _game: FakeGame
var _camera: Node


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_quarters()
	_settings()
	await _normal_mode_is_the_games()
	await _free_mode_turns_smoothly()
	await _reset_and_back_to_normal()
	await _the_games_own_views_stay()
	await _turning_as_the_player_likes()
	await _zoom_towards_the_mouse()
	print("free camera: %s" % ("all passed" if _failed == 0 else "%d FAILED" % _failed))
	quit(1 if _failed else 0)


func _quarters() -> void:
	for pair in [[45.0, 45.0], [89.0, 45.0], [91.0, 135.0], [359.0, 315.0], [1.0, 45.0], [-50.0, 315.0]]:
		_equal("nearest quarter to %s" % pair[0], Camera.nearest_quarter(pair[0]), pair[1])


func _settings() -> void:
	_equal("usual key", Keys.code(Keys.UNIT_INFO), KEY_F2)
	Keys.assign(Keys.UNIT_INFO, KEY_F6)
	Settings._file = null
	_equal("chosen key survives a restart", Keys.code(Keys.UNIT_INFO), KEY_F6)
	_equal("old key no longer answers", Keys.pressed(_event(KEY_F2, true), Keys.UNIT_INFO, self), false)
	_equal("new key answers", Keys.pressed(_event(KEY_F6, true), Keys.UNIT_INFO, self), true)
	_hold(KEY_F7, true)
	_equal("a game command moved to another key", [Keys.any_held([KEY_F7, KEY_NONE]), Keys.any_held([KEY_Q, KEY_NONE])], [true, false])
	_hold(KEY_F7, false)
	Settings.put("teclas", Keys.UNIT_INFO, "rubbish")
	_equal("a damaged setting falls back to the usual one", Keys.code(Keys.UNIT_INFO), KEY_F2)


func _normal_mode_is_the_games() -> void:
	await _battle(false)
	_hold(KEY_Q, true)
	_game._cam_yaw = 135.0
	_play(0.5)
	_equal("normal mode keeps the quarter turn", _game._cam_yaw, 135.0)
	_hold(KEY_Q, false)


func _free_mode_turns_smoothly() -> void:
	await _battle(true)
	_hold(KEY_Q, true)
	_game._cam_yaw = 135.0
	_play(FRAME)
	_equal("no jump when the turn starts", _game._cam_yaw < 50.0, true)
	_play(1.0)
	_equal("keeps turning while held", _game._cam_yaw > 130.0, true)
	_hold(KEY_Q, false)
	_play(0.5)
	var rest := _game._cam_yaw
	_play(0.5)
	_equal("stops when released", _game._cam_yaw, rest)


func _reset_and_back_to_normal() -> void:
	await _battle(true)
	_game._cam_yaw = 200.0
	_play(FRAME)
	_camera._pitch = 70.0
	_play(FRAME)
	_equal("tilts", _game.cam_pitch, 70.0)
	_camera._input(_event(KEY_F5, true))
	_play(2.0)
	_equal("original view", [_game._cam_yaw, _game.cam_pitch], [45.0, 35.264])
	_game._cam_yaw = 200.0
	_play(FRAME)
	_camera._input(_event(KEY_END, true))
	_play(2.0)
	_equal("normal mode goes to the nearest quarter", _game._cam_yaw, 225.0)
	_equal("mode is remembered", Settings.value("camara", "libre", true), false)


func _the_games_own_views_stay() -> void:
	await _battle(true)
	_game._cam_yaw = 135.0
	_play(0.5)
	_equal("a quarter nobody asked for with Q or E stays", _game._cam_yaw, 135.0)
	_game._cam_yaw = 170.0
	_camera.free()
	_equal("module off gives back a normal view", _game._cam_yaw, 135.0)
	await _add_camera()
	_camera._input(_event(KEY_F5, true))
	_play(2.0)
	_equal("original view after switching the module off and on", _game._cam_yaw, 45.0)


func _battle(free: bool) -> void:
	if is_instance_valid(_camera):
		_camera.free()
	if is_instance_valid(_game):
		_game.free()
	Settings.put("camara", "libre", free)
	_game = FakeGame.new()
	root.add_child(_game)
	await _add_camera()


func _add_camera() -> void:
	_camera = Camera.new()
	root.add_child(_camera)
	_camera.set_process(false)
	await process_frame
	_play(FRAME)


func _play(seconds: float) -> void:
	for i in maxi(1, roundi(seconds / FRAME)):
		_camera._process(FRAME)


func _hold(key: Key, down: bool) -> void:
	Input.parse_input_event(_event(key, down))
	Input.flush_buffered_events()


func _event(key: Key, down: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	return event


func _equal(what: String, got: Variant, expected: Variant) -> void:
	if got != expected:
		_failed += 1
		print("FAILED %s: got %s, expected %s" % [what, got, expected])


func _turning_as_the_player_likes() -> void:
	var turned := {}
	for chosen in [[60, false], [240, false], [120, true], [77, false], [120, false]]:
		Settings.put("camara", "velocidad_giro", chosen[0])
		Settings.put("camara", "giro_invertido", chosen[1])
		await _battle(true)
		_hold(KEY_Q, true)
		_game._cam_yaw = 135.0
		_play(0.5)
		_hold(KEY_Q, false)
		turned[chosen] = wrapf(_game._cam_yaw - 45.0, -180.0, 180.0)
	_equal("slow turns less than fast", turned[[60, false]] < turned[[240, false]], true)
	_equal("inverted turns the other way", is_equal_approx(turned[[120, true]], -turned[[120, false]]), true)
	_equal("a speed that is not a choice falls back", is_equal_approx(turned[[77, false]], turned[[120, false]]), true)


func _zoom_towards_the_mouse() -> void:
	await _battle(false)
	_game.eye.make_current()
	_equal("wheel keeps the place under the mouse", _zoomed(true) < 0.001, true)
	_equal("other zooms stay in the middle", _zoomed(false) > 0.5, true)
	_game.following = true
	_equal("following a unit stays in the middle", _zoomed(true) > 0.5, true)
	_game.following = false
	Settings.put("camara", "zoom_al_raton", false)
	_equal("switched off stays in the middle", _zoomed(true) > 0.5, true)
	Settings.put("camara", "zoom_al_raton", true)
	_equal("switched on again", _zoomed(true) < 0.001, true)


## How far the place under the mouse goes when the game zooms, with the wheel or by other means.
func _zoomed(by_wheel: bool) -> float:
	_game.zoom_to(40.0)
	_play(FRAME)
	var before := _under_the_mouse()
	if by_wheel:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		_camera._input(wheel)
	for size in [35.0, 30.0, 25.0]:
		_game.zoom_to(size)
		_game._zoom_to = 25.0
		_play(FRAME)
	return before.distance_to(_under_the_mouse())


func _under_the_mouse() -> Vector3:
	var mouse := root.get_mouse_position()
	return Plane(Vector3.UP, 0.0).intersects_ray(_game.eye.project_ray_origin(mouse), _game.eye.project_ray_normal(mouse))
