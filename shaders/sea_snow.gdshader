shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Hạt lơ lửng trong nước (AM3): một lưới tấm nhỏ, vị trí cuộn quanh máy quay ngay trong shader nên không tốn CPU.
// UV2 = số ngẫu nhiên. Đêm: vài hạt là sinh vật phát sáng, loé khi có người quẫy nước gần đó.
#include "res://shaders/sea_light.gdshaderinc"
uniform float box = 15.0;
uniform vec3 water = vec3(0.10, 0.22, 0.24);     // sáng theo ánh nước lúc đó (world.gd truyền)
uniform float amount = 1.0;

varying float fade;
varying float spark;

void vertex() {
	vec3 seed = vec3(UV2, fract(UV2.x * 91.7 + UV2.y * 37.3));
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = seed * box;
	p += vec3(TIME * 0.05 + 0.18 * sin(TIME * 0.4 + seed.z * 30.0), -TIME * (0.03 + 0.05 * seed.y), TIME * 0.03 + 0.15 * cos(TIME * 0.33 + seed.x * 30.0));
	p = mod(p - cam, box) - box * 0.5;
	float d = length(p);
	fade = smoothstep(box * 0.5, box * 0.28, d) * smoothstep(0.25, 0.9, d) * step(cam.y + p.y, -0.15) * step(seed.x * 0.999, amount);
	float night = 1.0 - smoothstep(0.08, 0.4, sea_sun.w);
	float stir = 1.0 - smoothstep(0.6, 2.8, length(cam + p - sea_push.xyz));
	spark = step(0.80, seed.z) * max(night, smoothstep(26.0, 40.0, -cam.y) * 0.7) * (0.25 + 0.75 * stir) * pow(0.5 + 0.5 * sin(TIME * (1.0 + seed.y * 2.0) + seed.x * 60.0), 3.0);
	float s = mix(0.0022, 0.0075, seed.y * seed.y) * (1.0 + spark * 1.3);
	vec3 r = INV_VIEW_MATRIX[0].xyz, u = INV_VIEW_MATRIX[1].xyz;
	vec3 w = cam + p + (r * (UV.x - 0.5) + u * (UV.y - 0.5)) * 2.0 * s;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	float a = 1.0 - smoothstep(0.35, 1.0, length(UV * 2.0 - 1.0));
	ALBEDO = mix(water * 2.2, vec3(0.25, 0.95, 1.0) * 1.6, clamp(spark, 0.0, 1.0));
	ALPHA = a * fade * mix(0.42, 1.0, clamp(spark, 0.0, 1.0));
	if (CAMERA_POSITION_WORLD.y > 0.1) {
		discard;
	}
}
