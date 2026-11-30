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
varying float FURL;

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
	ALBEDO = base * texture(cloth, UV).rgb * mix(1.0, folds * 0.85, FURL);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	BACKLIGHT = vec3(0.30, 0.28, 0.24);
}
