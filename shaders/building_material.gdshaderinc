// Vật liệu công trình từ ảnh chụp CC0 (vôi, gạch, ngói, gỗ, đá, đất, rơm) — GeoKit.mat().
// Hình dựng bằng GeoKit.Batch (hộp, dầm, ống) có UV tính theo mét và đánh dấu UV2.x = 1:
// vân ảnh bám theo mặt khối (hàng gạch chạy dọc tường dù tường xoay hướng nào), 1 lần lấy mẫu.
// Hình khác (BoxMesh, model) không có dấu đó -> phủ triplanar theo toạ độ thế giới,
// trừ khi vật liệu đặt uv_m > 0 (model có UV đều theo mét, như tường / mái bộ village).
// Cả hai cách đều theo kích thước thật: `tile_m` mét cho một ô ảnh, nên hộp to nhỏ không bị kéo giãn.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_a : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tile_m = 2.0;            // một ô ảnh phủ bao nhiêu mét
uniform float normal_depth = 1.0;
uniform float use_orm = 1.0;           // 0 = ảnh không có ORM: dùng rough_base, không AO
uniform float rough_base = 0.9;
uniform float rough_add = 0.0;
uniform float ao_albedo = 0.35;        // AO trong ảnh làm tối khe (vữa, kẽ ngói) cả dưới nắng
uniform float macro_amount = 0.16;     // loang sáng tối theo mảng lớn cho khỏi lộ ô lặp
uniform float contrast = 1.0;          // < 1: kéo màu ảnh về màu trung bình (vết loang bớt gắt)
uniform float uv_m = 0.0;              // > 0: dùng UV có sẵn của model, uv_m mét cho 1 đơn vị UV (nhà bộ village)

varying vec3 wpos;
varying vec3 wnrm;
varying float metric;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	metric = UV2.x;
}

vec3 unpack_n(vec3 c) {
	return c * 2.0 - 1.0;
}

void fragment() {
	vec3 alb;
	vec3 orm;
	if (metric > 0.5 || uv_m > 0.0) {
		// UV của GeoKit: 1 đơn vị = 2 m; model village: uv_m.
		vec2 uv = UV * ((metric > 0.5 ? 2.0 : uv_m) / tile_m);
		alb = texture(albedo_tex, uv).rgb;
		orm = texture(orm_tex, uv).rgb;
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	} else {
		// Triplanar thế giới, pha trộn gắt để mặt nghiêng ít bị bóng đôi.
		vec3 w = pow(abs(wnrm), vec3(6.0));
		w /= max(w.x + w.y + w.z, 1e-4);
		vec3 p = wpos / tile_m;
		vec2 ux = p.zy;
		vec2 uy = p.xz;
		vec2 uz = p.xy;
		alb = texture(albedo_tex, ux).rgb * w.x + texture(albedo_tex, uy).rgb * w.y + texture(albedo_tex, uz).rgb * w.z;
		orm = texture(orm_tex, ux).rgb * w.x + texture(orm_tex, uy).rgb * w.y + texture(orm_tex, uz).rgb * w.z;
		// Pháp tuyến: cách "whiteout" (Ben Golus), đưa về không gian thế giới rồi về không gian camera.
		vec3 tx = unpack_n(texture(normal_tex, ux).rgb);
		vec3 ty = unpack_n(texture(normal_tex, uy).rgb);
		vec3 tz = unpack_n(texture(normal_tex, uz).rgb);
		tx.xy *= normal_depth;
		ty.xy *= normal_depth;
		tz.xy *= normal_depth;
		tx = vec3(tx.xy + wnrm.zy, abs(tx.z) * wnrm.x);
		ty = vec3(ty.xy + wnrm.xz, abs(ty.z) * wnrm.y);
		tz = vec3(tz.xy + wnrm.xy, abs(tz.z) * wnrm.z);
		vec3 wn = normalize(tx.zyx * w.x + ty.xzy * w.y + tz.xyz * w.z);
		wn = FRONT_FACING ? wn : -wn;
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	}
	if (contrast != 1.0) {
		// Mip nhỏ nhất của ảnh = màu trung bình.
		vec3 avg = textureLod(albedo_tex, vec2(0.5), 12.0).rgb;
		alb = mix(avg, alb, contrast);
	}
	float ao = mix(1.0, orm.r, use_orm);
	float macro = texture(noise_a, wpos.xz * 0.045 + wpos.y * 0.03).r;
	float macro2 = texture(noise_a, wpos.xz * 0.19 + vec2(0.37, 0.11) + wpos.y * 0.11).r;
	vec3 col = alb * tint;
	col *= mix(1.0 - macro_amount, 1.0 + macro_amount * 0.6, macro) * mix(0.94, 1.04, macro2);
	col *= mix(1.0, ao, ao_albedo);
	ALBEDO = col;
	ROUGHNESS = clamp(mix(rough_base, orm.g, use_orm) + rough_add, 0.05, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.4;
	AO = ao;
	AO_LIGHT_AFFECT = 0.15;
}
