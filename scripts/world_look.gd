# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

class_name WorldLook
extends Node3D
## El aspecto del mundo, sin reglas de juego: entorno nocturno (cielo, niebla, reflejos), la luna
## que proyecta sombras, la lámpara cálida, el suelo cercano y lejano y el suelo de cubos.
## `Board` lo crea una vez, guarda sus nodos como atajos (`sun`, `env`, `warm`, `floor_cubes`...) y le
## pide `apply_lighting`, `apply_render_scale` o `sync_ground_planes`. Los valores ajustables en el taller
## (`Board.MOON_ENERGY`, `Board.WARM_ENERGY`...) siguen en `Board`, que es donde los busca `dev_knobs`.

const FOG_COLOR := Color("101d38")   # fondo y niebla de la noche
const MOON_COLOR := Color("a9c8ff")
const WARM_COLOR := Color("ffd6a0")
const AMBIENT_COLOR := Color("93aedb")

var env: Environment
var sun: DirectionalLight3D
var warm: OmniLight3D          # lámpara cálida: acompaña al punto de mira, sin sombras
var ground_pad: MeshInstance3D
var ground_mesh: PlaneMesh
var far_plane: MeshInstance3D   # plano lejano del suelo (sigue a FloorCubes.GROUND_Y)
var ground_mat: StandardMaterial3D
var far_mat: StandardMaterial3D
var floor_cubes: FloorCubes

func _ready() -> void:
	_build()

## Color del suelo al borde de la pantalla: también es el fondo lejano de la escena.
func _ground_edge() -> Color:
	return Color("22345c")

## Suelo: foco de luz bajo el tablero, dos manchas de color suaves, el anillo que
## enmarca la losa y la viñeta hacia los bordes; un grano fino evita las bandas.
## La parte visible es la franja central del cuadrado (ver `_layout`), así que el
## degradado se aprieta alrededor del tablero en lugar de repartirse por todo él.
func _ground_texture() -> ImageTexture:
	var n := 128
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	var mid := Color("b9d0f5")    # justo bajo el tablero: la mesa todavía recibe luz
	var ring := Color("6d8ac4")   # anillo que lo enmarca
	var out := _ground_edge()
	var cool := Color("9ab4ee")   # mancha fría (arriba a la izquierda)
	var warm := Color("d9c3a8")   # mancha cálida (abajo a la derecha)
	for y in n:
		var fy: float = (float(y) + 0.5) / float(n)
		for x in n:
			var fx: float = (float(x) + 0.5) / float(n)
			var d: float = (Vector2(fx, fy) * 2.0 - Vector2.ONE).length()
			var col: Color = mid
			col = col.lerp(cool, 0.60 * pow(clampf(1.0 - Vector2(fx, fy).distance_to(Vector2(0.33, 0.30)) / 0.45, 0.0, 1.0), 1.5))
			col = col.lerp(warm, 0.50 * pow(clampf(1.0 - Vector2(fx, fy).distance_to(Vector2(0.67, 0.72)) / 0.45, 0.0, 1.0), 1.5))
			col = col.lerp(ring, smoothstep(0.22, 0.58, d))
			col = col.lerp(out, smoothstep(0.62, 1.02, d))
			# Grano fino: el degradado es de 8 bits y sin él se verían bandas
			var r: float = sin(float(x) * 12.9898 + float(y) * 78.233) * 43758.5453
			var g: float = (r - floorf(r) - 0.5) * 0.024
			img.set_pixel(x, y, Color(clampf(col.r + g, 0.0, 1.0), clampf(col.g + g, 0.0, 1.0), clampf(col.b + g, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

## Entorno para los reflejos del metal: degradado con focos suaves (softbox) y un
## brillo cálido en el horizonte, que tiñe las partes bajas de la ficha dorada.
func _make_sky() -> Sky:
	var img := Image.create_empty(512, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		var t: float = float(y) / 255.0
		var col: Color
		if t < 0.5:
			col = Color("101d38").lerp(Color("2a3d6b"), t * 2.0)
		else:
			col = Color("2a3d6b").lerp(Color("0d162b"), (t - 0.5) * 2.0)
		img.fill_rect(Rect2i(0, y, 512, 1), col)
	# Focos: [centro, alto, brillo]; el de arriba hace de luna en los reflejos del oro
	for band in [[18, 54, 0.62], [96, 30, 0.30], [168, 44, 0.16]]:
		var y0: int = band[0]
		var bh: int = band[1]
		for y in range(y0, mini(y0 + bh, 256)):
			var f: float = 1.0 - absf(float(y - y0) / float(bh) - 0.5) * 2.0
			f = pow(clampf(f, 0.0, 1.0), 0.6) * float(band[2])
			img.fill_rect(Rect2i(0, y, 512, 1), (img.get_pixel(0, y) as Color).lerp(Color.WHITE, f))
	# Brillo del horizonte: un tinte cálido muy tenue bajo la luna
	var glow := Color("ffd6a0")
	for y in range(96, 180):
		var f: float = 1.0 - absf(float(y) - 138.0) / 42.0
		f = pow(clampf(f, 0.0, 1.0), 1.4) * 0.10
		img.fill_rect(Rect2i(0, y, 512, 1), (img.get_pixel(0, y) as Color).lerp(glow, f))
	var sm := PanoramaSkyMaterial.new()
	sm.panorama = ImageTexture.create_from_image(img)
	sm.energy_multiplier = Board.SKY_ENERGY
	var sky := Sky.new()
	sky.sky_material = sm
	return sky

## Resolución del 3D según la plataforma: en móvil baja (mucho menos trabajo por pantalla) y se
## amplía con filtro bilineal; la capa 2D (interfaz y textos) no se ve afectada.
func apply_render_scale(mobile: bool) -> void:
	get_viewport().scaling_3d_scale = Board.MOBILE_SCALE_3D if mobile else 1.0

func _build() -> void:
	apply_render_scale(OS.has_feature("mobile"))
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = FOG_COLOR
	env.sky = _make_sky()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = AMBIENT_COLOR
	env.ambient_light_energy = Board.AMBIENT_ENERGY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.glow_enabled = not OS.has_feature("mobile")   # en móvil cuesta pasadas de pantalla completa y casi no se nota
	env.glow_intensity = 0.40
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.35
	env.set("glow_levels/1", 1.0)
	env.set("glow_levels/2", 0.6)
	env.set("glow_levels/3", 0.3)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = FOG_COLOR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# Luna: luz fría y oblicua, la única que proyecta sombras (las sombras largas delatan la noche).
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 152, 0)
	sun.light_color = MOON_COLOR
	sun.light_energy = Board.MOON_ENERGY
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.5
	# Un poco de blur y menos opacidad disimulan el escalón del borde en el mapa de sombras
	# de baja resolución del móvil, sin pagar más muestras ni resolución.
	sun.shadow_blur = 1.25
	sun.shadow_opacity = 0.7
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 12.0
	# El valor por defecto (0,8) empieza a apagar la sombra demasiado pronto: con 0,95
	# se mantiene hasta cerca del borde, sin dejar de difuminarse del todo.
	sun.directional_shadow_fade_start = 0.95
	add_child(sun)
	# Lámpara cálida sobre la mesa: suaviza las sombras y deja un charco de luz sin pagar
	# un segundo mapa de sombras. Sigue al punto de mira en `_update_cam`.
	warm = OmniLight3D.new()
	warm.light_color = WARM_COLOR
	warm.light_energy = Board.WARM_ENERGY
	warm.omni_range = Board.WARM_RANGE
	warm.shadow_enabled = false
	add_child(warm)
	# Suelo cercano: degradado radial que enmarca el tablero (se ajusta en _layout)
	ground_pad = MeshInstance3D.new()
	ground_mesh = PlaneMesh.new()
	ground_mesh.size = Vector2(9, 9)
	ground_pad.mesh = ground_mesh
	ground_mat = StandardMaterial3D.new()
	ground_mat.albedo_texture = _ground_texture()
	ground_mat.roughness = 0.95
	ground_mat.metallic = 0.0
	ground_pad.material_override = ground_mat
	ground_pad.position.y = FloorCubes.GROUND_Y + 0.005
	ground_pad.visible = false
	add_child(ground_pad)
	floor_cubes = FloorCubes.new()
	add_child(floor_cubes)
	# Suelo lejano: el mismo color del borde, para que no se vea el límite
	far_plane = MeshInstance3D.new()
	var fpm := PlaneMesh.new()
	fpm.size = Vector2(300, 300)
	far_plane.mesh = fpm
	far_mat = StandardMaterial3D.new()
	far_mat.albedo_color = _ground_edge()
	far_mat.roughness = 0.95
	far_plane.material_override = far_mat
	far_plane.position.y = FloorCubes.GROUND_Y
	add_child(far_plane)

## Reposiciona los planos del suelo cuando cambia `FloorCubes.SINK` (taller de desarrollo).
func sync_ground_planes() -> void:
	if ground_pad != null:
		ground_pad.position.y = FloorCubes.GROUND_Y + 0.005
	if far_plane != null:
		far_plane.position.y = FloorCubes.GROUND_Y

## Aplica la intensidad de las luces (`scale` es el factor de prueba de las flechas ↑ ↓).
func apply_lighting(scale: float) -> void:
	if sun == null or env == null:
		return
	sun.light_energy = Board.MOON_ENERGY * scale
	env.ambient_light_energy = Board.AMBIENT_ENERGY * scale
	if warm != null:
		warm.light_energy = Board.WARM_ENERGY * scale
	if floor_cubes != null:
		floor_cubes.apply_pulse()
	print("Luz x%.2f: luna %.2f, cálida %.2f, ambiental %.2f" % [
		scale, sun.light_energy, warm.light_energy if warm != null else -1.0,
		env.ambient_light_energy])
