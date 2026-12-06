shader_type spatial;

// Cubos del suelo: mismo color por instancia que el material anterior (albedo, sin metal) y,
// encima, una luz interna que late cada cierto tiempo: una onda sale de la mesa mirada y recorre
// el suelo hacia afuera, como si los cubos guardaran una lámpara adentro.
// En móvil no hay glow (post-proceso), así que el encendido se lee como color y no como halo: por
// eso la tapa del cubo se enciende más que los lados, como la luz que escapa hacia arriba.
// Lo maneja `FloorCubes` (constantes `PULSE_*`); `center` es la mesa que mira la cámara.

uniform float energy : hint_range(0.0, 2.0) = 0.0;
uniform float period : hint_range(2.0, 30.0) = 8.0;      // cada cuántos segundos se repite la onda
uniform float wave_speed : hint_range(2.0, 40.0) = 16.0; // unidades por segundo que viaja
uniform float flash : hint_range(0.05, 1.0) = 0.30;     // fracción del período que dura el encendido
uniform vec2 center = vec2(0.0, 0.0);                    // mesa mirada (XZ), la pone `Board`

varying vec3 world_pos;
varying float up;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = clamp(VERTEX.y + 0.5, 0.0, 1.0);   // 1 en la tapa, 0 en la base
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.55;

	// Cada cubo arranca un poco antes o después según su celda: el anillo no es un círculo perfecto.
	float jitter = fract(sin(dot(floor(world_pos.xz), vec2(12.9898, 78.233))) * 43758.5453);
	float d = distance(world_pos.xz, center) + jitter * 0.9;
	float t = fract((TIME - d / wave_speed) / period);
	float lit = 0.0;
	if (t < flash) {
		lit = sin(t / flash * PI);   // sube y baja dentro de la ventana del destello
		lit *= lit;
	}
	// Luz del color del propio cubo, con un poco de blanco: parece que sale de adentro.
	vec3 glow = COLOR.rgb * 0.92 + vec3(0.08);
	// La luz vive cerca de la tapa: en los lados se apaga hacia la base del cubo.
	float face = up * up;
	EMISSION = glow * lit * energy * mix(0.04, 1.0, face);
}
