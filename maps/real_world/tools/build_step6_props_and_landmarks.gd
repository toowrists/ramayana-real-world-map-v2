@tool
extends SceneTree

const OUT_DIR := "res://maps/real_world/meshes"

func _initialize() -> void:
	ResourceSaver.save(_build_hero_banyan_tree(), OUT_DIR + "/tree_hero_banyan_mesh.res")
	ResourceSaver.save(_build_palisade_segment(), OUT_DIR + "/palisade_fence_mesh.res")
	ResourceSaver.save(_build_ruin_arch(), OUT_DIR + "/ruin_arch_mesh.res")
	ResourceSaver.save(_build_lily_pad(), OUT_DIR + "/lily_pad_mesh.res")
	ResourceSaver.save(_build_stone_ring(), OUT_DIR + "/stone_ring_circle_mesh.res")
	ResourceSaver.save(_build_smoke_puff_cluster(), OUT_DIR + "/smoke_puff_mesh.res")

	var wf_cliff := _build_art_waterfall_cliff()
	ResourceSaver.save(wf_cliff, OUT_DIR + "/waterfall_cliff_art_mesh.res")
	ResourceSaver.save(wf_cliff.create_trimesh_shape(), OUT_DIR + "/waterfall_cliff_art_shape.res")
	ResourceSaver.save(_build_double_waterfall_cascade(), OUT_DIR + "/waterfall_double_cascade_mesh.res")

	var tpl_cliff := _build_temple_cliff_backdrop()
	ResourceSaver.save(tpl_cliff, OUT_DIR + "/temple_cliff_backdrop_mesh.res")
	ResourceSaver.save(tpl_cliff.create_convex_shape(true, true), OUT_DIR + "/temple_cliff_backdrop_shape.res")

	print("Step 6 prop & landmark meshes generated.")
	quit(0)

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

func _add_tri_dir(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, dir_exp: Vector3, ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO) -> void:
	var n := (c - a).cross(b - a)
	if n.dot(dir_exp) < 0.0:
		var tmp := b
		b = c
		c = tmp
		var tu := ub
		ub = uc
		uc = tu
		n = -n
	n = n.normalized()
	st.set_uv(ua)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_uv(ub)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_uv(uc)
	st.set_normal(n)
	st.add_vertex(c)

func _add_blob(st: SurfaceTool, center: Vector3, radii: Vector3, seed_val: int, jitter: float = 0.16, col: Color = Color.WHITE) -> void:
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

func _add_box(st: SurfaceTool, center: Vector3, size: Vector3, col: Color = Color.WHITE) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var corners := [
		center + Vector3(-hx, -hy, -hz), center + Vector3(hx, -hy, -hz),
		center + Vector3(hx, -hy, hz), center + Vector3(-hx, -hy, hz),
		center + Vector3(-hx, hy, -hz), center + Vector3(hx, hy, -hz),
		center + Vector3(hx, hy, hz), center + Vector3(-hx, hy, hz),
	]
	var quads := [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7], [3, 2, 1, 0]]
	for q in quads:
		_add_tri_out(st, corners[q[0]], corners[q[1]], corners[q[2]], center, col)
		_add_tri_out(st, corners[q[0]], corners[q[2]], corners[q[3]], center, col)

func _build_hero_banyan_tree() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st_bark := SurfaceTool.new()
	st_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_prism(st_bark, Vector3(0, -0.1, 0), Vector3(0, 3.4, 0), 0.72, 0.42, 7)
	for i in range(4):
		var a := float(i) * TAU / 4.0 + 0.4
		_add_prism(st_bark, Vector3(cos(a) * 0.65, -0.1, sin(a) * 0.65), Vector3(cos(a) * 0.18, 1.8, sin(a) * 0.18), 0.25, 0.14, 5)
		_add_prism(st_bark, Vector3(0, 2.7, 0), Vector3(cos(a) * 1.9, 4.3, sin(a) * 1.9), 0.22, 0.12, 5)
	st_bark.commit(mesh)

	var st_leaf := SurfaceTool.new()
	st_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_blob(st_leaf, Vector3(0, 5.4, 0), Vector3(3.1, 2.0, 3.0), 801, 0.18)
	_add_blob(st_leaf, Vector3(-2.1, 4.4, 1.3), Vector3(2.0, 1.45, 1.9), 802, 0.18)
	_add_blob(st_leaf, Vector3(2.1, 4.5, -1.2), Vector3(2.0, 1.5, 1.9), 803, 0.18)
	_add_blob(st_leaf, Vector3(1.5, 4.3, 1.8), Vector3(1.85, 1.35, 1.85), 804, 0.18)
	_add_blob(st_leaf, Vector3(-1.6, 4.5, -1.7), Vector3(1.9, 1.4, 1.85), 805, 0.18)
	st_leaf.commit(mesh)
	return mesh

func _build_palisade_segment() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stakes := 6
	var spacing := 0.54
	for i in range(stakes):
		var sx := -1.35 + float(i) * spacing
		var h := 1.45 + (0.14 if i % 2 == 0 else -0.06)
		_add_prism(st, Vector3(sx, -0.05, 0), Vector3(sx, h - 0.25, 0), 0.13, 0.12, 5)
		_add_prism(st, Vector3(sx, h - 0.25, 0), Vector3(sx, h, 0), 0.12, 0.02, 5)
	_add_box(st, Vector3(0, 0.55, 0.08), Vector3(3.2, 0.14, 0.1))
	_add_box(st, Vector3(0, 1.0, 0.08), Vector3(3.2, 0.14, 0.1))
	return st.commit()

func _build_ruin_arch() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3(-1.35, 1.4, 0), Vector3(0.75, 2.9, 0.75))
	_add_box(st, Vector3(1.35, 1.4, 0), Vector3(0.75, 2.9, 0.75))
	_add_box(st, Vector3(-1.35, 0.22, 0), Vector3(1.05, 0.44, 1.05))
	_add_box(st, Vector3(1.35, 0.22, 0), Vector3(1.05, 0.44, 1.05))
	_add_box(st, Vector3(0, 3.05, 0), Vector3(3.75, 0.58, 0.9))
	_add_box(st, Vector3(-0.3, 3.48, 0), Vector3(2.4, 0.32, 0.75))
	return st.commit()

func _build_lily_pad() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 8
	var r := 0.55
	var center := Vector3(0, 0.02, 0)
	for i in range(segs - 1): # Leave 1 pie-slice notch like a real lily pad
		var a0 := (float(i) / float(segs)) * TAU
		var a1 := (float(i + 1) / float(segs)) * TAU
		_add_tri_dir(st, center, Vector3(cos(a1) * r, 0.02, sin(a1) * r), Vector3(cos(a0) * r, 0.02, sin(a0) * r), Vector3.UP)
	return st.commit()

func _build_stone_ring() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 20
	var r := 3.4
	for i in range(count):
		var a := (float(i) / float(count)) * TAU
		var p := Vector3(cos(a) * r, 0.03, sin(a) * r)
		_add_box(st, p, Vector3(0.7, 0.07, 0.45))
	return st.commit()

func _build_smoke_puff_cluster() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_blob(st, Vector3(0, 0.3, 0), Vector3(0.32, 0.28, 0.32), 911, 0.14)
	_add_blob(st, Vector3(0.18, 0.85, -0.1), Vector3(0.42, 0.36, 0.42), 912, 0.14)
	_add_blob(st, Vector3(0.35, 1.55, -0.22), Vector3(0.54, 0.44, 0.52), 913, 0.15)
	return st.commit()

func _build_art_waterfall_cliff() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rock_tan := Color(0.54, 0.44, 0.34).srgb_to_linear()
	var rock_dark := Color(0.38, 0.32, 0.26).srgb_to_linear()
	var grass := Color(0.30, 0.52, 0.18).srgb_to_linear()

	# Massive stepped rock flanks + high back ridge + grassy top shelf
	_add_blob(st, Vector3(-5.2, 6.4, -1.2), Vector3(4.6, 7.8, 4.4), 711, 0.22, rock_tan)
	_add_blob(st, Vector3(5.2, 6.2, -1.0), Vector3(4.6, 7.6, 4.2), 712, 0.22, rock_tan)
	_add_blob(st, Vector3(0.0, 8.2, -4.4), Vector3(6.8, 9.2, 4.2), 713, 0.20, rock_dark)
	_add_blob(st, Vector3(-2.6, 12.6, -2.6), Vector3(2.8, 3.0, 2.5), 714, 0.18, rock_tan)
	_add_blob(st, Vector3(2.6, 12.4, -2.5), Vector3(2.8, 3.0, 2.5), 715, 0.18, rock_tan)
	_add_blob(st, Vector3(0.0, 4.2, -1.8), Vector3(3.6, 5.2, 2.4), 716, 0.18, rock_dark)
	_add_blob(st, Vector3(-6.8, 2.4, 1.6), Vector3(3.0, 3.2, 2.8), 717, 0.22, grass)
	_add_blob(st, Vector3(6.8, 2.2, 1.6), Vector3(3.0, 3.0, 2.8), 718, 0.22, grass)
	return st.commit()

func _build_double_waterfall_cascade() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := [
		Vector3(0.0, 14.2, -5.0),
		Vector3(0.0, 13.8, -1.8),
		Vector3(0.0, 10.6, -0.5),
		Vector3(0.0, 6.8, 0.25),
		Vector3(0.0, 3.2, 0.85),
		Vector3(0.0, 0.05, 1.55),
	]
	var widths := [3.6, 3.8, 4.1, 4.4, 4.7, 5.2]
	for i in range(profile.size() - 1):
		var p0: Vector3 = profile[i]
		var p1: Vector3 = profile[i + 1]
		var w0: float = widths[i] * 0.5
		var w1: float = widths[i + 1] * 0.5
		var v0 := float(i) / float(profile.size() - 1)
		var v1 := float(i + 1) / float(profile.size() - 1)
		_add_tri_dir(st, p0 + Vector3(-w0, 0, 0), p0 + Vector3(w0, 0, 0), p1 + Vector3(w1, 0, 0), Vector3(0, 0.35, 1.0), Vector2(0, v0), Vector2(1, v0), Vector2(1, v1))
		_add_tri_dir(st, p0 + Vector3(-w0, 0, 0), p1 + Vector3(w1, 0, 0), p1 + Vector3(-w1, 0, 0), Vector3(0, 0.35, 1.0), Vector2(0, v0), Vector2(1, v1), Vector2(0, v1))
	return st.commit()

func _build_temple_cliff_backdrop() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rock := Color(0.47, 0.42, 0.37).srgb_to_linear()
	var rock_hi := Color(0.58, 0.53, 0.47).srgb_to_linear()
	_add_blob(st, Vector3(0, 4.2, -3.1), Vector3(5.6, 4.8, 2.8), 751, 0.20, rock)
	_add_blob(st, Vector3(-4.2, 3.0, -1.4), Vector3(2.8, 3.4, 2.6), 752, 0.22, rock_hi)
	_add_blob(st, Vector3(4.2, 3.0, -1.4), Vector3(2.8, 3.4, 2.6), 753, 0.22, rock_hi)
	_add_blob(st, Vector3(0, 6.2, -3.5), Vector3(3.6, 2.4, 2.2), 754, 0.18, rock_hi)
	return st.commit()
