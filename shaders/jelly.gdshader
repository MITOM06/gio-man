shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;

// Bầy sứa: chuông co bóp, xúc tu kéo theo sau, trôi lên xuống chậm. UV = (0 chuông .. 1 chóp xúc tu, lệch pha).
uniform float glow = 0.35;
global uniform vec4 sea_sun;      // w = nắng dưới nước; đêm thì sứa sáng nhẹ lên
uniform float drift = 1.6;

varying vec4 vc;
varying float w;

void vertex() {
	vec4 u = INSTANCE_CUSTOM;
	float t = TIME * mix(1.1, 1.7, u.x) + u.y * 6.2832;
	float squeeze = 0.5 + 0.5 * sin(t);
	w = UV.x;
	float bell = 1.0 - step(0.001, w);
	float r = length(VERTEX.xz);
	// Chuông: mép khép lại khi co, đỉnh nhô lên.
	float k = bell * (0.34 * squeeze) * smoothstep(0.35, -0.12, VERTEX.y);
	VERTEX.xz *= 1.0 - k;
	VERTEX.y += bell * squeeze * 0.05 * (1.0 - r);
	// Xúc tu: gốc theo mép chuông, đuôi lượn chậm hơn.
	float tk = 1.0 - bell;
	VERTEX.xz *= 1.0 - tk * 0.34 * (0.5 + 0.5 * sin(t - w * 2.2)) * (1.0 - w * 0.5);
	VERTEX.x += tk * sin(t * 0.7 - w * 4.0 + UV.y * 6.0) * 0.10 * w;
	VERTEX.z += tk * cos(t * 0.6 - w * 3.5 + UV.y * 5.0) * 0.10 * w;
	VERTEX.y += (sin(TIME * 0.16 + u.z * 6.2832) * drift + squeeze * 0.06) / max(length(MODEL_MATRIX[1].xyz), 0.01);
	vc = COLOR;
}

void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	vec3 c = pow(max(vc.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = c;
	float night = 1.0 - smoothstep(0.08, 0.4, sea_sun.w);
	EMISSION = mix(c, vec3(0.16, 0.62, 0.80), night * 0.45) * glow * (0.35 + rim * rim * 1.6) * (1.0 + night * 0.9);
	ALPHA = clamp(vc.a * (0.22 + rim * 0.75), 0.0, 0.92);
	ROUGHNESS = 0.2;
	SPECULAR = 0.6;
}
