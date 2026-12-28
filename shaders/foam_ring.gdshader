shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, shadows_disabled, specular_disabled;

// Vũng bọt + vành sóng loang trên mặt nước chỗ đạn rơi. Mặt phẳng 2x2, t: 0 -> 1.
instance uniform float t = 0.0;
instance uniform float seed = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
#include "res://shaders/hull_cut.gdshaderinc"

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (in_hull(wpos)) {
		discard;
	}
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float n = texture(noise, p * 0.9 + vec2(seed, t * 0.15)).r;
	float ring = exp(-pow((r - 0.82 + (n - 0.5) * 0.2) / 0.09, 2.0));
	float pool = (1.0 - smoothstep(0.2, 0.7, r)) * smoothstep(0.3 + t * 0.45, 0.7 + t * 0.3, n);
	ALBEDO = vec3(0.92, 0.96, 0.98);
	ROUGHNESS = 1.0;
	ALPHA = clamp((ring * 0.7 * smoothstep(0.25, 0.65, n) + pool) * (1.0 - smoothstep(0.45, 1.0, t)) * step(r, 1.0), 0.0, 0.95);
}
