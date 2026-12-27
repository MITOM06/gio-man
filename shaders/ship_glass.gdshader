shader_type spatial;
render_mode cull_disabled;
// Kính cửa sổ lầu đuôi và đèn. Ban ngày: kính cũ sẫm, phản chiếu trời, mỗi ô nghiêng một chút. Tối: có đèn bên trong.
// COLOR.a: 1 = đèn (lửa sau kính), nhỏ hơn = ô cửa sổ.

uniform float night = 0.0;      // ShipBuilder.set_night
uniform float energy = 1.5;

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

float h(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float lamp = step(0.9, COLOR.a);
	vec3 warm = pow(COLOR.rgb, vec3(2.2));
	// Ô kính chì 16 x 20 cm.
	vec2 q = (abs(NORMAL.z) >= 0.0 ? UV : UV) / vec2(0.20, 0.16);
	vec2 f = fract(q);
	float fw = max(fwidth(q.x), fwidth(q.y));
	float lead = (1.0 - smoothstep(0.05, 0.05 + max(fw, 0.03), min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)))) * (1.0 - smoothstep(0.2, 0.8, fw)) * (1.0 - lamp);
	float r = h(floor(q));
	vec3 pane = mix(vec3(0.020, 0.026, 0.026), vec3(0.045, 0.055, 0.045), r);
	ALBEDO = mix(mix(pane, warm * 0.35, lamp), vec3(0.03), lead);
	float glow = mix(night * (0.35 + 0.5 * r) * (1.0 - smoothstep(0.55, 1.0, length(f - 0.5))) , mix(0.05, 1.0, night), lamp) * (1.0 - lead);
	EMISSION = warm * energy * glow;
	ROUGHNESS = mix(0.10 + 0.12 * r, 0.7, lead);
	METALLIC = 0.0;
	SPECULAR = 0.7;
	NORMAL = normalize(NORMAL + vec3((r - 0.5) * 0.10, (h(floor(q) + 7.0) - 0.5) * 0.10, 0.0) * (1.0 - lamp));
}
