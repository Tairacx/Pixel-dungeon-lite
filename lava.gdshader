shader_type spatial;
render_mode unshaded;

uniform vec4 color_roca : source_color = vec4(0.16, 0.03, 0.02, 1.0);
uniform vec4 color_magma : source_color = vec4(1.0, 0.28, 0.02, 1.0);
uniform vec4 color_brillo : source_color = vec4(1.0, 0.85, 0.2, 1.0);
uniform vec4 color_obsidiana : source_color = vec4(0.07, 0.06, 0.1, 1.0);
uniform float enfriar : hint_range(0.0, 1.0) = 0.0;

varying vec3 pos_mundo;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Pixelado: las coordenadas se redondean para que el magma se vea a bloques.
	vec2 p = floor(pos_mundo.xz * 5.0) / 5.0;
	float n = ruido(p * 1.3 + vec2(TIME * 0.18, TIME * 0.11));
	n += 0.5 * ruido(p * 2.7 - vec2(TIME * 0.22, 0.0));
	n = n / 1.5;
	vec3 c = mix(color_roca.rgb, color_magma.rgb, smoothstep(0.25, 0.5, n));
	c = mix(c, color_brillo.rgb, smoothstep(0.55, 0.78, n));
	vec3 obs = color_obsidiana.rgb + vec3(0.05) * ruido(p * 3.0);
	ALBEDO = mix(c, obs, enfriar);
}
