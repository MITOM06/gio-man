shader_type spatial;
render_mode cull_disabled, diffuse_burley, shadows_disabled;

// Ảnh thế cây ở xa: một tấm quay về phía mắt, chọn khung theo hướng nhìn (8 hướng x 3 góc cao), có pháp tuyến nên vẫn bắt nắng đúng phía.

#include "res://shaders/veg.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_n : filter_linear_mipmap, repeat_disable;
uniform float tree_h = 1.4;
uniform float tree_r = 0.7;
uniform vec3 tint = vec3(1.0);
uniform float back = 0.75;
uniform float gain = 0.70;

varying flat vec3 bx;
varying flat vec3 by;
varying flat vec3 bz;
varying flat vec4 fr;         // khung a, khung b (cột), hàng, tỉ lệ b
varying flat vec4 inst;
varying float fade;
varying float dist;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[1].xyz);
	vec3 cen = root + MODEL_MATRIX[1].xyz * tree_h * 0.5;
	vec3 cam = CAMERA_POSITION_WORLD;
	dist = distance(root, cam);
	fade = mid_k(root, cam);
	inst = INSTANCE_CUSTOM;
	mat3 b = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	bx = b[0];
	by = b[1];
	bz = b[2];
	vec3 dir = normalize(cam - cen);
	vec3 ld = dir * b;                                     // hướng mắt trong hệ của cây
	float el = asin(clamp(ld.y, 0.0, 0.98));
	float az = atan(ld.x, ld.z) / TAU * 8.0;
	az = az < 0.0 ? az + 8.0 : az;
	float row = el < 0.30 ? 0.0 : (el < 0.80 ? 1.0 : 2.0);
	fr = vec4(mod(floor(az), 8.0), mod(floor(az) + 1.0, 8.0), row, fract(az));
	float er = row < 0.5 ? 0.0698 : (row < 1.5 ? 0.5236 : 1.0821);
	float hh = tree_h * 0.5 * cos(er) + tree_r * sin(er);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), dir));
	vec3 up = cross(dir, right);
	if (row < 0.5) {
		up = vec3(0.0, 1.0, 0.0);
	}
	vec3 w = cen + (right * (VERTEX.x * 2.0) * tree_r + up * (VERTEX.y * 2.0) * hh) * s;
	float g = max(w.y - root.y, 0.0);
	w += sway(w, root, g, 0.0, TIME);
	if (fade >= 1.0) {
		w = root;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = (vec4(dir, 0.0) * MODEL_MATRIX).xyz;
}

void fragment() {
	// Hiện dần từng mảng tán (ô nhỏ trên tấm ảnh), hai khung hướng nhìn cũng đổi theo mảng trong một góc hẹp.
	vec2 cell = floor(UV * vec2(26.0, 30.0) + 0.35 * sin(UV.yx * 41.0));
	float n = hash2(cell + inst.y * 17.0);
	if (n < fade) {
		discard;
	}
	float n2 = hash2(cell * 1.7 + 5.3);
	float col = n2 < smoothstep(0.40, 0.60, fr.w) ? fr.y : fr.x;
	vec2 uv = (vec2(col, fr.z) + clamp(UV, 0.004, 0.996)) * vec2(0.125, 1.0 / 3.0);
	vec2 dx = dFdx(UV) * vec2(0.125, 0.3333);
	vec2 dy = dFdy(UV) * vec2(0.125, 0.3333);
	vec4 t = textureGrad(tex, uv, dx, dy);
	float lv = max(log2(max(length(dx * vec2(2048.0, 768.0)), length(dy * vec2(2048.0, 768.0)))), 0.0);
	ALPHA = t.a * (1.0 + lv * 0.26);
	ALPHA_SCISSOR_THRESHOLD = 0.40;
	vec3 c = t.rgb * tint * mix(vec3(0.80, 0.90, 0.78), vec3(1.22, 1.06, 0.92), inst.y * 0.65 + 0.17);
	c = mix(c, dot(c, vec3(0.35, 0.5, 0.15)) * vec3(1.75, 1.15, 0.45), inst.z * 0.30);
	vec3 on = textureGrad(tex_n, uv, dx, dy).xyz * 2.0 - 1.0;
	// Khối tán: mềm hơn từng lá, như pháp tuyến đỉnh của bản gần.
	vec3 ball = normalize(vec3(UV.x * 2.0 - 1.0, 0.9 - UV.y * 1.2, 0.75));
	vec3 vn = (VIEW_MATRIX * vec4(bx * on.x + by * on.y + bz * on.z, 0.0)).xyz;
	NORMAL = normalize(vn * 0.75 + ball * 0.9);
	if (inst.x > 0.0) {
		c = mix(c, vec3(0.55, 0.59, 0.66), smoothstep(0.25, 0.8, on.y * 0.8 + 0.25) * inst.x);
	}
	c *= gain;          // bản gần có bóng lá che nhau, ảnh thế thì không: bù cho hai mức sáng bằng nhau
	ALBEDO = c;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = c * vec3(1.05, 1.15, 0.55) * back;
}
