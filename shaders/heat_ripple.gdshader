shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

// Sóng xung kích trong không khí: quả cầu trong suốt lớn nhanh, mép bẻ cong hình phía sau (khúc xạ)
// và hơi sáng lên. Chỉ sống ~0.3 giây. t: 0 -> 1.

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
instance uniform float t = 0.0;

void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float band = smoothstep(0.5, 0.85, rim) * (1.0 - smoothstep(0.9, 1.0, rim));
	float k = band * (1.0 - t);
	vec2 off = NORMAL.xy * k * 0.022;
	vec3 bg = texture(screen, SCREEN_UV - off).rgb;
	ALBEDO = bg * (1.0 + k * 0.08);
	ALPHA = clamp(k * 1.6, 0.0, 1.0);
}
