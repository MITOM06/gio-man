shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Bọt khí vỡ trên mặt nước: vòng tròn trắng mép dày, trong lòng trong.

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float ring = smoothstep(1.0, 0.86, d) * mix(0.28, 1.0, smoothstep(0.45, 0.85, d));
	ALBEDO = vec3(0.93, 0.97, 1.0);
	ROUGHNESS = 0.25;
	ALPHA = ring * COLOR.a;
}
