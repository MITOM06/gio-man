shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Thân tàu: màu sơn theo đỉnh, vân gỗ ảnh chụp, và mép nước — gỗ ướt sẫm bóng, rêu xanh bám phía dưới.
// Toạ độ y của mesh: 0 là mớn nước.

uniform sampler2D detail : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	vec3 d = texture(detail, UV).rgb;
	float n = texture(noise, vec2(lpos.z * 0.09, lpos.y * 0.21)).r;
	float n2 = texture(noise, vec2(lpos.z * 0.41, lpos.y * 0.55)).r;
	float wet = 1.0 - smoothstep(0.35, 1.35, lpos.y + (n - 0.5) * 1.1);
	float moss = (1.0 - smoothstep(0.10, 0.80, lpos.y + (n2 - 0.5) * 0.9)) * smoothstep(0.25, 0.55, n);
	// Vệt nước chảy và muối đọng dọc mạn.
	float streak = smoothstep(0.55, 0.85, texture(noise, vec2(lpos.z * 0.9, lpos.y * 0.035)).r) * (1.0 - smoothstep(0.5, 3.5, lpos.y));

	vec3 c = COLOR.rgb * (d / 0.82);
	c *= 1.0 - wet * 0.32;
	c = mix(c, c * 1.22 + vec3(0.025), streak * 0.35 * (1.0 - wet));
	c = mix(c, vec3(0.13, 0.19, 0.09) * (0.6 + d.g), moss * 0.8);
	ALBEDO = pow(max(c, vec3(0.0)), vec3(2.2));
	ROUGHNESS = mix(0.82, 0.28, wet * (1.0 - moss));
	SPECULAR = 0.4;
	NORMAL_MAP = texture(detail_n, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
}
