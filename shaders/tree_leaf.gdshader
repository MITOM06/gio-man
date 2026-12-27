shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Tấm lá của cây, bụi (assets/nature/trees, dựng bằng tools/nature/tree.py). Màu đỉnh: r = phần trời thấy được, g = độ mềm của cành, a = sắc riêng.
// lod: 0 bản gần, 1 bản vừa, 2 bản đổ bóng, 3 đứng riêng (không đổi mức).

#include "res://shaders/veg.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_n : filter_linear_mipmap, repeat_disable;
uniform int lod = 3;
uniform vec3 tint = vec3(1.0);
uniform float back = 0.75;
uniform float cov = 0.30;         // bù độ phủ khi mip xa; loài lá li ti để thấp cho tán còn thủng

uniform bool fine = false;         // bản gần lấy hàng ô thứ ba của tấm (cụm to, lá nhỏ hơn) cho lá đúng cỡ trên cây cao

varying float occ;
varying vec4 inst;       // x tuyết, y sắc cây, z úa

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bool drop = false;
	float own = COLOR.a * 0.99;            // ngưỡng riêng của cụm lá: bản gần nhường chỗ cho bản vừa từng cụm một
	if (lod == 0) {
		drop = own >= near_k(root, CAMERA_POSITION_WORLD);
	} else if (lod == 1) {
		drop = own < near_k(root, CAMERA_POSITION_WORLD) || own >= mid_k(root, CAMERA_POSITION_WORLD);
	}
	else if (lod == 2) {
		// Bản đổ bóng: thưa bớt và thu vào một chút, nắng lọt qua tán thành đốm, lá ngoài rìa không tự che mình tối om.
		drop = COLOR.a < 0.52;
		VERTEX = mix(VERTEX, vec3(0.0, VERTEX.y, 0.0), 0.05);
	}
	inst = lod == 3 ? vec4(0.0, hash2(root.xz), 0.2, 0.0) : INSTANCE_CUSTOM;
	inst.w = COLOR.a;
	occ = COLOR.r;
	if (fine) {
		UV.y = (fract(clamp(UV.y * 3.0, 0.0, 2.9999)) + 2.0) / 3.0;
	}
	vec3 d = sway(w, root, max(w.y - root.y, 0.0), COLOR.g, TIME);
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * d);
	if (drop) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec4 t = texture(tex, UV, -0.5);
	float lv = max(textureQueryLod(tex, UV).y - 0.5, 0.0);
	ALPHA = t.a * (1.0 + lv * cov);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	float sky = 0.62 + 0.38 * occ;
	vec3 c = t.rgb * tint;
	// Mỗi cây, mỗi cành một sắc: ngả vàng hay xanh sẫm hơn chút.
	c *= mix(vec3(0.80, 0.90, 0.78), vec3(1.22, 1.06, 0.92), inst.y * 0.65 + inst.w * 0.35);
	c = mix(c, dot(c, vec3(0.35, 0.5, 0.15)) * vec3(1.75, 1.15, 0.45), inst.z * inst.w * 0.6);
	vec3 nm = texture(tex_n, UV).xyz * 2.0 - 1.0;
	// Pháp tuyến theo khối tán (đỉnh) cộng nghiêng từng lá (ảnh). Mặt sau tấm lá sáng như mặt trước.
	vec3 N = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(N + (TANGENT * nm.x + BINORMAL * nm.y) * 0.75);
	if (inst.x > 0.0) {
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		float s = smoothstep(0.35, 0.75, wn.y * 0.7 + occ * 0.5 + (dot(t.rgb, vec3(1.0)) - 0.12) * 0.8) * inst.x;
		c = mix(c, vec3(0.62, 0.66, 0.73), s);
	}
	ALBEDO = c * sky;
	ROUGHNESS = 0.68;
	SPECULAR = 0.28;
	AO = 0.62 + 0.38 * occ;
	AO_LIGHT_AFFECT = 0.2;
}

// Lá mỏng: nắng xuyên từ mặt sau làm lá hừng vàng xanh. Bóng của chính tán cây chỉ chặn một phần phần xuyên này
// (nắng tán xạ qua nhiều lớp lá), nên tán nhìn ngược nắng không thành khối đen.
void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 e = LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += e * ATTENUATION * clamp(nl * 0.88 + 0.12, 0.0, 1.0);
	float tr = LIGHT_IS_DIRECTIONAL ? mix(0.20 * occ, 1.0, ATTENUATION) : ATTENUATION;
	DIFFUSE_LIGHT += e * tr * (0.30 + 0.70 * clamp(-nl, 0.0, 1.0)) * vec3(0.95, 1.05, 0.40) * back;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += e * ATTENUATION * pow(clamp(dot(NORMAL, h), 0.0, 1.0), 18.0) * 0.055 * step(0.0, nl);
}
