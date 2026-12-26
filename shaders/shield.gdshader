shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
// Escudo: burbuja ovalada. Un contorno por capa, y ondas que nacen donde pega cada impacto.
uniform vec4 tint : source_color;
uniform vec4 spark : source_color;
uniform int layers = 1;
// Lo que le queda a la capa de afuera, de 0 a 1.
uniform float left = 1.0;
uniform float power = 1.0;
// Dirección en el plano de la nave (xy), segundos desde el golpe y fuerza. Fuerza 0: ninguno.
uniform vec4 hits[4];
varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

float hexes(vec2 p) {
	p = abs(mod(p + vec2(0.5, 0.866), vec2(1.0, 1.732)) - vec2(0.5, 0.866));
	return max(p.x, dot(p, vec2(0.5, 0.866)));
}

void fragment() {
	vec3 n = normalize(spot);
	// 0 en el centro y 1 en el borde, como en una esfera aunque la burbuja sea chata.
	float rim = 1.0 - clamp(n.y, 0.0, 1.0);
	float cell = min(hexes(n.xz * 6.0), hexes(n.xz * 6.0 + vec2(0.5, 0.866)));
	float mesh = smoothstep(0.36, 0.48, cell);
	float glow = 0.07 + 0.5 * pow(rim, 2.0) + 0.07 * mesh * (0.4 + rim) + 0.22 * pow(clamp(dot(n, normalize(vec3(-0.5, 0.75, -0.45))), 0.0, 1.0), 24.0);
	float wide = fwidth(rim) + 0.012;
	for (int i = 0; i < layers; i++) {
		float line = 1.0 - smoothstep(0.0, wide, abs(rim - (0.9 - 0.14 * float(i))));
		glow += line * (i == 0 ? 0.15 + 0.4 * left : 0.45);
	}
	float hot = 0.0;
	for (int i = 0; i < 4; i++) {
		if (hits[i].w > 0.0) {
			float far = acos(clamp(dot(n, normalize(vec3(hits[i].x, 0.55, hits[i].y))), -1.0, 1.0));
			float age = hits[i].z;
			float wave = exp(-pow((far - age * 4.5) / 0.16, 2.0)) * exp(-age * 3.0);
			float bruise = exp(-far * far * 5.0) * exp(-age * 4.0);
			hot += hits[i].w * (bruise * (0.7 + 0.8 * mesh) + wave * (0.5 + 0.7 * mesh));
		}
	}
	ALBEDO = mix(tint.rgb, spark.rgb, clamp(hot, 0.0, 0.85));
	ALPHA = clamp(glow * power + hot, 0.0, 0.95);
}
