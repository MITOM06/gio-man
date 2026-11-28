shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Tia nắng xuyên nước: các tấm dọc trong suốt cộng sáng, mờ ở mép, nhạt dần theo độ sâu,
// chập chờn theo thời gian. Camera ở trên mặt nước thì tắt (khỏi lộ qua mặt biển).
uniform vec3 ray_color : source_color = vec3(0.55, 0.85, 0.90);
uniform float strength = 0.11;

varying float flick;
varying vec3 wpos;

void vertex() {
	float ph = INSTANCE_CUSTOM.x * 6.2832;
	flick = 0.55 + 0.45 * sin(TIME * (0.35 + INSTANCE_CUSTOM.y * 0.4) + ph);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y > 0.4) {
		discard;
	}
	float edge = sin(UV.x * 3.14159);
	edge *= edge;
	// UV.y = 0 ở mặt nước, 1 ở đáy.
	float vert = (1.0 - smoothstep(0.0, 1.0, UV.y)) * smoothstep(0.0, 0.08, UV.y);
	float d = distance(CAMERA_POSITION_WORLD, wpos);
	float near_fade = smoothstep(2.0, 9.0, d);
	float far_fade = 1.0 - smoothstep(60.0, 110.0, d);
	float a = edge * vert * flick * near_fade * far_fade * strength;
	ALBEDO = ray_color * a;
	ALPHA = a;
}
