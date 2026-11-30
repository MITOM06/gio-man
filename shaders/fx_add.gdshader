shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

// Lửa cộng sáng (lửa nòng pháo, tia lửa, chớp sáng): màu vượt 1 để ăn glow.
// billboard = true: luôn quay mặt về camera (dùng cho hạt CPUParticles3D và quad chớp sáng).

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float energy = 4.0;
uniform bool billboard = false;
instance uniform vec4 tint = vec4(1.0);

void vertex() {
	if (billboard) {
		mat4 w = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
		float a = INSTANCE_CUSTOM.x;
		w = w * mat4(vec4(cos(a), -sin(a), 0.0, 0.0), vec4(sin(a), cos(a), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_MATRIX = VIEW_MATRIX * w;
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
}

void fragment() {
	vec4 c = texture(tex, UV) * COLOR * tint;
	ALBEDO = c.rgb * energy;
	ALPHA = clamp(c.a, 0.0, 1.0);
}
