@tool
extends SceneTree

const MAT_DIR := "res://maps/real_world/materials"
const MESH_OUT := "res://maps/real_world/meshes/imported"
const TEMPLE_PATH := "res://maps/real_world/scenes/landmarks/NortheastTemple.tscn"
const TORCH_PATH := "res://maps/real_world/assets/props/TorchPedestal.tscn"
const NIGHT_ENV_PATH := "res://maps/real_world/resources/night_environment.tres"
const WORLD_PATH := "res://maps/real_world/RealWorld.tscn"

func _initialize() -> void:
	_upgrade_torch_pedestal()
	_upgrade_northeast_temple()
	_upgrade_night_environment()
	_upgrade_real_world_lighting()
	print("Temple PBR materials and Nighttime Atmosphere applied successfully.")
	quit(0)

func _upgrade_torch_pedestal() -> void:
	var ps := load(TORCH_PATH) as PackedScene
	var tp := ps.instantiate() as Node3D
	var m_aged := load(MAT_DIR + "/mat_temple_stone_aged.tres") as Material
	var m_dark := load(MAT_DIR + "/mat_temple_stone_dark.tres") as Material
	var m_flame := load(MAT_DIR + "/mat_campfire_flame.tres") as Material
	var hearth_flame_m := load(MESH_OUT + "/hearth_flame_ribbons.res") as Mesh

	for c in tp.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if c.name == "StonePost" or "Post" in c.name:
				mi.material_override = m_aged
				mi.set_surface_override_material(0, m_aged)
			elif c.name == "BrazierBowl" or "Bowl" in c.name:
				mi.material_override = m_dark
				mi.set_surface_override_material(0, m_dark)
			elif "Flame" in c.name:
				if hearth_flame_m:
					mi.mesh = hearth_flame_m
					mi.scale = Vector3(1.15, 1.35, 1.15)
				mi.material_override = m_flame
				mi.set_surface_override_material(0, m_flame)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif c is OmniLight3D:
			var l := c as OmniLight3D
			l.light_color = Color(1.0, 0.62, 0.24)
			l.light_energy = 1.65
			l.omni_range = 10.5
			l.omni_attenuation = 1.35
			l.shadow_enabled = false
			if l.get_script():
				l.set("base_energy", 1.65)
				l.set("flicker_amplitude", 0.22)

	var out := PackedScene.new(); out.pack(tp)
	ResourceSaver.save(out, TORCH_PATH)
	tp.free()

func _upgrade_northeast_temple() -> void:
	var ps := load(TEMPLE_PATH) as PackedScene
	var t := ps.instantiate() as Node3D

	var m_vcol := load(MAT_DIR + "/mat_temple_stone_vcol.tres") as Material
	var m_aged := load(MAT_DIR + "/mat_temple_stone_aged.tres") as Material
	var m_dark := load(MAT_DIR + "/mat_temple_stone_dark.tres") as Material
	var m_flame := load(MAT_DIR + "/mat_campfire_flame.tres") as Material

	var tc := t.get_node("TempleComplex")
	for p in [
		"TempleWalkableSurface/PlazaTilesMesh",
		"TempleStructure/CliffMassifMesh",
		"TempleStructure/RetainingBouldersMesh",
		"TempleStructure/SanctumPortalMesh",
		"TempleStructure/PillarFL",
		"TempleStructure/PillarFR",
		"TempleStructure/PillarBL",
		"TempleStructure/PillarBR",
		"TempleStructure/GuardianStatue",
	]:
		var mi := tc.get_node_or_null(p) as MeshInstance3D
		if mi:
			mi.material_override = m_vcol
			mi.set_surface_override_material(0, m_vcol)

	for p in [
		"TempleStructure/SanctumChamberWallL",
		"TempleStructure/SanctumChamberWallR",
		"TempleStructure/SanctumChamberBack",
		"TempleStructure/SanctumChamberCeil",
		"TempleStructure/SanctumAltarBase",
	]:
		var mi := tc.get_node_or_null(p) as MeshInstance3D
		if mi:
			mi.material_override = m_aged
			mi.set_surface_override_material(0, m_aged)

	var steps := tc.get_node_or_null("FrontStairSteps")
	if steps:
		for s in steps.get_children():
			if s is MeshInstance3D:
				(s as MeshInstance3D).material_override = m_aged
				(s as MeshInstance3D).set_surface_override_material(0, m_aged)

	for dp in ["TempleWalkableSurface/PlazaCoreMesh", "TempleStructure/SanctumAltarBowl"]:
		var mi := tc.get_node_or_null(dp) as MeshInstance3D
		if mi:
			mi.material_override = m_dark
			mi.set_surface_override_material(0, m_dark)

	# Upgrade SanctumAltarFlame with animated orange-gold flame shader + soft altar OmniLight3D
	var af := tc.get_node_or_null("TempleStructure/SanctumAltarFlame") as MeshInstance3D
	if af:
		var hf_m := load(MESH_OUT + "/hearth_flame_ribbons.res") as Mesh
		if hf_m:
			af.mesh = hf_m
			af.scale = Vector3(1.15, 1.35, 1.15)
		af.material_override = m_flame
		af.set_surface_override_material(0, m_flame)
		af.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var ts := tc.get_node("TempleStructure")
		var old_al := ts.get_node_or_null("SanctumAltarLight")
		if old_al == null:
			var al := OmniLight3D.new()
			al.name = "SanctumAltarLight"
			al.position = af.position + Vector3(0.0, 0.35, 0.25)
			al.light_color = Color(1.0, 0.60, 0.22)
			al.light_energy = 1.45
			al.omni_range = 7.5
			al.omni_attenuation = 1.4
			al.shadow_enabled = false
			ts.add_child(al)
			al.owner = t

	var out := PackedScene.new(); out.pack(t)
	ResourceSaver.save(out, TEMPLE_PATH)
	t.free()

func _upgrade_night_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var skymat := ProceduralSkyMaterial.new()
	skymat.sky_top_color = Color(0.022, 0.042, 0.105)
	skymat.sky_horizon_color = Color(0.072, 0.118, 0.220)
	skymat.sky_curve = 0.22
	skymat.ground_bottom_color = Color(0.015, 0.022, 0.045)
	skymat.ground_horizon_color = Color(0.055, 0.085, 0.155)
	skymat.ground_curve = 0.18
	skymat.sun_angle_max = 20.0
	skymat.sun_curve = 0.09
	sky.sky_material = skymat
	sky.radiance_size = Sky.RADIANCE_SIZE_128

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.21, 0.32, 0.54)
	env.ambient_light_energy = 0.82
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.tonemap_white = 1.30

	# Disable fullscreen HDR mip bloom pass for crisp >=40 FPS on integrated AMD Radeon graphics
	env.glow_enabled = false

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.085, 0.138, 0.255)
	env.fog_light_energy = 0.70
	env.fog_density = 0.0050
	env.fog_sky_affect = 0.36
	env.fog_aerial_perspective = 0.35

	ResourceSaver.save(env, NIGHT_ENV_PATH)

func _upgrade_real_world_lighting() -> void:
	# Soften river water specular hotspot so moonlit river shimmers gently instead of blasting white
	var wmat := load("res://maps/real_world/materials/mat_river_water.tres") as StandardMaterial3D
	if wmat:
		wmat.albedo_color = Color(0.18, 0.48, 0.60, 1.0)
		wmat.roughness = 0.40
		wmat.metallic = 0.02
		ResourceSaver.save(wmat, "res://maps/real_world/materials/mat_river_water.tres")

	var ps := load(WORLD_PATH) as PackedScene
	var rw := ps.instantiate() as Node3D

	var la := rw.get_node("LightingAndAtmosphere")
	var sun := la.get_node("Sunlight") as DirectionalLight3D
	sun.light_color = Color(0.60, 0.74, 0.98)
	sun.light_energy = 0.70
	sun.rotation_degrees = Vector3(-44.0, 148.0, 0.0)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.045
	sun.shadow_opacity = 0.78
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 105.0

	var we := la.get_node("DaylightEnvironment") as WorldEnvironment
	we.environment = load(NIGHT_ENV_PATH) as Environment

	# Add subtle warm pathway lantern accents in Arena4 & Arena5 edges? Wait: preserve exact scene anchors/node count cleanly!
	# Ensure CombatArea01 Waterfall has a gentle cool-warm moonlit pool visibility if needed -> already well lit by 0.64 moon + 0.74 ambient!

	var out := PackedScene.new(); out.pack(rw)
	ResourceSaver.save(out, WORLD_PATH)
	rw.free()
