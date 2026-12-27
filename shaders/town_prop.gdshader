shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Đồ vật phố quét ảnh (tools/town/props.py): mọi món chung một atlas. c_tex = màu + kim loại, n_tex = pháp tuyến x, y + độ nhám.
// Tiếp tuyến tính bằng đạo hàm màn hình (lưới gộp trong GeoKit.Batch không cần mang TANGENT).

uniform sampler2D c_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D n_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise_a : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float gain = 1.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 c = texture(c_tex, UV);
	vec3 n = texture(n_tex, UV).xyz;
	vec3 N = normalize(wnrm);
	vec3 dx = dFdx(wpos);
	vec3 dy = dFdy(wpos);
	vec2 ux = dFdx(UV);
	vec2 uy = dFdy(UV);
	vec3 a1 = cross(dy, N);
	vec3 a2 = cross(N, dx);
	float sg = sign(dot(dx, a1));
	vec3 t = (a1 * ux.x + a2 * uy.x) * sg;
	vec3 b = -(a1 * ux.y + a2 * uy.y) * sg;
	float k = inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-20));
	vec2 q = n.xy * 2.0 - 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(N + (t * q.x + b * q.y) * k), 0.0)).xyz);
	// Mỗi chỗ trên phố một sắc hơi khác, mặt trên bám bụi.
	float v = texture(noise_a, wpos.xz * 0.11).r;
	vec3 col = c.rgb * gain * mix(0.82, 1.16, v);
	float dust = smoothstep(0.55, 1.0, N.y) * texture(noise_a, wpos.xz * 0.9).r * (1.0 - c.a);
	ALBEDO = mix(col, vec3(0.30, 0.26, 0.20), dust * 0.22);
	ROUGHNESS = clamp(n.z + dust * 0.1, 0.12, 1.0);
	METALLIC = c.a;
	SPECULAR = 0.4;
}
