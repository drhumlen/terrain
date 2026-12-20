class_name CameraController
extends Camera3D

signal mode_changed(mode_name: String, mode_id: int)

const MODE_PLAYER := 0
const MODE_ORBIT := 1
const MODE_FLY := 2

@export var terrain: TerrainGenerator
@export var player: PlayerController

var mode: int = MODE_PLAYER

# Third-person player camera parameters
@export var follow_distance: float = 8.2
@export var follow_min_distance: float = 3.2
@export var follow_max_distance: float = 20.0
@export var follow_yaw: float = 0.0
@export var follow_pitch: float = -0.26
@export var follow_height_offset: float = 1.65

# Orbit camera parameters
@export var orbit_target: Vector3 = Vector3(0.0, 14.0, 0.0)
@export var orbit_distance: float = 165.0
@export var orbit_pitch: float = -0.32
@export var orbit_yaw: float = 0.65
@export var orbit_auto_speed: float = 0.035

# Free-fly parameters
@export var fly_speed: float = 48.0
@export var sprint_multiplier: float = 3.0

@export var mouse_sensitivity: float = 0.004
@export var stick_look_speed: float = 2.35
@export var stick_deadzone: float = 0.16
@export var invert_y: bool = true
@export var base_fov: float = 58.0
@export var sprint_fov: float = 66.5

var _dragging: bool = false
var _fly_yaw: float = 0.0
var _fly_pitch: float = -0.25
var _smooth_target: Vector3 = Vector3.ZERO
var _prev_joy_mode: bool = false


func _ready() -> void:
	# Always update camera AFTER the player on every render frame (zero frame lag/judder!)
	process_priority = 10
	near = 0.15
	far = 2600.0
	fov = 58.0
	if player != null:
		follow_yaw = player.rotation.y
		_smooth_target = player.global_position + Vector3(0.0, follow_height_offset, 0.0)
		_snap_player_camera()
	else:
		_update_orbit_transform()


func get_mode_name() -> String:
	match mode:
		MODE_PLAYER:
			return "Player"
		MODE_ORBIT:
			return "Orbit"
		_:
			return "Free-Fly"


func cycle_mode() -> int:
	return set_mode((mode + 1) % 3)


func toggle_mode() -> bool:
	cycle_mode()
	return mode == MODE_ORBIT


func set_mode(new_mode: int) -> int:
	mode = new_mode
	if player != null:
		player.controls_enabled = (mode == MODE_PLAYER)

	if mode == MODE_FLY:
		_fly_yaw = rotation.y
		_fly_pitch = rotation.x
	elif mode == MODE_ORBIT:
		var flat_pos := Vector2(position.x - orbit_target.x, position.z - orbit_target.z)
		orbit_distance = clampf(position.distance_to(orbit_target), 16.0, 125.0)
		orbit_yaw = atan2(flat_pos.x, flat_pos.y)
		orbit_pitch = clampf(asin(clampf((orbit_target.y - position.y) / maxf(orbit_distance, 0.01), -0.95, 0.95)), -1.15, -0.05)
	elif mode == MODE_PLAYER and player != null:
		follow_yaw = player.rotation.y
		_smooth_target = player.global_position + Vector3(0.0, follow_height_offset, 0.0)

	emit_signal("mode_changed", get_mode_name(), mode)
	return mode


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if mode == MODE_PLAYER:
				follow_distance = clampf(follow_distance * 0.90, follow_min_distance, follow_max_distance)
			elif mode == MODE_ORBIT:
				orbit_distance = clampf(orbit_distance * 0.90, 30.0, 460.0)
			else:
				fly_speed = clampf(fly_speed * 1.15, 10.0, 220.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if mode == MODE_PLAYER:
				follow_distance = clampf(follow_distance * 1.10, follow_min_distance, follow_max_distance)
			elif mode == MODE_ORBIT:
				orbit_distance = clampf(orbit_distance * 1.10, 30.0, 460.0)
			else:
				fly_speed = clampf(fly_speed * 0.85, 10.0, 220.0)

	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		# Mouse always uses standard (non-inverted) vertical look; invert_y applies to controller only
		var y_dir := -1.0
		if mode == MODE_PLAYER:
			follow_yaw -= mm.relative.x * mouse_sensitivity
			follow_pitch = clampf(follow_pitch + mm.relative.y * mouse_sensitivity * y_dir, -1.05, 0.35)
		elif mode == MODE_ORBIT:
			orbit_yaw -= mm.relative.x * mouse_sensitivity
			orbit_pitch = clampf(orbit_pitch + mm.relative.y * mouse_sensitivity * y_dir, -1.25, -0.06)
		else:
			_fly_yaw -= mm.relative.x * mouse_sensitivity
			_fly_pitch = clampf(_fly_pitch + mm.relative.y * mouse_sensitivity * y_dir, -1.45, 1.45)

	elif event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_F or key.keycode == KEY_V:
			cycle_mode()


func _read_right_stick() -> Vector2:
	var joy_ids := Input.get_connected_joypads()
	if joy_ids.is_empty():
		return Vector2.ZERO
	var j := joy_ids[0]
	var rx := Input.get_joy_axis(j, JOY_AXIS_RIGHT_X)
	var ry := Input.get_joy_axis(j, JOY_AXIS_RIGHT_Y)
	var v := Vector2(rx, ry)
	if v.length() < stick_deadzone:
		return Vector2.ZERO
	var scaled := (v.length() - stick_deadzone) / (1.0 - stick_deadzone)
	return v.normalized() * clampf(scaled, 0.0, 1.0)


func _poll_joy_camera_controls(delta: float) -> void:
	var joy_ids := Input.get_connected_joypads()
	if joy_ids.is_empty():
		_prev_joy_mode = false
		return

	var j := joy_ids[0]
	var mode_now := Input.is_joy_button_pressed(j, JOY_BUTTON_Y)
	if mode_now and not _prev_joy_mode:
		cycle_mode()
	_prev_joy_mode = mode_now

	# D-pad Up/Down zooms smoothly in Player & Orbit modes
	var zoom_delta := 0.0
	if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_UP):
		zoom_delta -= 1.0
	if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_DOWN):
		zoom_delta += 1.0

	if zoom_delta != 0.0:
		if mode == MODE_PLAYER:
			follow_distance = clampf(follow_distance + zoom_delta * 10.0 * delta, follow_min_distance, follow_max_distance)
		elif mode == MODE_ORBIT:
			orbit_distance = clampf(orbit_distance + zoom_delta * 32.0 * delta, 14.0, 130.0)


func _process(delta: float) -> void:
	_poll_joy_camera_controls(delta)

	var rstick := _read_right_stick()
	var y_dir := 1.0 if invert_y else -1.0
	if rstick.length_squared() > 0.0:
		if mode == MODE_PLAYER:
			follow_yaw -= rstick.x * stick_look_speed * delta
			follow_pitch = clampf(follow_pitch + rstick.y * stick_look_speed * 0.72 * delta * y_dir, -1.05, 0.35)
		elif mode == MODE_ORBIT:
			orbit_yaw -= rstick.x * stick_look_speed * delta
			orbit_pitch = clampf(orbit_pitch + rstick.y * stick_look_speed * 0.65 * delta * y_dir, -1.25, -0.06)
		else:
			_fly_yaw -= rstick.x * stick_look_speed * delta
			_fly_pitch = clampf(_fly_pitch + rstick.y * stick_look_speed * 0.78 * delta * y_dir, -1.45, 1.45)

	# Dynamic FOV kick while sprinting, soaring, or swoop-diving on the paraglider!
	var target_fov := base_fov
	if mode == MODE_PLAYER and player != null:
		if player.is_sprinting:
			target_fov = sprint_fov
		elif player.is_gliding:
			var dive_t := clampf((player.glide_energy_speed - player.glide_speed) / maxf(player.glide_dive_max_speed - player.glide_speed, 1.0), 0.0, 1.0)
			target_fov = base_fov + 5.5 + dive_t * 8.5
	fov = lerpf(fov, target_fov, clampf(delta * 7.5, 0.0, 1.0))

	match mode:
		MODE_PLAYER:
			_update_player_camera(delta)
		MODE_ORBIT:
			if not _dragging and rstick.length_squared() == 0.0:
				orbit_yaw += orbit_auto_speed * delta
			_update_orbit_transform()
		MODE_FLY:
			_update_fly_transform(delta)


func snap_to_player() -> void:
	if player == null:
		return
	follow_yaw = player.rotation.y
	_smooth_target = player.global_position + Vector3(0.0, follow_height_offset, 0.0)
	_snap_player_camera()


func _snap_player_camera() -> void:
	if player == null:
		return
	var offset := Vector3(
		sin(follow_yaw) * cos(follow_pitch) * follow_distance,
		-sin(follow_pitch) * follow_distance,
		cos(follow_yaw) * cos(follow_pitch) * follow_distance
	)
	var desired_pos := _smooth_target + offset
	if terrain != null:
		var floor_y := maxf(terrain.get_height_at(desired_pos.x, desired_pos.z), terrain.water_level) + 1.0
		desired_pos.y = maxf(desired_pos.y, floor_y)
	global_position = desired_pos
	look_at(_smooth_target, Vector3.UP)


func _update_player_camera(delta: float) -> void:
	if player == null:
		return

	# Frame-rate independent exponential smoothing prevents chasing micro-stutter at high FPS
	var target_pos := player.global_position + Vector3(0.0, follow_height_offset, 0.0)
	_smooth_target = _smooth_target.lerp(target_pos, 1.0 - exp(-18.0 * delta))

	var offset := Vector3(
		sin(follow_yaw) * cos(follow_pitch) * follow_distance,
		-sin(follow_pitch) * follow_distance,
		cos(follow_yaw) * cos(follow_pitch) * follow_distance
	)
	var desired_pos := _smooth_target + offset

	if terrain != null:
		var ground_y := terrain.get_height_at(desired_pos.x, desired_pos.z)
		desired_pos.y = maxf(desired_pos.y, ground_y + 1.15)
		desired_pos.y = maxf(desired_pos.y, terrain.water_level + 0.9)

	global_position = global_position.lerp(desired_pos, 1.0 - exp(-22.0 * delta))
	look_at(_smooth_target, Vector3.UP)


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

	# Left stick also flies in Free-Fly mode
	var joy_ids := Input.get_connected_joypads()
	if not joy_ids.is_empty():
		var j := joy_ids[0]
		var jx := Input.get_joy_axis(j, JOY_AXIS_LEFT_X)
		var jy := Input.get_joy_axis(j, JOY_AXIS_LEFT_Y)
		var stick := Vector2(jx, jy)
		if stick.length() > stick_deadzone:
			move += basis.x * stick.x + basis.z * stick.y

	if move.length_squared() > 0.0:
		var speed := fly_speed * (sprint_multiplier if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		position += move.normalized() * speed * delta

	if terrain != null:
		var floor_y := maxf(terrain.get_height_at(position.x, position.z), terrain.water_level) + 1.4
		position.y = maxf(position.y, floor_y)
