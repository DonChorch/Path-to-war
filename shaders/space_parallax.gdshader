shader_type canvas_item;
// Fondo a pantalla completa: cuatro capas de estrellas y una nebulosa en cuatro profundidades.
// El gas sale de `resources/nebula.png` (lo crea `scripts/make_nebula.py`): R nubes, G filamentos, B polvo oscuro.
// `offset` es la posición de la cámara en píxeles; `zoom`, el de la cámara.
uniform vec4 space : source_color;
uniform vec4 nebula : source_color;
uniform vec4 dust : source_color;
uniform vec4 hot : source_color;
uniform vec4 cold : source_color;
uniform sampler2D gas : repeat_enable, filter_linear_mipmap;
uniform vec4 star : source_color;
uniform vec4 tint : source_color;
uniform vec2 offset;
uniform vec2 screen = vec2(1280.0, 720.0);
uniform float zoom = 1.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Una estrella como mucho por celda. El radio va en píxeles de pantalla: siempre nítida.
float stars(vec2 px, float depth, float cell, float radius, float density) {
	vec2 p = (px / mix(1.0, zoom, depth) + offset * depth) / cell;
	vec2 id = floor(p);
	float pick = hash(id + depth * 91.0);
	if (pick > density) {
		return 0.0;
	}
	vec2 center = vec2(hash(id + 3.1), hash(id + 7.7)) * 0.8 + 0.1;
	float dist = length(fract(p) - center) * cell * mix(1.0, zoom, depth);
	float twinkle = 0.78 + 0.22 * sin(TIME * (0.5 + pick * 9.0) + pick * 600.0);
	return (smoothstep(radius + 0.7, radius - 0.4, dist) + 0.16 * exp(-dist / radius)) * twinkle;
}

// Punto del mapa de gas para una capa: `depth` es cuánto sigue a la cámara; `tile`, cada cuántos píxeles se repite.
vec2 layer(vec2 px, float depth, float tile, float turn) {
	vec2 p = (px / mix(1.0, zoom, depth) + offset * depth) / tile;
	return mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
}

void fragment() {
	vec2 px = (UV - 0.5) * screen;
	// Zonas enormes: deciden el color y dónde hay gas, así cada región se reconoce.
	vec2 region = texture(gas, layer(px, 0.09, 5200.0, 0.4) + 0.31).rb;
	float warm = smoothstep(0.12, 0.5, region.x);
	// Del fondo al frente: gas lejano, filamentos, polvo que tapa y jirones cercanos.
	float deep = texture(gas, layer(px, 0.05, 1900.0, 0.0)).r;
	float body = texture(gas, layer(px, 0.12, 1500.0, 2.1) + 0.5).r;
	float threads = texture(gas, layer(px, 0.12, 1250.0, 2.1)).g;
	float lanes = texture(gas, layer(px, 0.18, 1700.0, 1.2)).b;
	float wisps = texture(gas, layer(px, 0.34, 2300.0, 3.7)).g;
	vec3 gas_color = mix(cold.rgb, hot.rgb, warm);
	float cover = lanes * 0.72;

	vec3 c = mix(space.rgb, mix(dust.rgb, nebula.rgb, warm), deep * 0.9);
	c += gas_color * body * (0.16 + 0.62 * deep * body);
	c += mix(gas_color, tint.rgb, 0.3) * threads * (0.12 + 0.75 * body);
	float far = stars(px, 0.05, 40.0, 0.55, 0.5) * 0.4 + stars(px, 0.12, 60.0, 0.7, 0.4) * 0.5;
	c += star.rgb * far;
	c *= 1.0 - cover;
	c += gas_color * wisps * 0.13;
	c += star.rgb * stars(px, 0.3, 95.0, 0.95, 0.35) * 0.7;
	c += mix(star.rgb, tint.rgb, 0.35) * stars(px, 0.6, 210.0, 1.4, 0.3);
	// Un grano mínimo evita los escalones en los degradados oscuros.
	c += (hash(FRAGCOORD.xy) - 0.5) / 255.0;
	COLOR = vec4(c, 1.0);
}
