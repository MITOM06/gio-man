shader_type spatial;
render_mode cull_disabled;

// Rong biển đung đưa theo dòng nước: càng lên ngọn càng lắc mạnh.
varying vec3 tint;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float k = VERTEX.y * VERTEX.y * 0.08;
	VERTEX.x += sin(TIME * 1.3 + w.x * 0.7 + w.z * 0.4 + VERTEX.y * 0.9) * k;
	VERTEX.z += cos(TIME * 1.1 + w.z * 0.6 + VERTEX.y * 0.7) * k * 0.6;
	tint = COLOR.rgb;
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.9;
	BACKLIGHT = tint * 0.4;
}
