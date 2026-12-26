shader_type canvas_item;
// Mina camuflada: el espacio detrás se curva como en una lente y tiembla apenas.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 rim : source_color;
uniform float phase;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float body = smoothstep(1.0, 0.55, r);
	float wave = sin(r * 13.0 - TIME * 2.2 + phase) * 0.5 + sin(atan(p.y, p.x) * 3.0 + TIME * 0.9 + phase) * 0.35;
	// Píxeles de pantalla por unidad de UV: el efecto acompaña al zoom.
	vec2 span = SCREEN_PIXEL_SIZE / max(fwidth(UV), vec2(0.0001));
	vec2 bend = p * span * body * (0.16 + 0.07 * wave);
	vec3 seen;
	seen.r = texture(screen, SCREEN_UV - bend * 1.25).r;
	seen.g = texture(screen, SCREEN_UV - bend).g;
	seen.b = texture(screen, SCREEN_UV - bend * 0.75).b;
	// Sobre el vacío no hay nada que curvar: un reflejo tenue delata el borde.
	float edge = smoothstep(0.35, 0.62, r) * smoothstep(0.95, 0.66, r);
	seen += rim.rgb * edge * (0.10 + 0.07 * wave);
	COLOR = vec4(seen, body);
}
