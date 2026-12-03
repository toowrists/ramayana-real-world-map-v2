shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float scroll_speed = 1.6;

void fragment() {
	float streak = sin(UV.x * 22.0) * 0.5 + 0.5;
	float flow = sin(UV.y * 18.0 - TIME * scroll_speed * 5.0 + streak * 2.0) * 0.5 + 0.5;
	float foam = smoothstep(0.62, 0.95, flow * 0.7 + streak * 0.45);
	vec3 base_blue = vec3(0.32, 0.72, 0.88);
	vec3 white_foam = vec3(0.92, 0.98, 1.0);
	ALBEDO = mix(base_blue, white_foam, foam * 0.75);
	EMISSION = ALBEDO * 0.18;
	ROUGHNESS = 0.22;
	SPECULAR = 0.5;
}
