shader_type canvas_item;
// Viền đỏ khi trúng đòn (flash), viền sẫm đập khi sắp gục (low_hp) và tối đa 3 cung chỉ hướng bị đánh.

uniform float flash = 0.0;
uniform float low_hp = 0.0;
uniform float aspect = 1.78;
uniform vec3 hits[3];     // xy = hướng trên màn hình (đã chuẩn hoá), z = độ đậm

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, 2.0);
	float edge = smoothstep(0.55, 1.35, length(p));
	float a = edge * clamp(flash * 0.8 + low_hp * 0.85, 0.0, 0.85);
	vec3 col = mix(vec3(0.55, 0.02, 0.0), vec3(0.22, 0.0, 0.0), clamp(low_hp - flash, 0.0, 1.0));
	vec2 q = vec2(p.x * aspect, p.y);
	float r = length(q);
	vec2 d = q / max(r, 0.001);
	float arc = 0.0;
	for (int i = 0; i < 3; i++) {
		if (hits[i].z <= 0.0) {
			continue;
		}
		float c = dot(d, hits[i].xy);
		// Cung mảnh quanh tâm màn hình, đậm giữa, thuôn hai đầu; kèm quầng đỏ lan ra mép phía đó.
		float taper = smoothstep(0.86, 1.0, c);
		float width = 0.028 * taper + 0.001;
		float band = 1.0 - smoothstep(width * 0.6, width, abs(r - 0.46));
		float glow = smoothstep(0.75, 1.0, c) * smoothstep(0.5, 1.5, length(p)) * 0.6;
		arc = max(arc, max(band * taper, glow) * hits[i].z);
	}
	col = mix(col, vec3(0.95, 0.12, 0.05), arc);
	COLOR = vec4(col, max(a, arc * 0.9));
}
