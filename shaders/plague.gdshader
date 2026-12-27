shader_type canvas_item;
// Nube tóxica de la plaga: capa aparte sobre el planeta, solo mientras está enfermo.
// El cuadrado mide 3,2 radios; el planeta es el círculo de radio 1.

// Infección, de 0 a 1: cubre más, se hace más densa y desprende más jirones.
uniform float sick = 0.0;
uniform float seed = 0.0;
uniform vec4 gas : source_color;

const int STEPS = 12;
const float TOP = 1.42;
const vec3 SUN = vec3(-0.548, -0.598, 0.585);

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

// Los remolinos retuercen la nube sobre sí misma mientras gira.
vec3 stir(vec3 p) {
	float a = TIME * 0.05 + seed + 0.25 * p.y;
	p = vec3(p.x * cos(a) + p.z * sin(a), p.y, p.z * cos(a) - p.x * sin(a)) + seed * 3.1;
	vec3 w = vec3(noise(p * 2.1 + TIME * 0.05), noise(p * 2.1 + 17.0), noise(p * 2.1 + 41.0 - TIME * 0.04)) - 0.5;
	return p + w * 0.55;
}

// x: densidad; y: mancha de color, de verde podrido a amarillo.
vec2 cloud(vec3 p) {
	float up = max(length(p) - 1.0, 0.0);
	vec3 q = stir(p);
	float big = noise(q * 2.4);
	// Volutas: el pliegue del ruido redondea los bordes hacia afuera.
	float puff = 1.0 - abs(noise(q * 5.2 + TIME * 0.05) * 2.0 - 1.0);
	float fine = 1.0 - abs(noise(q * 11.0 - TIME * 0.08) * 2.0 - 1.0);
	float n = big * 0.62 + puff * 0.25 + fine * 0.13;
	// Arriba solo llegan los penachos más densos.
	float need = mix(0.64, 0.38, sick) + up * mix(1.6, 0.75, sick);
	return vec2(smoothstep(need - 0.03, need + 0.34, n), fine * 0.5 + big * 0.5);
}

void fragment() {
	vec2 p = (UV - 0.5) * 3.2;
	float r = length(p);
	if (sick <= 0.0 || r > TOP) {
		discard;
	}
	float from = sqrt(TOP * TOP - r * r);
	float to = r < 1.0 ? sqrt(1.0 - r * r) : -from;
	float stride = (from - to) / float(STEPS);
	float jitter = hash3(vec3(FRAGCOORD.xy, 1.0));
	vec3 sum = vec3(0.0);
	float clear = 1.0;
	for (int i = 0; i < STEPS && clear > 0.04; i++) {
		vec3 at = vec3(p, from - (float(i) + 0.25 + 0.5 * jitter) * stride);
		vec2 here = cloud(at);
		float thick = here.x;
		if (thick > 0.01) {
			// Lo que hay entre este punto y el sol lo oscurece: de ahí sale el volumen.
			float shade = cloud(at + SUN * 0.12).x;
			float day = smoothstep(-0.25, 0.6, dot(normalize(at), SUN));
			vec3 rot = gas.rgb * vec3(0.42, 0.72, 0.55);
			vec3 tone = mix(rot, gas.rgb * vec3(1.0, 0.88, 1.0), smoothstep(0.3, 0.75, here.y));
			vec3 c = tone * mix(1.2, 0.3, shade) * (0.2 + 0.95 * day);
			// Fosforece por dentro: se ve también del lado de la noche.
			c += rot * (0.34 + 0.14 * sin(TIME * 1.4 + seed + at.y * 5.0)) * thick * (1.2 - day);
			float a = 1.0 - exp(-thick * stride * 8.0);
			sum += c * a * clear;
			clear *= 1.0 - a;
		}
	}
	float a = 1.0 - clear;
	// Bruma fina que tiñe el mundo entero y sale por el borde.
	float haze = (r < 1.0 ? 0.10 + 0.28 * pow(r, 5.0) : 0.38 * pow(1.0 - (r - 1.0) / (TOP - 1.0), 2.0)) * smoothstep(0.0, 0.35, sick);
	sum += gas.rgb * vec3(0.4, 0.62, 0.4) * haze * clear;
	a += haze * clear;
	COLOR = vec4(sum / max(a, 0.001), a * smoothstep(TOP, TOP - 0.06, r));
}
