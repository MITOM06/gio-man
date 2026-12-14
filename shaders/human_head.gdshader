shader_type spatial;
render_mode cull_disabled;

// Mesh gộp trên đầu người (scripts/human.gd): mắt, lông mày, tóc, râu (Quaternius UBC) và mũ, một draw call.
// UV2.x = loại: 0 màu trơn (mũ, khăn), 1 tóc vân 1, 2 tóc vân 2, 3 mắt. UV2.y = độ nhám.
// COLOR = màu (sRGB) — tóc thì nhân với vân xám của texture.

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
