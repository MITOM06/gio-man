// Bộ vẽ tam giác trên CPU cho việc nướng thẻ lá, impostor, ảnh pháp tuyến của đá (AJ2). common.py biên dịch và gọi qua ctypes.
#include <math.h>
#include <stdlib.h>
#include <string.h>

static float LUT[256];
static void lut(void) {
	if (LUT[255] > 0.5f) return;
	for (int i = 0; i < 256; i++) { float x = i / 255.0f; LUT[i] = x <= 0.04045f ? x / 12.92f : powf((x + 0.055f) / 1.055f, 2.4f); }
}
static inline int wrap(int a, int n) { a %= n; return a < 0 ? a + n : a; }

// tex: RGBA 8 bit sRGB. out: r g b tuyến tính, a
static inline void samp(const unsigned char *t, int w, int h, float u, float v, float *o) {
	float x = u * w - 0.5f, y = v * h - 0.5f;
	int x0 = (int)floorf(x), y0 = (int)floorf(y);
	float fx = x - x0, fy = y - y0;
	o[0] = o[1] = o[2] = o[3] = 0;
	for (int j = 0; j < 2; j++) for (int i = 0; i < 2; i++) {
		const unsigned char *p = t + 4 * ((size_t)wrap(y0 + j, h) * w + wrap(x0 + i, w));
		float k = (i ? fx : 1 - fx) * (j ? fy : 1 - fy);
		o[0] += k * LUT[p[0]]; o[1] += k * LUT[p[1]]; o[2] += k * LUT[p[2]]; o[3] += k * p[3] / 255.0f;
	}
}

// Vẽ trực giao có z. P: nf*9 (x, y theo điểm ảnh, z lớn = gần). N: nf*9, UV: nf*6, K: nf*3 (hệ số sáng theo đỉnh). flip: lật pháp tuyến về phía mắt (0,0,1).
void raster(int nf, const float *P, const float *N, const float *UV, const float *K, const unsigned char *tex, int tw, int th, float cut, int flip,
		int W, int H, float *zb, float *col, float *nor, float *msk) {
	lut();
	for (int f = 0; f < nf; f++) {
		const float *p = P + f * 9;
		float x0 = p[0], y0 = p[1], x1 = p[3], y1 = p[4], x2 = p[6], y2 = p[7];
		float ar = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0);
		if (fabsf(ar) < 1e-9f) continue;
		int ax = (int)ceilf(fminf(x0, fminf(x1, x2)) - 0.5f), bx = (int)floorf(fmaxf(x0, fmaxf(x1, x2)) - 0.5f);
		int ay = (int)ceilf(fminf(y0, fminf(y1, y2)) - 0.5f), by = (int)floorf(fmaxf(y0, fmaxf(y1, y2)) - 0.5f);
		if (ax < 0) ax = 0; if (ay < 0) ay = 0; if (bx >= W) bx = W - 1; if (by >= H) by = H - 1;
		float ia = 1.0f / ar;
		for (int y = ay; y <= by; y++) for (int x = ax; x <= bx; x++) {
			float px = x + 0.5f, py = y + 0.5f;
			float w0 = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) * ia;
			float w1 = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) * ia;
			float w2 = 1 - w0 - w1;
			if (w0 < -1e-5f || w1 < -1e-5f || w2 < -1e-5f) continue;
			float z = w0 * p[2] + w1 * p[5] + w2 * p[8];
			size_t i = (size_t)y * W + x;
			if (z <= zb[i]) continue;
			const float *t = UV + f * 6;
			float c[4];
			samp(tex, tw, th, w0 * t[0] + w1 * t[2] + w2 * t[4], w0 * t[1] + w1 * t[3] + w2 * t[5], c);
			if (c[3] < cut) continue;
			const float *n = N + f * 9;
			float a = w0 * n[0] + w1 * n[3] + w2 * n[6], b = w0 * n[1] + w1 * n[4] + w2 * n[7], d = w0 * n[2] + w1 * n[5] + w2 * n[8];
			float l = sqrtf(a * a + b * b + d * d) + 1e-9f;
			if (flip && d < 0) l = -l;
			float k = w0 * K[f * 3] + w1 * K[f * 3 + 1] + w2 * K[f * 3 + 2];
			zb[i] = z; msk[i] = 1;
			col[i * 3] = c[0] * k; col[i * 3 + 1] = c[1] * k; col[i * 3 + 2] = c[2] * k;
			nor[i * 3] = a / l; nor[i * 3 + 1] = b / l; nor[i * 3 + 2] = d / l;
		}
	}
}

// Nướng theo UV: màu + pháp tuyến không gian vật (gộp normal map ntex, RGB 0..1 kiểu OpenGL) của lưới dày vào ảnh W x H.
void bake_uv(int nf, const float *P, const float *N, const float *UV, const unsigned char *tex, int tw, int th, const unsigned char *ntex, int nw, int nh,
		float nk, int W, int H, float *col, float *nor, float *msk) {
	lut();
	for (int f = 0; f < nf; f++) {
		const float *p = P + f * 9, *t = UV + f * 6, *n = N + f * 9;
		float x0 = t[0] * W, y0 = t[1] * H, x1 = t[2] * W, y1 = t[3] * H, x2 = t[4] * W, y2 = t[5] * H;
		float ar = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0);
		if (fabsf(ar) < 1e-12f) continue;
		float e1[3], e2[3], T[3], B[3];
		for (int k = 0; k < 3; k++) { e1[k] = p[3 + k] - p[k]; e2[k] = p[6 + k] - p[k]; }
		float du1 = t[2] - t[0], dv1 = t[3] - t[1], du2 = t[4] - t[0], dv2 = t[5] - t[1];
		float r = du1 * dv2 - du2 * dv1; r = fabsf(r) < 1e-15f ? 0 : 1 / r;
		for (int k = 0; k < 3; k++) { T[k] = (e1[k] * dv2 - e2[k] * dv1) * r; B[k] = -(e2[k] * du1 - e1[k] * du2) * r; }
		float lt = sqrtf(T[0] * T[0] + T[1] * T[1] + T[2] * T[2]) + 1e-12f, lb = sqrtf(B[0] * B[0] + B[1] * B[1] + B[2] * B[2]) + 1e-12f;
		for (int k = 0; k < 3; k++) { T[k] /= lt; B[k] /= lb; }
		int ax = (int)ceilf(fminf(x0, fminf(x1, x2)) - 1.0f), bx = (int)floorf(fmaxf(x0, fmaxf(x1, x2)));
		int ay = (int)ceilf(fminf(y0, fminf(y1, y2)) - 1.0f), by = (int)floorf(fmaxf(y0, fmaxf(y1, y2)));
		if (ax < 0) ax = 0; if (ay < 0) ay = 0; if (bx >= W) bx = W - 1; if (by >= H) by = H - 1;
		float ia = 1 / ar;
		for (int y = ay; y <= by; y++) for (int x = ax; x <= bx; x++) {
			float px = x + 0.5f, py = y + 0.5f;
			float w0 = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) * ia, w1 = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) * ia, w2 = 1 - w0 - w1;
			if (w0 < -1e-4f || w1 < -1e-4f || w2 < -1e-4f) continue;
			size_t i = (size_t)y * W + x;
			float u = px / W, v = py / H, c[4];
			samp(tex, tw, th, u, v, c);
			const unsigned char *q = ntex + 4 * ((size_t)wrap((int)(v * nh), nh) * nw + wrap((int)(u * nw), nw));
			float nx = (q[0] / 127.5f - 1) * nk, ny = (q[1] / 127.5f - 1) * nk, nz = sqrtf(fmaxf(0.0f, 1 - nx * nx - ny * ny));
			float o[3], l = 0;
			for (int k = 0; k < 3; k++) { o[k] = nx * T[k] + ny * B[k] + nz * (w0 * n[k] + w1 * n[3 + k] + w2 * n[6 + k]); l += o[k] * o[k]; }
			l = sqrtf(l) + 1e-9f;
			msk[i] = 1;
			for (int k = 0; k < 3; k++) { col[i * 3 + k] = c[k]; nor[i * 3 + k] = o[k] / l; }
		}
	}
}

// Phần trời nhìn thấy từ mỗi điểm (0..1) xuyên qua lưới mật độ lá: trung bình exp(-k * đường đi) theo các hướng nửa cầu trên + một phần bên dưới.
void sky(const float *den, int nx, int ny, int nz, int np, const float *pt, float k, float *out) {
	enum { ND = 26 };
	float D[ND][3];
	for (int i = 0; i < ND; i++) {
		float y = 1.0f - 1.25f * (i + 0.5f) / ND, r = sqrtf(fmaxf(0, 1 - y * y)), a = i * 2.399963f;
		D[i][0] = cosf(a) * r; D[i][1] = y; D[i][2] = sinf(a) * r;
	}
	for (int p = 0; p < np; p++) {
		float s = 0, sw = 0;
		for (int d = 0; d < ND; d++) {
			float x = pt[p * 3], y = pt[p * 3 + 1], z = pt[p * 3 + 2], acc = 0;
			for (int st = 0; st < 96; st++) {
				x += D[d][0]; y += D[d][1]; z += D[d][2];
				int a = (int)x, b = (int)y, c = (int)z;
				if (x < 0 || y < 0 || z < 0 || a >= nx || b >= ny || c >= nz) break;
				acc += den[((size_t)a * ny + b) * nz + c];
			}
			float w = 0.35f + 0.65f * fmaxf(D[d][1], 0);
			s += w * expf(-k * acc); sw += w;
		}
		out[p] = s / sw;
	}
}
