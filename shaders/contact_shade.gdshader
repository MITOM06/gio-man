shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Bóng tiếp đất dưới gốc san hô, đá, bọt biển: nước tán xạ hết bóng nắng nên chỉ còn quầng tối mềm sát chân.
// COLOR.r = độ đậm.

void vertex() {
	// Kéo lại gần mắt một gang tay (vẫn đúng chỗ trên màn hình) để không lẫn vào mặt cát gợn.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= max(0.6, 1.0 - 0.12 / max(length(v.xyz), 0.01));
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	if (CAMERA_POSITION_WORLD.y > 0.4) {
		discard;          // vật trong suốt vẽ sau mặt biển: đứng trên tàu sẽ thấy lộ qua nước
	}
	float d = length(UV * 2.0 - 1.0);
	float a = 1.0 - smoothstep(0.42, 1.0, d);
	ALBEDO = vec3(0.010, 0.022, 0.028);
	ALPHA = COLOR.r * a;
}
