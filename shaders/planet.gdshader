shader_type canvas_item;
// Mundo procedural, y encima las ciudades en relieve de la raza que lo habita, según `people` (0 a 1).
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
// Superficie de la raza que lo habita (en el alfa, la altura de sus edificios), y cuánto del mundo cubre (0 a 1, según la población).
uniform sampler2D civ : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 glow_tint : source_color;
uniform float people = 0.0;
// 1: sus ciudades prefieren el agua; 0: la tierra firme.
uniform float swims = 0.0;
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

// Proyección desde los tres ejes, en espejo: la textura no muestra costuras.
vec4 surface(vec3 q, float scale, float lod) {
	vec3 w = pow(abs(q), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec2 a = abs(fract(q.yz * scale * 0.5 + 0.21) * 2.0 - 1.0);
	vec2 b = abs(fract(q.xz * scale * 0.5 + 0.43) * 2.0 - 1.0);
	vec2 d = abs(fract(q.xy * scale * 0.5 + 0.13) * 2.0 - 1.0);
	return textureLod(civ, a, lod) * w.x + textureLod(civ, b, lod) * w.y + textureLod(civ, d, lod) * w.z;
}

// Lo que mide el edificio más alto, en radios del planeta.
const float TALL = 0.14;
const float ZOOM = 0.62;
const int STEPS = 16;

// De la cara que se ve al suelo que gira.
vec3 spin(vec3 n, float turn) {
	vec3 q = vec3(n.x * 0.94 + n.y * 0.34, n.y * 0.94 - n.x * 0.34, n.z);
	return vec3(q.x * cos(turn) + q.z * sin(turn), q.y, q.z * cos(turn) - q.x * sin(turn));
}

// Cuánta ciudad hay en un punto: manchas que crecen con la población; el borde sigue el dibujo de la raza.
float town_at(vec3 q, vec4 look, float bias) {
	float sprawl = mix(0.60, 0.14, people);
	return smoothstep(sprawl, sprawl + 0.05, fbm((q + fract(seed * 0.37) * 20.0) * 2.6 + 4.0) + (look.a - 0.35) * 0.12 + bias);
}

void fragment() {
	// El disco ocupa el 80 % del cuadrado; el resto es atmósfera.
	vec2 p = (UV - 0.5) * 2.5;
	float r = length(p);
	float edge = fwidth(r);
	float turn = TIME * 0.025 + seed;
	float z = sqrt(max(0.0, 1.0 - r * r));
	vec3 n = r < 1.0 ? vec3(p, z) : vec3(p / r, 0.0);
	vec3 q = spin(n, turn);
	float lod = max(0.0, log2(512.0 * ZOOM * edge) - 0.5);
	float shore = mix(0.22, 0.7, water);
	float bias = (abs(swims - smoothstep(shore, shore + 0.06, fbm((q + fract(seed * 0.37) * 20.0) * 2.3))) - 0.7) * 0.1 * step(0.01, water);

	// Falso 3D: el rayo baja por la capa de edificios hasta tocar un techo, una pared o el suelo.
	float solid = 1.0 - smoothstep(1.0 - edge * 1.5, 1.0, r);
	vec4 look = vec4(0.0);
	float city = 0.0;
	float rise = 0.0;
	float wall = 0.0;
	if (people > 0.0 && r < 1.0 + TALL) {
		float from = sqrt((1.0 + TALL) * (1.0 + TALL) - r * r);
		float to = r < 1.0 ? z : 0.0;
		float near = 1.0;
		float before = from;
		for (int i = 0; i <= STEPS; i++) {
			float here = mix(from, to, float(i) / float(STEPS));
			vec3 at = vec3(p, here);
			float up = length(at);
			vec3 way = spin(at / up, turn);
			vec4 seen = surface(way, ZOOM, lod);
			float built = town_at(way, seen, bias);
			float gap = up - 1.0 - TALL * seen.a * built * mix(0.45, 1.0, people);  // la capital crece también hacia arriba
			near = min(near, gap);
			if (gap <= 0.0 || (i == STEPS && r < 1.0)) {
				look = seen;
				city = built;
				rise = seen.a * built;
				// Tocó bastante por debajo del techo: es una pared.
				wall = smoothstep(0.0, 0.35, -gap / TALL * 3.0);
				n = at / up;
				q = way;
				break;
			}
		}
		solid = max(solid, 1.0 - smoothstep(0.0, edge * 1.2, near));
	}
	vec3 home = q + fract(seed * 0.37) * 20.0;

	float light = clamp(dot(n, normalize(vec3(-0.55, -0.6, 0.6))), 0.0, 1.0);
	float night = 1.0 - smoothstep(0.02, 0.4, light);

	float ground = fbm(home * 2.3);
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

	vec2 uv = face(q);
	vec3 town = mix(vec3(dot(look.rgb, vec3(0.33))), look.rgb, 1.15);
	float tone = dot(town, vec3(0.3, 0.5, 0.2));
	// Relieve: la pendiente inclina la luz, y lo que hay más alto hacia el sol da sombra.
	vec3 sun = normalize(vec3(-0.55, -0.6, 0.6));
	float shade = 1.0;
	if (city > 0.0) {
		vec3 ax = normalize(cross(vec3(0.0, 1.0, 0.01), n));
		vec3 ay = cross(n, ax);
		float far = max(edge * 1.2, 0.012);
		float dx = surface(spin(normalize(n + ax * far), turn), ZOOM, lod).a - surface(spin(normalize(n - ax * far), turn), ZOOM, lod).a;
		float dy = surface(spin(normalize(n + ay * far), turn), ZOOM, lod).a - surface(spin(normalize(n - ay * far), turn), ZOOM, lod).a;
		vec3 lean = normalize(n - (ax * dx + ay * dy) * TALL / far * 0.5);
		float facing = dot(lean, sun) - dot(n, sun);
		vec3 toward = normalize(sun - n * dot(sun, n) + 0.0001);
		float cover = 0.0;
		for (int i = 1; i <= 3; i++) {
			cover = max(cover, surface(spin(normalize(n + toward * 0.035 * float(i)), turn), ZOOM, lod).a - look.a - 0.13 * float(i));
		}
		shade = (1.0 + 0.9 * facing) * (1.0 - 0.65 * smoothstep(0.0, 0.25, cover)) * mix(0.55, 1.2, look.a) * (1.0 - 0.45 * wall);
	}
	c = mix(c, town * 1.6 * max(shade, 0.12), city * 0.96);

	// Marcas de las mejoras: cada nivel cubre más superficie, siempre sobre los mismos lugares.
	float lived = 1.0 - dead;
	float field = fbm(home * 2.9 + 17.0);
	float farm = smoothstep(0.0, 0.03, field - mix(0.68, 0.46, marks.w)) * step(0.01, marks.w) * lived * (1.0 - 0.82 * city);  // la ciudad de la raza manda; el campo ocupa lo libre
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
	float lip = dug * smoothstep(0.2, 0.27, gap) * (1.0 - smoothstep(0.3, 0.36, gap));
	c = mix(c, ore.rgb * (0.18 + 0.14 * step(0.5, fract(gap * 14.0))), pit * mix(0.9, 0.45, city));
	float works = step(1.0 - 0.42 * marks.z, pick) * lived;
	float block = works * (1.0 - smoothstep(0.24, 0.27, max(abs(spot.x), abs(spot.y))));
	c = mix(c, steel.rgb * 0.45, block * mix(0.85, 0.45, city));

	float clouds = smoothstep(0.52, 0.72, 0.12 * (water - 0.5) + fbm(home * 2.8 + vec3(TIME * 0.02, 0.0, 3.0))) * (1.0 - dead) * (1.0 - 0.8 * people);
	c = mix(c, vec3(0.92, 0.95, 1.0), clouds * 0.7);
	c *= 0.07 + 1.15 * light;
	c += lava.rgb * crack * molten * (1.0 - dead) * (1.0 - 0.8 * city) * (0.6 + 0.6 * night);

	// Luces de la raza: lo más vivo y claro de su textura, y un resplandor que de noche delata la ciudad.
	float vivid = max(town.r, max(town.g, town.b)) - min(town.r, min(town.g, town.b));
	float lit = smoothstep(0.28, 0.72, tone * 0.45 + vivid * 0.85);
	c += (town * lit * 0.75 + glow_tint.rgb * (lit * 0.9 + 0.05)) * (0.75 + 0.6 * people) * city * (0.12 + 1.0 * night) * (1.0 - 0.4 * wall) * (1.0 - 0.6 * clouds);
	// Educación: campus que brillan también de día. Las fábricas laten y las minas dejan ver la veta.
	vec2 campus = uv * 4.3 + 0.11;
	float bright = step(hash2(floor(campus) + 7.0), 0.4 * marks.y) * lived * exp(-pow(length(fract(campus) - 0.5) * 6.0, 2.0));
	c += lamps.rgb * bright * (0.9 + 0.8 * night) * (1.0 - 0.5 * clouds);
	float vents = block * (1.0 - smoothstep(0.05, 0.14, length(abs(spot) - 0.11)));
	c += forge.rgb * (vents * 1.6 + works * exp(-gap * gap * 14.0) * 0.35) * mix(1.0, 0.6, city) * (0.8 + 0.2 * sin(TIME * 2.0 + pick * 40.0));
	c += ore.rgb * lip * mix(0.55, 0.3, city);
	// Con edificios asomando, el borde del aire está más afuera.
	float rim = 1.0 - sqrt(max(0.0, 1.0 - pow(min(r / (1.0 + TALL * 0.8 * people), 1.0), 2.0)));
	c += glow_tint.rgb * pow(rim, 2.5) * night * people * 0.35;
	c += lava.rgb * crack * ember * (0.55 + 0.35 * sin(TIME * 1.3 + ground * 20.0));
	if (hit_age >= 0.0) {
		float far = acos(clamp(dot(n, normalize(vec3(hit, sqrt(max(0.0, 1.0 - dot(hit, hit)))))), -1.0, 1.0));
		far += (ground - 0.5) * 0.35;
		float front = hit_size * (1.0 - exp(-hit_age * 1.6));
		float burnt = smoothstep(front, front - 0.25, far);
		float fire = exp(-pow((far - front) / 0.1, 2.0)) * exp(-hit_age * 0.7);
		float cooling = burnt * exp(-hit_age * 0.45);
		c = mix(c, c * 0.25, burnt * exp(-hit_age * 0.12));
		c += lava.rgb * cooling * (0.35 + 1.6 * crack) + blaze.rgb * (fire * 1.8 + cooling * cooling * 0.5);
	}
	c += air.rgb * pow(rim, 3.0) * (1.0 - 0.45 * city) * (0.25 + 0.75 * light) * (1.0 - dead * 0.7);
	float disc = solid;
	vec3 sky = mix(air.rgb, glow_tint.rgb, people * 0.35);
	float halo = pow(clamp(1.0 - (r - 1.0) / 0.25, 0.0, 1.0), 3.0) * (1.0 - disc) * (0.35 + 0.25 * people) * (1.0 - dead * 0.7);
	COLOR = vec4(mix(sky, c, disc), max(disc, halo));
}
