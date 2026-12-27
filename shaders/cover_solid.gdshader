shader_type spatial;
render_mode diffuse_burley;

// Cành khô, đá cuội vương trên đất: nằm theo mặt dốc.

#include "res://shaders/cover.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_n : filter_linear_mipmap, repeat_enable, hint_default_white;    // pháp tuyến không gian vật (đá)
uniform bool stone = false;
uniform float dens = 1.0;
uniform float slot = 0.0;
varying flat float hue;
varying flat float low;
varying vec3 onx;
varying vec3 ony;
varying vec3 onz;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	mat3 m = mat3(MODEL_MATRIX) / s;
	vec2 p = root.xz;
	vec4 rnd = INSTANCE_CUSTOM;
	float k = ring_k(distance(p, CAMERA_POSITION_WORLD.xz), rnd.w);
	vec4 g = near4(f_ground, p);
	vec4 ax = near4(f_aux, p);
	float pn = textureLod(noise_a, p * 0.061 + slot * 0.29, 0.0).r;
	float want = (stone ? ax.b * smoothstep(0.42, 0.62, pn) : smoothstep(0.15, 0.5, ax.r) * step(0.05, g.a) * 0.8) * dens;
	if (rnd.x > want || k <= 0.01) {
		VERTEX = vec3(0.0);
	} else {
		vec3 n;
		float h = ground_h(p, n);
		vec3 tx = normalize(vec3(n.y, -n.x, 0.0));
		mat3 t = mat3(tx, n, cross(tx, n)) * m;
		vec3 w = t * (VERTEX * s * k) + vec3(p.x, h + (stone ? -0.02 : 0.01) * s, p.y);
		VERTEX = (w - root) * mat3(MODEL_MATRIX) / (s * s);
		NORMAL = (t * NORMAL) * mat3(MODEL_MATRIX) / s;
		mat3 v = mat3(VIEW_MATRIX) * t;
		onx = v[0];
		ony = v[1];
		onz = v[2];
		hue = rnd.y;
		low = 1.0 - smoothstep(0.4, 1.4, h);
	}
}

void fragment() {
	vec3 c = texture(tex, UV).rgb;
	if (stone) {
		vec3 n = texture(tex_n, UV).xyz * 2.0 - 1.0;
		NORMAL = normalize(onx * n.x + ony * n.y + onz * n.z);
		c = mix(vec3(dot(c, vec3(0.33))), c, 0.5) * mix(vec3(0.95, 0.92, 0.86), vec3(1.9, 1.8, 1.65), hue) * mix(1.0, 0.5, low);
	} else {
		c *= mix(0.7, 1.25, hue);
	}
	ALBEDO = c;
	ROUGHNESS = mix(0.92, 0.5, stone ? low : 0.0);
	SPECULAR = 0.3;
}
