shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

// Pulso de borde sobre el cuerpo dorado de una ficha o loseta: el fresnel enciende
// el bisel y se apaga. Se engancha como `next_pass` solo durante el gesto y se retira
// al terminar, así en reposo no queda una pasada transparente dibujándose.
// Lo maneja `TileLook.rim()`.

uniform vec4 rim : source_color = vec4(1.0, 0.86, 0.50, 1.0);
uniform float power : hint_range(0.5, 8.0) = 2.2;
uniform float strength : hint_range(0.0, 1.5) = 0.0;

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), power);
	ALBEDO = rim.rgb;
	ALPHA = f * strength * rim.a;
}
