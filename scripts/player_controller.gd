class_name PlayerController
extends CharacterBody3D

signal lantern_toggled(enabled: bool)

@export var terrain: TerrainGenerator
@export var walk_speed: float = 6.2
@export var sprint_speed: float = 12.8
@export var swim_speed: float = 4.6
@export var glide_speed: float = 12.2
@export var glide_sprint_speed: float = 16.8
@export var glide_fall_speed: float = 2.6
@export var jump_velocity: float = 9.4
@export var gravity: float = 22.0
@export var ground_accel: float = 14.0
@export var air_accel: float = 6.5
@export var glide_accel: float = 4.2
@export var turn_speed: float = 11.0
@export var stick_deadzone: float = 0.16

var controls_enabled: bool = true
var is_swimming: bool = false
var is_grounded: bool = true
var is_sprinting: bool = false
var is_gliding: bool = false
var lantern_enabled: bool = true

# Procedural animation rig parts
var _visual_root: Node3D
var _body_pivot: Node3D
var _head_pivot: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _sword_pivot: Node3D
var _slash_arc: MeshInstance3D
var _slash_mat: StandardMaterial3D
var _leg_l: Node3D
var _leg_r: Node3D
var _scarf_tail: MeshInstance3D
var _lantern_light: OmniLight3D
var _lantern_bulb_mat: StandardMaterial3D
var _glider_pivot: Node3D
var _glider_scale: float = 0.0

# Sword swing combo state
var _swing_timer: float = 0.0
var _swing_duration: float = 0.28
var _swing_combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _prev_joy_attack: bool = false
var _click_start_pos: Vector2 = Vector2.ZERO
var _click_tracking: bool = false

# Motion & feel timers
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _anim_phase: float = 0.0
var _idle_phase: float = 0.0
var _squash: float = 0.0
var _was_grounded: bool = true
var _prev_joy_jump: bool = false
var _prev_key_jump: bool = false
var _prev_joy_l3: bool = false
var _sprint_toggled: bool = false
var _prev_joy_lantern: bool = false
var _lantern_env_factor: float = 0.6


func _ready() -> void:
	_build_character_mesh()


func _build_character_mesh() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_body_pivot = Node3D.new()
	_body_pivot.position = Vector3(0.0, 0.92, 0.0)
	_visual_root.add_child(_body_pivot)

	# Stylized traveler materials
	var mat_tunic := StandardMaterial3D.new()
	mat_tunic.albedo_color = Color(0.18, 0.36, 0.42) # Deep teal traveler coat
	mat_tunic.roughness = 0.82

	var mat_pants := StandardMaterial3D.new()
	mat_pants.albedo_color = Color(0.16, 0.15, 0.16)
	mat_pants.roughness = 0.90

	var mat_boots := StandardMaterial3D.new()
	mat_boots.albedo_color = Color(0.28, 0.18, 0.12)
	mat_boots.roughness = 0.78

	var mat_skin := StandardMaterial3D.new()
	mat_skin.albedo_color = Color(0.90, 0.72, 0.58)
	mat_skin.roughness = 0.65

	var mat_hair := StandardMaterial3D.new()
	mat_hair.albedo_color = Color(0.22, 0.15, 0.11)
	mat_hair.roughness = 0.80

	var mat_scarf := StandardMaterial3D.new()
	mat_scarf.albedo_color = Color(0.86, 0.34, 0.22) # Warm terracotta scarf accent
	mat_scarf.roughness = 0.85

	var mat_pack := StandardMaterial3D.new()
	mat_pack.albedo_color = Color(0.46, 0.30, 0.17)
	mat_pack.roughness = 0.86

	# Torso
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.23
	torso_mesh.height = 0.74
	var torso := MeshInstance3D.new()
	torso.mesh = torso_mesh
	torso.material_override = mat_tunic
	torso.position = Vector3(0.0, 0.22, 0.0)
	_body_pivot.add_child(torso)

	# Backpack
	var pack_mesh := BoxMesh.new()
	pack_mesh.size = Vector3(0.32, 0.40, 0.20)
	var pack := MeshInstance3D.new()
	pack.mesh = pack_mesh
	pack.material_override = mat_pack
	pack.position = Vector3(0.0, 0.28, 0.24)
	_body_pivot.add_child(pack)

	# Bedroll on top of backpack
	var roll_mesh := CylinderMesh.new()
	roll_mesh.top_radius = 0.085
	roll_mesh.bottom_radius = 0.085
	roll_mesh.height = 0.36
	var roll := MeshInstance3D.new()
	roll.mesh = roll_mesh
	roll.material_override = mat_scarf
	roll.rotation = Vector3(0.0, 0.0, PI * 0.5)
	roll.position = Vector3(0.0, 0.51, 0.23)
	_body_pivot.add_child(roll)

	# Belt lantern (gives gorgeous warm glow during golden hour, blue hour & night!)
	_lantern_bulb_mat = StandardMaterial3D.new()
	_lantern_bulb_mat.albedo_color = Color(1.0, 0.88, 0.56)
	_lantern_bulb_mat.emission_enabled = true
	_lantern_bulb_mat.emission = Color(1.0, 0.76, 0.34)
	_lantern_bulb_mat.emission_energy_multiplier = 2.6

	var lantern_mesh := SphereMesh.new()
	lantern_mesh.radius = 0.075
	lantern_mesh.height = 0.15
	var lantern_bulb := MeshInstance3D.new()
	lantern_bulb.mesh = lantern_mesh
	lantern_bulb.material_override = _lantern_bulb_mat
	lantern_bulb.position = Vector3(0.24, 0.06, 0.15)
	_body_pivot.add_child(lantern_bulb)

	_lantern_light = OmniLight3D.new()
	_lantern_light.light_color = Color(1.0, 0.78, 0.42)
	_lantern_light.omni_range = 10.5
	_lantern_light.omni_attenuation = 1.65
	_lantern_light.light_energy = 1.2
	_lantern_light.shadow_enabled = false
	_lantern_light.position = Vector3(0.24, 0.10, 0.15)
	_body_pivot.add_child(_lantern_light)

	# Scarf collar + animated tail
	var scarf_ring_mesh := TorusMesh.new()
	scarf_ring_mesh.inner_radius = 0.12
	scarf_ring_mesh.outer_radius = 0.22
	var scarf_ring := MeshInstance3D.new()
	scarf_ring.mesh = scarf_ring_mesh
	scarf_ring.material_override = mat_scarf
	scarf_ring.position = Vector3(0.0, 0.55, 0.0)
	_body_pivot.add_child(scarf_ring)

	var tail_mesh := BoxMesh.new()
	tail_mesh.size = Vector3(0.11, 0.38, 0.03)
	_scarf_tail = MeshInstance3D.new()
	_scarf_tail.mesh = tail_mesh
	_scarf_tail.material_override = mat_scarf
	_scarf_tail.position = Vector3(0.09, 0.39, 0.21)
	_scarf_tail.rotation = Vector3(0.28, 0.0, 0.12)
	_body_pivot.add_child(_scarf_tail)

	# Head pivot
	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0.0, 0.62, 0.0)
	_body_pivot.add_child(_head_pivot)

	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.20
	head_mesh.height = 0.40
	var head := MeshInstance3D.new()
	head.mesh = head_mesh
	head.material_override = mat_skin
	head.position = Vector3(0.0, 0.18, 0.0)
	_head_pivot.add_child(head)

	# Stylized hair cap
	var hair_mesh := SphereMesh.new()
	hair_mesh.radius = 0.215
	hair_mesh.height = 0.28
	var hair := MeshInstance3D.new()
	hair.mesh = hair_mesh
	hair.material_override = mat_hair
	hair.position = Vector3(0.0, 0.26, 0.025)
	_head_pivot.add_child(hair)

	# Eyes (facing -Z forward)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.10, 0.10, 0.12)
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.024
	eye_mesh.height = 0.048
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.mesh = eye_mesh
		eye.material_override = eye_mat
		eye.position = Vector3(side * 0.068, 0.18, -0.175)
		_head_pivot.add_child(eye)

	# Arms
	_arm_l = _create_arm(Vector3(-0.28, 0.48, 0.0), mat_tunic, mat_skin)
	_arm_r = _create_arm(Vector3(0.28, 0.48, 0.0), mat_tunic, mat_skin)
	_body_pivot.add_child(_arm_l)
	_body_pivot.add_child(_arm_r)

	# Small traveler's sword attached to right hand
	_build_sword()
	_build_slash_arc()
	_build_paraglider()

	# Legs
	_leg_l = _create_leg(Vector3(-0.115, 0.0, 0.0), mat_pants, mat_boots)
	_leg_r = _create_leg(Vector3(0.115, 0.0, 0.0), mat_pants, mat_boots)
	_body_pivot.add_child(_leg_l)
	_body_pivot.add_child(_leg_r)


func _create_arm(pos: Vector3, sleeve_mat: Material, hand_mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos

	var arm_mesh := CapsuleMesh.new()
	arm_mesh.radius = 0.072
	arm_mesh.height = 0.46
	var arm := MeshInstance3D.new()
	arm.mesh = arm_mesh
	arm.material_override = sleeve_mat
	arm.position = Vector3(0.0, -0.22, 0.0)
	pivot.add_child(arm)

	var hand_mesh := SphereMesh.new()
	hand_mesh.radius = 0.065
	hand_mesh.height = 0.13
	var hand := MeshInstance3D.new()
	hand.mesh = hand_mesh
	hand.material_override = hand_mat
	hand.position = Vector3(0.0, -0.44, 0.0)
	pivot.add_child(hand)

	return pivot


func _create_leg(pos: Vector3, pants_mat: Material, boot_mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos

	var leg_mesh := CapsuleMesh.new()
	leg_mesh.radius = 0.088
	leg_mesh.height = 0.56
	var leg := MeshInstance3D.new()
	leg.mesh = leg_mesh
	leg.material_override = pants_mat
	leg.position = Vector3(0.0, -0.34, 0.0)
	pivot.add_child(leg)

	var boot_mesh := BoxMesh.new()
	boot_mesh.size = Vector3(0.15, 0.14, 0.25)
	var boot := MeshInstance3D.new()
	boot.mesh = boot_mesh
	boot.material_override = boot_mat
	boot.position = Vector3(0.0, -0.82, -0.04)
	pivot.add_child(boot)

	return pivot


func _build_sword() -> void:
	_sword_pivot = Node3D.new()
	_sword_pivot.name = "SwordPivot"
	_sword_pivot.position = Vector3(0.0, -0.44, -0.02)
	# Default carry pose angled forward-down cleanly
	_sword_pivot.rotation = Vector3(-0.65, 0.0, 0.0)
	_arm_r.add_child(_sword_pivot)

	var mat_blade := StandardMaterial3D.new()
	mat_blade.albedo_color = Color(0.84, 0.88, 0.94)
	mat_blade.metallic = 0.88
	mat_blade.roughness = 0.22

	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.82, 0.65, 0.28)
	mat_brass.metallic = 0.82
	mat_brass.roughness = 0.32

	var mat_grip := StandardMaterial3D.new()
	mat_grip.albedo_color = Color(0.28, 0.16, 0.10)
	mat_grip.roughness = 0.86

	# Grip
	var grip_mesh := CylinderMesh.new()
	grip_mesh.top_radius = 0.026
	grip_mesh.bottom_radius = 0.028
	grip_mesh.height = 0.20
	var grip := MeshInstance3D.new()
	grip.mesh = grip_mesh
	grip.material_override = mat_grip
	grip.position = Vector3(0.0, 0.0, 0.0)
	_sword_pivot.add_child(grip)

	# Pommel
	var pommel_mesh := SphereMesh.new()
	pommel_mesh.radius = 0.042
	pommel_mesh.height = 0.084
	var pommel := MeshInstance3D.new()
	pommel.mesh = pommel_mesh
	pommel.material_override = mat_brass
	pommel.position = Vector3(0.0, -0.11, 0.0)
	_sword_pivot.add_child(pommel)

	# Crossguard
	var guard_mesh := BoxMesh.new()
	guard_mesh.size = Vector3(0.24, 0.036, 0.06)
	var guard := MeshInstance3D.new()
	guard.mesh = guard_mesh
	guard.material_override = mat_brass
	guard.position = Vector3(0.0, 0.105, 0.0)
	_sword_pivot.add_child(guard)

	# Short tapered steel blade
	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(0.072, 0.78, 0.018)
	var blade := MeshInstance3D.new()
	blade.mesh = blade_mesh
	blade.material_override = mat_blade
	blade.position = Vector3(0.0, 0.51, 0.0)
	_sword_pivot.add_child(blade)

	# Blade tip
	var tip_mesh := PrismMesh.new()
	tip_mesh.size = Vector3(0.072, 0.18, 0.018)
	var tip := MeshInstance3D.new()
	tip.mesh = tip_mesh
	tip.material_override = mat_blade
	tip.position = Vector3(0.0, 0.99, 0.0)
	_sword_pivot.add_child(tip)


func _build_slash_arc() -> void:
	# Crescent ribbon arc that flashes briefly during each sword swing
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segments := 14
	var inner_r := 0.85
	var outer_r := 1.65
	var start_a := -1.15
	var end_a := 1.15

	for i in range(segments):
		var t0 := float(i) / float(segments)
		var t1 := float(i + 1) / float(segments)
		var a0 := lerpf(start_a, end_a, t0)
		var a1 := lerpf(start_a, end_a, t1)

		var taper0 := sin(t0 * PI)
		var taper1 := sin(t1 * PI)
		var r_in0 := lerpf(outer_r - 0.12, inner_r, taper0)
		var r_in1 := lerpf(outer_r - 0.12, inner_r, taper1)

		var p0 := Vector3(sin(a0) * r_in0, 0.0, -cos(a0) * r_in0)
		var p1 := Vector3(sin(a0) * outer_r, 0.0, -cos(a0) * outer_r)
		var p2 := Vector3(sin(a1) * r_in1, 0.0, -cos(a1) * r_in1)
		var p3 := Vector3(sin(a1) * outer_r, 0.0, -cos(a1) * outer_r)

		st.add_vertex(p0)
		st.add_vertex(p1)
		st.add_vertex(p2)
		st.add_vertex(p1)
		st.add_vertex(p3)
		st.add_vertex(p2)

	st.generate_normals()

	_slash_mat = StandardMaterial3D.new()
	_slash_mat.albedo_color = Color(1.0, 0.96, 0.84, 0.0)
	_slash_mat.emission_enabled = true
	_slash_mat.emission = Color(0.95, 0.88, 0.72)
	_slash_mat.emission_energy_multiplier = 2.8
	_slash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_slash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_slash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_slash_arc = MeshInstance3D.new()
	_slash_arc.name = "SlashArc"
	_slash_arc.mesh = st.commit()
	_slash_arc.material_override = _slash_mat
	_slash_arc.position = Vector3(0.0, 0.34, -0.15)
	_slash_arc.visible = false
	_body_pivot.add_child(_slash_arc)


func _build_paraglider() -> void:
	# Stylized Zelda-inspired wooden-framed woven paraglider canopy
	_glider_pivot = Node3D.new()
	_glider_pivot.name = "Paraglider"
	_glider_pivot.position = Vector3(0.0, 1.38, -0.05)
	_glider_pivot.scale = Vector3.ZERO
	_glider_pivot.visible = false
	_body_pivot.add_child(_glider_pivot)

	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.36, 0.22, 0.12)
	mat_wood.roughness = 0.85

	var mat_canvas_main := StandardMaterial3D.new()
	mat_canvas_main.albedo_color = Color(0.92, 0.86, 0.72) # Warm cream sailcloth
	mat_canvas_main.roughness = 0.82
	mat_canvas_main.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mat_canvas_accent := StandardMaterial3D.new()
	mat_canvas_accent.albedo_color = Color(0.84, 0.32, 0.20) # Terracotta stripe matching scarf
	mat_canvas_accent.roughness = 0.84
	mat_canvas_accent.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Center vertical handle strut
	var strut_mesh := CylinderMesh.new()
	strut_mesh.top_radius = 0.025
	strut_mesh.bottom_radius = 0.028
	strut_mesh.height = 0.72
	var strut := MeshInstance3D.new()
	strut.mesh = strut_mesh
	strut.material_override = mat_wood
	strut.position = Vector3(0.0, -0.22, 0.0)
	_glider_pivot.add_child(strut)

	# Handlebar the traveler grips
	var bar_mesh := CylinderMesh.new()
	bar_mesh.top_radius = 0.026
	bar_mesh.bottom_radius = 0.026
	bar_mesh.height = 0.84
	var bar := MeshInstance3D.new()
	bar.mesh = bar_mesh
	bar.material_override = mat_wood
	bar.rotation = Vector3(0.0, 0.0, PI * 0.5)
	bar.position = Vector3(0.0, -0.50, 0.0)
	_glider_pivot.add_child(bar)

	# Leading edge wooden spars
	for side: float in [-1.0, 1.0]:
		var spar_mesh := BoxMesh.new()
		spar_mesh.size = Vector3(1.65, 0.045, 0.055)
		var spar := MeshInstance3D.new()
		spar.mesh = spar_mesh
		spar.material_override = mat_wood
		spar.position = Vector3(side * 0.78, 0.10, -0.10)
		spar.rotation = Vector3(0.0, side * -0.22, side * -0.11)
		_glider_pivot.add_child(spar)

		# Diagonal support cables from handlebar to canopy wings
		var rope_mesh := CylinderMesh.new()
		rope_mesh.top_radius = 0.012
		rope_mesh.bottom_radius = 0.012
		rope_mesh.height = 1.15
		var rope := MeshInstance3D.new()
		rope.mesh = rope_mesh
		rope.material_override = mat_wood
		rope.position = Vector3(side * 0.56, -0.16, -0.02)
		rope.rotation = Vector3(0.0, 0.0, side * -0.68)
		_glider_pivot.add_child(rope)

	# Swept triangular-wing canopy sail
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip_front := Vector3(0.0, 0.18, -0.62)
	var center_back := Vector3(0.0, 0.12, 0.62)
	var wing_l_front := Vector3(-1.62, -0.08, -0.12)
	var wing_l_back := Vector3(-1.26, -0.12, 0.62)
	var wing_r_front := Vector3(1.62, -0.08, -0.12)
	var wing_r_back := Vector3(1.26, -0.12, 0.62)

	# Left wing quads
	st.add_vertex(tip_front); st.add_vertex(wing_l_front); st.add_vertex(center_back)
	st.add_vertex(wing_l_front); st.add_vertex(wing_l_back); st.add_vertex(center_back)
	# Right wing quads
	st.add_vertex(tip_front); st.add_vertex(center_back); st.add_vertex(wing_r_front)
	st.add_vertex(wing_r_front); st.add_vertex(center_back); st.add_vertex(wing_r_back)
	st.generate_normals()

	var sail := MeshInstance3D.new()
	sail.mesh = st.commit()
	sail.material_override = mat_canvas_main
	_glider_pivot.add_child(sail)

	# Decorative terracotta center spine stripe
	var stripe_mesh := BoxMesh.new()
	stripe_mesh.size = Vector3(0.32, 0.025, 1.18)
	var stripe := MeshInstance3D.new()
	stripe.mesh = stripe_mesh
	stripe.material_override = mat_canvas_accent
	stripe.position = Vector3(0.0, 0.165, 0.02)
	stripe.rotation = Vector3(-0.05, 0.0, 0.0)
	_glider_pivot.add_child(stripe)


func trigger_sword_swing() -> void:
	if not controls_enabled or _swing_timer > 0.07:
		return
	_swing_timer = _swing_duration
	_combo_reset_timer = 0.85
	_swing_combo_step = (_swing_combo_step + 1) % 3

	# Orient slash arc for alternating forehand / backhand / overhead cleave
	if _slash_arc != null:
		_slash_arc.visible = true
		match _swing_combo_step:
			0:
				_slash_arc.rotation = Vector3(0.08, 0.0, 0.22)
			1:
				_slash_arc.rotation = Vector3(-0.12, 0.0, -0.32)
			2:
				_slash_arc.rotation = Vector3(0.15, 0.0, 1.32)

	# Small crisp forward impulse on the ground
	if not is_swimming:
		var fwd := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
		velocity.x += fwd.x * 2.4
		velocity.z += fwd.z * 2.4


func spawn_on_scenic_bank() -> void:
	if terrain == null:
		return

	# Search along a scenic arc overlooking the lake toward the distant peaks
	var best_pos := Vector3(0.0, 6.0, 32.0)
	var best_score := -9999.0
	var water_y := terrain.water_level

	for i in range(64):
		var angle := (float(i) / 64.0) * TAU
		for dist: float in [80.0, 105.0, 130.0, 160.0]:
			var wx: float = sin(angle) * dist
			var wz: float = cos(angle) * dist
			var wy := terrain.get_height_at(wx, wz)
			var n := terrain.get_normal_at(wx, wz)
			if wy < water_y + 1.8 or wy > water_y + 22.0:
				continue
			if n.y < 0.85:
				continue
			# Prefer gentle grassy lakeside overlooks near +Z / +X side
			var score := n.y * 5.0 - absf((wy - water_y) - 6.0) * 0.4 + cos(angle - 0.55) * 1.4
			if score > best_score:
				best_score = score
				best_pos = Vector3(wx, wy, wz)

	global_position = best_pos
	velocity = Vector3.ZERO
	# Face gently toward the lake center
	var to_lake := Vector3(-best_pos.x, 0.0, -best_pos.z)
	if to_lake.length_squared() > 0.01:
		rotation.y = atan2(-to_lake.x, -to_lake.z)


func set_lantern_env_factor(factor: float) -> void:
	_lantern_env_factor = clampf(factor, 0.0, 1.0)
	_update_lantern_visuals()


func _update_lantern_visuals() -> void:
	if _lantern_light == null or _lantern_bulb_mat == null:
		return
	var active := 1.0 if lantern_enabled else 0.0
	var strength := active * (0.12 + _lantern_env_factor * 0.88)
	_lantern_light.light_energy = strength * 2.2
	_lantern_bulb_mat.emission_energy_multiplier = strength * 3.4


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_L:
			lantern_enabled = not lantern_enabled
			_update_lantern_visuals()
			emit_signal("lantern_toggled", lantern_enabled)
		elif kc == KEY_E or kc == KEY_J:
			trigger_sword_swing()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_click_tracking = true
				_click_start_pos = mb.position
			elif _click_tracking:
				_click_tracking = false
				if mb.position.distance_to(_click_start_pos) < 8.0:
					trigger_sword_swing()


func _read_move_input() -> Vector2:
	var input_vec := Vector2.ZERO
	if not controls_enabled:
		return input_vec

	# Keyboard (WASD + Arrows)
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_vec.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_vec.y += 1.0

	# Gamepad left stick
	var joy_ids := Input.get_connected_joypads()
	if not joy_ids.is_empty():
		var jx := Input.get_joy_axis(joy_ids[0], JOY_AXIS_LEFT_X)
		var jy := Input.get_joy_axis(joy_ids[0], JOY_AXIS_LEFT_Y)
		var stick := Vector2(jx, jy)
		if stick.length() > stick_deadzone:
			var scaled := (stick.length() - stick_deadzone) / (1.0 - stick_deadzone)
			input_vec += stick.normalized() * clampf(scaled, 0.0, 1.0)

	if input_vec.length() > 1.0:
		input_vec = input_vec.normalized()
	return input_vec


func _read_sprint_input() -> bool:
	if not controls_enabled:
		_sprint_toggled = false
		return false
	if Input.is_key_pressed(KEY_SHIFT):
		return true
	var joy_ids := Input.get_connected_joypads()
	if not joy_ids.is_empty():
		var j := joy_ids[0]
		var l3_now := Input.is_joy_button_pressed(j, JOY_BUTTON_LEFT_STICK)
		if l3_now and not _prev_joy_l3:
			_sprint_toggled = not _sprint_toggled
		_prev_joy_l3 = l3_now
		if Input.is_joy_button_pressed(j, JOY_BUTTON_LEFT_SHOULDER):
			return true
		if Input.is_joy_button_pressed(j, JOY_BUTTON_RIGHT_SHOULDER):
			return true
		if Input.get_joy_axis(j, JOY_AXIS_TRIGGER_LEFT) > 0.35:
			return true
		if _sprint_toggled:
			return true
	else:
		_prev_joy_l3 = false
	return false


func _poll_jump_and_buttons() -> void:
	# Edge-triggered keyboard Space so tapping twice in mid-air triggers double jump
	var key_jump_now := controls_enabled and Input.is_key_pressed(KEY_SPACE)
	if key_jump_now and not _prev_key_jump:
		_jump_buffer_timer = 0.15
	_prev_key_jump = key_jump_now

	var joy_ids := Input.get_connected_joypads()
	if joy_ids.is_empty():
		_prev_joy_jump = false
		_prev_joy_lantern = false
		return

	var j := joy_ids[0]
	var jump_now := Input.is_joy_button_pressed(j, JOY_BUTTON_A)
	if controls_enabled and jump_now and not _prev_joy_jump:
		_jump_buffer_timer = 0.15
	_prev_joy_jump = jump_now

	var lantern_now := Input.is_joy_button_pressed(j, JOY_BUTTON_X)
	if lantern_now and not _prev_joy_lantern:
		lantern_enabled = not lantern_enabled
		_update_lantern_visuals()
		emit_signal("lantern_toggled", lantern_enabled)
	_prev_joy_lantern = lantern_now

	var attack_now := Input.is_joy_button_pressed(j, JOY_BUTTON_B) or Input.get_joy_axis(j, JOY_AXIS_TRIGGER_RIGHT) > 0.35
	if controls_enabled and attack_now and not _prev_joy_attack:
		trigger_sword_swing()
	_prev_joy_attack = attack_now


func trigger_jump_input() -> void:
	if controls_enabled:
		_jump_buffer_timer = 0.14


func _physics_process(delta: float) -> void:
	if terrain == null:
		return

	_poll_jump_and_buttons()

	_coyote_timer = maxf(_coyote_timer - delta, 0.0)
	_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)

	# Determine camera-relative movement direction
	var cam := get_viewport().get_camera_3d()
	var cam_fwd := Vector3.FORWARD
	var cam_right := Vector3.RIGHT
	if cam != null:
		cam_fwd = Vector3(-cam.global_basis.z.x, 0.0, -cam.global_basis.z.z).normalized()
		cam_right = Vector3(cam.global_basis.x.x, 0.0, cam.global_basis.x.z).normalized()
		if cam_fwd.length_squared() < 0.01:
			cam_fwd = Vector3.FORWARD

	var move_in := _read_move_input()
	var desired_dir := (cam_right * move_in.x - cam_fwd * move_in.y)
	if desired_dir.length() > 1.0:
		desired_dir = desired_dir.normalized()

	var ground_y := terrain.get_height_at(global_position.x, global_position.z)
	var water_y := terrain.water_level
	var water_depth := water_y - ground_y
	is_swimming = water_depth > 1.15 and global_position.y <= water_y - 0.55

	var sprinting := _read_sprint_input()
	var target_speed := swim_speed if is_swimming else (
		(glide_sprint_speed if sprinting else glide_speed) if is_gliding else (
			sprint_speed if sprinting else walk_speed
		)
	)
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var accel := ground_accel if (is_grounded or is_swimming) else (glide_accel if is_gliding else air_accel)

	horiz_vel = horiz_vel.lerp(desired_dir * target_speed, clampf(accel * delta, 0.0, 1.0))
	velocity.x = horiz_vel.x
	velocity.z = horiz_vel.z

	# Rotate character smoothly toward movement direction
	var horiz_speed := horiz_vel.length()
	is_sprinting = sprinting and horiz_speed > walk_speed + 0.8 and not is_swimming
	if sprinting and desired_dir.length_squared() < 0.01:
		_sprint_toggled = false

	if desired_dir.length() > 0.05:
		var target_yaw := atan2(-desired_dir.x, -desired_dir.z)
		var eff_turn := turn_speed * (0.62 if is_gliding else 1.0)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(eff_turn * delta, 0.0, 1.0))

	# Vertical physics: swimming buoyancy vs normal jump + Zelda-style paraglider!
	if is_swimming:
		var swim_surface_y := water_y - 0.85
		velocity.y = lerpf(velocity.y, (swim_surface_y - global_position.y) * 5.0, clampf(delta * 6.0, 0.0, 1.0))
		is_grounded = false
		is_gliding = false
		_coyote_timer = 0.08
		if _jump_buffer_timer > 0.0:
			velocity.y = jump_velocity * 0.72
			_jump_buffer_timer = 0.0
	else:
		if is_grounded:
			_coyote_timer = 0.14
			is_gliding = false

		if _jump_buffer_timer > 0.0:
			if _coyote_timer > 0.0:
				# Normal ground jump (with coyote time)
				velocity.y = jump_velocity
				is_grounded = false
				is_gliding = false
				_coyote_timer = 0.0
				_jump_buffer_timer = 0.0
				_squash = 0.24
			else:
				# Second press in mid-air toggles Zelda-style paraglider until landing!
				is_gliding = not is_gliding
				_jump_buffer_timer = 0.0
				if is_gliding:
					# Soft upward air-catch cushion when deploying canopy
					velocity.y = maxf(velocity.y, -glide_fall_speed * 0.65)
					_squash = 0.14

		if is_gliding:
			# Gentle slow-fall gliding descent
			if velocity.y < -glide_fall_speed:
				velocity.y = lerpf(velocity.y, -glide_fall_speed, clampf(delta * 12.0, 0.0, 1.0))
			else:
				velocity.y -= gravity * 0.28 * delta
		else:
			velocity.y -= gravity * delta

	global_position += velocity * delta

	# Keep character within walkable terrain bounds
	var max_bound := terrain.terrain_size * 0.45
	global_position.x = clampf(global_position.x, -max_bound, max_bound)
	global_position.z = clampf(global_position.z, -max_bound, max_bound)

	# Ground resolution (exact smooth heightmap sampling — zero triangle snagging!)
	var new_ground_y := terrain.get_height_at(global_position.x, global_position.z)
	if global_position.y <= new_ground_y:
		if not _was_grounded and velocity.y < -4.0:
			_squash = -0.24
		global_position.y = new_ground_y
		velocity.y = 0.0
		is_grounded = true
		is_gliding = false
	elif is_grounded and (global_position.y - new_ground_y) < 0.35 and velocity.y <= 0.0:
		# Stick smoothly when running downhill
		global_position.y = new_ground_y
		velocity.y = 0.0
		is_grounded = true
		is_gliding = false
	else:
		is_grounded = false

	_was_grounded = is_grounded
	_animate_rig(delta, horiz_speed, is_sprinting)


func _animate_rig(delta: float, horiz_speed: float, sprinting: bool) -> void:
	_idle_phase += delta * 2.1
	_squash = lerpf(_squash, 0.0, clampf(delta * 10.0, 0.0, 1.0))

	# Squash & stretch on takeoff / landing
	var sy := 1.0 + _squash
	var sxz := 1.0 / sqrt(maxf(sy, 0.5))
	_visual_root.scale = Vector3(sxz, sy, sxz)
	_visual_root.rotation.x = lerpf(_visual_root.rotation.x, 0.0, clampf(delta * 14.0, 0.0, 1.0))

	# Smoothly pop paraglider canopy open / shut
	var target_glider := 1.0 if is_gliding else 0.0
	_glider_scale = lerpf(_glider_scale, target_glider, clampf(delta * 14.0, 0.0, 1.0))
	if _glider_pivot != null:
		_glider_pivot.visible = _glider_scale > 0.02
		_glider_pivot.scale = Vector3(_glider_scale, _glider_scale, _glider_scale)
		_glider_pivot.rotation.z = sin(_idle_phase * 1.4) * 0.045 * _glider_scale

	var speed_ratio := clampf(horiz_speed / sprint_speed, 0.0, 1.0)

	if is_swimming:
		_anim_phase += delta * (4.5 + speed_ratio * 4.5)
		var stroke := sin(_anim_phase)
		_body_pivot.position.y = 0.85 + sin(_anim_phase * 0.5) * 0.06
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.45, delta * 8.0)
		_arm_l.rotation.x = stroke * 1.15 - 0.5
		_arm_r.rotation.x = -stroke * 1.15 - 0.5
		_leg_l.rotation.x = -stroke * 0.55
		_leg_r.rotation.x = stroke * 0.55
	elif is_gliding:
		# Zelda-style soaring hang pose holding the glider overhead!
		var sway := sin(_idle_phase * 1.8) * 0.06
		_body_pivot.position.y = 0.96 + sin(_idle_phase * 1.3) * 0.04
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.24 - speed_ratio * 0.14, delta * 8.0)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.55, delta * 12.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.55, delta * 12.0)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.24 + sway, delta * 8.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.34 - sway, delta * 8.0)
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, 0.18, delta * 8.0)
	elif not is_grounded:
		# Dynamic jump / fall pose
		var up_tilt := clampf(velocity.y * 0.06, -0.45, 0.45)
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.14 - up_tilt * 0.25, delta * 8.0)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -0.85 + up_tilt * 0.6, delta * 10.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -0.65 + up_tilt * 0.6, delta * 10.0)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.48, delta * 9.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -0.32, delta * 9.0)
	elif horiz_speed > 0.35:
		var stride_rate := lerpf(6.5, 13.0, speed_ratio)
		_anim_phase += delta * stride_rate
		var swing := sin(_anim_phase)
		var amp := lerpf(0.28, 0.92, speed_ratio)

		_body_pivot.position.y = 0.92 + absf(sin(_anim_phase)) * (0.045 + speed_ratio * 0.065)
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.06 - (0.14 if sprinting else 0.04) * speed_ratio, delta * 10.0)
		_arm_l.rotation.x = -swing * amp
		_arm_r.rotation.x = swing * amp
		_leg_l.rotation.x = swing * amp * 1.05
		_leg_r.rotation.x = -swing * amp * 1.05
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, 0.06, delta * 8.0)
	else:
		# Soft idle breathing
		_body_pivot.position.y = 0.92 + sin(_idle_phase) * 0.022
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, 0.0, delta * 8.0)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, sin(_idle_phase * 0.8) * 0.04, delta * 6.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -sin(_idle_phase * 0.8) * 0.04, delta * 6.0)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, delta * 8.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, delta * 8.0)
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, sin(_idle_phase * 0.6) * 0.025, delta * 6.0)

	# Scarf gently flutters in the wind + movement speed
	if _scarf_tail != null:
		var wind := sin(_idle_phase * 2.2) * 0.14
		_scarf_tail.rotation.x = 0.25 + speed_ratio * 0.92 + wind
		_scarf_tail.rotation.z = 0.10 + cos(_idle_phase * 1.8) * (0.08 + speed_ratio * 0.15)

	# Sword swing combo override animation + fading slash crescent
	if _combo_reset_timer > 0.0:
		_combo_reset_timer = maxf(_combo_reset_timer - delta, 0.0)
		if _combo_reset_timer <= 0.0:
			_swing_combo_step = 0

	if _swing_timer > 0.0:
		_swing_timer = maxf(_swing_timer - delta, 0.0)
		var p := 1.0 - (_swing_timer / _swing_duration)
		var eased := 1.0 - pow(1.0 - p, 2.4)

		match _swing_combo_step:
			0:
				# Forehand horizontal sweep
				_arm_r.rotation = Vector3(-1.35, lerpf(-1.25, 1.35, eased), 0.15)
				_body_pivot.rotation.y = lerpf(-0.35, 0.42, eased)
				_sword_pivot.rotation = Vector3(-1.35, 0.0, 0.0)
			1:
				# Backhand return sweep
				_arm_r.rotation = Vector3(-1.28, lerpf(1.35, -1.35, eased), -0.18)
				_body_pivot.rotation.y = lerpf(0.42, -0.38, eased)
				_sword_pivot.rotation = Vector3(-1.35, 0.0, 0.0)
			2:
				# Crisp overhead diagonal cleave
				_arm_r.rotation = Vector3(lerpf(-2.65, -0.45, eased), 0.18, 0.10)
				_body_pivot.rotation.x = lerpf(0.18, -0.26, eased)
				_sword_pivot.rotation = Vector3(-1.25, 0.0, 0.0)

		if _slash_arc != null and _slash_mat != null:
			var arc_alpha := sin(p * PI) * 0.78
			_slash_mat.albedo_color = Color(1.0, 0.96, 0.84, arc_alpha)
			_slash_arc.scale = Vector3.ONE * lerpf(0.88, 1.15, p)
	else:
		_arm_r.rotation.y = lerpf(_arm_r.rotation.y, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		_body_pivot.rotation.y = lerpf(_body_pivot.rotation.y, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		if _sword_pivot != null:
			_sword_pivot.rotation = _sword_pivot.rotation.lerp(Vector3(-0.65, 0.0, 0.0), clampf(delta * 10.0, 0.0, 1.0))
		if _slash_arc != null:
			_slash_arc.visible = false
