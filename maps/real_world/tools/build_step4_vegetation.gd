@tool
extends SceneTree

const CLEARINGS := [
	Vector3(-35.0, 0.6, -28.0),
	Vector3(35.0, 1.0, -28.0),
	Vector3(-43.0, 0.8, 0.0),
	Vector3(43.0, 1.0, 0.0),
	Vector3(0.0, 0.5, 34.0),
]

const CAMP_POS := Vector3(0.0, 1.5, 0.0)

var _noise := FastNoiseLite.new()

func _initialize() -> void:
	_noise.seed = 4207
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 0.038
	_noise.fractal_octaves = 2

	var tree_scenes := [
		load("res://maps/real_world/assets/vegetation/TreeBroadleaf.tscn") as PackedScene,
		load("res://maps/real_world/assets/vegetation/TreeTallPine.tscn") as PackedScene,
		load("res://maps/real_world/assets/vegetation/TreePalm.tscn") as PackedScene,
	]
	var rock_scenes := [
		load("res://maps/real_world/assets/rocks/RockBoulderA.tscn") as PackedScene,
		load("res://maps/real_world/assets/rocks/RockBoulderB.tscn") as PackedScene,
	]
	var log_scene := load("res://maps/real_world/assets/props/FallenLog.tscn") as PackedScene

	var bush_mesh := load("res://maps/real_world/meshes/bush_cluster_mesh.res") as ArrayMesh
	var fern_mesh := load("res://maps/real_world/meshes/fern_tuft_mesh.res") as ArrayMesh
	var bush_mat := load("res://maps/real_world/materials/mat_bush_muted.tres") as Material
	var fern_mat := load("res://maps/real_world/materials/mat_foliage_mid.tres") as Material

	var root := Node3D.new()
	root.name = "ForestVegetation"

	var trees_group := Node3D.new()
	trees_group.name = "Trees"
	root.add_child(trees_group)
	trees_group.owner = root

	var rocks_group := Node3D.new()
	rocks_group.name = "ForestRocks"
	root.add_child(rocks_group)
	rocks_group.owner = root

	var logs_group := Node3D.new()
	logs_group.name = "FallenLogs"
	root.add_child(logs_group)
	logs_group.owner = root

	var rng := RandomNumberGenerator.new()
	rng.seed = 202612

	var placed_solid_pts: Array[Vector2] = []

	# 1. Place dense outer forest & moderate inner wedge trees
	var tree_count := 0
	var attempts := 0
	while tree_count < 96 and attempts < 4000:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-58.0, 58.0), rng.randf_range(-48.0, 48.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.32 or nr > 0.915:
			continue
		# Bias density toward outer perimeter ring
		if nr < 0.62 and rng.randf() > 0.42:
			continue
		if not _is_forest_spot_valid(p2, 4.7):
			continue
		if _too_close(p2, placed_solid_pts, 4.6):
			continue

		var h := _sample_island_height(p2.x, p2.y)
		var kind_roll := rng.randf()
		var scene_idx := 0
		if kind_roll > 0.72:
			scene_idx = 2 # Palm
		elif kind_roll > 0.36:
			scene_idx = 1 # Tall pine
		else:
			scene_idx = 0 # Broadleaf

		var inst: Node3D = tree_scenes[scene_idx].instantiate()
		inst.name = "Tree_%03d" % tree_count
		var sc := rng.randf_range(0.85, 1.25)
		var yaw := rng.randf_range(0.0, TAU)
		inst.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.92, 1.12), sc)), Vector3(p2.x, h - 0.08, p2.y))
		trees_group.add_child(inst)
		inst.owner = root
		placed_solid_pts.append(p2)
		tree_count += 1

	# 2. Place forest rocks/boulders
	var rock_count := 0
	attempts = 0
	while rock_count < 24 and attempts < 2000:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-56.0, 56.0), rng.randf_range(-46.0, 46.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.28 or nr > 0.91:
			continue
		if not _is_forest_spot_valid(p2, 4.7):
			continue
		if _too_close(p2, placed_solid_pts, 3.3):
			continue

		var h := _sample_island_height(p2.x, p2.y)
		var inst: Node3D = rock_scenes[rock_count % 2].instantiate()
		inst.name = "ForestRock_%02d" % rock_count
		var sc := rng.randf_range(0.75, 1.35)
		var yaw := rng.randf_range(0.0, TAU)
		inst.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.1), sc)), Vector3(p2.x, h - 0.1, p2.y))
		rocks_group.add_child(inst)
		inst.owner = root
		placed_solid_pts.append(p2)
		rock_count += 1

	# 3. Place occasional fallen logs
	var log_count := 0
	attempts = 0
	while log_count < 9 and attempts < 1500:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-50.0, 50.0), rng.randf_range(-40.0, 40.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.38 or nr > 0.88:
			continue
		if not _is_forest_spot_valid(p2, 5.4):
			continue
		if _too_close(p2, placed_solid_pts, 4.2):
			continue

		var h := _sample_island_height(p2.x, p2.y)
		var inst: Node3D = log_scene.instantiate()
		inst.name = "FallenLog_%02d" % log_count
		var sc := rng.randf_range(0.85, 1.15)
		var yaw := rng.randf_range(0.0, TAU)
		inst.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), Vector3(p2.x, h - 0.05, p2.y))
		logs_group.add_child(inst)
		inst.owner = root
		placed_solid_pts.append(p2)
		log_count += 1

	# 4. MultiMeshInstance3D: Bushes
	var bush_transforms: Array[Transform3D] = []
	attempts = 0
	while bush_transforms.size() < 150 and attempts < 3000:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-57.0, 57.0), rng.randf_range(-47.0, 47.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.25 or nr > 0.92:
			continue
		if not _is_forest_spot_valid(p2, 4.4):
			continue
		var h := _sample_island_height(p2.x, p2.y)
		var sc := rng.randf_range(0.7, 1.35)
		var yaw := rng.randf_range(0.0, TAU)
		bush_transforms.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.15), sc)), Vector3(p2.x, h - 0.06, p2.y)))

	var bush_mm := MultiMesh.new()
	bush_mm.transform_format = MultiMesh.TRANSFORM_3D
	bush_mm.mesh = bush_mesh
	bush_mm.instance_count = bush_transforms.size()
	for i in range(bush_transforms.size()):
		bush_mm.set_instance_transform(i, bush_transforms[i])
	ResourceSaver.save(bush_mm, "res://maps/real_world/resources/bush_multimesh.res")

	var bush_mmi := MultiMeshInstance3D.new()
	bush_mmi.name = "BushesMultiMesh"
	bush_mmi.multimesh = bush_mm
	bush_mmi.material_override = bush_mat
	root.add_child(bush_mmi)
	bush_mmi.owner = root

	# 5. MultiMeshInstance3D: Ground Fern/Grass Tufts
	var fern_transforms: Array[Transform3D] = []
	attempts = 0
	while fern_transforms.size() < 460 and attempts < 5000:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-57.0, 57.0), rng.randf_range(-47.0, 47.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.20 or nr > 0.92:
			continue
		if not _is_forest_spot_valid(p2, 4.0):
			continue
		var h := _sample_island_height(p2.x, p2.y)
		var sc := rng.randf_range(0.75, 1.45)
		var yaw := rng.randf_range(0.0, TAU)
		fern_transforms.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), Vector3(p2.x, h - 0.03, p2.y)))

	var fern_mm := MultiMesh.new()
	fern_mm.transform_format = MultiMesh.TRANSFORM_3D
	fern_mm.mesh = fern_mesh
	fern_mm.instance_count = fern_transforms.size()
	for i in range(fern_transforms.size()):
		fern_mm.set_instance_transform(i, fern_transforms[i])
	ResourceSaver.save(fern_mm, "res://maps/real_world/resources/fern_multimesh.res")

	var fern_mmi := MultiMeshInstance3D.new()
	fern_mmi.name = "FernsMultiMesh"
	fern_mmi.multimesh = fern_mm
	fern_mmi.material_override = fern_mat
	fern_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fern_mmi)
	fern_mmi.owner = root

	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, "res://maps/real_world/scenes/ForestVegetation.tscn")
	root.free()

	print("Generated ForestVegetation.tscn: trees=%d rocks=%d logs=%d bushes=%d ferns=%d" % [tree_count, rock_count, log_count, bush_transforms.size(), fern_transforms.size()])
	quit(0)

func _too_close(p: Vector2, existing: Array[Vector2], min_dist: float) -> bool:
	var min_sq := min_dist * min_dist
	for e in existing:
		if p.distance_squared_to(e) < min_sq:
			return true
	return false

func _is_forest_spot_valid(p: Vector2, path_buffer: float) -> bool:
	# Keep central camp clear
	if p.distance_to(Vector2(CAMP_POS.x, CAMP_POS.z)) < 11.8:
		return false
	# Keep all 5 combat clearings + perimeter props clear
	for cp in CLEARINGS:
		if p.distance_to(Vector2(cp.x, cp.z)) < 11.4:
			return false
	# Keep waterfall cliff & temple footprint clear
	if p.distance_to(Vector2(-43.0, -37.0)) < 9.5:
		return false
	if p.distance_to(Vector2(34.0, -37.5)) < 8.0:
		return false
	# Keep all 5 connecting pathways clear
	for cp in CLEARINGS:
		var seg := _dist_to_segment_2d(p, Vector2(CAMP_POS.x, CAMP_POS.z), Vector2(cp.x, cp.z))
		if seg["dist"] < path_buffer:
			return false
	return true

func _island_norm_radius(x: float, z: float) -> float:
	var angle := atan2(z, x)
	var mod := 1.0 + 0.055 * cos(angle * 3.0 + 0.4) + 0.038 * sin(angle * 5.0 - 0.8) + 0.025 * cos(angle * 2.0)
	var rx := 60.0 * mod
	var rz := 50.0 * mod
	return sqrt((x / rx) * (x / rx) + (z / rz) * (z / rz))

func _smoothstep(edge0: float, edge1: float, val: float) -> float:
	var t := clampf((val - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func _dist_to_segment_2d(p: Vector2, a: Vector2, b: Vector2) -> Dictionary:
	var ab := b - a
	var len_sq := ab.length_squared()
	var t := 0.0
	if len_sq > 0.0001:
		t = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	var closest := a + ab * t
	return {"dist": p.distance_to(closest), "t": t}

func _sample_island_height(x: float, z: float) -> float:
	var norm_r := _island_norm_radius(x, z)
	var n := _noise.get_noise_2d(x, z)
	var h := 0.95 + n * 0.85

	var p2 := Vector2(x, z)
	var d_camp := p2.distance_to(Vector2(CAMP_POS.x, CAMP_POS.z))
	var w_camp := 1.0 - _smoothstep(9.0, 16.5, d_camp)
	h = lerpf(h, CAMP_POS.y, w_camp)

	for cp in CLEARINGS:
		var d_c := p2.distance_to(Vector2(cp.x, cp.z))
		var w_c := 1.0 - _smoothstep(9.5, 15.5, d_c)
		h = lerpf(h, cp.y, w_c)

	for cp in CLEARINGS:
		var seg := _dist_to_segment_2d(p2, Vector2(CAMP_POS.x, CAMP_POS.z), Vector2(cp.x, cp.z))
		var d_seg: float = seg["dist"]
		var t_seg: float = seg["t"]
		if d_seg < 7.0:
			var path_h := lerpf(CAMP_POS.y, cp.y, _smoothstep(0.0, 1.0, t_seg))
			var w_p := (1.0 - _smoothstep(2.6, 7.0, d_seg)) * 0.9
			h = lerpf(h, path_h, w_p)

	var bank_blend := _smoothstep(0.93, 1.07, norm_r)
	h = lerpf(h, -2.0, bank_blend)
	return h
