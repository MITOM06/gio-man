shader_type spatial;
render_mode cull_disabled;

// San hô, bọt biển, tảo, sinh vật bám đáy (scripts/sea_flora.gd): màu đỉnh (sRGB) x màu từng cây của MultiMesh.
// Đung đưa theo dòng nước (sway), vệt nắng trên mặt ngửa, càng sâu càng tối và ngả xanh.
// COLOR.a = phần phát sáng (sinh vật vùng tối), chỉ dùng khi glow > 0.
uniform float sway = 0.0;
uniform float speed = 1.0;
uniform float glow = 0.0;
uniform float rough = 0.85;
uniform float back = 0.0;          // ánh sáng xuyên qua lá mỏng
uniform float far = 0.0;

#include "res://shaders/sea_light.gdshaderinc"

varying vec3 wpos;
varying vec4 vc;
varying float seed;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	VERTEX *= sea_far(o, CAMERA_POSITION_WORLD, far);
	seed = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	if (sway > 0.0) {
		float k = VERTEX.y * VERTEX.y * 0.08 * sway;
		VERTEX.x += sin(TIME * 1.3 * speed + o.x * 0.7 + o.z * 0.4 + VERTEX.y * 0.9) * k;
		VERTEX.z += cos(TIME * 1.1 * speed + o.z * 0.6 + VERTEX.y * 0.7) * k * 0.6;
	}
	vc = COLOR;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 lin = pow(max(vc.rgb, vec3(0.0)), vec3(2.2));
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	lin = sea_light(lin, wpos, up, length(wpos - CAMERA_POSITION_WORLD));
	ALBEDO = lin;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	if (back > 0.0) {
		BACKLIGHT = lin * back;
	}
	if (glow > 0.0) {
		EMISSION = pow(max(vc.rgb, vec3(0.0)), vec3(2.2)) * vc.a * glow * (0.62 + 0.38 * sin(TIME * (0.7 + seed) + seed * 40.0));
	}
}
