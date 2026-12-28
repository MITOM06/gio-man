// Bỏ phần nước (mặt biển, sóng độc, vành bọt, cột nước) nằm trong lòng tàu nổi: Ocean.cut_into() cấp số liệu.
// Dùng hình lòng tàu thật theo toạ độ của tàu (kể cả lúc chúi, nghiêng) nên bật mọi lúc, nhìn từ đâu cũng đúng.
#define CUT_SHIPS 4
#define CUT_COLS 96.0
#define CUT_ROWS 32.0
#define CUT_SKIN 0.02                 // khoét lố ra ngoài vỏ chừng này cho mũi tàu (một lớp ván, không vách lót) khỏi còn viền nước

uniform sampler2D cut_map : filter_linear, repeat_disable;   // Ocean._hull_rows: x = nửa bề ngang, y / z = mũi / đuôi, w = mép lan can
uniform vec4 cut_row[12];             // ba hàng của phép đổi thế giới -> tàu, cho từng tàu
uniform vec4 cut_dim[4];              // x = y thấp nhất, y = 1 / bề cao, z = nửa dài bao, w = nửa rộng bao
uniform int cut_n = 0;

bool in_hull(vec3 at) {
	for (int i = 0; i < CUT_SHIPS; i++) {
		if (i >= cut_n) {
			break;
		}
		float z = dot(cut_row[i * 3 + 2], vec4(at, 1.0));
		float x = abs(dot(cut_row[i * 3], vec4(at, 1.0)));
		if (abs(z) > cut_dim[i].z || x > cut_dim[i].w) {
			continue;
		}
		float y = dot(cut_row[i * 3 + 1], vec4(at, 1.0));
		float v = (y - cut_dim[i].x) * cut_dim[i].y;
		if (v < 0.0 || v > 1.0) {
			continue;
		}
		float row = (float(i) + (0.5 + v * (CUT_ROWS - 1.0)) / CUT_ROWS) / float(CUT_SHIPS);
		vec2 ends = textureLod(cut_map, vec2(0.5, row), 0.0).yz;
		float u = (z - ends.x) / (ends.y - ends.x);
		if (u < 0.0 || u > 1.0) {
			continue;
		}
		vec2 hull = textureLod(cut_map, vec2((0.5 + pow(u, 0.6667) * (CUT_COLS - 1.0)) / CUT_COLS, row), 0.0).xw;
		if (x < hull.x + CUT_SKIN && y < hull.y) {
			return true;
		}
	}
	return false;
}
