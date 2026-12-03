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
const MESH_DIR := "res://maps/real_world/meshes/imported"
const MAT_DIR := "res://maps/real_world/materials"
const RES_DIR := "res://maps/real_world/resources"

# Fast 2D hash grid for exact triangle surface intersection against IslandGround, OuterValleyFloor & MountainPerimeter
var _island_grid := {}
var _outer_grid := {}
var _mtn_grid := {}
const CELL := 6.0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	await _index_terrain_meshes()
	await _rebuild_dense_forest()
	await _upgrade_dense_riverbank_rocks()
	print("5x clustered GLB forest, boulders, stones, fallen logs, and dense undergrowth built successfully.")
	quit(0)

# --- 1. Exact Terrain Mesh Height & Normal Sampler ---

func _index_mesh_into_grid(mi: MeshInstance3D, grid: Dictionary) -> void:
	var xf := mi.global_transform
	var faces: PackedVector3Array = mi.mesh.get_faces()
	var tcnt := faces.size() / 3
	for t in range(tcnt):
		var v0 := xf * faces[t * 3]
		var v1 := xf * faces[t * 3 + 1]
		var v2 := xf * faces[t * 3 + 2]
		var minx := floori(minf(v0.x, minf(v1.x, v2.x)) / CELL)
		var maxx := floori(maxf(v0.x, maxf(v1.x, v2.x)) / CELL)
		var minz := floori(minf(v0.z, minf(v1.z, v2.z)) / CELL)
		var maxz := floori(maxf(v0.z, maxf(v1.z, v2.z)) / CELL)
		var tri := [v0, v1, v2]
		for cx in range(minx, maxx + 1):
			for cz in range(minz, maxz + 1):
				var key := Vector2i(cx, cz)
				if not grid.has(key):
					grid[key] = []
				(grid[key] as Array).append(tri)

func _index_terrain_meshes() -> void:
	var rw := (load("res://maps/real_world/RealWorld.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(rw)
	var ig := rw.get_node("Terrain/IslandGround/MeshInstance3D") as MeshInstance3D
	var ov := rw.get_node("Terrain/OuterValleyFloor") as MeshInstance3D
	_index_mesh_into_grid(ig, _island_grid)
	_index_mesh_into_grid(ov, _outer_grid)
	var mp := rw.get_node_or_null("Boundaries/MountainPerimeter")
	if mp:
		_index_node_meshes(mp, _mtn_grid)
	print("Indexed terrain grids: island=%d outer=%d mtn=%d" % [_island_grid.size(), _outer_grid.size(), _mtn_grid.size()])
	rw.queue_free()
	await process_frame

func _index_node_meshes(n: Node, grid: Dictionary) -> void:
	if n is MeshInstance3D:
		_index_mesh_into_grid(n as MeshInstance3D, grid)
	for c in n.get_children():
		_index_node_meshes(c, grid)

func _query_grid(grid: Dictionary, x: float, z: float) -> Dictionary:
	var key := Vector2i(floori(x / CELL), floori(z / CELL))
	if not grid.has(key):
		return {"hit": false, "y": 0.0, "ny": 0.0}
	var ray_o := Vector3(x, 120.0, z)
	var tris: Array = grid[key]
	var best_y := -1e9
	var best_ny := 1.0
	var found := false
	for tri in tris:
		var res = Geometry3D.ray_intersects_triangle(ray_o, Vector3.DOWN, tri[0], tri[1], tri[2])
		if res != null:
			var pt := res as Vector3
			if pt.y > best_y:
				best_y = pt.y
				var n: Vector3 = ((tri[1] as Vector3) - (tri[0] as Vector3)).cross((tri[2] as Vector3) - (tri[0] as Vector3)).normalized()
				if n.y < 0.0:
					n = -n
				best_ny = n.y
				found = true
	return {"hit": found, "y": best_y, "ny": best_ny}

# --- 2. Island Shape & Clearance Rules ---

func _island_norm_radius(x: float, z: float) -> float:
	var angle := atan2(z, x)
	var mod := 1.0 + 0.055 * cos(angle * 3.0 + 0.4) + 0.038 * sin(angle * 5.0 - 0.8) + 0.025 * cos(angle * 2.0)
	return sqrt((x / (60.0 * mod)) * (x / (60.0 * mod)) + (z / (50.0 * mod)) * (z / (50.0 * mod)))

func _dist_to_seg_2d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var lsq := ab.length_squared()
	var t := clampf((p - a).dot(ab) / maxf(lsq, 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _is_clear_of_gameplay(p: Vector2, path_buf: float, arena_r: float = 11.2, camp_r: float = 12.6) -> bool:
	if p.distance_to(Vector2(CAMP_POS.x, CAMP_POS.z)) < camp_r:
		return false
	for cp in CLEARINGS:
		if p.distance_to(Vector2(cp.x, cp.z)) < arena_r:
			return false
	if p.distance_to(Vector2(-43.4, -37.2)) < 10.4:
		return false # Northwest waterfall glade + cliff + pool
	if p.distance_to(Vector2(31.5, -36.5)) < 11.4:
		return false # Northeast temple complex
	if p.distance_to(Vector2(29.8, -30.5)) < 7.2:
		return false # Temple stair approach
	if _dist_to_seg_2d(p, Vector2(CAMP_POS.x, CAMP_POS.z), Vector2(30.2, -33.5)) < path_buf + 0.5:
		return false
	for cp in CLEARINGS:
		if _dist_to_seg_2d(p, Vector2(CAMP_POS.x, CAMP_POS.z), Vector2(cp.x, cp.z)) < path_buf:
			return false
	return true

func _is_flat_ground(grid: Dictionary, p2: Vector2, rad: float, min_ny: float, min_y: float, max_y: float, max_drop: float) -> Dictionary:
	var q := _query_grid(grid, p2.x, p2.y)
	if not q["hit"] or q["ny"] < min_ny or q["y"] < min_y or q["y"] > max_y:
		return {"ok": false}
	var lo_y: float = q["y"]
	for off in [Vector2(rad, 0), Vector2(-rad, 0), Vector2(0, rad), Vector2(0, -rad)]:
		var qo := _query_grid(grid, p2.x + off.x, p2.y + off.y)
		if not qo["hit"] or absf(qo["y"] - q["y"]) > max_drop:
			return {"ok": false}
		lo_y = minf(lo_y, qo["y"])
	return {"ok": true, "y": q["y"], "min_y": lo_y}

func _is_free_of_trunks(p: Vector2, trunks: Array, min_sep: float) -> bool:
	var msq := min_sep * min_sep
	for tr in trunks:
		if p.distance_squared_to(tr) < msq:
			return false
	return true

# --- 3. MultiMesh Writer Helper ---

func _save_mm(parent: Node, node_name: String, mesh_path: String, xforms: Array[Transform3D], mat: Material, save_path: String, vis_end: float, lod_bias: float, owner_node: Node, pad_min: Vector3 = Vector3(3.5, 2.0, 3.5), pad_max: Vector3 = Vector3(3.5, 11.0, 3.5)) -> void:
	var floats := PackedStringArray()
	var min_p := Vector3(1e9, 1e9, 1e9)
	var max_p := Vector3(-1e9, -1e9, -1e9)
	for xf in xforms:
		var b := xf.basis
		var o := xf.origin
		min_p = min_p.min(o - pad_min)
		max_p = max_p.max(o + pad_max)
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
	mmi.multimesh = ResourceLoader.load(save_path, "MultiMesh", ResourceLoader.CACHE_MODE_IGNORE) as MultiMesh
	mmi.material_override = mat
	mmi.lod_bias = lod_bias
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		mmi.visibility_range_end = vis_end
		mmi.visibility_range_end_margin = 8.0
	parent.add_child(mmi)
	mmi.owner = owner_node

func _save_chunked_mm(parent: Node, base_name: String, mesh_path: String, xforms: Array[Transform3D], mat: Material, res_prefix: String, vis_end: float, lod_bias: float, grid_n: int, half_ext: Vector2, owner_node: Node, pad_min: Vector3 = Vector3(3.5, 2.0, 3.5), pad_max: Vector3 = Vector3(3.5, 11.0, 3.5)) -> void:
	var buckets := {}
	for xf in xforms:
		var gx := clampi(int(floor((xf.origin.x + half_ext.x) / (2.0 * half_ext.x) * float(grid_n))), 0, grid_n - 1)
		var gz := clampi(int(floor((xf.origin.z + half_ext.y) / (2.0 * half_ext.y) * float(grid_n))), 0, grid_n - 1)
		var key := Vector2i(gx, gz)
		if not buckets.has(key):
			var arr: Array[Transform3D] = []
			buckets[key] = arr
		(buckets[key] as Array[Transform3D]).append(xf)

	for key in buckets:
		var chunk_xfs: Array[Transform3D] = buckets[key]
		if chunk_xfs.is_empty(): continue
		var suffix := "_%d_%d" % [key.x, key.y]
		_save_mm(parent, base_name + suffix, mesh_path, chunk_xfs, mat, res_prefix + suffix + ".tres", vis_end, lod_bias, owner_node, pad_min, pad_max)

func _read_mm_backup(backup_file: String) -> Array[Transform3D]:
	var path := "res://maps/real_world/backups_pre_upgrade/resources/" + backup_file
	var txt := FileAccess.get_file_as_string(path)
	var tag := "buffer = PackedFloat32Array("
	var sidx := txt.find(tag)
	if sidx < 0: return []
	var start := sidx + tag.length()
	var end := txt.find(")", start)
	var parts := txt.substr(start, end - start).split(",")
	var cnt := parts.size() / 12
	var res: Array[Transform3D] = []; res.resize(cnt)
	for i in range(cnt):
		var k := i * 12
		var bx := Vector3(parts[k].to_float(), parts[k + 4].to_float(), parts[k + 8].to_float())
		var by := Vector3(parts[k + 1].to_float(), parts[k + 5].to_float(), parts[k + 9].to_float())
		var bz := Vector3(parts[k + 2].to_float(), parts[k + 6].to_float(), parts[k + 10].to_float())
		var o := Vector3(parts[k + 3].to_float(), parts[k + 7].to_float(), parts[k + 11].to_float())
		res[i] = Transform3D(Basis(bx, by, bz), o)
	return res

# --- 4. Rebuild ForestVegetation.tscn with 5x Clustered Density & Boulders ---

func _rebuild_dense_forest() -> void:
	var old_ps := load("res://maps/real_world/scenes/ForestVegetation.tscn") as PackedScene
	var old_inst := old_ps.instantiate()

	var root := Node3D.new()
	root.name = "ForestVegetation"

	var trees_group := Node3D.new(); trees_group.name = "Trees"; root.add_child(trees_group); trees_group.owner = root
	var rocks_group := Node3D.new(); rocks_group.name = "ForestRocks"; root.add_child(rocks_group); rocks_group.owner = root
	var logs_group := Node3D.new(); logs_group.name = "FallenLogs"; root.add_child(logs_group); logs_group.owner = root

	var sc_broad := load("res://maps/real_world/assets/vegetation/TreeBroadleaf.tscn") as PackedScene
	var sc_broad_w := load("res://maps/real_world/assets/vegetation/TreeBroadleafWarm.tscn") as PackedScene
	var sc_fir_a := load("res://maps/real_world/assets/vegetation/TreeFirA.tscn") as PackedScene
	var sc_fir_b := load("res://maps/real_world/assets/vegetation/TreeFirB.tscn") as PackedScene
	var sc_fir_c := load("res://maps/real_world/assets/vegetation/TreeFirC.tscn") as PackedScene
	var sc_quiver := load("res://maps/real_world/assets/vegetation/TreeQuiver.tscn") as PackedScene
	var sc_banyan := load("res://maps/real_world/assets/vegetation/TreeHeroBanyan.tscn") as PackedScene

	var occupied_trunks: Array[Vector2] = []
	var occupied_rocks: Array[Vector2] = []

	# 4A. Preserve & Diversify All 112 Hero Trees (Tree_000..111) with ZERO Old Low-Poly Palms!
	var fir_scenes := [sc_fir_a, sc_fir_b, sc_fir_c]
	var t_idx := 0
	for child in old_inst.get_node("Trees").get_children():
		var src_file := child.scene_file_path.get_file()
		var target_ps: PackedScene = sc_broad
		if src_file == "TreeHeroBanyan.tscn":
			target_ps = sc_banyan # Upgraded multi-stem GLB Banyan!
		elif src_file == "TreePalm.tscn":
			target_ps = sc_broad_w if (t_idx % 3 == 0) else (fir_scenes[t_idx % 3] if (t_idx % 2 == 0) else sc_broad) # Replace old palm slots with natural forest species
		else:
			# Natural species mix across remaining hero slots (Tree_000 stays broadleaf for test parity)
			var mod := t_idx % 10
			if t_idx == 0:
				target_ps = sc_broad
			elif mod in [2, 5, 8]:
				target_ps = fir_scenes[t_idx % 3]
			elif mod in [3, 7]:
				target_ps = sc_broad_w
			elif t_idx % 25 == 19:
				target_ps = sc_quiver
			else:
				target_ps = sc_broad

		var inst := target_ps.instantiate() as Node3D
		inst.name = child.name
		inst.transform = (child as Node3D).transform
		trees_group.add_child(inst)
		inst.owner = root
		occupied_trunks.append(Vector2(inst.position.x, inst.position.z))
		t_idx += 1

	# Preserve existing ForestRocks (28) & FallenLogs (10)
	for child in old_inst.get_node("ForestRocks").get_children():
		var dup := (load(child.scene_file_path) as PackedScene).instantiate() as Node3D
		dup.name = child.name
		dup.transform = (child as Node3D).transform
		rocks_group.add_child(dup); dup.owner = root
		occupied_rocks.append(Vector2(dup.position.x, dup.position.z))

	var sc_log := load("res://maps/real_world/assets/props/FallenLog.tscn") as PackedScene
	for child in old_inst.get_node("FallenLogs").get_children():
		var dup := sc_log.instantiate() as Node3D
		dup.name = child.name
		dup.transform = (child as Node3D).transform
		logs_group.add_child(dup); dup.owner = root
		occupied_rocks.append(Vector2(dup.position.x, dup.position.z))

	# Also add Arena3 WestHeroBanyan location to occupied trunks
	occupied_trunks.append(Vector2(-50.2, -7.8))

	# 4B. Generate ~82 Independent Forest Grove Centers + ~468 Clustered Inner Trees (Total Inner ~580 = 5.1x!)
	var rng := RandomNumberGenerator.new(); rng.seed = 20261203
	var groves := []
	var attempts := 0

	# First explicitly seed 24 pathside & clearing-rim anchor groves so paths feel deeply bordered!
	for cp in CLEARINGS:
		for k in range(5):
			var seg_t := rng.randf_range(0.24, 0.85)
			var base := Vector2(CAMP_POS.x, CAMP_POS.z).lerp(Vector2(cp.x, cp.z), seg_t)
			var dir := (Vector2(cp.x, cp.z) - Vector2(CAMP_POS.x, CAMP_POS.z)).normalized()
			var perp := Vector2(-dir.y, dir.x) * (1.0 if k % 2 == 0 else -1.0)
			var g_pos := base + perp * rng.randf_range(5.8, 9.2)
			if _island_norm_radius(g_pos.x, g_pos.y) <= 0.92 and _is_clear_of_gameplay(g_pos, 4.7, 11.4, 12.8):
				groves.append({"pos": g_pos, "rad": rng.randf_range(3.6, 5.8), "biome": rng.randi() % 3, "count": rng.randi_range(4, 6)})

	while groves.size() < 92 and attempts < 4000:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-57.0, 57.0), rng.randf_range(-47.0, 47.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.24 or nr > 0.94: continue
		if not _is_clear_of_gameplay(p2, 4.3, 11.3, 12.7): continue
		var q := _query_grid(_island_grid, p2.x, p2.y)
		if not q["hit"] or q["y"] < 0.48 or q["ny"] < 0.72: continue
		# Biome: 0=Broadleaf thicket, 1=Pine+Broadleaf stand, 2=Mixed warm+boulder, 3=River Quiver edge
		var b_type := 3 if (nr > 0.82) else (rng.randi() % 3)
		var g_count := rng.randi_range(5, 8) if rng.randf() < 0.6 else rng.randi_range(3, 5)
		groves.append({"pos": p2, "rad": rng.randf_range(3.8, 7.2), "biome": b_type, "count": g_count})

	var in_broad_xf: Array[Transform3D] = []
	var in_warm_xf: Array[Transform3D] = []
	var in_fir_xf: Array[Transform3D] = []
	var in_quiv_xf: Array[Transform3D] = []

	var inner_colliders := StaticBody3D.new()
	inner_colliders.name = "InnerForestTreeColliders"
	inner_colliders.collision_layer = 8
	inner_colliders.collision_mask = 0
	root.add_child(inner_colliders); inner_colliders.owner = root

	var inner_target := 468
	var inner_added := 0
	var inner_col_idx := 0

	var try_add_inner_tree := func(pos2: Vector2, sp_type: int) -> bool:
		var nr := _island_norm_radius(pos2.x, pos2.y)
		if nr < 0.22 or nr > 0.955: return false
		if not _is_clear_of_gameplay(pos2, 4.55, 11.2, 12.6): return false
		if not _is_free_of_trunks(pos2, occupied_trunks, 2.05): return false
		if not _is_free_of_trunks(pos2, occupied_rocks, 1.35): return false
		var q := _query_grid(_island_grid, pos2.x, pos2.y)
		if not q["hit"] or q["y"] < 0.42 or q["ny"] < 0.70: return false

		occupied_trunks.append(pos2)
		var yaw := rng.randf_range(0.0, TAU)
		var lean_x := rng.randf_range(-0.055, 0.055)
		var lean_z := rng.randf_range(-0.055, 0.055)
		var sc_xz := rng.randf_range(0.76, 1.24)
		var sc_y := rng.randf_range(0.74, 1.36)
		var basis := (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lean_x) * Basis(Vector3.FORWARD, lean_z)).scaled(Vector3(sc_xz, sc_y, sc_xz))
		var xf := Transform3D(basis, Vector3(pos2.x, q["y"] - 0.05, pos2.y))

		if sp_type == 0: in_broad_xf.append(xf)
		elif sp_type == 1: in_warm_xf.append(xf)
		elif sp_type == 2: in_fir_xf.append(xf)
		else: in_quiv_xf.append(xf)

		var cs := CollisionShape3D.new()
		cs.name = "Col_%03d" % inner_col_idx
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.28 * sc_xz
		cyl.height = 2.6
		cs.shape = cyl
		cs.position = Vector3(pos2.x, q["y"] + 1.25, pos2.y)
		inner_colliders.add_child(cs); cs.owner = root
		inner_col_idx += 1
		return true

	# Populate groves first
	for g in groves:
		if inner_added >= inner_target: break
		var g_center: Vector2 = g["pos"]
		var g_rad: float = g["rad"]
		var g_biome: int = g["biome"]
		var goal: int = g["count"]
		var placed := 0
		var tries := 0
		while placed < goal and tries < goal * 6 and inner_added < inner_target:
			tries += 1
			var ang := rng.randf_range(0.0, TAU)
			var dist := pow(rng.randf(), 0.65) * g_rad
			var pt := g_center + Vector2(cos(ang), sin(ang)) * dist
			var r_roll := rng.randf()
			var sp := 0
			if g_biome == 0: sp = 0 if r_roll < 0.62 else (1 if r_roll < 0.80 else 2)
			elif g_biome == 1: sp = 2 if r_roll < 0.62 else (0 if r_roll < 0.86 else 1)
			elif g_biome == 2: sp = 1 if r_roll < 0.48 else (0 if r_roll < 0.80 else 2)
			else: sp = 2 if r_roll < 0.36 else (0 if r_roll < 0.78 else (1 if r_roll < 0.96 else 3))
			if try_add_inner_tree.call(pt, sp):
				placed += 1
				inner_added += 1

	# Fill remaining connecting corridor trees between groves so zero big empty gaps remain
	attempts = 0
	while inner_added < inner_target and attempts < 6000:
		attempts += 1
		var pt := Vector2(rng.randf_range(-57.0, 57.0), rng.randf_range(-47.0, 47.0))
		var r_roll := rng.randf()
		var sp := 2 if r_roll < 0.32 else (1 if r_roll < 0.56 else (3 if r_roll > 0.97 else 0))
		if try_add_inner_tree.call(pt, sp):
			inner_added += 1

	print("Inner island dense MM trees placed: broad=%d warm=%d fir=%d quiver=%d (total MM=%d + hero=%d)" % [
		in_broad_xf.size(), in_warm_xf.size(), in_fir_xf.size(), in_quiv_xf.size(), inner_added, trees_group.get_child_count()
	])

	# Load PBR Materials
	var m_bark_br := load(MAT_DIR + "/mat_pbr_bark_broadleaf.tres") as Material
	var m_bark_pine := load(MAT_DIR + "/mat_pbr_bark_pine.tres") as Material
	var m_bark_quiv := load(MAT_DIR + "/mat_pbr_bark_quiver.tres") as Material
	var m_leaf_mid := load(MAT_DIR + "/mat_pbr_leaf_broadleaf.tres") as Material
	var m_leaf_warm := load(MAT_DIR + "/mat_pbr_leaf_warm.tres") as Material
	var m_pine_twig := load(MAT_DIR + "/mat_pbr_pine_twig.tres") as Material
	var m_quiv_crown := load(MAT_DIR + "/mat_pbr_quiver_crown.tres") as Material
	var m_bark_out := load(MAT_DIR + "/mat_pbr_bark_outer.tres") as Material
	var m_leaf_out := load(MAT_DIR + "/mat_pbr_leaf_outer.tres") as Material
	var m_leaf_warm_out := load(MAT_DIR + "/mat_pbr_leaf_warm_outer.tres") as Material
	var m_pine_out := load(MAT_DIR + "/mat_pbr_pine_twig_outer.tres") as Material
	var m_rock_a := load(MAT_DIR + "/mat_rock_mossy_a.tres") as Material
	var m_rock_b := load(MAT_DIR + "/mat_rock_mossy_b.tres") as Material
	var m_deadwood := load(MAT_DIR + "/mat_pbr_deadwood.tres") as Material
	var m_fern := load(MAT_DIR + "/mat_pbr_fern.tres") as Material
	var m_weed := load(MAT_DIR + "/mat_pbr_weed.tres") as Material
	var m_moss := load(MAT_DIR + "/mat_pbr_moss.tres") as Material

	# Save Inner Dense MultiMesh Trees in 4x4 spatial chunks + full overview visibility!
	var in_all_broad_xf: Array[Transform3D] = []
	in_all_broad_xf.append_array(in_broad_xf)
	in_all_broad_xf.append_array(in_warm_xf)
	_save_chunked_mm(root, "InnerBroadleafDenseTrunks", MESH_DIR + "/inner_broadleaf_mm_trunk.res", in_all_broad_xf, m_bark_br, RES_DIR + "/inner_broad_trunks_mm", 175.0, 0.55, 4, Vector2(62.0, 52.0), root)
	_save_chunked_mm(root, "InnerBroadleafDenseCrowns", MESH_DIR + "/inner_broadleaf_mm_crown.res", in_broad_xf, m_leaf_mid, RES_DIR + "/inner_broad_crowns_mm", 175.0, 0.45, 4, Vector2(62.0, 52.0), root)
	_save_chunked_mm(root, "InnerWarmDenseCrowns", MESH_DIR + "/inner_broadleaf_mm_crown.res", in_warm_xf, m_leaf_warm, RES_DIR + "/inner_warm_crowns_mm", 175.0, 0.45, 4, Vector2(62.0, 52.0), root)
	_save_chunked_mm(root, "InnerFirDenseTrunks", MESH_DIR + "/inner_fir_mm_trunk.res", in_fir_xf, m_bark_pine, RES_DIR + "/inner_fir_trunks_mm", 175.0, 0.55, 4, Vector2(62.0, 52.0), root)
	_save_chunked_mm(root, "InnerFirDenseCrowns", MESH_DIR + "/inner_fir_mm_crown.res", in_fir_xf, m_pine_twig, RES_DIR + "/inner_fir_crowns_mm", 175.0, 0.45, 4, Vector2(62.0, 52.0), root)
	_save_chunked_mm(root, "InnerQuiverDenseTrunks", MESH_DIR + "/inner_quiver_mm_trunk.res", in_quiv_xf, m_bark_quiv, RES_DIR + "/inner_quiv_trunks_mm", 175.0, 0.50, 3, Vector2(62.0, 52.0), root)
	_save_chunked_mm(root, "InnerQuiverDenseCrowns", MESH_DIR + "/inner_quiver_mm_crown.res", in_quiv_xf, m_quiv_crown, RES_DIR + "/inner_quiv_crowns_mm", 175.0, 0.50, 3, Vector2(62.0, 52.0), root)

	# 4C. Forest Boulders (180), Small Root Stones (440), and Extra Fallen Logs (36)
	var rock_cols := StaticBody3D.new()
	rock_cols.name = "InnerForestRockColliders"
	rock_cols.collision_layer = 8
	rock_cols.collision_mask = 0
	root.add_child(rock_cols); rock_cols.owner = root

	var boulder_a_xf: Array[Transform3D] = []
	var boulder_b_xf: Array[Transform3D] = []
	var small_stone_xf: Array[Transform3D] = []
	var rcol_idx := 0

	# Cluster boulders near groves, path edges, riverbank edges & cliffs!
	attempts = 0
	while (boulder_a_xf.size() + boulder_b_xf.size()) < 185 and attempts < 5000:
		attempts += 1
		var p2: Vector2
		if attempts % 3 == 0 and occupied_trunks.size() > 0:
			var tp := occupied_trunks[rng.randi() % occupied_trunks.size()]
			var a := rng.randf_range(0.0, TAU)
			p2 = tp + Vector2(cos(a), sin(a)) * rng.randf_range(1.15, 2.45)
		else:
			p2 = Vector2(rng.randf_range(-57.0, 57.0), rng.randf_range(-47.0, 47.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.21 or nr > 0.96: continue
		if not _is_clear_of_gameplay(p2, 3.8, 10.8, 12.0): continue
		if not _is_free_of_trunks(p2, occupied_trunks, 1.15): continue
		if not _is_free_of_trunks(p2, occupied_rocks, 1.55): continue
		var fg := _is_flat_ground(_island_grid, p2, 0.65, 0.72, 0.30, 12.0, 0.36)
		if not fg["ok"]: continue

		occupied_rocks.append(p2)
		var sc := rng.randf_range(0.72, 1.48)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		basis = (basis * Basis(Vector3.RIGHT, rng.randf_range(-0.18, 0.18))).scaled(Vector3(sc, sc * rng.randf_range(0.75, 1.15), sc))
		# Partial burial below lowest rock corner so boulders NEVER float on sloped ground
		var xf := Transform3D(basis, Vector3(p2.x, fg["min_y"] - 0.16 * sc, p2.y))
		if boulder_a_xf.size() <= boulder_b_xf.size():
			boulder_a_xf.append(xf)
		else:
			boulder_b_xf.append(xf)

		var cs := CollisionShape3D.new()
		cs.name = "RockCol_%03d" % rcol_idx
		var sph := SphereShape3D.new()
		sph.radius = 0.65 * sc
		cs.shape = sph
		cs.position = Vector3(p2.x, fg["min_y"] + 0.26 * sc, p2.y)
		rock_cols.add_child(cs); cs.owner = root
		rcol_idx += 1

	# Scatter 440 smaller half-buried mossy root stones & path-edge pebbles
	attempts = 0
	while small_stone_xf.size() < 440 and attempts < 6500:
		attempts += 1
		var p2: Vector2
		if attempts % 2 == 0 and occupied_trunks.size() > 0:
			var tp := occupied_trunks[rng.randi() % occupied_trunks.size()]
			var a := rng.randf_range(0.0, TAU)
			p2 = tp + Vector2(cos(a), sin(a)) * rng.randf_range(0.75, 2.2)
		else:
			p2 = Vector2(rng.randf_range(-58.0, 58.0), rng.randf_range(-48.0, 48.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.18 or nr > 0.97: continue
		if not _is_clear_of_gameplay(p2, 3.4, 10.4, 10.5): continue
		var q := _query_grid(_island_grid, p2.x, p2.y)
		if not q["hit"] or q["y"] < 0.25: continue
		var sc := rng.randf_range(0.28, 0.62)
		var b := (Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))).scaled(Vector3(sc * rng.randf_range(0.9, 1.3), sc * 0.72, sc))
		small_stone_xf.append(Transform3D(b, Vector3(p2.x, q["y"] - 0.10 * sc, p2.y)))

	# Extra Fallen Logs (36) inside groves
	var dead_logs_xf: Array[Transform3D] = []
	attempts = 0
	while dead_logs_xf.size() < 36 and attempts < 3000:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-55.0, 55.0), rng.randf_range(-45.0, 45.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.24 or nr > 0.91: continue
		if not _is_clear_of_gameplay(p2, 4.6, 11.8, 13.0): continue
		if not _is_free_of_trunks(p2, occupied_trunks, 1.5): continue
		if not _is_free_of_trunks(p2, occupied_rocks, 2.2): continue
		var q := _query_grid(_island_grid, p2.x, p2.y)
		if not q["hit"] or q["y"] < 0.50 or q["ny"] < 0.78: continue
		occupied_rocks.append(p2)
		var sc := rng.randf_range(0.85, 1.25)
		var yaw := rng.randf_range(0.0, TAU)
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), Vector3(p2.x, q["y"] - 0.05, p2.y))
		dead_logs_xf.append(xf)

		var cs := CollisionShape3D.new()
		cs.name = "LogCol_%03d" % rcol_idx
		var bx := BoxShape3D.new(); bx.size = Vector3(3.1 * sc, 0.55 * sc, 0.65 * sc)
		cs.shape = bx
		cs.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p2.x, q["y"] + 0.25 * sc, p2.y))
		rock_cols.add_child(cs); cs.owner = root
		rcol_idx += 1

	var c_pmin := Vector3(1.2, 0.6, 1.2)
	var c_pmax := Vector3(1.2, 2.4, 1.2)
	_save_chunked_mm(root, "ForestBouldersMultiMeshA", MESH_DIR + "/rock_boulder_mm_a.res", boulder_a_xf, m_rock_a, RES_DIR + "/forest_boulders_a_mm", 66.0, 0.42, 3, Vector2(62.0, 52.0), root, c_pmin, c_pmax)
	_save_chunked_mm(root, "ForestBouldersMultiMeshB", MESH_DIR + "/rock_boulder_mm_b.res", boulder_b_xf, m_rock_b, RES_DIR + "/forest_boulders_b_mm", 66.0, 0.42, 3, Vector2(62.0, 52.0), root, c_pmin, c_pmax)
	_save_chunked_mm(root, "SmallStonesMultiMesh", MESH_DIR + "/small_stone_mm.res", small_stone_xf, m_rock_a, RES_DIR + "/forest_small_stones_mm", 32.0, 0.45, 4, Vector2(62.0, 52.0), root, c_pmin, c_pmax)
	_save_chunked_mm(root, "FallenLogsDenseMultiMesh", MESH_DIR + "/dead_log_mm.res", dead_logs_xf, m_deadwood, RES_DIR + "/forest_dead_logs_mm", 56.0, 0.45, 2, Vector2(62.0, 52.0), root, Vector3(2.0, 0.6, 2.0), Vector3(2.0, 2.0, 2.0))

	# 4D. Dense Multi-Layer Ground Understory Clustered Around Trees & Path Edges
	var bush_xf: Array[Transform3D] = []
	for b_old in _read_mm_backup("bush_multimesh.tres"):
		var bp2 := Vector2(b_old.origin.x, b_old.origin.z)
		if bp2.distance_to(Vector2(-43.6, -37.0)) >= 9.5 and _is_free_of_trunks(bp2, occupied_trunks, 0.85):
			bush_xf.append(b_old)
	attempts = 0
	while bush_xf.size() < 760 and attempts < 8000:
		attempts += 1
		var p2: Vector2
		if attempts % 3 != 0 and occupied_trunks.size() > 0:
			var tp := occupied_trunks[rng.randi() % occupied_trunks.size()]
			var a := rng.randf_range(0.0, TAU)
			p2 = tp + Vector2(cos(a), sin(a)) * rng.randf_range(1.1, 3.1)
		else:
			p2 = Vector2(rng.randf_range(-57.0, 57.0), rng.randf_range(-47.0, 47.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.21 or nr > 0.945: continue
		if not _is_clear_of_gameplay(p2, 3.6, 10.7, 10.6): continue
		if not _is_free_of_trunks(p2, occupied_trunks, 0.85): continue
		var q := _query_grid(_island_grid, p2.x, p2.y)
		if not q["hit"] or q["y"] < 0.35: continue
		var sc := rng.randf_range(0.75, 1.35)
		bush_xf.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.15), sc)), Vector3(p2.x, q["y"] - 0.04, p2.y)))

	var fern_a_xf: Array[Transform3D] = []
	for f_old in _read_mm_backup("fern_multimesh.tres"):
		fern_a_xf.append(f_old)
	var fern_d_xf: Array[Transform3D] = []
	var weed_xf: Array[Transform3D] = []
	var moss_xf: Array[Transform3D] = []

	var place_understory := func(target_arr: Array[Transform3D], count_goal: int, sc_min: float, sc_max: float, min_y: float) -> void:
		var tries := 0
		while target_arr.size() < count_goal and tries < count_goal * 10:
			tries += 1
			var p2: Vector2
			if tries % 4 != 0 and occupied_trunks.size() > 0:
				var tp := occupied_trunks[rng.randi() % occupied_trunks.size()]
				var a := rng.randf_range(0.0, TAU)
				p2 = tp + Vector2(cos(a), sin(a)) * rng.randf_range(0.65, 3.4)
			else:
				p2 = Vector2(rng.randf_range(-57.0, 57.0), rng.randf_range(-47.0, 47.0))
			var nr := _island_norm_radius(p2.x, p2.y)
			if nr < 0.19 or nr > 0.95: continue
			if not _is_clear_of_gameplay(p2, 3.3, 10.4, 10.2): continue
			var q := _query_grid(_island_grid, p2.x, p2.y)
			if not q["hit"] or q["y"] < min_y: continue
			var sc := rng.randf_range(sc_min, sc_max)
			target_arr.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc)), Vector3(p2.x, q["y"] - 0.02, p2.y)))

	place_understory.call(fern_a_xf, 980, 0.85, 1.55, 0.35)
	place_understory.call(fern_d_xf, 460, 0.85, 1.45, 0.35)
	place_understory.call(weed_xf, 850, 0.90, 1.65, 0.35)
	place_understory.call(moss_xf, 520, 0.95, 1.90, 0.30)

	_save_chunked_mm(root, "BushesMultiMesh", MESH_DIR + "/bush_glb_mm.res", bush_xf, m_weed, RES_DIR + "/bush_multimesh", 48.0, 0.40, 4, Vector2(62.0, 52.0), root, c_pmin, c_pmax)
	_save_chunked_mm(root, "FernsMultiMesh", MESH_DIR + "/fern_a_mm.res", fern_a_xf, m_fern, RES_DIR + "/fern_multimesh", 30.0, 0.40, 4, Vector2(62.0, 52.0), root, c_pmin, c_pmax)
	_save_chunked_mm(root, "FernsBroadMultiMesh", MESH_DIR + "/fern_d.res", fern_d_xf, m_fern, RES_DIR + "/fern_d_multimesh", 26.0, 0.35, 4, Vector2(62.0, 52.0), root, c_pmin, c_pmax)
	_save_chunked_mm(root, "WeedsMultiMesh", MESH_DIR + "/weed_a_mm.res", weed_xf, m_weed, RES_DIR + "/weed_multimesh", 25.0, 0.40, 4, Vector2(62.0, 52.0), root, c_pmin, c_pmax)
	_save_chunked_mm(root, "MossMultiMesh", MESH_DIR + "/moss_patch.res", moss_xf, m_moss, RES_DIR + "/moss_multimesh", 24.0, 0.45, 4, Vector2(62.0, 52.0), root, c_pmin, c_pmax)

	# 4E. Expand OuterSlopeVegetation by 5x (~2,635 GLB Trees, ZERO Old Low-Poly Palms!) + ~110 Outer Slope Boulders + ~950 Outer Bushes
	var outer_group := Node3D.new(); outer_group.name = "OuterSlopeVegetation"; root.add_child(outer_group); outer_group.owner = root

	var ob_xf := _read_mm_backup("outerbroadleaf_trunks_mm.tres")
	var ow_xf := _read_mm_backup("outerwarm_trunks_mm.tres")
	var op_xf := _read_mm_backup("outerpine_trunks_mm.tres")
	# Convert old OuterPalm backup transforms into natural woodland Broadleaf/Warm/Pine (no spiky desert shorelines!)
	var oq_backup := _read_mm_backup("outerpalm_trunks_mm.tres")
	var oq_xf: Array[Transform3D] = []
	var outer_occupied: Array[Vector2] = []
	for qi in range(oq_backup.size()):
		var xf := oq_backup[qi]
		var p2 := Vector2(xf.origin.x, xf.origin.z)
		if p2.distance_to(Vector2(30.0, -35.0)) < 16.5 or p2.distance_to(Vector2(-44.0, -37.0)) < 15.5:
			continue
		outer_occupied.append(p2)
		if qi % 10 == 0: oq_xf.append(xf)
		elif qi % 3 == 0: op_xf.append(xf)
		elif qi % 2 == 0: ow_xf.append(xf)
		else: ob_xf.append(xf)
	var obush_xf := _read_mm_backup("outer_bush_mm.tres")
	var orock_xf: Array[Transform3D] = []

	var filter_append_existing := func(src: Array[Transform3D], dst: Array[Transform3D]) -> void:
		var kept: Array[Transform3D] = []
		for xf in src:
			var p2 := Vector2(xf.origin.x, xf.origin.z)
			if p2.distance_to(Vector2(30.0, -35.0)) < 16.5 or p2.distance_to(Vector2(-44.0, -37.0)) < 15.5:
				continue
			kept.append(xf)
			outer_occupied.append(p2)
		dst.clear()
		dst.append_array(kept)

	filter_append_existing.call(ob_xf, ob_xf)
	filter_append_existing.call(ow_xf, ow_xf)
	filter_append_existing.call(op_xf, op_xf)
	var obush_clean: Array[Transform3D] = []
	for xf in obush_xf:
		var p2 := Vector2(xf.origin.x, xf.origin.z)
		if p2.distance_to(Vector2(30.0, -35.0)) >= 16.5 and p2.distance_to(Vector2(-44.0, -37.0)) >= 15.5:
			obush_clean.append(xf)
	obush_xf = obush_clean

	# Spawn ~2,160 additional clustered outer slope & mountain-bowl GLB trees (to reach ~2,635 total outer trees = 5.0x!)
	# Outer bank starts roughly beyond norm_r = 1.18..2.35
	var outer_goal := 2640
	var outer_curr := ob_xf.size() + ow_xf.size() + op_xf.size() + oq_xf.size()
	attempts = 0
	while outer_curr < outer_goal and attempts < 48000:
		attempts += 1
		var ang := rng.randf_range(0.0, TAU)
		var nr := rng.randf_range(1.18, 2.38)
		var mod := 1.0 + 0.055 * cos(ang * 3.0 + 0.4) + 0.038 * sin(ang * 5.0 - 0.8) + 0.025 * cos(ang * 2.0)
		var p2 := Vector2(cos(ang) * 60.0 * mod * nr, sin(ang) * 50.0 * mod * nr)
		if p2.distance_to(Vector2(30.0, -35.0)) < 17.0 or p2.distance_to(Vector2(-44.0, -37.0)) < 16.0:
			continue
		if not _is_free_of_trunks(p2, outer_occupied, 2.05): continue
		var q := _query_grid(_outer_grid, p2.x, p2.y)
		if not q["hit"] or q["y"] < 0.35 or q["ny"] < 0.58: continue
		var mq := _query_grid(_mtn_grid, p2.x, p2.y)
		if mq["hit"] and mq["y"] > q["y"] + 0.55: continue

		outer_occupied.append(p2)
		var sc := rng.randf_range(0.82, 1.55)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.88, 1.25), sc)), Vector3(p2.x, q["y"] - 0.08, p2.y))
		var r_roll := rng.randf()
		if nr > 1.75 and r_roll < 0.48:
			op_xf.append(xf)
		elif r_roll < 0.36:
			ob_xf.append(xf)
		elif r_roll < 0.64:
			ow_xf.append(xf)
		elif r_roll < 0.99:
			op_xf.append(xf)
		else:
			oq_xf.append(xf)
		outer_curr += 1

	# Dense outer bushes (950) & outer slope rocks (115)
	attempts = 0
	while obush_xf.size() < 950 and attempts < 8000:
		attempts += 1
		var ang := rng.randf_range(0.0, TAU)
		var nr := rng.randf_range(1.18, 2.15)
		var mod := 1.0 + 0.055 * cos(ang * 3.0 + 0.4) + 0.038 * sin(ang * 5.0 - 0.8) + 0.025 * cos(ang * 2.0)
		var p2 := Vector2(cos(ang) * 60.0 * mod * nr, sin(ang) * 50.0 * mod * nr)
		if p2.distance_to(Vector2(30.0, -35.0)) < 17.0 or p2.distance_to(Vector2(-44.0, -37.0)) < 16.0: continue
		var q := _query_grid(_outer_grid, p2.x, p2.y)
		if not q["hit"] or q["y"] < 0.30 or q["ny"] < 0.56: continue
		var mq := _query_grid(_mtn_grid, p2.x, p2.y)
		if mq["hit"] and mq["y"] > q["y"] + 0.55: continue
		var sc := rng.randf_range(0.95, 1.65)
		obush_xf.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc)), Vector3(p2.x, q["y"] - 0.05, p2.y)))

	attempts = 0
	while orock_xf.size() < 115 and attempts < 4500:
		attempts += 1
		var ang := rng.randf_range(0.0, TAU)
		var nr := rng.randf_range(1.22, 2.05)
		var mod := 1.0 + 0.055 * cos(ang * 3.0 + 0.4) + 0.038 * sin(ang * 5.0 - 0.8) + 0.025 * cos(ang * 2.0)
		var p2 := Vector2(cos(ang) * 60.0 * mod * nr, sin(ang) * 50.0 * mod * nr)
		var fg := _is_flat_ground(_outer_grid, p2, 0.85, 0.78, 0.40, 22.0, 0.35)
		if not fg["ok"]: continue
		var mq := _query_grid(_mtn_grid, p2.x, p2.y)
		if mq["hit"] and mq["y"] > fg["y"] + 0.45: continue
		var sc := rng.randf_range(1.1, 2.2)
		orock_xf.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * 0.78, sc)), Vector3(p2.x, fg["min_y"] - 0.22 * sc, p2.y)))

	print("Outer slope dense MM trees placed: broad=%d warm=%d pine=%d quiver=%d (total outer=%d)" % [
		ob_xf.size(), ow_xf.size(), op_xf.size(), oq_xf.size(), outer_curr
	])

	# Save Outer Slope MultiMeshes in 4x4 spatial chunks + full overview visibility & low distant lod_bias!
	var out_all_broad_xf: Array[Transform3D] = []
	out_all_broad_xf.append_array(ob_xf)
	out_all_broad_xf.append_array(ow_xf)
	_save_chunked_mm(outer_group, "OuterBroadleafTrunks", MESH_DIR + "/outer_glb_broad_trunk.res", out_all_broad_xf, m_bark_out, RES_DIR + "/outerbroadleaf_trunks_mm", 250.0, 0.26, 4, Vector2(165.0, 138.0), root)
	_save_chunked_mm(outer_group, "OuterBroadleafCrowns", MESH_DIR + "/outer_glb_broad_crown.res", ob_xf, m_leaf_out, RES_DIR + "/outerbroadleaf_crowns_mm", 250.0, 0.26, 4, Vector2(165.0, 138.0), root)
	_save_chunked_mm(outer_group, "OuterWarmCrowns", MESH_DIR + "/outer_glb_broad_crown.res", ow_xf, m_leaf_warm_out, RES_DIR + "/outerwarm_crowns_mm", 250.0, 0.26, 4, Vector2(165.0, 138.0), root)
	_save_chunked_mm(outer_group, "OuterPineTrunks", MESH_DIR + "/outer_glb_fir_trunk.res", op_xf, m_bark_out, RES_DIR + "/outerpine_trunks_mm", 250.0, 0.26, 4, Vector2(165.0, 138.0), root)
	_save_chunked_mm(outer_group, "OuterPineCrowns", MESH_DIR + "/outer_glb_fir_crown.res", op_xf, m_pine_out, RES_DIR + "/outerpine_crowns_mm", 250.0, 0.26, 4, Vector2(165.0, 138.0), root)
	_save_chunked_mm(outer_group, "OuterQuiverTrunks", MESH_DIR + "/outer_glb_quiv_trunk.res", oq_xf, m_bark_out, RES_DIR + "/outerpalm_trunks_mm", 220.0, 0.28, 3, Vector2(165.0, 138.0), root)
	_save_chunked_mm(outer_group, "OuterQuiverCrowns", MESH_DIR + "/outer_glb_quiv_crown.res", oq_xf, m_leaf_out, RES_DIR + "/outerpalm_crowns_mm", 220.0, 0.28, 3, Vector2(165.0, 138.0), root)
	_save_chunked_mm(outer_group, "OuterBushes", MESH_DIR + "/bush_glb_outer.res", obush_xf, m_leaf_out, RES_DIR + "/outer_bush_mm", 155.0, 0.30, 4, Vector2(165.0, 138.0), root, c_pmin, c_pmax)
	_save_chunked_mm(outer_group, "OuterSlopeRocks", MESH_DIR + "/rock_boulder_mm_a.res", orock_xf, m_rock_b, RES_DIR + "/outer_rocks_mm", 165.0, 0.40, 3, Vector2(165.0, 138.0), root, c_pmin, c_pmax)

	old_inst.free()
	var out_ps := PackedScene.new(); out_ps.pack(root)
	ResourceSaver.save(out_ps, "res://maps/real_world/scenes/ForestVegetation.tscn")
	root.free()

# --- 5. Dense Riverbank & Shoreline Rocks ---

func _upgrade_dense_riverbank_rocks() -> void:
	var m_rock_a := load(MAT_DIR + "/mat_rock_mossy_a.tres") as Material
	var m_rock_b := load(MAT_DIR + "/mat_rock_mossy_b.tres") as Material
	var rb_ps := load("res://maps/real_world/scenes/RiverbankDetails.tscn") as PackedScene
	var rb := rb_ps.instantiate()

	var ra_raw := _read_mm_backup("river_rocks_a_mm.tres")
	var rb_raw := _read_mm_backup("river_rocks_b_mm.tres")
	var ra_xf: Array[Transform3D] = []
	var rb_xf: Array[Transform3D] = []
	for i_r in range(2):
		var src_arr := ra_raw if i_r == 0 else rb_raw
		var dst_arr := ra_xf if i_r == 0 else rb_xf
		for xf in src_arr:
			var p2 := Vector2(xf.origin.x, xf.origin.z)
			var is_out := _island_norm_radius(p2.x, p2.y) > 1.08
			var fg := _is_flat_ground(_outer_grid if is_out else _island_grid, p2, 0.55, 0.72, -0.35, 0.90, 0.40)
			if fg["ok"]:
				var ny_o: float = minf(xf.origin.y, fg["min_y"] - 0.14)
				dst_arr.append(Transform3D(xf.basis, Vector3(p2.x, ny_o, p2.y)))

	for child in rb.get_children():
		if child.name.begins_with("RiverbankRocksA") or child.name.begins_with("RiverbankRocksB") or child.name.begins_with("ShorelineStones"):
			child.queue_free()
	await process_frame

	var rng := RandomNumberGenerator.new(); rng.seed = 90512
	var shore_xf: Array[Transform3D] = []

	# Add anchored mossy boulders strictly on flat bank edges (ZERO cliff/riverbed overhang!)
	for target_arr in [ra_xf, rb_xf]:
		var tries := 0
		while target_arr.size() < 95 and tries < 3500:
			tries += 1
			var ang := rng.randf_range(0.0, TAU)
			var on_outer := (tries % 2 == 0)
			var nr := rng.randf_range(1.16, 1.24) if on_outer else rng.randf_range(0.95, 1.015)
			var mod := 1.0 + 0.055 * cos(ang * 3.0 + 0.4) + 0.038 * sin(ang * 5.0 - 0.8) + 0.025 * cos(ang * 2.0)
			var p2 := Vector2(cos(ang) * 60.0 * mod * nr, sin(ang) * 50.0 * mod * nr)
			if p2.distance_to(Vector2(-43.4, -37.2)) < 9.5: continue
			var fg := _is_flat_ground(_outer_grid if on_outer else _island_grid, p2, 0.65, 0.80, -0.22, 0.52, 0.30)
			if not fg["ok"]: continue
			if on_outer:
				var mq := _query_grid(_mtn_grid, p2.x, p2.y)
				if mq["hit"] and mq["y"] > fg["y"] + 0.35: continue
			var sc := rng.randf_range(0.75, 1.50)
			var b := (Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, rng.randf_range(-0.18, 0.18))).scaled(Vector3(sc, sc * rng.randf_range(0.65, 0.95), sc))
			target_arr.append(Transform3D(b, Vector3(p2.x, fg["min_y"] - 0.22 * sc, p2.y)))

	# Add 160 shoreline gravel/moss stones firmly seated on the inner water bank
	var tries := 0
	while shore_xf.size() < 160 and tries < 3500:
		tries += 1
		var ang := rng.randf_range(0.0, TAU)
		var nr := rng.randf_range(0.96, 1.02)
		var mod := 1.0 + 0.055 * cos(ang * 3.0 + 0.4) + 0.038 * sin(ang * 5.0 - 0.8) + 0.025 * cos(ang * 2.0)
		var p2 := Vector2(cos(ang) * 60.0 * mod * nr, sin(ang) * 50.0 * mod * nr)
		var q := _query_grid(_island_grid, p2.x, p2.y)
		if not q["hit"] or q["y"] > 0.35 or q["y"] < -0.25 or q["ny"] < 0.78: continue
		var sc := rng.randf_range(0.32, 0.70)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * 0.65, sc))
		shore_xf.append(Transform3D(b, Vector3(p2.x, q["y"] - 0.12 * sc, p2.y)))

	var r_pmin := Vector3(1.5, 0.8, 1.5)
	var r_pmax := Vector3(1.5, 2.5, 1.5)
	_save_chunked_mm(rb, "RiverbankRocksA", MESH_DIR + "/rock_boulder_mm_a.res", ra_xf, m_rock_a, RES_DIR + "/river_rocks_a_mm", 165.0, 0.45, 2, Vector2(80.0, 68.0), rb, r_pmin, r_pmax)
	_save_chunked_mm(rb, "RiverbankRocksB", MESH_DIR + "/rock_boulder_mm_b.res", rb_xf, m_rock_b, RES_DIR + "/river_rocks_b_mm", 165.0, 0.45, 2, Vector2(80.0, 68.0), rb, r_pmin, r_pmax)
	_save_chunked_mm(rb, "ShorelineStones", MESH_DIR + "/small_stone_mm.res", shore_xf, m_rock_a, RES_DIR + "/river_shore_stones_mm", 52.0, 0.45, 3, Vector2(72.0, 62.0), rb, r_pmin, r_pmax)

	var out_ps := PackedScene.new(); out_ps.pack(rb)
	ResourceSaver.save(out_ps, "res://maps/real_world/scenes/RiverbankDetails.tscn")
	rb.free()
