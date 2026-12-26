shader_type spatial;
render_mode cull_disabled;

// Áo da lông của bộ tộc phương bắc (scripts/human_fur.gd). Danh sách instance uniform phải GIỐNG HỆT
// shaders/human_body.gdshader (cùng thứ tự) vì hai mặt của một mesh dùng chung bộ tham số từng người.
// CUSTOM0.xyz = toạ độ đứng nghỉ (tư thế chữ T); UV2.x = loại: 0 áo / quần / ủng / găng bám thân, 1 vạt áo,
// 2 viền lông, 3 mũ trùm, 4 thắt lưng, 5 đồ đeo (màu đỉnh); UV2.y = vị trí dọc vạt (0 trên .. 1 gấu), ở ủng là độ gần đế; COLOR.r = ngọn lông.

uniform float waist = 1.02;
uniform float collar = 1.51;
uniform float shoulder_x = 0.18;
uniform float armpit_y = 1.28;
uniform float wrist_x = 0.69;
uniform float knee = 0.54;
uniform float ankle = 0.09;

instance uniform vec3 c_shirt = vec3(0.8);       // da áo
instance uniform vec4 c_vest = vec4(0.0);        // lông viền
instance uniform vec3 c_sash = vec3(0.3);        // thắt lưng, găng, hoa văn sẫm
instance uniform vec3 c_trousers = vec3(0.2);
instance uniform vec3 c_boots = vec3(0.05);
instance uniform vec3 skin_mul = vec3(1.0);
instance uniform vec4 cut = vec4(1.0, 0.0, 0.0, 1.0);   // x: 1 áo lật lông ra ngoài / 0 mặt da; y: kiểu mảng vai; z: 1 giấu vạt áo (ngồi xuồng)
instance uniform float wound = 0.0;

varying vec3 rp;
varying flat int kind;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float band(float v, float a, float b) {
	return smoothstep(a - 0.002, a + 0.002, v) * (1.0 - smoothstep(b - 0.002, b + 0.002, v));
}

void vertex() {
	rp = CUSTOM0.xyz;
	kind = int(UV2.x + 0.5);
}

void fragment() {
	// Ngồi xuồng: vạt áo nhét dưới vành, ống ủng nằm dưới mặt boong.
	if (cut.z > 0.5 && ((kind == 1 && UV2.y > 0.12) || (kind == 2 && UV2.y > 0.5) || rp.y < knee + 0.02)) discard;
	float ax = abs(rp.x);
	bool arm = ax > shoulder_x && rp.y > armpit_y;
	// Sợi lông chạy dọc chi / dọc thân.
	vec2 q = arm ? vec2(rp.y * 1.0 + rp.z * 1.3, ax) : vec2(ax + rp.z * 1.1, rp.y);
	float strand = vnoise(q * vec2(420.0, 46.0)) * 0.6 + vnoise(q * vec2(190.0, 24.0) + 5.0) * 0.4;
	float clump = vnoise(q * vec2(60.0, 16.0) + 11.0);
	float patchy = vnoise(q * vec2(9.0, 5.0) + c_shirt.xy * 40.0);
	vec3 c = c_shirt;
	float furry = cut.x;
	float rough = 0.96;
	if (kind == 2) {
		c = c_vest.rgb * (0.50 + 0.75 * COLOR.r) * (0.72 + 0.5 * vnoise(rp.xy * 180.0 + rp.z * 90.0));
		furry = 1.0;
	} else if (kind == 5) {
		c = COLOR.rgb;
		furry = 0.0;
		rough = 0.6;
	} else {
		if (kind == 0) {
			if (arm && ax > wrist_x - 0.015) {
				c = c_sash * 0.9;                       // găng da
				furry = 0.0;
			} else if (rp.y < knee - 0.07) {
				c = c_boots;                            // ủng da lông
				furry *= smoothstep(ankle + 0.02, ankle + 0.06, rp.y);
				float bt = knee - 0.07;
				c = mix(c, c_vest.rgb, band(rp.y, bt - 0.075, bt - 0.055));
				c = mix(c, c_sash, band(rp.y, bt - 0.050, bt - 0.036));
				c *= mix(1.0, 0.42, smoothstep(0.60, 0.68, UV2.y));   // đế sẫm
			} else if (!arm && rp.y < waist - 0.02) {
				c = c_trousers;
				furry = max(furry, 0.7);
			} else {
				float neck = collar + 0.012 - max(rp.z, 0.0) * 0.35 + max(-rp.z, 0.0) * 0.1;
				if (!arm && rp.y > neck) discard;
				// Mảng vai khác màu, đường ráp giữa ngực, hai băng ở cổ tay.
				float yoke = arm ? 1.0 : smoothstep(0.0, 0.004, rp.y - (collar - 0.17 - 0.05 * cos(rp.x * 14.0)));
				if (arm) yoke = 1.0 - smoothstep(0.0, 0.004, ax - (shoulder_x + 0.07));
				c = mix(c, mix(c_shirt, c_vest.rgb, 0.45), yoke * cut.y);
				if (arm) {
					c = mix(c, c_vest.rgb, band(ax, wrist_x - 0.115, wrist_x - 0.095));
					c = mix(c, c_sash, band(ax, wrist_x - 0.088, wrist_x - 0.074));
				} else if (rp.z > 0.0) {
					c *= 1.0 - 0.35 * (1.0 - smoothstep(0.002, 0.007, ax));
				}
			}
		} else if (kind == 1) {
			c = mix(c, c_vest.rgb, band(UV2.y, 0.66, 0.74));
			c = mix(c, c_sash, band(UV2.y, 0.77, 0.83));
		} else if (kind == 4) {
			c = c_sash;
			furry = 0.0;
			rough = 0.7;
		}
		if (kind == 3 || kind == 1) {
			if (!FRONT_FACING) {
				c = c_vest.rgb * 0.62;                  // lót lông bên trong
				furry = 1.0;
			}
		}
		c *= 0.86 + 0.26 * patchy;
	}
	// Mặt lông: sợi sáng tối, chóp lông bắt sáng ở rìa. Mặt da: nhăn nhẹ.
	c *= mix(0.92 + 0.14 * clump, 0.56 + 0.55 * strand + 0.24 * clump, furry);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	c += c * rim * 0.75 * furry;
	if (wound > 0.05 && kind < 2) {
		float w = smoothstep(1.05 - wound * 0.55, 1.15 - wound * 0.45, vnoise(rp.xy * 9.0 + 3.0) + 0.25 * vnoise(rp.xy * 40.0));
		c = mix(c, vec3(0.16, 0.004, 0.002), w * 0.85);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.15;
}
