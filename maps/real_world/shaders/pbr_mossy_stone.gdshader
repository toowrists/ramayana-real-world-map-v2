shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D stone_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_roughness : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_ao : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_normal : hint_normal, filter_linear_mipmap, repeat_enable;

uniform vec4 stone_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 moss_tint : source_color = vec4(0.85, 0.95, 0.80, 1.0);
uniform float uv_scale = 1.0;
uniform float moss_uv_scale = 3.0;
uniform float moss_strength : hint_range(0.0, 1.0) = 0.65;
uniform float moss_threshold : hint_range(0.0, 0.95) = 0.42;
uniform float normal_depth : hint_range(0.0, 2.0) = 1.0;
uniform float use_vertex_color : hint_range(0.0, 1.0) = 0.0;
uniform float use_triplanar : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;
varying vec3 world_nrm;
varying vec3 obj_pos;
varying vec3 obj_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	obj_pos = VERTEX;
	obj_nrm = abs(NORMAL);
}

void fragment() {
	vec2 uv_s = UV * uv_scale;
	if (use_triplanar > 0.5) {
		vec3 an = obj_nrm;
		if (an.x >= an.y && an.x >= an.z) {
			uv_s = obj_pos.zy * uv_scale * 0.45;
		} else if (an.y >= an.x && an.y >= an.z) {
			uv_s = obj_pos.xz * uv_scale * 0.45;
		} else {
			uv_s = obj_pos.xy * uv_scale * 0.45;
		}
	}
	vec2 uv_m = world_pos.xz * 0.35 * moss_uv_scale;

	vec3 s_alb = texture(stone_albedo, uv_s).rgb * stone_tint.rgb;
	if (use_vertex_color > 0.5) {
		s_alb *= mix(vec3(1.0), COLOR.rgb * 1.45, 0.72);
	}
	vec3 s_nrm = texture(stone_normal, uv_s).xyz;
	float s_rgh = texture(stone_roughness, uv_s).r;
	float s_ao = texture(stone_ao, uv_s).r;

	vec3 m_alb = texture(moss_albedo, uv_m).rgb * moss_tint.rgb;
	vec3 m_nrm = texture(moss_normal, uv_m).xyz;

	float noise_patch = sin(world_pos.x * 1.7 + sin(world_pos.z * 1.3)) * 0.5 + 0.5;
	float up_factor = clamp(world_nrm.y, 0.0, 1.0);
	float moss_mask = smoothstep(moss_threshold, moss_threshold + 0.32, up_factor * 0.78 + noise_patch * 0.34) * moss_strength;

	ALBEDO = mix(s_alb, m_alb, moss_mask);
	NORMAL_MAP = mix(s_nrm, m_nrm, moss_mask);
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = mix(clamp(s_rgh, 0.55, 0.98), 0.94, moss_mask);
	AO = mix(s_ao, 0.85, moss_mask * 0.5);
	SPECULAR = mix(0.22, 0.08, moss_mask);
}
