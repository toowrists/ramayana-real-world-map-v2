shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D flame_tex : source_color, filter_linear_mipmap;
uniform float flame_speed = 1.85;
uniform float sway_amount = 0.085;
uniform float intensity = 0.58;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

varying float v_height;
varying float v_seed;

void vertex() {
	// UV.y = 1.0 at bottom base, 0.0 at top tip
	v_height = clamp(1.0 - UV.y, 0.0, 1.0);
	v_seed = COLOR.r * 17.3;
	float wave1 = sin(TIME * 6.8 + v_height * 5.2 + v_seed) * sway_amount * v_height;
	float wave2 = cos(TIME * 10.4 + v_height * 7.4 + v_seed * 1.9) * (sway_amount * 0.65) * v_height * v_height;
	VERTEX.x += wave1 + wave2;
	VERTEX.z += wave2 * 0.85 - wave1 * 0.50;
}

void fragment() {
	float scroll_y = TIME * flame_speed + v_seed * 0.37;
	float n_warp = (vnoise(vec2(UV.x * 4.5 + v_seed, UV.y * 5.0 + scroll_y)) - 0.5) * 0.24 * (0.25 + v_height);
	vec2 warped_uv = vec2(clamp(UV.x + n_warp, 0.01, 0.99), clamp(UV.y, 0.01, 0.99));

	float mask = texture(flame_tex, warped_uv).r;
	float lick1 = vnoise(vec2(UV.x * 6.5 - v_seed * 0.7, UV.y * 5.5 + scroll_y * 1.45));
	float lick2 = vnoise(vec2(UV.x * 11.0 + v_seed, UV.y * 8.2 + scroll_y * 2.1));
	float breakup = smoothstep(0.32, 0.86, lick1 * 0.65 + lick2 * 0.35);
	float tongue = smoothstep(0.20, 0.85, mask * (0.35 + 1.15 * breakup));

	float edge_fade = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
	float bottom_fade = smoothstep(1.0, 0.86, UV.y);
	float top_fade = smoothstep(0.0, 0.22, UV.y);
	float alpha = tongue * edge_fade * bottom_fade * top_fade;

	vec3 c_core = vec3(1.0, 0.72, 0.18);
	vec3 c_mid = vec3(0.98, 0.29, 0.02);
	vec3 c_tip = vec3(0.72, 0.07, 0.01);

	// Hot orange-gold base transitioning through rich orange into flickering crimson tips
	vec3 col = mix(c_core, c_mid, smoothstep(0.05, 0.44, v_height));
	col = mix(col, c_tip, smoothstep(0.42, 0.90, v_height));
	// Darker edges / brighter inner veins
	col *= mix(0.62, 1.15, breakup);

	ALBEDO = col * intensity;
	ALPHA = clamp(alpha * 0.88, 0.0, 1.0);
}
