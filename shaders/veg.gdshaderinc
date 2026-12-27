// Dùng chung cho cây, bụi (scripts/veg_lod.gd): đổi mức chi tiết theo khoảng cách, gió.
// Hai mức thay nhau từng cụm lá một (ngưỡng = sắc riêng của cụm), không chấm tan theo điểm ảnh: tán không lộ hoa văn ca-rô.
// Bản gần, bản vừa chỉ có quanh điểm gom lod_c (bán kính lod_r.z, lod_r.w); ngoài đó luôn là ảnh thế xa.

uniform vec3 lod_c = vec3(1e9);                         // tâm lần gom gần nhất
uniform vec4 lod_r = vec4(36.0, 90.0, 46.0, 100.0);     // gần -> vừa, vừa -> ảnh xa, bán kính gom bản gần, bản vừa
uniform float wind = 0.25;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Phần bản gần được vẽ (1 = hết, 0 = nhường bản vừa)
float near_k(vec3 root, vec3 cam) {
	return (1.0 - smoothstep(lod_r.x - 5.0, lod_r.x, distance(root, cam))) * step(distance(root.xz, lod_c.xz), lod_r.z);
}

// Phần bản vừa trở vào (1 = chưa tới tầm ảnh xa)
float mid_k(vec3 root, vec3 cam) {
	return (1.0 - smoothstep(lod_r.y - 7.0, lod_r.y, distance(root, cam))) * step(distance(root.xz, lod_c.xz), lod_r.w);
}

// Gió: cả cây ngả theo cơn, cành đu, lá rung. w = vị trí thế giới, h = cao so gốc (m), k = độ mềm của cành (0 thân, 1 đầu cành)
vec3 sway(vec3 w, vec3 root, float h, float k, float t) {
	float g = 0.45 + 0.55 * sin(t * 0.37 + root.x * 0.013 + root.z * 0.017);      // cơn gió đi qua
	float a = wind * (0.55 + g);
	float ph = root.x * 0.21 + root.z * 0.13;
	vec3 d = vec3(0.86, 0.0, 0.51) * (sin(t * 1.05 + ph) * 0.5 + 0.55) * h * h * 0.0016;
	d += vec3(0.7, 0.35, -0.6) * sin(t * 1.9 + ph + w.x * 0.55 + w.z * 0.4) * k * k * 0.10;
	d += vec3(0.4, 0.5, 0.6) * sin(t * 5.3 + w.x * 2.7 + w.y * 3.1 + w.z * 2.2) * k * 0.020;
	return d * a * 1.6;
}
