shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, shadows_disabled, ambient_light_disabled, unshaded;

// Bong bóng khí: gần như trong suốt, chỉ sáng ở viền và một chấm nắng phía trên (DiveSite, SiteSign).
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec3 up = (VIEW_MATRIX * vec4(0.25, 0.95, 0.15, 0.0)).xyz;
	float spot = smoothstep(0.90, 0.97, dot(NORMAL, normalize(up + VIEW * 0.6)));
	ALBEDO = mix(vec3(0.42, 0.68, 0.76), vec3(0.92, 0.98, 1.0), max(rim, spot));
	ALPHA = clamp(rim * 0.55 + spot * 0.8 + 0.04, 0.0, 0.85);
}
