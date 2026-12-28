shader_type spatial;
// Mảng nằm sát mặt sóng (scripts/sea_patch.gd): vũng máu loang (shape 0), bóng cá đang lặn (shape 1 thon, 2 cánh đuối).
// Cao độ tính bằng đúng công thức sóng của ocean.gdshader / waves.gd nên luôn bám mặt nước.
render_mode cull_disabled, depth_draw_never, blend_mix, shadows_disabled, specular_disabled;

#include "res://shaders/song_goc.gdshaderinc"
uniform int shape = 0;
uniform vec4 tint : source_color = vec4(0.32, 0.015, 0.012, 0.8);
uniform float seed = 0.0;
uniform float lift = 0.07;
uniform float sway = 0.0;            // bóng cá: đuôi vẫy
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
#include "res://shaders/hull_cut.gdshaderinc"

varying vec3 wpos;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wp.y = sea_height(wp.xz) + lift;
	wpos = wp;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	if (in_hull(wpos)) {
		discard;
	}
	vec2 p = UV * 2.0 - 1.0;            // x ngang thân, y dọc thân (y = +1 là đầu cá)
	float a = 0.0;
	if (shape == 0) {
		float n = texture(noise, p * 0.35 + vec2(seed, wave_time * 0.006)).r;
		float n2 = texture(noise, p * 1.1 + vec2(-seed, wave_time * 0.011)).r;
		float r = length(p) + (n - 0.5) * 0.75 + (n2 - 0.5) * 0.25;
		a = (1.0 - smoothstep(0.35, 0.85, r)) * (0.65 + 0.35 * smoothstep(0.3, 0.7, n2));
		a *= 1.0 - smoothstep(0.8, 1.0, length(p));
	} else if (shape == 1) {
		float s = (1.0 - p.y) * 0.5;       // 0 mõm .. 1 đuôi
		float x = p.x + sin(wave_time * 3.0 - s * 4.0) * sway * s * s;
		float w = 0.62 * pow(clamp(sin(3.1416 * pow(clamp(s, 0.0, 1.0), 0.62)), 0.0, 1.0), 0.8) + 0.05;
		w += 0.75 * smoothstep(0.86, 0.97, s) * (1.0 - smoothstep(0.97, 1.0, s));     // vây đuôi
		w += 0.55 * smoothstep(0.24, 0.34, s) * (1.0 - smoothstep(0.34, 0.46, s));    // vây ngực
		a = 1.0 - smoothstep(w * 0.45, w * 1.05, abs(x));
		a *= smoothstep(0.0, 0.06, s) * (1.0 - smoothstep(0.96, 1.0, s));
	} else {
		float x = abs(p.x);
		float mid = 0.25 - x * 0.45;
		float half_l = 0.42 * (1.0 - x * 0.92);
		a = 1.0 - smoothstep(half_l * 0.5, half_l * 1.1, abs(p.y - mid));
		a = max(a, (1.0 - smoothstep(0.01, 0.05, x)) * step(p.y, 0.0) * step(-0.95, p.y) * 0.7);
		a *= 1.0 - smoothstep(0.85, 1.0, x);
	}
	ALBEDO = tint.rgb;
	ROUGHNESS = 1.0;
	ALPHA = clamp(a * tint.a, 0.0, 1.0);
}
