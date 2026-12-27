shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;

// Lớp phủ xác tàu, công trình chìm (material_overlay): sinh vật bám thật (assets/sea/phu_*) loang lổ theo toạ độ thế giới,
// mặt ngửa đọng bùn cát, mặt úp nhiều bọt biển đỏ sẫm. moss_color / moss_dark chỉ còn kéo nhẹ sắc chung.
#include "res://shaders/sea_light.gdshaderinc"
#include "res://shaders/sea_growth.gdshaderinc"

uniform vec3 moss_color : source_color = vec3(0.30, 0.32, 0.20);
uniform vec3 moss_dark : source_color = vec3(0.12, 0.15, 0.11);
uniform float film = 0.28;           // màng tảo mỏng phủ đều
uniform float amount = 0.8;          // độ kín của lớp bám

varying vec3 wpos;
varying vec3 wn0;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn0 = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n0 = normalize(wn0);
	vec3 an = pow(abs(n0), vec3(5.0));
	an /= an.x + an.y + an.z;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float dep = -wpos.y;
	float big = texture(noise_a, wpos.xz * 0.045 + wpos.y * 0.031).r;
	float mid = texture(noise_a, wpos.xz * 0.21 + wpos.y * 0.17).r;
	vec4 a = vec4(0.0);
	vec3 q = vec3(0.0);
	float s = 0.46;
	if (an.x > 0.10) { a += texture(phu_c, wpos.zy * s) * an.x; vec2 n = texture(phu_n, wpos.zy * s).xy - 0.5; q += vec3(0.0, n.y, n.x) * an.x; }
	if (an.y > 0.10) { a += texture(phu_c, wpos.xz * s) * an.y; vec2 n = texture(phu_n, wpos.xz * s).xy - 0.5; q += vec3(n.x, 0.0, -n.y) * an.y; }
	if (an.z > 0.10) { a += texture(phu_c, wpos.xy * s) * an.z; vec2 n = texture(phu_n, wpos.xy * s).xy - 0.5; q += vec3(n.x, n.y, 0.0) * an.z; }
	a /= max(dot(step(0.10, an), an), 0.2);
	float m = smoothstep(0.34, 0.66, amount * (0.62 + 0.45 * big + 0.35 * (mid - 0.5)) + (a.a - 0.5) * 0.55);
	vec3 c = a.rgb;
	float dark = 1.0 - smoothstep(-0.2, 0.35, n0.y);
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.55, 0.82, 0.80), dark * 0.45);
	vec3 thin = mix(moss_dark, moss_color, mid) * 0.35;
	float al = max(film, m * 0.94);
	c = mix(thin, c, m * 0.94 / max(al, 0.01) * step(0.001, m));
	float si = silt * smoothstep(0.62, 0.92, n0.y + (mid - 0.5) * 0.35);
	c = mix(c, silt_col * (0.75 + 0.5 * mid), si * 0.8);
	al = max(al, si * 0.8);
	vec3 wn = normalize(n0 + q * 2.0 * m);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = sea_light(c, wpos, wn.y, dist);
	ROUGHNESS = 1.0;
	ALPHA = clamp(al, 0.0, 0.96) * smoothstep(-0.2, 0.8, dep);
	if (CAMERA_POSITION_WORLD.y > 0.4 && wpos.y < -0.5) {
		// Nhìn từ trên tàu xuống: lớp phủ này vẽ sau mặt biển nên phải tự chìm vào màu nước, chỉ còn bóng mờ dưới sâu.
		vec3 to = wpos - CAMERA_POSITION_WORLD;
		float path = -wpos.y * length(to) / max(-to.y, 0.5);
		ALBEDO = mix(vec3(0.0, 0.012, 0.020), c, exp(-path * 0.16));
		ALPHA = 0.80 * exp(-path * 0.018);
	}
}
