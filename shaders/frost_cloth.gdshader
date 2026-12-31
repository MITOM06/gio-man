shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

// Buồm chết cứng trong băng: vải bố ố xám, mép dưới tưa sợi, thủng lỗ, đuôi vải đóng băng, tuyết bám nếp.
// UV = mét trên vải; UV2 = (còn cách mép dưới bao nhiêu mét, hạt giống của khổ vải).

uniform sampler2D cloth_a : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloth_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 ln;

void vertex() {
	ln = NORMAL;
}

float h1(float p) {
	return fract(sin(p * 127.1 + 3.7) * 43758.5453);
}

void fragment() {
	float seed = UV2.y;
	float n1 = texture(noise, UV * 0.11 + seed).r;
	float n2 = texture(noise, UV * vec2(0.55, 0.38) + seed * 1.7).r;
	float n3 = texture(noise, UV * vec2(1.9, 0.7) + seed).r;
	float px = fwidth(UV.x);
	// Mép dưới: răng cưa lớn nhỏ rồi tới sợi rủ.
	float left = UV2.x - n2 * 0.55 - n3 * 0.30 + 0.10;
	if (left < 0.0) {
		float k = UV.x / 0.03;
		float th = h1(floor(k) + seed);
		if (px > 0.02 || th < 0.55 || -left > 0.45 * th * th || abs(fract(k) - 0.5) > 0.22) {
			discard;
		}
	}
	// Lỗ mục, nhiều dần về phía dưới; sát xà thì vải còn lành.
	float hole = n1 * 0.65 + n3 * 0.42;
	float edge = 0.80 - 0.10 * smoothstep(3.0, 0.5, UV2.x) + 0.3 * smoothstep(0.7, 0.1, UV.y);
	if (hole > edge) {
		discard;
	}
	float frayed = max(1.0 - smoothstep(0.0, 0.10, left), smoothstep(edge - 0.05, edge, hole));
	vec3 c = vec3(0.60, 0.58, 0.52) * mix(1.0, texture(cloth_a, UV * 1.7).r * 2.0, 0.6);
	float bolt = abs(fract(UV.x / 0.6) - 0.5) * 0.6;
	c *= 1.0 - 0.22 * smoothstep(0.012 + px, 0.0, 0.30 - bolt);
	c = mix(c, vec3(0.40, 0.36, 0.29), smoothstep(0.40, 0.90, n1 * 0.6 + n2 * 0.4) * 0.45);      // ố
	c = mix(c, c * 0.55, frayed * 0.6);
	vec3 lin = pow(c, vec3(2.2));
	float ice = (1.0 - smoothstep(0.1, 1.3, left)) * 0.55 + smoothstep(0.35, 0.8, abs(ln.y)) * 0.7 + smoothstep(0.55, 0.75, n1) * 0.35;
	ice *= 0.4 + 0.8 * n3;
	lin = mix(lin, vec3(0.62, 0.69, 0.77), clamp(ice, 0.0, 0.85));
	ALBEDO = lin;
	ROUGHNESS = mix(0.92, 0.45, clamp(ice, 0.0, 1.0));
	SPECULAR = 0.35;
	BACKLIGHT = lin * 0.35;
	vec3 g = vec3(dFdx(n2), dFdy(n2), 0.0);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 gr = g.x * dx / max(dot(dx, dx), 1e-7) + g.y * dy / max(dot(dy, dy), 1e-7);
	NORMAL = normalize(NORMAL - gr * 0.10 / (1.0 + length(gr) * 0.10));
}
