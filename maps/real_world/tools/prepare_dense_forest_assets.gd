@tool
extends SceneTree

const MESH_OUT := "res://maps/real_world/meshes/imported"
const MAT_DIR := "res://maps/real_world/materials"

func _initialize() -> void:
	_build_dense_meshes()
	_upgrade_all_tree_scenes()
	print("Dense forest meshes built and all remaining low-poly tree scenes replaced with GLB assets.")
	quit(0)

# --- Geometry Helpers ---

func _count_tris(m: Mesh) -> int:
	var total := 0
	for s in range(m.get_surface_count()):
		var arr: Array = m.surface_get_arrays(s)
		var idx = arr[Mesh.ARRAY_INDEX]
		total += (idx.size() / 3) if (idx != null and not idx.is_empty()) else (arr[Mesh.ARRAY_VERTEX].size() / 3)
	return total

func _bake_mesh(src: ArrayMesh, xform_basis: Basis, scale_fac: float = 1.0, center_xz: bool = true, ground_y: float = 0.0, gen_lods: bool = true) -> ArrayMesh:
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
		var new_vs := PackedVector3Array(); new_vs.resize(vs.size())
		for i in range(vs.size()):
			new_vs[i] = (b * vs[i]) + off
		arr[Mesh.ARRAY_VERTEX] = new_vs
		if ns != null and not ns.is_empty():
			var new_ns := PackedVector3Array(); new_ns.resize(ns.size())
			for i in range(ns.size()):
				new_ns[i] = (n_basis * ns[i]).normalized()
			arr[Mesh.ARRAY_NORMAL] = new_ns
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	if gen_lods:
		im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()

func _decimate(arr: Array, target_tris: int) -> Array:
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
	var nvs := PackedVector3Array(); var nns := PackedVector3Array(); var nuvs := PackedVector2Array(); var nidx := PackedInt32Array()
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

func _thin_components(arr: Array, keep_ratio: float, inflate: float) -> Array:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var vcount := vs.size()
	var vert_tris := []; vert_tris.resize(vcount)
	for i in range(vcount): vert_tris[i] = []
	var tri_count := idx.size() / 3
	for t in range(tri_count):
		vert_tris[idx[t * 3]].append(t)
		vert_tris[idx[t * 3 + 1]].append(t)
		vert_tris[idx[t * 3 + 2]].append(t)

	var tri_vis := PackedByteArray(); tri_vis.resize(tri_count)
	var kept_vs := PackedVector3Array(); var kept_ns := PackedVector3Array(); var kept_uvs := PackedVector2Array(); var kept_idx := PackedInt32Array()
	var comp_idx := 0
	var step_mod := maxi(1, int(round(1.0 / keep_ratio)))

	for start_t in range(tri_count):
		if tri_vis[start_t] == 1: continue
		var q: Array[int] = [start_t]; tri_vis[start_t] = 1
		var comp_tris: Array[int] = []
		while not q.is_empty():
			var ct: int = q.pop_back()
			comp_tris.append(ct)
			for k in range(3):
				var v := idx[ct * 3 + k]
				for nt in vert_tris[v]:
					if tri_vis[nt] == 0:
						tri_vis[nt] = 1; q.append(nt)
		comp_idx += 1
		if comp_idx % step_mod != 0: continue
		var local_map := {}; var comp_vs: Array[int] = []; var cent := Vector3.ZERO
		for ct in comp_tris:
			for k in range(3):
				var v := idx[ct * 3 + k]
				if not local_map.has(v):
					local_map[v] = comp_vs.size(); comp_vs.append(v); cent += vs[v]
		cent /= float(comp_vs.size())
		var base_off := kept_vs.size()
		for v in comp_vs:
			kept_vs.append(cent + (vs[v] - cent) * inflate)
			kept_ns.append(ns[v])
			kept_uvs.append(uvs[v])
		for ct in comp_tris:
			kept_idx.append(base_off + local_map[idx[ct * 3]])
			kept_idx.append(base_off + local_map[idx[ct * 3 + 1]])
			kept_idx.append(base_off + local_map[idx[ct * 3 + 2]])

	var out := []; out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = kept_vs; out[Mesh.ARRAY_NORMAL] = kept_ns; out[Mesh.ARRAY_TEX_UV] = kept_uvs; out[Mesh.ARRAY_INDEX] = kept_idx
	return out

func _thin_crossed_clusters(arr: Array, keep_ratio: float, inflate: float) -> Array:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var vcount := vs.size()
	var vert_tris := []; vert_tris.resize(vcount)
	for i in range(vcount): vert_tris[i] = []
	var tri_count := idx.size() / 3
	for t in range(tri_count):
		vert_tris[idx[t * 3]].append(t)
		vert_tris[idx[t * 3 + 1]].append(t)
		vert_tris[idx[t * 3 + 2]].append(t)

	var tri_vis := PackedByteArray(); tri_vis.resize(tri_count)
	var kept_vs := PackedVector3Array(); var kept_ns := PackedVector3Array(); var kept_uvs := PackedVector2Array(); var kept_idx := PackedInt32Array()
	var comp_idx := 0
	var step_mod := maxi(1, int(round(1.0 / keep_ratio)))
	var cross_b := Basis(Vector3.FORWARD, PI * 0.5) # GLB tree is Z-up before _shift_surface_y_offset rotates -PI/2 around X

	for start_t in range(tri_count):
		if tri_vis[start_t] == 1: continue
		var q: Array[int] = [start_t]; tri_vis[start_t] = 1
		var comp_tris: Array[int] = []
		while not q.is_empty():
			var ct: int = q.pop_back()
			comp_tris.append(ct)
			for k in range(3):
				var v := idx[ct * 3 + k]
				for nt in vert_tris[v]:
					if tri_vis[nt] == 0:
						tri_vis[nt] = 1; q.append(nt)
		comp_idx += 1
		if comp_idx % step_mod != 0: continue
		var local_map := {}; var comp_vs: Array[int] = []; var cent := Vector3.ZERO
		for ct in comp_tris:
			for k in range(3):
				var v := idx[ct * 3 + k]
				if not local_map.has(v):
					local_map[v] = comp_vs.size(); comp_vs.append(v); cent += vs[v]
		cent /= float(comp_vs.size())
		for pass_i in range(2):
			var base_off := kept_vs.size()
			for v in comp_vs:
				var rel := (vs[v] - cent) * inflate
				var r_n := ns[v]
				if pass_i == 1:
					rel = cross_b * rel
					r_n = (cross_b * r_n).normalized()
				kept_vs.append(cent + rel)
				kept_ns.append(r_n)
				kept_uvs.append(uvs[v])
			for ct in comp_tris:
				kept_idx.append(base_off + local_map[idx[ct * 3]])
				kept_idx.append(base_off + local_map[idx[ct * 3 + 1]])
				kept_idx.append(base_off + local_map[idx[ct * 3 + 2]])

	var out := []; out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = kept_vs; out[Mesh.ARRAY_NORMAL] = kept_ns; out[Mesh.ARRAY_TEX_UV] = kept_uvs; out[Mesh.ARRAY_INDEX] = kept_idx
	return out

func _add_planar_cylindrical_uvs(arr: Array) -> Array:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs := PackedVector2Array(); uvs.resize(vs.size())
	for i in range(vs.size()):
		var p := vs[i]
		var n := ns[i] if (ns != null and i < ns.size()) else Vector3.UP
		if absf(n.y) > 0.65:
			uvs[i] = Vector2(p.x * 1.2, p.z * 1.2)
		else:
			uvs[i] = Vector2((atan2(p.z, p.x) / TAU + 0.5) * 2.0, p.y * 0.65)
	arr[Mesh.ARRAY_TEX_UV] = uvs
	return arr

func _reconstruct_twig_card_uvs(arr: Array) -> Array:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var vcount := vs.size()
	var adj := []; adj.resize(vcount)
	for i in range(vcount): adj[i] = []
	for t in range(0, idx.size(), 3):
		var a := idx[t]; var b := idx[t + 1]; var c := idx[t + 2]
		adj[a].append(b); adj[a].append(c); adj[b].append(a); adj[b].append(c); adj[c].append(a); adj[c].append(b)
	var uvs := PackedVector2Array(); uvs.resize(vcount)
	var vis := PackedByteArray(); vis.resize(vcount)
	for start in range(vcount):
		if vis[start] == 1: continue
		var q: Array[int] = [start]; vis[start] = 1; var comp: Array[int] = []
		while not q.is_empty():
			var curr: int = q.pop_back(); comp.append(curr)
			for nb in adj[curr]:
				if vis[nb] == 0: vis[nb] = 1; q.append(nb)
		var inner_v := vs[comp[0]]; var min_r := 1e9
		for vi in comp:
			var r := Vector2(vs[vi].x, vs[vi].z).length()
			if r < min_r: min_r = r; inner_v = vs[vi]
		var far_v := inner_v; var max_d := 0.0
		for vi in comp:
			var d := vs[vi].distance_squared_to(inner_v)
			if d > max_d: max_d = d; far_v = vs[vi]
		var axis := far_v - inner_v
		var dir_v := axis / maxf(axis.length(), 0.001)
		var side_u := dir_v.cross(Vector3.UP)
		if side_u.length() < 0.05: side_u = dir_v.cross(Vector3.RIGHT)
		side_u = side_u.normalized()
		var side_u2 := dir_v.cross(side_u).normalized()
		var min_u := 1e9; var max_u := -1e9; var min_v := 1e9; var max_v := -1e9
		var proj := []
		for vi in comp:
			var rel := vs[vi] - inner_v
			var pv := rel.dot(dir_v)
			var pu := rel.dot(side_u) + rel.dot(side_u2) * 0.5
			min_u = minf(min_u, pu); max_u = maxf(max_u, pu); min_v = minf(min_v, pv); max_v = maxf(max_v, pv)
			proj.append(Vector2(pu, pv))
		var su := maxf(max_u - min_u, 0.001); var sv := maxf(max_v - min_v, 0.001)
		for k in range(comp.size()):
			var vi: int = comp[k]; var p: Vector2 = proj[k]
			uvs[vi] = Vector2((p.x - min_u) / su, (p.y - min_v) / sv)
	arr[Mesh.ARRAY_TEX_UV] = uvs
	return arr

func _split_quiver(src: ArrayMesh) -> Dictionary:
	var arr: Array = src.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]; var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var vert_tris := []; vert_tris.resize(vs.size())
	for i in range(vs.size()): vert_tris[i] = []
	var tri_count := idx.size() / 3
	for t in range(tri_count):
		vert_tris[idx[t * 3]].append(t); vert_tris[idx[t * 3 + 1]].append(t); vert_tris[idx[t * 3 + 2]].append(t)
	var vis := PackedByteArray(); vis.resize(tri_count)
	var tr_vs := PackedVector3Array(); var tr_ns := PackedVector3Array(); var tr_uvs := PackedVector2Array(); var tr_idx := PackedInt32Array()
	var cr_vs := PackedVector3Array(); var cr_ns := PackedVector3Array(); var cr_uvs := PackedVector2Array(); var cr_idx := PackedInt32Array()
	for st_t in range(tri_count):
		if vis[st_t] == 1: continue
		var q: Array[int] = [st_t]; vis[st_t] = 1; var ctris: Array[int] = []; var zmin := 1e9
		while not q.is_empty():
			var ct: int = q.pop_back(); ctris.append(ct)
			for k in range(3):
				var v := idx[ct * 3 + k]; zmin = minf(zmin, vs[v].z)
				for nt in vert_tris[v]:
					if vis[nt] == 0: vis[nt] = 1; q.append(nt)
		var is_tr := (zmin < 0.72)
		var lmap := {}
		var dst_v := tr_vs if is_tr else cr_vs; var dst_n := tr_ns if is_tr else cr_ns; var dst_u := tr_uvs if is_tr else cr_uvs; var dst_i := tr_idx if is_tr else cr_idx
		for ct in ctris:
			for k in range(3):
				var v := idx[ct * 3 + k]
				if not lmap.has(v):
					lmap[v] = dst_v.size(); dst_v.append(vs[v]); dst_n.append(ns[v]); dst_u.append(uvs[v])
				dst_i.append(lmap[v])
	var ta := []; ta.resize(Mesh.ARRAY_MAX); ta[Mesh.ARRAY_VERTEX] = tr_vs; ta[Mesh.ARRAY_NORMAL] = tr_ns; ta[Mesh.ARRAY_TEX_UV] = tr_uvs; ta[Mesh.ARRAY_INDEX] = tr_idx
	var ca := []; ca.resize(Mesh.ARRAY_MAX); ca[Mesh.ARRAY_VERTEX] = cr_vs; ca[Mesh.ARRAY_NORMAL] = cr_ns; ca[Mesh.ARRAY_TEX_UV] = cr_uvs; ca[Mesh.ARRAY_INDEX] = cr_idx
	return {"trunk": ta, "crown": ca}

func _shift_surface_y_offset(src_arr: Array, rot_basis: Basis, scale_fac: float, ref_min_y: float, ground_y: float) -> ArrayMesh:
	var vs: PackedVector3Array = src_arr[Mesh.ARRAY_VERTEX]
	var ns = src_arr[Mesh.ARRAY_NORMAL]
	var nvs := PackedVector3Array(); nvs.resize(vs.size())
	for i in range(vs.size()):
		nvs[i] = (rot_basis * vs[i]) * scale_fac + Vector3(0.0, ground_y - ref_min_y, 0.0)
	src_arr[Mesh.ARRAY_VERTEX] = nvs
	if ns != null and not ns.is_empty():
		var nns := PackedVector3Array(); nns.resize(ns.size())
		for i in range(ns.size()):
			nns[i] = (rot_basis * ns[i]).normalized()
		src_arr[Mesh.ARRAY_NORMAL] = nns
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, src_arr)
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()

func _combine_two_wood_arrays(a: Array, b: Array, rot_basis: Basis, scale_fac: float, ground_y: float, gen_lods: bool = false) -> ArrayMesh:
	var tmp := ArrayMesh.new()
	tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	var baked := _bake_mesh(tmp, rot_basis, scale_fac, false, ground_y, false)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(baked, 0, Transform3D.IDENTITY)
	st.append_from(baked, 1, Transform3D.IDENTITY)
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit().surface_get_arrays(0))
	if gen_lods:
		im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()

func _save_and_log(m: Mesh, name: String) -> void:
	ResourceSaver.save(m, "%s/%s" % [MESH_OUT, name])
	print("  %-34s tris=%d" % [name, _count_tris(m)])

# --- Build Dense Tiered Meshes & GLB Shadow Proxies ---

func _build_dense_meshes() -> void:
	var rot_z_to_y := Basis(Vector3.RIGHT, -PI * 0.5)

	# A. Broadleaf (tree_small_02_4k.glb) -> Hero, Inner-MM Dense, Outer-MM Ultra-Light, Multi-Stem Hero Banyan, ShadowProxy
	var ts_ps: PackedScene = load("res://maps/real_world/assets/imported/new_ass/ImageToStl.com_tree_small_02_4k/tree_small_02_4k.glb")
	var ts_inst := ts_ps.instantiate()
	var ts_src := (ts_inst.get_node("Node0/tree_small_02_LOD1") as MeshInstance3D).mesh as ArrayMesh
	var br_arr := ts_src.surface_get_arrays(0)
	var lf_arr := ts_src.surface_get_arrays(1)
	var tr_arr := ts_src.surface_get_arrays(2)

	# 1. Hero broadleaf (~10.5k tris crisp)
	var ts_hero := ArrayMesh.new()
	ts_hero.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _decimate(tr_arr, 750))
	ts_hero.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _thin_components(lf_arr, 0.020, 3.30))
	ts_hero.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _decimate(br_arr, 1450))
	var ts_hero_baked := _bake_mesh(ts_hero, rot_z_to_y, 1.35, false, -0.06, true)
	_save_and_log(ts_hero_baked, "tree_small_broadleaf.res")

	# 2. Inner-MM Dense Broadleaf (crisp ~480-tri trunk NO needle LODs + ~1,900-tri 3D crossed foliage tufts!)
	var tr_in := _decimate(tr_arr, 260)
	var br_in := _decimate(br_arr, 380)
	var in_min_y := 1e9
	for p in (tr_in[Mesh.ARRAY_VERTEX] as PackedVector3Array): in_min_y = minf(in_min_y, ((rot_z_to_y * p) * 1.35).y)
	_save_and_log(_combine_two_wood_arrays(tr_in, br_in, rot_z_to_y, 1.35, -0.06, false), "inner_broadleaf_mm_trunk.res")
	var lf_in := _thin_crossed_clusters(lf_arr, 0.0028, 2.75)
	_save_and_log(_shift_surface_y_offset(lf_in, rot_z_to_y, 1.35, in_min_y, -0.06), "inner_broadleaf_mm_crown.res")

	# 3. Outer-MM Broadleaf (~200 wood + ~380 crossed canopy tufts + auto LODs -> full silhouette from overview!)
	var tr_out := _decimate(tr_arr, 80)
	var br_out := _decimate(br_arr, 90)
	var out_min_y := 1e9
	for p in (tr_out[Mesh.ARRAY_VERTEX] as PackedVector3Array): out_min_y = minf(out_min_y, ((rot_z_to_y * p) * 1.35).y)
	_save_and_log(_combine_two_wood_arrays(tr_out, br_out, rot_z_to_y, 1.35, -0.06, true), "outer_glb_broad_trunk.res")
	var lf_out := _thin_crossed_clusters(lf_arr, 0.00052, 4.45)
	_save_and_log(_shift_surface_y_offset(lf_out, rot_z_to_y, 1.35, out_min_y, -0.06), "outer_glb_broad_crown.res")

	# 4. GLB-derived Broadleaf ShadowProxy (~220 tris -> replaces old tree_broadleaf_mesh.res!)
	var st_sp := SurfaceTool.new(); st_sp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sp_wood := _combine_two_wood_arrays(_decimate(tr_arr, 75), _decimate(br_arr, 75), rot_z_to_y, 1.35, -0.06)
	var sp_leaf := _shift_surface_y_offset(_thin_components(lf_arr, 0.0010, 6.2), rot_z_to_y, 1.35, out_min_y, -0.06)
	st_sp.append_from(sp_wood, 0, Transform3D.IDENTITY)
	st_sp.append_from(sp_leaf, 0, Transform3D.IDENTITY)
	_save_and_log(st_sp.commit(), "shadow_proxy_broadleaf.res")

	# 5. Hero Multi-Stem Forest Banyan Cluster (replaces old blocky polyhedron tree_hero_banyan_mesh.res!)
	var st_b_tr := SurfaceTool.new(); st_b_tr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_b_lf := SurfaceTool.new(); st_b_lf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b_stems := [
		{"pos": Vector3(0.0, 0.0, 0.0), "rot": Vector3(0.03, 0.0, -0.02), "sc": Vector3(1.22, 1.24, 1.22)},
		{"pos": Vector3(0.55, -0.04, 0.35), "rot": Vector3(0.14, 2.1, 0.16), "sc": Vector3(0.95, 1.05, 0.95)},
		{"pos": Vector3(-0.52, -0.04, -0.30), "rot": Vector3(-0.12, 4.2, -0.15), "sc": Vector3(0.92, 1.02, 0.92)},
	]
	var stem_wood := _combine_two_wood_arrays(_decimate(tr_arr, 320), _decimate(br_arr, 520), rot_z_to_y, 1.35, -0.06)
	var stem_lf := _shift_surface_y_offset(_thin_components(lf_arr, 0.0085, 3.65), rot_z_to_y, 1.35, in_min_y, -0.06)
	for bs in b_stems:
		var xf := Transform3D(Basis.from_euler(bs["rot"]).scaled(bs["sc"]), bs["pos"])
		st_b_tr.append_from(stem_wood, 0, xf)
		st_b_lf.append_from(stem_lf, 0, xf)
	var b_im := ImporterMesh.new()
	b_im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st_b_tr.commit().surface_get_arrays(0))
	b_im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st_b_lf.commit().surface_get_arrays(0))
	b_im.generate_lods(25.0, 60.0, [])
	_save_and_log(b_im.get_mesh(), "tree_hero_banyan_glb.res")
	ts_inst.free()

	# B. Coniferous Fir / Pine (fir_sapling_medium_4k.glb) -> Inner-MM, Outer-MM, ShadowProxy
	var fir_ps: PackedScene = load("res://maps/real_world/assets/imported/new_ass/fir_sapling_medium_4k.glb")
	var fir_inst := fir_ps.instantiate()
	var fl2 := (fir_inst.get_node("fir_sapling_medium_b_LOD2") as MeshInstance3D).mesh as ArrayMesh
	var f_tr_raw := _add_planar_cylindrical_uvs(fl2.surface_get_arrays(0))
	var f_tw_raw := _reconstruct_twig_card_uvs(fl2.surface_get_arrays(1))

	var f_tr_in := _decimate(f_tr_raw, 220)
	var f_in_min_y := 1e9
	for p in (f_tr_in[Mesh.ARRAY_VERTEX] as PackedVector3Array): f_in_min_y = minf(f_in_min_y, p.y * 1.12)
	var f_tr_m := ArrayMesh.new(); f_tr_m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, f_tr_in)
	_save_and_log(_bake_mesh(f_tr_m, Basis.IDENTITY, 1.12, false, -0.06, false), "inner_fir_mm_trunk.res")
	var f_tw_in := _thin_components(f_tw_raw, 0.34, 1.52)
	_save_and_log(_shift_surface_y_offset(f_tw_in, Basis.IDENTITY, 1.12, f_in_min_y, -0.06), "inner_fir_mm_crown.res")

	# Outer ultra-light Fir (~67 trunk + ~225 thinned twig cards)
	var f_tr_out := _decimate(f_tr_raw, 90)
	var f_out_min_y := 1e9
	for p in (f_tr_out[Mesh.ARRAY_VERTEX] as PackedVector3Array): f_out_min_y = minf(f_out_min_y, p.y * 1.12)
	var f_tr_om := ArrayMesh.new(); f_tr_om.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, f_tr_out)
	_save_and_log(_bake_mesh(f_tr_om, Basis.IDENTITY, 1.12, false, -0.06, true), "outer_glb_fir_trunk.res")
	var f_tw_out := _thin_components(f_tw_raw, 0.08, 2.25)
	_save_and_log(_shift_surface_y_offset(f_tw_out, Basis.IDENTITY, 1.12, f_out_min_y, -0.06), "outer_glb_fir_crown.res")

	var st_fsp := SurfaceTool.new(); st_fsp.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_fsp.append_from(load(MESH_OUT + "/outer_glb_fir_trunk.res") as Mesh, 0, Transform3D.IDENTITY)
	var f_c_sp := _shift_surface_y_offset(_thin_components(f_tw_raw, 0.08, 2.0), Basis.IDENTITY, 1.12, f_out_min_y, -0.06)
	st_fsp.append_from(f_c_sp, 0, Transform3D.IDENTITY)
	_save_and_log(st_fsp.commit(), "shadow_proxy_fir.res")
	fir_inst.free()

	# C. Quiver Tree (quiver_tree_02_4k.glb) -> Inner-MM, Outer-MM, ShadowProxy (replaces old palms completely!)
	var q_ps: PackedScene = load("res://maps/real_world/assets/imported/new_ass/ImageToStl.com_quiver_tree_02_4k/quiver_tree_02_4k.glb")
	var q_inst := q_ps.instantiate()
	var q_src := (q_inst.get_node("Node0/quiver_tree_02_LOD0") as MeshInstance3D).mesh as ArrayMesh
	var q_sp := _split_quiver(q_src)
	var q_tr_in := _decimate(q_sp["trunk"], 420)
	var q_min_y := 1e9
	for p in (q_tr_in[Mesh.ARRAY_VERTEX] as PackedVector3Array): q_min_y = minf(q_min_y, ((rot_z_to_y * p) * 3.2).y)
	var qt_im := ArrayMesh.new(); qt_im.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q_tr_in)
	_save_and_log(_bake_mesh(qt_im, rot_z_to_y, 3.2, false, -0.05, true), "inner_quiver_mm_trunk.res")
	var q_cr_in := _decimate(q_sp["crown"], 820)
	_save_and_log(_shift_surface_y_offset(q_cr_in, rot_z_to_y, 3.2, q_min_y, -0.05), "inner_quiver_mm_crown.res")

	var q_tr_out := _decimate(q_sp["trunk"], 140)
	var qt_om := ArrayMesh.new(); qt_om.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q_tr_out)
	_save_and_log(_bake_mesh(qt_om, rot_z_to_y, 3.2, false, -0.05, true), "outer_glb_quiv_trunk.res")
	var q_cr_out := _decimate(q_sp["crown"], 420)
	_save_and_log(_shift_surface_y_offset(q_cr_out, rot_z_to_y, 3.2, q_min_y, -0.05), "outer_glb_quiv_crown.res")

	var st_qsp := SurfaceTool.new(); st_qsp.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_qsp.append_from(load(MESH_OUT + "/outer_glb_quiv_trunk.res") as Mesh, 0, Transform3D.IDENTITY)
	st_qsp.append_from(_shift_surface_y_offset(_decimate(q_sp["crown"], 140), rot_z_to_y, 3.2, q_min_y, -0.05), 0, Transform3D.IDENTITY)
	_save_and_log(st_qsp.commit(), "shadow_proxy_quiver.res")
	q_inst.free()

	# D. Lightweight MultiMesh Ground Clutter, Boulders, Stones, Bushes & Logs
	_save_decimated_res("rock_07.res", "small_stone_mm.res", 220)
	_save_decimated_res("rock_09.res", "rock_boulder_mm_a.res", 420)
	_save_decimated_res("rock_13.res", "rock_boulder_mm_b.res", 440)
	_save_decimated_res("dead_tree_trunk.res", "dead_log_mm.res", 540)
	_save_decimated_res("bush_glb_cluster.res", "bush_glb_mm.res", 260)
	_save_decimated_res("bush_glb_cluster.res", "bush_glb_outer.res", 160)
	_save_decimated_res("fern_a.res", "fern_a_mm.res", 150)
	_save_decimated_res("fern_d.res", "fern_d_mm.res", 140)
	_save_decimated_res("weed_a.res", "weed_a_mm.res", 130)

func _save_decimated_res(src_file: String, out_file: String, target_tris: int) -> void:
	var src := load("%s/%s" % [MESH_OUT, src_file]) as ArrayMesh
	var arr := _decimate(src.surface_get_arrays(0), target_tris)
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(25.0, 60.0, [])
	_save_and_log(im.get_mesh(), out_file)

# --- Upgrade All Tree .tscn Scenes (100% Removing ALL Old Low-Poly Tree References!) ---

func _rebuild_tree_scene(save_path: String, root_name: String, mesh_path: String, mats: Array[Material], col_r: float, col_h: float, shadow_proxy_path: String, sp_scale: Vector3, lod_bias: float = 0.55) -> void:
	var body := StaticBody3D.new()
	body.name = root_name
	body.collision_layer = 8
	body.collision_mask = 0

	var mi := MeshInstance3D.new()
	mi.name = "MeshInstance3D"
	mi.mesh = load(mesh_path) as Mesh
	mi.lod_bias = lod_bias
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 190.0
	mi.visibility_range_end_margin = 10.0
	for s in range(mats.size()):
		mi.set_surface_override_material(s, mats[s])
	body.add_child(mi)
	mi.owner = body

	if shadow_proxy_path != "":
		var sp := MeshInstance3D.new()
		sp.name = "ShadowProxy"
		sp.mesh = load(shadow_proxy_path) as Mesh
		sp.scale = sp_scale
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		sp.visibility_range_end = 82.0
		body.add_child(sp)
		sp.owner = body

	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var cyl := CylinderShape3D.new(); cyl.radius = col_r; cyl.height = col_h
	col.shape = cyl
	col.position = Vector3(0.0, col_h * 0.5 - 0.05, 0.0)
	body.add_child(col)
	col.owner = body

	var ps := PackedScene.new(); ps.pack(body)
	ResourceSaver.save(ps, save_path)
	body.free()

func _upgrade_all_tree_scenes() -> void:
	var m_bark_br := load(MAT_DIR + "/mat_pbr_bark_broadleaf.tres") as Material
	var m_bark_pine := load(MAT_DIR + "/mat_pbr_bark_pine.tres") as Material
	var m_bark_quiv := load(MAT_DIR + "/mat_pbr_bark_quiver.tres") as Material
	var m_leaf_mid := load(MAT_DIR + "/mat_pbr_leaf_broadleaf.tres") as Material
	var m_leaf_warm := load(MAT_DIR + "/mat_pbr_leaf_warm.tres") as Material
	var m_pine_twig := load(MAT_DIR + "/mat_pbr_pine_twig.tres") as Material
	var m_quiv_crown := load(MAT_DIR + "/mat_pbr_quiver_crown.tres") as Material

	var sp_br := MESH_OUT + "/shadow_proxy_broadleaf.res"
	var sp_fir := MESH_OUT + "/shadow_proxy_fir.res"
	var sp_quiv := MESH_OUT + "/shadow_proxy_quiver.res"

	# Update Broadleaf, Firs, Quiver (now 100% free of old low-poly shadow proxy refs!)
	_rebuild_tree_scene("res://maps/real_world/assets/vegetation/TreeBroadleaf.tscn", "TreeBroadleaf", MESH_OUT + "/tree_small_broadleaf.res", [m_bark_br, m_leaf_mid, m_bark_br], 0.36, 2.6, sp_br, Vector3(1.0, 1.0, 1.0), 0.65)
	_rebuild_tree_scene("res://maps/real_world/assets/vegetation/TreeBroadleafWarm.tscn", "TreeBroadleafWarm", MESH_OUT + "/tree_small_broadleaf.res", [m_bark_br, m_leaf_warm, m_bark_br], 0.36, 2.6, sp_br, Vector3(1.0, 1.0, 1.0), 0.65)
	_rebuild_tree_scene("res://maps/real_world/assets/vegetation/TreeTallPine.tscn", "TreeTallPine", MESH_OUT + "/fir_pine_a.res", [m_bark_pine, m_pine_twig, m_bark_pine], 0.34, 2.6, sp_fir, Vector3(1.0, 1.05, 1.0), 0.62)
	_rebuild_tree_scene("res://maps/real_world/assets/vegetation/TreeFirA.tscn", "TreeFirA", MESH_OUT + "/fir_pine_a.res", [m_bark_pine, m_pine_twig, m_bark_pine], 0.34, 2.6, sp_fir, Vector3(1.0, 1.05, 1.0), 0.62)
	_rebuild_tree_scene("res://maps/real_world/assets/vegetation/TreeFirB.tscn", "TreeFirB", MESH_OUT + "/fir_pine_b.res", [m_bark_pine, m_pine_twig, m_bark_pine], 0.34, 2.6, sp_fir, Vector3(1.0, 0.96, 1.0), 0.62)
	_rebuild_tree_scene("res://maps/real_world/assets/vegetation/TreeFirC.tscn", "TreeFirC", MESH_OUT + "/fir_pine_c.res", [m_bark_pine, m_pine_twig, m_bark_pine], 0.34, 2.6, sp_fir, Vector3(0.95, 0.85, 0.95), 0.62)
	_rebuild_tree_scene("res://maps/real_world/assets/vegetation/TreeQuiver.tscn", "TreeQuiver", MESH_OUT + "/quiver_tree.res", [m_bark_quiv, m_quiv_crown], 0.34, 2.6, sp_quiv, Vector3(1.0, 1.0, 1.0), 0.65)

	# Completely eliminate old low-poly TreePalm & TreeHeroBanyan visuals -> upgrade both to GLB!
	_rebuild_tree_scene("res://maps/real_world/assets/vegetation/TreePalm.tscn", "TreePalm", MESH_OUT + "/quiver_tree.res", [m_bark_quiv, m_quiv_crown], 0.32, 2.6, sp_quiv, Vector3(1.0, 1.0, 1.0), 0.65)
	_rebuild_tree_scene("res://maps/real_world/assets/vegetation/TreeHeroBanyan.tscn", "TreeHeroBanyan", MESH_OUT + "/tree_hero_banyan_glb.res", [m_bark_br, m_leaf_warm], 0.65, 2.8, sp_br, Vector3(1.32, 1.25, 1.32), 0.70)
