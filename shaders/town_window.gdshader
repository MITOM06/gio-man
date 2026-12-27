shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

// Cửa sổ kính ô nhỏ của nhà phố (scripts/house_skin.gd): cả khung, nẹp và ô kính nằm trên MỘT tấm phẳng, gờ nổi tính trong shader.
// UV = mét tính từ giữa mép dưới. UV2.x = loại (SIZE); UV2.y = hàng bảng màu + số riêng của nhà (như town_material).
// Đêm: một phần cửa sổ có đèn (lit do daynight.gd đặt). Mặt sau (đứng trong nhà nhìn ra): ô kính trong suốt, chỉ còn nẹp.

uniform sampler2D noise_a : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 pal[48] : source_color;
uniform float lit = 0.0;

const vec2 SIZE[5] = vec2[5](vec2(0.56, 1.36), vec2(0.56, 1.62), vec2(0.30, 1.46), vec2(0.27, 0.62), vec2(0.60, 1.30));   // nửa rộng, cao
const vec2 PANES[5] = vec2[5](vec2(2.0, 4.0), vec2(2.0, 5.0), vec2(1.0, 5.0), vec2(1.0, 2.0), vec2(2.0, 4.0));            // ô trong một cánh

varying vec3 wpos;
varying vec3 wnrm;
varying flat float row;
varying flat float seed;
varying flat float kind;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	kind = UV2.x;
	row = floor(UV2.y + 0.001);
	seed = UV2.y - row;
	if (seed < 0.002) {
		vec2 o = floor(MODEL_MATRIX[3].xz * 0.5);
		seed = fract(sin(dot(o, vec2(12.9898, 78.233))) * 437.5453);
	}
}

float h1(vec2 p) {
	return fract(sin(dot(p, vec2(41.31, 289.17))) * 1731.743);
}

// Nẹp gỗ rộng 2w quanh x = 0: trả (độ phủ, độ nghiêng sang bên), mép vát.
vec2 bar(float x, float w, float aa) {
	float d = abs(x);
	float on = 1.0 - smoothstep(w - aa, w + aa, d);
	return vec2(on, on * sign(x) * smoothstep(w * 0.45, w, d));
}

void fragment() {
	int k = int(kind + 0.5);
	vec2 sz = SIZE[k];
	vec2 n = PANES[k];
	vec2 p = UV;
	float aa = max(fwidth(p.x) + fwidth(p.y), 0.0015) * 0.6;
	vec3 N = normalize(wnrm);
	vec3 T = normalize(cross(vec3(0.0, 1.0, 0.0), N));
	// Tâm cửa sổ trong thế giới -> số riêng từng cửa.
	vec3 c0 = wpos - T * p.x - vec3(0.0, p.y, 0.0);
	vec2 id = floor(vec2(c0.x + c0.z * 1.7, c0.y) * 1.3 + 0.21) + floor(seed * 91.0);
	float r1 = h1(id);
	float r2 = h1(id + 17.0);

	// ---- Khung và nẹp ----
	float side = sign(p.x);
	float x = abs(p.x);
	float inner = sz.x - 0.055;
	bool two = n.x > 1.5 && k != 3;
	float x0 = two ? 0.030 : 0.0;                      // đố giữa hai cánh
	vec2 v = max(bar(x - sz.x, 0.055, aa), vec2(0.0)); // khung bao
	vec2 fr = v;
	vec2 fy = bar(p.y, 0.065, aa);
	vec2 ft = bar(p.y - sz.y, 0.055, aa);
	vec2 mid = two ? bar(p.x, 0.034, aa) : vec2(0.0);
	float pw = (two ? (inner - x0) : inner * 2.0) / n.x;
	float px = two ? x - x0 : p.x + inner;
	vec2 cell = vec2(floor(px / pw), floor(p.y * n.y / sz.y));
	vec2 mx = bar(px - pw * floor(px / pw + 0.5), 0.011, aa);
	float ph = sz.y / n.y;
	vec2 my = bar(p.y - ph * floor(p.y / ph + 0.5), 0.011, aa);
	float wood = max(max(max(fr.x, fy.x), max(ft.x, mid.x)), max(mx.x, my.x));
	vec2 tilt = vec2(fr.y * side + mid.y + mx.y * (two ? side : 1.0), fy.y + ft.y + my.y);

	if (!FRONT_FACING) {
		if (wood < 0.5) {
			discard;
		}
		N = -N;
		T = -T;
	}

	int pi = int(mod(row, 6.0)) * 8 + int(floor(fract(seed * 29.0) * 8.0));
	float gr = texture(noise_a, vec2(p.x * 3.1 + id.x * 0.13, p.y * 0.5) + (my.x > mx.x ? vec2(p.y * 3.0, 0.0) : vec2(0.0))).r;
	vec3 paint = pal[pi] * mix(0.72, 1.12, gr);
	paint = mix(paint, vec3(0.22, 0.18, 0.14) * mix(0.7, 1.2, gr), smoothstep(0.60, 0.72, gr + fract(seed * 7.0) * 0.10) * 0.8);

	// ---- Kính: mỗi ô nghiêng một tí nên phản chiếu trời lệch nhau; phía trong tối, có màn vải ở một số cửa ----
	vec2 cid = cell + vec2(side * 7.0, 0.0) + id * 3.0;
	vec2 wob = (vec2(h1(cid), h1(cid + 5.0)) - 0.5) * 0.05;
	wob += (texture(noise_a, p * 0.22 + id * 0.17).rg - 0.5) * 0.06;
	vec3 view = normalize(wpos - CAMERA_POSITION_WORLD);
	// Nhìn chếch thì thấy sâu vào trong: dời ảnh trong phòng theo hướng nhìn.
	vec2 room = p + vec2(dot(view, T), view.y) / max(abs(dot(view, N)), 0.25) * 0.22;
	float curtain = r1 < 0.55 ? smoothstep(sz.x * (0.30 + r2 * 0.35), sz.x * (0.36 + r2 * 0.35), abs(room.x) + (texture(noise_a, vec2(room.y * 0.4, r1)).r - 0.5) * 0.10) : 0.0;
	float fold = 0.65 + 0.35 * sin(room.x * 95.0 + sin(room.y * 3.0) * 1.5);
	vec3 inside = mix(vec3(0.010, 0.009, 0.008), vec3(0.030, 0.024, 0.018), smoothstep(sz.y, 0.0, room.y));
	inside = mix(inside, vec3(0.30, 0.27, 0.21) * fold * 0.55, curtain);
	float dust = texture(noise_a, p * vec2(1.3, 0.9) + id * 0.31).r;
	inside += vec3(0.030, 0.028, 0.024) * smoothstep(0.35, 0.8, dust);

	float w = clamp(wood, 0.0, 1.0);
	vec3 wn = normalize(N + (T * tilt.x + vec3(0.0, 1.0, 0.0) * tilt.y) * 0.8 * w + (T * wob.x + vec3(0.0, wob.y, 0.0)) * (1.0 - w));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	// Bóng nẹp đổ lên kính.
	float shade = 1.0 - 0.5 * (1.0 - w) * (smoothstep(0.045, 0.0, sz.y - p.y - 0.05) + smoothstep(0.05, 0.0, inner - x));
	ALBEDO = mix(inside * shade, paint, w);
	ROUGHNESS = mix(0.07 + 0.25 * smoothstep(0.5, 0.9, dust), 0.75, w);
	SPECULAR = mix(0.6, 0.35, w);
	METALLIC = 0.0;
	// Đèn trong nhà.
	float on = step(r2, 0.42) * lit;
	vec3 glow = vec3(1.0, 0.56, 0.22) * mix(0.55, 1.25, smoothstep(0.9, 0.1, length((room - vec2(0.0, sz.y * 0.45)) / vec2(sz.x * 1.6, sz.y)))) * mix(1.0, 0.7 * fold, curtain);
	EMISSION = glow * on * (1.0 - w) * 0.9;
}
