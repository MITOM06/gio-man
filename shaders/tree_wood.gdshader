shader_type spatial;
render_mode diffuse_burley;

// Thân, cành lớn của cây (tools/nature/tree.py). Màu đỉnh: r = phần trời thấy được, g = độ mềm, b = 1 thì lấy ảnh vỏ cành.

#include "res://shaders/veg.gdshaderinc"

uniform sampler2D trunk : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D trunk_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D branch : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int lod = 3;
uniform vec3 tint = vec3(1.0);

varying float fade_a;
varying float fade_b;
varying float snow;
varying float high;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	fade_a = 1.0;
	fade_b = 1.0;
	bool drop = false;
	if (lod == 0) {
		fade_a = near_k(root, CAMERA_POSITION_WORLD);
		drop = fade_a <= 0.0;
	} else if (lod == 1) {
		fade_b = 1.0 - near_k(root, CAMERA_POSITION_WORLD);
		fade_a = mid_k(root, CAMERA_POSITION_WORLD);
		drop = fade_a <= 0.0 || fade_b <= 0.0;
	}
	snow = lod == 3 ? 0.0 : INSTANCE_CUSTOM.x;
	high = w.y - root.y;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * sway(w, root, max(high, 0.0), COLOR.g, TIME));
	if (drop) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (lod < 2) {
		float n = ign(FRAGCOORD.xy);
		if (n >= fade_a || 1.0 - n > fade_b) {
			discard;
		}
	}
	vec3 c;
	if (COLOR.b > 0.5) {
		c = texture(branch, UV).rgb;
	} else {
		c = texture(trunk, UV).rgb;
		vec3 nm = texture(trunk_n, UV).xyz * 2.0 - 1.0;
		NORMAL = normalize(NORMAL * max(nm.z, 0.2) + (TANGENT * nm.x + BINORMAL * nm.y) * 1.1);
	}
	// Chân thân lấm đất, rêu.
	c *= mix(vec3(0.55, 0.52, 0.42), vec3(1.0), smoothstep(-0.1, 0.9, high));
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	c = mix(c * tint, vec3(0.62, 0.66, 0.73), snow * smoothstep(0.35, 0.7, wn.y));
	ALBEDO = c * (0.35 + 0.65 * COLOR.r);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	AO = 0.4 + 0.6 * COLOR.r;
	AO_LIGHT_AFFECT = 0.2;
}
