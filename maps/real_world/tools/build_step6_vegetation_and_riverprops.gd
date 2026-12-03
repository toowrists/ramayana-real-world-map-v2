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

	_build_forest_vegetation()
	_build_riverbank_props()
	_build_shoreline_fences()

	print("Step 6 vegetation, riverbank props, and shoreline fences generated.")
	quit(0)

func _build_forest_vegetation() -> void:
	var tree_scenes := [
		load("res://maps/real_world/assets/vegetation/TreeBroadleaf.tscn") as PackedScene,
		load("res://maps/real_world/assets/vegetation/TreeBroadleafWarm.tscn") as PackedScene,
		load("res://maps/real_world/assets/vegetation/TreeTallPine.tscn") as PackedScene,
		load("res://maps/real_world/assets/vegetation/TreePalm.tscn") as PackedScene,
		load("res://maps/real_world/assets/vegetation/TreeHeroBanyan.tscn") as PackedScene,
	]
	var rock_scenes := [
		load("res://maps/real_world/assets/rocks/RockBoulderA.tscn") as PackedScene,
		load("res://maps/real_world/assets/rocks/RockBoulderB.tscn") as PackedScene,
	]
	var log_scene := load("res://maps/real_world/assets/props/FallenLog.tscn") as PackedScene

	var bush_mesh := load("res://maps/real_world/meshes/bush_cluster_mesh.res") as ArrayMesh
	var fern_mesh := load("res://maps/real_world/meshes/fern_tuft_mesh.res") as ArrayMesh
	var tree_broad_mesh := load("res://maps/real_world/meshes/tree_broadleaf_mesh.res") as ArrayMesh
	var tree_palm_mesh := load("res://maps/real_world/meshes/tree_palm_mesh.res") as ArrayMesh
	var tree_pine_mesh := load("res://maps/real_world/meshes/tree_tall_pine_mesh.res") as ArrayMesh

	var bush_mat := load("res://maps/real_world/materials/mat_bush_muted.tres") as Material
	var fern_mat := load("res://maps/real_world/materials/mat_foliage_warm.tres") as Material
	var bark_mat := load("res://maps/real_world/materials/mat_tree_bark.tres") as Material
	var leaf_mid := load("res://maps/real_world/materials/mat_foliage_mid.tres") as Material
	var leaf_warm := load("res://maps/real_world/materials/mat_foliage_warm.tres") as Material
	var leaf_dark := load("res://maps/real_world/materials/mat_foliage_dark.tres") as Material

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
	rng.seed = 202616
	var placed_solid_pts: Array[Vector2] = []

	# 1. Playable Island Trees (112 varied trees)
	var tree_count := 0
	var attempts := 0
	while tree_count < 112 and attempts < 5000:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-58.0, 58.0), rng.randf_range(-48.0, 48.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.30 or nr > 0.915:
			continue
		if nr < 0.58 and rng.randf() > 0.45:
			continue
		if not _is_forest_spot_valid(p2, 4.7):
			continue
		if _too_close(p2, placed_solid_pts, 4.3):
			continue

		var h := _sample_island_height(p2.x, p2.y)
		var roll := rng.randf()
		var idx := 0
		if nr > 0.78 and roll > 0.62:
			idx = 3 # Palms more common near riverbanks
		elif roll > 0.92 and nr < 0.80:
			idx = 4 # Occasional spreading Hero Banyan
		elif roll > 0.64:
			idx = 2 # Tall pine
		elif roll > 0.32:
			idx = 1 # Warm green broadleaf
		else:
			idx = 0 # Mid green broadleaf

		var inst: Node3D = tree_scenes[idx].instantiate()
		inst.name = "Tree_%03d" % tree_count
		var sc := rng.randf_range(0.84, 1.24) if idx != 4 else rng.randf_range(0.88, 1.08)
		var yaw := rng.randf_range(0.0, TAU)
		inst.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.92, 1.14), sc)), Vector3(p2.x, h - 0.08, p2.y))
		trees_group.add_child(inst)
		inst.owner = root
		placed_solid_pts.append(p2)
		tree_count += 1

	# 2. Forest Rocks (28)
	var rock_count := 0
	attempts = 0
	while rock_count < 28 and attempts < 2200:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-56.0, 56.0), rng.randf_range(-46.0, 46.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.28 or nr > 0.91:
			continue
		if not _is_forest_spot_valid(p2, 4.7):
			continue
		if _too_close(p2, placed_solid_pts, 3.2):
			continue

		var h := _sample_island_height(p2.x, p2.y)
		var inst: Node3D = rock_scenes[rock_count % 2].instantiate()
		inst.name = "ForestRock_%02d" % rock_count
		var sc := rng.randf_range(0.72, 1.32)
		var yaw := rng.randf_range(0.0, TAU)
		inst.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.12), sc)), Vector3(p2.x, h - 0.1, p2.y))
		rocks_group.add_child(inst)
		inst.owner = root
		placed_solid_pts.append(p2)
		rock_count += 1

	# 3. Fallen Logs (10)
	var log_count := 0
	attempts = 0
	while log_count < 10 and attempts < 1800:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-50.0, 50.0), rng.randf_range(-40.0, 40.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.36 or nr > 0.88:
			continue
		if not _is_forest_spot_valid(p2, 5.4):
			continue
		if _too_close(p2, placed_solid_pts, 4.0):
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

	# 4. Playable Island MultiMesh Bushes (220) & Ferns (620)
	var bush_xforms: Array[Transform3D] = []
	attempts = 0
	while bush_xforms.size() < 220 and attempts < 4000:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-58.0, 58.0), rng.randf_range(-48.0, 48.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.22 or nr > 0.92:
			continue
		if not _is_forest_spot_valid(p2, 4.4):
			continue
		var h := _sample_island_height(p2.x, p2.y)
		var sc := rng.randf_range(0.95, 1.65)
		bush_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.2), sc)), Vector3(p2.x, h - 0.06, p2.y)))

	var fern_xforms: Array[Transform3D] = []
	attempts = 0
	while fern_xforms.size() < 620 and attempts < 6000:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-58.0, 58.0), rng.randf_range(-48.0, 48.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.18 or nr > 0.92:
			continue
		if not _is_forest_spot_valid(p2, 4.0):
			continue
		var h := _sample_island_height(p2.x, p2.y)
		var sc := rng.randf_range(0.75, 1.5)
		fern_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc)), Vector3(p2.x, h - 0.03, p2.y)))

	_add_multimesh_node(root, "BushesMultiMesh", bush_mesh, bush_xforms, [bush_mat], true, "res://maps/real_world/resources/bush_multimesh.tres")
	_add_multimesh_node(root, "FernsMultiMesh", fern_mesh, fern_xforms, [fern_mat], false, "res://maps/real_world/resources/fern_multimesh.tres")

	# 5. Outer Valley & Lower Mountain Slope Visual Vegetation (outside river, single-surface MultiMeshes)
	var outer_broad: Array[Transform3D] = []
	var outer_warm: Array[Transform3D] = []
	var outer_pine: Array[Transform3D] = []
	var outer_palm: Array[Transform3D] = []
	var outer_bush: Array[Transform3D] = []

	for i in range(650):
		var a := rng.randf_range(0.0, TAU)
		var e := _edge_point_at_angle(a)
		var r_min := _outer_river_scale(a) + 0.03
		# Place along outer riverbank edge (r_min..r_min+0.12) AND outer valley slope beyond cliffs (1.68..2.45)
		var use_bank := (i % 3 == 0)
		var s := rng.randf_range(r_min, r_min + 0.11) if use_bank else rng.randf_range(1.68, 2.45)
		var px := e.x * s
		var pz := e.y * s
		var py := _sample_outer_valley_height(a, s, px, pz)
		if py < 0.15 or py > 11.5:
			continue
		var sc := rng.randf_range(0.95, 1.48)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc)), Vector3(px, py - 0.12, pz))
		var r := rng.randf()
		if use_bank and r > 0.35:
			outer_palm.append(xf)
		elif r > 0.72:
			outer_pine.append(xf)
		elif r > 0.35:
			outer_warm.append(xf)
		else:
			outer_broad.append(xf)

	for i in range(360):
		var a := rng.randf_range(0.0, TAU)
		var e := _edge_point_at_angle(a)
		var r_min := _outer_river_scale(a) + 0.02
		var use_bank := (i % 2 == 0)
		var s := rng.randf_range(r_min, r_min + 0.12) if use_bank else rng.randf_range(1.66, 2.40)
		var px := e.x * s
		var pz := e.y * s
		var py := _sample_outer_valley_height(a, s, px, pz)
		if py < 0.15 or py > 11.5:
			continue
		var sc := rng.randf_range(0.95, 1.75)
		outer_bush.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc)), Vector3(px, py - 0.08, pz)))

	var outer_group := Node3D.new()
	outer_group.name = "OuterSlopeVegetation"
	root.add_child(outer_group)
	outer_group.owner = root

	_add_tree_multimesh_pair(outer_group, "OuterBroadleaf", tree_broad_mesh, outer_broad, bark_mat, leaf_mid, root)
	_add_tree_multimesh_pair(outer_group, "OuterWarm", tree_broad_mesh, outer_warm, bark_mat, leaf_warm, root)
	_add_tree_multimesh_pair(outer_group, "OuterPine", tree_pine_mesh, outer_pine, bark_mat, leaf_dark, root)
	_add_tree_multimesh_pair(outer_group, "OuterPalm", tree_palm_mesh, outer_palm, bark_mat, leaf_mid, root)
	_add_multimesh_node(outer_group, "OuterBushes", bush_mesh, outer_bush, [bush_mat], false, "res://maps/real_world/resources/outer_bush_mm.tres", root)

	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, "res://maps/real_world/scenes/ForestVegetation.tscn")
	root.free()

	print("Playable Forest: trees=%d rocks=%d logs=%d bushes=%d ferns=%d | Outer: trees=%d bushes=%d" % [
		tree_count, rock_count, log_count, bush_xforms.size(), fern_xforms.size(),
		outer_broad.size() + outer_warm.size() + outer_pine.size() + outer_palm.size(), outer_bush.size()
	])

func _extract_surface_mesh(src: ArrayMesh, surf_idx: int) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(surf_idx))
	return m

func _add_tree_multimesh_pair(parent: Node, base_name: String, src_mesh: ArrayMesh, xforms: Array[Transform3D], bark_mat: Material, leaf_mat: Material, owner_node: Node) -> void:
	var trunk_mesh := _extract_surface_mesh(src_mesh, 0)
	var crown_mesh := _extract_surface_mesh(src_mesh, 1)
	var trunk_mesh_path := "res://maps/real_world/meshes/%s_trunk_mm.res" % base_name.to_lower()
	var crown_mesh_path := "res://maps/real_world/meshes/%s_crown_mm.res" % base_name.to_lower()
	ResourceSaver.save(trunk_mesh, trunk_mesh_path)
	ResourceSaver.save(crown_mesh, crown_mesh_path)
	var saved_trunk := load(trunk_mesh_path) as Mesh
	var saved_crown := load(crown_mesh_path) as Mesh
	_add_multimesh_node(parent, base_name + "Trunks", saved_trunk, xforms, [bark_mat], false, "res://maps/real_world/resources/%s_trunks_mm.tres" % base_name.to_lower(), owner_node)
	_add_multimesh_node(parent, base_name + "Crowns", saved_crown, xforms, [leaf_mat], true, "res://maps/real_world/resources/%s_crowns_mm.tres" % base_name.to_lower(), owner_node)

func _add_multimesh_node(parent: Node, node_name: String, mesh_res: Mesh, xforms: Array[Transform3D], mats: Array[Material], shadows: bool, save_path: String, owner_node: Node = null) -> void:
	# Write .tres text MultiMesh with explicit buffer PackedFloat32Array so --headless RendererDummy never strips transforms!
	var mesh_path := mesh_res.resource_path
	var floats := PackedStringArray()
	var min_p := Vector3(1e9, 1e9, 1e9)
	var max_p := Vector3(-1e9, -1e9, -1e9)
	for xf in xforms:
		var b := xf.basis
		var o := xf.origin
		min_p = min_p.min(o - Vector3(4.0, 4.0, 4.0))
		max_p = max_p.max(o + Vector3(4.0, 10.0, 4.0))
		floats.append("%.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f, %.5f" % [
			b.x.x, b.y.x, b.z.x, o.x,
			b.x.y, b.y.y, b.z.y, o.y,
			b.x.z, b.y.z, b.z.z, o.z
		])
	var aabb := AABB(min_p, max_p - min_p) if xforms.size() > 0 else AABB()
	var tres_text := """[gd_resource type="MultiMesh" format=3]

[ext_resource type="ArrayMesh" path="%s" id="1_mesh"]

[resource]
transform_format = 1
custom_aabb = AABB(%.3f, %.3f, %.3f, %.3f, %.3f, %.3f)
instance_count = %d
mesh = ExtResource("1_mesh")
buffer = PackedFloat32Array(%s)
""" % [mesh_path, aabb.position.x, aabb.position.y, aabb.position.z, aabb.size.x, aabb.size.y, aabb.size.z, xforms.size(), ", ".join(floats)]
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	f.store_string(tres_text)
	f.close()

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = load(save_path) as MultiMesh
	mmi.material_override = mats[0]
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	mmi.owner = owner_node if owner_node != null else parent

func _build_riverbank_props() -> void:
	var rock_a_mesh := load("res://maps/real_world/meshes/rock_boulder_a_mesh.res") as ArrayMesh
	var rock_b_mesh := load("res://maps/real_world/meshes/rock_boulder_b_mesh.res") as ArrayMesh
	var rock_mat := load("res://maps/real_world/materials/mat_stone_aged.tres") as Material
	var foam_mat := load("res://maps/real_world/materials/mat_water_foam.tres") as Material

	var root := Node3D.new()
	root.name = "RiverbankDetails"

	var rng := RandomNumberGenerator.new()
	rng.seed = 4422

	# Riverbank boulders along inner shoreline edge (outside InvisiblePerimeterWalls) and outer river bends
	var rock_a_xf: Array[Transform3D] = []
	var rock_b_xf: Array[Transform3D] = []
	for i in range(36):
		var a := (float(i) / 36.0) * TAU + rng.randf_range(-0.04, 0.04)
		var e := _edge_point_at_angle(a)
		var is_inner := (i % 2 == 0)
		var s := 1.015 if is_inner else (_outer_river_scale(a) - 0.03)
		var sc := rng.randf_range(0.95, 1.9)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.7, 1.1), sc)), Vector3(e.x * s, -0.55, e.y * s))
		if i % 3 == 0:
			rock_a_xf.append(xf)
		else:
			rock_b_xf.append(xf)

	_add_multimesh_node(root, "RiverbankRocksA", rock_a_mesh, rock_a_xf, [rock_mat], true, "res://maps/real_world/resources/river_rocks_a_mm.tres", root)
	_add_multimesh_node(root, "RiverbankRocksB", rock_b_mesh, rock_b_xf, [rock_mat], true, "res://maps/real_world/resources/river_rocks_b_mm.tres", root)

	# 4 stepped white-water rapid boulder & foam clusters across W and E river bends
	var rapid_angles := [0.22, -0.38, PI - 0.25, PI + 0.38]
	for idx in range(rapid_angles.size()):
		var a: float = rapid_angles[idx]
		var e := _edge_point_at_angle(a)
		var out_dir := Vector3(cos(a), 0.0, sin(a)).normalized()
		var tangent := Vector3(-sin(a), 0.0, cos(a)).normalized()
		for k in range(5):
			var frac := lerpf(1.03, _outer_river_scale(a) - 0.04, float(k) / 4.0)
			var pos := Vector3(e.x * frac, -0.32, e.y * frac) + tangent * rng.randf_range(-1.4, 1.4)
			var foam := MeshInstance3D.new()
			foam.name = "RiverRapidFoam_%02d_%d" % [idx, k]
			var cyl := CylinderMesh.new()
			cyl.top_radius = rng.randf_range(1.4, 2.3)
			cyl.bottom_radius = cyl.top_radius + 0.45
			cyl.height = 0.14
			cyl.radial_segments = 7
			foam.mesh = cyl
			foam.material_override = foam_mat
			foam.transform = Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)), pos)
			root.add_child(foam)
			foam.owner = root

			if k % 2 == 1:
				var rb := MeshInstance3D.new()
				rb.name = "RiverRapidRock_%02d_%d" % [idx, k]
				rb.mesh = rock_b_mesh
				rb.material_override = rock_mat
				var sc := rng.randf_range(0.85, 1.45)
				rb.transform = Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * 0.85, sc)), pos + Vector3(0.0, -0.18, 0.0) + out_dir * 0.3)
				root.add_child(rb)
				rb.owner = root

	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, "res://maps/real_world/scenes/RiverbankDetails.tscn")
	root.free()

func _build_shoreline_fences() -> void:
	var fence_scene := load("res://maps/real_world/assets/props/WoodenFence.tscn") as PackedScene
	var root := Node3D.new()
	root.name = "ShorelineFences"

	# Place wooden rail fence arcs along SW, W, SE, E inner riverbanks (outside arenas, inside perimeter wall)
	var fence_arcs := [
		[-1.95, -1.78], # SW bank
		[2.32, 2.58],   # SW-W flank
		[0.42, 0.72],   # SE flank
		[1.18, 1.38],   # S-SE bank
	]
	var f_idx := 0
	for arc in fence_arcs:
		var a0: float = arc[0]
		var a1: float = arc[1]
		var steps := 4
		for s in range(steps):
			var a := lerpf(a0, a1, float(s) / float(steps - 1))
			var e := _edge_point_at_angle(a) * 0.935
			var h := _sample_island_height(e.x, e.y)
			if h < 0.25:
				continue
			var p2 := Vector2(e.x, e.y)
			if not _is_forest_spot_valid(p2, 4.5):
				continue
			var tangent := Vector2(-sin(a), cos(a)).normalized()
			var yaw := atan2(tangent.x, tangent.y) - PI * 0.5
			var inst: Node3D = fence_scene.instantiate()
			inst.name = "ShoreFence_%02d" % f_idx
			inst.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(e.x, h - 0.04, e.y))
			root.add_child(inst)
			inst.owner = root
			f_idx += 1

	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, "res://maps/real_world/scenes/ShorelineFences.tscn")
	root.free()

func _sample_outer_valley_height(angle: float, s: float, px: float, pz: float) -> float:
	var r_start := _outer_river_scale(angle) - 0.08
	var u := clampf(pow((s - r_start) / (2.75 - r_start), 1.0 / 1.18), 0.0, 1.0)
	if u <= 0.08:
		return -2.0
	var north_bias := clampf((-sin(angle) + 0.35) * 0.75, 0.0, 1.0)
	var base_h := lerpf(0.6, 5.5, _smoothstep(0.14, 0.75, u))
	var n := _noise.get_noise_2d(px * 0.8, pz * 0.8)
	var py := base_h + north_bias * lerpf(0.0, 11.5, _smoothstep(0.35, 1.0, u)) + n * 1.8
	if u < 0.16:
		py = lerpf(-2.0, py, _smoothstep(0.08, 0.16, u))
	return py

func _edge_point_at_angle(angle: float) -> Vector2:
	var mod := 1.0 + 0.055 * cos(angle * 3.0 + 0.4) + 0.038 * sin(angle * 5.0 - 0.8) + 0.025 * cos(angle * 2.0)
	return Vector2(cos(angle) * 60.0 * mod, sin(angle) * 50.0 * mod)

func _outer_river_scale(angle: float) -> float:
	return 1.29 + 0.085 * sin(angle * 4.0 + 0.6) + 0.055 * cos(angle * 7.0 - 0.9) + 0.04 * sin(angle * 2.0 + 1.1)

func _too_close(p: Vector2, existing: Array[Vector2], min_dist: float) -> bool:
	var min_sq := min_dist * min_dist
	for e in existing:
		if p.distance_squared_to(e) < min_sq:
			return true
	return false

func _is_forest_spot_valid(p: Vector2, path_buffer: float) -> bool:
	if p.distance_to(Vector2(CAMP_POS.x, CAMP_POS.z)) < 11.8:
		return false
	for cp in CLEARINGS:
		if p.distance_to(Vector2(cp.x, cp.z)) < 11.4:
			return false
	if p.distance_to(Vector2(-43.0, -37.0)) < 9.8:
		return false
	if p.distance_to(Vector2(34.0, -37.5)) < 8.4:
		return false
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
