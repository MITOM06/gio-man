shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Bụi cỏ (scripts/grass_field.gd): màu theo màu đất của từng bụi (màu instance), gốc tối ngọn sáng, gió lay ngọn.

varying vec3 tint;
varying float tip;

void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	tint = COLOR.rgb;
	tip = VERTEX.y;
	float sway = sin(TIME * 1.7 + w.x * 0.35 + w.z * 0.22) + 0.5 * sin(TIME * 3.1 + w.x * 0.9 - w.z * 0.7);
	VERTEX.x += sway * 0.09 * VERTEX.y * VERTEX.y;
	VERTEX.z += sway * 0.05 * VERTEX.y * VERTEX.y;
}

void fragment() {
	vec3 c = pow(max(tint, vec3(0.0)), vec3(2.2));
	float h = clamp(tip / 0.38, 0.0, 1.0);
	ALBEDO = c * mix(0.62, 1.38, h);
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
	// Hai mặt lá đều nhận sáng như mặt đất.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
