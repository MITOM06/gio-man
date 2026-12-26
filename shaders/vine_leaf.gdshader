shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Cụm lá và chùm nho gắn trên luống nho khi đứng gần (scripts/euro_props.gd vine_leaves). Lá cắt theo ảnh lá chung của cây;
// COLOR.r = đậm nhạt, COLOR.a = 0 là quả nho (không dùng ảnh lá). Gộp một mặt để mỗi ô chỉ tốn một lệnh vẽ.

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(0.80, 0.90, 0.62);
uniform vec3 grape_a : source_color = vec3(0.10, 0.03, 0.13);
uniform vec3 grape_b : source_color = vec3(0.36, 0.17, 0.42);

varying float shade;
varying float grape;
varying vec3 lp;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sway = sin(TIME * 1.5 + root.x * 0.4 + root.z * 0.3) + 0.4 * sin(TIME * 4.4 + root.x + VERTEX.y * 5.0);
	VERTEX.x += sway * 0.012 * VERTEX.y;
	shade = COLOR.r * mix(0.8, 1.12, fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453));
	grape = 1.0 - COLOR.a;
	lp = VERTEX;
}

void fragment() {
	if (grape > 0.5) {
		// Quả tròn xếp so le: hai lưới lệch nửa ô trên mặt chùm.
		vec2 u = UV;
		u.x += 0.5 * mod(floor(u.y), 2.0);
		float d = length(fract(u) - 0.5);
		float b = 1.0 - smoothstep(0.1, 0.56, d);
		ALBEDO = mix(grape_a, grape_b, b);
		ROUGHNESS = 0.4;
		SPECULAR = 0.5;
	} else {
		vec4 t = texture(tex, UV);
		float lod = textureQueryLod(tex, UV).y;
		if (t.a * (1.0 + max(lod, 0.0) * 0.28) < 0.45) {
			discard;
		}
		ALBEDO = t.rgb * tint * shade;
		ROUGHNESS = 0.78;
		SPECULAR = 0.25;
		BACKLIGHT = ALBEDO * 0.55;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
