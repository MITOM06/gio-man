shader_type spatial;
render_mode cull_disabled;
// Cờ bay: UV.x = 0 ở sát cột, 1 ở đuôi cờ.

uniform sampler2D tex : source_color, filter_linear_mipmap;

void vertex() {
	float w = UV.x;
	float seed = MODEL_MATRIX[3].x * 0.13 + MODEL_MATRIX[3].z * 0.09;
	VERTEX.x += sin(TIME * 7.0 - UV.x * 9.0 + seed) * 0.16 * w;
	VERTEX.y += sin(TIME * 5.0 - UV.x * 6.0 + seed) * 0.06 * w;
}

void fragment() {
	ALBEDO = texture(tex, UV).rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	BACKLIGHT = vec3(0.15);
}
