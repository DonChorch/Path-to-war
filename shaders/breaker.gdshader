shader_type canvas_item;
render_mode blend_premul_alpha;
// Planetbreaker en vuelo: un sol en llamas que empuja una onda de proa y arrastra una cola de fuego y humo.
// La cabeza está en (0,8; 0,5) del cuadrado y mide `HEAD` píxeles; vuela hacia +x.
uniform vec4 hot : source_color;
uniform vec4 gold : source_color;
uniform vec4 warm : source_color;
uniform vec4 ember : source_color;
uniform vec4 smoke : source_color;
uniform vec2 size = vec2(560.0, 240.0);
// Largo de la cola, en radios de la cabeza.
uniform float tail = 0.0;
uniform float seed = 0.0;

const float HEAD = 25.0;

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

vec3 blaze(float heat) {
	vec3 c = mix(smoke.rgb, ember.rgb * 0.75, smoothstep(0.02, 0.28, heat));
	c = mix(c, warm.rgb, smoothstep(0.25, 0.5, heat));
	c = mix(c, gold.rgb, smoothstep(0.48, 0.72, heat));
	return mix(c, hot.rgb, smoothstep(0.7, 0.95, heat)) * (0.8 + 0.6 * heat);
}

void fragment() {
	vec2 p = (UV - vec2(0.8, 0.5)) * size / HEAD;
	float r = length(p);
	float back = max(-p.x, 0.0);
	float along = back / max(tail, 0.01);
	// El fuego corre hacia atrás y se retuerce más cuanto más lejos.
	vec2 flow = vec2(p.x * 0.42 + TIME * 4.2 + seed, p.y * 0.85);
	float curl = fbm(flow) - 0.5;
	float fine = fbm(flow * vec2(1.6, 2.4) + vec2(TIME * 3.0, curl * 3.0));
	float wide = 1.25 + 0.17 * back;
	float d = abs(p.y + curl * (0.7 + 0.28 * back)) / wide;
	float body = smoothstep(1.0, 0.25, d + (fine - 0.5) * 0.9) * smoothstep(1.0, 0.35, along) * step(p.x, 0.0);
	float heat = body * (1.25 - 0.95 * along) - d * 0.32 + (fine - 0.5) * 0.75;
	vec3 sum = blaze(clamp(heat, 0.0, 1.0)) * body;
	float solid = body * 0.95;

	// Descargas rojas que recorren la cola.
	float vein = pow(1.0 - abs(noise(vec2(p.x * 0.8 + floor(TIME * 14.0) * 3.7, p.y * 1.3 + curl * 3.0)) * 2.0 - 1.0), 22.0);
	sum += mix(ember.rgb, hot.rgb, 0.6) * vein * smoothstep(1.7, 0.4, d) * smoothstep(1.0, 0.5, along) * step(p.x, 0.0) * 1.3;

	// Cabeza: superficie que hierve, corona de llamas y resplandor.
	float turn = atan(p.y, p.x);
	float boil = fbm(p * 1.9 + vec2(TIME * 2.6, -TIME * 1.1) + seed);
	float tongues = fbm(vec2(turn * 2.6 + seed, r * 0.9 - TIME * 3.4));
	float corona = smoothstep(1.55 + 0.9 * tongues, 0.85, r);
	sum += blaze(clamp(corona * 0.95 + tongues * 0.25 - 0.15, 0.0, 1.0)) * corona * (1.0 - solid * 0.4);
	solid = max(solid, corona);
	float ball = smoothstep(1.06, 0.94, r);
	vec3 skin = blaze(clamp(1.25 - boil * 0.95 + 0.25 * (1.0 - r), 0.35, 1.0)) * 1.25;
	sum = mix(sum, skin, ball);
	sum += hot.rgb * exp(-r * r * 2.2) * 0.9;
	sum += (warm.rgb * 0.5 + ember.rgb * 0.35) * exp(-r * 0.95) * (0.9 + 0.1 * sin(TIME * 31.0));

	// Onda de proa: el espacio se enciende por delante y a los costados.
	float front = 2.35 - 0.17 * p.y * p.y;
	float gap = p.x - front;
	float edge = exp(-gap * gap * 38.0) + 0.35 * exp(-max(-gap, 0.0) * 1.7) * step(gap, 0.0);
	float reach = smoothstep(4.7, 0.6, abs(p.y));
	sum += mix(ember.rgb, gold.rgb, reach) * edge * reach * reach * (0.75 + 0.5 * noise(vec2(p.y * 3.0, TIME * 16.0))) * smoothstep(0.0, 1.5, tail);
	// Nada llega al borde del cuadrado.
	vec2 rim = smoothstep(vec2(0.0), vec2(0.06, 0.1), UV) * smoothstep(vec2(0.0), vec2(0.03, 0.1), 1.0 - UV);
	COLOR = vec4(sum, solid) * rim.x * rim.y;
}
