shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Tán lá (scripts/tree_mesh.gd): cắt theo độ trong suốt của ảnh lá, lá rung theo gió, nắng xuyên qua lá,
// mỗi cây đậm nhạt một chút theo chỗ đứng.

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);

varying float shade;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y, 0.0, 1.5);
	float sway = sin(TIME * 1.3 + root.x * 0.21 + root.z * 0.13) + 0.35 * sin(TIME * 4.2 + w.x * 1.7 + w.y * 2.3 + w.z);
	VERTEX.x += sway * 0.012 * h * h;
	VERTEX.z += sway * 0.008 * h * h;
	shade = COLOR.r * mix(0.82, 1.12, fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453));
}

void fragment() {
	vec4 t = texture(tex, UV);
	// Ở xa ảnh lá thu nhỏ bị mờ dần: nâng độ đục để tán không thưa đi.
	float lod = textureQueryLod(tex, UV).y;
	ALPHA = t.a * (1.0 + max(lod, 0.0) * 0.28);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(tex, 0));
	ALBEDO = t.rgb * tint * shade;
	ROUGHNESS = 0.78;
	SPECULAR = 0.25;
	BACKLIGHT = ALBEDO * 0.55;
	// Mặt sau của thẻ lá sáng như mặt trước (pháp tuyến đặt theo khối tán).
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
