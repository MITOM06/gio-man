shader_type sky;

// Bầu trời: vòm trời khí quyển + mây có khối do compute vẽ sẵn (scripts/atmos.gd), ở đây chỉ ghép lại rồi thêm đĩa mặt trời,
// trăng, sao. Ảnh mây vẽ xong mất chừng một giây nên trộn hai ảnh gần nhất và dời theo gió cho mây trôi liền mạch.

uniform sampler2D dome : filter_linear, repeat_enable, hint_default_black;
uniform sampler2D cloud_a : filter_linear, repeat_disable, hint_default_transparent;
uniform sampler2D cloud_b : filter_linear, repeat_disable, hint_default_transparent;
uniform sampler2D wx_tex : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float blend = 1.0;
uniform vec4 shift = vec4(0.0);       // xy: gió đã dời ảnh a bao nhiêu km, zw: ảnh b
uniform float map_px = 1536.0;
uniform vec3 sun_dir = vec3(0.3, 0.7, 0.4);
uniform vec3 sun_disc = vec3(30.0);
uniform vec3 moon_dir = vec3(-0.3, 0.7, 0.4);
uniform vec3 moon_disc = vec3(0.0);
uniform float star_alpha = 0.0;
uniform vec3 ground = vec3(0.1);      // sáng hắt từ dưới lên (đất / biển), chỉ vào ánh sáng nền
uniform float amb_gain = 1.0;
uniform vec4 murk = vec4(0.0);        // giông: kẽ mây cũng xám (rgb), a = bao nhiêu

vec2 hemi_uv(vec3 d) {
	vec2 q = d.xz / (abs(d.x) + d.y + abs(d.z));
	return vec2(q.x + q.y, q.x - q.y) * 0.5 + 0.5;
}

// Nội suy bậc ba bằng 4 lần đọc: ảnh mây thưa hơn màn hình nên nội suy thường lộ ô hình thoi.
vec4 cubic(sampler2D t, vec2 uv, float n) {
	vec2 p = uv * n - 0.5;
	vec2 f = fract(p);
	p -= f;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
	vec2 w3 = f * f * f / 6.0;
	vec2 w2 = 1.0 - w0 - w1 - w3;
	vec2 g0 = w0 + w1;
	vec2 g1 = w2 + w3;
	vec2 a = (p - 0.5 + w1 / g0) / n + 0.0;
	vec2 b = (p + 1.5 + w3 / g1) / n + 0.0;
	return (textureLod(t, vec2(a.x, a.y), 0.0) * g0.x + textureLod(t, vec2(b.x, a.y), 0.0) * g1.x) * g0.y
		+ (textureLod(t, vec2(a.x, b.y), 0.0) * g0.x + textureLod(t, vec2(b.x, b.y), 0.0) * g1.x) * g1.y;
}

vec3 drift(vec3 d, vec2 km) {
	float k = 1.7 / max(d.y, 0.03);
	return normalize(vec3(d.x * k + km.x, d.y * k, d.z * k + km.y));
}

vec4 clouds(vec3 d, bool cheap) {
	vec2 ua = hemi_uv(drift(d, shift.xy));
	vec2 ub = hemi_uv(drift(d, shift.zw));
	if (cheap) {
		return mix(textureLod(cloud_a, ua, 0.0), textureLod(cloud_b, ub, 0.0), blend);
	}
	return mix(cubic(cloud_a, ua, map_px), cubic(cloud_b, ub, map_px), blend);
}

float hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

// Sao: mỗi ô trên vòm trời nhiều nhất một chấm; phần lớn mờ, vài ngôi rất sáng, hơi khác màu nhau.
vec3 stars(vec3 dir) {
	vec3 p = dir * 230.0;
	vec3 c = floor(p);
	float h = hash3(c);
	if (h < 0.955) {
		return vec3(0.0);
	}
	vec3 j = vec3(fract(h * 171.0), fract(h * 1131.0), fract(h * 4310.0)) * 0.5 + 0.25;
	float m = pow(fract(h * 531.0), 5.0) * 2.6 + 0.10;
	vec3 tint = mix(vec3(1.0, 0.86, 0.70), vec3(0.76, 0.87, 1.0), fract(h * 77.0));
	return tint * m * smoothstep(0.30, 0.02, length(p - c - j));
}

void sky() {
	vec3 d = EYEDIR;
	float el = asin(clamp(d.y, -1.0, 1.0));
	vec2 duv = vec2(SKY_COORDS.x, 0.5 + 0.5 * sqrt(max(el, 0.0015) / (0.5 * PI)));
	vec3 col = mix(textureLod(dome, duv, 0.0).rgb, murk.rgb, murk.a);
	vec3 up = normalize(vec3(d.x, max(d.y, 0.0005), d.z));
	vec4 c = clouds(up, AT_CUBEMAP_PASS);
	if (AT_CUBEMAP_PASS) {
		col = col * c.a + c.rgb;
		// Nửa dưới bản đồ ánh sáng: sát chân trời vẫn là màu trời (sương xa lấy màu ở đây), sâu hơn là ánh hắt của đất / biển.
		col = mix(col, ground, smoothstep(0.02, 0.30, -d.y));
		COLOR = col * amb_gain;
	} else {
		if (d.y > -0.004) {
			if (star_alpha > 0.001) {
				float band = 1.0 - abs(dot(d, normalize(vec3(0.55, 0.42, -0.72))));
				float dust = texture(wx_tex, d.xz * 0.55 + d.y * 0.3).a;
				float milk = pow(band, 7.0) * (0.35 + 0.9 * dust) * 0.030;
				col += (stars(d) * 0.55 + vec3(0.80, 0.86, 1.0) * milk) * star_alpha * smoothstep(0.0, 0.25, d.y);
			}
			float ca = c.a * c.a;
			float sd = dot(d, sun_dir);
			if (sd > 0.999) {
				float r = acos(min(sd, 1.0)) / 0.0062;
				col += sun_disc * ca * (1.0 - smoothstep(0.86, 1.0, r)) * (0.55 + 0.45 * sqrt(max(1.0 - r * r, 0.0)));
			}
			float md = dot(d, moon_dir);
			if (md > 0.9995 && moon_disc.b > 0.0) {
				vec3 mx = normalize(cross(vec3(0.0, 1.0, 0.0), moon_dir));
				vec2 q = vec2(dot(d, mx), dot(d, cross(moon_dir, mx))) / 0.0145;
				float r2 = dot(q, q);
				float sea = texture(wx_tex, q * 0.085 + vec2(0.21, 0.63)).a * 0.7 + texture(wx_tex, q * 0.3 + 0.4).g * 0.3;
				vec3 face = moon_disc * mix(0.42, 1.0, smoothstep(0.25, 0.75, sea)) * (0.7 + 0.3 * sqrt(max(1.0 - r2, 0.0)));
				col = mix(col, col * 0.2 + face, (1.0 - smoothstep(0.92, 1.0, r2)) * ca);
			}
		}
		if (murk.a > 0.01) {
			// Giông: bụng mây sẫm hẳn trên đầu, kẽ mỏng và dải sát chân trời còn sáng. Chỉ đổi cái mắt nhìn thấy, ánh trời rọi
			// xuống boong giữ nguyên nên tàu vẫn nổi trên nền mây tối.
			float st = murk.a / 0.9;
			float ref = max(dot(murk.rgb, vec3(0.3333)), 0.00001);
			float k = dot(c.rgb, vec3(0.3333)) / ref;
			float dark = pow(clamp(k * 1.05, 0.0, 1.6), 1.4) * mix(0.80, 0.34, smoothstep(0.02, 0.30, d.y));
			c.rgb = mix(c.rgb, vec3(0.90, 0.99, 1.10) * ref * dark, st);
		}
		COLOR = col * c.a + c.rgb;
	}
}
