shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, shadows_disabled, specular_disabled;

// Cột nước đạn rơi xuống biển: ống hở cao 1 (y -0.5..0.5), chân loe, đỉnh tưa, rã dần thành bụi theo t (0 -> 1).
instance uniform float t = 0.0;
instance uniform float seed = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying float h;
varying float n_h;
varying vec3 wpos;

#include "res://shaders/hull_cut.gdshaderinc"

void vertex() {
	h = VERTEX.y + 0.5;
	float ang = atan(VERTEX.z, VERTEX.x);
	float n = textureLod(noise, vec2(ang / 6.2831853 * 2.0 + seed, h * 0.7 - t * 0.5), 0.0).r;
	// Thân thon giữa, chân loe (bọt trào), đỉnh toè rộng dần khi đổ xuống.
	float r = mix(1.7, 0.6, smoothstep(0.0, 0.3, h)) + smoothstep(0.55, 1.0, h) * (0.2 + t * 1.4);
	VERTEX.xz *= r * (0.65 + n * 0.7);
	VERTEX.y += (n - 0.5) * 0.45 * h;
	n_h = n;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (in_hull(wpos)) {
		discard;
	}
	float n = texture(noise, vec2(UV.x * 3.0 + seed, UV.y * 2.2 + t * 0.9)).r * 0.65
		+ texture(noise, vec2(UV.x * 9.0 - seed, UV.y * 6.0 + t * 1.7)).r * 0.35;
	float er = smoothstep(t * 0.6 + 0.16, t * 0.6 + 0.55, n);
	float top = 1.0 - smoothstep(0.62, 1.05, h + (0.5 - n) * 0.5);
	float side = smoothstep(0.0, 0.55, abs(dot(NORMAL, VIEW)));
	ALBEDO = mix(vec3(0.34, 0.52, 0.6), vec3(0.86, 0.91, 0.94), clamp(h * 0.35 + n * 1.3 - 0.3, 0.0, 1.0));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.65));
	BACKLIGHT = vec3(0.25);
	ROUGHNESS = 1.0;
	ALPHA = clamp(er * top * side * (1.0 - smoothstep(0.7, 1.0, t)) * 0.92, 0.0, 1.0);
}
