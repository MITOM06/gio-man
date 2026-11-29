shader_type sky;

// Bầu trời: dải màu theo giờ (daynight.gd đặt), mặt trời, hai lớp mây được nắng chiếu, sao đêm.
// Mây lấy từ một ảnh nhiễu nên rẻ; mặt biển phản chiếu bầu trời này qua bản đồ phản xạ của Godot.

uniform vec3 top_color : source_color = vec3(0.16, 0.38, 0.72);
uniform vec3 horizon_color : source_color = vec3(0.66, 0.80, 0.92);
uniform vec3 ground_color : source_color = vec3(0.05, 0.16, 0.28);
uniform float energy = 1.0;
uniform vec3 sun_dir = vec3(0.3, 0.7, 0.4);
uniform vec3 sun_color : source_color = vec3(1.0, 0.96, 0.88);
uniform float sun_power = 1.0;       // 0 khi mặt trời lặn hoặc bị mây che
uniform float cloud_cover = 0.38;    // 0 quang .. 1 phủ kín
uniform float storm = 0.0;
uniform vec2 cloud_shift = vec2(0.0);
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform float star_alpha = 0.0;

float cloud_density(vec2 uv, float cover) {
	float big = texture(cloud_noise, uv * 0.23 + cloud_shift).r;
	float mid = texture(cloud_noise, uv * 0.71 + cloud_shift * 1.7 + vec2(0.37, 0.11)).r;
	float fine = texture(cloud_noise, uv * 2.3 + cloud_shift * 2.6 + vec2(0.71, 0.53)).r;
	float n = big * 0.60 + mid * 0.28 + fine * 0.12;
	float edge = mix(0.72, 0.18, cover);
	return smoothstep(edge, edge + 0.20, n);
}

// Sao: mỗi ô trên vòm trời nhiều nhất một chấm nhỏ, đậm nhạt khác nhau.
float star_field(vec3 dir) {
	vec3 p = dir * 210.0;
	vec3 cell = floor(p);
	float h = fract(sin(dot(cell, vec3(127.1, 311.7, 74.7))) * 43758.5453);
	if (h < 0.965) {
		return 0.0;
	}
	vec3 jitter = vec3(fract(h * 17.0), fract(h * 113.0), fract(h * 431.0)) * 0.5 + 0.25;
	return smoothstep(0.22, 0.04, length(p - cell - jitter)) * (0.35 + 2.2 * pow(fract(h * 53.0), 3.0));
}

void sky() {
	float up = EYEDIR.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(up, 0.0, 1.0), 0.45));
	if (up < 0.0) {
		col = mix(horizon_color, ground_color, pow(clamp(-up * 3.0, 0.0, 1.0), 0.6));
	}

	float sd = max(dot(EYEDIR, sun_dir), 0.0);
	// Quầng sáng quanh mặt trời, rồi đĩa mặt trời.
	col += sun_color * sun_power * (pow(sd, 6.0) * 0.12 + pow(sd, 80.0) * 0.35);
	col += sun_color * sun_power * smoothstep(0.99955, 0.99985, sd) * 12.0;

	if (up > 0.004) {
		if (star_alpha > 0.001 && !AT_CUBEMAP_PASS) {
			col += vec3(0.85, 0.90, 1.0) * star_field(EYEDIR) * star_alpha * smoothstep(0.0, 0.12, up);
		}

		vec2 uv = EYEDIR.xz / (up + 0.16) * 0.55;
		float d = cloud_density(uv, cloud_cover);
		if (d > 0.001) {
			// Lấy thêm một mẫu lệch về phía mặt trời: chỗ phía nắng ít mây thì sáng, nhiều mây thì tối.
			vec2 toward = sun_dir.xz * 0.09;
			float shade = cloud_density(uv + toward, cloud_cover);
			float lit = clamp(1.0 - shade * 0.75, 0.0, 1.0);
			float lum = dot(horizon_color, vec3(0.299, 0.587, 0.114));
			vec3 base = mix(horizon_color, top_color, 0.35) * 0.85;
			vec3 bright = vec3(lum) * 0.62 + sun_color * (0.25 + 0.75 * clamp(sun_power, 0.0, 1.0)) * 0.52 * clamp(lum * 1.6, 0.0, 1.0);
			vec3 cc = mix(base, bright, lit);
			// Viền mây sáng lên khi nhìn về phía mặt trời.
			cc += sun_color * sun_power * pow(sd, 9.0) * (1.0 - d) * 0.9;
			// Bão: mây đen cuộn thành tảng, chỗ dày chỗ mỏng.
			if (storm > 0.001) {
				float roll = texture(cloud_noise, uv * 0.47 + cloud_shift * 2.2 + vec2(0.19, 0.63)).r;
				cc = mix(cc, cc * vec3(0.36, 0.39, 0.45) * mix(0.45, 1.9, smoothstep(0.32, 0.68, roll)), storm);
			}
			col = mix(col, cc, d * smoothstep(0.004, 0.16, up));
		}
	}
	COLOR = col * energy;
}
