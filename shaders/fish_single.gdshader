shader_type spatial;
render_mode cull_disabled;

// Một con cá lớn (cá mập): chỉ uốn thân, vị trí do script điều khiển.
// Màu kiểu cá mập thật: lưng xám xanh sẫm dần lên sống lưng, bụng trắng tách bạch,
// vây sẫm có mép nhạt, khe mang, mắt đen.
// Vertex color: R = độ "lưng" 0 (bụng) .. 1 (sống lưng); G = 1 nếu là vây; A < 0.5 là mắt.
uniform vec3 tint : source_color = vec3(0.42, 0.50, 0.58);
uniform vec3 belly_color : source_color = vec3(0.90, 0.91, 0.88);
uniform float wiggle = 0.10;
uniform float beat = 4.0;
uniform float alive = 1.0;

varying vec4 vc;
varying vec3 lp;

void vertex() {
	lp = VERTEX;
	float tw = clamp(0.45 - VERTEX.z, 0.0, 1.2);
	VERTEX.x += sin(TIME * beat + VERTEX.z * 4.0) * wiggle * tw * tw * alive;
	vc = COLOR;
}

void fragment() {
	if (vc.a < 0.5) {
		ALBEDO = vec3(0.01);
		ROUGHNESS = 0.1;
		SPECULAR = 0.9;
	} else {
		float dorsal = vc.r;
		// Ranh giới bụng / lưng sắc nét hơi lượn sóng theo chiều dài thân.
		float line = 0.42 + 0.05 * sin(lp.z * 11.0);
		float back_k = smoothstep(line - 0.04, line + 0.04, dorsal);
		vec3 back = mix(tint, tint * 0.62, smoothstep(0.6, 1.0, dorsal));
		vec3 col = mix(belly_color, back, back_k);
		// Vây: màu lưng sẫm hơn, mép vây nhạt.
		if (vc.g > 0.5) {
			col = mix(tint * 0.55, tint * 1.15, smoothstep(0.75, 1.0, vc.b));
		}
		// Khe mang hai bên đầu.
		float zone = step(0.20, lp.z) * step(lp.z, 0.32) * step(0.045, abs(lp.x)) * step(abs(lp.y - 0.01), 0.055);
		float gill = zone * (1.0 - smoothstep(0.08, 0.16, abs(fract(lp.z * 40.0) - 0.5)));
		col *= 1.0 - gill * 0.55;
		ALBEDO = col;
		ROUGHNESS = 0.42;
		SPECULAR = 0.45;
	}
}
