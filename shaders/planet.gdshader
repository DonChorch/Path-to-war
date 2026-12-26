shader_type canvas_item;
// Mundo procedural: del desierto a la ciudad planetaria según `urban` (0 a 1).
uniform vec4 low : source_color;
uniform vec4 high : source_color;
uniform vec4 air : source_color;
uniform vec4 lamps : source_color;
uniform vec4 steel : source_color;
uniform float seed = 0.0;
uniform float dead = 0.0;
// Mejoras del planeta, de 0 a 1: minería, educación, fabricación y agricultura.
uniform vec4 marks = vec4(0.0);
uniform vec4 crop : source_color;
uniform vec4 forge : source_color;
uniform vec4 ore : source_color;
uniform float urban = 0.0;
// Tipo de mundo, de 0 a 1.
uniform float water = 0.5;
uniform float frost = 0.0;
uniform float molten = 0.0;
uniform vec4 lava : source_color;
// Bomba nuclear: dónde cayó en el disco, segundos desde entonces (negativo: nunca) y arco que quema, en radianes.
uniform vec2 hit = vec2(0.0);
uniform float hit_age = -1.0;
uniform float hit_size = 1.0;
// Brasas de un mundo arrasado, de 0 a 1.
uniform float ember = 0.0;
uniform vec4 blaze : source_color;

float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 x = mix(
		vec4(hash3(i), hash3(i + vec3(0, 1, 0)), hash3(i + vec3(0, 0, 1)), hash3(i + vec3(0, 1, 1))),
		vec4(hash3(i + vec3(1, 0, 0)), hash3(i + vec3(1, 1, 0)), hash3(i + vec3(1, 0, 1)), hash3(i + vec3(1, 1, 1))), f.x);
	vec2 y = mix(x.xz, x.yw, f.y);
	return mix(y.x, y.y, f.z);
}

float fbm(vec3 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 5.0) * 0.27 + noise(p * 4.3 + 9.0) * 0.15 + noise(p * 8.9 + 2.0) * 0.08;
}

// Coordenadas de la cara de un cubo: las manzanas quedan parejas en toda la esfera.
vec2 face(vec3 q) {
	vec3 a = abs(q);
	if (a.x > a.y && a.x > a.z) {
		return q.yz / a.x + 3.0;
	}
	return a.y > a.z ? q.xz / a.y + 9.0 : q.xy / a.z + 15.0;
}

float street(vec2 uv, float width) {
	vec2 d = abs(fract(uv) - 0.5);
	return smoothstep(0.5 - width, 0.5, max(d.x, d.y));
}

void fragment() {
	// El disco ocupa el 80 % del cuadrado; el resto es atmósfera.
	vec2 p = (UV - 0.5) * 2.5;
	float r = length(p);
	float edge = fwidth(r);
	float z = sqrt(max(0.0, 1.0 - r * r));
	vec3 n = vec3(p, z);
	float turn = TIME * 0.025 + seed;
	vec3 q = vec3(n.x * 0.94 + n.y * 0.34, n.y * 0.94 - n.x * 0.34, n.z);
	q = vec3(q.x * cos(turn) + q.z * sin(turn), q.y, q.z * cos(turn) - q.x * sin(turn));
	vec3 home = q + fract(seed * 0.37) * 20.0;

	float light = clamp(dot(n, normalize(vec3(-0.55, -0.6, 0.6))), 0.0, 1.0);
	float night = 1.0 - smoothstep(0.02, 0.4, light);

	float ground = fbm(home * 2.3);
	float shore = mix(0.22, 0.7, water);
	float land = smoothstep(shore, shore + 0.06, ground);
	vec3 rock = mix(low.rgb * 1.5, high.rgb, smoothstep(0.3, 0.7, fbm(home * 5.0)));
	rock *= 1.0 - 0.5 * smoothstep(0.62, 0.7, noise(home * 7.0)) * dead;
	vec3 sea = low.rgb * 0.8;
	vec3 c = mix(mix(sea, rock, land), rock, dead);
	c = mix(c, vec3(0.86, 0.92, 1.0), smoothstep(0.84, 0.92, abs(q.y) + ground * 0.12 + frost * (0.45 + 0.5 * ground)) * (1.0 - dead) * (1.0 - molten) * step(0.01, water));
	// Hielo agrietado y ríos de lava comparten el dibujo de grietas.
	float crack = 1.0 - smoothstep(0.0, 0.05, abs(fbm(home * 3.1 + 11.0) - 0.5));
	c = mix(c, low.rgb * 1.3, crack * frost * 0.6);
	c = mix(c, low.rgb * 0.5, molten * 0.6);

	// Ciudad: primero manchas en tierra firme, al final todo el planeta.
	float sprawl = mix(0.74, 0.12, urban);
	float city = smoothstep(sprawl, sprawl + 0.1, fbm(home * 3.4 + 4.0)) * step(0.02, urban);
	city *= mix(land, 1.0, smoothstep(0.55, 0.9, urban));
	vec2 uv = face(q);
	float tall = hash2(floor(uv * 5.0)) * 0.5 + hash2(floor(uv * 13.0)) * 0.5;
	float roads = max(street(uv * 2.5, 0.05), street(uv * 6.5, 0.11) * 0.55);
	float rings = 0.0;
	for (int i = 0; i < 6; i++) {
		float k = float(i) + fract(seed * 0.71) * 50.0;
		vec3 hub = normalize(vec3(hash2(vec2(k, 1.0)), hash2(vec2(k, 2.0)), hash2(vec2(k, 3.0))) - 0.5);
		float d = acos(clamp(dot(q, hub), -1.0, 1.0));
		float reach = 0.38 + 0.3 * hash2(vec2(k, 4.0));
		rings = max(rings, smoothstep(0.55, 1.0, cos(d * 44.0)) * (1.0 - smoothstep(reach * 0.7, reach, d)));
		rings = max(rings, 1.0 - smoothstep(0.02, 0.05, d));
	}
	rings *= smoothstep(0.35, 0.8, urban);
	// Distritos: unos de acero azulado, otros de bronce.
	float district = smoothstep(0.4, 0.6, noise(home * 3.0 + 8.0));
	vec3 roofs = mix(steel.rgb * vec3(0.82, 0.84, 0.88), mix(steel.rgb, lamps.rgb, 0.6) * vec3(0.95, 0.8, 0.72), district) * mix(0.25, 1.15, tall);
	roofs = mix(roofs, lamps.rgb, 0.4 * rings);
	roofs *= 1.0 - 0.45 * roads;
	c = mix(c, roofs, city * 0.92);

	// Marcas de las mejoras: cada nivel cubre más superficie, siempre sobre los mismos lugares.
	float lived = 1.0 - dead;
	float field = fbm(home * 2.9 + 17.0);
	float farm = smoothstep(0.0, 0.03, field - mix(0.68, 0.46, marks.w)) * step(0.01, marks.w) * lived;
	float rows = 0.72 + 0.28 * step(0.5, fract((uv.x + uv.y * step(0.5, hash2(floor(uv * 4.0)))) * 9.0));
	float plot = 0.7 + 0.5 * hash2(floor(uv * 4.0) + 3.0);
	c = mix(c, crop.rgb * vec3(0.55, 0.8, 0.45) * rows * plot, farm * 0.85);
	vec2 yard = uv * 3.1 + 0.37;
	vec2 cell = floor(yard);
	vec2 spot = fract(yard) - 0.5 - 0.22 * (vec2(hash2(cell + 1.0), hash2(cell + 2.0)) - 0.5);
	float pick = hash2(cell + 5.0);
	float gap = length(spot);
	// Minas y fábricas ocupan celdas distintas.
	float dug = step(pick, 0.42 * marks.x) * lived;
	float pit = dug * (1.0 - smoothstep(0.26, 0.3, gap));
	float rim = dug * smoothstep(0.2, 0.27, gap) * (1.0 - smoothstep(0.3, 0.36, gap));
	c = mix(c, ore.rgb * (0.18 + 0.14 * step(0.5, fract(gap * 14.0))), pit * 0.9);
	float works = step(1.0 - 0.42 * marks.z, pick) * lived;
	float block = works * (1.0 - smoothstep(0.24, 0.27, max(abs(spot.x), abs(spot.y))));
	c = mix(c, steel.rgb * 0.45, block * 0.85);

	float clouds = smoothstep(0.52, 0.72, 0.12 * (water - 0.5) + fbm(home * 2.8 + vec3(TIME * 0.02, 0.0, 3.0))) * (1.0 - dead) * (1.0 - 0.75 * urban);
	c = mix(c, vec3(0.92, 0.95, 1.0), clouds * 0.7);
	c *= 0.07 + 1.15 * light;
	c += lava.rgb * crack * molten * (1.0 - dead) * (1.0 - 0.8 * city) * (0.6 + 0.6 * night);

	// Barrios encendidos: manchas suaves con focos redondos, no ruido por píxel.
	vec2 lot = uv * 15.0;
	float lamp = 1.0 - smoothstep(0.12, 0.42, length(fract(lot) - 0.5));
	float busy = smoothstep(0.35, 0.7, noise(home * 6.0 + 1.0));
	float windows = lamp * step(0.35, hash2(floor(lot))) * (0.25 + busy) + busy * 0.22;
	float glow = city * (roads * 0.85 + rings * 1.2 + windows) * (0.12 + 1.05 * night);
	c += lamps.rgb * glow * (1.0 - 0.6 * clouds) * (1.0 + 0.8 * marks.y);
	// Educación: campus que brillan también de día. Las fábricas laten y las minas dejan ver la veta.
	vec2 campus = uv * 4.3 + 0.11;
	float bright = step(hash2(floor(campus) + 7.0), 0.4 * marks.y) * lived * exp(-pow(length(fract(campus) - 0.5) * 6.0, 2.0));
	c += lamps.rgb * bright * (0.9 + 0.8 * night) * (1.0 - 0.5 * clouds);
	float vents = block * (1.0 - smoothstep(0.05, 0.14, length(abs(spot) - 0.11)));
	c += forge.rgb * (vents * 1.6 + works * exp(-gap * gap * 14.0) * 0.35) * (0.8 + 0.2 * sin(TIME * 2.0 + pick * 40.0));
	c += ore.rgb * rim * 0.55;
	c += lamps.rgb * pow(1.0 - z, 2.5) * night * urban * 0.5;
	c += lava.rgb * crack * ember * (0.55 + 0.35 * sin(TIME * 1.3 + ground * 20.0));
	if (hit_age >= 0.0) {
		float far = acos(clamp(dot(n, normalize(vec3(hit, sqrt(max(0.0, 1.0 - dot(hit, hit)))))), -1.0, 1.0));
		far += (ground - 0.5) * 0.35;
		float front = hit_size * (1.0 - exp(-hit_age * 1.6));
		float burnt = smoothstep(front, front - 0.25, far);
		float wall = exp(-pow((far - front) / 0.1, 2.0)) * exp(-hit_age * 0.7);
		float cooling = burnt * exp(-hit_age * 0.45);
		c = mix(c, c * 0.25, burnt * exp(-hit_age * 0.12));
		c += lava.rgb * cooling * (0.35 + 1.6 * crack) + blaze.rgb * (wall * 1.8 + cooling * cooling * 0.5);
	}
	c += air.rgb * pow(1.0 - z, 3.0) * (0.25 + 0.75 * light) * (1.0 - dead * 0.7);
	float disc = 1.0 - smoothstep(1.0 - edge * 1.5, 1.0, r);
	vec3 sky = mix(air.rgb, lamps.rgb, urban * 0.35);
	float halo = pow(clamp(1.0 - (r - 1.0) / 0.25, 0.0, 1.0), 3.0) * (1.0 - disc) * (0.35 + 0.2 * urban) * (1.0 - dead * 0.7);
	COLOR = vec4(mix(sky, c, disc), max(disc, halo));
}
