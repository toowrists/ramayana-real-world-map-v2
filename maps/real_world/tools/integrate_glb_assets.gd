@tool
extends SceneTree

const MESH_OUT := "res://maps/real_world/meshes/imported"
const MAT_DIR := "res://maps/real_world/materials"
const TEX_DIR := "res://maps/real_world/textures"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MESH_OUT))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MAT_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://maps/real_world/assets/vegetation"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://maps/real_world/assets/rocks"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://maps/real_world/assets/props"))

	_create_all_materials()
	_extract_and_optimize_glbs()
	_build_reusable_scenes()

	print("GLB assets integrated, PBR materials saved, reusable scenes created.")
	quit(0)

# --- 1. PBR Materials ---

func _load_tex(file: String) -> Texture2D:
	return load("%s/%s" % [TEX_DIR, file]) as Texture2D

func _make_std_pbr(
	out_name: String,
	prefix: String,
	tint: Color = Color.WHITE,
	uv_scale: Vector3 = Vector3.ONE,
	normal_scale: float = 1.0,
	rough_val: float = 1.0,
	double_sided: bool = false,
	alpha_scissor: bool = false,
	backlight_col: Color = Color(0, 0, 0, 0),
	enable_normal: bool = true,
	enable_ao: bool = true
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = _load_tex(prefix + "_albedo.png")
	if enable_normal:
		mat.normal_enabled = true
		mat.normal_texture = _load_tex(prefix + "_normal.png")
		mat.normal_scale = normal_scale
	mat.roughness = rough_val
	mat.roughness_texture = _load_tex(prefix + "_roughness.png")
	if enable_ao:
		mat.ao_enabled = true
		mat.ao_texture = _load_tex(prefix + "_ao.png")
		mat.ao_light_affect = 0.45
	mat.uv1_scale = uv_scale
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha_scissor:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.36
	if backlight_col.a > 0.01:
		mat.backlight_enabled = true
		mat.backlight = backlight_col
	ResourceSaver.save(mat, "%s/%s.tres" % [MAT_DIR, out_name])
	return mat

func _make_mossy_stone_mat(out_name: String, stone_prefix: String, stone_tint: Color, moss_tint: Color, uv_scale: float, moss_str: float, moss_thresh: float, use_vcol: bool = false) -> ShaderMaterial:
	var sh := load("res://maps/real_world/shaders/pbr_mossy_stone.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("stone_albedo", _load_tex(stone_prefix + "_albedo.png"))
	mat.set_shader_parameter("stone_normal", _load_tex(stone_prefix + "_normal.png"))
	mat.set_shader_parameter("stone_roughness", _load_tex(stone_prefix + "_roughness.png"))
	mat.set_shader_parameter("stone_ao", _load_tex(stone_prefix + "_ao.png"))
	mat.set_shader_parameter("moss_albedo", _load_tex("moss_velvet_albedo.png"))
	mat.set_shader_parameter("moss_normal", _load_tex("moss_velvet_normal.png"))
	mat.set_shader_parameter("stone_tint", stone_tint)
	mat.set_shader_parameter("moss_tint", moss_tint)
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("moss_uv_scale", 2.5)
	mat.set_shader_parameter("moss_strength", moss_str)
	mat.set_shader_parameter("moss_threshold", moss_thresh)
	mat.set_shader_parameter("normal_depth", 1.15)
	mat.set_shader_parameter("use_vertex_color", 1.0 if use_vcol else 0.0)
	ResourceSaver.save(mat, "%s/%s.tres" % [MAT_DIR, out_name])
	return mat

func _create_all_materials() -> void:
	# Bark & Wood
	_make_std_pbr("mat_pbr_bark_broadleaf", "bark_broadleaf", Color(0.95, 0.92, 0.88), Vector3(2.0, 2.0, 1.0), 1.35, 1.0)
	_make_std_pbr("mat_pbr_bark_pine", "bark_pine", Color(0.95, 0.92, 0.88), Vector3(2.2, 2.5, 1.0), 1.35, 1.0)
	_make_std_pbr("mat_pbr_bark_quiver", "bark_quiver", Color(0.96, 0.93, 0.88), Vector3(2.0, 2.0, 1.0), 1.25, 1.0)
	_make_std_pbr("mat_pbr_deadwood", "deadwood", Color(0.96, 0.94, 0.90), Vector3(2.0, 2.0, 1.0), 1.45, 1.0)

	# Foliage
	_make_std_pbr("mat_pbr_leaf_broadleaf", "leaf_broadleaf", Color(0.86, 0.96, 0.82), Vector3(1.0, 1.0, 1.0), 0.75, 0.85, true, false, Color(0.14, 0.28, 0.09, 1.0))
	_make_std_pbr("mat_pbr_leaf_warm", "leaf_broadleaf", Color(1.0, 0.92, 0.68), Vector3(1.0, 1.0, 1.0), 0.75, 0.85, true, false, Color(0.20, 0.30, 0.08, 1.0))
	_make_std_pbr("mat_pbr_pine_twig", "pine_twig", Color(0.90, 0.96, 0.86), Vector3(1.0, 1.0, 1.0), 0.85, 0.88, true, true, Color(0.10, 0.22, 0.08, 1.0))
	_make_std_pbr("mat_pbr_quiver_crown", "weed_leaf", Color(0.74, 0.88, 0.65), Vector3(1.0, 1.0, 1.0), 0.8, 0.76, true, false, Color(0.12, 0.24, 0.08, 1.0))
	_make_std_pbr("mat_pbr_fern", "fern_frond", Color(0.92, 0.98, 0.88), Vector3(1.0, 1.0, 1.0), 0.85, 0.82, true, false, Color(0.16, 0.32, 0.10, 1.0))
	_make_std_pbr("mat_pbr_weed", "weed_leaf", Color(0.88, 0.95, 0.82), Vector3(1.0, 1.0, 1.0), 0.8, 0.84, true, false, Color(0.14, 0.26, 0.09, 1.0))
	_make_std_pbr("mat_pbr_moss", "moss_velvet", Color(0.85, 0.94, 0.78), Vector3(1.0, 1.0, 1.0), 0.9, 0.94, true)

	# Lightweight Outer-Ring MultiMesh materials (no normal/AO/backlight ALU for distant silhouette trees 70m-160m away)
	_make_std_pbr("mat_pbr_bark_outer", "bark_broadleaf", Color(0.95, 0.92, 0.88), Vector3(2.0, 2.0, 1.0), 1.0, 1.0, false, false, Color(0, 0, 0, 0), false, false)
	_make_std_pbr("mat_pbr_leaf_outer", "leaf_broadleaf", Color(0.84, 0.94, 0.80), Vector3(1.0, 1.0, 1.0), 0.0, 0.90, true, false, Color(0, 0, 0, 0), false, false)
	_make_std_pbr("mat_pbr_leaf_warm_outer", "leaf_broadleaf", Color(0.96, 0.88, 0.66), Vector3(1.0, 1.0, 1.0), 0.0, 0.90, true, false, Color(0, 0, 0, 0), false, false)
	_make_std_pbr("mat_pbr_pine_twig_outer", "pine_twig", Color(0.86, 0.94, 0.84), Vector3(1.0, 1.0, 1.0), 0.0, 0.92, true, true, Color(0, 0, 0, 0), false, false)

	# Mossy Rocks & Temple Stone
	_make_mossy_stone_mat("mat_rock_mossy_a", "rock_granite", Color(1.02, 0.99, 0.94), Color(0.82, 0.92, 0.76), 2.5, 0.72, 0.44, false)
	_make_mossy_stone_mat("mat_rock_mossy_b", "rock_granite", Color(0.84, 0.83, 0.80), Color(0.75, 0.90, 0.72), 2.5, 0.80, 0.38, false)
	_make_mossy_stone_mat("mat_temple_stone_aged", "temple_stone", Color(1.05, 1.00, 0.92), Color(0.78, 0.88, 0.70), 1.8, 0.52, 0.50, false)
	_make_mossy_stone_mat("mat_temple_stone_vcol", "temple_stone", Color(1.05, 1.00, 0.92), Color(0.78, 0.88, 0.70), 1.6, 0.48, 0.52, true)
	_make_mossy_stone_mat("mat_temple_stone_dark", "temple_stone", Color(0.68, 0.65, 0.60), Color(0.70, 0.82, 0.65), 1.8, 0.35, 0.58, false)

	# Hut, Wood, Pottery & Campfire Materials
	_make_std_pbr("mat_pbr_thatch_roof", "thatch_straw", Color(1.04, 0.96, 0.78), Vector3(4.5, 3.0, 1.0), 1.45, 0.96, true)
	_make_std_pbr("mat_pbr_thatch_fringe", "thatch_fringe", Color(1.05, 0.96, 0.80), Vector3(5.0, 1.0, 1.0), 1.2, 0.94, true, true)
	_make_std_pbr("mat_pbr_mud_wall", "mud_plaster", Color(1.0, 0.95, 0.88), Vector3(2.4, 1.4, 1.0), 1.35, 0.96)
	_make_std_pbr("mat_pbr_wood_hewn", "wood_hewn", Color(0.95, 0.90, 0.84), Vector3(1.5, 1.5, 1.0), 1.35, 0.92)
	_make_std_pbr("mat_pbr_terracotta", "terracotta", Color(1.0, 0.92, 0.88), Vector3(1.5, 1.5, 1.0), 1.0, 0.88)

	# Charred Campfire Logs with subtle glowing ember rim
	var m_char := StandardMaterial3D.new()
	m_char.albedo_color = Color(0.24, 0.16, 0.11)
	m_char.albedo_texture = _load_tex("deadwood_albedo.png")
	m_char.normal_enabled = true
	m_char.normal_texture = _load_tex("deadwood_normal.png")
	m_char.normal_scale = 1.5
	m_char.roughness = 0.96
	m_char.emission_enabled = true
	m_char.emission = Color(1.0, 0.32, 0.06)
	m_char.emission_energy_multiplier = 0.25
	ResourceSaver.save(m_char, MAT_DIR + "/mat_campfire_log_charred.tres")

# --- 2. Geometry Helpers ---

func _bake_xform_and_ground(src: ArrayMesh, xform_basis: Basis, scale_fac: float = 1.0, center_xz: bool = true, ground_y: float = 0.0) -> ArrayMesh:
	var b := xform_basis.scaled(Vector3(scale_fac, scale_fac, scale_fac))
	var n_basis := xform_basis.orthonormalized()
	var wmin := Vector3(1e9, 1e9, 1e9)
	var wmax := Vector3(-1e9, -1e9, -1e9)

	for s in range(src.get_surface_count()):
		var arr: Array = src.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for v in vs:
			var wv := b * v
			wmin = wmin.min(wv)
			wmax = wmax.max(wv)

	var off := Vector3(
		-((wmin.x + wmax.x) * 0.5) if center_xz else 0.0,
		ground_y - wmin.y,
		-((wmin.z + wmax.z) * 0.5) if center_xz else 0.0
	)

	var im := ImporterMesh.new()
	for s in range(src.get_surface_count()):
		var arr: Array = src.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns = arr[Mesh.ARRAY_NORMAL]
		var new_vs := PackedVector3Array()
		new_vs.resize(vs.size())
		for i in range(vs.size()):
			new_vs[i] = (b * vs[i]) + off
		arr[Mesh.ARRAY_VERTEX] = new_vs
		if ns != null and not ns.is_empty():
			var new_ns := PackedVector3Array()
			new_ns.resize(ns.size())
			for i in range(ns.size()):
				new_ns[i] = (n_basis * ns[i]).normalized()
			arr[Mesh.ARRAY_NORMAL] = new_ns
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)

	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()

func _add_planar_cylindrical_uvs(arr: Array) -> Array:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs := PackedVector2Array()
	uvs.resize(vs.size())
	for i in range(vs.size()):
		var p := vs[i]
		var n := ns[i] if (ns != null and i < ns.size()) else Vector3.UP
		if absf(n.y) > 0.65:
			uvs[i] = Vector2(p.x * 1.2, p.z * 1.2)
		else:
			var ang := atan2(p.z, p.x) / TAU + 0.5
			uvs[i] = Vector2(ang * 2.0, p.y * 0.65)
	arr[Mesh.ARRAY_TEX_UV] = uvs
	return arr

func _reconstruct_twig_card_uvs(arr: Array) -> Array:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var vcount := vs.size()

	var adj := []
	adj.resize(vcount)
	for i in range(vcount): adj[i] = []
	for t in range(0, idx.size(), 3):
		var a := idx[t]; var b := idx[t+1]; var c := idx[t+2]
		adj[a].append(b); adj[a].append(c)
		adj[b].append(a); adj[b].append(c)
		adj[c].append(a); adj[c].append(b)

	var uvs := PackedVector2Array()
	uvs.resize(vcount)
	var visited := PackedByteArray()
	visited.resize(vcount)

	for start in range(vcount):
		if visited[start] == 1:
			continue
		var q: Array[int] = [start]
		visited[start] = 1
		var comp: Array[int] = []
		while not q.is_empty():
			var curr: int = q.pop_back()
			comp.append(curr)
			for nb in adj[curr]:
				if visited[nb] == 0:
					visited[nb] = 1
					q.append(nb)

		var inner_v := vs[comp[0]]
		var min_r := 1e9
		for vi in comp:
			var r := Vector2(vs[vi].x, vs[vi].z).length()
			if r < min_r:
				min_r = r
				inner_v = vs[vi]
		var far_v := inner_v
		var max_d := 0.0
		for vi in comp:
			var d := vs[vi].distance_squared_to(inner_v)
			if d > max_d:
				max_d = d
				far_v = vs[vi]

		var axis_len := far_v - inner_v
		var len_mag := maxf(axis_len.length(), 0.001)
		var dir_v := axis_len / len_mag
		var side_u := dir_v.cross(Vector3.UP)
		if side_u.length() < 0.05:
			side_u = dir_v.cross(Vector3.RIGHT)
		side_u = side_u.normalized()
		var side_u2 := dir_v.cross(side_u).normalized()

		var min_u := 1e9; var max_u := -1e9
		var min_v := 1e9; var max_v := -1e9
		var proj := []
		for vi in comp:
			var rel := vs[vi] - inner_v
			var pv := rel.dot(dir_v)
			var pu := rel.dot(side_u) + rel.dot(side_u2) * 0.5
			min_u = minf(min_u, pu); max_u = maxf(max_u, pu)
			min_v = minf(min_v, pv); max_v = maxf(max_v, pv)
			proj.append(Vector2(pu, pv))
		var span_u := maxf(max_u - min_u, 0.001)
		var span_v := maxf(max_v - min_v, 0.001)
		for k in range(comp.size()):
			var vi: int = comp[k]
			var p: Vector2 = proj[k]
			uvs[vi] = Vector2((p.x - min_u) / span_u, (p.y - min_v) / span_v)

	arr[Mesh.ARRAY_TEX_UV] = uvs
	return arr

func _thin_and_inflate_leaves(arr: Array, keep_ratio: float, inflate: float) -> Array:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var vcount := vs.size()

	var vert_tris := []; vert_tris.resize(vcount)
	for i in range(vcount): vert_tris[i] = []
	var tri_count := idx.size() / 3
	for t in range(tri_count):
		vert_tris[idx[t*3]].append(t)
		vert_tris[idx[t*3+1]].append(t)
		vert_tris[idx[t*3+2]].append(t)

	var tri_vis := PackedByteArray(); tri_vis.resize(tri_count)
	var kept_vs := PackedVector3Array()
	var kept_ns := PackedVector3Array()
	var kept_uvs := PackedVector2Array()
	var kept_idx := PackedInt32Array()

	var comp_idx := 0
	var step_mod := maxi(1, int(round(1.0 / keep_ratio)))

	for start_t in range(tri_count):
		if tri_vis[start_t] == 1:
			continue
		var q: Array[int] = [start_t]
		tri_vis[start_t] = 1
		var comp_tris: Array[int] = []
		while not q.is_empty():
			var ct: int = q.pop_back()
			comp_tris.append(ct)
			for k in range(3):
				var v := idx[ct * 3 + k]
				for nt in vert_tris[v]:
					if tri_vis[nt] == 0:
						tri_vis[nt] = 1
						q.append(nt)

		comp_idx += 1
		if comp_idx % step_mod != 0:
			continue

		var local_map := {}
		var comp_vs: Array[int] = []
		var cent := Vector3.ZERO
		for ct in comp_tris:
			for k in range(3):
				var v := idx[ct * 3 + k]
				if not local_map.has(v):
					local_map[v] = comp_vs.size()
					comp_vs.append(v)
					cent += vs[v]
		cent /= float(comp_vs.size())

		var base_offset := kept_vs.size()
		for v in comp_vs:
			kept_vs.append(cent + (vs[v] - cent) * inflate)
			kept_ns.append(ns[v])
			kept_uvs.append(uvs[v])
		for ct in comp_tris:
			kept_idx.append(base_offset + local_map[idx[ct * 3]])
			kept_idx.append(base_offset + local_map[idx[ct * 3 + 1]])
			kept_idx.append(base_offset + local_map[idx[ct * 3 + 2]])

	var out_arr := []; out_arr.resize(Mesh.ARRAY_MAX)
	out_arr[Mesh.ARRAY_VERTEX] = kept_vs
	out_arr[Mesh.ARRAY_NORMAL] = kept_ns
	out_arr[Mesh.ARRAY_TEX_UV] = kept_uvs
	out_arr[Mesh.ARRAY_INDEX] = kept_idx
	return out_arr

func _decimate_surface_by_lod(arr: Array, target_tris: int) -> Array:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(25.0, 60.0, [])
	var lc := im.get_surface_lod_count(0)
	var pick := -1
	var best_diff := 99999999
	for li in range(lc):
		var tcnt := im.get_surface_lod_indices(0, li).size() / 3
		var d := absi(tcnt - target_tris)
		if d < best_diff:
			best_diff = d
			pick = li
	if pick < 0:
		return arr

	var idx: PackedInt32Array = im.get_surface_lod_indices(0, pick)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns = arr[Mesh.ARRAY_NORMAL]
	var uvs = arr[Mesh.ARRAY_TEX_UV]
	var used := {}
	var nvs := PackedVector3Array()
	var nns := PackedVector3Array()
	var nuvs := PackedVector2Array()
	var nidx := PackedInt32Array()
	var has_n: bool = (ns != null and not ns.is_empty())
	var has_uv: bool = (uvs != null and not uvs.is_empty())
	for vi in idx:
		if not used.has(vi):
			used[vi] = nvs.size()
			nvs.append(vs[vi])
			if has_n: nns.append(ns[vi])
			if has_uv: nuvs.append(uvs[vi])
		nidx.append(used[vi])
	var out := []; out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = nvs
	if has_n: out[Mesh.ARRAY_NORMAL] = nns
	if has_uv: out[Mesh.ARRAY_TEX_UV] = nuvs
	out[Mesh.ARRAY_INDEX] = nidx
	return out

func _count_mesh_tris(m: Mesh) -> int:
	var total := 0
	for s in range(m.get_surface_count()):
		var arr: Array = m.surface_get_arrays(s)
		var idx = arr[Mesh.ARRAY_INDEX]
		total += (idx.size() / 3) if (idx != null and not idx.is_empty()) else (arr[Mesh.ARRAY_VERTEX].size() / 3)
	return total

func _extract_and_optimize_glbs() -> void:
	var rot_z_to_y := Basis(Vector3.RIGHT, -PI * 0.5)

	# 1. dead_tree_trunk_02_4k.glb -> LOD3 decimated to ~1,600 tris, Y-up, grounded at y=-0.04
	var d_ps: PackedScene = load("res://maps/real_world/assets/imported/new_ass/dead_tree_trunk_02_4k.glb")
	var d_inst := d_ps.instantiate()
	var d_src := (d_inst.get_node("dead_tree_trunk_02_LOD3") as MeshInstance3D).mesh as ArrayMesh
	var d_tmp := ArrayMesh.new()
	d_tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _decimate_surface_by_lod(d_src.surface_get_arrays(0), 1600))
	var d_mesh := _bake_xform_and_ground(d_tmp, Basis.IDENTITY, 0.92, true, -0.04)
	ResourceSaver.save(d_mesh, MESH_OUT + "/dead_tree_trunk.res")
	d_inst.free()
	print("Saved dead_tree_trunk.res tris=%d" % _count_mesh_tris(d_mesh))

	# 2. fern_02_4k.glb -> 4 variants (a..d) decimated cleanly (~280-380 tris), centered, grounded, scaled 1.35x
	var fn_ps: PackedScene = load("res://maps/real_world/assets/imported/new_ass/fern_02_4k.glb")
	var fn_inst := fn_ps.instantiate()
	for vname in ["a", "b", "c", "d"]:
		var fm := (fn_inst.get_node("fern_02_" + vname) as MeshInstance3D).mesh as ArrayMesh
		var ftmp := ArrayMesh.new()
		ftmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _decimate_surface_by_lod(fm.surface_get_arrays(0), 280 if vname == "a" else 380))
		var baked := _bake_xform_and_ground(ftmp, Basis.IDENTITY, 1.35, true, -0.02)
		ResourceSaver.save(baked, "%s/fern_%s.res" % [MESH_OUT, vname])
		print("Saved fern_%s.res tris=%d" % [vname, _count_mesh_tris(baked)])
	fn_inst.free()

	# 3. fir_sapling_medium_4k.glb -> a, b, c (LOD2) ~4,000 tris total with reconstructed twig card UVs + bark UVs
	var fir_ps: PackedScene = load("res://maps/real_world/assets/imported/new_ass/fir_sapling_medium_4k.glb")
	var fir_inst := fir_ps.instantiate()
	for vname in ["a", "b", "c"]:
		var fsrc := (fir_inst.get_node("fir_sapling_medium_%s_LOD2" % vname) as MeshInstance3D).mesh as ArrayMesh
		var ftmp := ArrayMesh.new()
		ftmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _decimate_surface_by_lod(_add_planar_cylindrical_uvs(fsrc.surface_get_arrays(0)), 520))
		ftmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _reconstruct_twig_card_uvs(fsrc.surface_get_arrays(1)))
		if fsrc.get_surface_count() > 2:
			ftmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _decimate_surface_by_lod(_add_planar_cylindrical_uvs(fsrc.surface_get_arrays(2)), 320))
		var scale_f := 1.02 if vname == "a" else (1.08 if vname == "b" else 1.24)
		var baked_f := _bake_xform_and_ground(ftmp, Basis.IDENTITY, scale_f, true, -0.06)
		ResourceSaver.save(baked_f, "%s/fir_pine_%s.res" % [MESH_OUT, vname])
		print("Saved fir_pine_%s.res tris=%d" % [vname, _count_mesh_tris(baked_f)])

		if vname == "b":
			# Lightweight OuterSlopeVegetation MultiMesh split (~240 trunk + ~1,080 twig cards)
			var t_only := ArrayMesh.new()
			var fl2_tr_arr: Array = _decimate_surface_by_lod(_add_planar_cylindrical_uvs(fsrc.surface_get_arrays(0)), 240)
			t_only.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fl2_tr_arr)
			var baked_mm_tr := _bake_xform_and_ground(t_only, Basis.IDENTITY, 1.08, false, -0.06)
			ResourceSaver.save(baked_mm_tr, MESH_OUT + "/fir_pine_mm_trunk.res")

			var twigs_uv: Array = _reconstruct_twig_card_uvs(fsrc.surface_get_arrays(1))
			var twigs_thin: Array = _thin_and_inflate_leaves(twigs_uv, 0.34, 1.48)
			var c_only := ArrayMesh.new()
			c_only.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, twigs_thin)
			var b_arr: Array = fl2_tr_arr
			var b_min_y := 1e9
			for p in (b_arr[Mesh.ARRAY_VERTEX] as PackedVector3Array): b_min_y = minf(b_min_y, p.y)
			var c_arr: Array = c_only.surface_get_arrays(0)
			var c_vs: PackedVector3Array = c_arr[Mesh.ARRAY_VERTEX]
			var new_cvs := PackedVector3Array(); new_cvs.resize(c_vs.size())
			for i in range(c_vs.size()):
				new_cvs[i] = c_vs[i] * 1.08 + Vector3(0, -0.06 - b_min_y * 1.08, 0)
			c_arr[Mesh.ARRAY_VERTEX] = new_cvs
			var c_im := ImporterMesh.new()
			c_im.add_surface(Mesh.PRIMITIVE_TRIANGLES, c_arr)
			c_im.generate_lods(25.0, 60.0, [])
			var baked_mm_cr := c_im.get_mesh()
			ResourceSaver.save(baked_mm_cr, MESH_OUT + "/fir_pine_mm_crown.res")
			print("Saved fir_pine_mm trunk=%d crown=%d" % [_count_mesh_tris(baked_mm_tr), _count_mesh_tris(baked_mm_cr)])
	fir_inst.free()

	# 4. tree_small_02_4k.glb -> Hero/Playable optimized mesh (~12k tris + LODs) + MultiMesh split (~2.8k tris)
	var ts_ps: PackedScene = load("res://maps/real_world/assets/imported/new_ass/ImageToStl.com_tree_small_02_4k/tree_small_02_4k.glb")
	var ts_inst := ts_ps.instantiate()
	var ts_src := (ts_inst.get_node("Node0/tree_small_02_LOD1") as MeshInstance3D).mesh as ArrayMesh
	var br_hero := _decimate_surface_by_lod(ts_src.surface_get_arrays(0), 1700)
	var tr_hero := _decimate_surface_by_lod(ts_src.surface_get_arrays(2), 900)
	var lf_hero := _thin_and_inflate_leaves(ts_src.surface_get_arrays(1), 0.025, 3.15)
	var ts_tmp := ArrayMesh.new()
	ts_tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tr_hero) # Surf 0: Trunk
	ts_tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lf_hero) # Surf 1: Leaves
	ts_tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, br_hero) # Surf 2: Branches
	var ts_baked := _bake_xform_and_ground(ts_tmp, rot_z_to_y, 1.35, false, -0.06)
	ResourceSaver.save(ts_baked, MESH_OUT + "/tree_small_broadleaf.res")
	print("Saved tree_small_broadleaf.res tris=%d" % _count_mesh_tris(ts_baked))

	# MultiMesh outer forest lightweight version (trunk+branches ~700 tris, leaves ~2k tris)
	var br_mm := _decimate_surface_by_lod(ts_src.surface_get_arrays(0), 420)
	var tr_mm := _decimate_surface_by_lod(ts_src.surface_get_arrays(2), 280)
	var lf_mm := _thin_and_inflate_leaves(ts_src.surface_get_arrays(1), 0.005, 4.2)
	var comb_trunk := ArrayMesh.new()
	comb_trunk.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tr_mm)
	comb_trunk.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, br_mm)
	var mm_trunk_baked := _bake_xform_and_ground(comb_trunk, rot_z_to_y, 1.35, false, -0.06)
	var st_t := SurfaceTool.new(); st_t.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_t.append_from(mm_trunk_baked, 0, Transform3D.IDENTITY)
	st_t.append_from(mm_trunk_baked, 1, Transform3D.IDENTITY)
	var im_t := ImporterMesh.new(); im_t.add_surface(Mesh.PRIMITIVE_TRIANGLES, st_t.commit().surface_get_arrays(0)); im_t.generate_lods(25.0, 60.0, [])
	var mm_t_mesh := im_t.get_mesh()
	ResourceSaver.save(mm_t_mesh, MESH_OUT + "/tree_small_mm_trunk.res")

	var lf_only := ArrayMesh.new()
	lf_only.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lf_mm)
	var tr_min_y := 1e9
	for p in (tr_mm[Mesh.ARRAY_VERTEX] as PackedVector3Array):
		tr_min_y = minf(tr_min_y, ((rot_z_to_y * p) * 1.35).y)
	var l_arr: Array = lf_only.surface_get_arrays(0)
	var l_vs: PackedVector3Array = l_arr[Mesh.ARRAY_VERTEX]
	var l_ns: PackedVector3Array = l_arr[Mesh.ARRAY_NORMAL]
	var new_lvs := PackedVector3Array(); new_lvs.resize(l_vs.size())
	var new_lns := PackedVector3Array(); new_lns.resize(l_ns.size())
	for i in range(l_vs.size()):
		new_lvs[i] = (rot_z_to_y * l_vs[i]) * 1.35 + Vector3(0, -0.06 - tr_min_y, 0)
		new_lns[i] = (rot_z_to_y * l_ns[i]).normalized()
	l_arr[Mesh.ARRAY_VERTEX] = new_lvs
	l_arr[Mesh.ARRAY_NORMAL] = new_lns
	var im_l := ImporterMesh.new(); im_l.add_surface(Mesh.PRIMITIVE_TRIANGLES, l_arr); im_l.generate_lods(25.0, 60.0, [])
	var mm_l_mesh := im_l.get_mesh()
	ResourceSaver.save(mm_l_mesh, MESH_OUT + "/tree_small_mm_crown.res")
	ts_inst.free()
	print("Saved tree_small_mm trunk=%d crown=%d" % [_count_mesh_tris(mm_t_mesh), _count_mesh_tris(mm_l_mesh)])

	# 5. quiver_tree_02_4k.glb -> split trunk vs crown, decimate to ~3.4k tris, Y-up, scale 3.2x (~4.7m)
	var q_ps: PackedScene = load("res://maps/real_world/assets/imported/new_ass/ImageToStl.com_quiver_tree_02_4k/quiver_tree_02_4k.glb")
	var q_inst := q_ps.instantiate()
	var q_src := (q_inst.get_node("Node0/quiver_tree_02_LOD0") as MeshInstance3D).mesh as ArrayMesh
	var q_split := _split_quiver_trunk_and_crown(q_src)
	var q_tr_dec := _decimate_surface_by_lod(q_split["trunk"], 850)
	var q_lf_dec := _decimate_surface_by_lod(q_split["crown"], 2500)
	var q_tmp := ArrayMesh.new()
	q_tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q_tr_dec)
	q_tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q_lf_dec)
	var q_baked := _bake_xform_and_ground(q_tmp, rot_z_to_y, 3.2, true, -0.05)
	ResourceSaver.save(q_baked, MESH_OUT + "/quiver_tree.res")
	q_inst.free()
	print("Saved quiver_tree.res tris=%d" % _count_mesh_tris(q_baked))

	# 6. rock_moss_set_02_4k.glb -> 7 individual mossy rocks (07..13) decimated to ~950 tris, Y-up + convex shapes
	var r_ps: PackedScene = load("res://maps/real_world/assets/imported/new_ass/ImageToStl.com_rock_moss_set_02_4k/rock_moss_set_02_4k.glb")
	var r_inst := r_ps.instantiate()
	for rnum in ["07", "08", "09", "10", "11", "12", "13"]:
		var rm := (r_inst.get_node("Node0/rock_moss_set_02_rock" + rnum) as MeshInstance3D).mesh as ArrayMesh
		var r_tmp := ArrayMesh.new()
		r_tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _decimate_surface_by_lod(rm.surface_get_arrays(0), 950))
		var r_baked := _bake_xform_and_ground(r_tmp, rot_z_to_y, 1.15, true, -0.06)
		ResourceSaver.save(r_baked, "%s/rock_%s.res" % [MESH_OUT, rnum])
		ResourceSaver.save(r_baked.create_convex_shape(true, true), "%s/rock_%s_shape.res" % [MESH_OUT, rnum])
	r_inst.free()
	print("Saved rock_07..13.res (~950 tris each) + shapes")

	# 7. weed_plant_02_4k.glb -> 5 weed plants (a..e) decimated to ~360 tris, Y-up, grounded, scaled 2.8x
	var w_ps: PackedScene = load("res://maps/real_world/assets/imported/new_ass/ImageToStl.com_weed_plant_02_4k/weed_plant_02_4k.glb")
	var w_inst := w_ps.instantiate()
	for wname in ["a", "b", "c", "d", "e"]:
		var wm := (w_inst.get_node("Node0/weed_plant_02_%s_LOD0" % wname) as MeshInstance3D).mesh as ArrayMesh
		var w_tmp := ArrayMesh.new()
		w_tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _decimate_surface_by_lod(wm.surface_get_arrays(0), 360))
		var w_baked := _bake_xform_and_ground(w_tmp, rot_z_to_y, 2.8, true, -0.01)
		ResourceSaver.save(w_baked, "%s/weed_%s.res" % [MESH_OUT, wname])
	w_inst.free()
	print("Saved weed_a..e.res (~360 tris each)")

	# 8. moss_01_4k.glb -> combine 18 LOD1 sprigs scaled 10x into a lush 0.55m moss cushion cluster (~160 tris)
	var m_ps: PackedScene = load("res://maps/real_world/assets/imported/new_ass/moss_01_4k.glb")
	var m_inst := m_ps.instantiate()
	var sprig_meshes: Array[Mesh] = []
	for c in m_inst.get_node("Node0").get_children():
		if "LOD1" in c.name and c is MeshInstance3D:
			sprig_meshes.append((c as MeshInstance3D).mesh)
	var st_moss := SurfaceTool.new()
	st_moss.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new(); rng.seed = 9911
	for k in range(18):
		var sm: Mesh = sprig_meshes[k % sprig_meshes.size()]
		var ang := rng.randf_range(0.0, TAU)
		var rad := sqrt(rng.randf()) * 0.24
		var sc := rng.randf_range(8.5, 13.5)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, -PI * 0.5 + rng.randf_range(-0.22, 0.22))
		b = b.scaled(Vector3(sc, sc, sc))
		var xf := Transform3D(b, Vector3(cos(ang) * rad, 0.01, sin(ang) * rad))
		st_moss.append_from(sm, 0, xf)
	var moss_im := ImporterMesh.new()
	moss_im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st_moss.commit().surface_get_arrays(0))
	moss_im.generate_lods(25.0, 60.0, [])
	var moss_mesh := moss_im.get_mesh()
	ResourceSaver.save(moss_mesh, MESH_OUT + "/moss_patch.res")
	m_inst.free()
	print("Saved moss_patch.res tris=%d" % _count_mesh_tris(moss_mesh))

	# 9. Build GLB leafy bush cluster (~460 tris) from weed_a/b/c + fern_a so low-poly sphere bushes are upgraded!
	var wb_m := load(MESH_OUT + "/weed_b.res") as ArrayMesh
	var wc_m := load(MESH_OUT + "/weed_c.res") as ArrayMesh
	var fa_m := load(MESH_OUT + "/fern_a.res") as ArrayMesh
	var st_bush := SurfaceTool.new()
	st_bush.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bush_parts := [
		{"m": wb_m, "pos": Vector3(0.0, 0.0, 0.0), "yaw": 0.0, "sc": Vector3(2.8, 2.9, 2.8)},
		{"m": wc_m, "pos": Vector3(0.45, 0.0, 0.25), "yaw": 1.8, "sc": Vector3(2.4, 2.3, 2.4)},
		{"m": wb_m, "pos": Vector3(-0.42, 0.0, 0.28), "yaw": 3.7, "sc": Vector3(2.3, 2.2, 2.3)},
		{"m": wc_m, "pos": Vector3(0.05, 0.0, -0.45), "yaw": 5.1, "sc": Vector3(2.5, 2.4, 2.5)},
		{"m": fa_m, "pos": Vector3(0.25, 0.0, -0.15), "yaw": 0.9, "sc": Vector3(1.15, 1.0, 1.15)},
		{"m": fa_m, "pos": Vector3(-0.28, 0.0, -0.18), "yaw": 2.9, "sc": Vector3(1.10, 0.95, 1.10)},
	]
	for bp in bush_parts:
		var pm := (bp["m"] as ArrayMesh).surface_get_arrays(0)
		var p_tmp := ArrayMesh.new()
		p_tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _decimate_surface_by_lod(pm, 90))
		var b_xf := Transform3D(Basis(Vector3.UP, bp["yaw"]).scaled(bp["sc"]), bp["pos"])
		st_bush.append_from(p_tmp, 0, b_xf)
	var bush_im := ImporterMesh.new()
	bush_im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st_bush.commit().surface_get_arrays(0))
	bush_im.generate_lods(25.0, 60.0, [])
	var bush_mesh := bush_im.get_mesh()
	ResourceSaver.save(bush_mesh, MESH_OUT + "/bush_glb_cluster.res")
	print("Saved bush_glb_cluster.res tris=%d" % _count_mesh_tris(bush_mesh))

func _split_quiver_trunk_and_crown(src: ArrayMesh) -> Dictionary:
	var arr: Array = src.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var vcount := vs.size()
	var tri_count := idx.size() / 3
	var vert_tris := []; vert_tris.resize(vcount)
	for i in range(vcount): vert_tris[i] = []
	for t in range(tri_count):
		vert_tris[idx[t*3]].append(t); vert_tris[idx[t*3+1]].append(t); vert_tris[idx[t*3+2]].append(t)

	var vis := PackedByteArray(); vis.resize(tri_count)
	var tr_vs := PackedVector3Array(); var tr_ns := PackedVector3Array(); var tr_uvs := PackedVector2Array(); var tr_idx := PackedInt32Array()
	var cr_vs := PackedVector3Array(); var cr_ns := PackedVector3Array(); var cr_uvs := PackedVector2Array(); var cr_idx := PackedInt32Array()

	for st_t in range(tri_count):
		if vis[st_t] == 1: continue
		var q: Array[int] = [st_t]; vis[st_t] = 1
		var ctris: Array[int] = []
		var zmin := 1e9
		while not q.is_empty():
			var ct: int = q.pop_back()
			ctris.append(ct)
			for k in range(3):
				var v := idx[ct*3+k]
				zmin = minf(zmin, vs[v].z)
				for nt in vert_tris[v]:
					if vis[nt] == 0:
						vis[nt] = 1; q.append(nt)
		var is_trunk := (zmin < 0.72)
		var lmap := {}
		var dst_vs := tr_vs if is_trunk else cr_vs
		var dst_ns := tr_ns if is_trunk else cr_ns
		var dst_uvs := tr_uvs if is_trunk else cr_uvs
		var dst_idx := tr_idx if is_trunk else cr_idx
		for ct in ctris:
			for k in range(3):
				var v := idx[ct*3+k]
				if not lmap.has(v):
					lmap[v] = dst_vs.size()
					dst_vs.append(vs[v]); dst_ns.append(ns[v]); dst_uvs.append(uvs[v])
				dst_idx.append(lmap[v])

	var tr_arr := []; tr_arr.resize(Mesh.ARRAY_MAX)
	tr_arr[Mesh.ARRAY_VERTEX] = tr_vs; tr_arr[Mesh.ARRAY_NORMAL] = tr_ns; tr_arr[Mesh.ARRAY_TEX_UV] = tr_uvs; tr_arr[Mesh.ARRAY_INDEX] = tr_idx
	var cr_arr := []; cr_arr.resize(Mesh.ARRAY_MAX)
	cr_arr[Mesh.ARRAY_VERTEX] = cr_vs; cr_arr[Mesh.ARRAY_NORMAL] = cr_ns; cr_arr[Mesh.ARRAY_TEX_UV] = cr_uvs; cr_arr[Mesh.ARRAY_INDEX] = cr_idx
	return {"trunk": tr_arr, "crown": cr_arr}

# --- 3. Reusable Scenes ---

func _save_static_asset(
	save_path: String,
	root_name: String,
	mesh_path: String,
	mats: Array[Material],
	col_shape: Shape3D,
	col_pos: Vector3 = Vector3.ZERO,
	vis_end: float = 0.0,
	cast_shadow: bool = true,
	lod_bias: float = 0.65,
	shadow_proxy_path: String = "",
	shadow_proxy_scale: Vector3 = Vector3.ONE
) -> void:
	var body := StaticBody3D.new()
	body.name = root_name
	body.collision_layer = 8
	body.collision_mask = 0

	var mi := MeshInstance3D.new()
	mi.name = "MeshInstance3D"
	mi.mesh = load(mesh_path) as Mesh
	mi.lod_bias = lod_bias
	for s in range(mats.size()):
		mi.set_surface_override_material(s, mats[s])
	if shadow_proxy_path != "":
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = 6.0
	body.add_child(mi)
	mi.owner = body

	if shadow_proxy_path != "":
		var sp := MeshInstance3D.new()
		sp.name = "ShadowProxy"
		sp.mesh = load(shadow_proxy_path) as Mesh
		sp.scale = shadow_proxy_scale
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		sp.visibility_range_end = 105.0
		body.add_child(sp)
		sp.owner = body

	if col_shape != null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		col.shape = col_shape
		col.position = col_pos
		body.add_child(col)
		col.owner = body

	var ps := PackedScene.new()
	ps.pack(body)
	ResourceSaver.save(ps, save_path)
	body.free()

func _save_foliage_prop(save_path: String, root_name: String, mesh_path: String, mat: Material, vis_end: float = 55.0) -> void:
	var n := Node3D.new()
	n.name = root_name
	var mi := MeshInstance3D.new()
	mi.name = "MeshInstance3D"
	mi.mesh = load(mesh_path) as Mesh
	mi.lod_bias = 0.65
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = vis_end
	mi.visibility_range_end_margin = 6.0
	n.add_child(mi)
	mi.owner = n
	var ps := PackedScene.new()
	ps.pack(n)
	ResourceSaver.save(ps, save_path)
	n.free()

func _build_reusable_scenes() -> void:
	var m_bark_br := load(MAT_DIR + "/mat_pbr_bark_broadleaf.tres") as Material
	var m_bark_pine := load(MAT_DIR + "/mat_pbr_bark_pine.tres") as Material
	var m_bark_quiv := load(MAT_DIR + "/mat_pbr_bark_quiver.tres") as Material
	var m_deadwood := load(MAT_DIR + "/mat_pbr_deadwood.tres") as Material
	var m_leaf_mid := load(MAT_DIR + "/mat_pbr_leaf_broadleaf.tres") as Material
	var m_leaf_warm := load(MAT_DIR + "/mat_pbr_leaf_warm.tres") as Material
	var m_pine_twig := load(MAT_DIR + "/mat_pbr_pine_twig.tres") as Material
	var m_quiv_crown := load(MAT_DIR + "/mat_pbr_quiver_crown.tres") as Material
	var m_fern := load(MAT_DIR + "/mat_pbr_fern.tres") as Material
	var m_weed := load(MAT_DIR + "/mat_pbr_weed.tres") as Material
	var m_moss := load(MAT_DIR + "/mat_pbr_moss.tres") as Material
	var m_rock_a := load(MAT_DIR + "/mat_rock_mossy_a.tres") as Material
	var m_rock_b := load(MAT_DIR + "/mat_rock_mossy_b.tres") as Material

	var trunk_col := CylinderShape3D.new(); trunk_col.radius = 0.36; trunk_col.height = 2.6
	var fir_col := CylinderShape3D.new(); fir_col.radius = 0.34; fir_col.height = 2.6
	var quiv_col := CylinderShape3D.new(); quiv_col.radius = 0.34; quiv_col.height = 2.6

	var px_broad := "res://maps/real_world/meshes/tree_broadleaf_mesh.res"
	var px_pine := "res://maps/real_world/meshes/tree_tall_pine_mesh.res"
	var px_palm := "res://maps/real_world/meshes/tree_palm_mesh.res"

	# Upgrade existing tree scenes + create new variants (lightweight ShadowProxy keeps crisp tree shadows at ~1/65th shadow tris)
	_save_static_asset("res://maps/real_world/assets/vegetation/TreeBroadleaf.tscn", "TreeBroadleaf", MESH_OUT + "/tree_small_broadleaf.res", [m_bark_br, m_leaf_mid, m_bark_br], trunk_col, Vector3(0, 1.25, 0), 115.0, true, 0.50, px_broad, Vector3(1.1, 1.0, 1.1))
	_save_static_asset("res://maps/real_world/assets/vegetation/TreeBroadleafWarm.tscn", "TreeBroadleafWarm", MESH_OUT + "/tree_small_broadleaf.res", [m_bark_br, m_leaf_warm, m_bark_br], trunk_col, Vector3(0, 1.25, 0), 115.0, true, 0.50, px_broad, Vector3(1.1, 1.0, 1.1))
	_save_static_asset("res://maps/real_world/assets/vegetation/TreeTallPine.tscn", "TreeTallPine", MESH_OUT + "/fir_pine_a.res", [m_bark_pine, m_pine_twig, m_bark_pine], fir_col, Vector3(0, 1.25, 0), 115.0, true, 0.55, px_pine, Vector3(1.0, 0.95, 1.0))
	_save_static_asset("res://maps/real_world/assets/vegetation/TreeFirA.tscn", "TreeFirA", MESH_OUT + "/fir_pine_a.res", [m_bark_pine, m_pine_twig, m_bark_pine], fir_col, Vector3(0, 1.25, 0), 115.0, true, 0.55, px_pine, Vector3(1.0, 0.95, 1.0))
	_save_static_asset("res://maps/real_world/assets/vegetation/TreeFirB.tscn", "TreeFirB", MESH_OUT + "/fir_pine_b.res", [m_bark_pine, m_pine_twig, m_bark_pine], fir_col, Vector3(0, 1.25, 0), 115.0, true, 0.55, px_pine, Vector3(1.0, 0.88, 1.0))
	_save_static_asset("res://maps/real_world/assets/vegetation/TreeFirC.tscn", "TreeFirC", MESH_OUT + "/fir_pine_c.res", [m_bark_pine, m_pine_twig, m_bark_pine], fir_col, Vector3(0, 1.25, 0), 115.0, true, 0.55, px_pine, Vector3(0.95, 0.80, 0.95))
	_save_static_asset("res://maps/real_world/assets/vegetation/TreeQuiver.tscn", "TreeQuiver", MESH_OUT + "/quiver_tree.res", [m_bark_quiv, m_quiv_crown], quiv_col, Vector3(0, 1.25, 0), 115.0, true, 0.60, px_palm, Vector3(1.0, 0.85, 1.0))

	# Upgrade TreePalm and TreeHeroBanyan with textured PBR materials (preserving iconic low-poly geometry!)
	var palm_col := CylinderShape3D.new(); palm_col.radius = 0.32; palm_col.height = 2.6
	_save_static_asset("res://maps/real_world/assets/vegetation/TreePalm.tscn", "TreePalm", "res://maps/real_world/meshes/tree_palm_mesh.res", [m_bark_quiv, m_leaf_mid], palm_col, Vector3(0, 1.25, 0), 0.0, true, 1.0)
	var banyan_col := CylinderShape3D.new(); banyan_col.radius = 0.65; banyan_col.height = 2.8
	_save_static_asset("res://maps/real_world/assets/vegetation/TreeHeroBanyan.tscn", "TreeHeroBanyan", "res://maps/real_world/meshes/tree_hero_banyan_mesh.res", [m_bark_br, m_leaf_warm], banyan_col, Vector3(0, 1.35, 0), 0.0, true, 1.0)

	# Reusable Ferns, Weeds, Moss
	for v in ["a", "b", "c", "d"]:
		_save_foliage_prop("res://maps/real_world/assets/vegetation/Fern%s.tscn" % v.to_upper(), "Fern" + v.to_upper(), "%s/fern_%s.res" % [MESH_OUT, v], m_fern, 42.0)
	for w in ["a", "b", "c", "d", "e"]:
		_save_foliage_prop("res://maps/real_world/assets/vegetation/WeedPlant%s.tscn" % w.to_upper(), "WeedPlant" + w.to_upper(), "%s/weed_%s.res" % [MESH_OUT, w], m_weed, 38.0)
	_save_foliage_prop("res://maps/real_world/assets/vegetation/MossPatch.tscn", "MossPatch", MESH_OUT + "/moss_patch.res", m_moss, 34.0)

	# Reusable Mossy Rocks (07..13) — scatter rocks skip costly directional shadow pass to keep AMD iGPU >= 45 FPS
	for rnum in ["07", "08", "09", "10", "11", "12", "13"]:
		var rshape := load("%s/rock_%s_shape.res" % [MESH_OUT, rnum]) as Shape3D
		var rmat := m_rock_a if (int(rnum) % 2 == 1) else m_rock_b
		_save_static_asset("res://maps/real_world/assets/rocks/MossyRock%s.tscn" % rnum, "MossyRock" + rnum, "%s/rock_%s.res" % [MESH_OUT, rnum], [rmat], rshape, Vector3.ZERO, 88.0, false, 0.65)

	_save_static_asset("res://maps/real_world/assets/rocks/RockBoulderA.tscn", "RockBoulderA", MESH_OUT + "/rock_13.res", [m_rock_a], load(MESH_OUT + "/rock_13_shape.res") as Shape3D, Vector3.ZERO, 0.0, true, 0.70)
	_save_static_asset("res://maps/real_world/assets/rocks/RockBoulderB.tscn", "RockBoulderB", MESH_OUT + "/rock_11.res", [m_rock_b], load(MESH_OUT + "/rock_11_shape.res") as Shape3D, Vector3.ZERO, 0.0, true, 0.70)

	# Upgrade FallenLog + create DeadTreeTrunk
	var log_col := BoxShape3D.new(); log_col.size = Vector3(3.3, 0.65, 0.72)
	_save_static_asset("res://maps/real_world/assets/props/FallenLog.tscn", "FallenLog", MESH_OUT + "/dead_tree_trunk.res", [m_deadwood], log_col, Vector3(0.0, 0.32, 0.0), 85.0, false, 0.65)
	_save_static_asset("res://maps/real_world/assets/props/DeadTreeTrunk.tscn", "DeadTreeTrunk", MESH_OUT + "/dead_tree_trunk.res", [m_deadwood], log_col, Vector3(0.0, 0.32, 0.0), 85.0, false, 0.65)
