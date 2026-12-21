class_name PlayerController
extends CharacterBody3D

signal lantern_toggled(enabled: bool)
signal sword_swung()
signal glider_opened()

@export var terrain: TerrainGenerator
@export var walk_speed: float = 6.2
@export var sprint_speed: float = 12.8
@export var swim_speed: float = 4.6
@export var glide_speed: float = 12.2
@export var glide_trim_fast_speed: float = 16.8
@export var glide_stall_speed: float = 6.6
@export var glide_dive_max_speed: float = 30.0
@export var glide_fall_speed: float = 2.6
@export var glide_dive_fall_speed: float = 9.8
@export var glide_stall_sink_speed: float = 9.6
@export var glide_turn_rate: float = 1.95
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
var is_sliding: bool = false
var is_gliding: bool = false
var is_diving: bool = false
var is_flaring: bool = false
var is_stalling: bool = false
var _slide_on_snow: bool = false
var glide_energy_speed: float = 12.2
var _glide_bank: float = 0.0
var _glide_pitch: float = 0.0
var _stall_timer: float = 0.0
var lantern_enabled: bool = true
var external_wind: Vector3 = Vector3.ZERO
var external_turbulence: float = 0.0
var boundary_gale_strength: float = 0.0

# Procedural animation rig parts
var _visual_root: Node3D
var _body_pivot: Node3D
var _head_pivot: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _sword_pivot: Node3D
var _slash_arc: MeshInstance3D
var _slash_mat: StandardMaterial3D
var _leg_l: Node3D
var _leg_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _scarf_tail: MeshInstance3D
var _scarf_tail_tip: MeshInstance3D
var _scarf_tail_2: MeshInstance3D
var _scarf_tail_2_tip: MeshInstance3D
var _cape_pivot: Node3D
var _lantern_pivot: Node3D
var _lantern_light: OmniLight3D
var _lantern_bulb_mat: StandardMaterial3D
var _eyelid_l: MeshInstance3D
var _eyelid_r: MeshInstance3D
var _blink_timer: float = 3.2
var _blink_amount: float = 0.0
var _prev_yaw: float = 0.0
var _turn_lean: float = 0.0
var _glider_pivot: Node3D
var _glider_ribbon_l: MeshInstance3D
var _glider_ribbon_r: MeshInstance3D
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
	# Always update player movement BEFORE the camera on every render frame
	# so gliding/sprinting stays 100% butter-smooth at any monitor refresh rate!
	process_priority = -10
	_build_character_mesh()


func _build_character_mesh() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_body_pivot = Node3D.new()
	_body_pivot.position = Vector3(0.0, 0.92, 0.0)
	_visual_root.add_child(_body_pivot)

	# Stylized high-craft traveler materials with generated seamless PBR cloth & leather textures
	var cloth_tex := TextureGenerator.get_cloth_textures()
	var leather_tex := TextureGenerator.get_leather_textures()

	var mat_tunic := StandardMaterial3D.new()
	mat_tunic.albedo_color = Color(0.14, 0.34, 0.42) # Deep sea-teal adventurer coat
	mat_tunic.albedo_texture = cloth_tex["albedo"]
	mat_tunic.normal_enabled = true
	mat_tunic.normal_texture = cloth_tex["normal"]
	mat_tunic.normal_scale = 0.75
	mat_tunic.uv1_triplanar = true
	mat_tunic.uv1_scale = Vector3(2.4, 2.4, 2.4)
	mat_tunic.roughness = 0.82

	var mat_tunic_dark := StandardMaterial3D.new()
	mat_tunic_dark.albedo_color = Color(0.09, 0.22, 0.28)
	mat_tunic_dark.albedo_texture = cloth_tex["albedo"]
	mat_tunic_dark.normal_enabled = true
	mat_tunic_dark.normal_texture = cloth_tex["normal"]
	mat_tunic_dark.uv1_triplanar = true
	mat_tunic_dark.uv1_scale = Vector3(2.4, 2.4, 2.4)
	mat_tunic_dark.roughness = 0.84

	var mat_cream := StandardMaterial3D.new()
	mat_cream.albedo_color = Color(0.88, 0.84, 0.74) # Linen undertunic & trim
	mat_cream.albedo_texture = cloth_tex["albedo"]
	mat_cream.uv1_triplanar = true
	mat_cream.uv1_scale = Vector3(2.8, 2.8, 2.8)
	mat_cream.roughness = 0.86

	var mat_pants := StandardMaterial3D.new()
	mat_pants.albedo_color = Color(0.18, 0.16, 0.18)
	mat_pants.albedo_texture = cloth_tex["albedo"]
	mat_pants.normal_enabled = true
	mat_pants.normal_texture = cloth_tex["normal"]
	mat_pants.uv1_triplanar = true
	mat_pants.uv1_scale = Vector3(2.2, 2.2, 2.2)
	mat_pants.roughness = 0.90

	var mat_leather := StandardMaterial3D.new()
	mat_leather.albedo_color = Color(0.36, 0.23, 0.14)
	mat_leather.albedo_texture = leather_tex["albedo"]
	mat_leather.normal_enabled = true
	mat_leather.normal_texture = leather_tex["normal"]
	mat_leather.normal_scale = 0.95
	mat_leather.uv1_triplanar = true
	mat_leather.uv1_scale = Vector3(3.0, 3.0, 3.0)
	mat_leather.roughness = 0.68

	var mat_leather_dark := StandardMaterial3D.new()
	mat_leather_dark.albedo_color = Color(0.22, 0.14, 0.09)
	mat_leather_dark.albedo_texture = leather_tex["albedo"]
	mat_leather_dark.normal_enabled = true
	mat_leather_dark.normal_texture = leather_tex["normal"]
	mat_leather_dark.uv1_triplanar = true
	mat_leather_dark.uv1_scale = Vector3(3.0, 3.0, 3.0)
	mat_leather_dark.roughness = 0.74

	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.86, 0.68, 0.28)
	mat_brass.metallic = 0.86
	mat_brass.roughness = 0.28

	var mat_skin := StandardMaterial3D.new()
	mat_skin.albedo_color = Color(0.92, 0.74, 0.60)
	mat_skin.roughness = 0.60

	var mat_cheek := StandardMaterial3D.new()
	mat_cheek.albedo_color = Color(0.90, 0.56, 0.50)
	mat_cheek.roughness = 0.75

	var mat_hair := StandardMaterial3D.new()
	mat_hair.albedo_color = Color(0.24, 0.16, 0.11) # Warm chestnut hair
	mat_hair.roughness = 0.74

	var mat_hair_light := StandardMaterial3D.new()
	mat_hair_light.albedo_color = Color(0.34, 0.22, 0.14)
	mat_hair_light.roughness = 0.72

	var mat_scarf := StandardMaterial3D.new()
	mat_scarf.albedo_color = Color(0.84, 0.29, 0.19) # Warm terracotta red scarf & capelet
	mat_scarf.albedo_texture = cloth_tex["albedo"]
	mat_scarf.normal_enabled = true
	mat_scarf.normal_texture = cloth_tex["normal"]
	mat_scarf.normal_scale = 0.8
	mat_scarf.uv1_triplanar = true
	mat_scarf.uv1_scale = Vector3(2.8, 2.8, 2.8)
	mat_scarf.roughness = 0.84
	mat_scarf.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mat_pack := StandardMaterial3D.new()
	mat_pack.albedo_color = Color(0.48, 0.36, 0.22)
	mat_pack.albedo_texture = leather_tex["albedo"]
	mat_pack.normal_enabled = true
	mat_pack.normal_texture = leather_tex["normal"]
	mat_pack.uv1_triplanar = true
	mat_pack.uv1_scale = Vector3(2.6, 2.6, 2.6)
	mat_pack.roughness = 0.86

	var mat_rope := StandardMaterial3D.new()
	mat_rope.albedo_color = Color(0.72, 0.62, 0.44)
	mat_rope.roughness = 0.92

	# --- TORSO & LAYERED TUNIC ---
	var chest_mesh := CapsuleMesh.new()
	chest_mesh.radius = 0.21
	chest_mesh.height = 0.60
	var chest := MeshInstance3D.new()
	chest.mesh = chest_mesh
	chest.material_override = mat_tunic
	chest.position = Vector3(0.0, 0.29, 0.0)
	chest.scale = Vector3(1.12, 1.0, 0.86)
	_body_pivot.add_child(chest)

	# Cream linen V-collar peek
	var collar_mesh := CylinderMesh.new()
	collar_mesh.top_radius = 0.13
	collar_mesh.bottom_radius = 0.15
	collar_mesh.height = 0.14
	var collar := MeshInstance3D.new()
	collar.mesh = collar_mesh
	collar.material_override = mat_cream
	collar.position = Vector3(0.0, 0.56, 0.0)
	_body_pivot.add_child(collar)

	# Flared lower coat skirt / tunic hem around hips
	var skirt_mesh := CylinderMesh.new()
	skirt_mesh.top_radius = 0.21
	skirt_mesh.bottom_radius = 0.30
	skirt_mesh.height = 0.38
	var skirt := MeshInstance3D.new()
	skirt.mesh = skirt_mesh
	skirt.material_override = mat_tunic
	skirt.position = Vector3(0.0, -0.02, 0.0)
	skirt.scale = Vector3(1.06, 1.0, 0.92)
	_body_pivot.add_child(skirt)

	# Gold embroidered bottom coat hem ring
	var hem_mesh := TorusMesh.new()
	hem_mesh.inner_radius = 0.27
	hem_mesh.outer_radius = 0.305
	var hem := MeshInstance3D.new()
	hem.mesh = hem_mesh
	hem.material_override = mat_brass
	hem.position = Vector3(0.0, -0.19, 0.0)
	hem.scale = Vector3(1.05, 0.45, 0.91)
	_body_pivot.add_child(hem)

	# Wide leather belt + gleaming brass buckle
	var belt_mesh := CylinderMesh.new()
	belt_mesh.top_radius = 0.228
	belt_mesh.bottom_radius = 0.232
	belt_mesh.height = 0.10
	var belt := MeshInstance3D.new()
	belt.mesh = belt_mesh
	belt.material_override = mat_leather_dark
	belt.position = Vector3(0.0, 0.09, 0.0)
	belt.scale = Vector3(1.08, 1.0, 0.89)
	_body_pivot.add_child(belt)

	var buckle_mesh := BoxMesh.new()
	buckle_mesh.size = Vector3(0.11, 0.09, 0.04)
	var buckle := MeshInstance3D.new()
	buckle.mesh = buckle_mesh
	buckle.material_override = mat_brass
	buckle.position = Vector3(0.0, 0.09, -0.205)
	_body_pivot.add_child(buckle)

	# Small leather belt pouch on left hip
	var pouch_mesh := BoxMesh.new()
	pouch_mesh.size = Vector3(0.11, 0.14, 0.09)
	var pouch := MeshInstance3D.new()
	pouch.mesh = pouch_mesh
	pouch.material_override = mat_leather
	pouch.position = Vector3(-0.24, 0.05, -0.02)
	pouch.rotation = Vector3(0.0, 0.0, -0.12)
	_body_pivot.add_child(pouch)

	# Diagonal leather baldric chest strap + brass clasp
	var strap_mesh := BoxMesh.new()
	strap_mesh.size = Vector3(0.075, 0.62, 0.40)
	var strap := MeshInstance3D.new()
	strap.mesh = strap_mesh
	strap.material_override = mat_leather
	strap.position = Vector3(0.0, 0.30, 0.0)
	strap.rotation = Vector3(0.0, 0.0, 0.62)
	_body_pivot.add_child(strap)

	# Stitched shoulder pauldrons
	for side: float in [-1.0, 1.0]:
		var pauldron_mesh := SphereMesh.new()
		pauldron_mesh.radius = 0.135
		pauldron_mesh.height = 0.16
		var pauldron := MeshInstance3D.new()
		pauldron.mesh = pauldron_mesh
		pauldron.material_override = mat_leather if side < 0.0 else mat_tunic_dark
		pauldron.position = Vector3(side * 0.255, 0.50, 0.0)
		pauldron.rotation = Vector3(0.0, 0.0, side * -0.45)
		pauldron.scale = Vector3(1.12, 0.72, 1.08)
		_body_pivot.add_child(pauldron)

	# --- EXPEDITION BACKPACK & SCABBARD ---
	var pack_mesh := BoxMesh.new()
	pack_mesh.size = Vector3(0.34, 0.38, 0.18)
	var pack := MeshInstance3D.new()
	pack.mesh = pack_mesh
	pack.material_override = mat_pack
	pack.position = Vector3(0.0, 0.29, 0.24)
	_body_pivot.add_child(pack)

	# Top flap with brass clasps
	var flap_mesh := BoxMesh.new()
	flap_mesh.size = Vector3(0.36, 0.12, 0.20)
	var flap := MeshInstance3D.new()
	flap.mesh = flap_mesh
	flap.material_override = mat_leather
	flap.position = Vector3(0.0, 0.44, 0.24)
	_body_pivot.add_child(flap)

	for side: float in [-0.10, 0.10]:
		var clasp_mesh := BoxMesh.new()
		clasp_mesh.size = Vector3(0.045, 0.065, 0.03)
		var clasp := MeshInstance3D.new()
		clasp.mesh = clasp_mesh
		clasp.material_override = mat_brass
		clasp.position = Vector3(side, 0.39, 0.34)
		_body_pivot.add_child(clasp)

	# Rolled terracotta blanket atop backpack with leather tie straps
	var roll_mesh := CylinderMesh.new()
	roll_mesh.top_radius = 0.088
	roll_mesh.bottom_radius = 0.088
	roll_mesh.height = 0.40
	var roll := MeshInstance3D.new()
	roll.mesh = roll_mesh
	roll.material_override = mat_scarf
	roll.rotation = Vector3(0.0, 0.0, PI * 0.5)
	roll.position = Vector3(0.0, 0.53, 0.23)
	_body_pivot.add_child(roll)

	# Coiled rope hanging on side of pack
	var rope_mesh := TorusMesh.new()
	rope_mesh.inner_radius = 0.05
	rope_mesh.outer_radius = 0.085
	var rope := MeshInstance3D.new()
	rope.mesh = rope_mesh
	rope.material_override = mat_rope
	rope.position = Vector3(0.20, 0.24, 0.24)
	rope.rotation = Vector3(0.0, 0.0, PI * 0.5)
	_body_pivot.add_child(rope)

	# Leather scabbard strapped diagonally across the back
	var scab_mesh := BoxMesh.new()
	scab_mesh.size = Vector3(0.085, 0.86, 0.045)
	var scabbard := MeshInstance3D.new()
	scabbard.mesh = scab_mesh
	scabbard.material_override = mat_leather_dark
	scabbard.position = Vector3(-0.04, 0.31, 0.355)
	scabbard.rotation = Vector3(0.0, 0.0, 0.58)
	_body_pivot.add_child(scabbard)

	# --- FRAMED BRASS BELT LANTERN ---
	_lantern_bulb_mat = StandardMaterial3D.new()
	_lantern_bulb_mat.albedo_color = Color(1.0, 0.90, 0.62)
	_lantern_bulb_mat.emission_enabled = true
	_lantern_bulb_mat.emission = Color(1.0, 0.76, 0.34)
	_lantern_bulb_mat.emission_energy_multiplier = 2.6

	var lantern_root := Node3D.new()
	lantern_root.position = Vector3(0.27, 0.06, -0.05)
	_body_pivot.add_child(lantern_root)
	_lantern_pivot = Node3D.new()
	lantern_root.add_child(_lantern_pivot)

	var l_base_mesh := CylinderMesh.new()
	l_base_mesh.top_radius = 0.068
	l_base_mesh.bottom_radius = 0.062
	l_base_mesh.height = 0.04
	var l_base := MeshInstance3D.new()
	l_base.mesh = l_base_mesh
	l_base.material_override = mat_brass
	l_base.position = Vector3(0.0, -0.11, 0.0)
	_lantern_pivot.add_child(l_base)

	var l_cap_mesh := CylinderMesh.new()
	l_cap_mesh.top_radius = 0.026
	l_cap_mesh.bottom_radius = 0.072
	l_cap_mesh.height = 0.06
	var l_cap := MeshInstance3D.new()
	l_cap.mesh = l_cap_mesh
	l_cap.material_override = mat_brass
	l_cap.position = Vector3(0.0, 0.045, 0.0)
	_lantern_pivot.add_child(l_cap)

	# 4 delicate brass cage bars framing the lantern glass
	var bar_m := CylinderMesh.new()
	bar_m.top_radius = 0.008; bar_m.bottom_radius = 0.008; bar_m.height = 0.14
	for ci in range(4):
		var ca := float(ci) * PI * 0.5 + PI * 0.25
		var cbar := MeshInstance3D.new()
		cbar.mesh = bar_m
		cbar.material_override = mat_brass
		cbar.position = Vector3(cos(ca) * 0.058, -0.032, sin(ca) * 0.058)
		_lantern_pivot.add_child(cbar)

	var lantern_mesh := CylinderMesh.new()
	lantern_mesh.top_radius = 0.048
	lantern_mesh.bottom_radius = 0.048
	lantern_mesh.height = 0.11
	var lantern_bulb := MeshInstance3D.new()
	lantern_bulb.mesh = lantern_mesh
	lantern_bulb.material_override = _lantern_bulb_mat
	lantern_bulb.position = Vector3(0.0, -0.035, 0.0)
	_lantern_pivot.add_child(lantern_bulb)

	_lantern_light = OmniLight3D.new()
	_lantern_light.light_color = Color(1.0, 0.78, 0.42)
	_lantern_light.omni_range = 12.0
	_lantern_light.omni_attenuation = 1.55
	_lantern_light.light_energy = 1.2
	_lantern_light.shadow_enabled = false
	_lantern_light.position = Vector3(0.0, -0.035, 0.0)
	_lantern_pivot.add_child(_lantern_light)

	# --- SCARF, CAPELET & ANIMATED TAILS ---
	var scarf_ring_mesh := TorusMesh.new()
	scarf_ring_mesh.inner_radius = 0.12
	scarf_ring_mesh.outer_radius = 0.23
	var scarf_ring := MeshInstance3D.new()
	scarf_ring.mesh = scarf_ring_mesh
	scarf_ring.material_override = mat_scarf
	scarf_ring.position = Vector3(0.0, 0.56, 0.0)
	_body_pivot.add_child(scarf_ring)

	# Short fluttering shoulder capelet
	_cape_pivot = Node3D.new()
	_cape_pivot.position = Vector3(0.0, 0.54, 0.14)
	_body_pivot.add_child(_cape_pivot)
	var cape_mesh := BoxMesh.new()
	cape_mesh.size = Vector3(0.46, 0.46, 0.03)
	var cape := MeshInstance3D.new()
	cape.mesh = cape_mesh
	cape.material_override = mat_scarf
	cape.position = Vector3(0.0, -0.22, 0.04)
	cape.rotation = Vector3(0.16, 0.0, 0.0)
	_cape_pivot.add_child(cape)

	# Two multi-segment flowing animated scarf tails for lush S-curve fluttering!
	var tail_mesh := BoxMesh.new()
	tail_mesh.size = Vector3(0.11, 0.28, 0.026)
	_scarf_tail = MeshInstance3D.new()
	_scarf_tail.mesh = tail_mesh
	_scarf_tail.material_override = mat_scarf
	_scarf_tail.position = Vector3(0.11, 0.44, 0.22)
	_scarf_tail.rotation = Vector3(0.28, 0.0, 0.14)
	_body_pivot.add_child(_scarf_tail)

	var tail_tip_m := BoxMesh.new()
	tail_tip_m.size = Vector3(0.095, 0.26, 0.022)
	_scarf_tail_tip = MeshInstance3D.new()
	_scarf_tail_tip.mesh = tail_tip_m
	_scarf_tail_tip.material_override = mat_scarf
	_scarf_tail_tip.position = Vector3(0.0, -0.24, 0.0)
	_scarf_tail.add_child(_scarf_tail_tip)

	var tail_mesh_2 := BoxMesh.new()
	tail_mesh_2.size = Vector3(0.088, 0.22, 0.022)
	_scarf_tail_2 = MeshInstance3D.new()
	_scarf_tail_2.mesh = tail_mesh_2
	_scarf_tail_2.material_override = mat_scarf
	_scarf_tail_2.position = Vector3(-0.08, 0.45, 0.22)
	_scarf_tail_2.rotation = Vector3(0.22, 0.0, -0.16)
	_body_pivot.add_child(_scarf_tail_2)

	var tail_2_tip_m := BoxMesh.new()
	tail_2_tip_m.size = Vector3(0.075, 0.22, 0.018)
	_scarf_tail_2_tip = MeshInstance3D.new()
	_scarf_tail_2_tip.mesh = tail_2_tip_m
	_scarf_tail_2_tip.material_override = mat_scarf
	_scarf_tail_2_tip.position = Vector3(0.0, -0.20, 0.0)
	_scarf_tail_2.add_child(_scarf_tail_2_tip)

	# --- SCULPTED HEAD, FACE & LAYERED HAIR ---
	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0.0, 0.62, 0.0)
	_body_pivot.add_child(_head_pivot)

	# Neck
	var neck_mesh := CylinderMesh.new()
	neck_mesh.top_radius = 0.072
	neck_mesh.bottom_radius = 0.085
	neck_mesh.height = 0.12
	var neck := MeshInstance3D.new()
	neck.mesh = neck_mesh
	neck.material_override = mat_skin
	neck.position = Vector3(0.0, 0.04, 0.0)
	_head_pivot.add_child(neck)

	# Slightly oval head
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.195
	head_mesh.height = 0.42
	var head := MeshInstance3D.new()
	head.mesh = head_mesh
	head.material_override = mat_skin
	head.position = Vector3(0.0, 0.20, 0.0)
	head.scale = Vector3(0.95, 1.0, 0.96)
	_head_pivot.add_child(head)

	# Subtle ears
	for side: float in [-1.0, 1.0]:
		var ear_mesh := SphereMesh.new()
		ear_mesh.radius = 0.042
		ear_mesh.height = 0.088
		var ear := MeshInstance3D.new()
		ear.mesh = ear_mesh
		ear.material_override = mat_skin
		ear.position = Vector3(side * 0.18, 0.19, 0.02)
		ear.scale = Vector3(0.55, 1.0, 0.85)
		_head_pivot.add_child(ear)

	# Subtle nose
	var nose_mesh := SphereMesh.new()
	nose_mesh.radius = 0.028
	nose_mesh.height = 0.056
	var nose := MeshInstance3D.new()
	nose.mesh = nose_mesh
	nose.material_override = mat_skin
	nose.position = Vector3(0.0, 0.165, -0.185)
	_head_pivot.add_child(nose)

	# Expressive layered eyes (sclera + deep teal iris + bright catchlight) & rosy cheeks
	var mat_white := StandardMaterial3D.new()
	mat_white.albedo_color = Color(0.96, 0.96, 0.96)
	var mat_iris := StandardMaterial3D.new()
	mat_iris.albedo_color = Color(0.14, 0.34, 0.44)
	mat_iris.roughness = 0.25
	var mat_shine := StandardMaterial3D.new()
	mat_shine.albedo_color = Color(1.0, 1.0, 1.0)
	mat_shine.emission_enabled = true
	mat_shine.emission = Color(1.0, 1.0, 1.0)
	mat_shine.emission_energy_multiplier = 1.4

	for side: float in [-1.0, 1.0]:
		var sclera := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.036; sm.height = 0.072
		sclera.mesh = sm
		sclera.material_override = mat_white
		sclera.position = Vector3(side * 0.068, 0.20, -0.162)
		sclera.scale = Vector3(0.92, 1.05, 0.55)
		_head_pivot.add_child(sclera)

		var iris := MeshInstance3D.new()
		var im := SphereMesh.new()
		im.radius = 0.022; im.height = 0.044
		iris.mesh = im
		iris.material_override = mat_iris
		iris.position = Vector3(side * 0.068, 0.20, -0.178)
		iris.scale = Vector3(0.95, 1.08, 0.5)
		_head_pivot.add_child(iris)

		var shine := MeshInstance3D.new()
		var shm := SphereMesh.new()
		shm.radius = 0.008; shm.height = 0.016
		shine.mesh = shm
		shine.material_override = mat_shine
		shine.position = Vector3(side * 0.068 + 0.009, 0.214, -0.188)
		_head_pivot.add_child(shine)

		# Eyebrow
		var brow := MeshInstance3D.new()
		var brm := BoxMesh.new()
		brm.size = Vector3(0.068, 0.015, 0.02)
		brow.mesh = brm
		brow.material_override = mat_hair
		brow.position = Vector3(side * 0.070, 0.248, -0.168)
		brow.rotation = Vector3(0.0, 0.0, side * 0.08)
		_head_pivot.add_child(brow)

		# Subtle blinking eyelid
		var lid := MeshInstance3D.new()
		var ldm := SphereMesh.new()
		ldm.radius = 0.040; ldm.height = 0.076
		lid.mesh = ldm
		lid.material_override = mat_skin
		lid.position = Vector3(side * 0.068, 0.20, -0.164)
		lid.scale = Vector3(0.95, 0.01, 0.62)
		_head_pivot.add_child(lid)
		if side < 0.0:
			_eyelid_l = lid
		else:
			_eyelid_r = lid

		# Soft rosy cheek blush
		var cheek := MeshInstance3D.new()
		var chm := SphereMesh.new()
		chm.radius = 0.028; chm.height = 0.04
		cheek.mesh = chm
		cheek.material_override = mat_cheek
		cheek.position = Vector3(side * 0.105, 0.15, -0.148)
		cheek.scale = Vector3(1.15, 0.65, 0.45)
		_head_pivot.add_child(cheek)

	# Layered sculpted chestnut hair (crown + swept bangs + side locks + back tuft!)
	var hair_crown_mesh := SphereMesh.new()
	hair_crown_mesh.radius = 0.212
	hair_crown_mesh.height = 0.30
	var hair_crown := MeshInstance3D.new()
	hair_crown.mesh = hair_crown_mesh
	hair_crown.material_override = mat_hair
	hair_crown.position = Vector3(0.0, 0.275, 0.02)
	_head_pivot.add_child(hair_crown)

	# Windswept side & back hair locks
	var back_tuft_mesh := CapsuleMesh.new()
	back_tuft_mesh.radius = 0.12
	back_tuft_mesh.height = 0.26
	var back_tuft := MeshInstance3D.new()
	back_tuft.mesh = back_tuft_mesh
	back_tuft.material_override = mat_hair
	back_tuft.position = Vector3(0.0, 0.16, 0.15)
	back_tuft.rotation = Vector3(0.42, 0.0, 0.0)
	_head_pivot.add_child(back_tuft)

	for side: float in [-1.0, 1.0]:
		var lock := MeshInstance3D.new()
		var lm := CapsuleMesh.new()
		lm.radius = 0.055; lm.height = 0.19
		lock.mesh = lm
		lock.material_override = mat_hair_light
		lock.position = Vector3(side * 0.145, 0.20, -0.06)
		lock.rotation = Vector3(0.18, 0.0, side * 0.22)
		_head_pivot.add_child(lock)

	var bang := MeshInstance3D.new()
	var bgm := BoxMesh.new()
	bgm.size = Vector3(0.22, 0.09, 0.08)
	bang.mesh = bgm
	bang.material_override = mat_hair_light
	bang.position = Vector3(-0.02, 0.31, -0.15)
	bang.rotation = Vector3(0.28, 0.0, 0.24)
	_head_pivot.add_child(bang)

	# Iconic explorer leather strap & brass-rimmed glass goggles resting on the forehead!
	var g_strap_m := TorusMesh.new()
	g_strap_m.inner_radius = 0.175; g_strap_m.outer_radius = 0.208
	var g_strap := MeshInstance3D.new()
	g_strap.mesh = g_strap_m
	g_strap.material_override = mat_leather_dark
	g_strap.position = Vector3(0.0, 0.285, 0.0)
	g_strap.scale = Vector3(1.0, 0.55, 1.04)
	_head_pivot.add_child(g_strap)

	var mat_lens := StandardMaterial3D.new()
	mat_lens.albedo_color = Color(0.24, 0.72, 0.86)
	mat_lens.metallic = 0.85
	mat_lens.roughness = 0.08
	for side: float in [-1.0, 1.0]:
		var rim := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 0.036; rm.outer_radius = 0.056
		rim.mesh = rm
		rim.material_override = mat_brass
		rim.position = Vector3(side * 0.068, 0.295, -0.188)
		rim.rotation = Vector3(PI * 0.42, 0.0, side * -0.12)
		_head_pivot.add_child(rim)

		var lens := MeshInstance3D.new()
		var lnm := CylinderMesh.new()
		lnm.top_radius = 0.038; lnm.bottom_radius = 0.038; lnm.height = 0.016
		lens.mesh = lnm
		lens.material_override = mat_lens
		lens.position = Vector3(side * 0.068, 0.296, -0.190)
		lens.rotation = Vector3(PI * 0.42, 0.0, side * -0.12)
		_head_pivot.add_child(lens)

	# --- ARTICULATED ARMS (shoulder + elbow joints with leather bracers & gloves) ---
	var arm_l_data := _create_arm(Vector3(-0.29, 0.48, 0.0), mat_tunic, mat_leather, mat_skin)
	_arm_l = arm_l_data["shoulder"]
	_elbow_l = arm_l_data["elbow"]
	var arm_r_data := _create_arm(Vector3(0.29, 0.48, 0.0), mat_tunic, mat_leather, mat_skin)
	_arm_r = arm_r_data["shoulder"]
	_elbow_r = arm_r_data["elbow"]
	_body_pivot.add_child(_arm_l)
	_body_pivot.add_child(_arm_r)

	# Small traveler's sword attached to right forearm hand
	_build_sword()
	_build_slash_arc()
	_build_paraglider()

	# --- ARTICULATED LEGS (hip + knee joints with knee guards & laced adventure boots) ---
	var leg_l_data := _create_leg(Vector3(-0.115, 0.0, 0.0), mat_pants, mat_leather, mat_leather_dark, mat_brass)
	_leg_l = leg_l_data["hip"]
	_knee_l = leg_l_data["knee"]
	var leg_r_data := _create_leg(Vector3(0.115, 0.0, 0.0), mat_pants, mat_leather, mat_leather_dark, mat_brass)
	_leg_r = leg_r_data["hip"]
	_knee_r = leg_r_data["knee"]
	_body_pivot.add_child(_leg_l)
	_body_pivot.add_child(_leg_r)


func _create_arm(pos: Vector3, sleeve_mat: Material, bracer_mat: Material, hand_mat: Material) -> Dictionary:
	var pivot := Node3D.new()
	pivot.position = pos

	# Upper sleeve
	var arm_mesh := CapsuleMesh.new()
	arm_mesh.radius = 0.070
	arm_mesh.height = 0.28
	var arm := MeshInstance3D.new()
	arm.mesh = arm_mesh
	arm.material_override = sleeve_mat
	arm.position = Vector3(0.0, -0.14, 0.0)
	pivot.add_child(arm)

	# Articulated elbow pivot
	var elbow := Node3D.new()
	elbow.position = Vector3(0.0, -0.24, 0.0)
	pivot.add_child(elbow)

	# Leather forearm bracer/gauntlet
	var bracer_mesh := CylinderMesh.new()
	bracer_mesh.top_radius = 0.068
	bracer_mesh.bottom_radius = 0.056
	bracer_mesh.height = 0.22
	var bracer := MeshInstance3D.new()
	bracer.mesh = bracer_mesh
	bracer.material_override = bracer_mat
	bracer.position = Vector3(0.0, -0.09, 0.0)
	elbow.add_child(bracer)

	# Sculpted hand
	var hand_mesh := SphereMesh.new()
	hand_mesh.radius = 0.060
	hand_mesh.height = 0.12
	var hand := MeshInstance3D.new()
	hand.mesh = hand_mesh
	hand.material_override = hand_mat
	hand.position = Vector3(0.0, -0.21, 0.0)
	elbow.add_child(hand)

	return {"shoulder": pivot, "elbow": elbow}


func _create_leg(pos: Vector3, pants_mat: Material, boot_mat: Material, sole_mat: Material, brass_mat: Material) -> Dictionary:
	var pivot := Node3D.new()
	pivot.position = pos

	# Tapered trousers (thigh)
	var leg_mesh := CapsuleMesh.new()
	leg_mesh.radius = 0.088
	leg_mesh.height = 0.44
	var leg := MeshInstance3D.new()
	leg.mesh = leg_mesh
	leg.material_override = pants_mat
	leg.position = Vector3(0.0, -0.24, 0.0)
	pivot.add_child(leg)

	# Articulated knee pivot
	var knee := Node3D.new()
	knee.position = Vector3(0.0, -0.43, 0.0)
	pivot.add_child(knee)

	# Rounded knee/boot cuff ring + small brass boot buckle
	var cuff_mesh := TorusMesh.new()
	cuff_mesh.inner_radius = 0.068
	cuff_mesh.outer_radius = 0.102
	var cuff := MeshInstance3D.new()
	cuff.mesh = cuff_mesh
	cuff.material_override = sole_mat
	cuff.position = Vector3(0.0, 0.0, 0.0)
	knee.add_child(cuff)

	var buck_m := BoxMesh.new()
	buck_m.size = Vector3(0.045, 0.045, 0.025)
	var buck := MeshInstance3D.new()
	buck.mesh = buck_m
	buck.material_override = brass_mat
	buck.position = Vector3(0.0, -0.02, -0.095)
	knee.add_child(buck)

	# Tall cuffed leather boot shaft
	var shaft_mesh := CylinderMesh.new()
	shaft_mesh.top_radius = 0.092
	shaft_mesh.bottom_radius = 0.078
	shaft_mesh.height = 0.36
	var shaft := MeshInstance3D.new()
	shaft.mesh = shaft_mesh
	shaft.material_override = boot_mat
	shaft.position = Vector3(0.0, -0.17, 0.0)
	knee.add_child(shaft)

	# Boot foot + dark sole
	var boot_mesh := BoxMesh.new()
	boot_mesh.size = Vector3(0.15, 0.11, 0.27)
	var boot := MeshInstance3D.new()
	boot.mesh = boot_mesh
	boot.material_override = boot_mat
	boot.position = Vector3(0.0, -0.37, -0.05)
	knee.add_child(boot)

	var sole_mesh := BoxMesh.new()
	sole_mesh.size = Vector3(0.16, 0.04, 0.285)
	var sole := MeshInstance3D.new()
	sole.mesh = sole_mesh
	sole.material_override = sole_mat
	sole.position = Vector3(0.0, -0.435, -0.05)
	knee.add_child(sole)

	return {"hip": pivot, "knee": knee}


func _build_sword() -> void:
	_sword_pivot = Node3D.new()
	_sword_pivot.name = "SwordPivot"
	_sword_pivot.position = Vector3(0.0, -0.20, -0.02)
	# Default carry pose angled forward-down cleanly
	_sword_pivot.rotation = Vector3(-0.65, 0.0, 0.0)
	_elbow_r.add_child(_sword_pivot)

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

	# Crossguard with glowing turquoise traveler gem inlay
	var guard_mesh := BoxMesh.new()
	guard_mesh.size = Vector3(0.24, 0.036, 0.06)
	var guard := MeshInstance3D.new()
	guard.mesh = guard_mesh
	guard.material_override = mat_brass
	guard.position = Vector3(0.0, 0.105, 0.0)
	_sword_pivot.add_child(guard)

	var gem_inlay_mat := StandardMaterial3D.new()
	gem_inlay_mat.albedo_color = Color(0.18, 0.88, 0.78)
	gem_inlay_mat.emission_enabled = true
	gem_inlay_mat.emission = Color(0.16, 0.86, 0.76)
	gem_inlay_mat.emission_energy_multiplier = 1.6
	gem_inlay_mat.metallic = 0.6
	gem_inlay_mat.roughness = 0.12
	var gin_m := SphereMesh.new()
	gin_m.radius = 0.026; gin_m.height = 0.052
	var gin := MeshInstance3D.new()
	gin.mesh = gin_m
	gin.material_override = gem_inlay_mat
	gin.position = Vector3(0.0, 0.105, -0.034)
	gin.scale = Vector3(0.85, 1.0, 0.5)
	_sword_pivot.add_child(gin)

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

	var cloth_tex := TextureGenerator.get_cloth_textures()
	var mat_canvas_main := StandardMaterial3D.new()
	mat_canvas_main.albedo_color = Color(0.92, 0.86, 0.72) # Warm cream sailcloth
	mat_canvas_main.albedo_texture = cloth_tex["albedo"]
	mat_canvas_main.normal_enabled = true
	mat_canvas_main.normal_texture = cloth_tex["normal"]
	mat_canvas_main.uv1_triplanar = true
	mat_canvas_main.uv1_scale = Vector3(1.8, 1.8, 1.8)
	mat_canvas_main.roughness = 0.82
	mat_canvas_main.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mat_canvas_accent := StandardMaterial3D.new()
	mat_canvas_accent.albedo_color = Color(0.84, 0.32, 0.20) # Terracotta stripe matching scarf
	mat_canvas_accent.albedo_texture = cloth_tex["albedo"]
	mat_canvas_accent.uv1_triplanar = true
	mat_canvas_accent.uv1_scale = Vector3(1.8, 1.8, 1.8)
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

	# Trailing cloth wingtip streamers that flutter with airspeed!
	var rib_m := BoxMesh.new()
	rib_m.size = Vector3(0.075, 0.014, 0.68)
	_glider_ribbon_l = MeshInstance3D.new()
	_glider_ribbon_l.mesh = rib_m
	_glider_ribbon_l.material_override = mat_canvas_accent
	_glider_ribbon_l.position = Vector3(-1.26, -0.13, 0.94)
	_glider_pivot.add_child(_glider_ribbon_l)

	_glider_ribbon_r = MeshInstance3D.new()
	_glider_ribbon_r.mesh = rib_m
	_glider_ribbon_r.material_override = mat_canvas_accent
	_glider_ribbon_r.position = Vector3(1.26, -0.13, 0.94)
	_glider_pivot.add_child(_glider_ribbon_r)


func trigger_sword_swing() -> void:
	if not controls_enabled or _swing_timer > 0.07:
		return
	_swing_timer = _swing_duration
	_combo_reset_timer = 0.85
	_swing_combo_step = (_swing_combo_step + 1) % 3
	emit_signal("sword_swung")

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

	# Spawn on a scenic outer coastal meadow bank somewhere around the square island rim!
	var half_r := minf(terrain.get_half_width(), terrain.get_half_length())
	var best_pos := Vector3(0.0, 8.0, half_r * 0.72)
	var best_score := -9999.0
	var water_y := terrain.water_level
	var start_a := randf_range(0.0, TAU)

	for i in range(96):
		var a := start_a + randf_range(-0.55, 0.55)
		var r := randf_range(half_r * 0.62, half_r * 0.80)
		var wx := cos(a) * r
		var wz := sin(a) * r
		var wy := terrain.get_height_at(wx, wz)
		var n := terrain.get_normal_at(wx, wz)
		if wy < water_y + 2.0 or wy > water_y + 26.0:
			continue
		if n.y < 0.84:
			continue
		var score := n.y * 5.0 - absf((wy - water_y) - 8.0) * 0.35
		if score > best_score:
			best_score = score
			best_pos = Vector3(wx, wy, wz)

	global_position = best_pos
	velocity = Vector3.ZERO
	# Look obliquely across the island so the player naturally discovers the snowmen's gaze!
	var to_center := atan2(best_pos.x, best_pos.z)
	rotation.y = to_center + (0.65 if randf() < 0.5 else -0.65)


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
	if not controls_enabled or is_gliding:
		return false
	if Input.is_key_pressed(KEY_SHIFT):
		return true
	var joy_ids := Input.get_connected_joypads()
	if not joy_ids.is_empty():
		# Strictly L1 on controller (no duplicate R1 or L3 sprint bindings!)
		return Input.is_joy_button_pressed(joy_ids[0], JOY_BUTTON_LEFT_SHOULDER)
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

	var attack_now := Input.is_joy_button_pressed(j, JOY_BUTTON_B)
	if controls_enabled and attack_now and not _prev_joy_attack:
		trigger_sword_swing()
	_prev_joy_attack = attack_now


func trigger_jump_input() -> void:
	if controls_enabled:
		_jump_buffer_timer = 0.14


func _process(delta: float) -> void:
	if terrain == null:
		return

	# Clamp dt so rare frame spikes never launch the character
	delta = minf(delta, 0.05)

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
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var horiz_speed := horiz_vel.length()

	if is_gliding:
		# Real aerodynamic wing flight: always keeps forward airspeed, banks on turns,
		# dives for capped speed, flares/swoops to convert speed into lift, and stalls if too slow!
		# Sprint is completely disabled while gliding so it can never toggle or force a dive.
		var steer_in := clampf(move_in.x, -1.0, 1.0)
		var push_amt := clampf(-move_in.y, 0.0, 1.0)
		var pull_amt := clampf(move_in.y, 0.0, 1.0)
		var push_fwd := push_amt > 0.12
		is_flaring = pull_amt > 0.12
		var joy_dive := false
		var joy_ids_d := Input.get_connected_joypads()
		if not joy_ids_d.is_empty():
			# L3 dives extra steep while gliding (separate from L1 sprint on foot!)
			joy_dive = Input.is_joy_button_pressed(joy_ids_d[0], JOY_BUTTON_LEFT_STICK)
		is_diving = (Input.is_key_pressed(KEY_C) or Input.is_key_pressed(KEY_CTRL) or joy_dive) and not is_flaring

		# Smooth banking turn (left/right input rolls the wing and turns its heading)
		var target_bank := -steer_in * 0.56
		if is_stalling:
			target_bank += sin(_stall_timer * 14.0) * 0.18
		_glide_bank = lerpf(_glide_bank, target_bank, clampf(delta * 6.5, 0.0, 1.0))

		var turn_authority := 0.55 if is_stalling else 1.0
		rotation.y -= steer_in * glide_turn_rate * turn_authority * delta

		# When holding forward (W / C / Ctrl), gently curve toward camera heading too for easy mouse flying
		if (push_fwd or is_diving) and cam_fwd.length_squared() > 0.1:
			var cam_yaw := atan2(-cam_fwd.x, -cam_fwd.z)
			var yaw_diff := wrapf(cam_yaw - rotation.y, -PI, PI)
			if absf(steer_in) < 0.25:
				rotation.y = lerp_angle(rotation.y, cam_yaw, clampf(delta * 2.1, 0.0, 1.0))
				_glide_bank = lerpf(_glide_bank, clampf(yaw_diff * 0.55, -0.45, 0.45), clampf(delta * 5.0, 0.0, 1.0))

		# Energy-exchange wing physics:
		# - Pushing forward dives steeper and builds speed up toward 24.5 m/s (L3/C/Ctrl pushes to full 30 m/s!).
		# - Pulling back trades airspeed for real climb/swoop lift until slowing into a stall.
		# - Neutral holds steady forward cruise trim speed.
		var target_pitch := -0.04
		if is_diving:
			glide_energy_speed = minf(glide_energy_speed + delta * 15.5, glide_dive_max_speed)
			target_pitch = -0.38
		elif is_flaring:
			var brake_rate := lerpf(5.6, 11.8, clampf((glide_energy_speed - glide_stall_speed) / 14.0, 0.0, 1.0)) * lerpf(0.6, 1.0, pull_amt)
			glide_energy_speed = maxf(glide_energy_speed - delta * brake_rate, 3.0)
			target_pitch = lerpf(0.14, 0.36, pull_amt)
		elif push_fwd:
			var push_target := lerpf(glide_speed, 24.5, push_amt)
			if glide_energy_speed < push_target:
				glide_energy_speed = minf(glide_energy_speed + delta * (8.5 + 4.5 * push_amt), push_target)
			else:
				glide_energy_speed = maxf(glide_energy_speed - delta * 3.4, push_target)
			target_pitch = lerpf(-0.08, -0.28, push_amt)
		else:
			# Neutral stick: wing naturally holds steady forward trim speed — never stops dead in mid-air!
			var recover_rate := 6.2 if glide_energy_speed < glide_speed else 2.8
			glide_energy_speed = move_toward(glide_energy_speed, glide_speed, delta * recover_rate)
			target_pitch = -0.04

		# Aerodynamic stall check with gentle hysteresis so recovery feels crisp
		if not is_stalling and glide_energy_speed < glide_stall_speed:
			is_stalling = true
			_stall_timer = 0.0
		elif is_stalling:
			_stall_timer += delta
			# Stalled nose drops automatically unless player keeps actively braking
			if not is_flaring:
				glide_energy_speed = minf(glide_energy_speed + delta * 7.5, glide_speed)
			target_pitch = -0.44
			if glide_energy_speed >= glide_stall_speed + 1.1:
				is_stalling = false

		_glide_pitch = lerpf(_glide_pitch, target_pitch, clampf(delta * 6.5, 0.0, 1.0))

		# Ground velocity = forward wing airspeed + horizontal wind drift
		var wing_fwd := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
		var target_ground_vel := wing_fwd * glide_energy_speed + Vector3(external_wind.x, 0.0, external_wind.z) * 0.72
		horiz_vel = horiz_vel.lerp(target_ground_vel, clampf(glide_accel * delta * 1.4, 0.0, 1.0))
		velocity.x = horiz_vel.x
		velocity.z = horiz_vel.z
		horiz_speed = horiz_vel.length()
		is_sprinting = false
		is_sliding = false
	else:
		is_diving = false
		is_flaring = false
		is_stalling = false
		_glide_bank = lerpf(_glide_bank, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		_glide_pitch = lerpf(_glide_pitch, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		glide_energy_speed = glide_speed

		var slope_n := terrain.get_normal_at(global_position.x, global_position.z)
		var on_snow := ground_y >= terrain.get_snow_line_at(global_position.z, global_position.x)
		var slope_sin := sqrt(maxf(1.0 - slope_n.y * slope_n.y, 0.0))
		var slide_threshold := 0.895 if on_snow else 0.79
		var keep_slide_threshold := 0.945 if on_snow else 0.85

		var want_slide := is_grounded and not is_swimming and (
			slope_n.y < slide_threshold
			or (is_sliding and slope_n.y < keep_slide_threshold and horiz_speed > (6.5 if on_snow else 8.0))
		)
		is_sliding = want_slide
		_slide_on_snow = on_snow

		if is_sliding:
			# Steep slope sliding! Snowy slopes are much more slippery and reach exhilarating speeds.
			var downhill := Vector3(slope_n.x, 0.0, slope_n.z)
			if downhill.length_squared() > 0.0001:
				downhill = downhill.normalized()
			var grav_pull := slope_sin * (28.0 if on_snow else 18.5)
			var steer_power := 10.5 if on_snow else 8.5
			var drag := 0.58 if on_snow else 1.75
			var max_slide := 26.5 if on_snow else 17.5

			horiz_vel += downhill * grav_pull * delta
			horiz_vel += desired_dir * steer_power * delta
			horiz_vel *= exp(-drag * delta)
			if horiz_vel.length() > max_slide:
				horiz_vel = horiz_vel.normalized() * max_slide
			velocity.x = horiz_vel.x
			velocity.z = horiz_vel.z
			horiz_speed = horiz_vel.length()
			is_sprinting = false

			if horiz_speed > 1.2:
				var slide_yaw := atan2(-horiz_vel.x, -horiz_vel.z)
				rotation.y = lerp_angle(rotation.y, slide_yaw, clampf(8.5 * delta, 0.0, 1.0))
		else:
			var target_speed := swim_speed if is_swimming else (sprint_speed if sprinting else walk_speed)
			var accel := ground_accel if (is_grounded or is_swimming) else air_accel

			horiz_vel = horiz_vel.lerp(desired_dir * target_speed, clampf(accel * delta, 0.0, 1.0))
			velocity.x = horiz_vel.x
			velocity.z = horiz_vel.z

			# Rotate character smoothly toward movement direction
			horiz_speed = horiz_vel.length()
			is_sprinting = sprinting and horiz_speed > walk_speed + 0.8 and not is_swimming
			if sprinting and desired_dir.length_squared() < 0.01:
				_sprint_toggled = false

			if desired_dir.length() > 0.05:
				var target_yaw := atan2(-desired_dir.x, -desired_dir.z)
				rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))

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
					# Launch into flight preserving momentum & catching forward airspeed so wing never stalls on open
					if horiz_speed > 2.0:
						rotation.y = atan2(-horiz_vel.x, -horiz_vel.z)
					glide_energy_speed = clampf(maxf(horiz_speed, glide_speed * 0.94), glide_stall_speed + 1.2, glide_dive_max_speed)
					# Clear sprint state so running off a cliff transfers launch speed without carrying sprint into flight
					_sprint_toggled = false
					is_sprinting = false
					is_stalling = false
					is_flaring = false
					_glide_bank = 0.0
					_glide_pitch = -0.05
					velocity.y = maxf(velocity.y, -glide_fall_speed * 0.65)
					_squash = 0.14
					emit_signal("glider_opened")

		if is_gliding:
			# Aerodynamic lift curve: thermals, ridge lift, bank sink, swoop-from-speed, and real stall drop!
			var lift := external_wind.y
			var bank_sink := absf(_glide_bank) * 1.35
			var speed_sink := 0.0
			if glide_energy_speed > glide_speed:
				var over := (glide_energy_speed - glide_speed) / maxf(glide_dive_max_speed - glide_speed, 1.0)
				speed_sink = over * over * (glide_dive_fall_speed - glide_fall_speed)
			else:
				var under := (glide_speed - glide_energy_speed) / maxf(glide_speed - glide_stall_speed, 1.0)
				speed_sink = under * 1.8

			var active_fall := glide_fall_speed + speed_sink + bank_sink
			if is_diving:
				active_fall = maxf(active_fall, glide_dive_fall_speed)
			elif _glide_pitch < -0.08:
				# Forward stick dives noticeably steeper in exchange for forward speed
				active_fall += clampf((-_glide_pitch - 0.08) * 14.0, 0.0, 5.2)

			# Pulling back ALWAYS converts remaining airspeed above stall into real climb/swoop lift!
			var climb_lift := 0.0
			if is_flaring and not is_stalling and glide_energy_speed > glide_stall_speed + 0.35:
				var energy_above_stall := glide_energy_speed - glide_stall_speed
				var pull_strength := clampf((_glide_pitch - 0.08) / 0.28, 0.0, 1.0)
				climb_lift = clampf(energy_above_stall * 0.72 * lerpf(0.55, 1.15, pull_strength), 0.0, 13.5)

			var target_vy: float
			if is_stalling:
				# Stall collapses wing lift and makes the canopy buffet downward in a slow fall until airspeed returns
				target_vy = -glide_stall_sink_speed + lift * 0.25
				velocity.y = lerpf(velocity.y, target_vy, clampf(delta * 5.2, 0.0, 1.0))
			else:
				target_vy = -active_fall + climb_lift + lift * (0.45 if is_diving else 1.0)
				var vy_rate := 8.8 if is_diving else (7.8 if climb_lift > 0.5 else (4.8 if lift > 1.5 else 6.2))
				velocity.y = lerpf(velocity.y, clampf(target_vy, -14.0, 18.0), clampf(delta * vy_rate, 0.0, 1.0))
		else:
			velocity.y -= gravity * delta

	global_position += velocity * delta

	# Powerful rising ocean updraft + very gentle shore breeze:
	# You are free to seek out and explore the open ocean, and the huge updraft lifts you
	# effortlessly way above the coastal cliffs so gliding back inland is always safe & easy!
	var edge_x := terrain.get_half_width() * 0.86
	var edge_z := terrain.get_half_length() * 0.86
	var over_x := 0.0
	if global_position.x > edge_x:
		over_x = global_position.x - edge_x
	elif global_position.x < -edge_x:
		over_x = global_position.x + edge_x
	var over_z := 0.0
	if global_position.z > edge_z:
		over_z = global_position.z - edge_z
	elif global_position.z < -edge_z:
		over_z = global_position.z + edge_z

	var inward_vec := Vector2(-over_x, -over_z)
	var out_dist := inward_vec.length()
	if out_dist > 0.05:
		var inward_dir := inward_vec / out_dist
		var gale_t := smoothstep(0.0, 26.0, out_dist)
		var deep_t := maxf(out_dist - 16.0, 0.0)
		var ocean_lift_fade := 1.0 - smoothstep(terrain.water_level + terrain.height_scale * 0.82, terrain.water_level + terrain.height_scale * 1.18, global_position.y)
		boundary_gale_strength = clampf(gale_t + deep_t * 0.018, 0.0, 1.4)
		external_turbulence = maxf(external_turbulence, clampf(gale_t * 0.42, 0.0, 0.55))

		# Very soft shoreward drift (~2.8–5.5 m/s) so you can easily fly out to explore the ocean
		var soft_breeze := gale_t * 2.8 + minf(deep_t * 0.06, 2.7)
		if is_gliding:
			var target_up := (22.0 * gale_t + minf(deep_t * 0.25, 14.0)) * lerpf(0.35, 1.0, ocean_lift_fade)
			velocity.y = maxf(velocity.y, lerpf(velocity.y, target_up, clampf(delta * 6.5, 0.0, 1.0)))
			global_position.y += target_up * 0.55 * delta
			global_position.x += inward_dir.x * soft_breeze * delta
			global_position.z += inward_dir.y * soft_breeze * delta
			glide_energy_speed = maxf(glide_energy_speed, glide_speed * 0.96)
			is_stalling = false
		else:
			# Soft nudge on foot/swimming; strong updraft cushion if falling airborne past the edge
			global_position.x += inward_dir.x * (soft_breeze * 0.45) * delta
			global_position.z += inward_dir.y * (soft_breeze * 0.45) * delta
			if not is_grounded and not is_swimming:
				var fall_lift := (18.0 * gale_t + minf(deep_t * 0.20, 10.0)) * lerpf(0.35, 1.0, ocean_lift_fade)
				velocity.y += fall_lift * delta
	else:
		boundary_gale_strength = lerpf(boundary_gale_strength, 0.0, clampf(delta * 5.0, 0.0, 1.0))

	# Generous far-out ocean safety clamp so you have wide open sea to explore
	var hard_x := terrain.get_half_width() * 1.45
	var hard_z := terrain.get_half_length() * 1.45
	global_position.x = clampf(global_position.x, -hard_x, hard_x)
	global_position.z = clampf(global_position.z, -hard_z, hard_z)

	# Ground resolution (exact smooth heightmap sampling — zero triangle snagging!)
	var new_ground_y := terrain.get_height_at(global_position.x, global_position.z)
	if global_position.y <= new_ground_y:
		if not _was_grounded and velocity.y < -4.0:
			_squash = -0.24
		global_position.y = new_ground_y
		velocity.y = 0.0
		is_grounded = true
		is_gliding = false
		is_stalling = false
		is_flaring = false
		_stall_timer = 0.0
	elif is_grounded and (global_position.y - new_ground_y) < 0.35 and velocity.y <= 0.0:
		# Stick smoothly when running downhill
		global_position.y = new_ground_y
		velocity.y = 0.0
		is_grounded = true
		is_gliding = false
		is_stalling = false
		is_flaring = false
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

	# Smoothly pop paraglider canopy open / shut and tilt with bank, pitch & stall buffet
	var target_glider := 1.0 if is_gliding else 0.0
	_glider_scale = lerpf(_glider_scale, target_glider, clampf(delta * 14.0, 0.0, 1.0))
	if _glider_pivot != null:
		_glider_pivot.visible = _glider_scale > 0.02
		_glider_pivot.scale = Vector3(_glider_scale, _glider_scale, _glider_scale)
		var turb_wobble := sin(_idle_phase * 5.5) * external_turbulence * 0.14
		var stall_shake := sin(_stall_timer * 24.0) * 0.12 if is_stalling else 0.0
		_glider_pivot.rotation.z = (sin(_idle_phase * 1.4) * 0.04 + turb_wobble + stall_shake + _glide_bank * 0.72) * _glider_scale
		_glider_pivot.rotation.x = (_glide_pitch * 0.75 + stall_shake * 0.65) * _glider_scale

	var speed_ratio := clampf(horiz_speed / sprint_speed, 0.0, 1.0)
	var yaw_vel := wrapf(rotation.y - _prev_yaw, -PI, PI) / maxf(delta, 0.001)
	_prev_yaw = rotation.y
	var desired_turn_lean := clampf(yaw_vel * 0.055 * speed_ratio, -0.22, 0.22) if (is_grounded and not is_gliding) else 0.0
	_turn_lean = lerpf(_turn_lean, desired_turn_lean, clampf(delta * 8.0, 0.0, 1.0))

	# Natural periodic blinking eyelids
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_amount = 1.0
		_blink_timer = randf_range(2.8, 5.8)
	elif _blink_amount > 0.0:
		_blink_amount = maxf(_blink_amount - delta * 7.5, 0.0)
	var lid_y := lerpf(0.01, 1.08, sin(_blink_amount * PI) if _blink_amount > 0.0 else 0.0)
	if _eyelid_l != null:
		_eyelid_l.scale.y = lid_y
	if _eyelid_r != null:
		_eyelid_r.scale.y = lid_y

	# Trailing glider wingtip ribbons flutter faster with airspeed & stall buffet
	if _glider_ribbon_l != null and _glider_ribbon_r != null:
		var rib_freq := 6.5 + speed_ratio * 14.0
		var rib_amp := 0.14 + speed_ratio * 0.22 + (0.28 if is_stalling else 0.0)
		_glider_ribbon_l.rotation.x = sin(_idle_phase * 2.0 + rib_freq * 0.1) * rib_amp
		_glider_ribbon_r.rotation.x = cos(_idle_phase * 2.0 + rib_freq * 0.1) * rib_amp
		_glider_ribbon_l.rotation.y = sin(_idle_phase * 3.1) * rib_amp * 0.65
		_glider_ribbon_r.rotation.y = -sin(_idle_phase * 2.9 + 0.8) * rib_amp * 0.65

	# Gentle pendulum sway on the framed belt lantern
	if _lantern_pivot != null:
		var l_sway_x := 0.08 + speed_ratio * 0.34 + sin(_anim_phase) * speed_ratio * 0.16
		var l_sway_z := _turn_lean * 1.4 + _glide_bank * 0.55 + cos(_idle_phase * 1.7) * 0.06
		_lantern_pivot.rotation.x = lerpf(_lantern_pivot.rotation.x, l_sway_x, clampf(delta * 9.0, 0.0, 1.0))
		_lantern_pivot.rotation.z = lerpf(_lantern_pivot.rotation.z, l_sway_z, clampf(delta * 9.0, 0.0, 1.0))

	if is_swimming:
		_anim_phase += delta * (4.5 + speed_ratio * 4.5)
		var stroke := sin(_anim_phase)
		_body_pivot.position.y = 0.85 + sin(_anim_phase * 0.5) * 0.06
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.45, delta * 8.0)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, delta * 10.0)
		_body_pivot.rotation.y = lerpf(_body_pivot.rotation.y, stroke * 0.14, delta * 8.0)
		_arm_l.rotation.x = stroke * 1.15 - 0.5
		_arm_r.rotation.x = -stroke * 1.15 - 0.5
		_elbow_l.rotation.x = lerpf(_elbow_l.rotation.x, 0.35 + maxf(stroke, 0.0) * 0.45, delta * 10.0)
		_elbow_r.rotation.x = lerpf(_elbow_r.rotation.x, 0.35 + maxf(-stroke, 0.0) * 0.45, delta * 10.0)
		_leg_l.rotation.x = -stroke * 0.55
		_leg_r.rotation.x = stroke * 0.55
		_knee_l.rotation.x = -0.25 - maxf(stroke, 0.0) * 0.42
		_knee_r.rotation.x = -0.25 - maxf(-stroke, 0.0) * 0.42
	elif is_gliding:
		# Dynamic soaring hang pose: leans smoothly with analog pitch (_glide_pitch) & bank (_glide_bank)!
		var sway := sin(_idle_phase * 1.8) * 0.06
		var pitch_lean := clampf(-_glide_pitch * 1.25, -0.34, 0.48)
		var stall_jostle := sin(_stall_timer * 22.0) * 0.14 if is_stalling else 0.0
		_body_pivot.position.y = 0.96 + sin(_idle_phase * 1.3) * 0.04
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.22 - speed_ratio * 0.14 - pitch_lean + stall_jostle, delta * 8.5)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, _glide_bank * 0.58 + stall_jostle * 0.6, delta * 8.0)
		_body_pivot.rotation.y = lerpf(_body_pivot.rotation.y, 0.0, delta * 8.0)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.55, delta * 12.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.55, delta * 12.0)
		_elbow_l.rotation.x = lerpf(_elbow_l.rotation.x, 0.24, delta * 10.0)
		_elbow_r.rotation.x = lerpf(_elbow_r.rotation.x, 0.24, delta * 10.0)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.24 + pitch_lean * 0.7 + sway, delta * 8.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.34 + pitch_lean * 0.7 - sway, delta * 8.0)
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, -0.45 - (0.35 if is_flaring else 0.0) + sway * 0.6, delta * 8.0)
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, -0.62 - (0.30 if is_flaring else 0.0) - sway * 0.6, delta * 8.0)
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, 0.18 + pitch_lean * 0.35, delta * 8.0)
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, _glide_bank * 0.35, delta * 6.0)
	elif not is_grounded:
		# Dynamic jump / fall pose with tucked rising knees & reaching landing legs
		var rising := velocity.y > 0.5
		var up_tilt := clampf(velocity.y * 0.06, -0.45, 0.45)
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.14 - up_tilt * 0.25, delta * 8.0)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, delta * 10.0)
		_body_pivot.rotation.y = lerpf(_body_pivot.rotation.y, 0.0, delta * 8.0)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -0.95 + up_tilt * 0.6, delta * 10.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -0.70 + up_tilt * 0.6, delta * 10.0)
		_elbow_l.rotation.x = lerpf(_elbow_l.rotation.x, 0.55 if rising else 0.32, delta * 10.0)
		_elbow_r.rotation.x = lerpf(_elbow_r.rotation.x, 0.48 if rising else 0.28, delta * 10.0)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.58 if rising else 0.22, delta * 9.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -0.34 if rising else -0.16, delta * 9.0)
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, -0.88 if rising else -0.28, delta * 9.0)
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, -0.42 if rising else -0.18, delta * 9.0)
	elif is_sliding:
		# Athletic crouched downhill surf/slide pose!
		var slide_sway := sin(_idle_phase * 4.5) * 0.08
		_body_pivot.position.y = 0.72 + slide_sway * 0.25
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, 0.34, delta * 10.0)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, _turn_lean * 1.35 + slide_sway, delta * 10.0)
		if _swing_timer <= 0.0:
			_body_pivot.rotation.y = lerpf(_body_pivot.rotation.y, 0.42, delta * 8.0)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -0.55 + slide_sway, delta * 10.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.25 - slide_sway, delta * 10.0)
		_elbow_l.rotation.x = lerpf(_elbow_l.rotation.x, 0.55, delta * 10.0)
		_elbow_r.rotation.x = lerpf(_elbow_r.rotation.x, 0.48, delta * 10.0)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.62, delta * 10.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.18, delta * 10.0)
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, -0.92, delta * 10.0)
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, -0.68, delta * 10.0)
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, -0.22, delta * 8.0)
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, -0.35, delta * 8.0)
	elif horiz_speed > 0.35:
		var stride_rate := lerpf(6.8, 13.4, speed_ratio)
		_anim_phase += delta * stride_rate
		var swing := sin(_anim_phase)
		var amp := lerpf(0.32, 0.96, speed_ratio)

		_body_pivot.position.y = 0.92 + absf(sin(_anim_phase)) * (0.048 + speed_ratio * 0.072)
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.06 - (0.16 if sprinting else 0.04) * speed_ratio, delta * 10.0)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, _turn_lean, delta * 10.0)
		# Natural torso counter-twist syncing with the stride
		var twist := swing * lerpf(0.06, 0.16, speed_ratio)
		if _swing_timer <= 0.0:
			_body_pivot.rotation.y = lerpf(_body_pivot.rotation.y, twist, delta * 12.0)

		_arm_l.rotation.x = -swing * amp
		_arm_r.rotation.x = swing * amp
		_elbow_l.rotation.x = lerpf(_elbow_l.rotation.x, lerpf(0.28, 0.85, speed_ratio) + maxf(-swing, 0.0) * 0.32, delta * 12.0)
		_elbow_r.rotation.x = lerpf(_elbow_r.rotation.x, lerpf(0.22, 0.65, speed_ratio) + maxf(swing, 0.0) * 0.28, delta * 12.0)

		_leg_l.rotation.x = swing * amp * 1.05
		_leg_r.rotation.x = -swing * amp * 1.05
		# Trailing leg bends cleanly at the knee during recovery swing!
		_knee_l.rotation.x = -maxf(-swing, 0.0) * lerpf(0.45, 1.05, speed_ratio) - 0.06
		_knee_r.rotation.x = -maxf(swing, 0.0) * lerpf(0.45, 1.05, speed_ratio) - 0.06

		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, 0.07 + (0.08 if sprinting else 0.0), delta * 8.0)
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, -twist * 0.65, delta * 8.0)
	else:
		# Relaxed idle breathing with soft knee ease & curious occasional head glances
		_body_pivot.position.y = 0.92 + sin(_idle_phase) * 0.024
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, 0.0, delta * 8.0)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, delta * 12.0)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, sin(_idle_phase * 0.8) * 0.04, delta * 6.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -sin(_idle_phase * 0.8) * 0.04, delta * 6.0)
		_elbow_l.rotation.x = lerpf(_elbow_l.rotation.x, 0.16 + sin(_idle_phase * 0.7) * 0.03, delta * 6.0)
		_elbow_r.rotation.x = lerpf(_elbow_r.rotation.x, 0.22 - sin(_idle_phase * 0.7) * 0.03, delta * 6.0)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, delta * 8.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, delta * 8.0)
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, -0.04, delta * 8.0)
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, -0.04, delta * 8.0)
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, sin(_idle_phase * 0.6) * 0.028, delta * 6.0)
		_head_pivot.rotation.y = lerpf(_head_pivot.rotation.y, sin(_idle_phase * 0.27) * 0.18, delta * 3.2)

	# Multi-segment S-wave scarf tails & shoulder capelet gently flutter in wind + speed
	var wind := sin(_idle_phase * 2.2) * 0.14
	var glide_billow := 0.56 if is_gliding else 0.0
	if _scarf_tail != null:
		_scarf_tail.rotation.x = 0.25 + speed_ratio * 0.92 + glide_billow + wind
		_scarf_tail.rotation.z = 0.12 + cos(_idle_phase * 1.8) * (0.08 + speed_ratio * 0.16)
	if _scarf_tail_tip != null:
		_scarf_tail_tip.rotation.x = sin(_idle_phase * 3.4 - 0.9) * (0.18 + speed_ratio * 0.28 + glide_billow * 0.35)
		_scarf_tail_tip.rotation.z = cos(_idle_phase * 2.6 - 0.6) * (0.10 + speed_ratio * 0.16)
	if _scarf_tail_2 != null:
		_scarf_tail_2.rotation.x = 0.20 + speed_ratio * 0.85 + glide_billow + sin(_idle_phase * 2.6 + 1.1) * 0.15
		_scarf_tail_2.rotation.z = -0.14 - cos(_idle_phase * 2.1 + 0.7) * (0.08 + speed_ratio * 0.16)
	if _scarf_tail_2_tip != null:
		_scarf_tail_2_tip.rotation.x = sin(_idle_phase * 3.8 + 0.4) * (0.18 + speed_ratio * 0.26 + glide_billow * 0.35)
		_scarf_tail_2_tip.rotation.z = -cos(_idle_phase * 2.4 + 0.3) * (0.10 + speed_ratio * 0.16)
	if _cape_pivot != null:
		_cape_pivot.rotation.x = 0.12 + speed_ratio * 0.68 + glide_billow * 0.8 + sin(_idle_phase * 1.9) * 0.08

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
