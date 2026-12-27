shader_type spatial;
render_mode cull_disabled;
// Tóc, râu, lông mi: thẻ tóc cắt theo kênh trong suốt, vệt sáng chạy ngang sợi (hai lớp, lệch nhau) như tóc thật.
// UV2.x = lớp ảnh; từ LOP_MI trở lên là lông mi. CUSTOM0.xyz = dời khi nhắm mắt (lông mi), CUSTOM1.xyz = dời khi nói (râu cằm).
uniform sampler2D bang : filter_nearest, repeat_disable;
uniform sampler2DArray toc_anh : filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform float hang = 0.0;
instance uniform float hat = 0.0;
instance uniform float noi = 0.0;
instance uniform float nham_mat = 0.0;
instance uniform float lui = 0.0;
const float LOP_MI = 17.5;

varying vec3 soi;
varying float b_mi;
#include "res://shaders/human_mat.gdshaderinc"
#include "res://shaders/human_lop.gdshaderinc"

void vertex() {
	VERTEX += CUSTOM0.xyz * max(chop(TIME, hat), nham_mat) + CUSTOM1.xyz * noi * mieng(TIME, hat);
	float s = COLOR.a;
	if (s > 0.0) VERTEX += s * vec3(sin(TIME * 1.7 + hat * 9.0) * 0.010, 0.0, sin(TIME * 2.1 + hat * 5.0) * 0.008 - lui * 0.012);
	// Tóc lớp 3; râu rủ trên ngực (dưới cằm) phải nằm ngoài áo.
	POSITION = keo_lop(VERTEX, UV2.x >= LOP_MI ? 0.5 : mix(3.0, 7.0, smoothstep(-0.08, -0.14, VERTEX.y)), MODELVIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec4 t = texture(toc_anh, vec3(UV, floor(UV2.x + 0.5)));
	vec2 px = UV * 1024.0;
	float mip = max(0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))), 0.0);
	ALPHA = clamp(t.a * (UV2.x >= LOP_MI ? 0.8 : 1.0 + mip * 0.28), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.36;
	vec4 c = texelFetch(bang, ivec2(12, int(hang + 0.5)), 0);
	vec3 m = c.rgb * c.rgb * (c.rgb * 0.305306 + 0.682171) + c.rgb * 0.0125;
	b_mi = step(LOP_MI, UV2.x);
	m *= mix(0.50, 1.40, t.r);
	m = mix(m, vec3(0.012, 0.009, 0.007), b_mi);
	// Hướng sợi: chiều V của ảnh tóc.
	vec3 a = dFdx(VERTEX);
	vec3 b = dFdy(VERTEX);
	vec2 u = dFdx(UV);
	vec2 v = dFdy(UV);
	vec3 s = b * u.x - a * v.x;
	soi = dot(s, s) > 1e-24 ? normalize(s) : vec3(0.0, 1.0, 0.0);
	// Mỗi thẻ tóc nằm một hướng: kéo về chiều rủ chung cho vệt sáng liền mảng, không loang từng ô.
	vec3 ru = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	ru -= NORMAL * dot(ru, NORMAL);
	soi = normalize(mix(soi * (dot(soi, ru) < 0.0 ? -1.0 : 1.0), normalize(ru + vec3(1e-4)), 0.65));
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	ALBEDO = m * mix(0.45, 1.0, COLOR.b);
	ROUGHNESS = 0.62;
	SPECULAR = 0.25;
	AO = COLOR.b;
	AO_LIGHT_AFFECT = 0.5;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float d = clamp((nl + 0.35) / 1.82, 0.0, 1.0);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
	if (b_mi < 0.5) {
		vec3 h = normalize(VIEW + LIGHT);
		vec3 t1 = normalize(soi + NORMAL * 0.06);
		vec3 t2 = normalize(soi - NORMAL * 0.12);
		float a = dot(t1, h);
		float b = dot(t2, h);
		float s1 = pow(sqrt(max(1.0 - a * a, 0.0)), 90.0);
		float s2 = pow(sqrt(max(1.0 - b * b, 0.0)), 22.0);
		float k = clamp(nl * 2.0 + 0.3, 0.0, 1.0);
		SPECULAR_LIGHT += (vec3(0.045) * s1 + ALBEDO * 0.32 * s2) * k * ATTENUATION * LIGHT_COLOR / PI * SPECULAR_AMOUNT;
	}
}
