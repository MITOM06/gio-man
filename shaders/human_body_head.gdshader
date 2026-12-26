shader_type spatial;
render_mode cull_disabled;

// Mesh gộp trên đầu người (scripts/human.gd): mắt, lông mày, tóc, râu (Quaternius UBC) và mũ, một draw call.
// UV2.x = loại: 0 màu trơn (mũ, khăn), 1 tóc vân 1, 2 tóc vân 2, 3 mắt, 4 mũ rơm. UV2.y = độ nhám.
// COLOR = màu (sRGB) — tóc thì nhân với vân xám của texture.
// (O5b: thay shaders/human_head.gdshader, AH15: vân mũ rơm bện: UV.x = 0 ở mép vành → 1 ở đỉnh, UV.y = góc / 2π.)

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

// Mũ rơm bện: dải rơm tết khâu xoáy thành 26 vòng đồng tâm, mỗi vòng có vân bện chéo so le, đường khâu tối mảnh.
vec3 straw(vec3 tint, vec2 uv, bool inside) {
	float ring = uv.x * 26.0;
	float row = floor(ring);
	float f = fract(ring);
	float dir = mod(row, 2.0) * 2.0 - 1.0;
	float st = uv.y * 130.0 + (f - 0.5) * 1.3 * dir;
	float plait = abs(fract(st) - 0.5) * 2.0;
	// Xa thì vạch mảnh nhỏ hơn điểm ảnh: mờ dần thay vì nhấp nháy.
	float fv = 1.0 - smoothstep(0.25, 0.6, fwidth(uv.y * 130.0));
	float fr = 1.0 - smoothstep(0.25, 0.6, fwidth(ring));
	float seam = 1.0 - smoothstep(0.06, 0.2, min(f, 1.0 - f));
	vec3 c = tint * vec3(1.02, 0.92, 0.72);
	c *= 0.90 + 0.14 * h1(row);
	c *= 1.0 - 0.20 * fv * (1.0 - smoothstep(0.1, 0.6, plait));
	c *= 0.96 + 0.08 * h1(floor(st) + row * 7.0) * fv;
	c *= 1.0 - seam * fr * 0.30;
	c *= mix(0.72, 1.0, smoothstep(0.0, 0.025, uv.x));   // viền mép vành sẫm hơn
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
