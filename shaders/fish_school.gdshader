shader_type spatial;
render_mode cull_disabled;

// Cả đàn cá bơi bằng GPU: mỗi cá là một instance của MultiMesh đặt tại tâm đàn,
// quỹ đạo tính từ INSTANCE_CUSTOM = (pha, bán kính 0..1, tốc độ 0..1, độ cao 0..1). COLOR.a = cỡ cá 0..1.
uniform float radius = 6.0;
uniform float height = 2.0;
uniform float swim_speed = 1.6;
uniform float fish_size = 0.35;

// Vật cản (xác tàu): hộp định hướng trong mặt phẳng ngang, toạ độ world.
// avoid_box = (tâm x, tâm y, tâm z, góc yaw); avoid_half = (nửa rộng x, nửa cao y, nửa dài z, bật 0/1).
uniform vec4 avoid_box = vec4(0.0);
uniform vec4 avoid_half = vec4(0.0);

varying vec3 tint;
varying vec3 wpos;

#include "res://shaders/fish_skin.gdshaderinc"
#include "res://shaders/sea_light.gdshaderinc"

void vertex() {
	float ph = INSTANCE_CUSTOM.x * 6.2832;
	float r = radius * mix(0.35, 1.0, INSTANCE_CUSTOM.y);
	float sp = mix(0.7, 1.3, INSTANCE_CUSTOM.z);
	float a = ph + TIME * swim_speed * sp / r;
	float rr = r * (1.0 + 0.16 * sin(a * 3.0 + ph * 5.0));
	vec3 c = vec3(cos(a) * rr, (INSTANCE_CUSTOM.w - 0.5) * height + sin(a * 2.0 + ph * 7.0) * 0.35, sin(a) * rr);
	vec3 fwd = normalize(vec3(-sin(a), 0.12 * cos(a * 2.0 + ph * 7.0), cos(a)));

	// Né xác tàu: cá nào lọt vào hộp thì đẩy ra mặt gần nhất (êm dần ở mép để khỏi giật).
	if (avoid_half.w > 0.5) {
		vec3 wc = (MODEL_MATRIX * vec4(c, 1.0)).xyz;
		vec3 d = wc - avoid_box.xyz;
		float cy = cos(avoid_box.w);
		float sy = sin(avoid_box.w);
		vec2 ax = vec2(cy, -sy);   // trục x cục bộ của xác tàu trên mặt phẳng ngang
		vec2 az = vec2(sy, cy);    // trục z cục bộ (dọc thân)
		float lx = dot(d.xz, ax);
		float lz = dot(d.xz, az);
		vec3 pen = avoid_half.xyz - abs(vec3(lx, d.y, lz));
		if (pen.x > 0.0 && pen.y > 0.0 && pen.z > 0.0) {
			if (pen.y < pen.x && pen.y < pen.z && d.y > 0.0) {
				wc.y += pen.y;
			} else if (pen.x < pen.z) {
				wc.xz += vec2(ax) * sign(lx) * pen.x;
			} else {
				wc.xz += vec2(az) * sign(lz) * pen.z;
			}
			c = (inverse(MODEL_MATRIX) * vec4(wc, 1.0)).xyz;
		}
	}

	vec3 right = normalize(vec3(fwd.z, 0.0, -fwd.x));
	vec3 up = cross(fwd, right);
	vec3 v = VERTEX * fish_size * mix(0.75, 1.3, COLOR.a);
	float tw = clamp(0.45 - VERTEX.z, 0.0, 1.2);
	v.x += sin(TIME * 9.0 * sp + VERTEX.z * 5.0 + ph) * 0.11 * tw * tw * fish_size;
	VERTEX = c + right * v.x + up * v.y + fwd * v.z;
	NORMAL = normalize(right * NORMAL.x + up * NORMAL.y + fwd * NORMAL.z);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float emit;
	vec3 c = fish_skin(tint, UV, UV2, emit);
	float upk = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	ALBEDO = sea_light(c, wpos, upk, length(wpos - CAMERA_POSITION_WORLD));
	ROUGHNESS = mix(0.6, 0.28, shine);
	METALLIC = shine * 0.5;
	SPECULAR = 0.5;
}
