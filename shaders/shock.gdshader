shader_type canvas_item;
// Explosión nuclear: una onda curva el espacio y una bola de fuego turbulenta se enfría en humo.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 hot : source_color;
uniform vec4 warm : source_color;
uniform vec4 smoke : source_color;
// De 0 a 1.
uniform float age = 0.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 5.0) * 0.27 + noise(p * 4.3 + 9.0) * 0.15 + noise(p * 8.9 + 2.0) * 0.08;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float fade = 1.0 - age;
	float ring = 0.92 * (1.0 - pow(fade, 3.0));
	float band = exp(-pow((r - ring) / 0.09, 2.0)) * fade * smoothstep(1.0, 0.9, r);
	vec2 span = SCREEN_PIXEL_SIZE / max(fwidth(UV), vec2(0.0001));
	vec2 bend = p / max(r, 0.001) * span * band * 0.035;
	vec3 seen;
	seen.r = texture(screen, SCREEN_UV - bend * 1.12).r;
	seen.g = texture(screen, SCREEN_UV - bend).g;
	seen.b = texture(screen, SCREEN_UV - bend * 0.88).b;
	seen += mix(warm.rgb, hot.rgb, fade) * fade * (0.18 * band + 0.9 * exp(-pow((r - ring) / 0.014, 2.0)));

	// Los bordes de la bola se deshilachan hacia fuera mientras crece.
	float ball = 0.34 * (1.0 - pow(fade, 5.0));
	float churn = fbm(p * 7.0 / (0.6 + age) + seed - p * age * 4.0);
	float depth = 1.0 - (r + (churn - 0.5) * 0.3) / max(ball, 0.001);
	float body = smoothstep(0.0, 0.35, depth) * smoothstep(1.0, 0.45, age);
	float heat = clamp(depth * 1.3 + churn * 0.9 - age * 2.1 + exp(-age * 14.0), 0.0, 1.0);
	vec3 fire = mix(smoke.rgb, warm.rgb, smoothstep(0.05, 0.45, heat));
	fire = mix(fire, hot.rgb, smoothstep(0.45, 0.9, heat)) * (1.0 + 0.5 * heat);
	COLOR = vec4(mix(seen, fire, body), max(body, smoothstep(0.02, 0.2, band)));
}
