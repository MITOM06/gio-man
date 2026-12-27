shader_type spatial;
render_mode cull_disabled;
// Cờ bay: UV.x = 0 ở sát cột, 1 ở đuôi cờ. Vải len dệt thưa: sáng xuyên qua, có nếp chạy từ cột ra đuôi.

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D cloth_a : repeat_enable, filter_linear_mipmap;
uniform float worn = 0.3;      // sờn, bạc

varying float shade;

float wave(vec2 uv, float seed) {
	return sin(TIME * 6.2 - uv.x * 8.5 + uv.y * 1.7 + seed) * 0.15 + sin(TIME * 9.7 - uv.x * 15.0 - uv.y * 3.1 + seed * 2.0) * 0.05;
}

void vertex() {
	float w = UV.x;
	float seed = MODEL_MATRIX[3].x * 0.13 + MODEL_MATRIX[3].z * 0.09;
	float a = wave(UV, seed) * w;
	float du = (wave(UV + vec2(0.02, 0.0), seed) * (w + 0.02) - a) / 0.02;
	float dv = (wave(UV + vec2(0.0, 0.02), seed) * w - a) / 0.02;
	VERTEX.x += a;
	VERTEX.y += sin(TIME * 4.4 - UV.x * 5.0 + seed) * 0.05 * w - 0.10 * w * w;
	NORMAL = normalize(vec3(1.0, dv * 0.6, -du * 0.45));
	shade = du;
}

void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float g = texture(cloth_a, UV * vec2(5.0, 3.3)).r * 2.0;
	float fray = texture(cloth_a, vec2(UV.y * 1.7, 0.37)).r * 0.5;
	if (UV.x > 1.0 - worn * 0.10 * (0.4 + 1.8 * abs(fract(UV.y * 9.0 + fray) - 0.5) * 2.0)) {
		discard;
	}
	c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), 0.15 + 0.25 * worn) * g * (0.92 - 0.12 * worn);
	// Viền may.
	float hem = step(min(UV.y, 1.0 - UV.y), 0.025);
	ALBEDO = c * (1.0 - 0.25 * hem);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	BACKLIGHT = c * 0.55;
}
