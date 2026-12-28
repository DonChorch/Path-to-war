shader_type canvas_item;
render_mode blend_premul_alpha;
// Sol: una bola de gas que gira y hierve, con el borde deshecho en llamas, arcos de plasma y una corona tenue.
uniform vec4 hot : source_color;
uniform vec4 gold : source_color;
uniform vec4 warm : source_color;
uniform vec4 ember : source_color;
uniform vec4 dark : source_color;
uniform float seed = 0.0;
// Luz que deja pasar la esfera que lo encierra, de 0 a 1.
uniform float shine = 1.0;
// Lado del cuadrado, en radios del sol.
uniform float span = 6.4;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 x = mix(
		vec4(hash(i), hash(i + vec3(0, 1, 0)), hash(i + vec3(0, 0, 1)), hash(i + vec3(0, 1, 1))),
		vec4(hash(i + vec3(1, 0, 0)), hash(i + vec3(1, 1, 0)), hash(i + vec3(1, 0, 1)), hash(i + vec3(1, 1, 1))), f.x);
	vec2 y = mix(x.xz, x.yw, f.y);
	return mix(y.x, y.y, f.z);
}

float fbm(vec3 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 5.0) * 0.27 + noise(p * 4.3 + 9.0) * 0.15 + noise(p * 8.9 + 2.0) * 0.08;
}

// Lo mismo con menos detalle, para lo que ya se ve borroso.
float soft(vec3 p) {
	return noise(p) * 0.6 + noise(p * 2.1 + 5.0) * 0.4;
}

vec3 blaze(float heat) {
	vec3 c = mix(dark.rgb, ember.rgb * 0.8, smoothstep(0.0, 0.25, heat));
	c = mix(c, warm.rgb, smoothstep(0.2, 0.48, heat));
	c = mix(c, gold.rgb, smoothstep(0.45, 0.75, heat));
	return mix(c, hot.rgb, smoothstep(0.75, 1.0, heat));
}

void fragment() {
	vec2 p = (UV - 0.5) * span;
	float r = length(p);
	vec2 way = p / max(r, 0.001);
	float t = TIME;
	// El borde no es una línea: el gas sube y baja.
	float lip = 1.0 + 0.1 * (soft(vec3(way * 2.6, t * 0.16 + seed)) - 0.5);

	vec3 sum = vec3(0.0);
	// Por dentro la tapa la bola.
	if (r > 0.84) {
		// Corona: hebras que nacen en el borde y se pierden hacia afuera.
		float haze = soft(vec3(way * 2.3, seed + r * 0.5 - t * 0.13));
		float hair = fbm(vec3(way * 7.0, seed + r * 1.1 - t * 0.3));
		float out_ = max(r - 0.95, 0.0);
		float crown = exp(-out_ * (3.6 - 2.6 * haze)) * (0.25 + 1.15 * haze * hair * 2.0);
		sum = mix(ember.rgb, warm.rgb, exp(-out_ * 1.4)) * crown * 0.8;
		sum += mix(warm.rgb, gold.rgb, 0.5) * exp(-out_ * 7.0) * 0.75;
		// Llamas cortas pegadas al borde.
		float lick = fbm(vec3(way * 3.6, seed + 7.0 + r * 2.4 - t * 0.5));
		float flame = smoothstep(0.0, 0.42, lick - 0.36 - out_ * 0.8);
		sum += blaze(0.35 + lick * 0.7 - out_ * 0.8) * flame * 0.95;
		// Arcos de plasma: suben, se abren y se apagan, cada uno a su turno.
		for (int i = 0; i < 3; i++) {
			float beat = t * 0.07 + float(i) * 0.37 + seed * 0.13;
			float life = fract(beat);
			float turn = 6.2832 * hash(vec3(floor(beat), float(i) * 7.0, seed));
			vec2 foot = vec2(cos(turn), sin(turn));
			vec2 q = vec2(dot(p, vec2(-foot.y, foot.x)), dot(p, foot) - 0.96);
			float wide = 0.2 + 0.1 * float(i);
			float tall = 0.16 + 0.42 * smoothstep(0.0, 0.8, life);
			q += (noise(vec3(q * 6.0, t * 0.6 + float(i))) - 0.5) * 0.16;
			float ring = abs(length(q / vec2(wide, tall)) - 1.0) * wide;
			float rope = 0.55 * exp(-ring * ring * 420.0) + 0.3 * exp(-ring * 13.0);
			sum += mix(warm.rgb, gold.rgb, 0.4) * rope * step(0.0, q.y) * sin(life * 3.1416) * smoothstep(0.1, 0.85, noise(vec3(q * 7.0, t * 0.9))) * 1.5;
		}
	}
	float solid = 0.0;

	if (r < 1.1) {
		// Superficie: gas que gira más rápido en el ecuador y se enrosca.
		float deep = min(r / lip, 1.0);
		vec3 n = vec3(p / lip, sqrt(max(1.0 - deep * deep, 0.0)));
		n.xy = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * n.xy;
		float spin = t * (0.05 - 0.018 * n.y * n.y) + seed;
		vec3 s = vec3(n.x * cos(spin) + n.z * sin(spin), n.y, n.z * cos(spin) - n.x * sin(spin));
		vec3 bend = vec3(soft(s * 2.2 + t * 0.03), soft(s * 2.2 + 11.0 - t * 0.025), soft(s * 2.2 + 23.0)) - 0.5;
		vec3 g = s + bend * 1.5;
		float cloud = fbm(g * vec3(1.5, 3.4, 1.5) + seed);
		// Hebras brillantes entre remolinos, y granos finos que hierven.
		float vein = 1.0 - abs(noise(g * vec3(2.6, 5.0, 2.6) + vec3(0.0, t * 0.06, seed)) * 2.0 - 1.0);
		float grain = noise(s * 17.0 + bend * 6.0 + t * 0.25);
		float heat = 0.56 + (cloud - 0.5) * 0.95 + vein * vein * 0.2 + (grain - 0.5) * 0.08;
		// Zonas más frías, sin llegar a apagarse.
		heat -= 0.2 * smoothstep(0.55, 0.85, noise(g * 1.9 + 31.0 + seed));
		// De frente se ve el gas profundo y claro; hacia el borde, el de afuera, más rojo.
		heat += 0.24 * n.z - 0.13;
		vec3 skin = blaze(clamp(heat, 0.27, 1.0)) * (0.62 + 0.5 * n.z);
		// Una capa de gas liviano por encima, que se mueve aparte.
		float veil = soft(vec3(p * 1.7 + bend.xy, t * 0.09 + seed + 40.0));
		skin += warm.rgb * smoothstep(0.45, 0.75, veil) * (0.16 + 0.4 * (1.0 - n.z));
		skin += mix(warm.rgb, gold.rgb, 0.35) * pow(1.0 - n.z, 3.0) * 0.55;
		solid = smoothstep(1.05, 0.86, r / lip);
		sum = mix(sum, skin, solid);
	}
	// Nada llega al borde del cuadrado.
	COLOR = vec4(sum * mix(0.4, 1.0, shine), solid) * smoothstep(span * 0.5, span * 0.26, r);
}
