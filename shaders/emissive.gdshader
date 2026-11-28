shader_type spatial;
render_mode cull_disabled;
// Kính cửa sổ, đèn lồng, nến: phát sáng theo màu đỉnh.

uniform float energy = 1.3;

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	EMISSION = c * energy;
	ROUGHNESS = 0.4;
}
