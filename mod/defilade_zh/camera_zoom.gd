extends RefCounted
## Zoom towards the mouse. The game zooms on the middle of the screen; here the place under the pointer stays under it.
## Only for the wheel: zooming with the keyboard, or when the game moves the camera by itself, stays as it was.

const NEEDED := ["_cam_zoom", "_zoom_to", "_cam_pivot"]

var _game: Node = null
var _zoom := 0.0
var _goal := 0.0
var _wheel := false
var _aimed := false


## The game's node of the current battle, or null when there is none or it lacks what this needs.
func watch(game: Node) -> void:
	_game = game if game != null and NEEDED.all(func(field: String) -> bool: return game.get(field) != null) else null
	_forget()


func hear(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if event is InputEventMagnifyGesture or (button != null and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]):
		_wheel = true


## Moves the game's camera by what the last zoom step carried the place under the mouse away.
func step(active: bool) -> void:
	if not is_instance_valid(_game):
		return
	if not active:
		_forget()
		return
	var zoom: float = _game.get("_cam_zoom")
	var goal: float = _game.get("_zoom_to")
	if goal != _goal:
		_aimed = _wheel
	_wheel = false
	if _aimed and zoom != _zoom and not _following():
		_keep_place(_zoom - zoom)
	_zoom = zoom
	_goal = goal


func _forget() -> void:
	_wheel = false
	_aimed = false
	if is_instance_valid(_game):
		_zoom = _game.get("_cam_zoom")
		_goal = _game.get("_zoom_to")


func _keep_place(closer: float) -> void:
	var camera := _game.get_viewport().get_camera_3d()
	if camera == null or camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		return
	var pivot: Node3D = _game.get("_cam_pivot")
	var place: Variant = Plane(Vector3.UP, pivot.global_position.y).intersects_ray(
		camera.project_ray_origin(_mouse()), camera.project_ray_normal(_mouse()))
	if place == null:
		return
	# In a flat view the distance from the middle to the pointer grows exactly as the zoom does.
	pivot.global_position += (place - pivot.global_position) * (closer / camera.size)
	if _game.has_method("_clamp_pivot"):
		_game.call("_clamp_pivot")


func _mouse() -> Vector2:
	return _game.get_viewport().get_mouse_position()


## A camera that follows a unit keeps it in the middle.
func _following() -> bool:
	return _game.has_method("camera_following") and _game.call("camera_following")
