shader_type spatial;
render_mode cull_back;

// Thân người (scripts/human_body.gd): da ảnh chụp của Quaternius UBC, quần áo tô lên theo vùng cơ thể.
// Dáng vải rộng (tay áo, thân áo rủ, ống quần, gấu) đã dời sẵn vào đỉnh mesh (scripts/human_cloth.gd) nên vertex()
// không làm gì; ở đây chỉ chọn màu / vật liệu theo vùng.
// CUSTOM0.xyz = toạ độ đỉnh lúc đứng nghỉ CHƯA dời (tư thế chữ T, mặt nhìn +Z): vùng áo / quần / ủng tính theo đó
// nên đường nối sắc từng điểm ảnh, không phụ thuộc lưới. CUSTOM0.w = độ "lòng vải" (mặt gấu lượn vào trong: tô tối).
// Màu quần áo đặt riêng từng người (instance uniform, đã đổi sang tuyến tính bên GDScript).

uniform sampler2D skin_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_rough : hint_default_white, filter_linear_mipmap;

// Mốc cơ thể theo giới (đặt từ human_body.gd / human_cloth.gd).
uniform float waist = 1.02;       // mép dưới thắt lưng
uniform float sash_h = 0.105;     // bề cao thắt lưng
uniform float hem = 0.92;         // vạt áo (dưới đó là quần)
uniform float collar = 1.51;      // chân cổ
uniform float shoulder_x = 0.18;  // từ đây ra ngoài (và cao hơn armpit_y) là tay
uniform float armpit_y = 1.28;
uniform float elbow_x = 0.46;
uniform float wrist_x = 0.69;
uniform float sleeve_long = 0.68;  // hết tay áo dài / ngắn (kể cả dải miệng tay lượn vào)
uniform float sleeve_short = 0.35;
uniform float knee = 0.54;
uniform float ankle = 0.09;
uniform float shoe_top = 0.13;

instance uniform vec3 c_shirt = vec3(0.8);
instance uniform vec4 c_vest = vec4(0.0);       // a > 0.5: có áo ghi-lê
instance uniform vec3 c_sash = vec3(0.3);
instance uniform vec3 c_trousers = vec3(0.2);
instance uniform vec3 c_boots = vec3(0.05);
instance uniform vec3 skin_mul = vec3(1.0);     // chỉnh tông da trong cùng một texture
// x: 1 tay áo dài / 0 tay ngắn; y: 1 ủng cao; z: 1 hở cổ chữ V; w: 1 có thắt lưng
instance uniform vec4 cut = vec4(1.0, 0.0, 0.0, 1.0);
instance uniform float wound = 0.0;             // 0 lành lặn .. 1 gần chết

varying vec3 rp;
varying float inner;

// 0 da, 1 áo, 2 ghi-lê, 3 thắt lưng, 4 quần, 5 ủng / giày.
int region(vec3 p) {
	float ax = abs(p.x);
	if (ax > shoulder_x && p.y > armpit_y) {
		if (ax > wrist_x) return 0;
		float sleeve = cut.x > 0.5 ? sleeve_long : sleeve_short;
		return ax < sleeve ? 1 : 0;
	}
	float boot_top = cut.y > 0.5 ? knee - 0.07 : shoe_top;
	if (p.y < boot_top) return 5;
	if (p.y < hem) return 4;
	if (cut.w > 0.5 && p.y > waist && p.y < waist + sash_h) return 3;
	// Cổ áo: sau gáy cao hơn, phía trước khoét xuống.
	float neck = collar + 0.01 - max(p.z, 0.0) * 0.35 + max(-p.z, 0.0) * 0.1;
	if (p.y > neck) return 0;
	if (c_vest.a > 0.5 && p.y > waist) {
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

void vertex() {
	rp = CUSTOM0.xyz;
	inner = CUSTOM0.w;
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

// Một vết chém: c = tâm (x, y), mặt trước / sau (side), a = góc nghiêng, k = độ nặng 0..1.
// Trả về x = lõi vết rách, y = máu thấm và chảy xuống quanh đó.
vec2 slash(vec3 p, vec2 c, float side, float a, float k) {
	if (k <= 0.0 || p.z * side < 0.0) return vec2(0.0);
	vec2 d = p.xy - c;
	vec2 u = vec2(cos(a), sin(a));
	float along = dot(d, u);
	float across = dot(d, vec2(-u.y, u.x));
	float jag = (vnoise(p.xy * 90.0) - 0.5) * 0.012;
	float len = 0.035 + 0.055 * k;
	float core = (1.0 - smoothstep(0.55, 1.0, length(vec2(along / len, (across + jag) / (0.005 + 0.010 * k)))));
	float blot = 1.0 - smoothstep(0.45, 1.0, length(d + jag * 3.0) / (0.04 + 0.11 * k) + (vnoise(p.xy * 38.0) - 0.5) * 0.7);
	// Máu chảy thành vệt xuống dưới.
	float below = c.y - p.y;
	float drip = step(0.0, below) * (1.0 - smoothstep(0.04, 0.06 + 0.30 * k, below))
		* (1.0 - smoothstep(0.004, 0.011, abs(d.x + (vnoise(vec2(p.y * 30.0, c.x * 50.0)) - 0.5) * 0.03)));
	return vec2(core, max(blot, drip));
}

vec2 wounds(vec3 p) {
	// Vết sau xuất hiện khi mất máu thêm; vết cũ to dần.
	vec2 w = slash(p, vec2(0.07, 1.36), 1.0, -0.7, (wound - 0.08) * 1.6);
	w = max(w, slash(p, vec2(0.36, 1.42), 1.0, 1.2, (wound - 0.18) * 1.6));
	w = max(w, slash(p, vec2(-0.11, 0.76), 1.0, 0.5, (wound - 0.30) * 1.7));
	w = max(w, slash(p, vec2(-0.05, 1.10), 1.0, 0.2, (wound - 0.42) * 1.9));
	w = max(w, slash(p, vec2(0.03, 1.30), -1.0, 0.9, (wound - 0.35) * 1.6));
	w = max(w, slash(p, vec2(-0.56, 1.41), 1.0, -0.3, (wound - 0.55) * 2.2));
	w = max(w, slash(p, vec2(0.035, 1.675), 1.0, -1.1, (wound - 0.62) * 2.2));
	w = max(w, slash(p, vec2(0.12, 0.42), 1.0, 1.0, (wound - 0.72) * 3.0));
	return w;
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
		// Nếp vải: vệt dài dọc theo chi / thân (vải rủ), nhiễu thưa; không lấy vân cơ của da nữa.
		float ax = abs(rp.x);
		bool arm = ax > shoulder_x && rp.y > armpit_y;
		vec2 q = arm ? vec2(rp.y * 26.0 + rp.z * 20.0, ax * 5.0) : vec2(ax * 22.0 + rp.z * 16.0, rp.y * 3.5);
		float folds = vnoise(q) * 0.6 + vnoise(q * 2.3 + 7.0) * 0.4;
		c *= 0.88 + 0.18 * folds;
		// Mép thắt lưng.
		if (r == 3) {
			c *= mix(0.75, 1.0, smoothstep(0.0, 0.008, min(rp.y - waist, waist + sash_h - rp.y)));
		}
		// Lòng vải ở gấu áo, miệng tay, gấu quần, miệng ủng.
		c *= 1.0 - 0.6 * smoothstep(0.0, 1.0, inner);
		ALBEDO = c;
		vec3 fold_n = vec3(0.5 + (vnoise(q + 3.1) - 0.5) * 0.3, 0.5 + (folds - 0.5) * 0.3, 1.0);
		NORMAL_MAP = r == 5 ? vec3(0.5, 0.5, 1.0) : fold_n;
		ROUGHNESS = r == 5 ? 0.5 : (r == 2 ? 0.8 : 0.93);
		SPECULAR = r == 5 ? 0.45 : 0.22;
	}
	if (wound > 0.01) {
		vec2 w = wounds(rp);
		// Máu thấm: đỏ sẫm, ướt; lõi vết rách gần đen.
		ALBEDO = mix(ALBEDO, vec3(0.16, 0.004, 0.002), w.y * 0.88);
		ALBEDO = mix(ALBEDO, vec3(0.035, 0.0, 0.0), w.x);
		ROUGHNESS = mix(ROUGHNESS, 0.28, max(w.x, w.y));
		// Đuối sức thì da tái đi.
		if (r == 0) ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.3, 0.5, 0.2))) * vec3(0.95, 1.0, 1.02), max(wound - 0.55, 0.0) * 0.7);
	}
}
