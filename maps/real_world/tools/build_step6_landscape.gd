@tool
extends SceneTree

const OUT_DIR := "res://maps/real_world/meshes"

const CLEARINGS := [
	{"name": "CombatArea01", "pos": Vector3(-35.0, 0.6, -28.0)},
	{"name": "CombatArea02", "pos": Vector3(35.0, 1.0, -28.0)},
	{"name": "CombatArea03", "pos": Vector3(-43.0, 0.8, 0.0)},
	{"name": "CombatArea04", "pos": Vector3(43.0, 1.0, 0.0)},
	{"name": "CombatArea05", "pos": Vector3(0.0, 0.5, 34.0)},
]

const CAMP_POS := Vector3(0.0, 1.5, 0.0)

var _noise := FastNoiseLite.new()
var _color_noise := FastNoiseLite.new()

func _initialize() -> void:
	_setup_noise()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	var island_mesh := _build_island_art_mesh()
	ResourceSaver.save(island_mesh, OUT_DIR + "/island_art_mesh.res")
	ResourceSaver.save(island_mesh.create_trimesh_shape(), OUT_DIR + "/island_art_shape.res")

	var river_mesh := _build_winding_river_mesh()
	ResourceSaver.save(river_mesh, OUT_DIR + "/river_winding_mesh.res")

	var outer_mesh := _build_outer_valley_mesh()
	ResourceSaver.save(outer_mesh, OUT_DIR + "/outer_valley_mesh.res")

	var mtn_giant := _build_vertex_mountain(301, 16.0, 32.0, 9, true)
	ResourceSaver.save(mtn_giant, OUT_DIR + "/mtn_giant_peak_mesh.res")
	ResourceSaver.save(mtn_giant.create_convex_shape(true, true), OUT_DIR + "/mtn_giant_peak_shape.res")

	var mtn_ridge := _build_vertex_mountain(402, 15.0, 21.0, 8, true)
	ResourceSaver.save(mtn_ridge, OUT_DIR + "/mtn_ridge_wall_mesh.res")
	ResourceSaver.save(mtn_ridge.create_convex_shape(true, true), OUT_DIR + "/mtn_ridge_wall_shape.res")

	var cliff_terrace := _build_rocky_ridge_bluff(503, 12.5, 13.0, 8)
	ResourceSaver.save(cliff_terrace, OUT_DIR + "/cliff_terrace_mesh.res")
	ResourceSaver.save(cliff_terrace.create_convex_shape(true, true), OUT_DIR + "/cliff_terrace_shape.res")

	var river_bluff := _build_rocky_ridge_bluff(604, 11.5, 7.8, 7)
	ResourceSaver.save(river_bluff, OUT_DIR + "/river_bluff_mesh.res")
	ResourceSaver.save(river_bluff.create_convex_shape(true, true), OUT_DIR + "/river_bluff_shape.res")

	print("Step 6 landscape meshes generated in: ", OUT_DIR)
	quit(0)

func _setup_noise() -> void:
	_noise.seed = 4207
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 0.038
	_noise.fractal_octaves = 2

	_color_noise.seed = 7711
	_color_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_color_noise.frequency = 0.085
	_color_noise.fractal_octaves = 2

func _island_norm_radius(x: float, z: float) -> float:
	var angle := atan2(z, x)
	var mod := 1.0 + 0.055 * cos(angle * 3.0 + 0.4) + 0.038 * sin(angle * 5.0 - 0.8) + 0.025 * cos(angle * 2.0)
	var rx := 60.0 * mod
	var rz := 50.0 * mod
	return sqrt((x / rx) * (x / rx) + (z / rz) * (z / rz))

func _edge_point_at_angle(angle: float) -> Vector2:
	var mod := 1.0 + 0.055 * cos(angle * 3.0 + 0.4) + 0.038 * sin(angle * 5.0 - 0.8) + 0.025 * cos(angle * 2.0)
	return Vector2(cos(angle) * 60.0 * mod, sin(angle) * 50.0 * mod)

func _outer_river_scale(angle: float) -> float:
	# Winding river outer bank varies naturally in width (15m to 28m) with organic bends
	return 1.29 + 0.085 * sin(angle * 4.0 + 0.6) + 0.055 * cos(angle * 7.0 - 0.9) + 0.04 * sin(angle * 2.0 + 1.1)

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

func _dist_to_curved_path(p2: Vector2, cp: Vector3, seed_idx: int) -> float:
	var start2 := Vector2(CAMP_POS.x, CAMP_POS.z)
	var end2 := Vector2(cp.x, cp.z)
	var dir := (end2 - start2).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var min_d := 999.0
	var steps := 14
	var prev := start2
	for s in range(1, steps + 1):
		var u := float(s) / float(steps)
		var sway := sin(u * PI) * 1.4 * (1.0 if seed_idx % 2 == 0 else -1.0)
		var curr := start2.lerp(end2, u) + perp * sway
		var seg := _dist_to_segment_2d(p2, prev, curr)
		if seg["dist"] < min_d:
			min_d = seg["dist"]
		prev = curr
	return min_d

func _sample_island_height(x: float, z: float) -> float:
	var norm_r := _island_norm_radius(x, z)
	var n := _noise.get_noise_2d(x, z)
	var h := 0.95 + n * 0.85

	var p2 := Vector2(x, z)
	var d_camp := p2.distance_to(Vector2(CAMP_POS.x, CAMP_POS.z))
	var w_camp := 1.0 - _smoothstep(9.0, 16.5, d_camp)
	h = lerpf(h, CAMP_POS.y, w_camp)

	for c in CLEARINGS:
		var cp: Vector3 = c["pos"]
		var d_c := p2.distance_to(Vector2(cp.x, cp.z))
		var w_c := 1.0 - _smoothstep(9.5, 15.5, d_c)
		h = lerpf(h, cp.y, w_c)

	for i in range(CLEARINGS.size()):
		var cp: Vector3 = CLEARINGS[i]["pos"]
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

func _sample_terrain_color(pos: Vector3, rng: RandomNumberGenerator) -> Color:
	var p2 := Vector2(pos.x, pos.z)
	var nr := _island_norm_radius(pos.x, pos.z)
	var cn := _color_noise.get_noise_2d(pos.x, pos.z)

	# Rich lush warm-green grass base (sRGB values converted to linear at vertex emission)
	var grass_dark := Color(0.24, 0.48, 0.16)
	var grass_bright := Color(0.39, 0.62, 0.22)
	var col := grass_dark.lerp(grass_bright, clampf(0.48 + cn * 0.5, 0.0, 1.0))

	# Sunny lighter-green halo around combat clearings
	var dirt_col := Color(0.64, 0.47, 0.29)
	var dirt_light := Color(0.72, 0.56, 0.36)

	for c in CLEARINGS:
		var cp: Vector3 = c["pos"]
		var d := p2.distance_to(Vector2(cp.x, cp.z)) + cn * 1.4
		if d < 12.2:
			var halo_w := 1.0 - _smoothstep(8.2, 12.2, d)
			col = col.lerp(Color(0.44, 0.65, 0.24), halo_w * 0.65)
		if d < 9.8:
			var arena_w := 1.0 - _smoothstep(6.2, 9.8, d)
			col = col.lerp(dirt_col.lerp(dirt_light, 0.35 + cn * 0.3), arena_w)

	# Curved dirt pathways connecting CentralCamp to all 5 clearings
	for i in range(CLEARINGS.size()):
		var cp: Vector3 = CLEARINGS[i]["pos"]
		var pd := _dist_to_curved_path(p2, cp, i) + cn * 0.45
		if pd < 3.4:
			var pw := 1.0 - _smoothstep(1.5, 3.4, pd)
			col = col.lerp(dirt_col, pw * 0.92)

	# Central Camp sanctuary dirt
	var dc := p2.distance_to(Vector2.ZERO) + cn * 0.6
	if dc < 11.2:
		var cw := 1.0 - _smoothstep(7.8, 11.2, dc)
		col = col.lerp(dirt_light, cw * 0.92)

	# Warm sandy riverbank around island shoreline
	if nr > 0.89:
		var sand_col := Color(0.69, 0.53, 0.33)
		var wet_rock := Color(0.40, 0.36, 0.30)
		var sand_w := _smoothstep(0.89, 0.97, nr)
		col = col.lerp(sand_col, sand_w * 0.9)
		if nr > 0.99:
			col = col.lerp(wet_rock, _smoothstep(0.99, 1.06, nr))

	# Subtle per-triangle facet jitter for crisp low-poly look
	var j := rng.randf_range(-0.025, 0.025)
	var final_srgb := Color(clampf(col.r + j, 0.0, 1.0), clampf(col.g + j, 0.0, 1.0), clampf(col.b + j * 0.6, 0.0, 1.0))
	return final_srgb.srgb_to_linear()

func _build_island_art_mesh() -> ArrayMesh:
	var step := 1.8
	var min_x := -72.0
	var max_x := 72.0
	var min_z := -61.2
	var max_z := 61.2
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
			var jitter_scale := 0.34
			var p2 := Vector2(vx, vz)
			if p2.distance_to(Vector2.ZERO) < 11.0:
				jitter_scale = 0.06
			for c in CLEARINGS:
				var cp: Vector3 = c["pos"]
				if p2.distance_to(Vector2(cp.x, cp.z)) < 11.0:
					jitter_scale = 0.06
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

			if (cx + rz) % 2 == 0:
				_add_colored_tri(st, p00, p10, p11, _sample_terrain_color((p00 + p10 + p11) / 3.0, rng))
				_add_colored_tri(st, p00, p11, p01, _sample_terrain_color((p00 + p11 + p01) / 3.0, rng))
			else:
				_add_colored_tri(st, p00, p10, p01, _sample_terrain_color((p00 + p10 + p01) / 3.0, rng))
				_add_colored_tri(st, p10, p11, p01, _sample_terrain_color((p10 + p11 + p01) / 3.0, rng))

	return st.commit()

func _build_winding_river_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 112
	var radial_bands := 5
	var water_y := -0.35

	var col_foam := Color(0.84, 0.95, 0.98).srgb_to_linear()
	var col_shallow := Color(0.34, 0.72, 0.81).srgb_to_linear()
	var col_deep := Color(0.13, 0.48, 0.65).srgb_to_linear()

	for i in range(segments):
		var a0 := (float(i) / float(segments)) * TAU
		var a1 := (float(i + 1) / float(segments)) * TAU
		var e0 := _edge_point_at_angle(a0)
		var e1 := _edge_point_at_angle(a1)
		var in_s := 0.955
		var out_s0 := _outer_river_scale(a0)
		var out_s1 := _outer_river_scale(a1)

		# Smooth rapid foam transitions around 4 river bends (no sharp seam lines)
		var wave_a0 := pow(maxf(0.0, absf(sin(a0 * 2.0 + 0.55)) - 0.84) / 0.16, 1.4) * 0.42
		var wave_a1 := pow(maxf(0.0, absf(sin(a1 * 2.0 + 0.55)) - 0.84) / 0.16, 1.4) * 0.42

		for b in range(radial_bands):
			var t0 := float(b) / float(radial_bands)
			var t1 := float(b + 1) / float(radial_bands)
			var s00 := lerpf(in_s, out_s0, t0)
			var s01 := lerpf(in_s, out_s0, t1)
			var s10 := lerpf(in_s, out_s1, t0)
			var s11 := lerpf(in_s, out_s1, t1)

			var p00 := Vector3(e0.x * s00, water_y, e0.y * s00)
			var p01 := Vector3(e0.x * s01, water_y, e0.y * s01)
			var p10 := Vector3(e1.x * s10, water_y, e1.y * s10)
			var p11 := Vector3(e1.x * s11, water_y, e1.y * s11)

			var c00 := _water_band_color(t0, wave_a0, col_foam, col_shallow, col_deep)
			var c01 := _water_band_color(t1, wave_a0, col_foam, col_shallow, col_deep)
			var c10 := _water_band_color(t0, wave_a1, col_foam, col_shallow, col_deep)
			var c11 := _water_band_color(t1, wave_a1, col_foam, col_shallow, col_deep)

			_add_water_tri(st, p00, p01, p11, c00, c01, c11, Vector2(float(i) * 0.2, t0), Vector2(float(i) * 0.2, t1), Vector2(float(i + 1) * 0.2, t1))
			_add_water_tri(st, p00, p11, p10, c00, c11, c10, Vector2(float(i) * 0.2, t0), Vector2(float(i + 1) * 0.2, t1), Vector2(float(i + 1) * 0.2, t0))

	return st.commit()

func _water_band_color(t: float, rapid: float, foam: Color, shallow: Color, deep: Color) -> Color:
	var edge_d := minf(t, 1.0 - t) * 2.0 # 0 at banks, 1 in mid-channel
	var c := shallow.lerp(deep, _smoothstep(0.1, 0.72, edge_d))
	if edge_d < 0.22:
		c = c.lerp(foam, (1.0 - edge_d / 0.22) * 0.55)
	if rapid > 0.0:
		c = c.lerp(foam, rapid * (0.45 + 0.35 * sin(edge_d * PI)))
	return c

func _build_outer_valley_mesh() -> ArrayMesh:
	# Continuous non-playable outer riverbank & valley floor beyond the winding river (no dark void!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 112
	var rings := 8
	var rng := RandomNumberGenerator.new()
	rng.seed = 5555

	var sand_c := Color(0.62, 0.48, 0.31)
	var grass_c := Color(0.25, 0.48, 0.17)
	var grass_hi := Color(0.36, 0.58, 0.21)
	var hill_c := Color(0.44, 0.38, 0.29)

	var ring_pts: Array[Array] = []
	for r in range(rings + 1):
		var u := float(r) / float(rings)
		var row: Array[Vector3] = []
		for i in range(segments):
			var a := (float(i) / float(segments)) * TAU
			var e := _edge_point_at_angle(a)
			var r_start := _outer_river_scale(a) - 0.08 # tucked cleanly under river water
			var r_end := 2.75
			var s := lerpf(r_start, r_end, pow(u, 1.18))
			var px := e.x * s
			var pz := e.y * s
			var n := _noise.get_noise_2d(px * 0.8, pz * 0.8)

			# Outer bank slopes up from -2.0m riverbed -> +1.2m lush bank -> higher northern foothills
			var py := -2.0
			if u > 0.08:
				var north_bias := clampf((-sin(a) + 0.35) * 0.75, 0.0, 1.0)
				var base_h := lerpf(0.55, 5.2, _smoothstep(0.14, 0.75, u))
				py = base_h + north_bias * lerpf(0.0, 11.5, _smoothstep(0.35, 1.0, u)) + n * 1.8
				if u < 0.16:
					py = lerpf(-2.0, py, _smoothstep(0.08, 0.16, u))
			row.append(Vector3(px, py, pz))
		ring_pts.append(row)

	for r in range(rings):
		var u_mid := (float(r) + 0.5) / float(rings)
		for i in range(segments):
			var ni := (i + 1) % segments
			var p00: Vector3 = ring_pts[r][i]
			var p10: Vector3 = ring_pts[r][ni]
			var p01: Vector3 = ring_pts[r + 1][i]
			var p11: Vector3 = ring_pts[r + 1][ni]

			var col := grass_c.lerp(grass_hi, clampf(0.4 + _color_noise.get_noise_2d(p01.x, p01.z) * 0.5, 0.0, 1.0))
			if u_mid < 0.18:
				col = sand_c
			elif p01.y > 7.5:
				col = col.lerp(hill_c, _smoothstep(7.5, 14.0, p01.y))
			var j := rng.randf_range(-0.025, 0.025)
			col = Color(clampf(col.r + j, 0.0, 1.0), clampf(col.g + j, 0.0, 1.0), clampf(col.b + j * 0.5, 0.0, 1.0)).srgb_to_linear()

			_add_colored_tri(st, p00, p01, p11, col)
			_add_colored_tri(st, p00, p11, p10, col)

	return st.commit()

func _build_vertex_mountain(seed_val: int, base_r: float, height: float, sides: int, add_subpeak: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_grass := Color(0.28, 0.50, 0.18).srgb_to_linear()
	var col_cliff_dark := Color(0.38, 0.31, 0.25).srgb_to_linear()
	var col_tan := Color(0.58, 0.47, 0.35).srgb_to_linear()
	var col_peak := Color(0.68, 0.58, 0.44).srgb_to_linear()

	var r0 := base_r
	var r1 := base_r * 0.64
	var r2 := base_r * 0.32
	var h1 := height * 0.34
	var h2 := height * 0.72
	var h_peak := height

	var ring0: Array[Vector3] = []
	var ring1: Array[Vector3] = []
	var ring2: Array[Vector3] = []
	for i in range(sides):
		var a := (float(i) / float(sides)) * TAU + rng.randf_range(-0.14, 0.14)
		var j0 := rng.randf_range(0.84, 1.18)
		var j1 := rng.randf_range(0.78, 1.2)
		var j2 := rng.randf_range(0.72, 1.2)
		ring0.append(Vector3(cos(a) * r0 * j0, -2.0, sin(a) * r0 * j0))
		ring1.append(Vector3(cos(a + 0.12) * r1 * j1, h1 * rng.randf_range(0.8, 1.2), sin(a + 0.12) * r1 * j1))
		ring2.append(Vector3(cos(a - 0.1) * r2 * j2, h2 * rng.randf_range(0.85, 1.15), sin(a - 0.1) * r2 * j2))

	var peak := Vector3(rng.randf_range(-2.2, 2.2), h_peak, rng.randf_range(-2.2, 2.2))

	for i in range(sides):
		var ni := (i + 1) % sides
		var c_low := col_grass if (i % 3 == 0) else col_cliff_dark
		c_low = c_low.lerp(col_tan, 0.25)
		var c_mid := col_cliff_dark.lerp(col_tan, rng.randf_range(0.4, 0.85))
		var c_top := col_tan.lerp(col_peak, rng.randf_range(0.4, 0.95))

		_add_colored_tri_out(st, ring0[i], ring1[ni], ring1[i], Vector3(0, 4, 0), c_low)
		_add_colored_tri_out(st, ring0[i], ring0[ni], ring1[ni], Vector3(0, 4, 0), c_low)
		_add_colored_tri_out(st, ring1[i], ring2[ni], ring2[i], Vector3(0, h1 + 3.0, 0), c_mid)
		_add_colored_tri_out(st, ring1[i], ring1[ni], ring2[ni], Vector3(0, h1 + 3.0, 0), c_mid)
		_add_colored_tri_out(st, ring2[i], ring2[ni], peak, Vector3(0, h2, 0), c_top)

	if add_subpeak:
		var sp_off := Vector3(base_r * 0.45, 0.0, base_r * 0.22)
		var sp_h := height * 0.65
		var sp_r := base_r * 0.55
		var sp_base: Array[Vector3] = []
		var sp_mid: Array[Vector3] = []
		for i in range(6):
			var a := (float(i) / 6.0) * TAU
			sp_base.append(sp_off + Vector3(cos(a) * sp_r, -2.0, sin(a) * sp_r))
			sp_mid.append(sp_off + Vector3(cos(a + 0.2) * sp_r * 0.5, sp_h * 0.55, sin(a + 0.2) * sp_r * 0.5))
		var sp_peak := sp_off + Vector3(0, sp_h, 0)
		for i in range(6):
			var ni := (i + 1) % 6
			var c_s := col_cliff_dark.lerp(col_tan, rng.randf_range(0.3, 0.8))
			_add_colored_tri_out(st, sp_base[i], sp_mid[ni], sp_mid[i], sp_off + Vector3(0, 3, 0), c_s)
			_add_colored_tri_out(st, sp_base[i], sp_base[ni], sp_mid[ni], sp_off + Vector3(0, 3, 0), c_s)
			_add_colored_tri_out(st, sp_mid[i], sp_mid[ni], sp_peak, sp_off + Vector3(0, sp_h * 0.5, 0), col_tan.lerp(col_peak, 0.5))

	return st.commit()

func _build_rocky_ridge_bluff(seed_val: int, base_r: float, height: float, sides: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_rock := Color(0.45, 0.38, 0.31).srgb_to_linear()
	var col_rock_light := Color(0.59, 0.49, 0.39).srgb_to_linear()
	var col_grass := Color(0.29, 0.52, 0.18).srgb_to_linear()

	var bot: Array[Vector3] = []
	var mid: Array[Vector3] = []
	var crest: Array[Vector3] = []
	for i in range(sides):
		var a := (float(i) / float(sides)) * TAU + rng.randf_range(-0.14, 0.14)
		var rb := base_r * rng.randf_range(0.88, 1.18)
		var rm := base_r * rng.randf_range(0.58, 0.80)
		var rc := base_r * rng.randf_range(0.22, 0.40)
		bot.append(Vector3(cos(a) * rb, -2.0, sin(a) * rb))
		mid.append(Vector3(cos(a + 0.1) * rm, height * rng.randf_range(0.50, 0.72), sin(a + 0.1) * rm))
		crest.append(Vector3(cos(a - 0.1) * rc, height * rng.randf_range(0.76, 1.04), sin(a - 0.1) * rc))

	var peak := Vector3(rng.randf_range(-1.8, 1.8), height * 1.15, rng.randf_range(-1.8, 1.8))
	var center := Vector3(0, height * 0.4, 0)
	for i in range(sides):
		var ni := (i + 1) % sides
		var c_low := col_rock.lerp(col_rock_light, rng.randf())
		var c_mid := col_grass if (i % 2 == 0) else col_rock_light
		var c_top := col_rock_light.lerp(col_rock, rng.randf() * 0.4)
		_add_colored_tri_out(st, bot[i], mid[ni], mid[i], center, c_low)
		_add_colored_tri_out(st, bot[i], bot[ni], mid[ni], center, c_low)
		_add_colored_tri_out(st, mid[i], crest[ni], crest[i], center, c_mid)
		_add_colored_tri_out(st, mid[i], mid[ni], crest[ni], center, c_mid)
		_add_colored_tri_out(st, crest[i], crest[ni], peak, center, c_top)

	return st.commit()

func _add_colored_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(c)

func _add_colored_tri_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, center: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a)
	var out_dir := ((a + b + c) / 3.0) - center
	if n.dot(out_dir) < 0.0:
		var tmp := b
		b = c
		c = tmp
		n = -n
	n = n.normalized()
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(c)

func _add_water_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	var n := Vector3.UP
	st.set_color(ca)
	st.set_uv(ua)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(cb)
	st.set_uv(ub)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_color(cc)
	st.set_uv(uc)
	st.set_normal(n)
	st.add_vertex(c)
