shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D wood_albedo : source_color, filter_linear_mipmap;
uniform sampler2D wood_normal : hint_normal, filter_linear_mipmap;
uniform sampler2D wood_roughness : hint_default_white, filter_linear_mipmap;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.12);
	return fract(p.x * p.y);
}

float noise21(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

varying float burn_factor;

void vertex() {
	// COLOR.r stores natural wood factor (0.90 at outer butt -> 0.25 at burning center tip)
	burn_factor = clamp(1.0 - COLOR.r, 0.0, 1.0);
}

void fragment() {
	vec3 bark = texture(wood_albedo, UV * vec2(1.2, 1.0)).rgb * vec3(0.72, 0.56, 0.42);
	vec3 nrm = texture(wood_normal, UV * vec2(1.2, 1.0)).rgb;
	float rgh = texture(wood_roughness, UV * vec2(1.2, 1.0)).r;

	// Heavy dark charcoal near burning end, cracks glow softly red-orange
	float char_mask = smoothstep(0.18, 0.72, burn_factor);
	vec3 charred = vec3(0.045, 0.038, 0.036);
	vec3 col = mix(bark, charred, char_mask);

	float n1 = noise21(UV * vec2(9.0, 22.0));
	float n2 = noise21(UV * vec2(18.0, 40.0) + vec2(0.0, TIME * 0.05));
	float crack = smoothstep(0.56, 0.86, n1 * 0.65 + n2 * 0.35);
	float pulse = 0.75 + 0.25 * sin(TIME * 2.8 + UV.x * 6.0);
	float ember = smoothstep(0.38, 0.85, burn_factor) * crack * pulse;

	ALBEDO = col;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.4;
	ROUGHNESS = clamp(rgh * 0.96, 0.75, 1.0);
	SPECULAR = 0.08;
	EMISSION = mix(vec3(0.75, 0.14, 0.01), vec3(1.0, 0.42, 0.05), crack) * (ember * 1.9);
}
