shader_type spatial;
render_mode diffuse_burley, cull_disabled;

// Vật quét ảnh chìm dưới biển hoặc để trong hang (AM3): ảnh theo UV + lớp bám. growth = 0 cho đồ còn khô.
#include "res://shaders/sea_light.gdshaderinc"
#include "res://shaders/sea_growth.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;        // màu, alpha = độ hở
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic, repeat_enable;                    // pháp tuyến xy + nhám
uniform vec3 tint = vec3(1.0);
uniform float fade = 0.0;             // bạc màu vì ngâm nước

varying vec3 wpos;
varying vec3 pp;
varying vec3 pn;
varying vec3 wn0;
varying vec3 bx;
varying vec3 by;
varying vec3 bz;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bx = normalize(MODEL_MATRIX[0].xyz);
	by = normalize(MODEL_MATRIX[1].xyz);
	bz = normalize(MODEL_MATRIX[2].xyz);
	wn0 = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	pp = VERTEX * length(MODEL_MATRIX[1].xyz) + fract(MODEL_MATRIX[3].xyz * 0.37) * 3.0;
	pn = NORMAL;
}

void fragment() {
	vec4 t = texture(tex, UV);
	vec3 q = texture(tex_n, UV).xyz;
	vec3 n = normalize(NORMAL);
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec2 ux = dFdx(UV), uy = dFdy(UV);
	vec3 T = dx * uy.y - dy * ux.y;
	vec3 B = dy * ux.x - dx * uy.x;
	float m = max(dot(T, T), dot(B, B));
	vec3 bn = vec3(0.0);
	if (m > 1e-18) {
		bn = (T * (q.x - 0.5) - B * (q.y - 0.5)) * inversesqrt(m) * 2.0 * sign(ux.x * uy.y - ux.y * uy.x);
	}
	float dep = -wpos.y;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec3 c = t.rgb * tint;
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.0, 0.96, 0.86), fade);
	vec3 g = vec3(0.0);
	float gk = 0.0;
	if (growth > 0.0 && dep > 0.0) {
		vec3 an = pow(abs(normalize(pn)), vec3(5.0));
		an /= an.x + an.y + an.z;
		vec3 c0 = c;
		grow(c, g, dot(t.rgb, vec3(0.33)), an, pp, wn0.y, t.a, dep);
		gk = clamp(length(c - c0) * 12.0, 0.0, 1.0);
	}
	vec3 gv = (VIEW_MATRIX * vec4(bx * g.x + by * g.y + bz * g.z, 0.0)).xyz;
	n = normalize(n + bn * (1.0 - gk * 0.8) + gv);
	if (!FRONT_FACING) {
		n = -n;
	}
	NORMAL = n;
	c *= mix(0.45, 1.0, t.a);
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	ALBEDO = dep > 0.0 ? sea_light(c, wpos, up, dist) : c;
	ROUGHNESS = mix(q.z, 0.92, gk);
	SPECULAR = 0.35;
	AO = t.a;
}
