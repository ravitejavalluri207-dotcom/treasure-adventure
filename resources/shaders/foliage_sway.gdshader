shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec4 albedo_color : source_color = vec4(0.16, 0.36, 0.18, 1.0);
uniform vec4 tip_color : source_color = vec4(0.26, 0.50, 0.24, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.78;
uniform float sway_strength : hint_range(0.0, 0.4) = 0.08;
uniform float sway_speed : hint_range(0.2, 6.0) = 1.65;

varying float v_height_t;

void vertex() {
	float height_weight = clamp(VERTEX.y * 1.35, 0.0, 1.0);
	v_height_t = height_weight;
	float world_phase = MODEL_MATRIX[3].x * 0.73 + MODEL_MATRIX[3].z * 0.59;
	float gust = sin(TIME * sway_speed + world_phase) + 0.35 * sin(TIME * sway_speed * 2.1 + world_phase * 1.7);
	float wave_x = gust * sway_strength * height_weight * height_weight;
	float wave_z = cos(TIME * (sway_speed * 0.83) + world_phase * 1.3) * (sway_strength * 0.65) * height_weight * height_weight;
	VERTEX.x += wave_x;
	VERTEX.z += wave_z;
}

void fragment() {
	ALBEDO = mix(albedo_color.rgb * 0.65, tip_color.rgb, v_height_t);
	ROUGHNESS = roughness;
	SPECULAR = 0.22;
	BACKLIGHT = tip_color.rgb * 0.28;
}
