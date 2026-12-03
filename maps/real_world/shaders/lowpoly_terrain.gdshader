shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec3 fdx = dFdx(VERTEX);
	vec3 fdy = dFdy(VERTEX);
	vec3 flat_n = normalize(cross(fdy, fdx));
	if (dot(flat_n, NORMAL) < 0.0) {
		flat_n = -flat_n;
	}
	NORMAL = flat_n;

	// Subtle procedural organic grain so terrain/cliffs look earthy up close at night while preserving clear path/clearing colors
	float g1 = hash21(floor(world_pos.xz * 6.0));
	float g2 = sin(world_pos.x * 1.9 + world_pos.z * 2.3) * cos(world_pos.x * 3.1 - world_pos.z * 1.7);
	float micro = (g1 - 0.5) * 0.06 + g2 * 0.035;
	ALBEDO = clamp(COLOR.rgb * (1.0 + micro), vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(0.92 - micro * 0.5, 0.82, 0.98);
	SPECULAR = 0.06;
}
