class_name Station
extends Node3D
## Base de las mesas del mundo (menú, listas, modo, álbum, ayuda y victoria).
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

## ¿Recuerda el desplazamiento y el zoom al cambiar de estación (`Board._view_mem`)?
func remembers_view() -> bool:
	return false
