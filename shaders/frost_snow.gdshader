shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Tuyết dồn: cùng ảnh tuyết với mặt đất, gợn gió, bóng ngả xanh, hạt lấp lánh ở gần.

uniform sampler2D snow_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 w = abs(wn);
	w /= w.x + w.y + w.z;
	vec3 t = texture(snow_c, wpos.zy * 0.27).rgb * w.x + texture(snow_c, wpos.xz * 0.27).rgb * w.y + texture(snow_c, wpos.xy * 0.27).rgb * w.z;
	float a = texture(noise, wpos.xz * 0.16 + wpos.y * 0.1).r;
	float b = texture(noise, wpos.xz * vec2(0.9, 0.5) + wpos.y * 0.6).r;
	ALBEDO = vec3(0.70, 0.75, 0.82) * mix(vec3(1.0), t / 0.379, 0.45) * (0.90 + 0.18 * a);
	ROUGHNESS = 0.82;
	SPECULAR = 0.35;
	float h = a * 0.9 + b * 0.35;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 gr = dFdx(h) * dx / max(dot(dx, dx), 1e-7) + dFdy(h) * dy / max(dot(dy, dy), 1e-7);
	NORMAL = normalize(NORMAL - gr * 0.12 / (1.0 + length(gr) * 0.12));
	BACKLIGHT = vec3(0.10, 0.13, 0.17);
}
