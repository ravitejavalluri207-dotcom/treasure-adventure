shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.14, 0.54, 0.58, 0.86);
uniform vec4 deep_color : source_color = vec4(0.05, 0.22, 0.34, 0.94);
uniform vec4 foam_color : source_color = vec4(0.68, 0.94, 0.96, 1.0);
uniform float wave_speed : hint_range(0.1, 4.0) = 1.1;
uniform float wave_height : hint_range(0.0, 0.12) = 0.025;
uniform float ripple_scale : hint_range(0.5, 8.0) = 2.6;

void vertex() {
	float p1 = sin(VERTEX.x * ripple_scale + TIME * wave_speed) * cos(VERTEX.z * ripple_scale * 0.9 + TIME * wave_speed * 0.8);
	VERTEX.y += p1 * wave_height;
}

void fragment() {
	vec2 uv = UV * 6.0;
	float r1 = sin(uv.x * 2.2 + TIME * wave_speed * 1.4) * sin(uv.y * 2.0 - TIME * wave_speed * 1.1);
	float r2 = cos((uv.x - uv.y) * 2.8 + TIME * wave_speed * 0.9);
	float ripple = (r1 + r2) * 0.25 + 0.5;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

	vec3 col = mix(deep_color.rgb, shallow_color.rgb, clamp(ripple * 0.75 + fresnel * 0.45, 0.0, 1.0));
	float crest = smoothstep(0.76, 0.95, ripple);
	col = mix(col, foam_color.rgb, crest * 0.38);

	ALBEDO = col;
	ALPHA = mix(shallow_color.a, 0.96, fresnel * 0.45);
	ROUGHNESS = 0.10;
	METALLIC = 0.12;
	SPECULAR = 0.88;
	EMISSION = foam_color.rgb * crest * 0.14;
}
