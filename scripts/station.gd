# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

class_name Station
extends Node3D
## Base de las mesas del mundo (menú, listas, modo, álbum, ayuda, acerca de y victoria).
## `Board` las trata a todas igual a través de este contrato: las guarda en su registro
## (`Board.stations`, por nombre) y de ahí saca la pose de la cámara, los límites de paneo,
## la visibilidad, los huecos del suelo y el toque, sin una rama por estación.
##
## Para agregar una estación: heredar de esta clase, sobrescribir solo lo que cambie
## (lo demás ya tiene un valor neutro) y registrarla en `Board._ready()` con `_add_station()`.

## Sonido de un toque ("tap"): `Board` lo repite por su propia señal y `main` lo reproduce.
@warning_ignore("unused_signal")
signal sfx(name: String)

## Distancia de la cámara a la mesa: una sola para todas las estaciones (`CamView.VIEW_DIST`).
func fit_distance() -> float:
	return CamView.VIEW_DIST

## Semiejes (X, Z) que se puede desplazar la cámara sin perder la mesa. Cero si no se recorre.
func pan_bounds(_dist: float) -> Vector2:
	return Vector2.ZERO

## Desplazamiento Z inicial al llegar por primera vez (las mesas largas empiezan por arriba).
func initial_z(_dist: float) -> float:
	return 0.0

## Zona libre del suelo bajo la mesa, en coordenadas del mundo (tamaño cero = ninguna).
func clear_rect() -> Rect2:
	return Rect2()

## Zonas libres del suelo; una mesa con varias partes (las materias) las devuelve todas.
func clear_rects() -> Array:
	var r: Rect2 = clear_rect()
	return [r] if r.size.x > 0.0 else []

## Toque corto sobre la mesa: la loseta que hay bajo el dedo.
func tap(_pos: Vector2, _cam: Camera3D) -> void:
	pass

## Pausa entre el toque y su acción. Deja ver el hundido de la loseta: la acción rehace
## la estación destino en el mismo cuadro y ese tirón (cientos de ms en el móvil) consumía
## la animación entera. En el taller no se notaba porque los botones no ejecutan la acción.
const TAP_DELAY := 0.10
var _tapping := false

## Gesto de una loseta: la hunde, suena y recién ejecuta `action` cuando el hundido ya se vio.
## Un segundo toque mientras tanto se ignora (el gesto está en curso) y, si mientras se
## espera el jugador ya se fue de esta mesa (Atrás), la acción no se ejecuta.
func tap_plaque(p: Plaque, action: Callable) -> void:
	if _tapping or p == null:
		return
	_tapping = true
	p.press()
	sfx.emit("tap")
	await get_tree().create_timer(TAP_DELAY).timeout
	_tapping = false
	var board: Board = get_parent() as Board
	if is_inside_tree() and board != null and board.stations.get(board.station) == self:
		action.call()

## ¿Recuerda el desplazamiento y el zoom al cambiar de estación (`Board._view_mem`)?
func remembers_view() -> bool:
	return false
