shader_type canvas_item;
// AQ5: thớ giấy, vết ố và mép cháy nắng nhân lên mọi nét vẽ của hải đồ. Vết ố dính theo tờ bản đồ khi kéo.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec2 view = vec2(1600.0, 900.0);      // cỡ khung hình logic
uniform vec2 slide = vec2(0.0);               // chỗ tâm hải đồ trên khung hình
uniform vec4 frame = vec4(0.0, 0.0, 1600.0, 900.0);   // ô hải đồ (x, y, rộng, cao): tối dần sát mép

void fragment() {
	vec2 px = FRAGCOORD.xy * SCREEN_PIXEL_SIZE * view;
	vec2 p = (px - slide) / 900.0;
	float big = texture(noise, p * 0.55).r;
	float mid = texture(noise, p * 2.1 + 0.37).r;
	float fine = texture(noise, p * vec2(9.0, 13.0)).r;
	float k = 1.0 + (big - 0.5) * 0.12 + (mid - 0.5) * 0.06 + (fine - 0.5) * 0.12;
	float stain = smoothstep(0.60, 0.74, big) * 0.10;
	vec2 e = min(px - frame.xy, frame.xy + frame.zw - px);
	float edge = 1.0 - smoothstep(0.0, 130.0, min(e.x, e.y) + (mid - 0.5) * 70.0);
	COLOR.rgb *= k * mix(vec3(1.0), vec3(0.86, 0.74, 0.56), stain + edge * 0.42);
}
