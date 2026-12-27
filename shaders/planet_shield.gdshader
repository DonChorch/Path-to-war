shader_type canvas_item;
// Escudo planetario: cada nivel es un emisor en órbita que sostiene su parte del campo.
// El cuadrado mide 4 radios; el planeta es el círculo de radio 1.

uniform vec4 tint : source_color;
uniform vec4 spark : source_color;
// Emisores instalados (nivel de Defensa), repartidos parejo desde `first` (radianes).
uniform int emitters = 1;
// Cuántos están encendidos (escudos activos). El último encendido es el que se está gastando.
uniform int lit = 1;
uniform float first = 0.0;
// Lo que le queda al último, de 0 a 1.
uniform float left = 1.0;
uniform float seed = 0.0;
// Dirección del golpe (xy), segundos desde que pegó y fuerza. Fuerza 0: ninguno.
uniform vec4 hits[4];

const float SKIN = 1.62;
// La boca del emisor: va adentro, entre el planeta y el campo, y apunta hacia afuera.
const float MOUTH = 1.50;

float hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	vec2 p = (UV - 0.5) * 4.0;
	float r = length(p);
	if (lit <= 0 || r > 1.95) {
		discard;
	}
	float px = fwidth(r);
	float inside = 1.0 - smoothstep(SKIN - px, SKIN + px, r);
	float z = sqrt(max(0.0, 1.0 - r * r / (SKIN * SKIN)));
	vec3 n = r < SKIN ? vec3(p / SKIN, z) : vec3(p / r, 0.0);
	float rim = 1.0 - z;

	float field = 0.0;
	float threads = 0.0;
	float beam = 0.0;
	for (int i = 0; i < lit; i++) {
		float a = first + TAU * float(i) / float(emitters);
		vec2 way = vec2(cos(a), sin(a));
		float power = 1.0;
		if (i == lit - 1 && left < 0.999) {
			// Gastado: rinde menos y parpadea.
			power = mix(0.06, 1.0, left * left) * (0.72 + 0.28 * step(0.35, noise(vec3(TIME * 9.0, seed, 2.0))));
		}
		vec3 pole = normalize(vec3(way, 0.25));
		float far = acos(clamp(dot(n, pole), -1.0, 1.0));
		// La energía entra por el emisor y se derrama por la cúpula.
		field += power * exp(-far * 0.75);
		vec3 side = normalize(cross(pole, vec3(0.0, 0.0, 1.0)));
		float turn = atan(dot(n, cross(pole, side)), dot(n, side));
		vec3 lane = vec3(vec2(cos(turn), sin(turn)) * 3.4, far * 1.3 - TIME * 0.55 + float(i) * 7.0 + seed);
		float vein = 1.0 - abs(noise(lane) * 2.0 - 1.0);
		vein = pow(vein, 7.0) + 0.45 * pow(1.0 - abs(noise(lane * 2.1 + 5.0) * 2.0 - 1.0), 8.0);
		threads += power * vein * exp(-far * 1.35) * smoothstep(0.03, 0.3, far);
		// Haz del emisor al campo, abierto en abanico.
		float along = dot(p, way) - MOUTH;
		float across = abs(dot(p, vec2(-way.y, way.x)));
		float open = 0.03 + max(along, 0.0) * 1.5;
		beam += power * smoothstep(open, open * 0.1, across) * smoothstep(-0.02, 0.03, along) * exp(-max(along, 0.0) * 3.2) * inside;
		beam += power * 0.8 * exp(-dot(p - way * MOUTH, p - way * MOUTH) * 260.0);
	}
	// Piso: por gastado que esté, el campo cierra por todos lados.
	field = 0.16 + 0.84 * (1.0 - exp(-field * 0.95));
	// Película que se enciende hacia el borde, como una pompa.
	float film = field * (0.09 + 0.95 * pow(rim, 2.8)) + field * 0.07 * noise(n * 2.4 + vec3(TIME * 0.12, seed, 0.0));
	film += threads * (0.28 + 0.45 * rim);
	film += field * 0.45 * pow(clamp(dot(n, normalize(vec3(-0.5, -0.55, 0.67))), 0.0, 1.0), 34.0);
	float glow = film * inside;
	glow += field * 0.42 * pow(clamp(1.0 - (r - SKIN) / 0.24, 0.0, 1.0), 3.0) * (1.0 - inside);
	glow += beam * 0.85;

	float hot = 0.0;
	for (int i = 0; i < 4; i++) {
		if (hits[i].w > 0.0) {
			float far = acos(clamp(dot(n, normalize(vec3(hits[i].xy, 0.55))), -1.0, 1.0));
			float age = hits[i].z;
			float wave = exp(-pow((far - age * 2.6) / (0.05 + 0.10 * age), 2.0)) * exp(-age * 1.9);
			float bruise = exp(-far * far * 9.0) * exp(-age * 3.0);
			hot += hits[i].w * inside * (bruise * 0.7 + wave * 0.7);
		}
	}
	vec3 c = mix(tint.rgb, vec3(1.0), clamp(glow - 0.45, 0.0, 0.55));
	COLOR = vec4(mix(c, spark.rgb, clamp(hot, 0.0, 0.9)), clamp(glow + hot, 0.0, 0.95));
}
