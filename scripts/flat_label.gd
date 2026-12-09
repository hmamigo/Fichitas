# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

class_name FlatLabel
extends Node3D
## Rótulo del mundo: texto, icono y barra pintados directamente sobre la mesa, sin filo
## dorado, sin grosor y sin sombra. Es la otra mitad del lenguaje visual de las losetas:
## lo que se toca es una loseta dorada con relieve (`Plaque`); lo que solo informa va plano.

const Y := -0.092          # apenas por encima de la losa de la mesa (cuya cara está en −0,105)
const GLOW_Y := -0.099     # bajo el texto y sobre la cara de la mesa: un charco de luz, no una luz real

## Charco de luz cálida bajo los rótulos. Los rótulos son `unshaded`: una lámpara de verdad
## no los ilumina, así que se simula con un quad aditivo pegado a la mesa (una llamada de dibujo
## extra por rótulo, sin sombras). 0 lo apaga. Ajustable en el taller (grupo Luz).
static var GLOW := 0.16
static var _live: Array = []

var size := Vector2.ONE
var _mat: StandardMaterial3D
var _glow_mat: StandardMaterial3D
var _vp: SubViewport

## Crea un rótulo con el contenido de `Cards.label(data, ...)` ya horneado. `data` lleva
## {name, sub, icon, color, ink, frac?} con los colores como `Color`.
static func make(parent: Node3D, s: Vector2, data: Dictionary, delay: float = 0.0, ppu: int = 128) -> FlatLabel:
	var lb := FlatLabel.new()
	lb.setup(s)
	parent.add_child(lb)
	var w: int = int(s.x * float(ppu))
	var h: int = int(s.y * float(ppu))
	lb.bake(Cards.label(data, w, h), w, h)
	lb.pop_in(delay)
	return lb

func setup(s: Vector2) -> void:
	size = s
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var mi := MeshInstance3D.new()
	mi.mesh = TileMesh.face_rect(size.x * 0.5, size.y * 0.5, Y, true, 0.02, 3)
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_glow_mat.albedo_texture = UiTheme.radial_glow(128, Color("ffd6a0"))
	_glow_mat.albedo_color = Color(1, 1, 1, 0.0)
	_glow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var glow := MeshInstance3D.new()
	glow.mesh = TileMesh.face_rect(size.x * 0.5 + 0.3, size.y * 0.5 + 0.2, GLOW_Y, true, 0.4, 8)
	glow.material_override = _glow_mat
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	for i in range(_live.size() - 1, -1, -1):
		if (_live[i] as WeakRef).get_ref() == null:
			_live.remove_at(i)
	_live.append(weakref(self))

## Cambia el charco de luz de todos los rótulos vivos (perilla del taller).
static func set_glow(v: float) -> void:
	GLOW = v
	for wr in _live:
		var lb: FlatLabel = (wr as WeakRef).get_ref() as FlatLabel
		if lb != null and lb._glow_mat != null:
			lb._glow_mat.albedo_color.a = GLOW

## Hornea `content` (con fondo transparente) como rótulo. En headless queda vacío.
func bake(content: Control, w: int, h: int) -> void:
	if _vp != null:
		_vp.queue_free()
		_vp = null
	if not FaceTex.available():
		return
	_vp = FaceTex.render(self, content, w, h, true)
	_mat.albedo_texture = _vp.get_texture()

## Cambia el contenido sin parpadear: el rótulo sigue mostrando la textura vieja
## hasta que la nueva ya se pintó una vez (contador de parejas, por ejemplo).
func update(content: Control, w: int, h: int) -> void:
	if not FaceTex.available():
		return
	var old: SubViewport = _vp
	var fresh: SubViewport = FaceTex.render(self, content, w, h, true)
	if fresh == null:
		return
	_vp = fresh
	await RenderingServer.frame_post_draw
	if not is_instance_valid(self) or _vp != fresh:
		return
	_mat.albedo_texture = fresh.get_texture()
	if old != null and is_instance_valid(old):
		old.queue_free()
	FaceTex.settle([fresh])

func views() -> Array:
	return [_vp] if _vp != null else []

## Entrada: aparece con un fundido (no rebota: no es un botón).
func pop_in(delay: float) -> void:
	_mat.albedo_color = Color(1, 1, 1, 0)
	_glow_mat.albedo_color = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(_mat, "albedo_color:a", 1.0, 0.35)
	tw.parallel().tween_property(_glow_mat, "albedo_color:a", GLOW, 0.35)
