shader_type spatial;
render_mode cull_disabled;
// Casco pintado, con relieve. `skin`: color y, en el alfa, dónde va el de la facción. `relief`: pendiente en rg y luces propias en b.
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : filter_linear_mipmap_anisotropic;
uniform vec4 accent : source_color;
uniform float ghost = 0.0;
// Pedazo del casco que se dibuja, o -1 para la nave entera; `cuts` son los centros de los pedazos.
uniform int shard = -1;
uniform vec2 cuts[4];
// Metal al rojo de una rotura reciente, de 0 a 1.
uniform float heat = 0.0;
uniform vec4 molten : source_color;
// Plaga a bordo, de 0 a 1: manchas que comen el casco, con vetas que laten.
uniform float sick = 0.0;
uniform vec4 gas : source_color;
varying vec3 model_pos;
varying vec3 model_normal;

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

void vertex() {
	model_pos = VERTEX;
	model_normal = NORMAL;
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
	vec4 paint = texture(skin, UV);
	// La máscara arranca en 8 de 255: con alfa 0, el WebP con pérdida borraría el color.
	paint.a = clamp((paint.a * 255.0 - 8.0) / 247.0, 0.0, 1.0);
	vec3 bump = texture(relief, UV).rgb;
	vec2 lean = bump.rg * 2.0 - 1.0;
	// La textura se proyecta desde arriba: el relieve se suma en el espacio de la nave.
	vec3 n = normalize(model_normal + vec3(lean.x, 0.0, -lean.y) * 0.6);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float grey = dot(paint.rgb, vec3(0.333));
	// Curva: hunde las juntas y baja el beige.
	vec3 metal = mix(vec3(grey) * vec3(0.93, 0.98, 1.08), paint.rgb, 0.9) * mix(0.65, 1.4, smoothstep(0.05, 0.6, grey));
	// El color de la facción conserva los raspones de la pintura.
	ALBEDO = mix(metal, accent.rgb * (0.12 + 0.9 * smoothstep(0.1, 0.62, grey)), paint.a);
	METALLIC = 0.35;
	ROUGHNESS = mix(0.62, 0.38, grey);
	SPECULAR = 0.6;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = paint.rgb * bump.b * 1.5 + accent.rgb * (paint.a * 0.18 + rim * 0.22);
	if (sick > 0.0) {
		vec2 place = model_pos.xz;
		float rot = noise(place * 0.13 + 7.0) * 0.6 + noise(place * 0.33) * 0.4;
		float need = mix(0.68, 0.44, sick);
		float eaten = smoothstep(need, need + 0.12, rot);
		float vein = pow(1.0 - abs(noise(place * 0.42 + 3.0) * 2.0 - 1.0), 9.0);
		float edge = smoothstep(need - 0.05, need + 0.02, rot) * (1.0 - eaten);
		ALBEDO = mix(ALBEDO, gas.rgb * vec3(0.16, 0.26, 0.2), eaten * 0.85);
		EMISSION = EMISSION * (1.0 - 0.8 * eaten) + gas.rgb * (edge * 0.35 + eaten * vein * (0.7 + 0.4 * sin(TIME * 2.6 + place.x * 0.15)));
	}
	if (shard >= 0) {
		// Sin energía: casco quemado y roturas al rojo.
		ALBEDO *= 0.65;
		EMISSION = molten.rgb * heat * (torn * 1.8 + (FRONT_FACING ? 0.0 : 0.7));
	}
}
