shader_type spatial;
render_mode cull_disabled;

// Mesh gộp trên đầu người (scripts/human.gd): mắt, lông mày, tóc, râu (Quaternius UBC) và mũ, một draw call.
// UV2.x = loại: 0 màu trơn (mũ, khăn), 1 tóc vân 1, 2 tóc vân 2, 3 mắt, 4 nón lá. UV2.y = độ nhám.
// COLOR = màu (sRGB) — tóc thì nhân với vân xám của texture.
// (O5b: thay shaders/human_head.gdshader, thêm vân nón lá: UV.x = 0 ở vành → 1 ở chóp, UV.y = góc / 2π.)

uniform sampler2D hair1 : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D hair1_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D hair2 : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D hair2_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D eye : source_color, filter_linear_mipmap;

varying flat int kind;
varying float rough;

void vertex() {
	kind = int(UV2.x + 0.5);
	rough = UV2.y;
}

float h1(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

// Nón lá: lá cọ xếp dọc từ chóp xuống vành (gân lá hướng tâm, mỗi tàu lá sáng tối khác nhau một chút),
// 16 vòng nan tre đồng tâm in bóng qua lá; màu rơm cũ ấm.
vec3 straw(vec3 tint, vec2 uv, bool inside) {
	float t = uv.x;
	float a = uv.y;
	// Tàu lá: 44 dải quanh vòng, lệch nhau một chút; vân gân mảnh trong mỗi dải.
	float sector = a * 44.0 + sin(t * 9.0 + a * 31.0) * 0.08;
	float leaf = h1(floor(sector));
	float vein = abs(fract(a * 220.0 + t * 0.7) - 0.5) * 2.0;
	// Xa thì vạch mảnh nhỏ hơn điểm ảnh: mờ dần thay vì nhấp nháy.
	float fv = 1.0 - smoothstep(0.25, 0.6, fwidth(a * 220.0));
	float fr = 1.0 - smoothstep(0.2, 0.5, fwidth(t * 16.0));
	float edge = smoothstep(0.0, 0.06, 1.0 - abs(fract(sector) - 0.5) * 2.0);   // mép chồng giữa hai tàu lá
	// Vòng nan: vạch tối mảnh, cách đều theo bán kính (vành → chóp).
	float rr = fract(t * 16.0);
	float rline = 1.0 - smoothstep(0.035, 0.09, min(rr, 1.0 - rr));   // 1 ở đúng vòng nan
	vec3 c = tint * vec3(0.86, 0.76, 0.58);                            // rơm cũ, ấm hơn
	c *= 0.86 + 0.20 * leaf;
	c *= 1.0 - 0.07 * fv * (1.0 - vein);
	c *= mix(0.88, 1.0, edge);
	c *= 1.0 - rline * fr * (inside ? 0.45 : 0.28);
	// Gần chóp lá dày, sẫm hơn một chút; mép vành có viền cuộn sẫm.
	c *= mix(1.0, 0.85, smoothstep(0.75, 1.0, t));
	c *= mix(0.75, 1.0, smoothstep(0.0, 0.03, t));
	return inside ? c * 0.8 : c;
}

void fragment() {
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	vec3 nm = vec3(0.5, 0.5, 1.0);
	vec3 alb = tint;
	float spec = 0.35;
	if (kind == 3) {
		alb = texture(eye, UV).rgb;
		spec = 0.6;
	} else if (kind == 2) {
		alb = tint * texture(hair2, UV).rgb * 1.6;
		nm = texture(hair2_n, UV).rgb;
		spec = 0.4;
	} else if (kind == 4) {
		alb = straw(tint, UV, !FRONT_FACING);
		spec = 0.25;
	} else if (kind == 1) {
		alb = tint * texture(hair1, UV).rgb * 1.6;
		nm = texture(hair1_n, UV).rgb;
		spec = 0.4;
	}
	ALBEDO = alb;
	ROUGHNESS = rough;
	SPECULAR = spec;
	NORMAL_MAP = nm;
}
