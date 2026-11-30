shader_type spatial;
// Buồm không nhận bóng: tấm vải phồng tự đổ bóng lên chính nó thành vệt cong đậm trên mọi cánh.
render_mode cull_disabled, shadows_disabled;
// Buồm: nhuộm màu theo phe, có đường may; rung nhẹ theo gió. COLOR.r = mức tự do của đỉnh (0 = buộc vào xà).

uniform vec3 tint : source_color = vec3(0.93, 0.90, 0.80);
uniform sampler2D cloth : source_color, repeat_enable, filter_linear_mipmap;
uniform float flutter = 0.10;
// Buồm sọc (trang trí của người chơi): stripes = số cặp sọc mỗi cánh, 0 = một màu.
uniform vec3 tint2 : source_color = vec3(0.93, 0.90, 0.80);
uniform float stripes = 0.0;
// Buồm rách (scripts/ship_damage.gd đặt riêng từng tấm): x = mức rách 0..1, y = hạt giống để mỗi tấm thủng một kiểu.
instance uniform vec2 tear = vec2(0.0, 0.0);
varying float FURL;

float tear_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	float sy = length(MODEL_MATRIX[1].xyz);
	float open = smoothstep(0.3, 0.9, sy);
	float seed = MODEL_MATRIX[3].x * 0.11 + MODEL_MATRIX[3].z * 0.07;
	float w = sin(TIME * 2.6 + UV.x * 5.0 + UV.y * 3.5 + seed) * 0.6
		+ sin(TIME * 0.8 + seed * 0.5) * 1.2;
	VERTEX += NORMAL * w * flutter * COLOR.r * open;
	// Khi cuộn buồm (node bị ép dẹt theo Y): uốn thành bó tròn treo dưới xà thay vì một tấm phẳng.
	float furl = 1.0 - smoothstep(0.08, 0.5, sy);
	float sz = max(length(MODEL_MATRIX[2].xyz), 0.05);
	VERTEX.z -= furl * sin(UV.y * 3.14159) * 0.48 / sz;
	FURL = furl;
}

void fragment() {
	// Buồm cuộn: nếp gấp tối / sáng xen kẽ để nhìn ra bó vải tròn.
	float folds = 0.78 + 0.22 * sin(UV.x * 60.0);
	vec3 base = tint;
	if (stripes > 0.0) {
		float f = fract(UV.x * stripes);
		float aa = fwidth(UV.x * stripes);
		base = mix(tint, tint2, smoothstep(0.5 - aa, 0.5 + aa, f));
	}
	// Lỗ thủng: chia tấm buồm thành ô 4×5, rách càng nặng càng nhiều ô có lỗ và lỗ càng to; mép lỗ sờn, xém đen.
	float burnt = 0.0;
	if (tear.x > 0.001) {
		vec2 gcell = UV * vec2(4.0, 5.0);
		vec2 cell0 = floor(gcell);
		// Xét cả ô bên cạnh: lỗ to / vết toạc dài được phép tràn sang ô khác.
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 cell = cell0 + vec2(float(i), float(j));
				float h = tear_hash(cell + tear.y);
				if (h >= tear.x * 0.55) {
					continue;
				}
				vec2 c = cell + vec2(0.2 + 0.6 * tear_hash(cell + tear.y + 3.1), 0.2 + 0.6 * tear_hash(cell + tear.y + 7.7));
				float r = (0.06 + 0.2 * tear_hash(cell + tear.y + 11.3)) * (0.7 + 0.5 * tear.x);
				vec2 d = gcell - c;
				// Một số lỗ là vết toạc dọc thớ vải (dài, hẹp), hơi xiên.
				float rip = step(0.62, tear_hash(cell + tear.y + 5.9));
				float sk = (tear_hash(cell + tear.y + 2.3) - 0.5) * 0.8;
				d = vec2(d.x + d.y * sk * rip, d.y * mix(1.0, 0.32, rip));
				float a = atan(d.y, d.x);
				float rr = r * (1.0 + 0.16 * sin(a * 3.0 + h * 40.0) + 0.09 * sin(a * 7.0 + h * 90.0) + 0.05 * sin(a * 17.0 + h * 13.0));
				float dist = length(d);
				if (dist < rr) {
					discard;
				}
				burnt = max(burnt, 1.0 - smoothstep(rr, rr + 0.07, dist));
			}
		}
	}
	ALBEDO = base * texture(cloth, UV).rgb * mix(1.0, folds * 0.85, FURL) * mix(1.0, 0.3, burnt);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	BACKLIGHT = vec3(0.30, 0.28, 0.24);
}
