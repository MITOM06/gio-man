shader_type spatial;
render_mode cull_disabled;
// Dung nham trong miệng núi lửa: vệt nứt tối trôi chậm trên nền cam sáng.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 hot : source_color = vec3(1.0, 0.55, 0.12);
uniform vec3 crust : source_color = vec3(0.12, 0.05, 0.03);
uniform float energy = 4.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz * 0.035;
	float n1 = texture(noise_tex, p + vec2(TIME * 0.010, TIME * 0.006)).r;
	float n2 = texture(noise_tex, p * 2.3 - vec2(TIME * 0.016, -TIME * 0.008)).r;
	float cracks = smoothstep(0.42, 0.62, n1 * 0.65 + n2 * 0.35);
	float pulse = 0.85 + 0.15 * sin(TIME * 1.3 + n1 * 8.0);
	vec3 c = mix(hot * 1.2, crust, cracks);
	ALBEDO = c * 0.3;
	EMISSION = mix(hot, vec3(1.0, 0.85, 0.4), n2 * 0.5) * (1.0 - cracks) * energy * pulse;
	ROUGHNESS = mix(0.35, 0.95, cracks);
}
