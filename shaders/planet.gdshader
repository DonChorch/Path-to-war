shader_type canvas_item;
// Esfera procedural con bandas, relieve, terminador y atmósfera.
uniform vec4 low : source_color;
uniform vec4 high : source_color;
uniform vec4 air : source_color;
uniform float seed = 0.0;
uniform float dead = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	// El disco ocupa el 80 % del cuadrado; el resto es atmósfera.
	vec2 p = (UV - 0.5) * 2.5;
	float r = length(p);
	float edge = fwidth(r);
	float z = sqrt(max(0.0, 1.0 - r * r));
	vec2 map = vec2(atan(p.x, z + 0.001) * 1.6 + TIME * 0.012 + seed, p.y * 2.2 + seed * 0.37);
	float land = noise(map * 2.0) * 0.55 + noise(map * 5.0) * 0.3 + noise(map * 11.0) * 0.15;
	float bands = 0.5 + 0.5 * sin(p.y * 9.0 + land * 5.0 + seed);
	float relief = mix(land, bands, step(0.5, fract(seed * 0.123)) * (1.0 - dead) * 0.6);
	vec3 c = mix(low.rgb, high.rgb, smoothstep(0.25, 0.75, relief));
	float light = clamp(dot(vec3(p, z), normalize(vec3(-0.55, -0.6, 0.6))), 0.0, 1.0);
	c *= 0.12 + 1.05 * light;
	c += air.rgb * pow(1.0 - z, 3.0) * (0.25 + 0.75 * light) * (1.0 - dead * 0.7);
	float disc = 1.0 - smoothstep(1.0 - edge * 1.5, 1.0, r);
	float halo = pow(clamp(1.0 - (r - 1.0) / 0.25, 0.0, 1.0), 3.0) * (1.0 - disc) * 0.35 * (1.0 - dead * 0.7);
	COLOR = vec4(mix(air.rgb, c, disc), max(disc, halo));
}
