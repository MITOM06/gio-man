shader_type spatial;
render_mode cull_back;

// Vũ khí, vỏ, dây đeo (scripts/arms_mesh.gd, weapons.gd, worn_gear.gd): mỗi món một bề mặt, một lệnh vẽ.
// COLOR.rgb = màu (sRGB), COLOR.a = loại chất liệu / 5: 0 kim loại, 1 gỗ, 2 da, 3 mỏ cò (kim loại, xoay được), 4 que thông.
// UV = mét dọc theo vòng / dọc theo thân (để vân không trôi khi lưới đổi dáng theo xương).
// UV2.x = độ nhám + 2 * nhóm (0 luôn hiện, 1 kiếm trong vỏ, 2 súng ở chỗ đeo); UV2.y = độ kim loại.

// x: mỏ cò đã lên (1) hay đã đập xuống (0); y: giấu que thông (đang cầm trên tay); z: giấu kiếm trong vỏ; w: giấu súng ở chỗ đeo.
instance uniform vec4 arm = vec4(1.0, 0.0, 0.0, 0.0);

const vec3 COCK_PIVOT = vec3(0.0, 0.058, 0.0);

varying flat float kind;
varying vec2 rm;

float h21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	kind = floor(COLOR.a * 5.0 + 0.5);
	float part = floor(UV2.x * 0.5);
	rm = vec2(UV2.x - part * 2.0, UV2.y);
	if (kind == 3.0 && part == 0.0) {        // súng ở chỗ đeo: mỏ cò đã dựng sẵn (toạ độ đã theo thân người)
		float a = -arm.x * 0.85;
		float s = sin(a);
		float c = cos(a);
		vec3 p = VERTEX - COCK_PIVOT;
		VERTEX = COCK_PIVOT + vec3(p.x, c * p.y - s * p.z, s * p.y + c * p.z);
		NORMAL = vec3(NORMAL.x, c * NORMAL.y - s * NORMAL.z, s * NORMAL.y + c * NORMAL.z);
	}
	if ((kind == 4.0 && arm.y > 0.5) || (part == 1.0 && arm.z > 0.5) || (part == 2.0 && arm.w > 0.5)) {
		VERTEX = vec3(0.0);
	}
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	vec3 col = COLOR.rgb;
	float rough = rm.x;
	float metal = rm.y;
	// Vân nhỏ mờ dần khi mỗi điểm ảnh to hơn hạt vân (khỏi nhấp nháy ở xa).
	float px = max(length(dFdx(UV)), length(dFdy(UV)));
	float near = 1.0 - smoothstep(0.0008, 0.0045, px);
	if (kind == 1.0) {
		float g = vnoise(UV * vec2(420.0, 14.0)) * 0.65 + vnoise(UV * vec2(1300.0, 40.0)) * 0.35;
		col *= mix(1.0, 0.62 + 0.72 * g, near);
		rough += (g - 0.5) * 0.18 * near;
	} else if (kind == 2.0) {
		float g = vnoise(UV * 520.0) * 0.6 + vnoise(UV * 90.0) * 0.4;
		col *= mix(1.0, 0.66 + 0.68 * g, near);
		rough += (g - 0.5) * 0.22 * near;
	} else {
		// Thép đã dùng: vết mài dọc, đốm xỉn.
		float g = vnoise(UV * vec2(1500.0, 70.0));
		float spot = smoothstep(0.55, 0.85, vnoise(UV * vec2(120.0, 60.0)) * 0.7 + vnoise(UV * 330.0) * 0.3);
		col *= mix(1.0, (0.88 + 0.20 * g) * (1.0 - 0.30 * spot), near);
		rough += ((g - 0.5) * 0.10 + spot * 0.16) * near;
	}
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.08, 1.0);
	METALLIC = metal;
	SPECULAR = 0.45;
}
