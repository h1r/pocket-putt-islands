shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 grass_light : source_color = vec3(0.29, 0.72, 0.24);
uniform vec3 grass_dark  : source_color = vec3(0.19, 0.58, 0.19);
uniform vec3 rim_tint    : source_color = vec3(0.62, 0.90, 0.42);
uniform float stripe_scale = 0.78;
uniform float checker_strength = 0.38;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float sx = sin(world_pos.x * stripe_scale * 3.14159);
	float sz = sin(world_pos.z * stripe_scale * 3.14159);
	float stripe_mask = smoothstep(-0.14, 0.14, sx);
	float cross_mask = smoothstep(-0.18, 0.18, sz);
	float pattern = mix(stripe_mask, abs(stripe_mask - cross_mask), checker_strength);

	float grain = (hash21(floor(world_pos.xz * 12.0)) - 0.5) * 0.05;
	vec3 col = mix(grass_dark, grass_light, pattern) + vec3(grain * 0.6, grain, grain * 0.4);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);
	col = mix(col, rim_tint, fresnel * 0.14);

	ALBEDO = col;
	ROUGHNESS = 0.76;
	SPECULAR = 0.22;
}
