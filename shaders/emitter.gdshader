shader_type canvas_item;
// Emisor del escudo planetario. El color del dibujo es el de la facción y su alfa, cuánto está encendido.
varying vec4 flag;

void vertex() {
	flag = COLOR;
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	// El magenta de la lámina es el lugar del color de la facción.
	float mark = clamp((min(t.r, t.b) - t.g - 0.12) * 3.4, 0.0, 1.0);
	vec3 c = mix(t.rgb, flag.rgb * max(t.r, t.b), mark) * 1.15;
	// Apagado: gris, sin luz ni color de facción.
	COLOR = vec4(mix(vec3(dot(c, vec3(0.33))) * vec3(0.5, 0.5, 0.56), c, flag.a), t.a);
}
