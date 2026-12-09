# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

class_name TileFx
extends RefCounted
## Efectos de ficha: destello y onda al emparejar, chispas, brillo de la ficha elegida y sacudida del
## error. Solo dibuja y anima; las reglas del juego siguen en `Board`, que lo crea una vez (`Board.fx`).

const FLASH_Y := 0.15      # altura del destello sobre las fichas pendientes
const WAVE_Y := -0.10      # la onda plana apoya sobre la losa de la mesa, debajo de las fichas
const SPARK_AMOUNT := 26         # estrellas por ficha
const SPARK_LIFE := 0.95         # segundos que viven
const SPARK_SIZE := 0.28         # lado de cada estrella (incluye el halo)
# Colores por encima de 1: el glow de escritorio los recoge y en móvil siguen siendo blancos cálidos.
const SPARK_PALE := Color(2.4, 2.3, 2.0)
const SPARK_GOLD := Color(2.2, 1.4, 0.35)
const SPARK_ORANGE := Color(1.6, 0.62, 0.12)

var ring_mesh: ArrayMesh
var halo_mesh: ArrayMesh
var wave_mesh: ArrayMesh
var spark_tex: ImageTexture
var spark_mesh: QuadMesh

func _init() -> void:
	# Destello y halo con la silueta de la ficha (losa de 0.49 y esquinas de 0.16, desplazada 0.01)
	ring_mesh = TileMesh.ring(0.50, 0.74, 0.0, 8, 0.17)
	halo_mesh = TileMesh.ring(0.50, 0.565, 0.0, 8, 0.17)
	# Onda plana sobre la mesa: arranca en el borde de la ficha y se abre hacia afuera.
	wave_mesh = TileMesh.ring(0.52, 0.58, 0.0, 20)
	# Chispas: estrella con halo suave, blanca, para teñirla desde el color de la partícula
	spark_tex = _make_spark_texture()
	spark_mesh = _make_spark_mesh() if spark_tex != null else null

## Anillo sin iluminar, translúcido, para halos y destellos.
func ring_node(col: Color, mesh: ArrayMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Por encima de las caras translúcidas de las fichas resueltas
	m.render_priority = 2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col
	mi.material_override = m
	return mi

## Anillo que se abre y se apaga sobre la ficha resuelta.
func flash(t: Board.Tile, col: Color) -> void:
	var mi := ring_node(col, ring_mesh)
	# La ficha se hunde al resolverse; el destello se mantiene por encima del resto
	mi.position.y = FLASH_Y - Board.MATCH_Y
	mi.scale = Vector3.ONE * 0.8
	t.node.add_child(mi)
	var mat: StandardMaterial3D = mi.material_override
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 1.45, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(mi.queue_free)
	# Segunda onda, plana sobre la mesa: sale del borde de la ficha y se abre hacia afuera.
	var wave := ring_node(Color(col.r, col.g, col.b, 0.60), wave_mesh)
	wave.position.y = WAVE_Y - Board.MATCH_Y
	t.node.add_child(wave)
	var wmat: StandardMaterial3D = wave.material_override
	wmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD   # suma luz: se lee dorada sobre la losa
	var wt := wave.create_tween()
	wt.set_parallel(true)
	wt.tween_property(wave, "scale", Vector3.ONE * 1.5, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	wt.tween_property(wmat, "albedo_color:a", 0.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	wt.chain().tween_callback(wave.queue_free)

## Chispas al emparejar: un puñado de estrellas que saltan de la ficha y se apagan.
## Cuelgan de la ficha (se liberan con ella) y van en coordenadas globales, para que
## no la sigan cuando se hunde en la losa.
func sparks(t: Board.Tile) -> void:
	if spark_mesh == null:
		return
	var p := CPUParticles3D.new()
	p.mesh = spark_mesh
	p.amount = SPARK_AMOUNT
	p.lifetime = SPARK_LIFE
	p.one_shot = true
	p.explosiveness = 1.0        # todas a la vez: un estallido, no un chorro
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.24
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 1.8
	p.initial_velocity_max = 3.6
	p.gravity = Vector3(0, -3.2, 0)
	p.damping_min = 0.5
	p.damping_max = 1.3
	p.angular_velocity_min = -240.0
	p.angular_velocity_max = 240.0
	p.scale_amount_min = SPARK_SIZE * 0.55
	p.scale_amount_max = SPARK_SIZE * 1.30
	p.color_ramp = _spark_ramp()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = Vector3(0, 0.10, 0)
	t.node.add_child(p)
	p.emitting = true
	# Se limpian solas; si la ficha se libera antes, el tween muere con el nodo
	var tw := p.create_tween()
	tw.tween_interval(SPARK_LIFE + 0.10)
	tw.tween_callback(p.queue_free)

## Quad con la estrella del tema, siempre de cara a la cámara.
func _make_spark_mesh() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(SPARK_SIZE, SPARK_SIZE)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = spark_tex
	m.vertex_color_use_as_albedo = true  # el color de la partícula tiñe la estrella
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.render_priority = 2                # por encima de las caras translúcidas
	q.material = m
	return q

## Color de la chispa a lo largo de su vida: nace casi blanca, pasa enseguida a dorado intenso y se apaga en naranja.
func _spark_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.65, 1.0])
	g.colors = PackedColorArray([SPARK_PALE, SPARK_GOLD, SPARK_ORANGE, Color(SPARK_ORANGE.r, SPARK_ORANGE.g, SPARK_ORANGE.b, 0.0)])
	return g

func glow(t: Board.Tile, col: Color, energy: float) -> void:
	t.body_mat.emission_enabled = true
	t.body_mat.emission = col
	t.body_mat.emission_energy_multiplier = energy
	if t.halo == null:
		t.halo = ring_node(Color(col.r, col.g, col.b, 0.85), halo_mesh)
		t.halo.position.y = -0.075
		t.node.add_child(t.halo)
		var tw := t.halo.create_tween()
		tw.set_loops()
		tw.tween_property(t.halo, "scale", Vector3.ONE * 1.05, 0.9).set_trans(Tween.TRANS_SINE)
		tw.tween_property(t.halo, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_SINE)

func unglow(t: Board.Tile) -> void:
	t.body_mat.emission_enabled = false
	if t.halo != null:
		t.halo.queue_free()
		t.halo = null

func shake(t: Board.Tile) -> void:
	var tw := t.flip.create_tween()
	tw.tween_property(t.flip, "position:x", 0.1, 0.06)
	tw.tween_property(t.flip, "position:x", -0.1, 0.09)
	tw.tween_property(t.flip, "position:x", 0.0, 0.06)

## Estrella con halo: cada chispa lleva su propio resplandor, así se ve brillante incluso en
## móvil (donde el glow de pantalla completa está apagado por coste).
func _make_spark_texture() -> ImageTexture:
	var icon := UiTheme.icon("star", 48, Color.WHITE)
	if icon == null:
		return null
	var star: Image = icon.get_image().duplicate()
	if star.is_compressed() and star.decompress() != OK:
		return null
	star.convert(Image.FORMAT_RGBA8)
	var n := 96
	star.resize(n, n, Image.INTERPOLATE_LANCZOS)
	var glow: Image = UiTheme.radial_glow(n, Color.WHITE).get_image()
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var ga: float = (glow.get_pixel(x, y) as Color).a * 0.45
			var sa: float = (star.get_pixel(x, y) as Color).a
			img.set_pixel(x, y, Color(1, 1, 1, clampf(ga + sa * (1.0 - ga), 0.0, 1.0)))
	return ImageTexture.create_from_image(img)
