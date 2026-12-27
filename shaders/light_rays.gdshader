shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Tia nắng xuyên nước: tấm dọc trong suốt cộng sáng, nghiêng theo hướng nắng đã khúc xạ, cắt thành nhiều sợi nhỏ trôi theo sóng,
// mờ ở mép, nhạt dần theo độ sâu. Máy quay ở trên mặt nước thì tắt (khỏi lộ qua mặt biển); trời tối thì hết.
global uniform vec4 sea_sun;
uniform sampler2D caustic : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 ray_color : source_color = vec3(0.55, 0.85, 0.90);
uniform float strength = 0.11;

varying float flick;
varying vec3 wpos;
varying float ph;

void vertex() {
	ph = INSTANCE_CUSTOM.x;
	flick = 0.55 + 0.45 * sin(TIME * (0.35 + INSTANCE_CUSTOM.y * 0.4) + ph * 6.2832);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// UV.y = 0 ở mặt nước: chân tia trượt theo nắng xiên.
	vec2 lean = -sea_sun.xz / max(sea_sun.y, 0.45) * -min(wpos.y, 0.0);
	wpos.xz += lean;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wpos, 1.0)).xyz;
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y > 0.4 || sea_sun.w < 0.02) {
		discard;
	}
	float edge = sin(UV.x * 3.14159);
	edge *= edge;
	float vert = (1.0 - smoothstep(0.0, 1.0, UV.y)) * smoothstep(0.0, 0.05, UV.y);
	// Sợi nắng: đọc một hàng của vân nắng, mỗi tấm một hàng khác nhau, trôi chậm.
	float s = texture(caustic, vec2(UV.x * 0.42 + ph * 7.0 + TIME * 0.006, ph * 3.0 + TIME * 0.011)).g;
	s = 0.18 + s * 1.5;
	float d = distance(CAMERA_POSITION_WORLD, wpos);
	float a = edge * vert * flick * s * smoothstep(1.5, 8.0, d) * (1.0 - smoothstep(34.0, 70.0, d)) * strength * sea_sun.w;
	ALBEDO = ray_color * a;
	ALPHA = a;
}
