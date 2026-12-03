@tool
extends SceneTree

const TEX_DIR := "res://maps/real_world/textures"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TEX_DIR))

	_gen_bark("bark_broadleaf", 101, Color(0.24, 0.17, 0.11), Color(0.13, 0.09, 0.06), Color(0.16, 0.22, 0.10), 18.0, 4.0, 3.2)
	_gen_bark("bark_pine", 202, Color(0.31, 0.19, 0.12), Color(0.16, 0.09, 0.06), Color(0.20, 0.14, 0.09), 12.0, 7.5, 4.0)
	_gen_bark("bark_quiver", 303, Color(0.42, 0.34, 0.24), Color(0.25, 0.19, 0.13), Color(0.32, 0.27, 0.19), 7.0, 14.0, 2.8)
	_gen_bark("deadwood", 404, Color(0.34, 0.28, 0.22), Color(0.16, 0.13, 0.10), Color(0.18, 0.26, 0.11), 22.0, 3.2, 4.5, 0.25)

	_gen_stone("rock_granite", 505, Color(0.39, 0.38, 0.35), Color(0.24, 0.23, 0.21), Color(0.22, 0.30, 0.14), 3.8, 0.18)
	_gen_stone("temple_stone", 606, Color(0.48, 0.44, 0.37), Color(0.30, 0.27, 0.22), Color(0.20, 0.28, 0.13), 3.2, 0.14)

	_gen_leaf_surface("leaf_broadleaf", 707, Color(0.18, 0.38, 0.13), Color(0.28, 0.50, 0.17), true)
	_gen_leaf_surface("weed_leaf", 808, Color(0.20, 0.40, 0.14), Color(0.32, 0.54, 0.19), true)
	_gen_leaf_surface("moss_velvet", 909, Color(0.15, 0.32, 0.10), Color(0.27, 0.46, 0.15), false)

	_gen_fern_frond("fern_frond", 1010)
	_gen_pine_twig("pine_twig", 1111)

	_gen_thatch_straw("thatch_straw", 1212)
	_gen_thatch_fringe("thatch_fringe", 1313)
	_gen_mud_plaster("mud_plaster", 1414)
	_gen_wood_hewn("wood_hewn", 1515)
	_gen_terracotta("terracotta", 1616)

	_gen_particle_textures()

	print("Generated all PBR and particle textures in ", TEX_DIR)
	quit(0)

func _make_noise(seed_val: int, freq: float, octaves: int = 4) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_val
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = octaves
	n.fractal_lacunarity = 2.1
	n.fractal_gain = 0.52
	return n

func _make_crack_noise(seed_val: int, freq: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_val
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.frequency = freq
	n.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	n.cellular_jitter = 0.9
	n.domain_warp_enabled = true
	n.domain_warp_amplitude = 14.0
	n.domain_warp_frequency = freq * 1.4
	return n

func _seamless_grid(n: FastNoiseLite, sz: int) -> Image:
	return n.get_seamless_image(sz, sz, false, false, 0.12)

func _save_pbr_set(prefix: String, alb: Image, height: Image, rough: Image, ao: Image, bump_strength: float) -> void:
	alb.generate_mipmaps()
	alb.save_png("%s/%s_albedo.png" % [TEX_DIR, prefix])

	var norm := height.duplicate() as Image
	norm.bump_map_to_normal_map(bump_strength)
	norm.generate_mipmaps()
	norm.save_png("%s/%s_normal.png" % [TEX_DIR, prefix])

	rough.generate_mipmaps()
	rough.save_png("%s/%s_roughness.png" % [TEX_DIR, prefix])

	ao.generate_mipmaps()
	ao.save_png("%s/%s_ao.png" % [TEX_DIR, prefix])

func _seamless_sample(n: FastNoiseLite, u: float, v: float, scale_x: float, scale_y: float) -> float:
	var ax := cos(u * TAU) * scale_x
	var ay := sin(u * TAU) * scale_x
	var az := cos(v * TAU) * scale_y + sin(v * TAU) * scale_y * 0.5
	return n.get_noise_3d(ax, ay, az) * 0.5 + 0.5

func _gen_bark(prefix: String, seed_val: int, c_light: Color, c_dark: Color, c_moss: Color, freq_x: float, freq_y: float, bump: float, moss_amt: float = 0.12) -> void:
	var sz := 512
	var n_furrow := _make_noise(seed_val, 0.018, 4)
	var n_fine := _make_noise(seed_val + 17, 0.055, 3)
	var n_moss := _make_noise(seed_val + 33, 0.012, 3)

	var img_f := _seamless_grid(n_furrow, sz)
	var img_m := _seamless_grid(n_moss, sz)
	var img_d := _seamless_grid(n_fine, sz)

	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rgh := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var ao := Image.create(sz, sz, false, Image.FORMAT_RGBA8)

	var stretch_x := maxf(1.0, freq_x / maxf(freq_y, 1.0))
	for y in range(sz):
		for x in range(sz):
			var sx := int(fmod(float(x) * stretch_x, float(sz)))
			var sy := int(y / 3) % sz
			var ridge := img_f.get_pixel(sx, sy).r
			var micro := img_d.get_pixel(sx, y).r
			var m_val := img_m.get_pixel(x, y).r
			var h := clampf(pow(ridge, 1.25) * 0.68 + micro * 0.32, 0.0, 1.0)
			var col := c_dark.lerp(c_light, h)
			if m_val > (1.0 - moss_amt * 1.9) and h < 0.58:
				var mw := clampf((m_val - (1.0 - moss_amt * 1.9)) * 3.0, 0.0, 0.65)
				col = col.lerp(c_moss, mw)
			alb.set_pixel(x, y, col)
			hgt.set_pixel(x, y, Color(h, h, h, 1.0))
			var rv := clampf(0.95 - h * 0.18, 0.68, 0.98)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))
			var av := clampf(0.35 + h * 0.65, 0.25, 1.0)
			ao.set_pixel(x, y, Color(av, av, av, 1.0))

	_save_pbr_set(prefix, alb, hgt, rgh, ao, bump)

func _gen_stone(prefix: String, seed_val: int, c_light: Color, c_dark: Color, c_moss: Color, bump: float, moss_amt: float) -> void:
	var sz := 512
	var img_macro := _seamless_grid(_make_noise(seed_val, 0.012, 4), sz)
	var img_crack := _seamless_grid(_make_crack_noise(seed_val + 11, 0.022), sz)
	var img_grain := _seamless_grid(_make_noise(seed_val + 29, 0.08, 3), sz)

	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rgh := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var ao := Image.create(sz, sz, false, Image.FORMAT_RGBA8)

	for y in range(sz):
		for x in range(sz):
			var base := img_macro.get_pixel(x, y).r
			var cr := img_crack.get_pixel(x, y).r
			var crack := smoothstep(0.015, 0.095, cr)
			var grain := img_grain.get_pixel(x, y).r
			var h := clampf((base * 0.56 + grain * 0.44) * (0.38 + 0.62 * crack), 0.0, 1.0)
			var col := c_dark.lerp(c_light, h)
			if base > (1.0 - moss_amt * 2.1):
				var mw := clampf((base - (1.0 - moss_amt * 2.1)) * 2.6, 0.0, 0.70)
				col = col.lerp(c_moss, mw)
			alb.set_pixel(x, y, col)
			hgt.set_pixel(x, y, Color(h, h, h, 1.0))
			var rv := clampf(0.92 - h * 0.16 + (1.0 - crack) * 0.08, 0.68, 0.98)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))
			var av := clampf(0.42 + crack * 0.42 + h * 0.16, 0.25, 1.0)
			ao.set_pixel(x, y, Color(av, av, av, 1.0))

	_save_pbr_set(prefix, alb, hgt, rgh, ao, bump)

func _gen_leaf_surface(prefix: String, seed_val: int, c_dark: Color, c_light: Color, draw_veins: bool) -> void:
	var sz := 256
	var n_var := _make_noise(seed_val, 0.07, 3)
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rgh := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var ao := Image.create(sz, sz, false, Image.FORMAT_RGBA8)

	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			var mot := _seamless_sample(n_var, u, v, 6.0, 6.0)
			var h := mot * 0.6 + 0.2
			if draw_veins:
				var vein := sin((u + absf(v - 0.5) * 0.85) * 48.0) * 0.5 + 0.5
				var midrib := exp(-pow((u - 0.5) * 18.0, 2.0))
				h = clampf(h + vein * 0.15 + midrib * 0.25, 0.0, 1.0)
			var col := c_dark.lerp(c_light, clampf(h, 0.0, 1.0))
			alb.set_pixel(x, y, col)
			hgt.set_pixel(x, y, Color(h, h, h, 1.0))
			var rv := clampf(0.76 - h * 0.18, 0.48, 0.88)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))
			var av := clampf(0.75 + h * 0.25, 0.6, 1.0)
			ao.set_pixel(x, y, Color(av, av, av, 1.0))

	_save_pbr_set(prefix, alb, hgt, rgh, ao, 1.4)

func _gen_fern_frond(prefix: String, seed_val: int) -> void:
	# Fern_02 has 5 clean vertical frond strips in UV space: Paint serrated fern pinnae inside each frond band
	var sz := 512
	var n_var := _make_noise(seed_val, 0.08, 3)
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rgh := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var ao := Image.create(sz, sz, false, Image.FORMAT_RGBA8)

	var c_stem := Color(0.24, 0.30, 0.11, 1.0)
	var c_deep := Color(0.14, 0.33, 0.11, 1.0)
	var c_bright := Color(0.28, 0.49, 0.17, 1.0)

	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			var mot := _seamless_sample(n_var, u, v, 8.0, 8.0)
			# Local pinna rib pattern across frond widths (repeating cleanly at ~26 pinnae along V)
			var pinna := absf(sin(v * PI * 28.0 + sin(u * PI * 10.0) * 0.6))
			var vein := smoothstep(0.15, 0.85, pinna)
			var col := c_deep.lerp(c_bright, clampf(0.35 + mot * 0.45 + vein * 0.25, 0.0, 1.0))
			# Subtle stem center stripes aligned to the 5 UV island centers (~0.16, 0.37, 0.58, 0.78)
			var near_rib := 0.0
			for cx in [0.165, 0.375, 0.585, 0.785]:
				near_rib = maxf(near_rib, exp(-pow((u - cx) * 70.0, 2.0)))
			col = col.lerp(c_stem, near_rib * 0.65)
			col.a = 1.0
			alb.set_pixel(x, y, col)
			var hv := clampf(0.35 + vein * 0.45 + near_rib * 0.2, 0.0, 1.0)
			hgt.set_pixel(x, y, Color(hv, hv, hv, 1.0))
			rgh.set_pixel(x, y, Color(0.68 - hv * 0.14, 0.68 - hv * 0.14, 0.68 - hv * 0.14, 1.0))
			ao.set_pixel(x, y, Color(0.7 + hv * 0.3, 0.7 + hv * 0.3, 0.7 + hv * 0.3, 1.0))

	_save_pbr_set(prefix, alb, hgt, rgh, ao, 1.8)

func _gen_pine_twig(prefix: String, seed_val: int) -> void:
	# Reconstructed twig card UVs have V=0 at inner branch, V=1 at outer tip; U=0..1 across width
	var sz := 512
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rgh := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var ao := Image.create(sz, sz, false, Image.FORMAT_RGBA8)

	alb.fill(Color(0.11, 0.24, 0.09, 0.0))
	hgt.fill(Color(0.1, 0.1, 0.1, 1.0))
	rgh.fill(Color(0.78, 0.78, 0.78, 1.0))
	ao.fill(Color(0.55, 0.55, 0.55, 1.0))

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# Draw woody central twig along U=0.5, V=0..0.92 (remember Image y=0 is UV v=0 in Godot!)
	for y in range(0, int(sz * 0.92)):
		var v := float(y) / float(sz)
		var half_w := int(lerpf(7.0, 2.5, v))
		for dx in range(-half_w, half_w + 1):
			var px := sz / 2 + dx
			if px >= 0 and px < sz:
				alb.set_pixel(px, y, Color(0.24, 0.16, 0.09, 1.0))
				hgt.set_pixel(px, y, Color(0.8, 0.8, 0.8, 1.0))
				ao.set_pixel(px, y, Color(0.7, 0.7, 0.7, 1.0))

	# Dense natural evergreen needles fanning from base V=0.04 to tip V=0.98
	for i in range(1100):
		var t := rng.randf_range(0.02, 0.93)
		var base_y := t * float(sz)
		var side := -1.0 if (i % 2 == 0) else 1.0
		if t > 0.84:
			side = rng.randf_range(-1.0, 1.0)
		var ang := side * rng.randf_range(0.32, 1.15)
		var len_px := rng.randf_range(42.0, 138.0) * (1.0 - 0.42 * maxf(0.0, t - 0.68) / 0.32)
		var c_base := Color(0.09, 0.23, 0.08, 1.0).lerp(Color(0.16, 0.34, 0.12, 1.0), rng.randf())
		var c_tip := Color(0.18, 0.39, 0.14, 1.0).lerp(Color(0.24, 0.46, 0.17, 1.0), rng.randf())
		var steps := int(len_px)
		for s in range(steps):
			var u_s := float(s) / float(steps)
			var px := float(sz) * 0.5 + sin(ang) * float(s)
			var py := base_y + cos(ang) * float(s) * 0.72
			var ix := int(round(px))
			var iy := int(round(py))
			var col := c_base.lerp(c_tip, u_s * 0.75)
			col.a = 1.0
			var hv := 0.35 + 0.55 * (1.0 - absf(u_s - 0.5))
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					if abs(ox) + abs(oy) <= 1:
						var nx := ix + ox
						var ny := iy + oy
						if nx >= 0 and nx < sz and ny >= 0 and ny < sz:
							alb.set_pixel(nx, ny, col)
							hgt.set_pixel(nx, ny, Color(hv, hv, hv, 1.0))
							rgh.set_pixel(nx, ny, Color(0.66, 0.66, 0.66, 1.0))
							ao.set_pixel(nx, ny, Color(0.55 + u_s * 0.45, 0.55 + u_s * 0.45, 0.55 + u_s * 0.45, 1.0))

	_save_pbr_set(prefix, alb, hgt, rgh, ao, 2.0)

func _gen_thatch_straw(prefix: String, seed_val: int) -> void:
	# Rich layered dry Indian grass/straw thatch: golden yellow, pale ochre, warm hay, weathered dark grooves
	var sz := 512
	var n_clump := _make_noise(seed_val, 0.05, 3)
	var n_weath := _make_noise(seed_val + 41, 0.03, 3)
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rgh := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var ao := Image.create(sz, sz, false, Image.FORMAT_RGBA8)

	var c_straw_gold := Color(0.84, 0.68, 0.31)
	var c_straw_pale := Color(0.88, 0.77, 0.46)
	var c_straw_ochre := Color(0.71, 0.52, 0.23)
	var c_straw_dark := Color(0.36, 0.27, 0.14)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# Base dense vertical straw stalks
	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			var band := _seamless_sample(n_clump, u, v, 36.0, 3.0)
			var wth := _seamless_sample(n_weath, u, v, 5.0, 5.0)
			# Overlapping tiered horizontal bundle bands every ~1/4 V
			var tier_phase := fmod(v * 4.0 + band * 0.14, 1.0)
			var tier_shadow := smoothstep(0.0, 0.16, tier_phase) * 0.55 + 0.45
			var straw_pick := fmod(band * 7.3 + u * 23.0, 1.0)
			var col := c_straw_ochre.lerp(c_straw_gold, band)
			if straw_pick > 0.65:
				col = col.lerp(c_straw_pale, 0.6)
			col = col.lerp(c_straw_dark, (1.0 - tier_shadow) * 0.65 + maxf(0.0, 0.42 - wth) * 0.45)
			alb.set_pixel(x, y, col)
			var hv := clampf(band * 0.72 + tier_shadow * 0.28, 0.0, 1.0)
			hgt.set_pixel(x, y, Color(hv, hv, hv, 1.0))
			rgh.set_pixel(x, y, Color(0.88 - hv * 0.10, 0.88 - hv * 0.10, 0.88 - hv * 0.10, 1.0))
			var av := clampf(0.28 + tier_shadow * 0.42 + hv * 0.30, 0.2, 1.0)
			ao.set_pixel(x, y, Color(av, av, av, 1.0))

	# Overlay 2,400 individual crisp golden/pale/ochre straw strands for close-up fibrous look
	for i in range(2400):
		var sx := rng.randi_range(0, sz - 1)
		var sy := rng.randi_range(0, sz - 1)
		var slen := rng.randi_range(28, 95)
		var tilt := rng.randf_range(-0.14, 0.14)
		var palette: Array[Color] = [c_straw_gold, c_straw_pale, c_straw_ochre, Color(0.78, 0.63, 0.32)]
		var sc: Color = palette[i % 4]
		var bright := rng.randf_range(0.82, 1.15)
		sc = Color(clampf(sc.r * bright, 0, 1), clampf(sc.g * bright, 0, 1), clampf(sc.b * bright, 0, 1), 1.0)
		var hv := rng.randf_range(0.55, 0.98)
		for k in range(slen):
			var px := (sx + int(round(float(k) * tilt))) % sz
			if px < 0: px += sz
			var py := (sy + k) % sz
			alb.set_pixel(px, py, sc)
			hgt.set_pixel(px, py, Color(hv, hv, hv, 1.0))
			ao.set_pixel(px, py, Color(0.85, 0.85, 0.85, 1.0))

	_save_pbr_set(prefix, alb, hgt, rgh, ao, 3.6)

func _gen_thatch_fringe(prefix: String, seed_val: int) -> void:
	# Alpha-scissor hanging grass/straw fringe texture for eave skirts and layered thatch tufts
	var sz := 512
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rgh := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var ao := Image.create(sz, sz, false, Image.FORMAT_RGBA8)

	alb.fill(Color(0.75, 0.58, 0.25, 0.0))
	hgt.fill(Color(0.2, 0.2, 0.2, 1.0))
	rgh.fill(Color(0.88, 0.88, 0.88, 1.0))
	ao.fill(Color(0.5, 0.5, 0.5, 1.0))

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var colors: Array[Color] = [
		Color(0.85, 0.70, 0.32, 1.0),
		Color(0.90, 0.79, 0.47, 1.0),
		Color(0.72, 0.54, 0.23, 1.0),
		Color(0.62, 0.45, 0.19, 1.0),
	]

	# Solid dense top binding (v=0..0.38) + irregular jagged hanging strands down to v=0.65..0.99
	for x in range(sz):
		var col_top: Color = colors[x % 4].lerp(Color(0.55, 0.41, 0.18, 1.0), rng.randf_range(0.0, 0.35))
		var solid_end := int(float(sz) * (0.36 + 0.08 * sin(float(x) * 0.08)))
		for y in range(solid_end):
			var ao_v := 0.45 + 0.55 * (float(y) / float(solid_end))
			alb.set_pixel(x, y, col_top)
			hgt.set_pixel(x, y, Color(0.6, 0.6, 0.6, 1.0))
			ao.set_pixel(x, y, Color(ao_v, ao_v, ao_v, 1.0))

	for i in range(950):
		var bx := rng.randf_range(0.0, float(sz - 1))
		var start_y := rng.randi_range(int(sz * 0.12), int(sz * 0.38))
		var len_y := rng.randi_range(int(sz * 0.32), int(sz * 0.62))
		var bend := rng.randf_range(-0.12, 0.12)
		var half_w := rng.randi_range(1, 3)
		var sc: Color = colors[i % 4]
		for k in range(len_y):
			var py := start_y + k
			if py >= sz: break
			var frac := float(k) / float(len_y)
			var px_c := int(round(bx + float(k) * bend + sin(frac * 3.0) * 2.5))
			var col: Color = sc.lerp(Color(0.92, 0.83, 0.54, 1.0), frac * 0.25)
			col.a = 1.0
			var w_cur := maxi(0, int(round(float(half_w) * (1.0 - frac * 0.65))))
			for dx in range(-w_cur, w_cur + 1):
				var px := (px_c + dx) % sz
				if px < 0: px += sz
				alb.set_pixel(px, py, col)
				var hv := 0.55 + 0.4 * (1.0 - absf(float(dx)) / maxf(1.0, float(half_w)))
				hgt.set_pixel(px, py, Color(hv, hv, hv, 1.0))
				ao.set_pixel(px, py, Color(0.6 + frac * 0.38, 0.6 + frac * 0.38, 0.6 + frac * 0.38, 1.0))

	_save_pbr_set(prefix, alb, hgt, rgh, ao, 2.8)

func _gen_mud_plaster(prefix: String, seed_val: int) -> void:
	# Warm earthen clay-mud wall with hand-smoothed ripples, fine hairline drying cracks, and embedded chaff flecks
	var sz := 512
	var img_trowel := _seamless_grid(_make_noise(seed_val, 0.012, 4), sz)
	var img_crack := _seamless_grid(_make_crack_noise(seed_val + 21, 0.025), sz)
	var img_fine := _seamless_grid(_make_noise(seed_val + 43, 0.09, 2), sz)

	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rgh := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var ao := Image.create(sz, sz, false, Image.FORMAT_RGBA8)

	var c_base := Color(0.62, 0.47, 0.31)
	var c_warm := Color(0.72, 0.56, 0.38)
	var c_dark := Color(0.42, 0.31, 0.20)
	var c_straw := Color(0.82, 0.71, 0.44)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var trow := img_trowel.get_pixel(x, y).r
			var fine := img_fine.get_pixel(x, y).r
			var cr := img_crack.get_pixel(x, y).r
			# Thin hairline desiccation cracks only where cellular edge is tight
			var crack_mask := smoothstep(0.004, 0.032, cr)
			var h := clampf((trow * 0.65 + fine * 0.35) * (0.45 + 0.55 * crack_mask), 0.0, 1.0)
			var col := c_base.lerp(c_warm, trow)
			col = col.lerp(c_dark, (1.0 - crack_mask) * 0.52)
			# Subtle damp/soot weathering near bottom of walls
			if v > 0.78:
				col = col.lerp(c_dark, smoothstep(0.78, 1.0, v) * 0.38)
			alb.set_pixel(x, y, col)
			hgt.set_pixel(x, y, Color(h, h, h, 1.0))
			var rv := clampf(0.88 + (1.0 - h) * 0.09, 0.80, 0.98)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))
			var av := clampf(0.55 + crack_mask * 0.30 + h * 0.15, 0.30, 1.0)
			ao.set_pixel(x, y, Color(av, av, av, 1.0))

	# Tiny chaff/straw bits mixed into traditional rural mud plaster
	for i in range(420):
		var sx := rng.randi_range(0, sz - 1)
		var sy := rng.randi_range(0, sz - 1)
		var ang := rng.randf_range(0.0, TAU)
		var sl := rng.randi_range(3, 8)
		for k in range(sl):
			var px := (sx + int(round(cos(ang) * k))) % sz
			var py := (sy + int(round(sin(ang) * k))) % sz
			if px < 0: px += sz
			if py < 0: py += sz
			alb.set_pixel(px, py, c_straw)

	_save_pbr_set(prefix, alb, hgt, rgh, ao, 2.2)

func _gen_wood_hewn(prefix: String, seed_val: int) -> void:
	var sz := 512
	var img_grain := _seamless_grid(_make_noise(seed_val, 0.025, 4), sz)
	var img_fine := _seamless_grid(_make_noise(seed_val + 19, 0.08, 3), sz)

	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rgh := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var ao := Image.create(sz, sz, false, Image.FORMAT_RGBA8)

	var c_light := Color(0.50, 0.34, 0.20)
	var c_mid := Color(0.37, 0.24, 0.14)
	var c_dark := Color(0.20, 0.13, 0.07)

	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			var sy := int(y / 5) % sz
			var g := img_grain.get_pixel(x, sy).r
			var fine := img_fine.get_pixel((x * 2) % sz, sy).r
			var rings := sin((u * 12.0 + g * 4.2) * TAU) * 0.5 + 0.5
			var h := clampf(rings * 0.52 + g * 0.28 + fine * 0.20, 0.0, 1.0)
			var col := c_dark.lerp(c_mid, smoothstep(0.15, 0.55, h)).lerp(c_light, smoothstep(0.55, 0.95, h))
			alb.set_pixel(x, y, col)
			hgt.set_pixel(x, y, Color(h, h, h, 1.0))
			var rv := clampf(0.86 - h * 0.16, 0.62, 0.94)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))
			var av := clampf(0.45 + h * 0.55, 0.35, 1.0)
			ao.set_pixel(x, y, Color(av, av, av, 1.0))

	_save_pbr_set(prefix, alb, hgt, rgh, ao, 2.5)

func _gen_terracotta(prefix: String, seed_val: int) -> void:
	var sz := 256
	var n_clay := _make_noise(seed_val, 0.09, 3)
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rgh := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var ao := Image.create(sz, sz, false, Image.FORMAT_RGBA8)

	var c_base := Color(0.66, 0.32, 0.19)
	var c_soot := Color(0.32, 0.17, 0.12)
	var c_hi := Color(0.75, 0.42, 0.25)

	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			var m := _seamless_sample(n_clay, u, v, 5.0, 5.0)
			var wheel := sin(v * TAU * 18.0) * 0.5 + 0.5
			var h := clampf(m * 0.65 + wheel * 0.35, 0.0, 1.0)
			var col := c_base.lerp(c_hi, m * 0.5).lerp(c_soot, smoothstep(0.65, 1.0, v) * 0.45)
			alb.set_pixel(x, y, col)
			hgt.set_pixel(x, y, Color(h, h, h, 1.0))
			rgh.set_pixel(x, y, Color(0.84, 0.84, 0.84, 1.0))
			ao.set_pixel(x, y, Color(0.75 + h * 0.25, 0.75 + h * 0.25, 0.75 + h * 0.25, 1.0))

	_save_pbr_set(prefix, alb, hgt, rgh, ao, 1.2)

func _gen_particle_textures() -> void:
	# 1. Soft billowing organic smoke puff (128x128 RGBA)
	var sz := 128
	var n_smoke := _make_noise(8801, 0.06, 4)
	var smoke := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var dy := (float(y) / float(sz - 1) - 0.5) * 2.0
		for x in range(sz):
			var dx := (float(x) / float(sz - 1) - 0.5) * 2.0
			var r := sqrt(dx * dx + dy * dy)
			var radial := clampf(1.0 - smoothstep(0.18, 0.98, r), 0.0, 1.0)
			var wisp := n_smoke.get_noise_2d(float(x) * 1.4, float(y) * 1.4) * 0.5 + 0.5
			var alpha := clampf(radial * (0.48 + 0.65 * wisp), 0.0, 1.0)
			var lum := clampf(0.76 + wisp * 0.22, 0.0, 1.0)
			smoke.set_pixel(x, y, Color(lum, lum, lum * 1.02, alpha))
	smoke.generate_mipmaps()
	smoke.save_png(TEX_DIR + "/particle_smoke_puff.png")

	# 2. Flame wisp tongue texture (128x128 RGBA)
	var n_fl := _make_noise(8802, 0.08, 3)
	var flame := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var v := float(y) / float(sz - 1) # 0 top -> 1 bottom
		var vy := 1.0 - v # 0 bottom -> 1 top
		for x in range(sz):
			var u := float(x) / float(sz - 1)
			var turb := n_fl.get_noise_2d(u * 60.0, v * 60.0) * 0.16 * vy
			var width_env := lerpf(0.45, 0.06, pow(vy, 0.85))
			var dx := absf((u - 0.5) + turb)
			var body := clampf(1.0 - smoothstep(width_env * 0.35, width_env, dx), 0.0, 1.0)
			var vert := smoothstep(0.0, 0.18, vy) * (1.0 - smoothstep(0.55, 1.0, vy))
			var alpha := clampf(body * vert * 1.25, 0.0, 1.0)
			flame.set_pixel(x, y, Color(1.0, 0.96, 0.88, alpha))
	flame.generate_mipmaps()
	flame.save_png(TEX_DIR + "/particle_flame_wisp.png")

	# 3. Ember / Spark soft glow dot (64x64 RGBA)
	var esz := 64
	var spark := Image.create(esz, esz, false, Image.FORMAT_RGBA8)
	for y in range(esz):
		var dy := (float(y) / float(esz - 1) - 0.5) * 2.0
		for x in range(esz):
			var dx := (float(x) / float(esz - 1) - 0.5) * 2.0
			var r := sqrt(dx * dx + dy * dy)
			var g := pow(clampf(1.0 - r, 0.0, 1.0), 2.2)
			spark.set_pixel(x, y, Color(1.0, 0.92, 0.72, g))
	spark.generate_mipmaps()
	spark.save_png(TEX_DIR + "/particle_ember_glow.png")
