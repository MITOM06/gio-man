shader_type spatial;
render_mode cull_disabled;

// Một con vật biển lẻ (scripts/sea_fauna.gd Critter), vị trí do script lo, shader chỉ lo cử động.
// mode 0 cá (uốn ngang, da theo fish_skin), 1 rùa (quạt vây), 2 cá đuối (sóng mép cánh), 3 bạch tuộc (vòi lượn),
// 4 lươn (thân lượn, gốc đứng yên), 5 cua / tôm hùm (chân bước).
// Mode 1..5: COLOR = màu thật (sRGB), UV = (độ xa gốc 0..1 của vây / vòi / chân, lệch pha), UV2.x = nhóm.
uniform int mode = 0;
uniform float phase = 0.0;
uniform float amp = 1.0;
uniform vec3 base : source_color = vec3(0.6, 0.6, 0.6);
uniform vec3 flush : source_color = vec3(0.6, 0.6, 0.6); // bạch tuộc đổi màu
uniform float flush_k = 0.0;
uniform float pose = 0.0;           // bạch tuộc: 0 ngồi, 1 phụt nước (vòi chụm về sau)

#include "res://shaders/sea_light.gdshaderinc"
#include "res://shaders/fish_skin.gdshaderinc"

varying vec3 wpos;
varying vec4 vc;

void vertex() {
	vc = COLOR;
	float w = UV.x;
	if (mode == 0) {
		float t = clamp(0.5 - VERTEX.z, 0.0, 1.1);
		VERTEX.x += sin(phase - t * 4.5) * (0.015 + 0.12 * t * t) * amp;
	} else if (mode == 1) {
		// Vây trước quạt như cánh, vây sau đẩy nhẹ.
		float a = sin(phase - w * 0.9 + UV.y) * amp * w;
		VERTEX.y += a * (UV2.x > 0.5 ? 0.34 : 0.07);
		VERTEX.z -= cos(phase - w * 0.9 + UV.y) * amp * w * (UV2.x > 0.5 ? 0.10 : 0.08);
	} else if (mode == 2) {
		VERTEX.y += sin(phase - VERTEX.z * -5.0 - w * 1.2) * 0.16 * amp * w * w;
		VERTEX.x += UV2.x * sin(phase * 0.5 + VERTEX.z * 4.0) * 0.06 * amp;
	} else if (mode == 3) {
		float s = w * w;
		vec3 v = VERTEX;
		v.y += sin(phase + UV.y * 6.28 - w * 5.0) * 0.07 * s * amp;
		v.xz += vec2(cos(phase * 0.7 + UV.y * 9.0 + w * 4.0), sin(phase * 0.6 + UV.y * 7.0 + w * 4.0)) * 0.05 * s * amp;
		// Phụt nước: vòi duỗi thẳng ra sau (-z), thân nằm ngang.
		vec3 j = vec3(v.x * 0.28, v.y * 0.5 + 0.08, -0.10 - w * 0.95 + sin(phase * 2.0 + UV.y * 6.0) * 0.03 * w);
		VERTEX = mix(v, w > 0.001 ? j : v, pose);
	} else if (mode == 4) {
		VERTEX.x += sin(phase - w * 3.5) * 0.10 * w * amp;
		VERTEX.y += sin(phase * 0.6 - w * 2.0) * 0.06 * w * amp;
	} else {
		VERTEX.y += max(0.0, sin(phase + UV.y * 6.2832)) * 0.05 * w * amp;
		VERTEX.x += cos(phase + UV.y * 6.2832) * 0.035 * w * amp;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float emit = 0.0;
	vec3 c;
	if (mode == 0) {
		c = fish_skin(base, UV, UV2, emit);
	} else {
		c = pow(max(vc.rgb, vec3(0.0)), vec3(2.2));
		c = mix(c, c * 0.5 + flush * 0.6, flush_k * vc.a);
	}
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	ALBEDO = sea_light(c, wpos, up, length(wpos - CAMERA_POSITION_WORLD));
	ROUGHNESS = mode == 0 ? mix(0.6, 0.28, shine) : 0.55;
	METALLIC = mode == 0 ? shine * 0.5 : 0.0;
	SPECULAR = 0.45;
	if (glow > 0.0) {
		EMISSION = mode == 0 ? col_b * emit * glow : c * (1.0 - vc.a) * glow;
	}
}
