// Sóng lớn của biển: PHẢI khớp scripts/waves.gd (tàu, người, đồ trôi nổi theo hàm này). Waves.apply_to() ghi hai mảng.
// waves[i]: xy = hướng, z = số sóng k, w = biên độ; wave_c[i] = tốc độ pha.
uniform vec4 waves[6];
uniform float wave_c[6];
uniform float wave_time = 0.0;
uniform float amp_scale = 1.0;

float sea_height(vec2 p) {
	float h = 0.0;
	for (int i = 0; i < 6; i++) {
		h += waves[i].w * sin(waves[i].z * (dot(waves[i].xy, p) - wave_c[i] * wave_time));
	}
	return h * amp_scale;
}
