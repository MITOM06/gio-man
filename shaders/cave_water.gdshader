shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;

// Mặt nước trong hang kín (AM3): ao giữa lòng hang và túi khí giữa hầm. Nước biển chung soi trời nên ở đây được khoét đi
// (Ocean.set_boat_mask) và thay bằng mặt này: nhìn xuống thấy nước tối trong, nhìn lên thấy mặt nước lật gương, chỉ hửng ánh đèn.
uniform vec4 lift = vec4(0.0);                      // độ cao sóng ở bốn góc: (-x -z), (+x -z), (-x +z), (+x +z)
uniform vec4 box = vec4(-1.0, -1.0, 2.0, 2.0);      // góc và cỡ của mặt nước (cục bộ)
uniform float calm = 1.0;

varying vec2 pos;

void vertex() {
	vec2 q = (VERTEX.xz - box.xy) / box.zw;
	VERTEX.y += mix(mix(lift.x, lift.y, q.x), mix(lift.z, lift.w, q.x), q.y);
	pos = VERTEX.xz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 d = vec2(0.0);
	float t = TIME;
	d += vec2(0.80, 0.60) * cos(dot(pos, vec2(0.80, 0.60)) * 2.1 + t * 1.3) * 0.050;
	d += vec2(-0.45, 0.89) * cos(dot(pos, vec2(-0.45, 0.89)) * 3.7 - t * 1.7) * 0.045;
	d += vec2(0.95, -0.31) * cos(dot(pos, vec2(0.95, -0.31)) * 7.3 + t * 2.6) * 0.035;
	d += vec2(0.10, 0.99) * cos(dot(pos, vec2(0.10, 0.99)) * 11.9 - t * 3.4 + pos.x * 1.7) * 0.025;
	vec3 n = normalize((VIEW_MATRIX * vec4(normalize(vec3(-d.x * calm, 1.0, -d.y * calm)), 0.0)).xyz);
	bool above = dot(normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), VIEW) > 0.0;
	if (!above) {
		n = -n;
	}
	float c = clamp(dot(n, VIEW), 0.0, 1.0);
	NORMAL = n;
	ROUGHNESS = 0.08;
	if (above) {
		ALBEDO = vec3(0.006, 0.026, 0.028);
		ALPHA = mix(0.62, 0.98, pow(1.0 - c, 2.5));
		SPECULAR = 0.55;
	} else {
		// Quá góc tới hạn (~48 độ) thì phản xạ toàn phần: chỉ thấy lại màu nước tối.
		float win = smoothstep(0.62, 0.74, c);
		ALBEDO = vec3(0.020, 0.060, 0.066);
		ALPHA = mix(0.94, 0.30, win);
		SPECULAR = 0.8;
	}
}
