shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

// Barrido de brillo sobre la cara de una ficha o loseta: una banda diagonal que
// entra y sale. Se engancha como `next_pass` solo mientras dura el gesto y se
// retira al terminar, así en reposo no queda una pasada transparente dibujándose.
// Lo maneja `TileLook.sheen()`.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.95, 0.78, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.5;
uniform float width : hint_range(0.01, 0.5) = 0.16;

void fragment() {
	// Diagonal de la cara: 0 en una esquina y 1 en la opuesta.
	float d = (UV.x + UV.y) * 0.5;
	// La banda cruza de -0,35 a 1,35 para entrar y salir de la ficha.
	float x = d - mix(-0.35, 1.35, progress);
	float band = 1.0 - smoothstep(0.0, width, abs(x));
	ALBEDO = tint.rgb;
	ALPHA = band * strength * tint.a;
}
