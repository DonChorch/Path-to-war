shader_type canvas_item;
// Velo espectral: el espacio se ondula y se cierra sobre la nave, que se deshace de proa a popa. Puesto, su silueta curva lo que tiene detrás.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
// Las naves con velo, dibujadas aparte y en los mismos píxeles que la pantalla (alfa premultiplicado).
uniform sampler2D hull : repeat_disable, filter_linear;
uniform vec4 tint : source_color;
uniform vec4 spark : source_color;
// 0, a la vista; 1, oculta.
uniform float veil = 0.0;
// 1 si quien mira la distingue aun oculta: la propia, o una dentro de su detector.
uniform float known = 1.0;
uniform float heading = 0.0;
// Fuerza de los destellos, según los ajustes.
uniform float glare = 1.0;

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

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float body = smoothstep(1.0, 0.6, r);
	// Cuánto se mueve el espacio: nada en los extremos, todo a mitad de camino.
	float act = pow(max(sin(PI * veil), 0.0), 0.7);
	// Pantalla por unidad de `p`: el efecto acompaña al zoom.
	vec2 span = 0.5 * SCREEN_PIXEL_SIZE / max(fwidth(UV), vec2(0.0001));
	float c = cos(heading);
	float s = sin(heading);
	vec2 along = vec2(c * p.x + s * p.y, c * p.y - s * p.x);

	// Onda que se cierra sobre la nave al ocultarse y se abre al aparecer.
	vec2 way = p / max(r, 0.001);
	float ring = (r - mix(0.95, 0.05, veil)) / 0.1;
	float pulse = exp(-ring * ring);
	float ripple = sin(r * 34.0 + veil * 40.0) * smoothstep(0.0, 0.25, r);
	vec2 flow = vec2(noise(along * vec2(5.0, 9.0) + TIME * vec2(1.3, 0.4)), noise(along * vec2(5.0, 9.0) + 31.0 - TIME * vec2(0.9, 0.6))) - 0.5;
	vec2 bend = body * act * (way * (0.022 * ripple + 0.2 * pulse) + flow * 0.05);

	// La nave se deshace de proa a popa y se estira mientras lo hace.
	float gone = smoothstep(0.0, 0.7, veil * 1.6 - 0.3 - 0.3 * clamp(0.5 - along.x, 0.0, 1.0));
	vec2 pull = bend * 0.7 + vec2(c, s) * act * (0.05 + 0.3 * gone) * (noise(vec2(along.y * 60.0, TIME * 5.0)) - 0.5);
	vec4 red = texture(hull, SCREEN_UV + pull * 1.12 * span);
	vec4 ship = texture(hull, SCREEN_UV + pull * span);
	vec4 blue = texture(hull, SCREEN_UV + pull * 0.88 * span);
	vec3 paint = vec3(red.r, ship.g, blue.b);

	// Bordes de la silueta: hacia dónde cae, para curvar el fondo como un vidrio.
	vec2 e = 0.011 * span;
	vec2 at = SCREEN_UV + bend * span;
	float left = texture(hull, at - vec2(e.x, 0.0)).a;
	float right = texture(hull, at + vec2(e.x, 0.0)).a;
	float up = texture(hull, at - vec2(0.0, e.y)).a;
	float down = texture(hull, at + vec2(0.0, e.y)).a;
	vec2 slope = vec2(right - left, down - up);
	float inside = (left + right + up + down) * 0.25;
	float rim = clamp(length(slope), 0.0, 1.0);
	// Sin detector no queda nada que delate a la nave oculta.
	float glass = gone * mix(1.0 - smoothstep(0.75, 1.0, veil), 1.0, known);
	bend += glass * (slope * 0.12 + inside * (vec2(0.09, 0.05) + flow * 0.1));

	vec3 seen;
	seen.r = texture(screen, SCREEN_UV + bend * 1.15 * span).r;
	seen.g = texture(screen, SCREEN_UV + bend * span).g;
	seen.b = texture(screen, SCREEN_UV + bend * 0.85 * span).b;

	float solid = mix(1.0, 0.12 * known, gone);
	seen = seen * (1.0 - ship.a * solid) + paint * solid;
	// Brillo que recorre el casco en el frente de la disolución, y contorno que queda respirando.
	float front = exp(-pow((gone - 0.45) / 0.22, 2.0)) * act;
	float grain = 0.55 + 0.9 * noise(along * vec2(9.0, 40.0) + TIME * vec2(6.0, 0.0));
	seen += mix(tint.rgb, spark.rgb, 0.55 * front) * front * (inside * 0.75 * grain + rim * 0.7) * glare;
	// Sobre un planeta claro el contorno no alcanza: la silueta también lo oscurece.
	seen *= 1.0 - 0.45 * glass * inside * known;
	seen += tint.rgb * glass * (inside * 0.05 + rim * (0.34 + 0.16 * sin(TIME * 2.2 - along.x * 9.0)));
	seen += tint.rgb * pulse * pulse * body * act * 0.2 * glare;
	COLOR = vec4(seen, clamp(max(body, 0.0) * 1.6, 0.0, 1.0));
}
