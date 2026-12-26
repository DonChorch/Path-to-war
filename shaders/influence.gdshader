shader_type canvas_item;
// Radar: mancha de color de cada facción alrededor de sus planetas. El mundo es toroidal.
uniform vec4 ground : source_color;
uniform vec4 tints[6] : source_color;
// xy: posición (0 a 1), z: radio, w: bando.
uniform vec4 worlds[64];

void fragment() {
	float reach[6];
	for (int s = 0; s < 6; s++) {
		reach[s] = 0.0;
	}
	for (int i = 0; i < 64; i++) {
		if (worlds[i].z > 0.001) {
			vec2 d = abs(UV - worlds[i].xy);
			d = min(d, 1.0 - d);
			reach[int(worlds[i].w)] += exp(-dot(d, d) / (worlds[i].z * worlds[i].z));
		}
	}
	int first = 0;
	float best = 0.0;
	float second = 0.0;
	for (int s = 0; s < 6; s++) {
		if (reach[s] > best) {
			second = best;
			best = reach[s];
			first = s;
		} else {
			second = max(second, reach[s]);
		}
	}
	// Frontera nítida: donde se apaga la mancha o empieza la del rival.
	float hold = min(best - 0.3, best - second);
	float inside = smoothstep(0.0, 0.06, hold);
	float edge = inside * (1.0 - smoothstep(0.06, 0.2, hold));
	vec4 tint = tints[first];
	COLOR = vec4(mix(ground.rgb, tint.rgb, inside * 0.26 + edge * 0.34), mix(ground.a, 1.0, inside * 0.5));
}
