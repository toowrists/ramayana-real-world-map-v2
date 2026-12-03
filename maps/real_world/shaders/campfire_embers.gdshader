shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 ash_color : source_color = vec3(0.06, 0.055, 0.055);
uniform vec3 coal_dark : source_color = vec3(0.28, 0.05, 0.01);
uniform vec3 coal_hot : source_color = vec3(1.0, 0.36, 0.05);
uniform float glow_intensity : hint_range(0.5, 5.0) = 2.6;

float hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash2(i);
	float b = hash2(i + vec2(1.0, 0.0));
	float c = hash2(i + vec2(0.0, 1.0));
	float d = hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

varying vec2 local_xz;

void vertex() {
	local_xz = VERTEX.xz;
}

void fragment() {
	float r = length(local_xz) / 0.56;
	float center_heat = smoothstep(1.05, 0.15, r);

	float n1 = noise2(local_xz * 14.0 + vec2(0.15, -0.1) * TIME);
	float n2 = noise2(local_xz * 29.0 - vec2(0.2, 0.25) * TIME);
	float pulse = 0.72 + 0.28 * sin(TIME * 2.1 + n1 * 6.2831);
	float cracks = smoothstep(0.32, 0.78, n1 * 0.65 + n2 * 0.35);

	float heat = clamp(center_heat * cracks * pulse * 1.25, 0.0, 1.0);
	vec3 ember_col = mix(coal_dark, coal_hot, smoothstep(0.2, 0.9, heat));

	ALBEDO = mix(ash_color, ember_col * 0.35, heat);
	ROUGHNESS = mix(0.98, 0.72, heat);
	EMISSION = ember_col * (heat * glow_intensity);
}
