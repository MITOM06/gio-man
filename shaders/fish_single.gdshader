shader_type spatial;
render_mode cull_disabled;

// Một con cá lớn (cá mập): chỉ uốn thân, vị trí do script điều khiển.
uniform vec3 tint : source_color = vec3(0.45, 0.52, 0.58);
uniform float wiggle = 0.10;
uniform float beat = 4.0;
uniform float alive = 1.0;

varying vec3 shade;

void vertex() {
	float tw = clamp(0.45 - VERTEX.z, 0.0, 1.2);
	VERTEX.x += sin(TIME * beat + VERTEX.z * 4.0) * wiggle * tw * tw * alive;
	shade = COLOR.rgb;
}

void fragment() {
	ALBEDO = shade * tint;
	ROUGHNESS = 0.5;
}
