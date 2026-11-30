shader_type spatial;
render_mode cull_disabled;

// Thú trên đảo (scripts/animal.gd): một mesh, các bộ phận cử động bằng vertex shader cho nhẹ CPU.
// UV2.x = bộ phận: 0 thân, 1..4 chân (trước trái, trước phải, sau trái, sau phải), 5 đầu, 6 đuôi ngắn (vẫy),
//         7 thân rắn (uốn sóng), 8 đuôi dài cá sấu (quẫy ngang).
// UV = điểm xoay của bộ phận (y, z) trong toạ độ cục bộ. COLOR = màu (sRGB).
uniform float phase = 0.0;      // nhịp bước chân (radian), script tăng theo tốc độ
uniform float stride = 0.0;     // 0..1 độ vung chân
uniform float graze = 0.0;      // 0..1 cúi đầu gặm cỏ
uniform float wag = 0.0;        // nhịp vẫy đuôi
uniform float slither = 0.0;    // 0..1 độ uốn thân rắn / quẫy đuôi cá sấu
uniform float bob = 0.04;       // độ nhún thân khi chạy (mét)

varying vec3 col;

vec2 rot2(vec2 d, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(d.x * c - d.y * s, d.x * s + d.y * c);
}

void vertex() {
	col = COLOR.rgb;
	int part = int(UV2.x + 0.5);
	vec2 piv = UV;
	if (part >= 1 && part <= 4) {
		// Chân đi chéo cặp (trước trái + sau phải cùng nhịp).
		float off = (part == 1 || part == 4) ? 0.0 : 3.14159;
		float a = sin(phase + off) * stride * 0.55;
		vec2 d = VERTEX.yz - vec2(piv.x, piv.y);
		VERTEX.yz = vec2(piv.x, piv.y) + rot2(d, a);
		NORMAL.yz = rot2(NORMAL.yz, a);
		// Nhấc bàn chân khi vung lên trước.
		float lift = max(0.0, cos(phase + off)) * stride * 0.05;
		VERTEX.y += lift * clamp((piv.x - VERTEX.y) / max(piv.x, 0.01), 0.0, 1.0);
	} else if (part == 5) {
		float a = graze * 0.85 + sin(phase * 2.0) * 0.06 * stride;
		vec2 d = VERTEX.yz - vec2(piv.x, piv.y);
		VERTEX.yz = vec2(piv.x, piv.y) + rot2(d, a);
		NORMAL.yz = rot2(NORMAL.yz, a);
	} else if (part == 6) {
		float a = sin(wag) * 0.45;
		vec2 d = VERTEX.xz - vec2(0.0, piv.y);
		VERTEX.xz = vec2(0.0, piv.y) + rot2(d, a);
		NORMAL.xz = rot2(NORMAL.xz, a);
	} else if (part == 7) {
		// Rắn: sóng ngang chạy từ đầu xuống đuôi, đầu gần như giữ thẳng.
		float k = clamp((piv.y - VERTEX.z) * 1.6, 0.0, 1.0);
		VERTEX.x += sin(VERTEX.z * 6.0 + phase) * (0.12 + 0.05 * slither) * k;
	} else if (part == 8) {
		float k = max(0.0, piv.y - VERTEX.z);
		VERTEX.x += sin(VERTEX.z * 2.2 + wag) * (0.05 + 0.10 * slither) * k * k;
	}
	if (part != 7) {
		VERTEX.y += abs(sin(phase)) * stride * bob;
	}
}

void fragment() {
	// Mesh kín, pháp tuyến tính sẵn hướng ra ngoài: giữ nguyên ở cả hai mặt tam giác (không để Godot lật).
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// Màu đỉnh viết theo sRGB: đổi sang tuyến tính cho đúng ánh sáng.
	ALBEDO = pow(col, vec3(2.2));
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
