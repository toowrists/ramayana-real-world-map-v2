@tool
extends SceneTree

const MAT_DIR := "res://maps/real_world/materials"
const TEX_DIR := "res://maps/real_world/textures"
const MESH_OUT := "res://maps/real_world/meshes/imported"
const CAMP_PATH := "res://maps/real_world/scenes/landmarks/CentralCamp.tscn"

func _initialize() -> void:
	_create_hut_and_fire_materials()
	var thatch_mesh := _build_thatch_roof_mesh()
	var strands_mesh := _build_thatch_strands_mesh()
	var ember_mesh := _build_ember_bed_mesh(0.56, 0.09)
	var hearth_ember_mesh := _build_ember_bed_mesh(0.18, 0.03)
	var flame_ribbons := _build_flame_ribbons_mesh(0.42, 0.78)
	var hearth_flames := _build_flame_ribbons_mesh(0.14, 0.24)
	var log_mesh := _build_gnarled_log_mesh(0.84, 0.068)

	ResourceSaver.save(thatch_mesh, MESH_OUT + "/hut_roof_thatch_mesh.res")
	ResourceSaver.save(strands_mesh, MESH_OUT + "/hut_roof_thatch_strands.res")
	ResourceSaver.save(ember_mesh, MESH_OUT + "/campfire_ember_bed.res")
	ResourceSaver.save(hearth_ember_mesh, MESH_OUT + "/hearth_ember_bed.res")
	ResourceSaver.save(flame_ribbons, MESH_OUT + "/campfire_flame_ribbons.res")
	ResourceSaver.save(hearth_flames, MESH_OUT + "/hearth_flame_ribbons.res")
	ResourceSaver.save(log_mesh, MESH_OUT + "/campfire_log.res")

	await _upgrade_central_camp_scene()
	print("CentralCamp upgraded: layered Indian thatch roof, mud walls, chimney smoke, and campfire.")
	quit(0)

func _tex(name: String) -> Texture2D:
	return load("%s/%s" % [TEX_DIR, name]) as Texture2D

# --- 1. Materials & Shaders ---

func _create_hut_and_fire_materials() -> void:
	# Main layered golden-ochre Indian straw thatch
	var m_thatch := StandardMaterial3D.new()
	m_thatch.vertex_color_use_as_albedo = true
	m_thatch.albedo_color = Color(1.0, 0.96, 0.88)
	m_thatch.albedo_texture = _tex("thatch_straw_albedo.png")
	m_thatch.normal_enabled = true
	m_thatch.normal_texture = _tex("thatch_straw_normal.png")
	m_thatch.normal_scale = 1.65
	m_thatch.roughness = 0.96
	m_thatch.metallic_specular = 0.04
	m_thatch.roughness_texture = _tex("thatch_straw_roughness.png")
	m_thatch.ao_enabled = true
	m_thatch.ao_texture = _tex("thatch_straw_ao.png")
	m_thatch.ao_light_affect = 0.65
	m_thatch.uv1_scale = Vector3(1.0, 1.0, 1.0)
	ResourceSaver.save(m_thatch, MAT_DIR + "/mat_hut_thatch.tres")

	# Hanging dry grass eave/tier fringe strands (alpha scissor, double-sided)
	var m_fringe := StandardMaterial3D.new()
	m_fringe.vertex_color_use_as_albedo = true
	m_fringe.albedo_color = Color(1.0, 0.95, 0.82)
	m_fringe.albedo_texture = _tex("thatch_fringe_albedo.png")
	m_fringe.normal_enabled = true
	m_fringe.normal_texture = _tex("thatch_fringe_normal.png")
	m_fringe.normal_scale = 1.25
	m_fringe.roughness = 0.92
	m_fringe.roughness_texture = _tex("thatch_fringe_roughness.png")
	m_fringe.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_fringe.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m_fringe.alpha_scissor_threshold = 0.34
	m_fringe.backlight_enabled = true
	m_fringe.backlight = Color(0.28, 0.21, 0.08)
	ResourceSaver.save(m_fringe, MAT_DIR + "/mat_hut_thatch_fringe.tres")

	# Traditional hand-plastered earthy mud walls (single-tap UV for iGPU speed + crisp trowel texture)
	var m_mud := StandardMaterial3D.new()
	m_mud.albedo_color = Color(0.88, 0.74, 0.58)
	m_mud.albedo_texture = _tex("mud_plaster_albedo.png")
	m_mud.normal_enabled = true
	m_mud.normal_texture = _tex("mud_plaster_normal.png")
	m_mud.normal_scale = 1.25
	m_mud.roughness = 0.98
	m_mud.metallic_specular = 0.08
	m_mud.roughness_texture = _tex("mud_plaster_roughness.png")
	m_mud.ao_enabled = true
	m_mud.ao_texture = _tex("mud_plaster_ao.png")
	m_mud.ao_light_affect = 0.55
	m_mud.uv1_scale = Vector3(2.4, 1.4, 1.0)
	ResourceSaver.save(m_mud, MAT_DIR + "/mat_pbr_mud_wall.tres")

	# Darker compacted geru / cow-dung washed earthen floor & courtyard ring (single-tap UV for high iGPU FPS)
	var m_floor := StandardMaterial3D.new()
	m_floor.albedo_color = Color(0.68, 0.50, 0.35)
	m_floor.albedo_texture = _tex("mud_plaster_albedo.png")
	m_floor.normal_enabled = true
	m_floor.normal_texture = _tex("mud_plaster_normal.png")
	m_floor.normal_scale = 0.55
	m_floor.roughness = 0.97
	m_floor.metallic_specular = 0.06
	m_floor.roughness_texture = _tex("mud_plaster_roughness.png")
	m_floor.ao_enabled = true
	m_floor.ao_texture = _tex("mud_plaster_ao.png")
	m_floor.uv1_scale = Vector3(5.0, 5.0, 1.0)
	ResourceSaver.save(m_floor, MAT_DIR + "/mat_pbr_mud_floor.tres")

	# Soot-darkened terracotta/mud chimney & fire ring stones
	var m_chim_pot := StandardMaterial3D.new()
	m_chim_pot.albedo_color = Color(0.72, 0.44, 0.31)
	m_chim_pot.albedo_texture = _tex("terracotta_albedo.png")
	m_chim_pot.normal_enabled = true
	m_chim_pot.normal_texture = _tex("terracotta_normal.png")
	m_chim_pot.normal_scale = 1.3
	m_chim_pot.roughness = 0.90
	m_chim_pot.roughness_texture = _tex("terracotta_roughness.png")
	m_chim_pot.uv1_scale = Vector3(1.6, 1.2, 1.0)
	ResourceSaver.save(m_chim_pot, MAT_DIR + "/mat_pbr_terracotta_chimney.tres")

	var m_soot := StandardMaterial3D.new()
	m_soot.albedo_color = Color(0.36, 0.33, 0.30)
	m_soot.albedo_texture = _tex("rock_granite_albedo.png")
	m_soot.normal_enabled = true
	m_soot.normal_texture = _tex("rock_granite_normal.png")
	m_soot.normal_scale = 1.35
	m_soot.roughness = 0.95
	m_soot.roughness_texture = _tex("rock_granite_roughness.png")
	ResourceSaver.save(m_soot, MAT_DIR + "/mat_campfire_stone_soot.tres")

	# Glowing campfire ember bed shader material
	var m_ember := ShaderMaterial.new()
	m_ember.shader = load("res://maps/real_world/shaders/campfire_embers.gdshader") as Shader
	m_ember.set_shader_parameter("glow_intensity", 2.2)
	ResourceSaver.save(m_ember, MAT_DIR + "/mat_campfire_embers.tres")

	# Animated campfire flame tongue shader material (rich orange/red/gold licking tongues)
	var m_flame := ShaderMaterial.new()
	m_flame.shader = load("res://maps/real_world/shaders/campfire_flame.gdshader") as Shader
	m_flame.set_shader_parameter("flame_tex", _tex("particle_flame_wisp.png"))
	m_flame.set_shader_parameter("flame_speed", 1.85)
	m_flame.set_shader_parameter("sway_amount", 0.085)
	m_flame.set_shader_parameter("intensity", 0.58)
	ResourceSaver.save(m_flame, MAT_DIR + "/mat_campfire_flame.tres")

	# Charred burning firewood log shader (dark bark outside, glowing cracks ONLY near burnt center tips!)
	var m_burn_log := ShaderMaterial.new()
	m_burn_log.shader = load("res://maps/real_world/shaders/campfire_log.gdshader") as Shader
	m_burn_log.set_shader_parameter("wood_albedo", _tex("deadwood_albedo.png"))
	m_burn_log.set_shader_parameter("wood_normal", _tex("deadwood_normal.png"))
	m_burn_log.set_shader_parameter("wood_roughness", _tex("deadwood_roughness.png"))
	ResourceSaver.save(m_burn_log, MAT_DIR + "/mat_campfire_log_charred.tres")

	# Chimney & fire smoke particle material (soft grey-white without expensive depth proximity copy pass)
	var m_smoke := StandardMaterial3D.new()
	m_smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_smoke.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m_smoke.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m_smoke.billboard_keep_scale = true
	m_smoke.vertex_color_use_as_albedo = true
	m_smoke.albedo_texture = _tex("particle_smoke_puff.png")
	m_smoke.albedo_color = Color(0.88, 0.90, 0.94, 0.88)
	m_smoke.roughness = 1.0
	m_smoke.emission_enabled = true
	m_smoke.emission = Color(0.26, 0.28, 0.34)
	m_smoke.emission_energy_multiplier = 0.16
	ResourceSaver.save(m_smoke, MAT_DIR + "/mat_smoke_particle.tres")

	# GPU flame wisp particle material
	var m_gpu_flame := StandardMaterial3D.new()
	m_gpu_flame.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_gpu_flame.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m_gpu_flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_gpu_flame.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m_gpu_flame.billboard_keep_scale = true
	m_gpu_flame.vertex_color_use_as_albedo = true
	m_gpu_flame.albedo_texture = _tex("particle_flame_wisp.png")
	m_gpu_flame.albedo_color = Color(1.0, 0.85, 0.55, 0.85)
	ResourceSaver.save(m_gpu_flame, MAT_DIR + "/mat_flame_particle.tres")

	# GPU spark / ember particle material
	var m_spark := StandardMaterial3D.new()
	m_spark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_spark.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m_spark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_spark.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m_spark.billboard_keep_scale = true
	m_spark.vertex_color_use_as_albedo = true
	m_spark.albedo_texture = _tex("particle_ember_glow.png")
	m_spark.albedo_color = Color(1.0, 0.72, 0.25, 1.0)
	ResourceSaver.save(m_spark, MAT_DIR + "/mat_spark_particle.tres")

# --- 2. Procedural Indian Thatched Roof Geometry ---

func _organic_wave(x: float, seed_off: float) -> float:
	return (
		sin(x * 1.9 + seed_off) * 0.45
		+ sin(x * 4.3 + seed_off * 1.7) * 0.32
		+ cos(x * 8.7 + seed_off * 2.3) * 0.23
	)

func _add_quad(st: SurfaceTool, p00: Vector3, p10: Vector3, p11: Vector3, p01: Vector3, uv00: Vector2, uv10: Vector2, uv11: Vector2, uv01: Vector2, c00: Color, c10: Color, c11: Color, c01: Color) -> void:
	st.set_color(c00); st.set_uv(uv00); st.add_vertex(p00)
	st.set_color(c10); st.set_uv(uv10); st.add_vertex(p10)
	st.set_color(c11); st.set_uv(uv11); st.add_vertex(p11)

	st.set_color(c00); st.set_uv(uv00); st.add_vertex(p00)
	st.set_color(c11); st.set_uv(uv11); st.add_vertex(p11)
	st.set_color(c01); st.set_uv(uv01); st.add_vertex(p01)

func _build_thatch_roof_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_w := 4.62
	var ridge_y := 4.54
	var slope := 0.492
	var nx := 40
	var tiers := 7

	# Build 7 thick, undulating overlapping straw courses on Front (+Z) and Back (-Z) slopes
	for side_v in [1.0, -1.0]:
		var side := float(side_v)
		for tier in range(tiers):
			var z_eave_abs := 4.30 - float(tier) * 0.60
			var z_top_abs := maxf(0.06, z_eave_abs - 0.72)
			var thick_lip := 0.145 + (0.025 if (tier % 2 == 0) else 0.0)
			var tier_tint := 0.90 + 0.08 * sin(float(tier) * 1.4)

			for ix in range(nx):
				var fx0 := float(ix) / float(nx)
				var fx1 := float(ix + 1) / float(nx)
				var x0 := lerpf(-half_w, half_w, fx0)
				var x1 := lerpf(-half_w, half_w, fx1)

				var w0 := _organic_wave(x0, float(tier) * 3.1 + side * 5.0)
				var w1 := _organic_wave(x1, float(tier) * 3.1 + side * 5.0)

				# Subtle roof settle sag + wavy hand-cut lower eave edges
				var sag0 := -0.045 * (1.0 - (x0 / half_w) * (x0 / half_w)) * (1.0 - float(tier) / float(tiers))
				var sag1 := -0.045 * (1.0 - (x1 / half_w) * (x1 / half_w)) * (1.0 - float(tier) / float(tiers))

				var ze0 := (z_eave_abs + w0 * 0.065) * side
				var ze1 := (z_eave_abs + w1 * 0.065) * side
				var ye0 := ridge_y - slope * z_eave_abs + sag0
				var ye1 := ridge_y - slope * z_eave_abs + sag1

				var zt0 := z_top_abs * side
				var zt1 := z_top_abs * side
				var yt0 := ridge_y - slope * z_top_abs + sag0 * 0.5
				var yt1 := ridge_y - slope * z_top_abs + sag1 * 0.5

				# Outer bundle top surface & thick undercut shadow lip at each course edge
				var n_lip := Vector3(0.0, 0.89, 0.45 * side).normalized()
				var p_top0 := Vector3(x0, yt0 + 0.08, zt0)
				var p_top1 := Vector3(x1, yt1 + 0.08, zt1)
				var p_lip0 := Vector3(x0, ye0 + thick_lip + w0 * 0.025, ze0 + side * 0.04)
				var p_lip1 := Vector3(x1, ye1 + thick_lip + w1 * 0.025, ze1 + side * 0.04)
				var p_und0 := Vector3(x0, ye0 - 0.03, ze0 - side * 0.04)
				var p_und1 := Vector3(x1, ye1 - 0.03, ze1 - side * 0.04)

				# Warm golden-ochre + weathered bundle striping vertex colors
				var stripe0 := 0.88 + 0.14 * sin(x0 * 7.5 + float(tier) * 2.1)
				var stripe1 := 0.88 + 0.14 * sin(x1 * 7.5 + float(tier) * 2.1)
				var c_sun0 := Color(0.96, 0.80, 0.36) * (tier_tint * stripe0)
				var c_sun1 := Color(0.96, 0.80, 0.36) * (tier_tint * stripe1)
				var c_mid0 := Color(0.84, 0.65, 0.27) * (tier_tint * stripe0)
				var c_mid1 := Color(0.84, 0.65, 0.27) * (tier_tint * stripe1)
				var c_sh0 := Color(0.45, 0.32, 0.14) * stripe0
				var c_sh1 := Color(0.45, 0.32, 0.14) * stripe1

				var u0 := x0 * 1.1
				var u1 := x1 * 1.1
				if side > 0.0:
					# Sloped bundle outer face
					_add_quad(st, p_top0, p_top1, p_lip1, p_lip0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.85), Vector2(u0, 0.85), c_mid0, c_mid1, c_sun1, c_sun0)
					# Thick cut thatch course underside fascia
					_add_quad(st, p_lip0, p_lip1, p_und1, p_und0, Vector2(u0, 0.72), Vector2(u1, 0.72), Vector2(u1, 1.0), Vector2(u0, 1.0), c_mid0, c_mid1, c_sh1, c_sh0)
				else:
					_add_quad(st, p_top1, p_top0, p_lip0, p_lip1, Vector2(u1, 0.0), Vector2(u0, 0.0), Vector2(u0, 0.85), Vector2(u1, 0.85), c_mid1, c_mid0, c_sun0, c_sun1)
					_add_quad(st, p_lip1, p_lip0, p_und0, p_und1, Vector2(u1, 0.72), Vector2(u0, 0.72), Vector2(u0, 1.0), Vector2(u1, 1.0), c_mid1, c_mid0, c_sh0, c_sh1)

				# End caps at left & right gables so roof courses look thick from gable view
				if ix == 0:
					_add_quad(st, p_top0, p_lip0, p_und0, Vector3(x0, yt0 - 0.05, zt0), Vector2(0, 0), Vector2(0.8, 0), Vector2(0.8, 0.3), Vector2(0, 0.3), c_mid0, c_sun0, c_sh0, c_sh0)
				if ix == nx - 1:
					_add_quad(st, p_lip1, p_top1, Vector3(x1, yt1 - 0.05, zt1), p_und1, Vector2(0.8, 0), Vector2(0, 0), Vector2(0, 0.3), Vector2(0.8, 0.3), c_sun1, c_mid1, c_sh1, c_sh1)

		# Underside roof deck so looking up from the porch never sees backface holes
		var ux0 := -half_w
		var ux1 := half_w
		var p_in_r0 := Vector3(ux0, ridge_y - 0.04, 0.0)
		var p_in_r1 := Vector3(ux1, ridge_y - 0.04, 0.0)
		var p_in_e0 := Vector3(ux0, ridge_y - slope * 4.25 - 0.04, 4.25 * side)
		var p_in_e1 := Vector3(ux1, ridge_y - slope * 4.25 - 0.04, 4.25 * side)
		var c_in := Color(0.42, 0.30, 0.14)
		if side > 0.0:
			_add_quad(st, p_in_e0, p_in_e1, p_in_r1, p_in_r0, Vector2(0, 0), Vector2(6, 0), Vector2(6, 4), Vector2(0, 4), c_in, c_in, c_in, c_in)
		else:
			_add_quad(st, p_in_e1, p_in_e0, p_in_r0, p_in_r1, Vector2(6, 0), Vector2(0, 0), Vector2(0, 4), Vector2(6, 4), c_in, c_in, c_in, c_in)

	# Braided thick straw ridge bolster cap running along X peak
	var r_segs := 32
	var r_sides := 8
	var r_rad := 0.22
	var r_cy := ridge_y + 0.14
	for ix in range(r_segs):
		var x0 := lerpf(-half_w - 0.06, half_w + 0.06, float(ix) / float(r_segs))
		var x1 := lerpf(-half_w - 0.06, half_w + 0.06, float(ix + 1) / float(r_segs))
		for k in range(r_sides):
			var a0 := float(k) / float(r_sides) * TAU
			var a1 := float(k + 1) / float(r_sides) * TAU
			var q00 := Vector3(x0, r_cy + sin(a0) * r_rad * 0.85, cos(a0) * r_rad * 1.35)
			var q10 := Vector3(x1, r_cy + sin(a0) * r_rad * 0.85, cos(a0) * r_rad * 1.35)
			var q11 := Vector3(x1, r_cy + sin(a1) * r_rad * 0.85, cos(a1) * r_rad * 1.35)
			var q01 := Vector3(x0, r_cy + sin(a1) * r_rad * 0.85, cos(a1) * r_rad * 1.35)
			# Darken slightly every 4th ring to simulate traditional coir rope lashing along the ridge!
			var lash := 0.52 if (ix % 3 == 1) else 1.0
			var rc0 := Color(0.95, 0.79, 0.36) * lash
			var rc1 := Color(0.84, 0.67, 0.29) * lash
			_add_quad(st, q00, q10, q11, q01, Vector2(float(k) * 0.4, x0 * 1.2), Vector2(float(k) * 0.4, x1 * 1.2), Vector2(float(k+1) * 0.4, x1 * 1.2), Vector2(float(k+1) * 0.4, x0 * 1.2), rc0, rc0, rc1, rc1)

	st.generate_normals()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit().surface_get_arrays(0))
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()

func _build_thatch_strands_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_w := 4.62
	var ridge_y := 4.54
	var slope := 0.492
	var rng := RandomNumberGenerator.new()
	rng.seed = 202607

	# 1. Double dense hanging eave fringes (porch front +Z and back -Z) + stepped course tier fringes
	for side_v in [1.0, -1.0]:
		var side := float(side_v)
		# Heavy eave skirt (2 staggered overlapping rows hanging 0.38m-0.64m down)
		for row in range(2):
			var z_base := (4.29 - float(row) * 0.16) * side
			var y_base := ridge_y - slope * absf(z_base) + 0.04 + float(row) * 0.04
			var segs := 28
			for i in range(segs):
				var x0 := lerpf(-half_w, half_w, float(i) / float(segs)) - 0.05
				var x1 := lerpf(-half_w, half_w, float(i + 1) / float(segs)) + 0.05
				var droop := rng.randf_range(0.40, 0.66)
				var splay := rng.randf_range(0.08, 0.24) * side
				var y_off0 := rng.randf_range(-0.04, 0.03)
				var y_off1 := rng.randf_range(-0.04, 0.03)

				var t0 := Vector3(x0, y_base + y_off0, z_base)
				var t1 := Vector3(x1, y_base + y_off1, z_base)
				var b0 := Vector3(x0 - 0.02, y_base - droop + y_off0, z_base + splay)
				var b1 := Vector3(x1 + 0.02, y_base - droop + y_off1, z_base + splay)

				var c_t := Color(0.95, 0.78, 0.35) if (i % 2 == 0) else Color(0.86, 0.69, 0.30)
				var c_b := Color(1.0, 0.87, 0.44)
				_add_quad(st, t0, t1, b1, b0, Vector2(0.0, 0.0), Vector2(1.4, 0.0), Vector2(1.4, 1.0), Vector2(0.0, 1.0), c_t, c_t, c_b, c_b)

		# Overhanging spiky straw fringes along EVERY stepped course up the roof!
		for tier in range(1, 6):
			var z_t := (4.30 - float(tier) * 0.60) * side
			var y_t := ridge_y - slope * absf(z_t) + 0.12
			var t_segs := 20
			for i in range(t_segs):
				var x0 := lerpf(-half_w, half_w, float(i) / float(t_segs)) - 0.03
				var x1 := lerpf(-half_w, half_w, float(i + 1) / float(t_segs)) + 0.03
				var h_hang := rng.randf_range(0.24, 0.38)
				var z_out := h_hang * 0.75 * side
				var t0 := Vector3(x0, y_t, z_t)
				var t1 := Vector3(x1, y_t, z_t)
				var b0 := Vector3(x0, y_t - h_hang * 0.65, z_t + z_out)
				var b1 := Vector3(x1, y_t - h_hang * 0.65, z_t + z_out)
				var ct := Color(0.92, 0.74, 0.32)
				var cb := Color(0.99, 0.85, 0.42)
				_add_quad(st, t0, t1, b1, b0, Vector2(0.0, 0.0), Vector2(1.3, 0.0), Vector2(1.3, 1.0), Vector2(0.0, 1.0), ct, ct, cb, cb)

	# 2. Hanging & wind-tousled straw skirts along Left & Right gable rakes (x = +-4.60)
	for gside_v in [-1.0, 1.0]:
		var gside := float(gside_v)
		var gx := (half_w - 0.02) * gside
		for slope_s_v in [1.0, -1.0]:
			var slope_s := float(slope_s_v)
			var rake_segs := 14
			for i in range(rake_segs):
				var z0 := lerpf(0.0, 4.30 * slope_s, float(i) / float(rake_segs))
				var z1 := lerpf(0.0, 4.30 * slope_s, float(i + 1) / float(rake_segs))
				var y0 := ridge_y - slope * absf(z0) + 0.08
				var y1 := ridge_y - slope * absf(z1) + 0.08
				var droop := rng.randf_range(0.32, 0.50)
				var splay_x := rng.randf_range(0.10, 0.22) * gside

				var t0 := Vector3(gx, y0, z0)
				var t1 := Vector3(gx, y1, z1)
				var b0 := Vector3(gx + splay_x, y0 - droop, z0)
				var b1 := Vector3(gx + splay_x, y1 - droop, z1)
				var c_r := Color(0.94, 0.78, 0.36)
				_add_quad(st, t0, t1, b1, b0, Vector2(0.0, 0.0), Vector2(1.1, 0.0), Vector2(1.1, 1.0), Vector2(0.0, 1.0), c_r, c_r, Color(1.0, 0.88, 0.48), Color(1.0, 0.88, 0.48))

	st.generate_normals()
	return st.commit()

# --- 3. Campfire Procedural Meshes ---

func _build_ember_bed_mesh(rad: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 5
	var segs := 18
	for r in range(rings):
		var t0 := float(r) / float(rings)
		var t1 := float(r + 1) / float(rings)
		var r0 := rad * t0
		var r1 := rad * t1
		var y0 := height * (1.0 - t0 * t0)
		var y1 := height * (1.0 - t1 * t1)
		for s in range(segs):
			var a0 := float(s) / float(segs) * TAU
			var a1 := float(s + 1) / float(segs) * TAU
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var c0 := Color(1, 1, 1)
			_add_quad(st, p00, p10, p11, p01, Vector2(t0, 0), Vector2(t0, 1), Vector2(t1, 1), Vector2(t1, 0), c0, c0, c0, c0)
	st.generate_normals()
	return st.commit()

func _build_gnarled_log_mesh(length: float, radius: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lsegs := 8
	var rsegs := 9
	for i in range(lsegs):
		var t0 := float(i) / float(lsegs)
		var t1 := float(i + 1) / float(lsegs)
		var y0 := lerpf(-length * 0.5, length * 0.5, t0)
		var y1 := lerpf(-length * 0.5, length * 0.5, t1)
		# Slight natural bend & charred taper near tip (t > 0.7)
		var bow0 := sin(t0 * PI) * 0.025
		var bow1 := sin(t1 * PI) * 0.025
		var rad0 := radius * (1.0 - 0.22 * maxf(0.0, t0 - 0.65) / 0.35)
		var rad1 := radius * (1.0 - 0.22 * maxf(0.0, t1 - 0.65) / 0.35)

		# Vertex color: outer butt stays natural brown wood, top end glowing charred tip!
		var glow0 := smoothstep(0.55, 1.0, t0)
		var glow1 := smoothstep(0.55, 1.0, t1)
		var c0 := Color(lerpf(0.90, 0.25, glow0), lerpf(0.84, 0.10, glow0), lerpf(0.76, 0.04, glow0))
		var c1 := Color(lerpf(0.90, 0.25, glow1), lerpf(0.84, 0.10, glow1), lerpf(0.76, 0.04, glow1))

		for k in range(rsegs):
			var a0 := float(k) / float(rsegs) * TAU
			var a1 := float(k + 1) / float(rsegs) * TAU
			var j0 := 1.0 + 0.10 * sin(a0 * 3.0 + t0 * 5.0)
			var j1 := 1.0 + 0.10 * sin(a1 * 3.0 + t0 * 5.0)
			var p00 := Vector3(cos(a0) * rad0 * j0 + bow0, y0, sin(a0) * rad0 * j0)
			var p10 := Vector3(cos(a1) * rad0 * j1 + bow0, y0, sin(a1) * rad0 * j1)
			var p11 := Vector3(cos(a1) * rad1 * j1 + bow1, y1, sin(a1) * rad1 * j1)
			var p01 := Vector3(cos(a0) * rad1 * j0 + bow1, y1, sin(a0) * rad1 * j0)
			_add_quad(st, p00, p10, p11, p01, Vector2(float(k) / float(rsegs), t0 * 2.0), Vector2(float(k + 1) / float(rsegs), t0 * 2.0), Vector2(float(k + 1) / float(rsegs), t1 * 2.0), Vector2(float(k) / float(rsegs), t1 * 2.0), c0, c0, c1, c1)

	# End caps
	for cap_v in [-1.0, 1.0]:
		var cap := float(cap_v)
		var cy := cap * length * 0.5
		var crad := radius * (0.78 if cap > 0.0 else 1.0)
		var cc := Color(0.28, 0.08, 0.02) if cap > 0.0 else Color(0.82, 0.68, 0.48)
		var center_v := Vector3(0.0, cy, 0.0)
		for k in range(rsegs):
			var a0 := float(k) / float(rsegs) * TAU
			var a1 := float(k + 1) / float(rsegs) * TAU
			var v0 := Vector3(cos(a0) * crad, cy, sin(a0) * crad)
			var v1 := Vector3(cos(a1) * crad, cy, sin(a1) * crad)
			st.set_color(cc); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(center_v)
			if cap > 0.0:
				st.set_color(cc); st.set_uv(Vector2(0.2, 0.2)); st.add_vertex(v1)
				st.set_color(cc); st.set_uv(Vector2(0.8, 0.2)); st.add_vertex(v0)
			else:
				st.set_color(cc); st.set_uv(Vector2(0.8, 0.2)); st.add_vertex(v0)
				st.set_color(cc); st.set_uv(Vector2(0.2, 0.2)); st.add_vertex(v1)

	st.generate_normals()
	return st.commit()

func _build_flame_ribbons_mesh(width: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 6
	var planes := 4
	for p in range(planes):
		var yaw := float(p) / float(planes) * PI
		var w_p := width * (1.0 if p % 2 == 0 else 0.78)
		var h_p := height * (1.0 if p % 2 == 0 else 0.85)
		var offset_x := (float(p) - 1.5) * (width * 0.09)
		var seed_c := Color(float(p) / float(planes), 0.5, 0.5)
		var b := Basis(Vector3.UP, yaw)
		for r in range(rows):
			var v0 := float(r) / float(rows)     # 0 at tip? Wait: shader wants UV.y=1 at bottom, 0 at top!
			var v1 := float(r + 1) / float(rows) # y increases with (1 - v)
			var y0 := lerpf(h_p, 0.0, v0)
			var y1 := lerpf(h_p, 0.0, v1)
			# Natural flame teardrop taper
			var t_w0 := sin(v0 * PI * 0.85) * 0.55 + 0.15 * v0
			var t_w1 := sin(v1 * PI * 0.85) * 0.55 + 0.15 * v1
			var hw0 := w_p * maxf(0.18, t_w0)
			var hw1 := w_p * maxf(0.18, t_w1)
			var p00 := b * Vector3(-hw0 + offset_x, y0, 0.0)
			var p10 := b * Vector3(hw0 + offset_x, y0, 0.0)
			var p11 := b * Vector3(hw1 + offset_x, y1, 0.0)
			var p01 := b * Vector3(-hw1 + offset_x, y1, 0.0)
			_add_quad(st, p00, p10, p11, p01, Vector2(0.0, v0), Vector2(1.0, v0), Vector2(1.0, v1), Vector2(0.0, v1), seed_c, seed_c, seed_c, seed_c)
	st.generate_normals()
	return st.commit()

func smoothstep(edge0: float, edge1: float, val: float) -> float:
	var t := clampf((val - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

# --- 4. Apply Upgrades to CentralCamp.tscn ---

func _set_mat(root: Node, path: String, mat: Material) -> void:
	var mi := root.get_node_or_null(path) as MeshInstance3D
	if mi:
		mi.material_override = mat

func _all_mesh_instances(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c as MeshInstance3D)
		out.append_array(_all_mesh_instances(c))
	return out

func _make_timber_cylinder_mesh(radius: float, height: float) -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.94
	cm.bottom_radius = radius * 1.06
	cm.height = height
	cm.radial_segments = 10
	cm.rings = 2
	return cm

func _upgrade_central_camp_scene() -> void:
	var ps := load(CAMP_PATH) as PackedScene
	var camp := ps.instantiate() as Node3D

	var m_thatch := load(MAT_DIR + "/mat_hut_thatch.tres") as Material
	var m_fringe := load(MAT_DIR + "/mat_hut_thatch_fringe.tres") as Material
	var m_mud := load(MAT_DIR + "/mat_pbr_mud_wall.tres") as Material
	var m_floor := load(MAT_DIR + "/mat_pbr_mud_floor.tres") as Material
	var m_wood := load(MAT_DIR + "/mat_pbr_wood_hewn.tres") as Material
	var m_chim_pot := load(MAT_DIR + "/mat_pbr_terracotta_chimney.tres") as Material
	var m_terra := load(MAT_DIR + "/mat_pbr_terracotta.tres") as Material
	var m_deadwood := load(MAT_DIR + "/mat_pbr_deadwood.tres") as Material
	var m_soot := load(MAT_DIR + "/mat_campfire_stone_soot.tres") as Material
	var m_ember := load(MAT_DIR + "/mat_campfire_embers.tres") as Material
	var m_flame := load(MAT_DIR + "/mat_campfire_flame.tres") as Material
	var m_burn_log := load(MAT_DIR + "/mat_campfire_log_charred.tres") as Material
	var m_smoke := load(MAT_DIR + "/mat_smoke_particle.tres") as Material
	var m_gpu_flame := load(MAT_DIR + "/mat_flame_particle.tres") as Material
	var m_spark := load(MAT_DIR + "/mat_spark_particle.tres") as Material

	# 1. Courtyard ring: deep warm earth courtyard instead of flat bright beige
	_set_mat(camp, "CampSanctuaryRing", m_floor)

	# 2. Hut Floor
	var hut := camp.get_node("Hut") as Node3D
	_set_mat(hut, "HutWalkableFloor/FloorSlab", m_floor)
	_set_mat(hut, "HutWalkableFloor/FrontPorchSlab", m_floor)
	_set_mat(hut, "HutWalkableFloor/FrontThresholdRampMesh", m_floor)

	# 3. Hut Walls & Timber Beams
	var walls := hut.get_node("HutWallsAndBeams")
	for wname in ["BackWall", "RightWall", "LeftWallBack", "LeftWallFront", "LeftWallWinLow", "LeftWallWinTop", "FrontWallLeft", "FrontWallRight", "GableWallLeft", "GableWallRight"]:
		_set_mat(walls, wname, m_mud)
	for wn in ["WindowFrameBarT", "WindowFrameBarB", "WindowBarMid", "WindowBarV1", "WindowBarV2", "WindowBarV3", "WindowBarV4"]:
		_set_mat(walls, wn, m_wood)
		var wmi := walls.get_node_or_null(wn) as MeshInstance3D
		if wmi: wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Swap boxy timber posts & beams into natural cylindrical hewn timber logs (keeping all colliders!)
	for pname in ["CornerPostFL", "CornerPostFR", "CornerPostBL", "CornerPostBR", "DoorJambL", "DoorJambR"]:
		var pmi := walls.get_node_or_null(pname) as MeshInstance3D
		if pmi:
			pmi.mesh = _make_timber_cylinder_mesh(0.12, 2.60)
			pmi.material_override = m_wood
	# Keep PorchPostL/R neatly tucked UNDER the front eave beam so timber never pokes through hanging straw!
	for ppn in ["PorchPostL", "PorchPostR"]:
		var ppmi := walls.get_node_or_null(ppn) as MeshInstance3D
		if ppmi:
			ppmi.mesh = _make_timber_cylinder_mesh(0.12, 2.12)
			ppmi.position.y = 1.28
			ppmi.position.z = 4.02
			ppmi.material_override = m_wood
	for bname in ["BackWallTopBeam", "FrontWallTopBeam"]:
		var bmi := walls.get_node_or_null(bname) as MeshInstance3D
		if bmi:
			bmi.mesh = _make_timber_cylinder_mesh(0.11, 7.50)
			bmi.rotation = Vector3(0, 0, PI * 0.5)
			bmi.material_override = m_wood
	for sbname in ["LeftWallTopBeam", "RightWallTopBeam"]:
		var sbmi := walls.get_node_or_null(sbname) as MeshInstance3D
		if sbmi:
			sbmi.mesh = _make_timber_cylinder_mesh(0.11, 6.25)
			sbmi.rotation = Vector3(PI * 0.5, 0, 0)
			sbmi.material_override = m_wood
	var lintel := walls.get_node_or_null("DoorLintel") as MeshInstance3D
	if lintel:
		lintel.mesh = _make_timber_cylinder_mesh(0.14, 2.52)
		lintel.rotation = Vector3(0, 0, PI * 0.5)
		lintel.material_override = m_wood

	# Clear previous HutExtras if re-running cleanly
	var old_extras := walls.get_node_or_null("HutArtDetails")
	if old_extras:
		old_extras.queue_free()
		await process_frame
	var extras := Node3D.new()
	extras.name = "HutArtDetails"
	walls.add_child(extras)
	extras.owner = camp

	# Red-ochre (geru) base plinth dado bands around exterior hut walls (classic Indian mud-hut base coat)
	var plinth_specs := [
		{"pos": Vector3(0.0, 0.44, -3.21), "sz": Vector3(7.64, 0.42, 0.04)},
		{"pos": Vector3(3.81, 0.44, 0.0), "sz": Vector3(0.04, 0.42, 6.44)},
		{"pos": Vector3(-3.81, 0.44, -2.2), "sz": Vector3(0.04, 0.42, 2.02)},
		{"pos": Vector3(-3.81, 0.44, 1.8), "sz": Vector3(0.04, 0.42, 2.82)},
		{"pos": Vector3(-3.81, 0.44, -0.4), "sz": Vector3(0.04, 0.42, 1.62)},
		{"pos": Vector3(-2.43, 0.44, 3.21), "sz": Vector3(2.76, 0.42, 0.04)},
		{"pos": Vector3(2.43, 0.44, 3.21), "sz": Vector3(2.76, 0.42, 0.04)},
	]
	for pi in range(plinth_specs.size()):
		var pspec: Dictionary = plinth_specs[pi]
		var pm := BoxMesh.new(); pm.size = pspec["sz"]
		var pmi := MeshInstance3D.new()
		pmi.name = "MudDado_%d" % pi
		pmi.mesh = pm
		pmi.position = pspec["pos"]
		pmi.material_override = m_floor
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		extras.add_child(pmi)
		pmi.owner = camp

	# Open twin carved wooden door shutters swung OUTWARD 128 deg (preserves full 2.12m door passage & AccessPlaque view!)
	for dside_v in [-1.0, 1.0]:
		var dside := float(dside_v)
		var hinge := Node3D.new()
		hinge.name = "DoorShutter_%s" % ("L" if dside < 0.0 else "R")
		hinge.position = Vector3(1.06 * dside, 1.46, 3.16)
		hinge.rotation = Vector3(0.0, dside * 2.28, 0.0) # swung outward flat against exterior front wall!
		extras.add_child(hinge)
		hinge.owner = camp
		var slab := BoxMesh.new(); slab.size = Vector3(0.92, 2.24, 0.07)
		var smi := MeshInstance3D.new()
		smi.name = "LeafMesh"
		smi.mesh = slab
		smi.position = Vector3(-0.46 * dside, 0.0, 0.0)
		smi.material_override = m_wood
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hinge.add_child(smi)
		smi.owner = camp
		# Crossbrace planks on door shutter
		for by in [-0.72, 0.0, 0.72]:
			var bmesh := BoxMesh.new(); bmesh.size = Vector3(0.88, 0.11, 0.10)
			var bmi2 := MeshInstance3D.new()
			bmi2.name = "Brace_%d" % int((by + 1.0) * 10)
			bmi2.mesh = bmesh
			bmi2.position = Vector3(-0.46 * dside, by, 0.0)
			bmi2.material_override = m_deadwood
			bmi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hinge.add_child(bmi2)
			bmi2.owner = camp

	# Porch beam cross-tie & angled timber knee-braces cleanly recessed behind the overhanging thatch eave
	var porch_beam_m := _make_timber_cylinder_mesh(0.105, 7.36)
	var porch_beam := MeshInstance3D.new()
	porch_beam.name = "PorchHeaderBeam"
	porch_beam.mesh = porch_beam_m
	porch_beam.position = Vector3(0.0, 2.30, 4.02)
	porch_beam.rotation = Vector3(0.0, 0.0, PI * 0.5)
	porch_beam.material_override = m_wood
	porch_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extras.add_child(porch_beam)
	porch_beam.owner = camp

	for kx in [-3.45, 3.45]:
		var brace := MeshInstance3D.new()
		brace.name = "PorchBrace_%s" % ("L" if kx < 0.0 else "R")
		brace.mesh = _make_timber_cylinder_mesh(0.06, 0.68)
		brace.position = Vector3(kx + (0.22 if kx < 0.0 else -0.22), 2.08, 4.02)
		brace.rotation = Vector3(0.0, 0.0, -0.78 if kx < 0.0 else 0.78)
		brace.material_override = m_wood
		brace.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		extras.add_child(brace)
		brace.owner = camp

	# Hanging warm lantern geometry under front porch header
	var lantern_body := MeshInstance3D.new()
	lantern_body.name = "PorchLanternMesh"
	var cyl_l := CylinderMesh.new(); cyl_l.top_radius = 0.09; cyl_l.bottom_radius = 0.11; cyl_l.height = 0.24; cyl_l.radial_segments = 8
	lantern_body.mesh = cyl_l
	lantern_body.position = Vector3(0.0, 2.34, 3.55)
	var m_lantern := StandardMaterial3D.new()
	m_lantern.albedo_color = Color(1.0, 0.78, 0.36)
	m_lantern.emission_enabled = true
	m_lantern.emission = Color(1.0, 0.65, 0.22)
	m_lantern.emission_energy_multiplier = 2.2
	lantern_body.material_override = m_lantern
	lantern_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extras.add_child(lantern_body)
	lantern_body.owner = camp

	# 4. Hut Roof: Replace flat prism with multi-tiered golden straw thatch + hanging dry grass fringes + terracotta chimney
	var roof := hut.get_node("HutRoof")
	var thatch_mi := roof.get_node("ThatchRoofMesh") as MeshInstance3D
	thatch_mi.mesh = load(MESH_OUT + "/hut_roof_thatch_mesh.res") as Mesh
	thatch_mi.material_override = m_thatch
	thatch_mi.set_surface_override_material(0, m_thatch)

	_set_mat(roof, "BambooRaftersMesh", m_wood)

	var old_strands := roof.get_node_or_null("ThatchStrandsMesh")
	if old_strands:
		old_strands.queue_free()
		await process_frame
	var strands_mi := MeshInstance3D.new()
	strands_mi.name = "ThatchStrandsMesh"
	strands_mi.mesh = load(MESH_OUT + "/hut_roof_thatch_strands.res") as Mesh
	strands_mi.material_override = m_fringe
	strands_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roof.add_child(strands_mi)
	strands_mi.owner = camp

	# Upgrade Chimney (-2.65, y, 1.35) to flared mud collar + terracotta pot + clay rain hood
	var old_chim := roof.get_node_or_null("Chimney")
	if old_chim:
		old_chim.queue_free()
		await process_frame
	var chim := Node3D.new()
	chim.name = "Chimney"
	chim.position = Vector3(-2.65, 3.92, 1.35)
	roof.add_child(chim)
	chim.owner = camp

	var collar_m := CylinderMesh.new(); collar_m.top_radius = 0.27; collar_m.bottom_radius = 0.44; collar_m.height = 0.46; collar_m.radial_segments = 10
	var collar_mi := MeshInstance3D.new(); collar_mi.name = "MudCollar"; collar_mi.mesh = collar_m; collar_mi.position = Vector3(0, 0.14, 0); collar_mi.material_override = m_mud
	chim.add_child(collar_mi); collar_mi.owner = camp

	var pipe_m := CylinderMesh.new(); pipe_m.top_radius = 0.21; pipe_m.bottom_radius = 0.24; pipe_m.height = 0.56; pipe_m.radial_segments = 10
	var pipe_mi := MeshInstance3D.new(); pipe_mi.name = "TerracottaPipe"; pipe_mi.mesh = pipe_m; pipe_mi.position = Vector3(0, 0.58, 0); pipe_mi.material_override = m_chim_pot
	chim.add_child(pipe_mi); pipe_mi.owner = camp

	var cap_m := CylinderMesh.new(); cap_m.top_radius = 0.05; cap_m.bottom_radius = 0.36; cap_m.height = 0.20; cap_m.radial_segments = 10
	var cap_mi := MeshInstance3D.new(); cap_mi.name = "RainHoodCap"; cap_mi.mesh = cap_m; cap_mi.position = Vector3(0, 1.04, 0); cap_mi.material_override = m_chim_pot
	chim.add_child(cap_mi); cap_mi.owner = camp

	for a_idx in range(4):
		var ang := float(a_idx) * PI * 0.5 + 0.4
		var peg_m := CylinderMesh.new(); peg_m.top_radius = 0.025; peg_m.bottom_radius = 0.028; peg_m.height = 0.18; peg_m.radial_segments = 6
		var peg_mi := MeshInstance3D.new(); peg_mi.name = "CapPeg_%d" % a_idx; peg_mi.mesh = peg_m
		peg_mi.position = Vector3(cos(ang) * 0.17, 0.90, sin(ang) * 0.17)
		peg_mi.material_override = m_chim_pot
		chim.add_child(peg_mi); peg_mi.owner = camp

	# 5. Part 4: Replace static sphere-mesh ChimneySmoke with realistic drifting GPUParticles3D
	var old_smoke := roof.get_node_or_null("ChimneySmoke")
	if old_smoke:
		old_smoke.queue_free()
		await process_frame
	var old_gpu_smoke := roof.get_node_or_null("HutChimneySmoke")
	if old_gpu_smoke:
		old_gpu_smoke.queue_free()
		await process_frame

	var smoke_p := GPUParticles3D.new()
	smoke_p.name = "HutChimneySmoke"
	smoke_p.position = Vector3(-2.65, 4.78, 1.35)
	smoke_p.amount = 38
	smoke_p.lifetime = 5.6
	smoke_p.preprocess = 6.0
	smoke_p.randomness = 0.40
	smoke_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke_p.visibility_range_end = 135.0

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pmat.emission_sphere_radius = 0.11
	pmat.direction = Vector3(0.26, 1.0, -0.16)
	pmat.spread = 9.5
	pmat.initial_velocity_min = 0.44
	pmat.initial_velocity_max = 0.66
	pmat.gravity = Vector3(0.28, 0.14, -0.16)
	pmat.damping_min = 0.10
	pmat.damping_max = 0.20
	pmat.turbulence_enabled = true
	pmat.turbulence_noise_strength = 0.40
	pmat.turbulence_noise_scale = 1.7
	pmat.turbulence_noise_speed = Vector3(0.16, 0.30, 0.12)
	pmat.turbulence_influence_min = 0.35
	pmat.turbulence_influence_max = 0.72
	pmat.angle_min = -180.0
	pmat.angle_max = 180.0
	pmat.angular_velocity_min = -14.0
	pmat.angular_velocity_max = 14.0
	pmat.scale_min = 0.55
	pmat.scale_max = 0.76

	var sc_curve := Curve.new()
	sc_curve.add_point(Vector2(0.0, 0.55))
	sc_curve.add_point(Vector2(0.28, 1.18))
	sc_curve.add_point(Vector2(0.68, 2.05))
	sc_curve.add_point(Vector2(1.0, 2.65))
	var sc_tex := CurveTexture.new(); sc_tex.curve = sc_curve
	pmat.scale_curve = sc_tex

	var smoke_grad := Gradient.new()
	smoke_grad.set_color(0, Color(0.84, 0.80, 0.76, 0.0))
	smoke_grad.add_point(0.09, Color(0.82, 0.78, 0.75, 0.40))
	smoke_grad.add_point(0.45, Color(0.72, 0.76, 0.82, 0.28))
	smoke_grad.add_point(0.80, Color(0.64, 0.70, 0.78, 0.14))
	smoke_grad.set_color(smoke_grad.get_point_count() - 1, Color(0.58, 0.64, 0.72, 0.0))
	var grad_tex := GradientTexture1D.new(); grad_tex.gradient = smoke_grad
	pmat.color_ramp = grad_tex

	smoke_p.process_material = pmat
	var sq := QuadMesh.new(); sq.size = Vector2(1.05, 0.88); sq.material = m_smoke
	smoke_p.draw_pass_1 = sq
	smoke_p.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(12, 10, 12))
	roof.add_child(smoke_p)
	smoke_p.owner = camp

	# 6. Hut Interior Props: Apply authentic earthen/straw/terracotta/wood PBR materials + live Chulha embers & small cooking flame
	# Disable directional shadow casting on interior hut furniture & small porch props (under roof anyway!) to cut shadow draw calls in half
	var props := hut.get_node("HutInteriorProps")
	for desc in _all_mesh_instances(props):
		desc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pprops := hut.get_node_or_null("PorchProps")
	if pprops:
		for desc in _all_mesh_instances(pprops):
			desc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for bed_n in ["BedPlatformL", "BedPlatformR"]:
		_set_mat(props, bed_n + "/Base", m_wood)
		_set_mat(props, bed_n + "/StrawMat", m_thatch)
	for fmn in ["FloorMat_01", "FloorMat_02", "FloorMat_03"]:
		_set_mat(props, fmn, m_thatch)
	_set_mat(props, "CookingHearth/ChulhaMesh", m_mud)
	var h_ember := props.get_node_or_null("CookingHearth/Embers") as MeshInstance3D
	if h_ember:
		h_ember.mesh = load(MESH_OUT + "/hearth_ember_bed.res") as Mesh
		h_ember.material_override = m_ember
		h_ember.position = Vector3(0.0, 0.17, 0.05)
	var old_hf := props.get_node_or_null("CookingHearth/HearthFlame")
	if old_hf: old_hf.queue_free(); await process_frame
	var h_flame := MeshInstance3D.new()
	h_flame.name = "HearthFlame"
	h_flame.mesh = load(MESH_OUT + "/hearth_flame_ribbons.res") as Mesh
	h_flame.position = Vector3(0.0, 0.19, 0.05)
	h_flame.material_override = m_flame
	h_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	props.get_node("CookingHearth").add_child(h_flame)
	h_flame.owner = camp

	var hlight := props.get_node_or_null("CookingHearth/HearthLight") as OmniLight3D
	if hlight:
		hlight.light_color = Color(1.0, 0.56, 0.20)
		hlight.light_energy = 1.25
		hlight.omni_range = 6.2

	for ln in range(1, 7):
		_set_mat(props, "StackedFirewood/Log%d" % ln, m_deadwood)
	for pn in ["ClayPotHearth1", "ClayPotHearth2", "ClayPotHearth3", "ClayBowl1", "ClayBowl2", "ClayPlate1", "MudShelfCabinet/ShelfPotTopA", "MudShelfCabinet/ShelfPotTopB", "MudShelfCabinet/ShelfJarBottom", "DiyaWallNiche/DiyaLamp"]:
		_set_mat(props, pn, m_terra)
	_set_mat(props, "MudShelfCabinet/CabinetMesh", m_mud)
	_set_mat(props, "RollingBoard", m_wood)
	_set_mat(props, "UtensilRack", m_wood)
	_set_mat(props, "HangingBasket1", m_thatch)
	_set_mat(props, "HangingBasket2", m_thatch)
	_set_mat(props, "ClothHangingRail/BambooBar", m_wood)
	_set_mat(props, "StorageChest/ChestMesh", m_wood)
	_set_mat(props, "DiyaWallNiche/NicheFrame", m_mud)

	var dlight := props.get_node_or_null("DiyaWallNiche/DiyaLight") as OmniLight3D
	if dlight:
		dlight.light_energy = 1.35
		dlight.omni_range = 7.8

	if pprops:
		_set_mat(pprops, "RestingMat", m_thatch)
		_set_mat(pprops, "WaterPotA", m_terra)
		_set_mat(pprops, "SupplyCrate", m_wood)
		var plight := pprops.get_node_or_null("PorchLanternLight") as OmniLight3D
		if plight:
			plight.light_color = Color(1.0, 0.74, 0.42)
			plight.light_energy = 1.15
			plight.omni_range = 6.5

	# 7. Part 5: Upgrade Outdoor CampfireSite (logs, stone ring, embers, shader flames, GPU sparks + wisps + smoke, flickering light!)
	var fire := camp.get_node("CampfireSite") as Node3D

	# Upgrade LogBenchSouth & LogBenchEast visuals to textured gnarled bench logs (preserving exact StaticBody3D & CollisionShape3D!)
	var bench_mesh := _make_timber_cylinder_mesh(0.24, 2.08)
	for lb_name in ["LogBenchSouth", "LogBenchEast"]:
		var lbmi := fire.get_node_or_null(lb_name + "/MeshInstance3D") as MeshInstance3D
		if lbmi:
			lbmi.mesh = bench_mesh
			lbmi.material_override = m_deadwood

	# Remove old orange cone & stone boxes & old cylinders & any old custom children
	for old_c in fire.get_children():
		if old_c.name == "FireFlameMain" or old_c.name.begins_with("FireLog") or old_c.name.begins_with("Stone0") or old_c.name in ["EmberBed", "CampfireStoneRing", "CampfireFlamesMesh", "CampfireFlamesGPU", "CampfireSparksGPU", "CampfireSmokeGPU", "EmberFillLight"]:
			old_c.queue_free()
	await process_frame

	# 7a. Organic ring of 10 mossy/soot river rocks around r = 0.70..0.78m
	var stone_ring := Node3D.new()
	stone_ring.name = "CampfireStoneRing"
	fire.add_child(stone_ring)
	stone_ring.owner = camp
	var rock_meshes := [
		load(MESH_OUT + "/rock_08.res") as Mesh,
		load(MESH_OUT + "/rock_09.res") as Mesh,
		load(MESH_OUT + "/rock_12.res") as Mesh,
	]
	var f_rng := RandomNumberGenerator.new(); f_rng.seed = 8051
	for s_idx in range(10):
		var ang := float(s_idx) / 10.0 * TAU + f_rng.randf_range(-0.14, 0.14)
		var rr := f_rng.randf_range(0.68, 0.77)
		var smi := MeshInstance3D.new()
		smi.name = "RingStone_%02d" % s_idx
		smi.mesh = rock_meshes[s_idx % rock_meshes.size()]
		smi.material_override = m_soot
		var sc_xz := f_rng.randf_range(0.24, 0.34)
		var sc_y := f_rng.randf_range(0.18, 0.26)
		smi.transform = Transform3D(Basis(Vector3.UP, f_rng.randf_range(0.0, TAU)).scaled(Vector3(sc_xz, sc_y, sc_xz)), Vector3(cos(ang) * rr, -0.02, sin(ang) * rr))
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stone_ring.add_child(smi)
		smi.owner = camp

	# Also add Subtle Glow Disc on ground under Campfire & slightly larger ember bed + dimmer GPU flame overlay so flame tongues don't blow out white
	var embers_m := _build_ember_bed_mesh(0.64, 0.08)
	ResourceSaver.save(embers_m, MESH_OUT + "/campfire_ember_bed.res")
	var ember_mi := MeshInstance3D.new()
	ember_mi.name = "EmberBed"
	ember_mi.mesh = load(MESH_OUT + "/campfire_ember_bed.res") as Mesh
	ember_mi.material_override = m_ember
	ember_mi.position = Vector3(0.0, 0.02, 0.0)
	ember_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.add_child(ember_mi)
	ember_mi.owner = camp

	# 7c. Five individually visible burning & charred firewood logs stacked naturally over the ember core
	var campfire_log_m := load(MESH_OUT + "/campfire_log.res") as Mesh
	var log_layouts := [
		{"pos": Vector3(-0.16, 0.16, 0.12), "rot": Vector3(0.95, 0.55, 0.35), "sc": Vector3(1.05, 0.98, 1.05)},
		{"pos": Vector3(0.18, 0.16, 0.14), "rot": Vector3(0.92, -0.78, -0.32), "sc": Vector3(1.00, 1.02, 1.00)},
		{"pos": Vector3(0.14, 0.17, -0.18), "rot": Vector3(0.98, 2.35, 0.25), "sc": Vector3(0.95, 0.95, 0.95)},
		{"pos": Vector3(-0.18, 0.17, -0.16), "rot": Vector3(0.92, -2.42, -0.28), "sc": Vector3(1.08, 1.00, 1.08)},
		{"pos": Vector3(0.02, 0.11, 0.02), "rot": Vector3(1.48, 0.92, 0.05), "sc": Vector3(0.88, 1.05, 0.88)},
	]
	for li in range(log_layouts.size()):
		var ll: Dictionary = log_layouts[li]
		var lmi := MeshInstance3D.new()
		lmi.name = "FireLog%02d" % (li + 1)
		lmi.mesh = campfire_log_m
		lmi.material_override = m_burn_log
		lmi.position = ll["pos"]
		lmi.rotation = ll["rot"]
		lmi.scale = ll["sc"]
		lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fire.add_child(lmi)
		lmi.owner = camp

	# 7d. Animated volumetric flame ribbon shader core
	var flame_mesh_mi := MeshInstance3D.new()
	flame_mesh_mi.name = "CampfireFlamesMesh"
	flame_mesh_mi.mesh = load(MESH_OUT + "/campfire_flame_ribbons.res") as Mesh
	flame_mesh_mi.material_override = m_flame
	flame_mesh_mi.position = Vector3(0.0, 0.06, 0.0)
	flame_mesh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.add_child(flame_mesh_mi)
	flame_mesh_mi.owner = camp

	# 7e. Secondary GPU Flame Wisps (organic dancing tongues)
	var flames_gpu := GPUParticles3D.new()
	flames_gpu.name = "CampfireFlamesGPU"
	flames_gpu.position = Vector3(0.0, 0.18, 0.0)
	flames_gpu.amount = 16
	flames_gpu.lifetime = 0.78
	flames_gpu.preprocess = 1.5
	flames_gpu.randomness = 0.5
	flames_gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flames_gpu.visibility_range_end = 85.0
	var f_pm := ParticleProcessMaterial.new()
	f_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	f_pm.emission_sphere_radius = 0.16
	f_pm.direction = Vector3(0.0, 1.0, 0.0)
	f_pm.spread = 16.0
	f_pm.initial_velocity_min = 0.65
	f_pm.initial_velocity_max = 1.10
	f_pm.gravity = Vector3(0.06, 0.55, -0.04)
	f_pm.turbulence_enabled = true
	f_pm.turbulence_noise_strength = 0.45
	f_pm.turbulence_noise_scale = 3.5
	f_pm.scale_min = 0.32
	f_pm.scale_max = 0.52
	var f_sc := Curve.new()
	f_sc.add_point(Vector2(0.0, 0.65))
	f_sc.add_point(Vector2(0.35, 1.15))
	f_sc.add_point(Vector2(1.0, 0.15))
	var f_sct := CurveTexture.new(); f_sct.curve = f_sc
	f_pm.scale_curve = f_sct
	var f_grad := Gradient.new()
	f_grad.set_color(0, Color(1.0, 0.72, 0.16, 0.0))
	f_grad.add_point(0.18, Color(0.98, 0.34, 0.04, 0.52))
	f_grad.add_point(0.65, Color(0.86, 0.12, 0.02, 0.34))
	f_grad.set_color(f_grad.get_point_count() - 1, Color(0.55, 0.04, 0.01, 0.0))
	var f_gt := GradientTexture1D.new(); f_gt.gradient = f_grad
	f_pm.color_ramp = f_gt
	flames_gpu.process_material = f_pm
	var f_q := QuadMesh.new(); f_q.size = Vector2(0.45, 0.62); f_q.material = m_gpu_flame
	flames_gpu.draw_pass_1 = f_q
	fire.add_child(flames_gpu)
	flames_gpu.owner = camp

	# 7f. Glowing Embers & Sparks rising slowly
	var sparks_gpu := GPUParticles3D.new()
	sparks_gpu.name = "CampfireSparksGPU"
	sparks_gpu.position = Vector3(0.0, 0.20, 0.0)
	sparks_gpu.amount = 18
	sparks_gpu.lifetime = 1.9
	sparks_gpu.preprocess = 2.0
	sparks_gpu.randomness = 0.65
	sparks_gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks_gpu.visibility_range_end = 70.0
	var sp_pm := ParticleProcessMaterial.new()
	sp_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	sp_pm.emission_sphere_radius = 0.22
	sp_pm.direction = Vector3(0.08, 1.0, -0.05)
	sp_pm.spread = 28.0
	sp_pm.initial_velocity_min = 0.70
	sp_pm.initial_velocity_max = 1.55
	sp_pm.gravity = Vector3(0.14, 0.20, -0.08)
	sp_pm.turbulence_enabled = true
	sp_pm.turbulence_noise_strength = 0.85
	sp_pm.turbulence_noise_scale = 3.2
	sp_pm.scale_min = 0.04
	sp_pm.scale_max = 0.085
	var sp_grad := Gradient.new()
	sp_grad.set_color(0, Color(1.0, 0.85, 0.35, 1.0))
	sp_grad.add_point(0.55, Color(1.0, 0.38, 0.06, 0.90))
	sp_grad.set_color(sp_grad.get_point_count() - 1, Color(0.55, 0.10, 0.02, 0.0))
	var sp_gt := GradientTexture1D.new(); sp_gt.gradient = sp_grad
	sp_pm.color_ramp = sp_gt
	sparks_gpu.process_material = sp_pm
	var sp_q := QuadMesh.new(); sp_q.size = Vector2(0.5, 0.5); sp_q.material = m_spark
	sparks_gpu.draw_pass_1 = sp_q
	fire.add_child(sparks_gpu)
	sparks_gpu.owner = camp

	# 7g. Subtle wisps of campfire smoke
	var fsmoke_gpu := GPUParticles3D.new()
	fsmoke_gpu.name = "CampfireSmokeGPU"
	fsmoke_gpu.position = Vector3(0.0, 0.72, 0.0)
	fsmoke_gpu.amount = 16
	fsmoke_gpu.lifetime = 3.2
	fsmoke_gpu.preprocess = 3.5
	fsmoke_gpu.randomness = 0.45
	fsmoke_gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fsmoke_gpu.visibility_range_end = 90.0
	var fs_pm := ParticleProcessMaterial.new()
	fs_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fs_pm.emission_sphere_radius = 0.14
	fs_pm.direction = Vector3(0.20, 1.0, -0.14)
	fs_pm.spread = 18.0
	fs_pm.initial_velocity_min = 0.52
	fs_pm.initial_velocity_max = 0.86
	fs_pm.gravity = Vector3(0.16, 0.14, -0.10)
	fs_pm.turbulence_enabled = true
	fs_pm.turbulence_noise_strength = 0.38
	fs_pm.turbulence_noise_scale = 2.6
	fs_pm.angle_min = -180.0
	fs_pm.angle_max = 180.0
	fs_pm.scale_min = 0.35
	fs_pm.scale_max = 0.55
	var fs_sc := Curve.new()
	fs_sc.add_point(Vector2(0.0, 0.5))
	fs_sc.add_point(Vector2(0.4, 1.25))
	fs_sc.add_point(Vector2(1.0, 2.35))
	var fs_sct := CurveTexture.new(); fs_sct.curve = fs_sc
	fs_pm.scale_curve = fs_sct
	var fs_grad := Gradient.new()
	fs_grad.set_color(0, Color(0.75, 0.65, 0.58, 0.0))
	fs_grad.add_point(0.16, Color(0.68, 0.66, 0.68, 0.24))
	fs_grad.set_color(fs_grad.get_point_count() - 1, Color(0.55, 0.58, 0.65, 0.0))
	var fs_gt := GradientTexture1D.new(); fs_gt.gradient = fs_grad
	fs_pm.color_ramp = fs_gt
	fsmoke_gpu.process_material = fs_pm
	var fs_q := QuadMesh.new(); fs_q.size = Vector2(0.85, 0.85); fs_q.material = m_smoke
	fsmoke_gpu.draw_pass_1 = fs_q
	fsmoke_gpu.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(7, 6, 7))
	fire.add_child(fsmoke_gpu)
	fsmoke_gpu.owner = camp

	# 7h. Balanced Warm Flickering Campfire Lighting + Close Ember Fill Light
	var fill_l := OmniLight3D.new()
	fill_l.name = "EmberFillLight"
	fill_l.position = Vector3(0.0, 0.22, 0.0)
	fill_l.light_color = Color(1.0, 0.34, 0.08)
	fill_l.light_energy = 0.78
	fill_l.omni_range = 3.4
	fill_l.omni_attenuation = 1.6
	fill_l.shadow_enabled = false
	fire.add_child(fill_l)
	fill_l.owner = camp

	var main_l := fire.get_node_or_null("CampfireLight") as OmniLight3D
	if main_l:
		main_l.position = Vector3(0.0, 0.92, 0.0)
		main_l.light_color = Color(1.0, 0.56, 0.22)
		main_l.light_energy = 1.90
		main_l.omni_range = 15.0
		main_l.omni_attenuation = 1.35
		main_l.shadow_enabled = false
		main_l.set_script(load("res://maps/real_world/scripts/campfire_flicker.gd"))
		main_l.set("base_energy", 1.90)
		main_l.set("flicker_amplitude", 0.28)
		main_l.set("flicker_speed", 1.15)
		main_l.set("ember_fill_path", NodePath("../EmberFillLight"))

	var out_ps := PackedScene.new()
	out_ps.pack(camp)
	ResourceSaver.save(out_ps, CAMP_PATH)
	camp.free()
