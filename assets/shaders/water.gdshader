shader_type spatial;
render_mode specular_schlick_ggx;
// 탁한(불투명) 물: 물고기가 보이지 않도록 투명도 없이 반사/물결만 표현

uniform vec4 water_color : source_color = vec4(0.16, 0.36, 0.34, 1.0);
uniform float flow_speed = 0.0;
uniform float wave_strength = 0.06;

varying vec3 world_pos;

float waves(vec2 p, float t) {
	return sin(p.x * 0.6 + t * 1.3) * cos(p.y * 0.5 + t * 1.1);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = world_pos.xz + vec2(TIME * flow_speed, 0.0);
	VERTEX.y += waves(p, TIME) * wave_strength;
}

void fragment() {
	vec2 p = world_pos.xz + vec2(TIME * flow_speed * 2.0, 0.0);
	float n1 = sin(p.x * 1.7 + TIME * 1.9) * sin(p.y * 1.3 - TIME * 1.4);
	float n2 = sin(p.x * 3.1 - TIME * 2.3 + p.y * 2.2) * 0.5;
	float n = n1 + n2;
	NORMAL_MAP = normalize(vec3(0.5 + n * 0.07, 0.5 + n2 * 0.07, 1.0));
	ALBEDO = mix(water_color.rgb * 0.85, water_color.rgb * 1.2, clamp(n * 0.25 + 0.5, 0.0, 1.0));
	ROUGHNESS = 0.06;
	METALLIC = 0.15;
	SPECULAR = 0.7;
}
