shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

// Vòng sóng xung kích loang trên mặt nước: một vành bọt trắng sáng, rìa trong rách theo nhiễu,
// giữa là mặt nước bị nén sẫm lại. Mesh là mặt phẳng 2x2 (UV 0..1); t: 0 -> 1 theo đời vòng sóng.

instance uniform float t = 0.0;
instance uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 13.0) * 43758.5453);
}

float vnoise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float n = vnoise(vec2(ang * 9.0, r * 6.0)) * 0.6 + vnoise(vec2(ang * 23.0, r * 15.0)) * 0.4;
	float w = mix(0.05, 0.11, t);
	float d = (r - 0.86 + (n - 0.5) * 0.1) / w;
	float ring = exp(-d * d) * smoothstep(0.25, 0.7, n + 0.25);
	// Sau vành sóng: mặt nước bị nén gợn sẫm lại, lốm đốm bọt.
	float inner = smoothstep(0.86, 0.45, r) * smoothstep(0.1, 0.7, r) * 0.45 * (1.0 - t);
	float fade = 1.0 - smoothstep(0.3, 1.0, t);
	vec3 foam = vec3(0.86, 0.9, 0.92);
	ALBEDO = mix(vec3(0.10, 0.14, 0.16), foam, ring / max(ring + inner, 0.001));
	ALPHA = clamp((ring * 0.8 + inner * n) * fade, 0.0, 1.0) * step(r, 1.0);
}
