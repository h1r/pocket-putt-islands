shader_type spatial;
render_mode unshaded;

uniform float speed = 2.8;

vec3 rainbow(float t) {
	return 0.55 + 0.45 * cos(6.28318 * (t + vec3(0.0, 0.33, 0.67)));
}

void fragment() {
	vec2 uv = UV;
	float cx = abs(uv.x - 0.5) * 2.0;
	// Chevrons point forward toward -Z (UV.y = 0)
	float scroll = fract(uv.y * 3.0 + TIME * speed - cx * 0.55);
	float chevron = smoothstep(0.22, 0.28, scroll) * (1.0 - smoothstep(0.68, 0.74, scroll));
	vec3 col = rainbow(uv.y * 0.8 + TIME * 0.65);
	vec3 bg = vec3(0.16, 0.22, 0.46);
	float border = smoothstep(0.86, 0.95, cx);
	vec3 final_col = mix(bg, col * 1.25, chevron);
	final_col = mix(final_col, vec3(1.0, 0.92, 0.45), border * 0.9);
	ALBEDO = final_col;
}
