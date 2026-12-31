shader_type spatial;
render_mode diffuse_burley;

// Băng: lõi xanh sâu, vân nứt trắng, mặt trên phủ tuyết lem nhem. snow = 0 cho băng nhũ và kính đóng băng.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float snow = 1.0;
uniform vec3 deep = vec3(0.150, 0.330, 0.430);
uniform vec3 pale = vec3(0.500, 0.640, 0.720);

varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float tri(vec3 p, vec3 w) {
	return texture(noise, p.zy).r * w.x + texture(noise, p.xz).r * w.y + texture(noise, p.xy).r * w.z;
}

void fragment() {
	vec3 w = abs(wn);
	w /= w.x + w.y + w.z;
	float a = tri(wpos * 0.21, w);
	float b = tri(wpos * 0.83 + 0.4, w);
	float d = tri(wpos * 3.1, w);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// Lớp băng chồng ngang: dải trong dải đục.
	float band = texture(noise, vec2(wpos.y * 0.9 + a * 0.5, (wpos.x + wpos.z) * 0.03)).r;
	vec3 c = mix(deep, pale, clamp(0.10 + a * 0.55 + band * 0.55 + fres * 0.35, 0.0, 1.0));
	float vein = 1.0 - smoothstep(0.0, 0.035, abs(b - 0.5 + (a - 0.5) * 0.4));
	c = mix(c, vec3(0.70, 0.79, 0.85), vein * 0.45);
	float lie = smoothstep(0.30, 0.62, wn.y + (b - 0.5) * 0.7 + (d - 0.5) * 0.3) * snow;
	float dust = smoothstep(0.52, 0.72, b * 0.6 + d * 0.5) * 0.5 * snow;      // bụi tuyết bám cả mặt dựng
	c = mix(c, vec3(0.74, 0.79, 0.86), max(lie, dust));
	ALBEDO = c;
	ROUGHNESS = mix(0.16 + 0.35 * d, 0.85, max(lie, dust));
	SPECULAR = 0.55;
	vec3 g = vec3(dFdx(b * 0.5 + d * 0.22), dFdy(b * 0.5 + d * 0.22), 0.0);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 gr = g.x * dx / max(dot(dx, dx), 1e-7) + g.y * dy / max(dot(dy, dy), 1e-7);
	NORMAL = normalize(NORMAL - gr * 0.10 / (1.0 + length(gr) * 0.10));
	BACKLIGHT = deep * 0.9 * (1.0 - lie);
}
