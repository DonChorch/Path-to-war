shader_type canvas_item;
// Planeta roto de la portada: el fuego respira y ondula, y el borde izquierdo se funde con el cielo.
uniform float heat = 1.0;

const float FADE = 0.2;

void fragment() {
	vec3 raw = texture(TEXTURE, UV).rgb;
	float fire = smoothstep(0.12, 0.5, raw.r - raw.b);
	vec2 uv = UV + fire * 0.0022 * vec2(sin(UV.y * 70.0 + TIME * 1.7), cos(UV.x * 60.0 + TIME * 1.3));
	vec3 c = texture(TEXTURE, uv).rgb;
	float beat = 0.9 + 0.14 * sin(TIME * 0.9 + uv.x * 9.0) * sin(TIME * 0.6 + uv.y * 7.0);
	COLOR = vec4(c * mix(1.0, beat * heat, fire), smoothstep(0.0, FADE, UV.x));
}
