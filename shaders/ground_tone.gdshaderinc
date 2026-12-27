// Sắc thảm cỏ theo chỗ đứng, dùng chung cho mặt đất (terrain_material) và cỏ mọc (veg_cover) để cỏ xa tan vào nền không lộ mép.
// Màu tuyến tính, đo theo ảnh chụp đồng cỏ: xanh ô liu trầm, có mảng úa và mảng tươi.

const vec3 MEADOW = vec3(0.078, 0.094, 0.033);
const vec3 MEADOW_DRY = vec3(0.150, 0.122, 0.052);
const vec3 MEADOW_LUSH = vec3(0.050, 0.076, 0.024);
const vec3 GRASS_REF = vec3(0.084, 0.163, 0.036);      // màu đỉnh cỏ gốc (0,32 0,44 0,21) đổi sang tuyến tính

vec3 srgb_lin(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(2.2));
}

// big: nhiễu mảng lớn (~90 m), mid: nhiễu mảng vừa (~20 m). c: màu đỉnh tuyến tính.
vec3 meadow(vec3 c, float big, float mid) {
	vec3 m = mix(MEADOW_LUSH, MEADOW, smoothstep(0.25, 0.55, big));
	m = mix(m, MEADOW_DRY, smoothstep(0.50, 0.82, big * 0.6 + mid * 0.4) * 0.75);
	// Khác biệt của từng vùng (rừng sẫm, đồi khô...) đã nằm trong màu đỉnh: giữ lại ở mức vừa phải.
	vec3 t = clamp(c / GRASS_REF, vec3(0.30), vec3(2.4));
	return m * pow(t, vec3(0.55));
}
