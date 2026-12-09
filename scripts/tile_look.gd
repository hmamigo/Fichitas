# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

class_name TileLook
extends RefCounted
## Piezas visuales compartidas por el tablero y las losetas del mundo: el metal
## dorado de la ficha, su dorso con emblema y las mesas con marco barnizado.

const GOLD := Color("e9b949")
const FACE := 0.425   # semiancho de la cara de la ficha del tablero (para el bisel)
const SHEEN_SHADER := preload("res://assets/shaders/tile_sheen.gdshader")
const SHEEN_SECS := 0.34   # lo que tarda el brillo en cruzar la cara
const RIM_SHADER := preload("res://assets/shaders/gold_rim.gdshader")
const RIM_SECS := 0.34     # lo que dura el pulso del borde dorado

## Aire entre dos mesas apiladas en una misma lista (Materias, Álbum). El marco sobresale
## 0,225 por lado, así que el hueco visible entre marcos es `TABLE_GAP` − 0,45.
## Es la única constante de separación entre mesas: para juntarlas o separarlas, se toca acá.
## Es `static var` para poder ajustarla en vivo desde el taller de desarrollo.
static var TABLE_GAP := 1.0

# Brillo propio de las caras de las fichas. De noche la iluminación baja, pero las imágenes
# tienen que seguir siendo legibles: la cara conserva una parte de su color sin depender de la luz.
static var FACE_GLOW := 0.22

static var _back: ImageTexture
static var _bezel: ImageTexture

## Material del cuerpo de la ficha. Sin `bezel` es oro liso (losetas del menú y de
## las materias, que ya llevan su propio borde); con `bezel` oscurece el hueco de la
## cara como en el tablero.
static func gold_material(bezel: Texture2D = null, size: float = 0.98) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = GOLD
	m.metallic = 1.0
	m.metallic_specular = 0.55
	m.roughness = 0.28
	m.clearcoat_enabled = true
	m.clearcoat = 0.25
	m.clearcoat_roughness = 0.18
	if bezel != null:
		m.albedo_texture = bezel
		m.uv1_scale = Vector3(1.0 / size, 1.0 / size, 1.0)
		m.uv1_offset = Vector3(0.5, 0.5, 0.0)
	return m

## Material de la cara de una ficha: barniz, brillo en el borde y filtrado anisótropo.
## Lo usan el tablero y el álbum, para que las fichas de ambos sean iguales.
static func face_material(tex: Texture2D, clearcoat: float = 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.42
	m.clearcoat_enabled = true
	m.clearcoat = clearcoat
	m.clearcoat_roughness = 0.18
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.3
	m.emission_enabled = true
	m.emission = Color.WHITE
	m.emission_texture = tex
	m.emission_energy_multiplier = FACE_GLOW
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

## Barrido de brillo sobre una cara (ficha o loseta). Se engancha como `next_pass`
## y se retira al terminar: en reposo no queda una pasada transparente por ficha.
## Si se vuelve a llamar antes de terminar, el brillo nuevo reemplaza al anterior.
static func sheen(host: Node, mat: StandardMaterial3D, secs: float = SHEEN_SECS) -> void:
	if host == null or mat == null or not host.is_inside_tree():
		return
	var fx := ShaderMaterial.new()
	fx.shader = SHEEN_SHADER
	fx.render_priority = 3   # por encima de las caras translúcidas de las fichas resueltas
	mat.next_pass = fx
	var tw := host.create_tween()
	tw.tween_method(func(v: float) -> void: fx.set_shader_parameter("progress", v), 0.0, 1.0, secs) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if mat.next_pass == fx:
			mat.next_pass = null)

## Pulso de borde sobre el cuerpo dorado, en el mismo gesto que el brillo de la cara.
## Igual que `sheen`, se retira al terminar y no deja una pasada fija por ficha.
static func rim(host: Node, mat: StandardMaterial3D, secs: float = RIM_SECS) -> void:
	if host == null or mat == null or not host.is_inside_tree():
		return
	var fx := ShaderMaterial.new()
	fx.shader = RIM_SHADER
	fx.render_priority = 3
	mat.next_pass = fx
	var tw := host.create_tween()
	tw.tween_method(func(v: float) -> void: fx.set_shader_parameter("strength", v), 0.0, 0.45, secs * 0.35) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: fx.set_shader_parameter("strength", v), 0.45, 0.0, secs * 0.65) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if mat.next_pass == fx:
			mat.next_pass = null)

static func bezel_texture() -> ImageTexture:
	if _bezel == null:
		_bezel = _make_bezel()
	return _bezel

static func back_texture() -> ImageTexture:
	if _back == null:
		_back = _make_back()
	return _back

## Dorso de la ficha: tarjeta azulada con borde fino y un emblema en el centro.
static func _make_back() -> ImageTexture:
	var n := 128
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	var top := Color("e8f0fb")
	var bot := Color("c3d6f2")
	var line := Color("9cbce4")
	var mark := Color("4a8ff5")
	var inner := Color("eef5ff")
	for y in n:
		var t: float = float(y) / float(n - 1)
		for x in n:
			var u := Vector2((float(x) + 0.5) / n * 2.0 - 1.0, (float(y) + 0.5) / n * 2.0 - 1.0)
			var col: Color = top.lerp(bot, t)
			var d: float = UiTheme.sdf(u, Vector2(0.88, 0.88), 0.22)
			col = col.lerp(line, clampf(1.0 - absf(d + 0.02) / 0.04, 0.0, 1.0) * 0.9)
			var m: float = UiTheme.sdf(u, Vector2(0.50, 0.50), 0.18)
			if m < 0.0:
				col = col.lerp(mark, 0.95)
			var mi: float = UiTheme.sdf(u, Vector2(0.28, 0.28), 0.10)
			if mi < 0.0:
				col = col.lerp(inner, 0.97)
			var mo: float = UiTheme.sdf(u, Vector2(0.13, 0.13), 0.055)
			if mo < 0.0:
				col = col.lerp(mark, 0.95)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

## Bisel dorado: oscurece el hueco donde encaja la cara (oclusión falsa).
static func _make_bezel() -> ImageTexture:
	var n := 128
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var p := Vector2((float(x) + 0.5) / n * 2.0 - 1.0, (float(y) + 0.5) / n * 2.0 - 1.0) * 0.49
			var d: float = UiTheme.sdf(p, Vector2(FACE, FACE), 0.09)
			var k: float = 1.0 - 0.42 * exp(-pow(maxf(d, 0.0) / 0.015, 2.0))
			var do: float = UiTheme.sdf(p, Vector2(0.49, 0.49), 0.16)
			k *= lerpf(1.0, 0.86, clampf(1.0 + do / 0.05, 0.0, 1.0))
			img.set_pixel(x, y, Color(k, k, k))
	return ImageTexture.create_from_image(img)

## Losa de una mesa: cuadrícula de puntos y un borde fino.
static func plate_texture(hx: float, hz: float) -> ImageTexture:
	var n := 128
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	var base := Color("e9dab8")
	var dot := Color("e2d3b0")
	var line := Color("a6c7ea")
	for y in n:
		var uy: float = (float(y) + 0.5) / n * 2.0 - 1.0
		for x in n:
			var ux: float = (float(x) + 0.5) / n * 2.0 - 1.0
			var col: Color = base
			var dx: float = absf(fposmod(ux * hx, 0.28) - 0.14)
			var dz: float = absf(fposmod(uy * hz, 0.28) - 0.14)
			col = col.lerp(dot, clampf(1.0 - sqrt(dx * dx + dz * dz) / 0.075, 0.0, 1.0))
			var d: float = UiTheme.sdf(Vector2(ux * hx, uy * hz), Vector2(hx, hz) - Vector2(0.11, 0.11), 0.16)
			col = col.lerp(line, clampf(1.0 - absf(d + 0.012) / 0.02, 0.0, 1.0) * 0.8)
			col = col.darkened(0.10 * clampf(1.0 + d / 0.06, 0.0, 1.0))
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

## Mesa completa (marco azul + losa de puntos) de `w` × `h`, centrada en el origen
## del nodo padre. Es la misma que la del tablero: así el mundo se ve de una pieza.
static func table(parent: Node3D, w: float, h: float, frame_col: Color = Color("2f86d6")) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = frame_col
	fm.roughness = 0.30
	fm.metallic = 0.25
	fm.clearcoat_enabled = true
	fm.clearcoat = 0.3
	var frame := MeshInstance3D.new()
	frame.mesh = TileMesh.slab((w + 0.45) * 0.5, (h + 0.45) * 0.5, 0.36, 0.16, 0.05, 5, 8)
	frame.material_override = fm
	frame.position.y = -0.245
	node.add_child(frame)
	var pm := StandardMaterial3D.new()
	pm.albedo_texture = plate_texture(w * 0.5, h * 0.5)
	pm.uv1_scale = Vector3(1.0 / w, 1.0 / h, 1.0)
	pm.uv1_offset = Vector3(0.5, 0.5, 0.0)
	pm.roughness = 0.85
	var plate := MeshInstance3D.new()
	plate.mesh = TileMesh.slab(w * 0.5, h * 0.5, 0.22, 0.09, 0.025, 5, 8)
	plate.material_override = pm
	plate.position.y = -0.15
	node.add_child(plate)
	return node
