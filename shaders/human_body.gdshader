shader_type spatial;
render_mode cull_back;

// Thân người (scripts/human_body.gd): da ảnh chụp của Quaternius UBC, quần áo phủ lên theo vùng cơ thể.
// CUSTOM0.xyz = toạ độ đỉnh lúc đứng nghỉ (tư thế chữ T, mặt nhìn +Z): vùng áo / quần / ủng tính theo đó
// nên đường nối sắc từng điểm ảnh, không phụ thuộc lưới. Màu quần áo đặt riêng từng người (instance uniform,
// đã đổi sang tuyến tính bên GDScript).

uniform sampler2D skin_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_rough : hint_default_white, filter_linear_mipmap;

// Mốc cơ thể theo giới (đặt từ human_body.gd).
uniform float waist = 1.02;       // mép trên quần
uniform float sash_h = 0.105;     // bề cao thắt lưng
uniform float collar = 1.51;      // chân cổ
uniform float shoulder_x = 0.18;  // từ đây ra ngoài (và cao hơn armpit_y) là tay
uniform float armpit_y = 1.28;
uniform float elbow_x = 0.46;
uniform float wrist_x = 0.69;
uniform float knee = 0.54;
uniform float ankle = 0.09;

instance uniform vec3 c_shirt = vec3(0.8);
instance uniform vec4 c_vest = vec4(0.0);       // a > 0.5: có áo ghi-lê
instance uniform vec3 c_sash = vec3(0.3);
instance uniform vec3 c_trousers = vec3(0.2);
instance uniform vec3 c_boots = vec3(0.05);
instance uniform vec3 skin_mul = vec3(1.0);     // chỉnh tông da trong cùng một texture
instance uniform vec4 cut = vec4(1.0, 0.0, 0.0, 0.0);  // x: 1 tay áo dài / 0 tay ngắn; y: 1 ủng cao; z: 1 hở cổ chữ V

varying vec3 rp;

// 0 da, 1 áo, 2 ghi-lê, 3 thắt lưng, 4 quần, 5 ủng / giày.
int region(vec3 p) {
	float ax = abs(p.x);
	if (ax > shoulder_x && p.y > armpit_y) {
		if (ax > wrist_x) return 0;
		float sleeve = cut.x > 0.5 ? wrist_x - 0.035 : mix(shoulder_x, elbow_x, 0.62);
		return ax < sleeve ? 1 : 0;
	}
	float boot_top = cut.y > 0.5 ? knee - 0.07 : ankle + 0.075;
	if (p.y < boot_top) return 5;
	if (p.y < waist) return 4;
	if (p.y < waist + sash_h) return 3;
	// Cổ áo: sau gáy cao hơn, phía trước khoét xuống.
	float neck = collar + 0.01 - max(p.z, 0.0) * 0.35 + max(-p.z, 0.0) * 0.1;
	if (p.y > neck) return 0;
	if (c_vest.a > 0.5) {
		// Ghi-lê hở ngực chữ V lộ áo trong.
		if (p.z > 0.0 && ax < (p.y - (waist + sash_h + 0.07)) * 0.22) {
			if (cut.z > 0.5 && p.z > 0.0 && ax < (p.y - (collar - 0.16)) * 0.35) return 0;
			return 1;
		}
		return 2;
	}
	if (cut.z > 0.5 && p.z > 0.0 && ax < (p.y - (collar - 0.15)) * 0.3) return 0;
	return 1;
}

float push_of(vec3 p) {
	int r = region(p);
	return r == 0 ? 0.0 : (r == 1 ? 0.009 : (r == 2 ? 0.013 : (r == 3 ? 0.017 : (r == 4 ? 0.014 : 0.016))));
}

void vertex() {
	rp = CUSTOM0.xyz;
	// Vải dày hơn da một chút: phồng ra theo pháp tuyến để không giống sơn lên người.
	// Lấy trung bình quanh điểm (±1,2 cm) để mép áo vuốt thoải, không thành bậc răng cưa theo lưới.
	const float SPAN = 0.012;
	float push = push_of(rp) * 0.4 + (push_of(rp + vec3(SPAN, 0.0, 0.0)) + push_of(rp - vec3(SPAN, 0.0, 0.0))
		+ push_of(rp + vec3(0.0, SPAN, 0.0)) + push_of(rp - vec3(0.0, SPAN, 0.0))) * 0.15;
	VERTEX += NORMAL * push;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	int r = region(rp);
	vec3 skin = texture(skin_albedo, UV).rgb * skin_mul;
	vec3 nm = texture(skin_normal, UV).rgb;
	float rough = texture(skin_rough, UV).r;
	if (r == 0) {
		ALBEDO = skin;
		ROUGHNESS = clamp(rough, 0.35, 1.0);
		SPECULAR = 0.45;
		NORMAL_MAP = nm;
	} else {
		vec3 c = r == 1 ? c_shirt : (r == 2 ? c_vest.rgb : (r == 3 ? c_sash : (r == 4 ? c_trousers : c_boots)));
		// Nếp vải: vệt dọc theo chi + nhiễu thưa, tối dần ở khe (lấy độ tối của da làm AO).
		float ax = abs(rp.x);
		bool arm = ax > shoulder_x && rp.y > armpit_y;
		vec2 q = arm ? vec2(rp.y * 30.0 + rp.z * 20.0, ax * 7.0) : vec2(ax * 26.0 + rp.z * 18.0, rp.y * 6.0);
		float folds = vnoise(q) * 0.6 + vnoise(q * 2.3 + 7.0) * 0.4;
		// Giày / ủng không lấy độ tối của da (lộ kẽ ngón chân vẽ trên texture).
		float ao = r == 5 ? 1.0 : clamp(dot(skin, vec3(0.333)) * 2.2, 0.8, 1.0);
		c *= (0.86 + 0.20 * folds) * mix(1.0, ao, 0.4);
		// Viền gấu: dải tối mảnh ở mép tay áo, cổ áo, mép ủng.
		float edge = 1.0;
		if (arm && r == 1) {
			float sleeve = cut.x > 0.5 ? wrist_x - 0.035 : mix(shoulder_x, elbow_x, 0.62);
			edge = smoothstep(0.0, 0.012, sleeve - ax);
		}
		if (r == 5) {
			float boot_top = cut.y > 0.5 ? knee - 0.07 : ankle + 0.075;
			edge = smoothstep(0.0, 0.015, boot_top - rp.y);
		}
		if (r == 3) {
			edge = smoothstep(0.0, 0.008, min(rp.y - waist, waist + sash_h - rp.y));
		}
		c *= mix(0.72, 1.0, edge);
		ALBEDO = c;
		// Pháp tuyến vải: bớt cơ bắp của da, thêm gợn nếp.
		vec3 flat_n = vec3(0.5, 0.5, 1.0);
		vec3 fold_n = vec3(0.5 + (vnoise(q + 3.1) - 0.5) * 0.35, 0.5 + (folds - 0.5) * 0.35, 1.0);
		NORMAL_MAP = r == 5 ? flat_n : mix(mix(nm, flat_n, 0.7), fold_n, 0.5);
		ROUGHNESS = r == 5 ? 0.55 : (r == 2 ? 0.78 : 0.92);
		SPECULAR = r == 5 ? 0.45 : 0.25;
	}
}
