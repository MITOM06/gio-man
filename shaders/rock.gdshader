shader_type spatial;
render_mode diffuse_burley;

// Đá, vách quét ảnh (assets/nature/rocks, tools/nature/rock.py): pháp tuyến nướng ở không gian vật, sắc kéo về màu đá của đảo,
// rêu ở mặt ngửa, chân dính đất cát, sát mép nước thì ướt, xứ tuyết thì phủ tuyết mặt trên.

#include "res://shaders/ground_tone.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_a : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D det_c : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 avg = vec3(0.08);            // màu trung bình của ảnh
uniform vec3 tone = vec3(0.150, 0.136, 0.115);
uniform float keep = 0.45;                // giữ bao nhiêu sắc riêng của ảnh
uniform float snow = 0.0;

varying vec3 wpos;
varying vec3 onx;
varying vec3 ony;
varying vec3 onz;
varying float hue;
varying float hh;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mat3 m = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	onx = m[0];
	ony = m[1];
	onz = m[2];
	vec2 r = MODEL_MATRIX[3].xz;
	hue = fract(sin(dot(floor(r * 4.0), vec2(12.9898, 78.233))) * 43758.5453);
	hh = wpos.y - MODEL_MATRIX[3].y;
}

void fragment() {
	vec4 t = texture(tex, UV);
	vec3 on = texture(tex_n, UV).xyz * 2.0 - 1.0;
	vec3 wn = normalize(onx * on.x + ony * on.y + onz * on.z);
	float mid = texture(noise_a, wpos.xz * 0.031 + vec2(0.41, 0.17)).r;
	float sm = texture(noise_a, wpos.xz * 0.19 + wpos.y * 0.13).r;
	// Nhìn gần: thêm vân nhỏ chiếu ba mặt
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec3 an = abs(wn);
	vec2 dp = an.y > max(an.x, an.z) ? wpos.xz : (an.x > an.z ? wpos.zy : wpos.xy);
	float det = mix(texture(det_c, dp * 0.9).a, 0.5, smoothstep(6.0, 22.0, dist));
	vec3 c = t.rgb / avg;
	float l = dot(c, vec3(0.3, 0.5, 0.2));
	c = mix(vec3(l), c, keep) * tone * mix(0.80, 1.18, hue) * mix(0.72, 1.28, det);
	float moss = smoothstep(0.35, 0.85, wn.y + (sm - 0.5) * 0.9) * smoothstep(0.44, 0.62, mid * 0.6 + sm * 0.4) * smoothstep(1.5, 4.0, wpos.y) * (1.0 - snow);
	c = mix(c, l * vec3(0.060, 0.070, 0.024), moss * 0.65);
	float foot = 1.0 - smoothstep(0.05, 0.45, hh + (sm - 0.5) * 0.5);
	c *= mix(1.0, 0.72, foot);
	float wet = 1.0 - smoothstep(0.35, 1.3, wpos.y + (sm - 0.5) * 0.9);
	c = mix(c, c * vec3(0.42, 0.44, 0.40), wet);
	float weed = wet * smoothstep(0.1, -0.7, wpos.y + (sm - 0.5) * 0.8);
	c = mix(c, vec3(0.030, 0.036, 0.014), weed * 0.6);
	if (snow > 0.0) {
		float sk = smoothstep(0.45, 0.72, wn.y + (sm - 0.5) * 0.35) * snow;
		c = mix(c, vec3(0.56, 0.605, 0.67), sk);
	}
	ALBEDO = c;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = mix(0.9, 0.38, wet);
	SPECULAR = mix(0.3, 0.5, wet);
}
