# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

class_name CamRig
extends RefCounted
## La cámara del mundo: pose (a dónde mira, distancia, inclinación), vuelos entre estaciones, paneo con
## inercia, zoom, límites de cada mesa y memoria de la vista de las listas. Calcula y mueve la cámara;
## no sabe de reglas de juego.
##
## Consulta a `Board` (su `host`) el estado que no es suyo: la estación actual y el registro de
## estaciones, las fichas, las filas y columnas, el encuadre del tablero y los punteros táctiles. Es un
## acoplamiento a propósito: se resolverá cuando las reglas y la entrada salgan de `Board` (pasos 3 y 4).
## `Board` mantiene los nombres de siempre (`cam_x`, `cam_z`, `zoom`, `fly_to_station`...) como delegados.

var host: Board
var cam_x: float = 0.0
var cam_z: float = 0.0
var zoom: float = 1.0
var mix: float = 1.0            # mezcla del vuelo (0 = origen, 1 = estación)
var from_pose: Dictionary = {}  # pose de la cámara al empezar un vuelo
var arc: float = 0.0            # alejamiento extra de la cámara a mitad del vuelo actual
var settled: bool = true        # la cámara ya llegó: se puede tocar
var pan_v: Vector2 = Vector2.ZERO  # inercia del arrastre, en píxeles por segundo
var view_mem: Dictionary = {}   # "subjects"/"themes"/"album"/"help" -> {x, z, zoom}: dónde quedó cada lista
var menu_look_z: float = Board.MENU_LOOK_DZ  # lo ajusta `center_menu` según la franja 2D
var fly: Tween                  # vuelo entre estaciones
var intro: Tween                # acercamiento al entrar al tablero desde otra estación

func _init(h: Board) -> void:
	host = h

## Coloca la cámara según la pose y el vuelo en curso. Devuelve {dist, target}: lo que el resto del
## mundo (niebla, sombras, lámpara, onda del suelo) necesita para seguirla.
func update() -> Dictionary:
	var to: Dictionary = pose()
	var b: Vector2 = pan_bounds(float(to["dist"]))
	cam_x = clampf(cam_x, -b.x, b.x)
	cam_z = clampf(cam_z, -b.y, b.y)
	to = pose()  # con el paneo ya corregido
	var p: Dictionary = to if mix >= 1.0 else blend(from_pose, to, mix)
	var d: float = float(p["dist"])
	var tilt: float = float(p["tilt"])
	if mix < 1.0:
		# Durante el vuelo la cámara se aleja y se inclina un poco más; al llegar todo vuelve al reposo.
		d += arc * sin(PI * mix)
		tilt += Board.TILT_SWING * sin(PI * mix)
	var target: Vector3 = p["target"]
	var yaw: float = float(p["yaw"])
	var off := Vector3(0.0, d * cos(tilt), d * sin(tilt)).rotated(Vector3.UP, yaw)
	host.cam.position = target + off
	host.cam.look_at(target, Vector3.UP)
	return {"dist": d, "target": target}

## Inercia del arrastre (estaciones y tablero): sigue un poco después de soltar.
func drift(delta: float) -> void:
	if pan_v.length() < 2.0 or not host.input.ptrs.is_empty():
		return
	pan(pan_v * delta)
	pan_v *= exp(-7.0 * delta)
	if pan_v.length() < 2.0:
		pan_v = Vector2.ZERO

## z del punto de mira que deja el marco del menú centrado en `band_center`.
## Se resuelve por bisección porque la tapa del marco es un rectángulo en perspectiva.
func _menu_look_for_band(band_center: float) -> float:
	var corners: Array = host.menu_station.frame_corners()
	if corners.is_empty():
		return Board.MENU_LOOK_DZ
	var want: float = clampf(band_center, 0.05, 0.95)
	var lo: float = -8.0
	var hi: float = 2.0
	for i in 32:
		var mid: float = (lo + hi) * 0.5
		if _menu_frame_frac(corners, mid) > want:
			lo = mid   # el marco está bajo: subir la mesa (z mayor)
		else:
			hi = mid
	return (lo + hi) * 0.5

## Fracción vertical (0 arriba, 1 abajo) del centro del marco del menú para un z de mira.
func _menu_frame_frac(corners: Array, look_z: float) -> float:
	var target := Vector3(Board.MENU_X, Board.MENU_LOOK_Y, look_z)
	var tan_half: float = tan(deg_to_rad(Board.FOV * 0.5))
	var top: float = INF
	var bottom: float = -INF
	for p in corners:
		var v: Vector3 = (p as Vector3) - target
		var y_cam: float = v.y * sin(Board.TILT) - v.z * cos(Board.TILT)
		var depth: float = CamView.VIEW_DIST - v.y * cos(Board.TILT) - v.z * sin(Board.TILT)
		var f: float = 0.5 - 0.5 * (y_cam / depth) / tan_half
		top = minf(top, f)
		bottom = maxf(bottom, f)
	return (top + bottom) * 0.5

## Pose de la estación activa: a dónde mira la cámara, a qué distancia y con cuánto balanceo.
func pose() -> Dictionary:
	if host.station == "menu":
		return {"target": Vector3(Board.MENU_X, Board.MENU_LOOK_Y, menu_look_z), "dist": CamView.VIEW_DIST, "tilt": Board.TILT, "yaw": 0.0}
	var st: Station = host.stations.get(host.station)
	if st != null:
		var p: Vector3 = st.position
		return {
			"target": Vector3(p.x + cam_x, p.y, p.z + cam_z),
			"dist": st.fit_distance() / zoom,
			"tilt": Board.TILT,
			"yaw": 0.0,
		}
	# La mesa del tablero crece hacia arriba con el título: la cámara mira un poco más allá del centro
	return {"target": Vector3(cam_x, 0.0, cam_z - host.game.title_extra() * 0.5), "dist": host.game.fit / zoom, "tilt": Board.TILT, "yaw": 0.0}

## Pose que se está viendo ahora mismo (a mitad de un vuelo, la mezcla).
func pose_now() -> Dictionary:
	if from_pose.is_empty() or mix >= 1.0:
		return pose()
	return blend(from_pose, pose(), mix)

static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	return {
		"target": (a["target"] as Vector3).lerp(b["target"] as Vector3, t),
		"dist": lerpf(float(a["dist"]), float(b["dist"]), t),
		"tilt": lerpf(float(a["tilt"]), float(b["tilt"]), t),
		"yaw": lerpf(float(a["yaw"]), float(b["yaw"]), t),
	}

## Límites del paneo (semiejes en X y Z) de la estación activa.
func pan_bounds(dist: float) -> Vector2:
	var st: Station = host.stations.get(host.station)
	if st != null:
		return st.pan_bounds(dist)   # las que no se recorren (menú, modo) devuelven cero
	return game_bounds(dist)

## Cuánto se puede desplazar la cámara en el tablero sin perder de vista la mesa: como en las listas,
## solo en vertical mientras el ancho quepa (en horizontal solo si se acerca con el zoom).
func game_bounds(dist: float) -> Vector2:
	if host.game.cols <= 0 or host.game.rows <= 0:
		return Vector2.ZERO
	var view: Vector2 = CamView.visible_size(host.get_viewport(), dist)
	var w: float = float(host.game.cols) * Board.ST + 0.5
	var h: float = float(host.game.rows) * Board.ST + 0.5 + host.game.title_extra()
	return Vector2(maxf((w - view.x) * 0.5, 0.0), maxf((h - view.y) * 0.5 + view.y * Board.PAN_PAD_Y, 0.0))

## Olvida el desplazamiento guardado de una lista: la próxima vez empieza por arriba
## (al abrir otra materia con temas, la lista de temas no hereda el de la anterior).
func forget_view(name: String) -> void:
	view_mem.erase(name)

## Lleva la cámara de una estación a otra. `start_at` salta el principio del vuelo
## (entre niveles basta un acercamiento corto).
func fly_to(name: String, secs: float, start_at: float = 0.0) -> void:
	host.game.stop_glide()  # si venimos de cambiar de ronda, su deslizamiento no debe pelear con el vuelo
	stop_intro()
	host._clear_warm()  # durante el vuelo la lámpara acompaña al punto de mira, no a una ficha que se va
	if fly != null:
		fly.kill()
	_remember_view()
	from_pose = pose_now()
	host.station = name
	host._apply_station_visibility(true)
	cam_x = 0.0
	cam_z = 0.0
	zoom = 1.0
	pan_v = Vector2.ZERO
	# Las listas largas vuelven donde el jugador las dejó (el desplazamiento se
	# recorta solo con los límites de la mesa en `_update_cam`).
	var mem: Dictionary = view_mem.get(name, {})
	if not mem.is_empty():
		cam_x = float(mem["x"])
		cam_z = float(mem["z"])
		zoom = float(mem["zoom"])
	else:
		# Primera visita: las mesas largas (materias, temas, álbum, ayuda, victoria) empiezan por arriba;
		# las demás devuelven 0. El tablero no es una estación del registro.
		var target: Station = host.stations.get(name)
		if target != null:
			cam_z = target.initial_z(target.fit_distance())
	arc = 0.0
	if secs > 0.0 and start_at <= 0.0:
		var travel: float = ((from_pose["target"] as Vector3) - (pose()["target"] as Vector3)).length()
		if travel > Board.ARC_MIN_TRAVEL:
			arc = minf(travel * Board.ARC_GAIN, Board.ARC_MAX)
	if secs <= 0.0:
		mix = 1.0
		arrive()
		return
	mix = clampf(start_at, 0.0, 0.95)
	settled = false
	fly = host.create_tween()
	fly.tween_property(self, "mix", 1.0, secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	fly.finished.connect(arrive)

## Guarda el desplazamiento de las listas largas antes de cambiar de estación.
func _remember_view() -> void:
	var st: Station = host.stations.get(host.station)
	if st == null or not st.remembers_view():
		return
	view_mem[host.station] = {"x": cam_x, "z": cam_z, "zoom": zoom}

## Fin del vuelo: la mesa de destino queda sola y el tablero se limpia recién ahora,
## así el mundo no se vacía antes de que la cámara se vaya.
func arrive() -> void:
	settled = true
	host._apply_station_visibility()
	if host.station != "game" and not host.game.tiles.is_empty():
		host.stop()
	elif host.station == "game" and host.game.active and zoom < game_rest_zoom() - 0.01:
		# El vuelo llega a la distancia de las estaciones; recién acá la cámara se acerca al tablero.
		zoom_to_rest()

## Zoom del tablero en reposo: `VIEW_DIST` dividido por la distancia de juego (dentro del rango táctil).
func game_rest_zoom() -> float:
	return clampf(CamView.VIEW_DIST / maxf(Board.GAME_VIEW_DIST, 0.1), Board.ZOOM_MIN, Board.ZOOM_MAX)

## Efecto de entrada al tablero: acerca la cámara hasta el encuadre de juego mientras arranca
## por la primera fila. Mientras corre, la pantalla no responde (el gesto cortaría la animación).
func zoom_to_rest() -> void:
	stop_intro()
	var rest: float = game_rest_zoom()
	var top: float = -game_bounds(host.game.fit / rest).y
	settled = false
	intro = host.create_tween().set_parallel(true)
	intro.tween_property(self, "zoom", rest, Board.INTRO_SECS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(self, "cam_x", 0.0, Board.INTRO_SECS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(self, "cam_z", top, Board.INTRO_SECS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.finished.connect(func() -> void: settled = true)

## Corta el acercamiento de entrada (al salir del tablero) y devuelve el control de la pantalla.
func stop_intro() -> void:
	if intro != null and intro.is_valid():
		intro.kill()
		settled = true
	intro = null

func pan(delta: Vector2) -> void:
	var h: float = maxf(host.get_viewport().get_visible_rect().size.y, 1.0)
	var upp: float = 2.0 * float(pose()["dist"]) * tan(deg_to_rad(Board.FOV * 0.5)) / h
	cam_x -= delta.x * upp
	cam_z -= delta.y * upp

func zoom_by(f: float) -> void:
	zoom = clampf(zoom * f, Board.ZOOM_MIN, Board.ZOOM_MAX)

## Centra la mesa del menú en la franja libre entre la cabecera y los ajustes 2D.
## `band_center` es la fracción vertical desde arriba (0 = borde superior, 1 = inferior).
func center_menu(band_center: float) -> void:
	menu_look_z = _menu_look_for_band(band_center)
