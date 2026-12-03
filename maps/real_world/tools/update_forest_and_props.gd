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

	_ensure_uvs_on_procedural_meshes()
	_update_temple_and_prop_materials()
	_update_forest_vegetation_scene()
	_update_riverbank_and_waterfall()

	print("Updated ForestVegetation, RiverbankDetails, NorthwestWaterfall, and Props with GLB assets & PBR materials.")
	quit(0)

# --- 1. Add Triplanar Box UVs to Procedural Meshes lacking UV0 ---

func _add_box_uvs_to_mesh(mesh_path: String, uv_scale: float = 0.6) -> void:
	var src := load(mesh_path) as ArrayMesh
	if src == null:
		return
	var out := ArrayMesh.new()
	var changed := false
	for s in range(src.get_surface_count()):
		var arr: Array = src.surface_get_arrays(s)
		var uvs = arr[Mesh.ARRAY_TEX_UV]
		if uvs == null or (uvs as PackedVector2Array).is_empty():
			changed = true
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns = arr[Mesh.ARRAY_NORMAL]
			var new_uvs := PackedVector2Array()
			new_uvs.resize(vs.size())
			for i in range(vs.size()):
				var p := vs[i]
				var n: Vector3 = ns[i].abs() if (ns != null and i < ns.size()) else Vector3.UP
				if n.x >= n.y and n.x >= n.z:
					new_uvs[i] = Vector2(p.z, p.y) * uv_scale
				elif n.y >= n.x and n.y >= n.z:
					new_uvs[i] = Vector2(p.x, p.z) * uv_scale
				else:
					new_uvs[i] = Vector2(p.x, p.y) * uv_scale
			arr[Mesh.ARRAY_TEX_UV] = new_uvs
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if changed:
		ResourceSaver.save(out, mesh_path)

func _ensure_uvs_on_procedural_meshes() -> void:
	for mp in [
		"res://maps/real_world/meshes/tree_hero_banyan_mesh.res",
		"res://maps/real_world/meshes/tree_palm_mesh.res",
		"res://maps/real_world/meshes/bush_cluster_mesh.res",
		"res://maps/real_world/meshes/palisade_fence_mesh.res",
		"res://maps/real_world/meshes/standing_stone_mesh.res",
		"res://maps/real_world/meshes/ruin_arch_mesh.res",
		"res://maps/real_world/meshes/stone_ring_circle_mesh.res",
		"res://maps/real_world/meshes/hut_bamboo_rafters_mesh.res",
		"res://maps/real_world/meshes/hut_chulha_hearth_mesh.res",
		"res://maps/real_world/meshes/hut_clay_pot_large_mesh.res",
		"res://maps/real_world/meshes/hut_clay_pot_medium_mesh.res",
		"res://maps/real_world/meshes/hut_clay_bowl_mesh.res",
		"res://maps/real_world/meshes/hut_hanging_basket_mesh.res",
		"res://maps/real_world/meshes/hut_shelf_cabinet_mesh.res",
		"res://maps/real_world/meshes/hut_utensil_rack_mesh.res",
	]:
		_add_box_uvs_to_mesh(mp, 0.55)

# --- 2. Update Props & Temple Materials ---

func _update_temple_and_prop_materials() -> void:
	# Enable triplanar on temple stone shader materials
	for tmat in ["mat_temple_stone_aged.tres", "mat_temple_stone_vcol.tres", "mat_temple_stone_dark.tres"]:
		var sm := load("res://maps/real_world/materials/" + tmat) as ShaderMaterial
		if sm:
			sm.set_shader_parameter("use_triplanar", 1.0)
			ResourceSaver.save(sm, "res://maps/real_world/materials/" + tmat)

	# Upgrade legacy shared material files so any scene referencing them gets realistic PBR textures too!
	var m_aged := load("res://maps/real_world/materials/mat_temple_stone_aged.tres") as Material
	var m_wood := load("res://maps/real_world/materials/mat_pbr_wood_hewn.tres") as Material
	var m_bark := load("res://maps/real_world/materials/mat_pbr_bark_broadleaf.tres") as Material
	var m_leaf := load("res://maps/real_world/materials/mat_pbr_leaf_broadleaf.tres") as Material

	# StandingStone.tscn
	_patch_scene_material("res://maps/real_world/assets/props/StandingStone.tscn", "MeshInstance3D", m_aged)
	# RuinArch.tscn
	_patch_scene_material("res://maps/real_world/assets/props/RuinArch.tscn", "MeshInstance3D", m_aged)
	# PalisadeFence.tscn
	_patch_scene_material("res://maps/real_world/assets/props/PalisadeFence.tscn", "MeshInstance3D", m_wood)
	# WoodenFence.tscn
	var wf_ps := load("res://maps/real_world/assets/props/WoodenFence.tscn") as PackedScene
	var wf_inst := wf_ps.instantiate()
	for ch_name in ["PostLeft", "PostRight", "RailTop", "RailBottom"]:
		var mi := wf_inst.get_node_or_null(ch_name) as MeshInstance3D
		if mi: mi.set_surface_override_material(0, m_wood)
	_save_packed(wf_inst, "res://maps/real_world/assets/props/WoodenFence.tscn")

	# Upgrade mat_bush_muted.tres directly so BushesMultiMesh / OuterBushes gain organic leaf texture
	var mbush := StandardMaterial3D.new()
	mbush.albedo_color = Color(0.68, 0.84, 0.56)
	mbush.albedo_texture = load("res://maps/real_world/textures/leaf_broadleaf_albedo.png") as Texture2D
	mbush.normal_enabled = true
	mbush.normal_texture = load("res://maps/real_world/textures/leaf_broadleaf_normal.png") as Texture2D
	mbush.roughness = 0.90
	mbush.uv1_scale = Vector3(2.2, 2.2, 1.0)
	ResourceSaver.save(mbush, "res://maps/real_world/materials/mat_bush_muted.tres")

	# Also upgrade mat_stone_aged, mat_stone_dark, mat_stone_warm, mat_wood_timber, mat_terracotta, mat_hut_wall, mat_thatch_roof
	_upgrade_std_material("mat_wood_timber.tres", "wood_hewn", Color(0.95, 0.90, 0.84), 1.35, 0.90, Vector3(1.6, 1.6, 1.0))
	_upgrade_std_material("mat_hut_wall.tres", "mud_plaster", Color(1.0, 0.94, 0.86), 1.35, 0.95, Vector3(2.2, 1.4, 1.0))
	_upgrade_std_material("mat_terracotta.tres", "terracotta", Color(1.0, 0.92, 0.88), 1.0, 0.86, Vector3(1.4, 1.4, 1.0))
	_upgrade_std_material("mat_thatch_roof.tres", "thatch_straw", Color(1.04, 0.96, 0.78), 1.45, 0.95, Vector3(4.5, 3.0, 1.0))
	_upgrade_std_material("mat_stone_aged.tres", "temple_stone", Color(1.02, 0.99, 0.93), 1.2, 0.92, Vector3(1.6, 1.6, 1.0))
	_upgrade_std_material("mat_stone_dark.tres", "temple_stone", Color(0.76, 0.74, 0.70), 1.2, 0.94, Vector3(1.6, 1.6, 1.0))
	_upgrade_std_material("mat_stone_warm.tres", "temple_stone", Color(1.10, 1.04, 0.94), 1.1, 0.89, Vector3(1.6, 1.6, 1.0))
	_upgrade_std_material("mat_tree_bark.tres", "bark_broadleaf", Color(0.92, 0.88, 0.82), 1.3, 0.94, Vector3(2.0, 2.0, 1.0))

	# Upgrade TorchPedestal.tscn stone post + animated flame shader
	var tp_ps := load("res://maps/real_world/assets/props/TorchPedestal.tscn") as PackedScene
	var tp_inst := tp_ps.instantiate()
	var post := tp_inst.get_node_or_null("StonePost") as MeshInstance3D
	if post: post.set_surface_override_material(0, m_aged)
	var bowl := tp_inst.get_node_or_null("BrazierBowl") as MeshInstance3D
	if bowl: bowl.set_surface_override_material(0, load("res://maps/real_world/materials/mat_temple_stone_dark.tres") as Material)
	var tl := tp_inst.get_node_or_null("TorchLight") as OmniLight3D
	if tl:
		tl.light_color = Color(1.0, 0.64, 0.28)
		tl.light_energy = 1.45
		tl.set("base_energy", 1.45)
		tl.set("flicker_amplitude", 0.22)
	_save_packed(tp_inst, "res://maps/real_world/assets/props/TorchPedestal.tscn")

func _upgrade_std_material(file_name: String, tex_prefix: String, tint: Color, norm_sc: float, rough_v: float, uv_sc: Vector3) -> void:
	var path := "res://maps/real_world/materials/" + file_name
	var mat := load(path) as StandardMaterial3D
	if mat == null:
		mat = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = load("res://maps/real_world/textures/%s_albedo.png" % tex_prefix) as Texture2D
	mat.normal_enabled = true
	mat.normal_texture = load("res://maps/real_world/textures/%s_normal.png" % tex_prefix) as Texture2D
	mat.normal_scale = norm_sc
	mat.roughness = rough_v
	mat.roughness_texture = load("res://maps/real_world/textures/%s_roughness.png" % tex_prefix) as Texture2D
	mat.ao_enabled = true
	mat.ao_texture = load("res://maps/real_world/textures/%s_ao.png" % tex_prefix) as Texture2D
	mat.ao_light_affect = 0.42
	mat.uv1_scale = uv_sc
	ResourceSaver.save(mat, path)

func _patch_scene_material(scene_path: String, node_name: String, mat: Material) -> void:
	var ps := load(scene_path) as PackedScene
	var inst := ps.instantiate()
	var mi := inst.get_node_or_null(node_name) as MeshInstance3D
	if mi:
		mi.set_surface_override_material(0, mat)
	_save_packed(inst, scene_path)

func _save_packed(node: Node, save_path: String) -> void:
	var ps := PackedScene.new()
	ps.pack(node)
	ResourceSaver.save(ps, save_path)
	node.free()

# --- 3. Update ForestVegetation.tscn ---

func _update_forest_vegetation_scene() -> void:
	# Preserve Tree_000..111, ForestRock_00..27, FallenLog_00..09 exact placements,
	# diversify tree & rock variants from new GLBs, upgrade MultiMeshes (ferns, weeds, moss, outer trees)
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
	var sc_palm := load("res://maps/real_world/assets/vegetation/TreePalm.tscn") as PackedScene
	var sc_quiver := load("res://maps/real_world/assets/vegetation/TreeQuiver.tscn") as PackedScene
	var sc_banyan := load("res://maps/real_world/assets/vegetation/TreeHeroBanyan.tscn") as PackedScene

	var old_trees := old_inst.get_node("Trees")
	var t_idx := 0
	for child in old_trees.get_children():
		var src_file := child.scene_file_path.get_file()
		var target_ps := sc_broad
		if src_file == "TreeHeroBanyan.tscn":
			target_ps = sc_banyan
		elif src_file == "TreeTallPine.tscn":
			var fir_list := [sc_fir_a, sc_fir_b, sc_fir_c]
			target_ps = fir_list[t_idx % 3]
		elif src_file == "TreePalm.tscn":
			target_ps = sc_quiver if (t_idx % 2 == 0) else sc_palm
		elif src_file == "TreeBroadleafWarm.tscn":
			target_ps = sc_broad_w
		else:
			target_ps = sc_broad

		var inst := target_ps.instantiate() as Node3D
		inst.name = child.name
		inst.transform = (child as Node3D).transform
		trees_group.add_child(inst)
		inst.owner = root
		t_idx += 1

	var rock_scenes := []
	for rnum in ["07", "08", "09", "10", "11", "12", "13"]:
		rock_scenes.append(load("res://maps/real_world/assets/rocks/MossyRock%s.tscn" % rnum) as PackedScene)

	var r_idx := 0
	for child in old_inst.get_node("ForestRocks").get_children():
		var rps: PackedScene = rock_scenes[r_idx % rock_scenes.size()]
		var inst := rps.instantiate() as Node3D
		inst.name = child.name
		inst.transform = (child as Node3D).transform
		rocks_group.add_child(inst)
		inst.owner = root
		r_idx += 1

	var sc_log := load("res://maps/real_world/assets/props/FallenLog.tscn") as PackedScene
	for child in old_inst.get_node("FallenLogs").get_children():
		var inst := sc_log.instantiate() as Node3D
		inst.name = child.name
		inst.transform = (child as Node3D).transform
		logs_group.add_child(inst)
		inst.owner = root

	# Upgrade BushesMultiMesh using GLB-derived leafy bush cluster & clear only the immediate waterfall pool/arch
	var bush_xfs_raw := _read_mm_xforms_from_backup("bush_multimesh.tres")
	var bush_xfs: Array[Transform3D] = []
	for bxf in bush_xfs_raw:
		var bp2 := Vector2(bxf.origin.x, bxf.origin.z)
		if bp2.distance_to(Vector2(-43.6, -37.0)) < 9.5:
			continue
		bush_xfs.append(bxf)
	var bush_glb_mesh := load("res://maps/real_world/meshes/imported/bush_glb_cluster.res") as Mesh
	_add_multimesh_node(root, "BushesMultiMesh", bush_glb_mesh, bush_xfs, load("res://maps/real_world/materials/mat_pbr_weed.tres") as Material, false, "res://maps/real_world/resources/bush_multimesh.tres", 72.0, root)

	# Upgrade FernsMultiMesh using imported decimated fern_a.res (~392 tris, 320 instances)
	var fern_xforms := _read_mm_xforms_from_backup("fern_multimesh.tres", 320)
	_add_multimesh_node(root, "FernsMultiMesh", load("res://maps/real_world/meshes/imported/fern_a.res") as Mesh, fern_xforms, load("res://maps/real_world/materials/mat_pbr_fern.tres") as Material, false, "res://maps/real_world/resources/fern_multimesh.tres", 36.0, root)

	# Add secondary FernsMultiMeshB (fern_d ~380 tris, 120 larger hero ferns around shade & pathsides)
	var rng := RandomNumberGenerator.new(); rng.seed = 31337
	var fern_c_xf: Array[Transform3D] = []
	var attempts := 0
	while fern_c_xf.size() < 120 and attempts < 3000:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-56.0, 56.0), rng.randf_range(-46.0, 46.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.20 or nr > 0.90: continue
		if not _is_forest_spot_valid(p2, 4.1): continue
		var h := _sample_island_height(p2.x, p2.y)
		var sc := rng.randf_range(0.85, 1.35)
		fern_c_xf.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc)), Vector3(p2.x, h - 0.02, p2.y)))
	_add_multimesh_node(root, "FernsBroadMultiMesh", load("res://maps/real_world/meshes/imported/fern_d.res") as Mesh, fern_c_xf, load("res://maps/real_world/materials/mat_pbr_fern.tres") as Material, false, "res://maps/real_world/resources/fern_d_multimesh.tres", 34.0, root)

	# Add WeedsMultiMesh (260 forest-floor weeds from decimated weed_plant_02_a)
	var weed_xf: Array[Transform3D] = []
	attempts = 0
	while weed_xf.size() < 260 and attempts < 4500:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-56.0, 56.0), rng.randf_range(-46.0, 46.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.19 or nr > 0.91: continue
		if not _is_forest_spot_valid(p2, 3.8): continue
		var h := _sample_island_height(p2.x, p2.y)
		var sc := rng.randf_range(0.85, 1.55)
		weed_xf.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc)), Vector3(p2.x, h - 0.02, p2.y)))
	_add_multimesh_node(root, "WeedsMultiMesh", load("res://maps/real_world/meshes/imported/weed_a.res") as Mesh, weed_xf, load("res://maps/real_world/materials/mat_pbr_weed.tres") as Material, false, "res://maps/real_world/resources/weed_multimesh.tres", 32.0, root)

	# Add MossMultiMesh (160 moss cushion patches around rocks, tree bases & damp forest spots)
	var moss_xf: Array[Transform3D] = []
	attempts = 0
	while moss_xf.size() < 160 and attempts < 3200:
		attempts += 1
		var p2 := Vector2(rng.randf_range(-56.0, 56.0), rng.randf_range(-46.0, 46.0))
		var nr := _island_norm_radius(p2.x, p2.y)
		if nr < 0.20 or nr > 0.93: continue
		if not _is_forest_spot_valid(p2, 3.7): continue
		var h := _sample_island_height(p2.x, p2.y)
		var sc := rng.randf_range(0.9, 1.75)
		moss_xf.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc)), Vector3(p2.x, h - 0.01, p2.y)))
	_add_multimesh_node(root, "MossMultiMesh", load("res://maps/real_world/meshes/imported/moss_patch.res") as Mesh, moss_xf, load("res://maps/real_world/materials/mat_pbr_moss.tres") as Material, false, "res://maps/real_world/resources/moss_multimesh.tres", 30.0, root)

	# Upgrade OuterSlopeVegetation using lightweight GLB-derived MultiMesh trees & outer-ring materials
	var outer_group := Node3D.new(); outer_group.name = "OuterSlopeVegetation"; root.add_child(outer_group); outer_group.owner = root
	var old_outer := old_inst.get_node("OuterSlopeVegetation")

	var m_bark_out := load("res://maps/real_world/materials/mat_pbr_bark_outer.tres") as Material
	var m_bark_quiv := load("res://maps/real_world/materials/mat_pbr_bark_quiver.tres") as Material
	var m_leaf_out := load("res://maps/real_world/materials/mat_pbr_leaf_outer.tres") as Material
	var m_leaf_warm_out := load("res://maps/real_world/materials/mat_pbr_leaf_warm_outer.tres") as Material
	var m_pine_out := load("res://maps/real_world/materials/mat_pbr_pine_twig_outer.tres") as Material
	var m_bush := load("res://maps/real_world/materials/mat_bush_muted.tres") as Material

	var ts_trunk := load("res://maps/real_world/meshes/imported/tree_small_mm_trunk.res") as Mesh
	var ts_crown := load("res://maps/real_world/meshes/imported/tree_small_mm_crown.res") as Mesh
	var fir_trunk := load("res://maps/real_world/meshes/imported/fir_pine_mm_trunk.res") as Mesh
	var fir_crown := load("res://maps/real_world/meshes/imported/fir_pine_mm_crown.res") as Mesh

	# Filter out any outer instances near the NE Temple cliff backdrop so nothing floats above the temple
	var ob_xf := _filter_outer_xforms(_read_mm_xforms_from_backup("outerbroadleaf_trunks_mm.tres"))
	var ow_xf := _filter_outer_xforms(_read_mm_xforms_from_backup("outerwarm_trunks_mm.tres"))
	var op_xf := _filter_outer_xforms(_read_mm_xforms_from_backup("outerpine_trunks_mm.tres"))
	var opalm_xf := _filter_outer_xforms(_read_mm_xforms_from_backup("outerpalm_trunks_mm.tres"))
	var obush_xf := _filter_outer_xforms(_read_mm_xforms_from_backup("outer_bush_mm.tres"))

	_add_multimesh_node(outer_group, "OuterBroadleafTrunks", ts_trunk, ob_xf, m_bark_out, false, "res://maps/real_world/resources/outerbroadleaf_trunks_mm.tres", 150.0, root)
	_add_multimesh_node(outer_group, "OuterBroadleafCrowns", ts_crown, ob_xf, m_leaf_out, false, "res://maps/real_world/resources/outerbroadleaf_crowns_mm.tres", 150.0, root)
	_add_multimesh_node(outer_group, "OuterWarmTrunks", ts_trunk, ow_xf, m_bark_out, false, "res://maps/real_world/resources/outerwarm_trunks_mm.tres", 150.0, root)
	_add_multimesh_node(outer_group, "OuterWarmCrowns", ts_crown, ow_xf, m_leaf_warm_out, false, "res://maps/real_world/resources/outerwarm_crowns_mm.tres", 150.0, root)
	_add_multimesh_node(outer_group, "OuterPineTrunks", fir_trunk, op_xf, m_bark_out, false, "res://maps/real_world/resources/outerpine_trunks_mm.tres", 150.0, root)
	_add_multimesh_node(outer_group, "OuterPineCrowns", fir_crown, op_xf, m_pine_out, false, "res://maps/real_world/resources/outerpine_crowns_mm.tres", 150.0, root)

	# Keep OuterPalm using upgraded palm meshes + lightweight outer textures
	var palm_tr_mesh := (old_outer.get_node("OuterPalmTrunks") as MultiMeshInstance3D).multimesh.mesh
	var palm_cr_mesh := (old_outer.get_node("OuterPalmCrowns") as MultiMeshInstance3D).multimesh.mesh
	_add_multimesh_node(outer_group, "OuterPalmTrunks", palm_tr_mesh, opalm_xf, m_bark_quiv, false, "res://maps/real_world/resources/outerpalm_trunks_mm.tres", 145.0, root)
	_add_multimesh_node(outer_group, "OuterPalmCrowns", palm_cr_mesh, opalm_xf, m_leaf_out, false, "res://maps/real_world/resources/outerpalm_crowns_mm.tres", 145.0, root)

	_add_multimesh_node(outer_group, "OuterBushes", bush_glb_mesh, obush_xf, m_leaf_out, false, "res://maps/real_world/resources/outer_bush_mm.tres", 120.0, root)

	old_inst.free()
	_save_packed(root, "res://maps/real_world/scenes/ForestVegetation.tscn")

func _read_mm_xforms_from_backup(backup_file: String, cap: int = 99999) -> Array[Transform3D]:
	var path := "res://maps/real_world/backups_pre_upgrade/resources/" + backup_file
	var txt := FileAccess.get_file_as_string(path)
	var tag := "buffer = PackedFloat32Array("
	var sidx := txt.find(tag)
	if sidx < 0:
		push_error("No buffer found in " + path)
		return []
	var start := sidx + tag.length()
	var end := txt.find(")", start)
	var body := txt.substr(start, end - start)
	var parts := body.split(",")
	var count := mini(parts.size() / 12, cap)
	var res: Array[Transform3D] = []
	res.resize(count)
	for i in range(count):
		var k := i * 12
		var bx := Vector3(parts[k].to_float(), parts[k + 4].to_float(), parts[k + 8].to_float())
		var by := Vector3(parts[k + 1].to_float(), parts[k + 5].to_float(), parts[k + 9].to_float())
		var bz := Vector3(parts[k + 2].to_float(), parts[k + 6].to_float(), parts[k + 10].to_float())
		var o := Vector3(parts[k + 3].to_float(), parts[k + 7].to_float(), parts[k + 11].to_float())
		res[i] = Transform3D(Basis(bx, by, bz), o)
	print("  Loaded %d transforms from %s" % [count, backup_file])
	return res

func _filter_outer_xforms(xfs: Array[Transform3D]) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for xf in xfs:
		var p2 := Vector2(xf.origin.x, xf.origin.z)
		# Keep clear of NE Temple mountain backdrop & NW Waterfall cliff so no trees float on vertical cliff faces
		if p2.distance_to(Vector2(30.0, -35.0)) < 16.0:
			continue
		if p2.distance_to(Vector2(-44.0, -37.0)) < 15.0:
			continue
		out.append(xf)
	return out

func _add_multimesh_node(parent: Node, node_name: String, mesh_res: Mesh, xforms: Array[Transform3D], mat: Material, shadows: bool, save_path: String, vis_end: float, owner_node: Node) -> void:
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
	mmi.multimesh = ResourceLoader.load(save_path, "MultiMesh", ResourceLoader.CACHE_MODE_IGNORE) as MultiMesh
	mmi.material_override = mat
	mmi.lod_bias = 0.50
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		mmi.visibility_range_end = vis_end
		mmi.visibility_range_end_margin = 8.0
	parent.add_child(mmi)
	mmi.owner = owner_node

# --- 4. Update RiverbankDetails.tscn & NorthwestWaterfall.tscn ---

func _update_riverbank_and_waterfall() -> void:
	var m_rock_a := load("res://maps/real_world/materials/mat_rock_mossy_a.tres") as Material
	var m_rock_b := load("res://maps/real_world/materials/mat_rock_mossy_b.tres") as Material

	var rb_ps := load("res://maps/real_world/scenes/RiverbankDetails.tscn") as PackedScene
	var rb := rb_ps.instantiate()
	var ra_xf := _read_mm_xforms_from_backup("river_rocks_a_mm.tres")
	var rb_xf := _read_mm_xforms_from_backup("river_rocks_b_mm.tres")
	rb.get_node("RiverbankRocksA").queue_free()
	rb.get_node("RiverbankRocksB").queue_free()
	await process_frame
	_add_multimesh_node(rb, "RiverbankRocksA", load("res://maps/real_world/meshes/imported/rock_08.res") as Mesh, ra_xf, m_rock_a, false, "res://maps/real_world/resources/river_rocks_a_mm.tres", 105.0, rb)
	_add_multimesh_node(rb, "RiverbankRocksB", load("res://maps/real_world/meshes/imported/rock_10.res") as Mesh, rb_xf, m_rock_b, false, "res://maps/real_world/resources/river_rocks_b_mm.tres", 105.0, rb)

	var rock_09 := load("res://maps/real_world/meshes/imported/rock_09.res") as Mesh
	for c in rb.get_children():
		if "RiverRapidRock" in c.name and c is MeshInstance3D:
			var mi := c as MeshInstance3D
			mi.mesh = rock_09
			mi.material_override = m_rock_b
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_save_packed(rb, "res://maps/real_world/scenes/RiverbankDetails.tscn")

	# NorthwestWaterfall: add lush GLB ferns, weeds, moss, and mossy rim rocks around the pool rim
	# Pool center is (-7.4, 0.04, -7.8) local to Arena1 (-35, 0.6, -28), well outside 6.5m clearing spokes
	var wf_ps := load("res://maps/real_world/scenes/landmarks/NorthwestWaterfall.tscn") as PackedScene
	var wf := wf_ps.instantiate()

	var wf_dress := wf.get_node_or_null("WaterfallDressing")
	if wf_dress:
		wf_dress.queue_free()
		await process_frame
	wf_dress = Node3D.new()
	wf_dress.name = "WaterfallDressing"
	wf.add_child(wf_dress)
	wf_dress.owner = wf

	var sc_rock07 := load("res://maps/real_world/assets/rocks/MossyRock07.tscn") as PackedScene
	var sc_rock12 := load("res://maps/real_world/assets/rocks/MossyRock12.tscn") as PackedScene
	var sc_fern_b := load("res://maps/real_world/assets/vegetation/FernB.tscn") as PackedScene
	var sc_fern_c := load("res://maps/real_world/assets/vegetation/FernC.tscn") as PackedScene
	var sc_moss := load("res://maps/real_world/assets/vegetation/MossPatch.tscn") as PackedScene

	var rim_spots := [
		{"sc": sc_rock07, "pos": Vector3(-11.4, -0.05, -8.8), "yaw": 0.6, "s": 1.1},
		{"sc": sc_rock12, "pos": Vector3(-3.6, -0.05, -9.2), "yaw": 1.9, "s": 1.05},
		{"sc": sc_fern_b, "pos": Vector3(-10.5, 0.02, -4.9), "yaw": 0.3, "s": 1.15},
		{"sc": sc_fern_c, "pos": Vector3(-4.2, 0.02, -10.0), "yaw": 2.1, "s": 1.2},
		{"sc": sc_fern_b, "pos": Vector3(-11.7, 0.02, -7.2), "yaw": 1.2, "s": 1.1},
		{"sc": sc_moss, "pos": Vector3(-10.8, 0.03, -6.6), "yaw": 0.4, "s": 1.4},
		{"sc": sc_moss, "pos": Vector3(-5.2, 0.03, -10.6), "yaw": 1.7, "s": 1.5},
		{"sc": sc_moss, "pos": Vector3(-3.8, 0.03, -8.5), "yaw": 2.6, "s": 1.3},
	]
	for i in range(rim_spots.size()):
		var sp: Dictionary = rim_spots[i]
		var inst := (sp["sc"] as PackedScene).instantiate() as Node3D
		inst.name = "WfProp_%02d" % i
		inst.transform = Transform3D(Basis(Vector3.UP, sp["yaw"]).scaled(Vector3.ONE * sp["s"]), sp["pos"])
		wf_dress.add_child(inst)
		inst.owner = wf

	_save_packed(wf, "res://maps/real_world/scenes/landmarks/NorthwestWaterfall.tscn")

# --- 5. Terrain Sampling Helpers (matching step 6) ---

func _island_norm_radius(x: float, z: float) -> float:
	var angle := atan2(z, x)
	var mod := 1.0 + 0.055 * cos(angle * 3.0 + 0.4) + 0.038 * sin(angle * 5.0 - 0.8) + 0.025 * cos(angle * 2.0)
	return sqrt((x / (60.0 * mod)) * (x / (60.0 * mod)) + (z / (50.0 * mod)) * (z / (50.0 * mod)))

func _smoothstep(edge0: float, edge1: float, val: float) -> float:
	var t := clampf((val - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func _dist_to_segment_2d(p: Vector2, a: Vector2, b: Vector2) -> Dictionary:
	var ab := b - a
	var len_sq := ab.length_squared()
	var t := 0.0
	if len_sq > 0.0001:
		t = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return {"dist": p.distance_to(a + ab * t), "t": t}

func _is_forest_spot_valid(p: Vector2, path_buffer: float) -> bool:
	if p.distance_to(Vector2(CAMP_POS.x, CAMP_POS.z)) < 11.8: return false
	for cp in CLEARINGS:
		if p.distance_to(Vector2(cp.x, cp.z)) < 11.4: return false
	if p.distance_to(Vector2(-43.0, -37.0)) < 9.8: return false
	if p.distance_to(Vector2(34.0, -37.5)) < 8.4: return false
	for cp in CLEARINGS:
		var seg := _dist_to_segment_2d(p, Vector2(CAMP_POS.x, CAMP_POS.z), Vector2(cp.x, cp.z))
		if seg["dist"] < path_buffer: return false
	return true

func _sample_island_height(x: float, z: float) -> float:
	var norm_r := _island_norm_radius(x, z)
	var n := _noise.get_noise_2d(x, z)
	var h := 0.95 + n * 0.85
	var p2 := Vector2(x, z)
	var w_camp := 1.0 - _smoothstep(9.0, 16.5, p2.distance_to(Vector2(CAMP_POS.x, CAMP_POS.z)))
	h = lerpf(h, CAMP_POS.y, w_camp)
	for cp in CLEARINGS:
		var w_c := 1.0 - _smoothstep(9.5, 15.5, p2.distance_to(Vector2(cp.x, cp.z)))
		h = lerpf(h, cp.y, w_c)
	for cp in CLEARINGS:
		var seg := _dist_to_segment_2d(p2, Vector2(CAMP_POS.x, CAMP_POS.z), Vector2(cp.x, cp.z))
		if seg["dist"] < 7.0:
			var path_h := lerpf(CAMP_POS.y, cp.y, _smoothstep(0.0, 1.0, seg["t"]))
			var w_p := (1.0 - _smoothstep(2.6, 7.0, seg["dist"])) * 0.9
			h = lerpf(h, path_h, w_p)
	return lerpf(h, -2.0, _smoothstep(0.93, 1.07, norm_r))
