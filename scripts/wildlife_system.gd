class_name WildlifeSystem
extends Node3D

signal crow_cawed(intensity: float)

@export var crow_count: int = 24
@export var songbird_count: int = 32
@export var rabbit_count: int = 18
@export var deer_count: int = 16
@export var bear_count: int = 7
@export var fox_count: int = 14

var _terrain: TerrainGenerator
var _player: Node3D

var _crows: Array[Dictionary] = []
var _songbirds: Array[Dictionary] = []
var _rabbits: Array[Dictionary] = []
var _quadrupeds: Array[Dictionary] = [] # deer, bears, foxes

var _crow_mat: StandardMaterial3D
var _rabbit_mats: Array[StandardMaterial3D] = []
var _bird_mats: Array[StandardMaterial3D] = []
var _mat_deer: StandardMaterial3D
var _mat_deer_belly: StandardMaterial3D
var _mat_antler: StandardMaterial3D
var _mat_bear: StandardMaterial3D
var _mat_bear_snout: StandardMaterial3D
var _mat_fox: StandardMaterial3D
var _mat_fox_dark: StandardMaterial3D
var _mat_white: StandardMaterial3D
var _time_acc: float = 0.0


func _ready() -> void:
	_setup_materials()


func _setup_materials() -> void:
	if _crow_mat != null:
		return

	var fur_n := TextureGenerator.get_fur_normal()

	_crow_mat = StandardMaterial3D.new()
	_crow_mat.albedo_color = Color(0.08, 0.08, 0.11) # Glossy raven black
	_crow_mat.normal_enabled = true
	_crow_mat.normal_texture = fur_n
	_crow_mat.normal_scale = 0.55
	_crow_mat.uv1_triplanar = true
	_crow_mat.roughness = 0.42
	_crow_mat.metallic = 0.25

	var rabbit_colors := [
		Color(0.92, 0.90, 0.87), # Snow-white hare
		Color(0.66, 0.52, 0.38), # Warm meadow brown
		Color(0.54, 0.53, 0.56), # Soft silver grey
	]
	for col in rabbit_colors:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.normal_enabled = true
		m.normal_texture = fur_n
		m.normal_scale = 0.75
		m.uv1_triplanar = true
		m.roughness = 0.88
		_rabbit_mats.append(m)

	var bird_colors := [
		Color(0.86, 0.42, 0.22), # Robin russet
		Color(0.32, 0.58, 0.86), # Alpine bluebird
		Color(0.88, 0.82, 0.68), # Soft cream swallow
	]
	for col in bird_colors:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.normal_enabled = true
		m.normal_texture = fur_n
		m.normal_scale = 0.5
		m.uv1_triplanar = true
		m.roughness = 0.72
		_bird_mats.append(m)

	_mat_deer = StandardMaterial3D.new()
	_mat_deer.albedo_color = Color(0.56, 0.36, 0.22) # Warm chestnut coat
	_mat_deer.normal_enabled = true
	_mat_deer.normal_texture = fur_n
	_mat_deer.normal_scale = 0.72
	_mat_deer.uv1_triplanar = true
	_mat_deer.roughness = 0.86
	_mat_deer_belly = StandardMaterial3D.new()
	_mat_deer_belly.albedo_color = Color(0.84, 0.76, 0.64)
	_mat_deer_belly.roughness = 0.88
	_mat_antler = StandardMaterial3D.new()
	_mat_antler.albedo_color = Color(0.76, 0.68, 0.56)
	_mat_antler.roughness = 0.78

	_mat_bear = StandardMaterial3D.new()
	_mat_bear.albedo_color = Color(0.24, 0.16, 0.11) # Rich grizzly brown
	_mat_bear.normal_enabled = true
	_mat_bear.normal_texture = fur_n
	_mat_bear.normal_scale = 0.95
	_mat_bear.uv1_triplanar = true
	_mat_bear.roughness = 0.92
	_mat_bear_snout = StandardMaterial3D.new()
	_mat_bear_snout.albedo_color = Color(0.46, 0.34, 0.24)
	_mat_bear_snout.roughness = 0.88

	_mat_fox = StandardMaterial3D.new()
	_mat_fox.albedo_color = Color(0.86, 0.36, 0.14) # Vibrant russet fox
	_mat_fox.normal_enabled = true
	_mat_fox.normal_texture = fur_n
	_mat_fox.normal_scale = 0.75
	_mat_fox.uv1_triplanar = true
	_mat_fox.roughness = 0.84
	_mat_fox_dark = StandardMaterial3D.new()
	_mat_fox_dark.albedo_color = Color(0.14, 0.11, 0.10) # Espresso socks & ears
	_mat_fox_dark.roughness = 0.88
	_mat_white = StandardMaterial3D.new()
	_mat_white.albedo_color = Color(0.95, 0.93, 0.89)
	_mat_white.roughness = 0.88


func set_player(p: Node3D) -> void:
	_player = p


func _clear() -> void:
	for child in get_children():
		child.queue_free()
	_crows.clear()
	_songbirds.clear()
	_rabbits.clear()
	_quadrupeds.clear()


func populate(terrain: TerrainGenerator) -> void:
	_setup_materials()
	_clear()
	_terrain = terrain

	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.noise_seed * 5279 + 193
	var half_w := terrain.get_half_width() * 0.80
	var half_l := terrain.get_half_length() * 0.86
	var water_y := terrain.water_level

	# 1. Shy crows perched on meadows, rocky bluffs, and near dead trees
	var attempts := 0
	while _crows.size() < crow_count and attempts < crow_count * 18:
		attempts += 1
		var wx := rng.randf_range(-half_w, half_w)
		var wz := rng.randf_range(-half_l, half_l)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 1.5 or wy > water_y + terrain.height_scale * 0.50:
			continue
		var bird := _create_bird_node(_crow_mat, 1.35)
		bird["node"].position = Vector3(wx, wy + 0.24, wz)
		bird["node"].rotation.y = rng.randf_range(0.0, TAU)
		add_child(bird["node"])
		_crows.append({
			"node": bird["node"],
			"wing_l": bird["wing_l"],
			"wing_r": bird["wing_r"],
			"state": "perched", # perched | fleeing | circling | landing
			"state_timer": rng.randf_range(2.0, 9.0),
			"velocity": Vector3.ZERO,
			"circle_center": Vector3(wx, wy + 24.0, wz),
			"circle_angle": rng.randf_range(0.0, TAU),
			"flap_phase": rng.randf_range(0.0, TAU),
			"target": Vector3(wx, wy, wz),
		})

	# 2. Soaring songbirds gliding gently above the meadows, lake & castle
	for i in range(songbird_count):
		var mat := _bird_mats[i % _bird_mats.size()]
		var bird := _create_bird_node(mat, rng.randf_range(0.75, 1.05))
		var cx := rng.randf_range(-half_w * 0.85, half_w * 0.85)
		var cz := rng.randf_range(-half_l * 0.78, half_l * 0.88)
		var base_y := maxf(terrain.get_height_at(cx, cz), water_y) + rng.randf_range(14.0, 42.0)
		var r := rng.randf_range(18.0, 56.0)
		var a := rng.randf_range(0.0, TAU)
		bird["node"].position = Vector3(cx + cos(a) * r, base_y, cz + sin(a) * r)
		add_child(bird["node"])
		_songbirds.append({
			"node": bird["node"],
			"wing_l": bird["wing_l"],
			"wing_r": bird["wing_r"],
			"center": Vector3(cx, base_y, cz),
			"radius": r,
			"angle": a,
			"speed": rng.randf_range(0.24, 0.44) * (1.0 if i % 2 == 0 else -1.0),
			"bob_phase": rng.randf_range(0.0, TAU),
			"flap_phase": rng.randf_range(0.0, TAU),
		})

	# 3. Shy hopping rabbits in grassy meadows & near bushes
	attempts = 0
	while _rabbits.size() < rabbit_count and attempts < rabbit_count * 22:
		attempts += 1
		var wx := rng.randf_range(-half_w * 0.90, half_w * 0.90)
		var wz := rng.randf_range(-half_l * 0.35, half_l * 0.92)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 1.4 or wy > water_y + terrain.height_scale * 0.34:
			continue
		if terrain.get_normal_at(wx, wz).y < 0.84:
			continue

		var mat := _rabbit_mats[_rabbits.size() % _rabbit_mats.size()]
		var r_node := _create_rabbit_node(mat, rng.randf_range(0.88, 1.18))
		r_node.position = Vector3(wx, wy, wz)
		r_node.rotation.y = rng.randf_range(0.0, TAU)
		add_child(r_node)
		_rabbits.append({
			"node": r_node,
			"state": "idle", # idle | wander | flee
			"timer": rng.randf_range(1.5, 4.5),
			"hop_phase": rng.randf_range(0.0, TAU),
			"dir": Vector3(sin(r_node.rotation.y), 0.0, cos(r_node.rotation.y)),
			"base_y": wy,
		})

	# 4. Graceful Deer (stags with branching antlers & does)
	attempts = 0
	var spawned_deer := 0
	while spawned_deer < deer_count and attempts < deer_count * 26:
		attempts += 1
		var wx := rng.randf_range(-half_w * 0.92, half_w * 0.92)
		var wz := rng.randf_range(-half_l * 0.88, half_l * 0.92)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 1.5 or wy > water_y + terrain.height_scale * 0.40:
			continue
		if terrain.get_normal_at(wx, wz).y < 0.82:
			continue
		var is_stag := rng.randf() < 0.52
		var d := _create_deer_node(is_stag, rng.randf_range(0.88, 1.15))
		d["node"].position = Vector3(wx, wy, wz)
		d["node"].rotation.y = rng.randf_range(0.0, TAU)
		add_child(d["node"])
		_register_quadruped(d, rng, "deer", 3.6, 11.2, 22.0, 9.0)
		spawned_deer += 1

	# 5. Lumbering Grizzly Bears along forested foothills & lakebanks
	attempts = 0
	var spawned_bears := 0
	while spawned_bears < bear_count and attempts < bear_count * 32:
		attempts += 1
		var wx := rng.randf_range(-half_w * 0.92, half_w * 0.92)
		var wz := rng.randf_range(-half_l * 0.88, half_l * 0.92)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 1.6 or wy > water_y + terrain.height_scale * 0.44:
			continue
		if terrain.get_normal_at(wx, wz).y < 0.78:
			continue
		var b := _create_bear_node(rng.randf_range(0.92, 1.24))
		b["node"].position = Vector3(wx, wy, wz)
		b["node"].rotation.y = rng.randf_range(0.0, TAU)
		add_child(b["node"])
		_register_quadruped(b, rng, "bear", 2.8, 7.6, 19.0, 6.2)
		spawned_bears += 1

	# 6. Nimble Russet Foxes darting through meadows & wildflowers
	attempts = 0
	var spawned_foxes := 0
	while spawned_foxes < fox_count and attempts < fox_count * 26:
		attempts += 1
		var wx := rng.randf_range(-half_w * 0.90, half_w * 0.90)
		var wz := rng.randf_range(-half_l * 0.88, half_l * 0.92)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 1.4 or wy > water_y + terrain.height_scale * 0.38:
			continue
		if terrain.get_normal_at(wx, wz).y < 0.82:
			continue
		var f := _create_fox_node(rng.randf_range(0.88, 1.15))
		f["node"].position = Vector3(wx, wy, wz)
		f["node"].rotation.y = rng.randf_range(0.0, TAU)
		add_child(f["node"])
		_register_quadruped(f, rng, "fox", 4.6, 12.2, 17.5, 11.5)
		spawned_foxes += 1


func _register_quadruped(rig: Dictionary, rng: RandomNumberGenerator, kind: String, walk_spd: float, flee_spd: float, shy_dist: float, gait_rate: float) -> void:
	var n: Node3D = rig["node"]
	_quadrupeds.append({
		"node": n,
		"head": rig["head"],
		"legs": rig["legs"],
		"tail": rig["tail"],
		"kind": kind,
		"walk_speed": walk_spd,
		"flee_speed": flee_spd,
		"shy_dist": shy_dist,
		"gait_rate": gait_rate,
		"state": "idle", # idle | wander | flee
		"timer": rng.randf_range(1.8, 5.5),
		"phase": rng.randf_range(0.0, TAU),
		"dir": Vector3(-sin(n.rotation.y), 0.0, -cos(n.rotation.y)),
	})


func _create_deer_node(is_stag: bool, s: float) -> Dictionary:
	var root := Node3D.new()
	root.scale = Vector3.ONE * s

	# Slender torso + pale underbelly
	var body := _add_mesh(root, CapsuleMesh.new(), _mat_deer, Vector3(0.0, 1.08, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	(body.mesh as CapsuleMesh).radius = 0.30
	(body.mesh as CapsuleMesh).height = 1.48

	var chest := _add_mesh(root, SphereMesh.new(), _mat_deer_belly, Vector3(0.0, 1.02, -0.58))
	(chest.mesh as SphereMesh).radius = 0.24
	(chest.mesh as SphereMesh).height = 0.44

	# White tail flag
	var tail := _add_mesh(root, CapsuleMesh.new(), _mat_white, Vector3(0.0, 1.18, 0.72), Vector3(-0.45, 0.0, 0.0))
	(tail.mesh as CapsuleMesh).radius = 0.08
	(tail.mesh as CapsuleMesh).height = 0.28

	# Neck & head pivot (faces -Z)
	var head_pivot := Node3D.new()
	head_pivot.position = Vector3(0.0, 1.18, -0.56)
	root.add_child(head_pivot)

	var neck := _add_mesh(head_pivot, CylinderMesh.new(), _mat_deer, Vector3(0.0, 0.34, -0.14), Vector3(0.32, 0.0, 0.0))
	(neck.mesh as CylinderMesh).top_radius = 0.11
	(neck.mesh as CylinderMesh).bottom_radius = 0.16
	(neck.mesh as CylinderMesh).height = 0.72

	var head := _add_mesh(head_pivot, SphereMesh.new(), _mat_deer, Vector3(0.0, 0.72, -0.34))
	(head.mesh as SphereMesh).radius = 0.16
	(head.mesh as SphereMesh).height = 0.30
	head.scale = Vector3(0.88, 0.90, 1.35)

	var muzzle := _add_mesh(head_pivot, CylinderMesh.new(), _mat_deer_belly, Vector3(0.0, 0.68, -0.56), Vector3(PI * 0.5, 0.0, 0.0))
	(muzzle.mesh as CylinderMesh).top_radius = 0.065
	(muzzle.mesh as CylinderMesh).bottom_radius = 0.10
	(muzzle.mesh as CylinderMesh).height = 0.24

	for side: float in [-1.0, 1.0]:
		var ear := _add_mesh(head_pivot, CapsuleMesh.new(), _mat_deer, Vector3(side * 0.15, 0.86, -0.24), Vector3(-0.25, 0.0, side * -0.58))
		(ear.mesh as CapsuleMesh).radius = 0.045
		(ear.mesh as CapsuleMesh).height = 0.24

		if is_stag:
			# Branching antlers!
			var main_ant := _add_mesh(head_pivot, CylinderMesh.new(), _mat_antler, Vector3(side * 0.16, 1.06, -0.26), Vector3(-0.18, 0.0, side * -0.45))
			(main_ant.mesh as CylinderMesh).top_radius = 0.02
			(main_ant.mesh as CylinderMesh).bottom_radius = 0.038
			(main_ant.mesh as CylinderMesh).height = 0.66
			var tine1 := _add_mesh(head_pivot, CylinderMesh.new(), _mat_antler, Vector3(side * 0.30, 1.24, -0.34), Vector3(0.32, 0.0, side * -0.22))
			(tine1.mesh as CylinderMesh).top_radius = 0.015
			(tine1.mesh as CylinderMesh).bottom_radius = 0.028
			(tine1.mesh as CylinderMesh).height = 0.34
			var tine2 := _add_mesh(head_pivot, CylinderMesh.new(), _mat_antler, Vector3(side * 0.38, 1.18, -0.18), Vector3(-0.45, 0.0, side * -0.65))
			(tine2.mesh as CylinderMesh).top_radius = 0.015
			(tine2.mesh as CylinderMesh).bottom_radius = 0.025
			(tine2.mesh as CylinderMesh).height = 0.28

	# 4 slender articulated legs
	var legs: Array[Node3D] = []
	for lp: Vector3 in [Vector3(-0.18, 0.96, -0.48), Vector3(0.18, 0.96, -0.48), Vector3(-0.19, 0.96, 0.48), Vector3(0.19, 0.96, 0.48)]:
		var piv := Node3D.new()
		piv.position = lp
		root.add_child(piv)
		var leg := _add_mesh(piv, CylinderMesh.new(), _mat_deer, Vector3(0.0, -0.48, 0.0))
		(leg.mesh as CylinderMesh).top_radius = 0.072
		(leg.mesh as CylinderMesh).bottom_radius = 0.044
		(leg.mesh as CylinderMesh).height = 0.96
		legs.append(piv)

	return {"node": root, "head": head_pivot, "legs": legs, "tail": tail}


func _create_bear_node(s: float) -> Dictionary:
	var root := Node3D.new()
	root.scale = Vector3.ONE * s

	# Broad heavy torso + shoulder hump
	var body := _add_mesh(root, CapsuleMesh.new(), _mat_bear, Vector3(0.0, 0.96, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	(body.mesh as CapsuleMesh).radius = 0.56
	(body.mesh as CapsuleMesh).height = 1.92
	var hump := _add_mesh(root, SphereMesh.new(), _mat_bear, Vector3(0.0, 1.24, -0.42))
	(hump.mesh as SphereMesh).radius = 0.44
	(hump.mesh as SphereMesh).height = 0.72

	var tail := _add_mesh(root, SphereMesh.new(), _mat_bear, Vector3(0.0, 0.98, 0.98))
	(tail.mesh as SphereMesh).radius = 0.14
	(tail.mesh as SphereMesh).height = 0.26

	var head_pivot := Node3D.new()
	head_pivot.position = Vector3(0.0, 1.06, -0.88)
	root.add_child(head_pivot)

	var head := _add_mesh(head_pivot, SphereMesh.new(), _mat_bear, Vector3(0.0, 0.06, -0.22))
	(head.mesh as SphereMesh).radius = 0.36
	(head.mesh as SphereMesh).height = 0.66
	var snout := _add_mesh(head_pivot, CylinderMesh.new(), _mat_bear_snout, Vector3(0.0, -0.02, -0.58), Vector3(PI * 0.5, 0.0, 0.0))
	(snout.mesh as CylinderMesh).top_radius = 0.14
	(snout.mesh as CylinderMesh).bottom_radius = 0.20
	(snout.mesh as CylinderMesh).height = 0.32
	for side: float in [-1.0, 1.0]:
		var ear := _add_mesh(head_pivot, SphereMesh.new(), _mat_bear, Vector3(side * 0.25, 0.34, -0.14))
		(ear.mesh as SphereMesh).radius = 0.10
		(ear.mesh as SphereMesh).height = 0.18

	var legs: Array[Node3D] = []
	for lp: Vector3 in [Vector3(-0.34, 0.72, -0.56), Vector3(0.34, 0.72, -0.56), Vector3(-0.35, 0.72, 0.56), Vector3(0.35, 0.72, 0.56)]:
		var piv := Node3D.new()
		piv.position = lp
		root.add_child(piv)
		var leg := _add_mesh(piv, CylinderMesh.new(), _mat_bear, Vector3(0.0, -0.36, 0.0))
		(leg.mesh as CylinderMesh).top_radius = 0.19
		(leg.mesh as CylinderMesh).bottom_radius = 0.15
		(leg.mesh as CylinderMesh).height = 0.72
		legs.append(piv)

	return {"node": root, "head": head_pivot, "legs": legs, "tail": tail}


func _create_fox_node(s: float) -> Dictionary:
	var root := Node3D.new()
	root.scale = Vector3.ONE * s

	var body := _add_mesh(root, CapsuleMesh.new(), _mat_fox, Vector3(0.0, 0.54, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	(body.mesh as CapsuleMesh).radius = 0.18
	(body.mesh as CapsuleMesh).height = 0.92
	var chest := _add_mesh(root, SphereMesh.new(), _mat_white, Vector3(0.0, 0.52, -0.38))
	(chest.mesh as SphereMesh).radius = 0.15
	(chest.mesh as SphereMesh).height = 0.28

	# Iconic fluffy white-tipped fox tail
	var tail_pivot := Node3D.new()
	tail_pivot.position = Vector3(0.0, 0.56, 0.44)
	root.add_child(tail_pivot)
	var tail_base := _add_mesh(tail_pivot, CapsuleMesh.new(), _mat_fox, Vector3(0.0, 0.08, 0.34), Vector3(1.25, 0.0, 0.0))
	(tail_base.mesh as CapsuleMesh).radius = 0.13
	(tail_base.mesh as CapsuleMesh).height = 0.58
	var tail_tip := _add_mesh(tail_pivot, SphereMesh.new(), _mat_white, Vector3(0.0, 0.16, 0.62))
	(tail_tip.mesh as SphereMesh).radius = 0.12
	(tail_tip.mesh as SphereMesh).height = 0.24

	var head_pivot := Node3D.new()
	head_pivot.position = Vector3(0.0, 0.64, -0.42)
	root.add_child(head_pivot)
	var head := _add_mesh(head_pivot, SphereMesh.new(), _mat_fox, Vector3(0.0, 0.04, -0.14))
	(head.mesh as SphereMesh).radius = 0.16
	(head.mesh as SphereMesh).height = 0.28
	var snout := _add_mesh(head_pivot, CylinderMesh.new(), _mat_white, Vector3(0.0, 0.0, -0.34), Vector3(PI * 0.5, 0.0, 0.0))
	(snout.mesh as CylinderMesh).top_radius = 0.04
	(snout.mesh as CylinderMesh).bottom_radius = 0.09
	(snout.mesh as CylinderMesh).height = 0.24
	for side: float in [-1.0, 1.0]:
		var ear := _add_mesh(head_pivot, CylinderMesh.new(), _mat_fox_dark, Vector3(side * 0.10, 0.22, -0.08), Vector3(0.0, 0.0, side * -0.18))
		(ear.mesh as CylinderMesh).top_radius = 0.015
		(ear.mesh as CylinderMesh).bottom_radius = 0.065
		(ear.mesh as CylinderMesh).height = 0.20

	var legs: Array[Node3D] = []
	for lp: Vector3 in [Vector3(-0.12, 0.46, -0.32), Vector3(0.12, 0.46, -0.32), Vector3(-0.13, 0.46, 0.30), Vector3(0.13, 0.46, 0.30)]:
		var piv := Node3D.new()
		piv.position = lp
		root.add_child(piv)
		var leg := _add_mesh(piv, CylinderMesh.new(), _mat_fox_dark, Vector3(0.0, -0.23, 0.0))
		(leg.mesh as CylinderMesh).top_radius = 0.052
		(leg.mesh as CylinderMesh).bottom_radius = 0.036
		(leg.mesh as CylinderMesh).height = 0.46
		legs.append(piv)

	return {"node": root, "head": head_pivot, "legs": legs, "tail": tail_pivot}


func _add_mesh(parent: Node3D, mesh_res: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_res
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _create_bird_node(mat: Material, s: float) -> Dictionary:
	var root := Node3D.new()
	root.scale = Vector3.ONE * s

	# Streamlined body
	var body := MeshInstance3D.new()
	var bm := CapsuleMesh.new()
	bm.radius = 0.14
	bm.height = 0.56
	body.mesh = bm
	body.material_override = mat
	body.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	root.add_child(body)

	# Head
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.11
	hm.height = 0.22
	head.mesh = hm
	head.material_override = mat
	head.position = Vector3(0.0, 0.06, -0.28)
	root.add_child(head)

	# Tail fan
	var tail := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.24, 0.03, 0.30)
	tail.mesh = tm
	tail.material_override = mat
	tail.position = Vector3(0.0, 0.02, 0.36)
	tail.rotation = Vector3(0.12, 0.0, 0.0)
	root.add_child(tail)

	# Articulated wings
	var wing_l := _create_wing(mat, -1.0)
	var wing_r := _create_wing(mat, 1.0)
	root.add_child(wing_l)
	root.add_child(wing_r)

	return {"node": root, "wing_l": wing_l, "wing_r": wing_r}


func _create_wing(mat: Material, side: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(side * 0.10, 0.04, -0.02)

	var wing := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(0.62, 0.032, 0.24)
	wing.mesh = wm
	wing.material_override = mat
	wing.position = Vector3(side * 0.30, 0.0, 0.04)
	wing.rotation = Vector3(0.0, side * -0.18, 0.0)
	pivot.add_child(wing)
	return pivot


func _create_rabbit_node(mat: Material, s: float) -> Node3D:
	var root := Node3D.new()
	root.scale = Vector3.ONE * s

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.96, 0.95, 0.93)
	white_mat.roughness = 0.9

	# Plump rounded body
	var body := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.24
	bm.height = 0.42
	body.mesh = bm
	body.material_override = mat
	body.position = Vector3(0.0, 0.24, 0.0)
	body.scale = Vector3(0.92, 0.88, 1.25)
	root.add_child(body)

	# Head
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.16
	hm.height = 0.30
	head.mesh = hm
	head.material_override = mat
	head.position = Vector3(0.0, 0.38, -0.24)
	root.add_child(head)

	# Iconic long upright rabbit ears
	for side: float in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		var em := CapsuleMesh.new()
		em.radius = 0.042
		em.height = 0.28
		ear.mesh = em
		ear.material_override = mat
		ear.position = Vector3(side * 0.07, 0.58, -0.20)
		ear.rotation = Vector3(0.18, 0.0, side * -0.14)
		root.add_child(ear)

	# Fluffy cotton tail
	var tail := MeshInstance3D.new()
	var tm := SphereMesh.new()
	tm.radius = 0.085
	tm.height = 0.17
	tail.mesh = tm
	tail.material_override = white_mat
	tail.position = Vector3(0.0, 0.24, 0.29)
	root.add_child(tail)

	return root


func get_bird_density_at(world_pos: Vector3) -> Dictionary:
	var best_song_dist := 999.0
	var nearby_birds := 0
	for b: Dictionary in _songbirds:
		var node: Node3D = b["node"]
		var d := node.global_position.distance_to(world_pos)
		if d < best_song_dist:
			best_song_dist = d
		if d < 78.0:
			nearby_birds += 1

	var song_prox := clampf((1.0 - smoothstep(14.0, 82.0, best_song_dist)) * 0.72 + minf(float(nearby_birds) / 5.0, 1.0) * 0.45, 0.0, 1.0)
	return {
		"songbird_density": song_prox,
		"nearest_dist": best_song_dist,
	}


func _process(delta: float) -> void:
	if _terrain == null:
		return
	_time_acc += delta
	var player_pos := _player.global_position if _player != null else Vector3(9999.0, 0.0, 9999.0)

	_update_crows(delta, player_pos)
	_update_songbirds(delta)
	_update_rabbits(delta, player_pos)
	_update_quadrupeds(delta, player_pos)


func _update_quadrupeds(delta: float, player_pos: Vector3) -> void:
	var half_x := _terrain.get_half_width() * 0.86
	var half_z := _terrain.get_half_length() * 0.90
	for q: Dictionary in _quadrupeds:
		var node: Node3D = q["node"]
		var head: Node3D = q["head"]
		var tail: Node3D = q["tail"]
		var legs: Array = q["legs"]
		var state: String = q["state"]
		var timer: float = float(q["timer"]) - delta
		var phase: float = float(q["phase"])
		var dir: Vector3 = q["dir"]
		var shy_dist: float = q["shy_dist"]

		var dist := node.global_position.distance_to(player_pos)
		if dist < shy_dist and state != "flee":
			var away := node.global_position - player_pos
			away.y = 0.0
			if away.length_squared() < 0.01:
				away = Vector3(1.0, 0.0, 0.0)
			dir = away.normalized()
			state = "flee"
			timer = randf_range(2.8, 4.8)

		if state == "idle":
			node.position.y = _terrain.get_height_at(node.position.x, node.position.z)
			for lg: Node3D in legs:
				lg.rotation.x = lerpf(lg.rotation.x, 0.0, delta * 8.0)
			# Peaceful grazing dip / curious look
			var graze := pow(maxf(sin(_time_acc * 0.65 + phase), 0.0), 3.0)
			var target_head_x := -0.45 * graze if q["kind"] == "deer" else -0.18 * graze
			head.rotation.x = lerpf(head.rotation.x, target_head_x, delta * 4.0)
			tail.rotation.y = sin(_time_acc * 2.2 + phase) * 0.16
			if timer <= 0.0:
				state = "wander"
				timer = randf_range(2.6, 5.5)
				var a := randf_range(0.0, TAU)
				dir = Vector3(sin(a), 0.0, cos(a))
		else:
			var speed: float = q["flee_speed"] if state == "flee" else q["walk_speed"]
			var rate: float = q["gait_rate"] * (1.45 if state == "flee" else 0.72)
			phase += delta * rate
			var stride := sin(phase) * (0.62 if state == "flee" else 0.34)

			var next_x := clampf(node.position.x + dir.x * speed * delta, -half_x, half_x)
			var next_z := clampf(node.position.z + dir.z * speed * delta, -half_z, half_z)
			var next_y := _terrain.get_height_at(next_x, next_z)

			if next_y < _terrain.water_level + 0.5:
				dir = -dir
			else:
				node.position.x = next_x
				node.position.z = next_z
				var bounce := absf(sin(phase)) * (0.28 if (state == "flee" and q["kind"] != "bear") else 0.05)
				node.position.y = next_y + bounce

			node.rotation.y = lerp_angle(node.rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 8.0, 0.0, 1.0))
			# Diagonal quadruped leg gait
			(legs[0] as Node3D).rotation.x = stride
			(legs[3] as Node3D).rotation.x = stride
			(legs[1] as Node3D).rotation.x = -stride
			(legs[2] as Node3D).rotation.x = -stride
			head.rotation.x = lerpf(head.rotation.x, 0.12 if state == "flee" else 0.0, delta * 6.0)
			tail.rotation.y = sin(phase * 1.4) * (0.35 if q["kind"] == "fox" else 0.18)

			if timer <= 0.0:
				state = "idle"
				timer = randf_range(2.4, 6.0)

		q["state"] = state
		q["timer"] = timer
		q["phase"] = phase
		q["dir"] = dir


func _update_crows(delta: float, player_pos: Vector3) -> void:
	for c: Dictionary in _crows:
		var node: Node3D = c["node"]
		var wl: Node3D = c["wing_l"]
		var wr: Node3D = c["wing_r"]
		var state: String = c["state"]
		var flap_phase: float = c["flap_phase"]

		if state == "perched":
			var dist := node.global_position.distance_to(player_pos)
			# Shy crows scatter immediately when the player approaches!
			if dist < 18.0:
				var away := (node.global_position - player_pos)
				away.y = 0.0
				if away.length_squared() < 0.01:
					away = Vector3(1.0, 0.0, 0.0)
				away = away.normalized()
				c["state"] = "fleeing"
				c["state_timer"] = randf_range(3.5, 6.5)
				c["velocity"] = away * randf_range(12.0, 17.0) + Vector3(0.0, randf_range(7.0, 11.0), 0.0)
				c["circle_center"] = node.global_position + away * 32.0 + Vector3(0.0, randf_range(20.0, 32.0), 0.0)
				emit_signal("crow_cawed", clampf(1.0 - dist / 24.0, 0.45, 1.0))
			else:
				# Gentle idle head/body peck on the ground
				wl.rotation.z = lerpf(wl.rotation.z, 0.12, delta * 8.0)
				wr.rotation.z = lerpf(wr.rotation.z, -0.12, delta * 8.0)
				var peck := pow(maxf(sin(_time_acc * 1.4 + flap_phase), 0.0), 10.0) * 0.42
				node.rotation.x = lerpf(node.rotation.x, -peck, delta * 10.0)

		elif state == "fleeing":
			var vel: Vector3 = c["velocity"]
			vel.y = maxf(vel.y - delta * 1.2, 1.5)
			node.global_position += vel * delta
			node.rotation.y = atan2(-vel.x, -vel.z)
			node.rotation.x = 0.18
			flap_phase += delta * 18.0 # Fast startled flapping!
			var flap := sin(flap_phase) * 0.85
			wl.rotation.z = flap
			wr.rotation.z = -flap
			c["velocity"] = vel
			c["state_timer"] = float(c["state_timer"]) - delta
			if float(c["state_timer"]) <= 0.0:
				c["state"] = "circling"
				c["state_timer"] = randf_range(7.0, 13.0)
				c["circle_angle"] = randf_range(0.0, TAU)

		elif state == "circling":
			var center: Vector3 = c["circle_center"]
			var ang: float = float(c["circle_angle"]) + delta * 0.55
			c["circle_angle"] = ang
			var radius := 24.0
			var target_pos := Vector3(center.x + cos(ang) * radius, center.y + sin(ang * 2.0) * 2.5, center.z + sin(ang) * radius)
			var dir := (target_pos - node.global_position)
			node.global_position = node.global_position.lerp(target_pos, clampf(delta * 2.4, 0.0, 1.0))
			if dir.length_squared() > 0.01:
				node.rotation.y = atan2(-dir.x, -dir.z)
			node.rotation.x = 0.0
			flap_phase += delta * 8.5
			var glide_flap := sin(flap_phase) * 0.35
			wl.rotation.z = glide_flap
			wr.rotation.z = -glide_flap
			c["state_timer"] = float(c["state_timer"]) - delta
			if float(c["state_timer"]) <= 0.0 and center.distance_to(player_pos) > 28.0:
				var lx := clampf(center.x, -_terrain.get_half_width() * 0.78, _terrain.get_half_width() * 0.78)
				var lz := clampf(center.z, -_terrain.get_half_length() * 0.84, _terrain.get_half_length() * 0.84)
				var ly := _terrain.get_height_at(lx, lz)
				if ly > _terrain.water_level + 1.5:
					c["target"] = Vector3(lx, ly + 0.24, lz)
					c["state"] = "landing"
				else:
					c["state_timer"] = 4.0

		elif state == "landing":
			var tgt: Vector3 = c["target"]
			var to_tgt := tgt - node.global_position
			var dist_l := to_tgt.length()
			if dist_l < 0.8:
				node.global_position = tgt
				c["state"] = "perched"
			else:
				var move_dir := to_tgt.normalized()
				node.global_position += move_dir * minf(dist_l, 9.5 * delta)
				node.rotation.y = atan2(-move_dir.x, -move_dir.z)
				node.rotation.x = -0.22
				flap_phase += delta * 11.0
				var lf := sin(flap_phase) * 0.55
				wl.rotation.z = lf
				wr.rotation.z = -lf

		c["flap_phase"] = flap_phase


func _update_songbirds(delta: float) -> void:
	for b: Dictionary in _songbirds:
		var node: Node3D = b["node"]
		var wl: Node3D = b["wing_l"]
		var wr: Node3D = b["wing_r"]
		var center: Vector3 = b["center"]
		var r: float = b["radius"]
		var ang: float = float(b["angle"]) + delta * float(b["speed"])
		b["angle"] = ang

		var prev_pos := node.global_position
		var bob := sin(_time_acc * 0.9 + float(b["bob_phase"])) * 3.2
		var next_pos := Vector3(center.x + cos(ang) * r, center.y + bob, center.z + sin(ang) * r)
		node.global_position = next_pos

		var move := next_pos - prev_pos
		if move.length_squared() > 0.0001:
			node.rotation.y = atan2(-move.x, -move.z)

		var fp: float = float(b["flap_phase"]) + delta * 11.5
		b["flap_phase"] = fp
		# Intermittent flapping & graceful gliding!
		var burst := smoothstep(0.15, 0.75, sin(_time_acc * 0.85 + float(b["bob_phase"])))
		var wing_a := sin(fp) * lerpf(0.14, 0.72, burst)
		wl.rotation.z = wing_a
		wr.rotation.z = -wing_a


func _update_rabbits(delta: float, player_pos: Vector3) -> void:
	var half_x := _terrain.get_half_width() * 0.84
	var half_z := _terrain.get_half_length() * 0.90
	for r: Dictionary in _rabbits:
		var node: Node3D = r["node"]
		var state: String = r["state"]
		var timer: float = float(r["timer"]) - delta
		var hop_phase: float = float(r["hop_phase"])
		var dir: Vector3 = r["dir"]

		var dist := node.global_position.distance_to(player_pos)
		if dist < 13.5 and state != "flee":
			var away := node.global_position - player_pos
			away.y = 0.0
			if away.length_squared() < 0.01:
				away = Vector3(1.0, 0.0, 0.0)
			dir = away.normalized()
			state = "flee"
			timer = randf_range(2.2, 3.6)

		if state == "idle":
			node.position.y = _terrain.get_height_at(node.position.x, node.position.z)
			node.rotation.x = lerpf(node.rotation.x, 0.0, delta * 8.0)
			if timer <= 0.0:
				state = "wander"
				timer = randf_range(1.2, 2.4)
				var a := randf_range(0.0, TAU)
				dir = Vector3(sin(a), 0.0, cos(a))

		elif state == "wander" or state == "flee":
			var speed := 8.8 if state == "flee" else 3.2
			var hop_rate := 12.5 if state == "flee" else 7.2
			var hop_h := 0.78 if state == "flee" else 0.42
			hop_phase += delta * hop_rate
			var arc := absf(sin(hop_phase))

			var next_x := clampf(node.position.x + dir.x * speed * delta, -half_x, half_x)
			var next_z := clampf(node.position.z + dir.z * speed * delta, -half_z, half_z)
			var next_y := _terrain.get_height_at(next_x, next_z)

			# Avoid hopping into deep water
			if next_y < _terrain.water_level + 0.4:
				dir = -dir
			else:
				node.position.x = next_x
				node.position.z = next_z
				node.position.y = next_y + arc * hop_h

			node.rotation.y = lerp_angle(node.rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 10.0, 0.0, 1.0))
			node.rotation.x = cos(hop_phase) * 0.24

			if timer <= 0.0:
				state = "idle"
				timer = randf_range(2.0, 5.0)

		r["state"] = state
		r["timer"] = timer
		r["hop_phase"] = hop_phase
		r["dir"] = dir
