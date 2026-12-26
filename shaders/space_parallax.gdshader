shader_type canvas_item;
// Fondo a pantalla completa: tres capas de estrellas y nebulosa, todo procedural.
// `offset` es la posición de la cámara en píxeles; `zoom`, el de la cámara.
uniform vec4 space : source_color;
uniform vec4 nebula : source_color;
uniform vec4 dust : source_color;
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

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float gain = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += noise(p) * gain;
		p = p * 2.03 + 17.0;
		gain *= 0.5;
	}
	return sum;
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

void fragment() {
	vec2 px = (UV - 0.5) * screen;
	vec2 cloud = (px + offset * 0.08) / 620.0;
	float a = fbm(cloud + 4.0);
	float b = fbm(cloud * 1.7 - 9.0 + a);
	vec3 c = space.rgb;
	c = mix(c, nebula.rgb, smoothstep(0.38, 0.85, a) * 0.95);
	c = mix(c, dust.rgb, smoothstep(0.42, 0.9, b) * 0.8);
	c += tint.rgb * pow(a * b, 3.0) * 0.55;
	float far = stars(px, 0.12, 46.0, 0.6, 0.45);
	float mid = stars(px, 0.3, 95.0, 0.95, 0.4);
	float near = stars(px, 0.6, 210.0, 1.4, 0.3);
	c += star.rgb * (far * 0.45 + mid * 0.7) + mix(star.rgb, tint.rgb, 0.35) * near;
	COLOR = vec4(c, 1.0);
}
