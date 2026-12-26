shader_type spatial;
render_mode cull_disabled;
// Casco: paneles en espacio de modelo, franjas de la facción y luces.
// COLOR del vértice: r = franja, g = luz propia, b = pieza oscura.
uniform vec4 metal : source_color;
uniform vec4 shade : source_color;
uniform vec4 accent : source_color;
uniform float ghost = 0.0;
// Pedazo del casco que se dibuja, o -1 para la nave entera; `cuts` son los centros de los pedazos.
uniform int shard = -1;
uniform vec2 cuts[4];
// Metal al rojo de una rotura reciente, de 0 a 1.
uniform float heat = 0.0;
uniform vec4 molten : source_color;
varying vec3 model_pos;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	model_pos = VERTEX;
}

void fragment() {
	if (ghost > 0.0 && hash(floor(FRAGCOORD.xy)) < ghost) {
		discard;
	}
	float torn = 0.0;
	if (shard >= 0) {
		// Bordes mellados: el pedazo más cercano, con ruido.
		vec2 place = model_pos.xz + (vec2(hash(floor(model_pos.xz * 0.5)), hash(floor(model_pos.zx * 0.5) + 9.0)) - 0.5) * 3.0;
		float mine = distance(place, cuts[shard]);
		float other = 1e6;
		for (int i = 0; i < 4; i++) {
			if (i != shard) {
				other = min(other, distance(place, cuts[i]));
			}
		}
		if (mine > other) {
			discard;
		}
		torn = 1.0 - smoothstep(0.0, 5.0, other - mine);
	}
	// Filas de paneles desfasadas, como ladrillos: evita el aspecto de cuadrícula.
	float row = floor(model_pos.z * 0.3 + 0.5);
	vec2 cell = vec2(model_pos.x * 0.12 + hash(vec2(row, 4.0)), model_pos.z * 0.3 + 0.5);
	vec2 inside = abs(fract(cell) - 0.5);
	float seam = max(smoothstep(0.47, 0.5, inside.x), smoothstep(0.44, 0.5, inside.y));
	float plate = hash(floor(cell) + 7.0);
	vec3 base = mix(metal.rgb, shade.rgb, clamp(COLOR.b * 0.85 + step(0.8, plate) * 0.35, 0.0, 1.0)) * (0.5 + 0.16 * plate);
	base = mix(base, accent.rgb * 0.8, clamp(COLOR.r * 0.9, 0.0, 1.0));
	base *= 1.0 - 0.4 * seam * (1.0 - COLOR.g);
	// Filas de ventanillas a lo largo del casco.
	float window = step(0.72, hash(floor(vec2(model_pos.x * 0.9, row)) + 3.0)) * step(inside.y, 0.1) * step(plate, 0.4) * (1.0 - COLOR.r) * (1.0 - COLOR.g);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = base;
	METALLIC = 0.45;
	ROUGHNESS = 0.38;
	EMISSION = accent.rgb * (COLOR.g * 1.1 + rim * 0.5 + COLOR.r * 0.12) + vec3(COLOR.g * 0.35) + mix(accent.rgb, vec3(1.0), 0.5) * window * 0.7;
	if (shard >= 0) {
		// Sin energía: casco quemado y roturas al rojo.
		ALBEDO *= 0.65;
		EMISSION = molten.rgb * heat * (torn * 1.8 + (FRONT_FACING ? 0.0 : 0.7));
	}
}
