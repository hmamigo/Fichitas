# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

class_name Board
extends Node3D
## Tablero 3D: escena, cámara casi cenital (zoom y paneo, sin rotación), entrada táctil/ratón
## y reglas de los dos modos ("mem" = memoria, "assoc" = asociación).

signal won
signal pair_done(pair_id: String, clean: bool)
signal sfx(sound: String)  # "flip", "tap", "ok", "err", "win"

const ST := 1.12      # separación entre fichas
const TITLE_H := 0.9  # franja de la mesa con el título de la partida (rótulo plano, no se toca)
const TITLE_PPU := 128  # píxeles por unidad del mundo al hornear la franja del título
# Ajustables en caliente desde el taller de desarrollo (`scenes/dev_taller.tscn`).
static var TILT := 0.35     # inclinación de la cámara en radianes (0,3 ≈ 17°), igual en todas las estaciones
static var FOV := 35.0
# La distancia de la cámara es única para todas las estaciones y el tablero (`CamView.VIEW_DIST`).
# `fit` es solo esa distancia en el tablero; `_pose()` la divide por el zoom.
# Las estaciones van en fila a lo largo de X: acerca de, ayuda, menú, categorías, materias, temas, modo (o álbum),
# tablero (en el origen) y victoria. Categorías -> materias -> temas -> modo avanzan siempre hacia
# la derecha (un nivel de la navegación por cada estación, ver `main._go_subjects`). Tras un tema viene
# la "hoja": el modo si se va a jugar, o la mesa de parejas del paquete (álbum) si se va a mirar. Las dos
# comparten lugar y nunca se arman a la vez (`main._go_mode` y `main._open_album_pack` vacían la otra).
# El tablero apaisado de PC puede medir ~11 de ancho (±5,5): la mesa del modo queda a −10 para no
# tocarlo durante el vuelo, y de ahí hacia la izquierda todas las estaciones van de 10 en 10.
const STATION_GAP := 10.0
const MODE_X := -1 * STATION_GAP    # modo: a la izquierda del tablero
const THEMES_X := -2 * STATION_GAP  # temas de una materia: a la izquierda del modo
const SUBJ_X := -3 * STATION_GAP    # materias de una categoría: a la izquierda de los temas
const CATS_X := -4 * STATION_GAP    # categorías: a la izquierda de las materias
const MENU_X := -5 * STATION_GAP    # menú: a la izquierda de las categorías
const ALBUM_X := MODE_X             # álbum de un paquete: en el lugar del modo (la "hoja" de la navegación)
const HELP_X := -6 * STATION_GAP    # cómo jugar: a la izquierda del menú
const ABOUT_X := -7 * STATION_GAP   # acerca de (licencia y créditos): a la izquierda de la ayuda
const WIN_X := STATION_GAP            # nivel completado: a la derecha del tablero
const MENU_LOOK_Y := -0.2             # altura del punto de mira del menú
const MENU_LOOK_DZ := -0.2            # z de partida; `center_menu` la ajusta al hueco 2D
# Vuelos largos entre estaciones: la cámara se aleja un poco a mitad de camino (0 = sin arco)
static var ARC_GAIN := 0.30        # fracción del recorrido que se suma a la distancia en el punto medio
static var ARC_MAX := 6.0
static var ARC_MIN_TRAVEL := 4.0   # por debajo (p. ej. entre niveles) no hay arco
# Balanceo de la inclinación durante el vuelo: se suma a `TILT` solo a mitad de camino y vuelve a 0 al llegar.
# La pose de reposo mantiene una sola inclinación para todas las estaciones (la comprueba `test_flow`).
static var TILT_SWING := 0.20   # radianes en el punto medio del vuelo (0 = sin balanceo)
const HY := 0.065     # mitad del grosor de la ficha
const FACE := 0.425   # semiancho de la cara con la imagen
const REST_Y := 0.06   # altura de las fichas pendientes: separadas de la losa
const MATCH_Y := -0.09  # las resueltas se hunden en la losa
const MATCH_ALPHA := 0.68  # opacidad de las fichas resueltas (un poco translúcidas)
# Iluminación de noche: luna fría que dibuja las sombras y una lámpara cálida que sigue a la mesa.
# Ajustables en el taller (dev_knobs) y con las flechas ↑ ↓ del taller de pruebas de luz.
static var MOON_ENERGY := 0.60     # luz direccional (la que proyecta sombras)
static var WARM_ENERGY := 0.35     # lámpara cálida sobre la mesa, sin sombras propias
static var WARM_BREATH := 0.03     # cuánto late la lámpara (fracción de su energía)
# La misma lámpara se desvía hacia la ficha tocada (o el centro de la pareja) y vuelve al punto de mira.
static var WARM_FOLLOW := 1.20     # desvío máximo hacia el toque, en unidades del mundo (0 = no se mueve)
static var WARM_FOLLOW_SECS := 0.18  # qué tan rápido llega al toque
static var WARM_HOLD_SECS := 0.35    # cuánto se queda sobre el toque antes de volver
static var WARM_RETURN_SECS := 0.55  # qué tan rápido vuelve al centro
static var AMBIENT_ENERGY := 0.2 # luz ambiental fría: lo justo para no perder el relieve
static var SKY_ENERGY := 0.13      # brillo del entorno (reflejos del metal)
const CLEARCOAT := 0.8             # barniz de las caras
const WARM_HEIGHT := 2.4          # altura de la lámpara sobre el punto de mira
const WARM_RANGE := 16.0
const MOBILE_SCALE_3D := 0.75   # en móvil el 3D se dibuja a esta fracción de la resolución; la interfaz (2D) sigue nítida
static var SHADOW_REACH := 20.0 #7.0      # hasta dónde llegan las sombras desde la mesa que mira la cámara: menos alcance, texeles más finos
static var PAN_PAD_Y := 0.12        # aire arriba y abajo al recorrer el tablero (fracción del alto visible)
static var GLIDE_SECS := 0.45       # lo que tarda la cámara en volver a la primera fila al pasar de ronda
static var GAME_VIEW_DIST := 11.0   # distancia de reposo del tablero: el vuelo llega a `CamView.VIEW_DIST` y después se acerca
static var INTRO_SECS := 0.65       # lo que tarda el acercamiento al entrar al tablero
const ZOOM_MIN := 0.5            # límites del zoom táctil (y del zoom de reposo del tablero)
const ZOOM_MAX := 3.0

class Tile:
	var node: Node3D
	var flip: Node3D
	var body_mat: StandardMaterial3D
	var face_mat: StandardMaterial3D
	var back_mat: StandardMaterial3D
	var halo: MeshInstance3D = null
	var pair: String = ""
	var up: bool = false
	var seen: bool = false
	var matched: bool = false
	var home: Vector3 = Vector3.ZERO

var blockers: Array = []   # controles de interfaz que no deben dejar pasar toques al tablero
var station: String = "menu"  # "menu", "cats", "subjects", "themes", "mode", "album", "help", "about", "game" o "win"
var menu_station: StationMenu
var cat_station: StationSubjects     # nivel 0 de la navegación: recorridos, categorías y "Más"
var subject_station: StationSubjects  # nivel 1: las materias de una categoría
var theme_station: StationSubjects   # los temas de una materia con temas: su propia mesa, a la derecha de las materias
var mode_station: StationMode
var album_station: StationAlbum
var help_station: StationHelp
var about_station: StationAbout
var win_station: StationWin
var stations: Dictionary = {}   # nombre de la estación -> Station, en el orden en que se crearon (ver `_add_station`)
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment          # atajos a los nodos de `look`
var ground_mesh: PlaneMesh
var light_scale: float = 1.0
var floor_cubes: FloorCubes
var input: BoardInput           # toques, arrastre y pellizco (scripts/board_input.gd)
var game: BoardGame             # las reglas: fichas, modos, rondas y contador (scripts/board_game.gd)
# Atajos al estado del juego: `Board` conserva los nombres de siempre y el valor vive en `game`.
var tiles: Array:
	get: return game.tiles
	set(v): game.tiles = v
var mode: String:
	get: return game.mode
	set(v): game.mode = v
var active: bool:
	get: return game.active
	set(v): game.active = v
var fit: float:                # distancia del tablero: se recalcula en `BoardGame.layout`
	get: return game.fit
	set(v): game.fit = v
var cols: int:
	get: return game.cols
	set(v): game.cols = v
var rows: int:
	get: return game.rows
	set(v): game.rows = v
var sel: Tile:
	get: return game.sel
	set(v): game.sel = v
var lock: bool:
	get: return game.lock
	set(v): game.lock = v
var gen: int:
	get: return game.gen
	set(v): game.gen = v
var game_title: Dictionary:
	get: return game.game_title
	set(v): game.game_title = v
var progress_total: int:
	get: return game.progress_total
	set(v): game.progress_total = v
var progress_matched: int:
	get: return game.progress_matched
	set(v): game.progress_matched = v
var _rounds: Array:
	get: return game._rounds
	set(v): game._rounds = v
var _round: int:
	get: return game._round
	set(v): game._round = v
var rig: CamRig                # la cámara: pose, vuelos, paneo y zoom (scripts/cam_rig.gd)
# Atajos al estado de la cámara: `Board` conserva los nombres de siempre y el valor vive en `rig`.
var cam_x: float:
	get: return rig.cam_x
	set(v): rig.cam_x = v
var cam_z: float:
	get: return rig.cam_z
	set(v): rig.cam_z = v
var zoom: float:
	get: return rig.zoom
	set(v): rig.zoom = v
var _t: float:                 # mezcla del vuelo (0 = origen, 1 = estación)
	get: return rig.mix
	set(v): rig.mix = v
var _settled: bool:            # la cámara ya llegó: se puede tocar
	get: return rig.settled
	set(v): rig.settled = v
var _pan_v: Vector2:           # inercia del arrastre, en píxeles por segundo
	get: return rig.pan_v
	set(v): rig.pan_v = v
var _fly: Tween:               # vuelo entre estaciones en curso
	get: return rig.fly
	set(v): rig.fly = v
var look: WorldLook            # entorno, luces y suelo (scripts/world_look.gd)
var fx: TileFx                 # efectos de ficha (scripts/tile_fx.gd)
var warm: OmniLight3D          # lámpara cálida: acompaña al punto de mira, sin sombras
var _warm_focus: Vector3 = Vector3.ZERO   # ficha/pareja marcada por el último toque
var _warm_hold: float = 0.0               # segundos que falta para soltar el foco
var _warm_offset: Vector3 = Vector3.ZERO  # desvío actual respecto al punto de mira

func _init() -> void:
	rig = CamRig.new(self)
	game = BoardGame.new(self)
	input = BoardInput.new(self)

func _ready() -> void:
	look = WorldLook.new()
	add_child(look)
	sun = look.sun
	env = look.env
	warm = look.warm
	ground_mesh = look.ground_mesh
	floor_cubes = look.floor_cubes
	fx = TileFx.new()
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.1
	cam.far = 200.0
	add_child(cam)
	cam.current = true
	# Mesas del mundo (vacías hasta que main las vista). Todas pasan por `_add_station`: el orden
	# de aquí es el del registro y fija el de los huecos del suelo.
	menu_station = _add_station("menu", StationMenu.new(), MENU_X) as StationMenu
	cat_station = _add_station("cats", StationSubjects.new(), CATS_X) as StationSubjects
	subject_station = _add_station("subjects", StationSubjects.new(), SUBJ_X) as StationSubjects
	theme_station = _add_station("themes", StationSubjects.new(), THEMES_X) as StationSubjects
	mode_station = _add_station("mode", StationMode.new(), MODE_X) as StationMode
	album_station = _add_station("album", StationAlbum.new(), ALBUM_X) as StationAlbum
	help_station = _add_station("help", StationHelp.new(), HELP_X) as StationHelp
	about_station = _add_station("about", StationAbout.new(), ABOUT_X) as StationAbout
	win_station = _add_station("win", StationWin.new(), WIN_X) as StationWin
	get_viewport().size_changed.connect(game.layout)

## Registra una estación: la coloca en su X, la cuelga del tablero y conecta su sonido (los toques
## en las estaciones también suenan y vibran como los del tablero). Es el único lugar donde hace
## falta nombrar una estación nueva; el resto del tablero recorre el registro.
func _add_station(name: String, st: Station, x: float) -> Station:
	st.position = Vector3(x, 0.0, 0.0)
	add_child(st)
	st.sfx.connect(_relay_sfx)
	stations[name] = st
	return st

## Repite el sonido de una estación por la señal del tablero, que ya escucha `main`.
func _relay_sfx(name: String) -> void:
	sfx.emit(name)

# ---------- API ----------

## Construye las losetas de una estación y reajusta los huecos del suelo.
func build_menu(level: int) -> void:
	menu_station.build(level)
	_refresh_floor()

## Nivel 0 de la navegación: los recorridos, las tres categorías y "Más".
func build_cats(cards: Array) -> void:
	cat_station.build(cards)
	_refresh_floor()

## Nivel 1: las materias (y paquetes sueltos) de la categoría abierta.
func build_subjects(cards: Array) -> void:
	subject_station.build(cards)
	_refresh_floor()

## Los temas de la materia abierta (la mesa que queda a la derecha de las materias).
func build_themes(cards: Array) -> void:
	theme_station.build(cards)
	_refresh_floor()


## Paso previo a la partida: las dos formas de jugar. `title` es el rótulo plano de la mesa.
func build_mode(mode_now: String, title: Dictionary = {}) -> void:
	mode_station.build(mode_now, title)
	_refresh_floor()

func build_album(data: Array, with_category: bool = true) -> void:
	album_station.build(data, with_category)
	_refresh_floor()

## Ayuda "¿Cómo se juega?": rótulos planos y fichas de ejemplo animadas (`pairs`: dos parejas).
func build_help(pairs: Array = []) -> void:
	help_station.build(pairs)
	_refresh_floor()

## "Acerca de": copyright, licencia y créditos, en rótulos planos.
func build_about() -> void:
	about_station.build()
	_refresh_floor()

## Nivel completado: construye las losetas de la estación de victoria.
func build_win(data: Dictionary) -> void:
	win_station.build(data)
	_refresh_floor()

# ---------- Construcción de la escena ----------

## Resolución del 3D según la plataforma (ver `WorldLook.apply_render_scale`).
func apply_render_scale(mobile: bool) -> void:
	look.apply_render_scale(mobile)

## Reposiciona los planos del suelo cuando cambia `FloorCubes.SINK` (taller de desarrollo).
func sync_ground_planes() -> void:
	look.sync_ground_planes()

func apply_lighting() -> void:
	if look != null:
		look.apply_lighting(light_scale)

# ---------- Cámara y estaciones ----------

## Coloca la cámara (`CamRig`) y deja que el mundo la siga.
func _update_cam() -> void:
	var v: Dictionary = rig.update()
	_update_world(float(v["dist"]), v["target"])

## Niebla, alcance de las sombras, lámpara cálida y onda del suelo siguen a la cámara.
## `d` es la distancia de la cámara y `target` el punto de mira.
func _update_world(d: float, target: Vector3) -> void:
	# La niebla empieza detrás de la mesa: no la tiñe, pero difumina el fondo lejano
	env.fog_depth_begin = d + 4.0
	env.fog_depth_end = d + 22.0
	# El alcance de las sombras sigue a la cámara: con un límite fijo desaparecían al alejarse
	# (niveles grandes, menú, materias), justo cuando más se ve el suelo bajo las mesas.
	sun.directional_shadow_max_distance = d + SHADOW_REACH
	# La lámpara cálida viaja con la mesa mirada (también durante el vuelo entre estaciones)
	# y se desvía hacia la última ficha o pareja tocada, para volver después al centro.
	if warm != null:
		var dt: float = get_process_delta_time()
		var following: bool = station == "game" and active and _warm_hold > 0.0
		var goal: Vector3 = Vector3.ZERO
		if following:
			var toward := Vector3(_warm_focus.x - target.x, 0.0, _warm_focus.z - target.z)
			if toward.length() > WARM_FOLLOW:
				toward = toward.normalized() * WARM_FOLLOW
			goal = toward
			_warm_hold = maxf(0.0, _warm_hold - dt)
		# Interpolación exponencial: mismo costo en la ida y en la vuelta, sin tween ni nodos nuevos.
		var tau: float = WARM_FOLLOW_SECS if following else WARM_RETURN_SECS
		_warm_offset = _warm_offset.lerp(goal, 1.0 - exp(-dt / maxf(tau, 0.001)))
		warm.position = target + Vector3(0.0, WARM_HEIGHT, 0.0) + _warm_offset
		# Respiración muy leve: la lámpara late despacio, no parpadea.
		warm.light_energy = WARM_ENERGY * light_scale * (1.0 + WARM_BREATH * sin(Time.get_ticks_msec() * 0.0007))
	# La onda de luz interna del suelo sale de la mesa mirada (también durante los vuelos).
	if floor_cubes != null:
		floor_cubes.set_pulse_center(target)

# Delegados a `CamRig`: los nombres de siempre, para `main`, las estaciones y las pruebas.
func _pose() -> Dictionary:
	return rig.pose()

func _pose_now() -> Dictionary:
	return rig.pose_now()

func _pan_bounds(dist: float) -> Vector2:
	return rig.pan_bounds(dist)

func _game_bounds(dist: float) -> Vector2:
	return rig.game_bounds(dist)

## Lleva la cámara de una estación a otra (ver `CamRig.fly_to`).
func fly_to_station(name: String, secs: float, start_at: float = 0.0) -> void:
	rig.fly_to(name, secs, start_at)

## Olvida el desplazamiento guardado de una lista (ver `CamRig.forget_view`).
func forget_view(name: String) -> void:
	rig.forget_view(name)

## Centra la mesa del menú en la franja libre entre la cabecera y los ajustes 2D.
func center_menu(band_center: float) -> void:
	rig.center_menu(band_center)

func _game_rest_zoom() -> float:
	return rig.game_rest_zoom()

func _zoom_to_rest() -> void:
	rig.zoom_to_rest()

func _stop_intro() -> void:
	rig.stop_intro()

func _pan(delta: Vector2) -> void:
	rig.pan(delta)

func _zoom_by(f: float) -> void:
	rig.zoom_by(f)

func _process(delta: float) -> void:
	rig.drift(delta)
	_update_cam()

## Marca la ficha (o el centro de la pareja) tocada para que la lámpara se desvíe hacia ella.
## Solo en el tablero: en las estaciones la luz sigue al punto de mira como siempre.
func _focus_warm(at: Vector3) -> void:
	if station != "game" or not active:
		return
	_warm_focus = at
	_warm_hold = WARM_HOLD_SECS

## Vuelve al centro enseguida al salir del tablero o al pasar de ronda, para no arrastrar
## la luz hacia una ficha que ya no se ve.
func _clear_warm() -> void:
	_warm_focus = Vector3.ZERO
	_warm_hold = 0.0
	_warm_offset = Vector3.ZERO

## Mantiene ambas mesas visibles durante el vuelo para que el cambio de estación
## se lea como un recorrido continuo, y oculta la inactiva al llegar.
func _apply_station_visibility(keep_stations_visible: bool = false) -> void:
	for n in stations:
		(stations[n] as Station).visible = keep_stations_visible or station == n
	# El tablero resuelto se esconde al llegar a otra estación (en pantallas anchas asomaría)
	var in_game: bool = keep_stations_visible or station == "game"
	if game.board != null:
		game.board.visible = in_game
	for t in tiles:
		t.node.visible = in_game
	_refresh_floor()

## Huecos del suelo: una mesa por estación (menú, materias y tablero).
## Hasta dónde debe llegar el suelo: las listas largas (materias y álbum) crecen con cada paquete
## y la cámara ve más a lo largo en un móvil vertical, así que se mide con el viewport real.
func _fit_floor_depth() -> void:
	var need: float = 0.0
	for st in stations.values():   # las que no se recorren (menú, modo) casi no suman: su pan_bounds es cero
		var d: float = st.fit_distance()
		var b: Vector2 = st.pan_bounds(d)
		var view: Vector2 = CamView.visible_size(get_viewport(), d)
		need = maxf(need, b.y + view.y * 0.9 + 4.0)   # el 0,9 cubre lo que añade la perspectiva en el borde lejano
	floor_cubes.set_depth(ceili(need))

## Reajusta los huecos y la profundidad del suelo (taller de desarrollo).
func refresh_floor() -> void:
	_refresh_floor()

func _refresh_floor() -> void:
	if floor_cubes == null:
		return
	_fit_floor_depth()
	var clears: Array = []
	if cols > 0 and rows > 0:
		var w: float = float(cols) * ST + 0.5
		var h: float = float(rows) * ST + 0.5
		var ex: float = _title_extra()
		clears.append(Rect2(-w * 0.5 - 0.22, -h * 0.5 - ex - 0.22, w + 0.44, h + ex + 0.44))
	for st in stations.values():
		if (st as Station).visible:
			clears.append_array((st as Station).clear_rects())
	floor_cubes.set_clears(clears)

# ---------- Entrada (táctil y ratón) ----------

func _ground_point(pos: Vector2) -> Vector3:
	var o: Vector3 = cam.project_ray_origin(pos)
	var d: Vector3 = cam.project_ray_normal(pos)
	if absf(d.y) < 0.0001:
		return Vector3(INF, 0.0, INF)
	return o + d * (-o.y / d.y)

func _apply_light() -> void:
	apply_lighting()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and (e as InputEventKey).pressed and OS.is_debug_build():
		var k: Key = (e as InputEventKey).keycode
		if k == KEY_UP or k == KEY_DOWN:
			light_scale = clampf(light_scale + (0.1 if k == KEY_UP else -0.1), 0.2, 2.0)
			_apply_light()
		return
	input.handle(e)

# ---------- Juego (delegados a `BoardGame`) ----------

## Empieza una partida con las parejas dadas (ver `BoardGame.start`).
func start(pairs: Array, pop_delay: float = 0.0) -> void:
	game.start(pairs, pop_delay)

## Corta la partida y limpia el tablero (ver `BoardGame.stop`).
func stop() -> void:
	game.stop()

## Título de la partida (materia, nivel y modo): va en una franja de la mesa del tablero.
## Hay que fijarlo antes de `start`, para que la primera distribución ya cuente con la franja.
func set_title(d: Dictionary) -> void:
	game.set_title(d)

## Parejas ya emparejadas: la franja del título muestra el avance de la partida.
func set_progress(matched: int) -> void:
	game.set_progress(matched)

## Parejas resueltas en el nivel: las de las rondas ya terminadas más las de la ronda en curso.
func matched_pairs() -> int:
	return game.matched_pairs()

func _tap(t: Tile) -> void:
	game.tap(t)

func _tile_at(pos: Vector2) -> Tile:
	return game.tile_at(pos)

func _next_round() -> void:
	game.next_round()

func _resolve_ok(a: Tile, b: Tile) -> void:
	game.resolve_ok(a, b)

func _unsel(t: Tile) -> void:
	game.unsel(t)

func _title_now() -> Dictionary:
	return game.title_now()

func _title_extra() -> float:
	return game.title_extra()

func _stop_glide() -> void:
	game.stop_glide()

# ---------- Animaciones ----------
