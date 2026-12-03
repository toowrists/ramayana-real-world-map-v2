@tool
extends SceneTree

const OUT_DIR := "res://maps/real_world/meshes"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	ResourceSaver.save(_build_broadleaf_tree(), OUT_DIR + "/tree_broadleaf_mesh.res")
	ResourceSaver.save(_build_tall_pine_tree(), OUT_DIR + "/tree_tall_pine_mesh.res")
	ResourceSaver.save(_build_palm_tree(), OUT_DIR + "/tree_palm_mesh.res")
	ResourceSaver.save(_build_bush_cluster(), OUT_DIR + "/bush_cluster_mesh.res")
	ResourceSaver.save(_build_fern_tuft(), OUT_DIR + "/fern_tuft_mesh.res")

	var rock_a := _build_faceted_rock(101, Vector3(1.25, 0.9, 1.15))
	ResourceSaver.save(rock_a, OUT_DIR + "/rock_boulder_a_mesh.res")
	ResourceSaver.save(rock_a.create_convex_shape(true, true), OUT_DIR + "/rock_boulder_a_shape.res")

	var rock_b := _build_faceted_rock(202, Vector3(0.95, 0.65, 0.85))
	ResourceSaver.save(rock_b, OUT_DIR + "/rock_boulder_b_mesh.res")
	ResourceSaver.save(rock_b.create_convex_shape(true, true), OUT_DIR + "/rock_boulder_b_shape.res")

	ResourceSaver.save(_build_fallen_log(), OUT_DIR + "/fallen_log_mesh.res")
	ResourceSaver.save(_build_standing_stone(), OUT_DIR + "/standing_stone_mesh.res")

	var wf_cliff := _build_waterfall_cliff()
	ResourceSaver.save(wf_cliff, OUT_DIR + "/waterfall_cliff_mesh.res")
	ResourceSaver.save(wf_cliff.create_trimesh_shape(), OUT_DIR + "/waterfall_cliff_shape.res")

	ResourceSaver.save(_build_waterfall_cascade(), OUT_DIR + "/waterfall_cascade_mesh.res")

	print("Step 4 low-poly meshes generated in: ", OUT_DIR)
	quit(0)

func _add_tri_outward(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, center: Vector3) -> void:
	var n := (c - a).cross(b - a)
	var out_dir := ((a + b + c) / 3.0) - center
	if n.dot(out_dir) < 0.0:
		var tmp := b
		b = c
		c = tmp
		n = -n
	n = n.normalized()
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)

func _add_tri_dir(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, expected_dir: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.dot(expected_dir) < 0.0:
		var tmp := b
		b = c
		c = tmp
		n = -n
	n = n.normalized()
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)

func _add_faceted_blob(st: SurfaceTool, center: Vector3, radii: Vector3, seed_val: int, jitter: float = 0.16) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	# Subdivided octahedron / low-poly faceted sphere (lat=4, lon=7)
	var rings := 4
	var sectors := 7
	var grid: Array[Array] = []
	for r in range(rings + 1):
		var v := float(r) / float(rings)
		var phi := v * PI
		var row: Array[Vector3] = []
		for s in range(sectors):
			var u := float(s) / float(sectors)
			var theta := u * TAU
			var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			var scale_j := 1.0 + rng.randf_range(-jitter, jitter)
			if r == 0 or r == rings:
				scale_j = 1.0
			row.append(center + Vector3(dir.x * radii.x, dir.y * radii.y, dir.z * radii.z) * scale_j)
		grid.append(row)

	for r in range(rings):
		for s in range(sectors):
			var ns := (s + 1) % sectors
			var p00: Vector3 = grid[r][s]
			var p10: Vector3 = grid[r][ns]
			var p01: Vector3 = grid[r + 1][s]
			var p11: Vector3 = grid[r + 1][ns]
			if r > 0:
				_add_tri_outward(st, p00, p10, p11, center)
			if r < rings - 1:
				_add_tri_outward(st, p00, p11, p01, center)

func _add_tapered_prism(st: SurfaceTool, bottom_center: Vector3, top_center: Vector3, r_bot: float, r_top: float, sides: int, cap_ends: bool = true) -> void:
	var axis := (top_center - bottom_center).normalized()
	var ref := Vector3.FORWARD if absf(axis.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var side_u := axis.cross(ref).normalized()
	var side_v := axis.cross(side_u).normalized()
	var mid := (bottom_center + top_center) * 0.5

	var bot_pts: Array[Vector3] = []
	var top_pts: Array[Vector3] = []
	for i in range(sides):
		var a := (float(i) / float(sides)) * TAU
		var offset := side_u * cos(a) + side_v * sin(a)
		bot_pts.append(bottom_center + offset * r_bot)
		top_pts.append(top_center + offset * r_top)

	for i in range(sides):
		var ni := (i + 1) % sides
		_add_tri_outward(st, bot_pts[i], bot_pts[ni], top_pts[ni], mid)
		_add_tri_outward(st, bot_pts[i], top_pts[ni], top_pts[i], mid)
		if cap_ends:
			_add_tri_outward(st, bottom_center, bot_pts[ni], bot_pts[i], mid)
			_add_tri_outward(st, top_center, top_pts[i], top_pts[ni], mid)

func _build_broadleaf_tree() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	# Surface 0: Bark
	var st_bark := SurfaceTool.new()
	st_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tapered_prism(st_bark, Vector3(0, -0.1, 0), Vector3(0.08, 3.3, 0.05), 0.36, 0.2, 6, true)
	_add_tapered_prism(st_bark, Vector3(0.04, 2.2, 0.02), Vector3(-0.75, 3.6, 0.35), 0.16, 0.09, 5, true)
	_add_tapered_prism(st_bark, Vector3(0.06, 2.5, 0.03), Vector3(0.85, 3.8, -0.3), 0.16, 0.09, 5, true)
	st_bark.commit(mesh)

	# Surface 1: Foliage canopy clusters
	var st_leaf := SurfaceTool.new()
	st_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_faceted_blob(st_leaf, Vector3(0.0, 4.7, 0.0), Vector3(2.1, 1.65, 2.0), 11, 0.18)
	_add_faceted_blob(st_leaf, Vector3(-1.05, 3.9, 0.55), Vector3(1.4, 1.15, 1.35), 12, 0.18)
	_add_faceted_blob(st_leaf, Vector3(1.0, 4.1, -0.45), Vector3(1.45, 1.2, 1.4), 13, 0.18)
	st_leaf.commit(mesh)
	return mesh

func _build_tall_pine_tree() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st_bark := SurfaceTool.new()
	st_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tapered_prism(st_bark, Vector3(0, -0.1, 0), Vector3(0, 6.8, 0), 0.32, 0.12, 6, true)
	st_bark.commit(mesh)

	var st_leaf := SurfaceTool.new()
	st_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tapered_prism(st_leaf, Vector3(0, 2.2, 0), Vector3(0.05, 4.8, 0), 2.1, 0.25, 7, true)
	_add_tapered_prism(st_leaf, Vector3(0, 4.0, 0), Vector3(-0.05, 6.6, 0.04), 1.65, 0.2, 7, true)
	_add_tapered_prism(st_leaf, Vector3(0, 5.7, 0), Vector3(0, 8.4, 0), 1.15, 0.06, 6, true)
	st_leaf.commit(mesh)
	return mesh

func _build_palm_tree() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st_bark := SurfaceTool.new()
	st_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p0 := Vector3(0, -0.1, 0)
	var p1 := Vector3(0.18, 1.8, 0.08)
	var p2 := Vector3(0.45, 3.6, 0.15)
	var p3 := Vector3(0.6, 5.3, 0.12)
	_add_tapered_prism(st_bark, p0, p1, 0.3, 0.24, 6, true)
	_add_tapered_prism(st_bark, p1, p2, 0.24, 0.19, 6, true)
	_add_tapered_prism(st_bark, p2, p3, 0.19, 0.14, 6, true)
	st_bark.commit(mesh)

	var st_leaf := SurfaceTool.new()
	st_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown := p3 + Vector3(0, 0.1, 0)
	var fronds := 7
	for i in range(fronds):
		var a := (float(i) / float(fronds)) * TAU + 0.2
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-sin(a), 0.0, cos(a))
		var mid := crown + dir * 1.15 + Vector3(0, 0.45, 0)
		var tip := crown + dir * 2.35 + Vector3(0, -0.45, 0)
		var w_mid := 0.42
		var spine := crown + dir * 1.1 + Vector3(0, 0.56, 0)
		# Two angled upper blades + underside so visible from both above & below
		_add_tri_dir(st_leaf, crown, mid + side * w_mid, spine, Vector3.UP)
		_add_tri_dir(st_leaf, crown, spine, mid - side * w_mid, Vector3.UP)
		_add_tri_dir(st_leaf, spine, mid + side * w_mid, tip, Vector3.UP)
		_add_tri_dir(st_leaf, spine, tip, mid - side * w_mid, Vector3.UP)
		_add_tri_dir(st_leaf, crown, mid + side * w_mid, spine, Vector3.DOWN)
		_add_tri_dir(st_leaf, crown, spine, mid - side * w_mid, Vector3.DOWN)
		_add_tri_dir(st_leaf, spine, mid + side * w_mid, tip, Vector3.DOWN)
		_add_tri_dir(st_leaf, spine, tip, mid - side * w_mid, Vector3.DOWN)
	st_leaf.commit(mesh)
	return mesh

func _build_bush_cluster() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_faceted_blob(st, Vector3(0.0, 0.45, 0.0), Vector3(0.75, 0.55, 0.72), 31, 0.22)
	_add_faceted_blob(st, Vector3(0.42, 0.34, 0.25), Vector3(0.5, 0.4, 0.48), 32, 0.22)
	_add_faceted_blob(st, Vector3(-0.38, 0.36, -0.2), Vector3(0.52, 0.42, 0.5), 33, 0.22)
	return st.commit()

func _build_fern_tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blades := 6
	for i in range(blades):
		var a := (float(i) / float(blades)) * TAU + (0.25 if i % 2 == 0 else -0.1)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-sin(a), 0.0, cos(a))
		var base_l := side * 0.09
		var base_r := -side * 0.09
		var tip := dir * (0.48 if i % 2 == 0 else 0.36) + Vector3(0, 0.42 if i % 2 == 0 else 0.3, 0)
		_add_tri_dir(st, base_l, base_r, tip, Vector3.UP + dir * 0.4)
		_add_tri_dir(st, base_l, base_r, tip, Vector3.DOWN - dir * 0.4)
	return st.commit()

func _build_faceted_rock(seed_val: int, radii: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_faceted_blob(st, Vector3(0, radii.y * 0.45, 0), radii, seed_val, 0.28)
	return st.commit()

func _build_fallen_log() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tapered_prism(st, Vector3(-1.6, 0.24, 0.0), Vector3(1.6, 0.22, 0.12), 0.32, 0.25, 7, true)
	_add_tapered_prism(st, Vector3(0.4, 0.24, 0.05), Vector3(0.95, 0.55, 0.45), 0.14, 0.08, 5, true)
	return st.commit()

func _build_standing_stone() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tapered_prism(st, Vector3(0, -0.1, 0), Vector3(0.05, 2.7, 0), 0.65, 0.46, 5, true)
	_add_tapered_prism(st, Vector3(0.05, 2.7, 0), Vector3(0.06, 3.35, 0.02), 0.46, 0.16, 5, true)
	return st.commit()

func _build_waterfall_cliff() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Stepped rocky cliff flank left, back upper ridge, and flank right around cascade chute
	_add_faceted_blob(st, Vector3(-4.2, 5.2, -1.2), Vector3(3.8, 6.2, 3.6), 701, 0.24)
	_add_faceted_blob(st, Vector3(4.2, 5.0, -1.0), Vector3(3.8, 6.0, 3.5), 702, 0.24)
	_add_faceted_blob(st, Vector3(0.0, 6.8, -3.2), Vector3(5.2, 7.6, 3.4), 703, 0.22)
	_add_faceted_blob(st, Vector3(0.0, 3.4, -1.3), Vector3(2.8, 4.0, 2.1), 704, 0.2)
	_add_faceted_blob(st, Vector3(-5.8, 2.1, 1.4), Vector3(2.6, 2.8, 2.4), 705, 0.25)
	_add_faceted_blob(st, Vector3(5.8, 2.0, 1.4), Vector3(2.6, 2.7, 2.4), 706, 0.25)
	return st.commit()

func _build_waterfall_cascade() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Multi-tier low-poly cascade ribbon flowing down +Z forward into the pool
	var profile := [
		Vector3(0.0, 12.2, -2.5),
		Vector3(0.0, 11.4, -0.9),
		Vector3(0.0, 8.2, -0.35),
		Vector3(0.0, 5.4, 0.15),
		Vector3(0.0, 2.4, 0.55),
		Vector3(0.0, 0.1, 1.05),
	]
	var widths := [2.3, 2.4, 2.5, 2.7, 2.9, 3.3]
	for i in range(profile.size() - 1):
		var p0: Vector3 = profile[i]
		var p1: Vector3 = profile[i + 1]
		var w0: float = widths[i] * 0.5
		var w1: float = widths[i + 1] * 0.5
		var l0 := p0 + Vector3(-w0, 0, 0)
		var r0 := p0 + Vector3(w0, 0, 0)
		var l1 := p1 + Vector3(-w1, 0, 0)
		var r1 := p1 + Vector3(w1, 0, 0)
		_add_tri_dir(st, l0, r0, r1, Vector3(0, 0.3, 1.0))
		_add_tri_dir(st, l0, r1, l1, Vector3(0, 0.3, 1.0))
		_add_tri_dir(st, l0, r0, r1, Vector3(0, -0.3, -1.0))
		_add_tri_dir(st, l0, r1, l1, Vector3(0, -0.3, -1.0))
	return st.commit()
