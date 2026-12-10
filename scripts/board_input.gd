# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

class_name BoardInput
extends RefCounted
## Entrada táctil y de ratón del mundo: toques cortos, arrastre con inercia, pellizco para el zoom y
## rueda del ratón. Decide qué es cada gesto y se lo pide a quien corresponde: el paneo y el zoom, al
## `CamRig`; el toque sobre una ficha, a `Board` (reglas de juego); el toque sobre una loseta, a la
## estación actual. No conoce las reglas de los modos.
##
## Consulta a `Board` (su `host`) la estación, la partida activa, el registro de estaciones, la cámara
## y los controles 2D que no deben dejar pasar toques (`blockers`). Es un acoplamiento a propósito:
## `_tile_at` y `_tap` pasarán a las reglas en el paso 4 de `docs/REFACTOR_BOARD.md`.

var host: Board
var ptrs: Dictionary = {}                 # dedos apoyados: id -> posición
var press_tile: Board.Tile = null         # ficha bajo el dedo al empezar el gesto
var press_start: Vector2 = Vector2.ZERO
var last_pos: Vector2 = Vector2.ZERO
var moved: bool = false                   # el gesto ya es un arrastre (no un toque)
var pinch_d: float = 0.0                  # distancia entre los dos dedos del pellizco

func _init(h: Board) -> void:
	host = h

## Entrada de un evento: toque, arrastre, rueda y botón izquierdo del ratón.
func handle(e: InputEvent) -> void:
	if not host.rig.settled or host.rig.mix < 0.98:
		return
	if host.station == "game" and not host.game.active:
		return
	if e is InputEventScreenTouch:
		var te := e as InputEventScreenTouch
		if te.pressed:
			down(te.index, te.position)
		else:
			up(te.index)
	elif e is InputEventScreenDrag:
		var de := e as InputEventScreenDrag
		move(de.index, de.position)
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				down(-1, mb.position)
			else:
				up(-1)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			host.rig.zoom_by(1.1)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			host.rig.zoom_by(1.0 / 1.1)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION:
		var mm := e as InputEventMouseMotion
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
			move(-1, mm.position)

func down(id: int, pos: Vector2) -> void:
	if _blocked(pos):
		return  # tocar "Atrás" no debe cortar el deslizamiento de la ronda
	host.game.stop_glide()
	ptrs[id] = pos
	last_pos = pos
	if ptrs.size() == 1:
		press_tile = host.game.tile_at(pos) if host.station == "game" else null
		press_start = pos
		moved = false
		host.rig.pan_v = Vector2.ZERO
	else:
		moved = true
		press_tile = null
		pinch_d = _pinch_distance()
		host.rig.pan_v = Vector2.ZERO

func move(id: int, pos: Vector2) -> void:
	if not ptrs.has(id):
		return
	var delta: Vector2 = pos - (ptrs[id] as Vector2)
	ptrs[id] = pos
	last_pos = pos
	if ptrs.size() >= 2:
		var d: float = _pinch_distance()
		if pinch_d > 1.0:
			host.rig.zoom_by(d / pinch_d)
		pinch_d = d
		host.rig.pan(delta * 0.5)
		return
	if not moved and pos.distance_to(press_start) > 12.0:
		moved = true
	if moved:
		host.rig.pan(delta)
		var dt: float = maxf(host.get_process_delta_time(), 0.001)
		host.rig.pan_v = host.rig.pan_v.lerp(delta / dt, 0.45)

func up(id: int) -> void:
	if not ptrs.has(id):
		return
	ptrs.erase(id)
	if ptrs.size() == 2:
		pinch_d = _pinch_distance()  # al levantar el tercer dedo, la pareja que pellizca cambia
	if not ptrs.is_empty():
		return
	if not moved and press_tile != null:
		host.game.tap(press_tile)
	elif not moved and host.station != "game":
		_station_tap(last_pos)
	press_tile = null
	# La inercia sigue tras arrastrar; un toque la corta
	if not moved:
		host.rig.pan_v = Vector2.ZERO

func _blocked(pos: Vector2) -> bool:
	for c in host.blockers:
		if (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().has_point(pos):
			return true
	return false

## Toque corto en las estaciones: la loseta que hay bajo el dedo.
func _station_tap(pos: Vector2) -> void:
	var st: Station = host.stations.get(host.station)
	if st != null:
		st.tap(pos, host.cam)

func _pinch_distance() -> float:
	var k: Array = ptrs.keys()
	return (ptrs[k[0]] as Vector2).distance_to(ptrs[k[1]] as Vector2)
