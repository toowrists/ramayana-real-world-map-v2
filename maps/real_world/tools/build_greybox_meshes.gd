@tool
extends SceneTree

const MESH_OUT_DIR := "res://maps/real_world/greybox/meshes"

const CLEARINGS := [
	{"name": "CombatArea01", "pos": Vector3(-35.0, 0.6, -28.0)},
	{"name": "CombatArea02", "pos": Vector3(35.0, 1.0, -28.0)},
	{"name": "CombatArea03", "pos": Vector3(-43.0, 0.8, 0.0)},
	{"name": "CombatArea04", "pos": Vector3(43.0, 1.0, 0.0)},
	{"name": "CombatArea05", "pos": Vector3(0.0, 0.5, 34.0)},
]

const CAMP_POS := Vector3(0.0, 1.5, 0.0)

var _noise := FastNoiseLite.new()

func _initialize() -> void:
	_setup_noise()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MESH_OUT_DIR))

	var island_mesh := _build_island_mesh()
	ResourceSaver.save(island_mesh, MESH_OUT_DIR + "/island_greybox_mesh.res")

	var island_shape := island_mesh.create_trimesh_shape()
	ResourceSaver.save(island_shape, MESH_OUT_DIR + "/island_greybox_shape.res")

	var river_mesh := _build_river_ring_mesh()
	ResourceSaver.save(river_mesh, MESH_OUT_DIR + "/river_greybox_mesh.res")

	for i in range(CLEARINGS.size()):
		var c: Dictionary = CLEARINGS[i]
		var path_mesh := _build_path_ribbon_mesh(CAMP_POS, c["pos"], i)
		ResourceSaver.save(path_mesh, "%s/path_area_%02d_mesh.res" % [MESH_OUT_DIR, i + 1])

	var mtn_a := _build_mountain_mesh(11, 1.0, 1.0, 8)
	ResourceSaver.save(mtn_a, MESH_OUT_DIR + "/mountain_peak_a_mesh.res")
	ResourceSaver.save(mtn_a.create_convex_shape(true, true), MESH_OUT_DIR + "/mountain_peak_a_shape.res")

	var mtn_b := _build_mountain_mesh(27, 1.35, 0.85, 7)
	ResourceSaver.save(mtn_b, MESH_OUT_DIR + "/mountain_peak_b_mesh.res")
	ResourceSaver.save(mtn_b.create_convex_shape(true, true), MESH_OUT_DIR + "/mountain_peak_b_shape.res")

	var cliff_c := _build_mountain_mesh(43, 1.1, 0.65, 6)
	ResourceSaver.save(cliff_c, MESH_OUT_DIR + "/cliff_rock_mesh.res")
	ResourceSaver.save(cliff_c.create_convex_shape(true, true), MESH_OUT_DIR + "/cliff_rock_shape.res")

	print("Greybox meshes generated successfully in: ", MESH_OUT_DIR)
	quit(0)

func _setup_noise() -> void:
	_noise.seed = 4207
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 0.038
	_noise.fractal_octaves = 2

func _island_norm_radius(x: float, z: float) -> float:
	var angle := atan2(z, x)
	# Organic irregular coastline modulation (~120m x 100m footprint)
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
	# Base gentle hills inside island
	var n := _noise.get_noise_2d(x, z)
	var h := 0.95 + n * 0.85

	# Flatten central camp
	var p2 := Vector2(x, z)
	var d_camp := p2.distance_to(Vector2(CAMP_POS.x, CAMP_POS.z))
	var w_camp := 1.0 - _smoothstep(9.0, 16.5, d_camp)
	h = lerpf(h, CAMP_POS.y, w_camp)

	# Flatten 5 combat clearings
	for c in CLEARINGS:
		var cp: Vector3 = c["pos"]
		var d_c := p2.distance_to(Vector2(cp.x, cp.z))
		var w_c := 1.0 - _smoothstep(9.5, 15.5, d_c)
		h = lerpf(h, cp.y, w_c)

	# Smooth corridor heights along the 5 paths
	for i in range(CLEARINGS.size()):
		var cp: Vector3 = CLEARINGS[i]["pos"]
		var seg := _dist_to_segment_2d(p2, Vector2(CAMP_POS.x, CAMP_POS.z), Vector2(cp.x, cp.z))
		var d_seg: float = seg["dist"]
		var t_seg: float = seg["t"]
		if d_seg < 7.0:
			var path_h := lerpf(CAMP_POS.y, cp.y, _smoothstep(0.0, 1.0, t_seg))
			var w_p := (1.0 - _smoothstep(2.6, 7.0, d_seg)) * 0.9
			h = lerpf(h, path_h, w_p)

	# Steep bank drop-off into riverbed around coastline
	var bank_blend := _smoothstep(0.93, 1.07, norm_r)
	h = lerpf(h, -2.0, bank_blend)
	return h

func _build_island_mesh() -> ArrayMesh:
	var step := 2.5
	var min_x := -72.5
	var max_x := 72.5
	var min_z := -62.5
	var max_z := 62.5
	var cols := int(round((max_x - min_x) / step)) + 1
	var rows := int(round((max_z - min_z) / step)) + 1

	var rng := RandomNumberGenerator.new()
	rng.seed = 9001

	var grid_pts: Array[Vector3] = []
	var grid_norm: Array[float] = []
	grid_pts.resize(cols * rows)
	grid_norm.resize(cols * rows)

	for rz in range(rows):
		for cx in range(cols):
			var vx := min_x + float(cx) * step
			var vz := min_z + float(rz) * step
			var nr := _island_norm_radius(vx, vz)
			# Subtle low-poly XZ jitter away from clearings/camp for organic facets
			var jitter_scale := 0.42
			var p2 := Vector2(vx, vz)
			if p2.distance_to(Vector2.ZERO) < 11.0:
				jitter_scale = 0.08
			for c in CLEARINGS:
				var cp: Vector3 = c["pos"]
				if p2.distance_to(Vector2(cp.x, cp.z)) < 11.0:
					jitter_scale = 0.08
			vx += rng.randf_range(-jitter_scale, jitter_scale)
			vz += rng.randf_range(-jitter_scale, jitter_scale)
			var vy := _sample_island_height(vx, vz)
			var idx := rz * cols + cx
			grid_pts[idx] = Vector3(vx, vy, vz)
			grid_norm[idx] = nr

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for rz in range(rows - 1):
		for cx in range(cols - 1):
			var i00 := rz * cols + cx
			var i10 := rz * cols + (cx + 1)
			var i01 := (rz + 1) * cols + cx
			var i11 := (rz + 1) * cols + (cx + 1)
			var avg_nr := (grid_norm[i00] + grid_norm[i10] + grid_norm[i01] + grid_norm[i11]) * 0.25
			if avg_nr > 1.14:
				continue

			var p00 := grid_pts[i00]
			var p10 := grid_pts[i10]
			var p01 := grid_pts[i01]
			var p11 := grid_pts[i11]

			# Alternate diagonal for natural low-poly facets
			if (cx + rz) % 2 == 0:
				_add_flat_tri(st, p00, p10, p11)
				_add_flat_tri(st, p00, p11, p01)
			else:
				_add_flat_tri(st, p00, p10, p01)
				_add_flat_tri(st, p10, p11, p01)

	return st.commit()

func _build_river_ring_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 96
	var water_y := -0.35
	var inner_scale := 0.96
	var outer_scale := 1.32

	for i in range(segments):
		var a0 := (float(i) / float(segments)) * TAU
		var a1 := (float(i + 1) / float(segments)) * TAU
		var r0 := _edge_point_at_angle(a0)
		var r1 := _edge_point_at_angle(a1)

		var in0 := Vector3(r0.x * inner_scale, water_y, r0.y * inner_scale)
		var out0 := Vector3(r0.x * outer_scale, water_y, r0.y * outer_scale)
		var in1 := Vector3(r1.x * inner_scale, water_y, r1.y * inner_scale)
		var out1 := Vector3(r1.x * outer_scale, water_y, r1.y * outer_scale)

		# Upward-facing winding (+Y normal): in0 -> out0 -> out1, in0 -> out1 -> in1
		_add_flat_tri(st, in0, out0, out1)
		_add_flat_tri(st, in0, out1, in1)

	return st.commit()

func _edge_point_at_angle(angle: float) -> Vector2:
	var mod := 1.0 + 0.055 * cos(angle * 3.0 + 0.4) + 0.038 * sin(angle * 5.0 - 0.8) + 0.025 * cos(angle * 2.0)
	return Vector2(cos(angle) * 60.0 * mod, sin(angle) * 50.0 * mod)

func _build_path_ribbon_mesh(start_pos: Vector3, end_pos: Vector3, seed_idx: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var start2 := Vector2(start_pos.x, start_pos.z)
	var end2 := Vector2(end_pos.x, end_pos.z)
	var dir := (end2 - start2).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var total_len := start2.distance_to(end2)

	# Start cleanly at central camp rim and end cleanly under clearing pad rim
	var t_start := clampf(7.8 / total_len, 0.0, 0.45)
	var t_end := clampf(1.0 - (8.1 / total_len), 0.55, 1.0)

	var steps := 14
	var half_width := 1.9 # 3.8m wide pathway
	var left_pts: Array[Vector3] = []
	var right_pts: Array[Vector3] = []

	for s in range(steps + 1):
		var u := float(s) / float(steps)
		var t := lerpf(t_start, t_end, u)
		# Gentle organic S-curve lateral sway (zero at endpoints)
		var sway := sin(u * PI) * 1.4 * (1.0 if seed_idx % 2 == 0 else -1.0)
		var center2 := start2.lerp(end2, t) + perp * sway
		var l2 := center2 - perp * half_width
		var r2 := center2 + perp * half_width
		var ly := _sample_island_height(l2.x, l2.y) + 0.04
		var ry := _sample_island_height(r2.x, r2.y) + 0.04
		left_pts.append(Vector3(l2.x, ly, l2.y))
		right_pts.append(Vector3(r2.x, ry, r2.y))

	for s in range(steps):
		var l0 := left_pts[s]
		var r0 := right_pts[s]
		var l1 := left_pts[s + 1]
		var r1 := right_pts[s + 1]
		_add_flat_tri(st, l0, l1, r1)
		_add_flat_tri(st, l0, r1, r0)

	return st.commit()

func _build_mountain_mesh(seed_val: int, base_radius_scale: float, height_scale: float, sides: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var r_base := 11.0 * base_radius_scale
	var r_mid := 6.0 * base_radius_scale
	var h_mid := 8.5 * height_scale
	var h_peak := 18.0 * height_scale

	var base_ring: Array[Vector3] = []
	var mid_ring: Array[Vector3] = []
	for i in range(sides):
		var a := (float(i) / float(sides)) * TAU + rng.randf_range(-0.12, 0.12)
		var rb := r_base * rng.randf_range(0.82, 1.18)
		var rm := r_mid * rng.randf_range(0.75, 1.2)
		base_ring.append(Vector3(cos(a) * rb, -2.0, sin(a) * rb))
		mid_ring.append(Vector3(cos(a + 0.15) * rm, h_mid * rng.randf_range(0.78, 1.15), sin(a + 0.15) * rm))

	var peak := Vector3(rng.randf_range(-1.8, 1.8), h_peak, rng.randf_range(-1.8, 1.8))

	for i in range(sides):
		var ni := (i + 1) % sides
		# Lower cliff slope (outward CW winding)
		_add_flat_tri(st, base_ring[i], mid_ring[ni], mid_ring[i])
		_add_flat_tri(st, base_ring[i], base_ring[ni], mid_ring[ni])
		# Upper mountain peak slope (outward CW winding)
		_add_flat_tri(st, mid_ring[i], mid_ring[ni], peak)

	return st.commit()

func _add_flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	st.set_normal(normal)
	st.add_vertex(a)
	st.set_normal(normal)
	st.add_vertex(b)
	st.set_normal(normal)
	st.add_vertex(c)
