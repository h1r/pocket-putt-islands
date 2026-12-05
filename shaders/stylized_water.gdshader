shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.06, 0.62, 0.78);
uniform vec3 deep_color    : source_color = vec3(0.04, 0.30, 0.60);
uniform vec3 foam_color    : source_color = vec3(0.84, 0.97, 1.0);
uniform float wave_speed = 0.75;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float wave_height(vec2 p, float t) {
	float w1 = sin(p.x * 0.24 + t * 1.0 + cos(p.y * 0.19 + t * 0.65));
	float w2 = sin(p.y * 0.30 - t * 0.85 + sin(p.x * 0.17 - t * 0.55));
	return (w1 + w2 * 0.8) * 0.11;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = wave_height(wp.xz, TIME * wave_speed);
	VERTEX.y += h;
	world_pos = wp + vec3(0.0, h, 0.0);
}

void fragment() {
	float t = TIME * wave_speed;
	vec2 p = world_pos.xz;

	// Organic layered Wind-Waker-style caustic ribbons (no grid polka-dots!)
	float n1 = vnoise(p * 0.16 + vec2(t * 0.18, -t * 0.12));
	float n2 = vnoise(p * 0.28 + vec2(-t * 0.14, t * 0.20) + n1 * 1.4);
	float caustic = smoothstep(0.58, 0.78, abs(n1 - n2) * 2.1);
	float crest = smoothstep(0.76, 0.90, n2);

	float dist = clamp(length(p) / 58.0, 0.0, 1.0);
	vec3 water_col = mix(shallow_color, deep_color, smoothstep(0.12, 0.92, dist));
	water_col = mix(water_col, shallow_color * 1.22, caustic * 0.35);
	water_col = mix(water_col, foam_color, crest * 0.28);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	water_col = mix(water_col, foam_color, fresnel * 0.14);

	ALBEDO = water_col;
	ROUGHNESS = 0.24;
	SPECULAR = 0.55;
}
