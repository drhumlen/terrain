class_name CameraController
extends Camera3D

@export var terrain: TerrainGenerator
@export var orbit_mode: bool = true
@export var orbit_target: Vector3 = Vector3(0.0, 4.5, 0.0)
@export var orbit_distance: float = 52.0
@export var orbit_pitch: float = -0.30
@export var orbit_yaw: float = 0.65
@export var orbit_auto_speed: float = 0.045

@export var fly_speed: float = 22.0
@export var sprint_multiplier: float = 2.6
@export var mouse_sensitivity: float = 0.004

var _dragging: bool = false
var _fly_yaw: float = 0.0
var _fly_pitch: float = -0.25


func _ready() -> void:
	near = 0.15
	far = 600.0
	fov = 58.0
	_update_orbit_transform()


func toggle_mode() -> bool:
	orbit_mode = not orbit_mode
	if not orbit_mode:
		_fly_yaw = rotation.y
		_fly_pitch = rotation.x
	else:
		# Re-center smoothly around current look direction
		var flat_pos := Vector2(position.x - orbit_target.x, position.z - orbit_target.z)
		orbit_distance = clampf(position.distance_to(orbit_target), 16.0, 125.0)
		orbit_yaw = atan2(flat_pos.x, flat_pos.y)
		orbit_pitch = clampf(asin(clampf((orbit_target.y - position.y) / maxf(orbit_distance, 0.01), -0.95, 0.95)), -1.15, -0.05)
	return orbit_mode


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if orbit_mode:
				orbit_distance = clampf(orbit_distance * 0.90, 14.0, 130.0)
			else:
				fly_speed = clampf(fly_speed * 1.15, 5.0, 80.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if orbit_mode:
				orbit_distance = clampf(orbit_distance * 1.10, 14.0, 130.0)
			else:
				fly_speed = clampf(fly_speed * 0.85, 5.0, 80.0)

	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		if orbit_mode:
			orbit_yaw -= mm.relative.x * mouse_sensitivity
			orbit_pitch = clampf(orbit_pitch - mm.relative.y * mouse_sensitivity, -1.25, -0.06)
		else:
			_fly_yaw -= mm.relative.x * mouse_sensitivity
			_fly_pitch = clampf(_fly_pitch - mm.relative.y * mouse_sensitivity, -1.45, 1.45)

	elif event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_F:
			toggle_mode()


func _process(delta: float) -> void:
	if orbit_mode:
		if not _dragging:
			orbit_yaw += orbit_auto_speed * delta
		_update_orbit_transform()
	else:
		_update_fly_transform(delta)


func _update_orbit_transform() -> void:
	var horiz := cos(orbit_pitch) * orbit_distance
	var vert := -sin(orbit_pitch) * orbit_distance
	var desired_pos := orbit_target + Vector3(sin(orbit_yaw) * horiz, vert, cos(orbit_yaw) * horiz)

	if terrain != null:
		var ground_y := terrain.get_height_at(desired_pos.x, desired_pos.z)
		desired_pos.y = maxf(desired_pos.y, ground_y + 2.8)
		desired_pos.y = maxf(desired_pos.y, terrain.water_level + 1.8)

	position = desired_pos
	look_at(orbit_target, Vector3.UP)


func _update_fly_transform(delta: float) -> void:
	rotation = Vector3(_fly_pitch, _fly_yaw, 0.0)
	var move := Vector3.ZERO
	if Input.is_key_pressed(KEY_W):
		move -= basis.z
	if Input.is_key_pressed(KEY_S):
		move += basis.z
	if Input.is_key_pressed(KEY_A):
		move -= basis.x
	if Input.is_key_pressed(KEY_D):
		move += basis.x
	if Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_SPACE):
		move += Vector3.UP
	if Input.is_key_pressed(KEY_Q):
		move -= Vector3.UP

	if move.length_squared() > 0.0:
		var speed := fly_speed * (sprint_multiplier if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		position += move.normalized() * speed * delta

	if terrain != null:
		var floor_y := maxf(terrain.get_height_at(position.x, position.z), terrain.water_level) + 1.4
		position.y = maxf(position.y, floor_y)
