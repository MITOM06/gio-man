shader_type spatial;
// Vạch máu mảnh trên đầu con cá đang săn: luôn quay về camera và giữ cỡ trên màn hình dù cá ở xa hay gần.
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

uniform float ratio = 1.0;
uniform vec3 tint : source_color = vec3(0.90, 0.80, 0.56);

void vertex() {
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	c.xy += VERTEX.xy * max(-c.z, 0.01);
	POSITION = PROJECTION_MATRIX * c;
}

void fragment() {
	bool edge = UV.x < 0.012 || UV.x > 0.988 || UV.y < 0.22 || UV.y > 0.78;
	bool full = UV.x < ratio;
	ALBEDO = edge ? vec3(0.02) : (full ? tint : vec3(0.10, 0.09, 0.08));
	ALPHA = edge ? 0.55 : (full ? 0.95 : 0.55);
}
