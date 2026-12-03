shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float wave_speed : hint_range(0.1, 4.0) = 1.15;
uniform float wave_height : hint_range(0.0, 0.25) = 0.05;

void vertex() {
	float t = TIME * wave_speed;
	VERTEX.y += sin(VERTEX.x * 0.45 + t) * cos(VERTEX.z * 0.45 - t * 0.8) * wave_height;
}

void fragment() {
	vec3 fdx = dFdx(VERTEX);
	vec3 fdy = dFdy(VERTEX);
	vec3 flat_n = normalize(cross(fdy, fdx));
	if (dot(flat_n, NORMAL) < 0.0) {
		flat_n = -flat_n;
	}
	NORMAL = flat_n;

	float shimmer = sin(UV.x * 26.0 + TIME * 1.4) * cos(UV.y * 18.0 - TIME * 1.1) * 0.03;
	ALBEDO = clamp(COLOR.rgb + vec3(shimmer * 0.4, shimmer * 0.7, shimmer), 0.0, 1.0);
	ROUGHNESS = 0.16;
	METALLIC = 0.06;
	SPECULAR = 0.65;
}
