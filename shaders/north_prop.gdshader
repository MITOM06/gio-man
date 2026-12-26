shader_type spatial;
render_mode cull_disabled;

// Đồ đạc của trại du mục phương bắc (scripts/north_kit.gd): cả trại gộp một mesh, một vật liệu.
// COLOR.rgb = màu; COLOR.a = độ bám tuyết ở mặt trên (0 = đồ trong nhà); UV tính theo mét (x dọc thớ gỗ);
// UV2.x = loại: 0 trơn, 1 gỗ, 2 đá, 3 lông / da, 4 tuyết, 5 xương, 6 cá khô, 7 than hồng.

uniform sampler2D wood_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float snow = 1.0;
uniform float ember = 1.0;

varying vec3 wpos;
varying vec3 wnrm;
varying flat int kind;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	kind = int(UV2.x + 0.5);
}

vec3 tri(sampler2D t, float s) {
	vec3 w = pow(abs(normalize(wnrm)), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(t, wpos.zy * s).rgb * w.x + texture(t, wpos.xz * s).rgb * w.y + texture(t, wpos.xy * s).rgb * w.z;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float rough = 0.92;
	float spec = 0.25;
	vec3 emit = vec3(0.0);
	if (kind == 1) {
		vec3 t = texture(wood_tex, UV * vec2(0.42, 0.42)).rgb;
		float grain = vnoise(vec2(UV.x * 3.0, UV.y * 90.0));
		c *= (0.45 + 1.1 * dot(t, vec3(0.333))) * (0.82 + 0.3 * grain);
	} else if (kind == 2) {
		c *= 0.35 + 1.5 * dot(tri(rock_tex, 0.6), vec3(0.333));
	} else if (kind == 3) {
		float a = vnoise(UV * vec2(38.0, 120.0));
		float b = vnoise(UV * 7.0 + 3.0);
		c *= 0.62 + 0.42 * a + 0.3 * b;
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
		c += COLOR.rgb * rim * 0.35;
		rough = 1.0;
		spec = 0.1;
	} else if (kind == 4) {
		float d = vnoise(wpos.xz * 2.3) * 0.6 + vnoise(wpos.xz * 9.0) * 0.4;
		c *= 0.93 + 0.1 * d;
		rough = 0.88;
	} else if (kind == 5) {
		c *= 0.8 + 0.3 * vnoise(UV * vec2(6.0, 24.0));
		rough = 0.55;
		spec = 0.4;
	} else if (kind == 6) {
		c *= 0.7 + 0.5 * vnoise(UV * vec2(60.0, 14.0));
		rough = 0.45;
		spec = 0.45;
	} else if (kind == 7) {
		float t = 0.6 + 0.4 * sin(TIME * 2.3 + wpos.x * 9.0) * sin(TIME * 1.7 + wpos.z * 11.0);
		float g = smoothstep(0.35, 0.8, vnoise(wpos.xz * 22.0));
		emit = vec3(1.0, 0.26, 0.05) * g * t * 2.4 * ember;
		c *= 0.4 + g * 0.6;
	} else {
		c *= 0.9 + 0.2 * vnoise(UV * 17.0);
	}
	// Tuyết đọng mặt trên, viền lởm chởm theo nhiễu.
	float up = normalize(wnrm).y * (FRONT_FACING ? 1.0 : -1.0);
	float s = COLOR.a * snow * smoothstep(0.62, 0.86, up + (vnoise(wpos.xz * 7.0) - 0.5) * 0.5);
	c = mix(c, vec3(0.80, 0.84, 0.90), s * 0.92);
	ALBEDO = c;
	ROUGHNESS = mix(rough, 0.9, s);
	SPECULAR = spec;
	EMISSION = emit * (1.0 - s);
}
