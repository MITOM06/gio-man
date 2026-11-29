shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Chi tiết tàu (cột, lan can, giá súng, đồ đạc): màu theo đỉnh. Màu gỗ thì phủ vân ảnh chụp và gờ thớ,
// màu sắt sẫm thì thành kim loại có vệt gỉ, màu đồng / vàng thì bóng.
// Toạ độ theo con tàu nên vân không trôi khi tàu chạy.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 lpos;
varying vec3 lnrm;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float mx = max(c.r, max(c.g, c.b));
	float iron = step(mx, 0.17) * step(abs(c.r - c.b), 0.025);
	float brass = step(0.6, c.r) * step(0.45, c.g) * step(c.g, 0.72) * step(c.b, 0.28);

	// Chiếu theo trục pháp tuyến trội nhất; mặt đứng thì thớ gỗ chạy dọc.
	vec3 an = abs(lnrm);
	vec2 uv = an.y > 0.7 ? lpos.xz : (an.x > an.z ? lpos.yz : lpos.yx);
	vec3 d = texture(grain, uv * vec2(0.45, 1.1)).rgb / 0.82;
	float n = texture(noise, uv * 0.6).r;

	vec3 wood = c * mix(vec3(1.0), d, 0.85);
	vec3 metal = c * mix(0.85, 1.45, n);
	metal = mix(metal, vec3(0.24, 0.12, 0.06), smoothstep(0.62, 0.82, n) * 0.5);
	vec3 gold = c * mix(0.82, 1.15, n);
	vec3 col = mix(mix(wood, metal, iron), gold, brass);

	ALBEDO = pow(max(col, vec3(0.0)), vec3(2.2));
	ROUGHNESS = mix(mix(0.82, mix(0.38, 0.75, n), iron), 0.34, brass);
	METALLIC = iron * 0.55 + brass * 0.8;
	SPECULAR = 0.4;
	NORMAL_MAP = texture(grain_n, uv * vec2(0.45, 1.1)).rgb;
	NORMAL_MAP_DEPTH = (1.0 - iron) * (1.0 - brass) * 0.9;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
