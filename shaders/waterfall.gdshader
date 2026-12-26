shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, specular_schlick_ggx;
// Thác nước (scripts/big_isle.gd): dải nước trắng đổ xuống, vệt bọt trôi theo chiều UV.y.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 water : source_color = vec3(0.55, 0.74, 0.80);
uniform vec3 foam : source_color = vec3(0.96, 0.98, 1.0);
uniform float speed = 0.9;

void fragment() {
	vec2 uv = UV;
	float n1 = texture(noise_tex, vec2(uv.x * 0.9, uv.y * 0.35 - TIME * speed * 0.35)).r;
	float n2 = texture(noise_tex, vec2(uv.x * 2.3 + 0.37, uv.y * 0.8 - TIME * speed * 0.6)).r;
	float streak = smoothstep(0.35, 0.75, n1 * 0.6 + n2 * 0.4);
	float edge = smoothstep(0.0, 0.16, uv.x) * smoothstep(1.0, 0.84, uv.x);
	ALBEDO = mix(water, foam, streak);
	ROUGHNESS = 0.25;
	SPECULAR = 0.4;
	ALPHA = edge * mix(0.72, 0.96, streak);
}
