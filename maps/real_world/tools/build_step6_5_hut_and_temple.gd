@tool
extends SceneTree

const OUT_DIR := "res://maps/real_world/meshes"

func _initialize() -> void:
	# 1. Hut Interior Meshes
	ResourceSaver.save(_build_hut_hollow_thatch_roof(), OUT_DIR + "/hut_roof_thatch_mesh.res")
	ResourceSaver.save(_build_hut_bamboo_rafters(), OUT_DIR + "/hut_bamboo_rafters_mesh.res")
	ResourceSaver.save(_build_lathe_pot(0.28, 0.44, 0.56, 8), OUT_DIR + "/hut_clay_pot_large_mesh.res")
	ResourceSaver.save(_build_lathe_pot(0.18, 0.30, 0.38, 8), OUT_DIR + "/hut_clay_pot_medium_mesh.res")
	ResourceSaver.save(_build_lathe_bowl(0.18, 0.11, 8), OUT_DIR + "/hut_clay_bowl_mesh.res")
	ResourceSaver.save(_build_chulha_hearth(), OUT_DIR + "/hut_chulha_hearth_mesh.res")
	ResourceSaver.save(_build_hanging_basket(), OUT_DIR + "/hut_hanging_basket_mesh.res")
	ResourceSaver.save(_build_utensil_rack(), OUT_DIR + "/hut_utensil_rack_mesh.res")
	ResourceSaver.save(_build_shelf_cabinet(), OUT_DIR + "/hut_shelf_cabinet_mesh.res")

	# 2. Grand Mountain Temple Meshes
	var cliff_m := _build_temple_grand_cliff()
	ResourceSaver.save(cliff_m, OUT_DIR + "/temple_cliff_grand_mesh.res")
	ResourceSaver.save(cliff_m.create_trimesh_shape(), OUT_DIR + "/temple_cliff_grand_shape.res")

	ResourceSaver.save(_build_temple_plaza_tiles(), OUT_DIR + "/temple_plaza_tiles_mesh.res")
	ResourceSaver.save(_build_temple_carved_pillar(), OUT_DIR + "/temple_carved_pillar_mesh.res")
	ResourceSaver.save(_build_temple_sanctum_portal(), OUT_DIR + "/temple_sanctum_portal_mesh.res")
	ResourceSaver.save(_build_temple_guardian_statue(), OUT_DIR + "/temple_guardian_statue_mesh.res")

	var bld_m := _build_temple_retaining_boulders()
	ResourceSaver.save(bld_m, OUT_DIR + "/temple_retaining_boulders_mesh.res")
	ResourceSaver.save(bld_m.create_trimesh_shape(), OUT_DIR + "/temple_retaining_boulders_shape.res")

	print("Step 6.5 hut & temple meshes generated.")
	quit(0)

# --- Geometry Helpers ---

func _add_tri_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, center: Vector3, col: Color = Color.WHITE) -> void:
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

func _add_box(st: SurfaceTool, center: Vector3, size: Vector3, col: Color = Color.WHITE) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var c := [
		center + Vector3(-hx, -hy, -hz), center + Vector3(hx, -hy, -hz),
		center + Vector3(hx, -hy, hz), center + Vector3(-hx, -hy, hz),
		center + Vector3(-hx, hy, -hz), center + Vector3(hx, hy, -hz),
		center + Vector3(hx, hy, hz), center + Vector3(-hx, hy, hz),
	]
	var quads := [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7], [3, 2, 1, 0]]
	for q in quads:
		_add_tri_out(st, c[q[0]], c[q[1]], c[q[2]], center, col)
		_add_tri_out(st, c[q[0]], c[q[2]], c[q[3]], center, col)

func _add_prism(st: SurfaceTool, p_bot: Vector3, p_top: Vector3, r_bot: float, r_top: float, sides: int, col: Color = Color.WHITE) -> void:
	var axis := (p_top - p_bot).normalized()
	var ref := Vector3.FORWARD if absf(axis.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var u := axis.cross(ref).normalized()
	var v := axis.cross(u).normalized()
	var mid := (p_bot + p_top) * 0.5
	var bp: Array[Vector3] = []
	var tp: Array[Vector3] = []
	for i in range(sides):
		var a := (float(i) / float(sides)) * TAU
		var off := u * cos(a) + v * sin(a)
		bp.append(p_bot + off * r_bot)
		tp.append(p_top + off * r_top)
	for i in range(sides):
		var ni := (i + 1) % sides
		_add_tri_out(st, bp[i], bp[ni], tp[ni], mid, col)
		_add_tri_out(st, bp[i], tp[ni], tp[i], mid, col)
		_add_tri_out(st, p_bot, bp[ni], bp[i], mid, col)
		_add_tri_out(st, p_top, tp[i], tp[ni], mid, col)

func _add_blob(st: SurfaceTool, center: Vector3, radii: Vector3, seed_val: int, jitter: float = 0.2, col: Color = Color.WHITE) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var rings := 4
	var sectors := 7
	var grid: Array[Array] = []
	for r in range(rings + 1):
		var phi := (float(r) / float(rings)) * PI
		var row: Array[Vector3] = []
		for s in range(sectors):
			var theta := (float(s) / float(sectors)) * TAU
			var d := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			var sc := 1.0 + (rng.randf_range(-jitter, jitter) if (r > 0 and r < rings) else 0.0)
			row.append(center + Vector3(d.x * radii.x, d.y * radii.y, d.z * radii.z) * sc)
		grid.append(row)
	for r in range(rings):
		for s in range(sectors):
			var ns := (s + 1) % sectors
			if r > 0:
				_add_tri_out(st, grid[r][s], grid[r][ns], grid[r + 1][ns], center, col)
			if r < rings - 1:
				_add_tri_out(st, grid[r][s], grid[r + 1][ns], grid[r + 1][s], center, col)

# --- 1. Hut Interior Meshes ---

func _build_hut_hollow_thatch_roof() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Ridge runs along X (-4.55..+4.55) at Y=4.55; slopes drop along -Z and +Z to eave Y=2.55 at Z=+-4.05
	var ridge_y := 4.55
	var eave_y := 2.55
	var half_x := 4.55
	var half_z := 4.05
	var thick := 0.22

	# Front roof slab (+Z slope) and Back roof slab (-Z slope), constructed from quad strips for clean thickness
	for side_sign in [-1.0, 1.0]:
		var top_r0 := Vector3(-half_x, ridge_y, 0.0)
		var top_r1 := Vector3(half_x, ridge_y, 0.0)
		var top_e0 := Vector3(-half_x, eave_y, side_sign * half_z)
		var top_e1 := Vector3(half_x, eave_y, side_sign * half_z)

		var bot_r0 := top_r0 + Vector3(0, -thick, 0)
		var bot_r1 := top_r1 + Vector3(0, -thick, 0)
		var bot_e0 := top_e0 + Vector3(0, -thick, 0)
		var bot_e1 := top_e1 + Vector3(0, -thick, 0)
		var c := (top_r0 + top_e1 + bot_r0) / 3.0

		# Top, Bottom (underside), Eave edge, Left & Right gables
		_add_tri_out(st, top_r0, top_r1, top_e1, c)
		_add_tri_out(st, top_r0, top_e1, top_e0, c)
		_add_tri_out(st, bot_r0, bot_e1, bot_r1, c)
		_add_tri_out(st, bot_r0, bot_e0, bot_e1, c)
		_add_tri_out(st, top_e0, top_e1, bot_e1, c)
		_add_tri_out(st, top_e0, bot_e1, bot_e0, c)
		_add_tri_out(st, top_r0, top_e0, bot_e0, c)
		_add_tri_out(st, top_r0, bot_e0, bot_r0, c)
		_add_tri_out(st, top_r1, bot_e1, top_e1, c)
		_add_tri_out(st, top_r1, bot_r1, bot_e1, c)
	return st.commit()

func _build_hut_bamboo_rafters() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ridge_y := 4.26
	var eave_y := 2.28
	var half_x := 4.45
	var half_z := 3.95

	# Main ridge bamboo pole
	_add_prism(st, Vector3(-half_x, ridge_y, 0.0), Vector3(half_x, ridge_y, 0.0), 0.09, 0.09, 6)
	# Eave bamboo purlins & mid purlins on both slopes
	for side_sign in [-1.0, 1.0]:
		_add_prism(st, Vector3(-half_x, eave_y, side_sign * half_z), Vector3(half_x, eave_y, side_sign * half_z), 0.075, 0.075, 6)
		_add_prism(st, Vector3(-half_x, lerpf(ridge_y, eave_y, 0.5), side_sign * half_z * 0.5), Vector3(half_x, lerpf(ridge_y, eave_y, 0.5), side_sign * half_z * 0.5), 0.06, 0.06, 6)

	# 11 angled bamboo rafters across X
	for i in range(11):
		var rx := lerpf(-3.9, 3.9, float(i) / 10.0)
		for side_sign in [-1.0, 1.0]:
			_add_prism(st, Vector3(rx, ridge_y, 0.0), Vector3(rx, eave_y, side_sign * half_z), 0.05, 0.045, 5)
	# Two interior tie beams spanning front-to-back at wall tops
	_add_prism(st, Vector3(-2.4, 2.75, -3.1), Vector3(-2.4, 2.75, 3.1), 0.07, 0.07, 6)
	_add_prism(st, Vector3(2.4, 2.75, -3.1), Vector3(2.4, 2.75, 3.1), 0.07, 0.07, 6)
	return st.commit()

func _build_lathe_pot(neck_r: float, belly_r: float, height: float, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := [
		Vector2(belly_r * 0.55, 0.0),
		Vector2(belly_r, height * 0.42),
		Vector2(belly_r * 0.85, height * 0.72),
		Vector2(neck_r * 0.85, height * 0.86),
		Vector2(neck_r, height),
	]
	var center := Vector3(0, height * 0.45, 0)
	var rings: Array[Array] = []
	for pt in profile:
		var ring: Array[Vector3] = []
		for i in range(sides):
			var a := (float(i) / float(sides)) * TAU
			ring.append(Vector3(cos(a) * pt.x, pt.y, sin(a) * pt.x))
		rings.append(ring)

	for r in range(rings.size() - 1):
		for i in range(sides):
			var ni := (i + 1) % sides
			_add_tri_out(st, rings[r][i], rings[r][ni], rings[r + 1][ni], center)
			_add_tri_out(st, rings[r][i], rings[r + 1][ni], rings[r + 1][i], center)
	var bot_c := Vector3(0, 0.0, 0)
	var top_c := Vector3(0, height * 0.92, 0)
	for i in range(sides):
		var ni := (i + 1) % sides
		_add_tri_out(st, bot_c, rings[0][ni], rings[0][i], center)
		_add_tri_out(st, top_c, rings[rings.size() - 1][i], rings[rings.size() - 1][ni], Vector3(0, height * 1.1, 0))
	return st.commit()

func _build_lathe_bowl(radius: float, height: float, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_prism(st, Vector3(0, 0, 0), Vector3(0, height, 0), radius * 0.55, radius, sides)
	return st.commit()

func _build_chulha_hearth() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Traditional mud chulha horseshoe stove (base, left cheek, right cheek, back wall, top rim)
	_add_box(st, Vector3(0, 0.08, 0), Vector3(0.95, 0.16, 0.95))
	_add_box(st, Vector3(-0.34, 0.34, 0.04), Vector3(0.24, 0.40, 0.84))
	_add_box(st, Vector3(0.34, 0.34, 0.04), Vector3(0.24, 0.40, 0.84))
	_add_box(st, Vector3(0, 0.34, -0.32), Vector3(0.92, 0.40, 0.24))
	_add_box(st, Vector3(0, 0.51, -0.05), Vector3(0.74, 0.08, 0.68))
	return st.commit()

func _build_hanging_basket() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_prism(st, Vector3(0, 0.0, 0), Vector3(0, 0.32, 0), 0.18, 0.30, 8)
	# Three thin suspension ropes meeting at top hook
	for i in range(3):
		var a := float(i) * TAU / 3.0
		_add_prism(st, Vector3(cos(a) * 0.26, 0.30, sin(a) * 0.26), Vector3(0, 1.15, 0), 0.015, 0.015, 4)
	return st.commit()

func _build_utensil_rack() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Wall bar
	_add_box(st, Vector3(0, 0, 0), Vector3(0.06, 0.10, 0.95))
	# Hanging pan (left)
	_add_prism(st, Vector3(0.06, -0.04, -0.28), Vector3(0.06, -0.26, -0.28), 0.02, 0.02, 4)
	_add_prism(st, Vector3(0.03, -0.38, -0.28), Vector3(0.09, -0.38, -0.28), 0.16, 0.16, 8)
	# Two hanging ladles (center & right)
	_add_prism(st, Vector3(0.06, -0.02, 0.04), Vector3(0.06, -0.34, 0.04), 0.018, 0.018, 4)
	_add_prism(st, Vector3(0.03, -0.40, 0.04), Vector3(0.09, -0.40, 0.04), 0.06, 0.06, 6)
	_add_prism(st, Vector3(0.06, -0.02, 0.28), Vector3(0.06, -0.30, 0.28), 0.018, 0.018, 4)
	_add_prism(st, Vector3(0.03, -0.35, 0.28), Vector3(0.09, -0.35, 0.28), 0.05, 0.05, 6)
	return st.commit()

func _build_shelf_cabinet() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Thick mud-plaster cabinet shell (back, left, right, 4 horizontal shelves)
	_add_box(st, Vector3(0, 1.05, -0.22), Vector3(1.56, 2.10, 0.12))
	_add_box(st, Vector3(-0.71, 1.05, 0.04), Vector3(0.14, 2.10, 0.56))
	_add_box(st, Vector3(0.71, 1.05, 0.04), Vector3(0.14, 2.10, 0.56))
	_add_box(st, Vector3(0, 0.08, 0.04), Vector3(1.56, 0.16, 0.56))
	_add_box(st, Vector3(0, 0.76, 0.04), Vector3(1.32, 0.10, 0.52))
	_add_box(st, Vector3(0, 1.44, 0.04), Vector3(1.32, 0.10, 0.52))
	_add_box(st, Vector3(0, 2.04, 0.04), Vector3(1.56, 0.14, 0.58))
	return st.commit()

# --- 2. Grand Mountain Temple Meshes ---

func _build_temple_grand_cliff() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rock_tan := Color(0.54, 0.45, 0.35).srgb_to_linear()
	var rock_grey := Color(0.45, 0.42, 0.39).srgb_to_linear()
	var rock_dark := Color(0.35, 0.31, 0.27).srgb_to_linear()
	var moss := Color(0.28, 0.49, 0.18).srgb_to_linear()

	# Massive grounded layered mountain cliff backdrop cradling the sanctum (no floating overhangs)
	_add_blob(st, Vector3(0.0, 4.4, -5.8), Vector3(6.2, 5.4, 3.4), 3101, 0.14, rock_grey)
	_add_blob(st, Vector3(-4.6, 3.8, -4.5), Vector3(3.8, 4.5, 3.0), 3102, 0.16, rock_tan)
	_add_blob(st, Vector3(4.6, 3.8, -4.5), Vector3(3.8, 4.5, 3.0), 3103, 0.16, rock_tan)
	_add_blob(st, Vector3(-2.6, 7.2, -5.8), Vector3(3.5, 3.2, 2.8), 3104, 0.16, rock_dark)
	_add_blob(st, Vector3(2.8, 7.0, -5.8), Vector3(3.3, 3.0, 2.7), 3105, 0.16, rock_tan)
	_add_blob(st, Vector3(-5.3, 1.6, -2.5), Vector3(2.2, 2.4, 2.3), 3106, 0.14, rock_grey)
	_add_blob(st, Vector3(5.3, 1.6, -2.5), Vector3(2.2, 2.4, 2.3), 3107, 0.14, rock_grey)
	_add_blob(st, Vector3(-4.9, 2.4, -3.5), Vector3(2.5, 2.8, 2.4), 3109, 0.14, rock_dark)
	_add_blob(st, Vector3(4.9, 2.4, -3.5), Vector3(2.5, 2.8, 2.4), 3110, 0.14, rock_dark)
	# Subtle mossy rocky cap facets
	_add_blob(st, Vector3(0.0, 9.0, -6.2), Vector3(4.0, 1.7, 2.4), 3108, 0.15, moss)
	return st.commit()

func _build_temple_plaza_tiles() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6502
	var cols := 8
	var rows := 5
	var tile_w := 8.4 / float(cols)
	var tile_d := 5.0 / float(rows)
	var base_a := Color(0.58, 0.55, 0.49).srgb_to_linear()
	var base_b := Color(0.47, 0.45, 0.41).srgb_to_linear()
	var c_trim := Color(0.44, 0.41, 0.37).srgb_to_linear()

	for rz in range(rows):
		for cx in range(cols):
			var tx := -4.2 + (float(cx) + 0.5) * tile_w
			var tz := -1.8 + (float(rz) + 0.5) * tile_d
			var h_jit := rng.randf_range(0.03, 0.06)
			var col := base_a.lerp(base_b, rng.randf())
			_add_box(st, Vector3(tx, 1.35 + h_jit * 0.5, tz), Vector3(tile_w * 0.92, h_jit, tile_d * 0.92), col)

	# Low weathered stone platform edge curbing / railing blocks (keeping center X=-2.0..+2.0 stair open!)
	for i in range(4):
		var pz := lerpf(-1.2, 2.5, float(i) / 3.0)
		_add_box(st, Vector3(-4.22, 1.54, pz), Vector3(0.36, 0.32, 0.95), c_trim)
		_add_box(st, Vector3(4.22, 1.54, pz), Vector3(0.36, 0.32, 0.95), c_trim)
	_add_box(st, Vector3(-3.05, 1.54, 3.05), Vector3(1.9, 0.32, 0.34), c_trim)
	_add_box(st, Vector3(3.05, 1.54, 3.05), Vector3(1.9, 0.32, 0.34), c_trim)
	return st.commit()

func _build_temple_carved_pillar() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_base := Color(0.50, 0.48, 0.44).srgb_to_linear()
	var c_shaft := Color(0.60, 0.57, 0.51).srgb_to_linear()
	var c_carve := Color(0.42, 0.40, 0.37).srgb_to_linear()

	# Stepped square base
	_add_box(st, Vector3(0, 0.16, 0), Vector3(1.12, 0.32, 1.12), c_base)
	_add_box(st, Vector3(0, 0.42, 0), Vector3(0.92, 0.20, 0.92), c_carve)
	# Main carved shaft + decorative stone band rings
	_add_box(st, Vector3(0, 1.85, 0), Vector3(0.68, 2.66, 0.68), c_shaft)
	_add_box(st, Vector3(0, 1.15, 0), Vector3(0.76, 0.22, 0.76), c_carve)
	_add_box(st, Vector3(0, 2.45, 0), Vector3(0.76, 0.22, 0.76), c_carve)
	# Ornate stepped capital
	_add_box(st, Vector3(0, 3.30, 0), Vector3(0.94, 0.24, 0.94), c_carve)
	_add_box(st, Vector3(0, 3.52, 0), Vector3(1.16, 0.22, 1.16), c_base)
	return st.commit()

func _build_temple_sanctum_portal() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_stone := Color(0.58, 0.55, 0.49).srgb_to_linear()
	var c_trim := Color(0.45, 0.43, 0.39).srgb_to_linear()
	var c_emblem := Color(0.68, 0.62, 0.50).srgb_to_linear()

	# Inner sanctum threshold & 3 flush stone steps up from main plaza (Y=1.38 -> 1.90)
	_add_box(st, Vector3(0, 1.64, -2.65), Vector3(4.8, 0.52, 1.75), c_trim)
	_add_box(st, Vector3(0, 1.46, -0.95), Vector3(3.1, 0.16, 0.52), c_stone)
	_add_box(st, Vector3(0, 1.56, -1.35), Vector3(2.95, 0.34, 0.46), c_stone)
	_add_box(st, Vector3(0, 1.65, -1.68), Vector3(2.85, 0.50, 0.34), c_trim)

	# Hollow Sanctum rear & flanking carved stone walls (open 1.76m doorway at X=-0.88..+0.88)
	_add_box(st, Vector3(-1.62, 3.15, -2.62), Vector3(1.48, 2.55, 1.72), c_trim)
	_add_box(st, Vector3(1.62, 3.15, -2.62), Vector3(1.48, 2.55, 1.72), c_trim)
	_add_box(st, Vector3(0, 3.15, -3.32), Vector3(4.72, 2.55, 0.44), c_trim)
	# Sanctum stone roof slab spanning side & rear walls
	_add_box(st, Vector3(0, 4.30, -2.55), Vector3(5.05, 0.42, 1.95), c_stone)

	# Twin carved portal jamb pillars & upper decorative temple cornice
	_add_box(st, Vector3(-1.12, 2.98, -1.78), Vector3(0.48, 2.25, 0.48), c_stone)
	_add_box(st, Vector3(1.12, 2.98, -1.78), Vector3(0.48, 2.25, 0.48), c_stone)
	# Ornate carved lintel frieze, stepped architrave roof & upper shikhara spire crown
	_add_box(st, Vector3(0, 4.28, -1.85), Vector3(3.9, 0.46, 0.85), c_stone)
	_add_box(st, Vector3(0, 4.68, -2.25), Vector3(4.3, 0.36, 1.65), c_trim)
	_add_box(st, Vector3(0, 5.04, -2.35), Vector3(3.1, 0.36, 1.35), c_stone)
	_add_box(st, Vector3(0, 5.42, -2.42), Vector3(1.9, 0.40, 1.05), c_trim)
	# Central carved geometric arch emblem above portal
	_add_prism(st, Vector3(0, 4.55, -1.42), Vector3(0, 4.55, -1.28), 0.46, 0.40, 6, c_emblem)
	return st.commit()

func _build_temple_guardian_statue() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_base := Color(0.48, 0.46, 0.42).srgb_to_linear()
	var c_idol := Color(0.60, 0.57, 0.51).srgb_to_linear()
	# Stepped plinth + seated figure silhouette
	_add_box(st, Vector3(0, 0.2, 0), Vector3(1.35, 0.40, 1.35), c_base)
	_add_box(st, Vector3(0, 0.48, 0), Vector3(1.05, 0.18, 1.05), c_idol)
	_add_box(st, Vector3(0, 0.72, 0), Vector3(0.75, 0.30, 0.65), c_idol) # Crossed base
	_add_prism(st, Vector3(0, 0.85, 0), Vector3(0, 1.48, 0), 0.32, 0.24, 6, c_idol) # Torso
	_add_blob(st, Vector3(0, 1.72, 0), Vector3(0.20, 0.24, 0.20), 6599, 0.08, c_idol) # Head
	return st.commit()

func _build_temple_retaining_boulders() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_a := Color(0.50, 0.47, 0.42).srgb_to_linear()
	var c_b := Color(0.42, 0.39, 0.35).srgb_to_linear()

	# Tightly hug platform perimeter X=+-4.35, leaving central X = -2.0..+2.0 stair completely clear!
	var spots := [
		Vector3(-4.35, 0.65, 2.7), Vector3(-4.45, 0.72, 0.8), Vector3(-4.45, 0.78, -1.1),
		Vector3(4.35, 0.65, 2.7), Vector3(4.45, 0.72, 0.8), Vector3(4.45, 0.78, -1.1),
		Vector3(-3.05, 0.66, 3.25), Vector3(3.05, 0.66, 3.25),
	]
	for i in range(spots.size()):
		var col := c_a if i % 2 == 0 else c_b
		_add_blob(st, spots[i], Vector3(0.95, 0.88, 1.0), 4000 + i, 0.22, col)
	return st.commit()
