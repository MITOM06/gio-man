shader_type spatial;
render_mode cull_disabled;

// Đàn cá biển khơi (scripts/sea_fauna.gd School): cả đàn bơi bằng GPU, mỗi cá một instance.
// Đường bơi viết y hệt trong School.fish_pos() (bài thử daybien dùng bản đó), sửa bên này phải sửa bên kia.
// INSTANCE_CUSTOM = bốn số ngẫu nhiên 0..1 của từng con; COLOR = màu con cá, a = cỡ.
uniform float clock = 0.0;          // giây bơi cộng dồn (script tăng nhanh khi đàn hoảng)
uniform int stream = 0;             // 0 = quẩn quanh rạn, 1 = cả đàn trôi cùng hướng
uniform float radius = 4.0;
uniform float height = 1.5;
uniform float swim_speed = 1.0;
uniform float fish_size = 0.3;
uniform float low = -50.0;          // không con nào thấp hơn (đáy và đỉnh đá trong vòng đàn), toạ độ world
uniform float high = -1.6;          // không con nào cao hơn
uniform vec2 heading = vec2(0.0, 1.0);
uniform float curve = 0.0;          // độ cong đường bơi (1/m): con đi sau theo vòng cua
uniform vec4 threat[4];             // xyz = kẻ săn / người lặn (world), w = tầm né (0 = tắt)
uniform vec4 avoid_box = vec4(0.0); // thân tàu nổi: (tâm x, y, z, yaw)
uniform vec4 avoid_half = vec4(0.0);
uniform float panic = 0.0;

#include "res://shaders/sea_light.gdshaderinc"
#include "res://shaders/fish_skin.gdshaderinc"

varying vec3 tint;
varying vec3 wpos;

void vertex() {
	vec4 u = INSTANCE_CUSTOM;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 c;
	vec3 fwd;
	float size = fish_size * mix(0.75, 1.25, COLOR.a);
	float beat;
	if (stream == 1) {
		float s = (u.x - 0.5) * 2.0 * radius + sin(clock * 0.37 + u.y * 40.0) * 0.4;
		float wide = radius * 0.5 * sqrt(max(0.05, 1.0 - pow(abs(u.x - 0.5) * 2.0, 2.0)));
		float side = (u.y - 0.5) * 2.0 * wide + sin(clock * 0.51 + u.x * 50.0) * 0.25;
		float a = curve * s;
		vec2 p = abs(curve) > 0.001 ? vec2((1.0 - cos(a)) / curve, sin(a) / curve) : vec2(0.0, s);
		vec2 f = vec2(sin(a), cos(a));
		p += vec2(f.y, -f.x) * side;
		vec2 r = vec2(heading.y, -heading.x);
		c = vec3(r.x * p.x + heading.x * p.y, (u.z - 0.5) * height + sin(clock * 0.6 + u.w * 30.0) * 0.12, r.y * p.x + heading.y * p.y);
		vec2 g = r * f.x + heading * f.y;
		fwd = normalize(vec3(g.x, 0.05 * cos(clock * 0.6 + u.w * 30.0), g.y));
		beat = clock * swim_speed * 6.0 / (fish_size + 0.25);
	} else {
		float ph = u.x * 6.2832;
		float rc = radius * 0.62 * sqrt(u.y);
		float lr = radius * 0.38 * mix(0.5, 1.0, u.z);
		float dir = u.x > 0.5 ? 1.0 : -1.0;
		float a = u.w * 6.2832 + dir * clock * swim_speed * mix(0.7, 1.3, u.z) / lr;
		c = vec3(cos(ph) * rc + cos(a) * lr, (u.w - 0.5) * height + sin(a * 2.0 + ph) * 0.12, sin(ph) * rc + sin(a) * lr * 0.7);
		fwd = normalize(vec3(-sin(a) * dir, 0.08 * cos(a * 2.0 + ph), cos(a) * 0.7 * dir));
		beat = clock * swim_speed * 6.0 / (fish_size + 0.25);
	}
	vec3 w = o + c;
	vec3 flee = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		if (threat[i].w > 0.0) {
			vec3 d = w - threat[i].xyz;
			d.y *= 0.6;
			float L = max(length(d), 0.05);
			if (L < threat[i].w) {
				vec3 push = d / L * threat[i].w * 0.55 * (1.0 - L / threat[i].w);
				w += push;
				flee += push;
			}
		}
	}
	if (avoid_half.w > 0.5) {
		vec3 d2 = w - avoid_box.xyz;
		float cy = cos(avoid_box.w);
		float sy = sin(avoid_box.w);
		vec2 ax = vec2(cy, -sy);
		vec2 az = vec2(sy, cy);
		vec3 l = vec3(dot(d2.xz, ax), d2.y, dot(d2.xz, az));
		vec3 pen = avoid_half.xyz - abs(l);
		if (pen.x > 0.0 && pen.y > 0.0 && pen.z > 0.0) {
			if (pen.y < pen.x || l.y < -avoid_half.y * 0.3) {
				w.y -= avoid_half.y + l.y;
			} else {
				w.xz += ax * sign(l.x) * pen.x;
			}
		}
	}
	float half_h = size * 0.5;
	w.y = clamp(w.y, low + half_h, max(high, low + half_h));
	float fk = min(1.0, length(flee) * 0.6);
	fwd = normalize(mix(fwd, normalize(flee + fwd * 0.01), fk * 0.8));
	fwd.y = clamp(fwd.y, -0.5, 0.5);
	fwd = normalize(fwd);

	vec3 right = normalize(vec3(fwd.z, 0.0, -fwd.x));
	vec3 up = cross(fwd, right);
	vec3 v = VERTEX * size;
	float t = clamp(0.5 - VERTEX.z, 0.0, 1.1);
	v.x += sin(beat + u.x * 30.0 - t * 4.5) * (0.02 + 0.13 * t * t) * (1.0 + panic * 0.6 + fk * 0.5) * size;
	wpos = w + right * v.x + up * v.y + fwd * v.z;
	VERTEX = wpos - o;
	NORMAL = normalize(right * NORMAL.x + up * NORMAL.y + fwd * NORMAL.z);
	tint = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float emit;
	vec3 c = fish_skin(tint, UV, UV2, emit);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	ALBEDO = sea_light(c, wpos, up, length(wpos - CAMERA_POSITION_WORLD));
	ROUGHNESS = mix(0.6, 0.28, shine);
	METALLIC = shine * 0.5;
	SPECULAR = 0.5;
	if (glow > 0.0) {
		EMISSION = col_b * emit * glow;
	}
}
