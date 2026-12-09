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

var mode: String = "mem"
var active: bool = false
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
var game_title: Dictionary = {}   # {name, sub, icon, color}: rótulo sobre la mesa del tablero ({} = sin franja)
var progress_matched: int = 0     # parejas ya emparejadas en la partida actual
var progress_total: int = 0       # parejas del nivel (0 = sin contador)
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment          # atajos a los nodos de `look`
var ground_mesh: PlaneMesh
var light_scale: float = 1.0
var board: Node3D
var tiles: Array = []
var cols: int = 0
var rows: int = 0
var fit: float = 10.0   # distancia del tablero: se recalcula en `_layout` con las filas del nivel
var floor_cubes: FloorCubes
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
var _title_label: FlatLabel    # franja del título, para actualizar el contador sin rehornear la mesa
var lock: bool = false
var gen: int = 0
var revealed: Array = []
var err: Dictionary = {}
var sel: Tile = null
var _rounds: Array = []       # parejas de cada ronda del nivel (Levels.round_sizes)
var _round: int = 0            # ronda en curso
var _done_pairs: int = 0       # parejas de las rondas ya terminadas
var _glide: Tween              # deslizamiento de la cámara hacia la ronda nueva
var ptrs: Dictionary = {}
var press_tile: Tile = null
var press_start: Vector2 = Vector2.ZERO
var last_pos: Vector2 = Vector2.ZERO
var moved: bool = false
var pinch_d: float = 0.0
var back_tex: ImageTexture
var bezel_tex: ImageTexture
var gold: StandardMaterial3D
var tile_body: ArrayMesh
var face_up: ArrayMesh
var face_down: ArrayMesh
var warm: OmniLight3D          # lámpara cálida: acompaña al punto de mira, sin sombras
var _warm_focus: Vector3 = Vector3.ZERO   # ficha/pareja marcada por el último toque
var _warm_hold: float = 0.0               # segundos que falta para soltar el foco
var _warm_offset: Vector3 = Vector3.ZERO  # desvío actual respecto al punto de mira

func _init() -> void:
	rig = CamRig.new(self)

func _ready() -> void:
	look = WorldLook.new()
	add_child(look)
	sun = look.sun
	env = look.env
	warm = look.warm
	ground_mesh = look.ground_mesh
	floor_cubes = look.floor_cubes
	fx = TileFx.new()
	_make_textures()
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.1
	cam.far = 200.0
	add_child(cam)
	cam.current = true
	tile_body = TileMesh.slab(0.49, 0.49, 0.16, HY * 2.0, 0.03, 5, 8)
	face_up = TileMesh.face(FACE, HY + 0.003, true)
	face_down = TileMesh.face(FACE, -HY - 0.003, false)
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
	get_viewport().size_changed.connect(_layout)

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

func start(pairs: Array, pop_delay: float = 0.0) -> void:
	# El vuelo lo pide `main` antes de llamar aquí; si nadie lo hizo (pruebas), se salta.
	if station != "game" and _settled:
		fly_to_station("game", 0.0)
	_clear_warm()
	gen += 1
	active = true
	err.clear()
	revealed.clear()
	sel = null
	lock = false
	progress_matched = 0
	progress_total = pairs.size()
	_done_pairs = 0
	_round = 0
	_rounds.clear()
	var at: int = 0
	for n in Levels.round_sizes(pairs.size()):
		_rounds.append(pairs.slice(at, at + n))
		at += n
	_build_round(pop_delay)

## Dibuja la ronda en curso: fichas barajadas, vista desde arriba y cascada de entrada.
func _build_round(pop_delay: float, glide: bool = false) -> void:
	_stop_glide()
	var from_x: float = cam_x
	var from_z: float = cam_z
	var from_zoom: float = zoom
	_clear_tiles()
	if _rounds.is_empty():
		return
	var items: Array = []
	for pr in _rounds[_round]:
		items.append({"id": pr["id"], "tex": pr["a"]})
		items.append({"id": pr["id"], "tex": pr["b"]})
	items.shuffle()
	for it in items:
		tiles.append(_make_tile(str(it["id"]), it["tex"]))
	zoom = 1.0
	cam_x = 0.0
	_layout()
	var rest: float = _game_rest_zoom()
	var top: float = -_game_bounds(fit / rest).y   # empieza por la primera fila, como las listas
	cam_z = top
	if glide:
		# Entre rondas la cámara no salta: parte de donde estaba y se desliza a la primera fila
		cam_x = from_x
		cam_z = from_z
		zoom = from_zoom
		_glide = create_tween().set_parallel(true)
		_glide.tween_property(self, "cam_x", 0.0, GLIDE_SECS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_glide.tween_property(self, "cam_z", top, GLIDE_SECS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_glide.tween_property(self, "zoom", rest, GLIDE_SECS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	elif _settled:
		# Sin vuelo en curso (pruebas, o repetir nivel ya estando en el tablero): encuadre directo.
		zoom = rest
	else:
		# Con un vuelo en curso la cámara llega lejos y `_arrive()` hace el acercamiento como efecto.
		zoom = 1.0
		cam_z = 0.0
	# Cascada de entrada: con 12 fichas un paso fijo de 0,03 s es poco, pero se acota igual
	var step: float = minf(0.03, 0.75 / float(maxi(tiles.size(), 1)))
	for i in tiles.size():
		var t: Tile = tiles[i]
		t.node.scale = Vector3.ONE * 0.001
		var tw := t.node.create_tween()
		tw.tween_interval(pop_delay + float(i) * step)
		tw.tween_property(t.node, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Pasa a la ronda siguiente del mismo nivel (el contador sigue sumando parejas).
## Corta el deslizamiento entre rondas (al tocar la pantalla manda el dedo, no la animación).
func _stop_glide() -> void:
	if _glide != null and _glide.is_valid():
		_glide.kill()
	_glide = null

func _next_round() -> void:
	_done_pairs += tiles.size() / 2
	_round += 1
	_clear_warm()
	gen += 1
	err.clear()
	revealed.clear()
	sel = null
	lock = false
	_build_round(0.15, true)

func stop() -> void:
	_stop_glide()
	_stop_intro()
	_clear_warm()
	gen += 1
	active = false
	ptrs.clear()
	_clear_tiles()
	_title_label = null
	if board != null:
		board.queue_free()
		board = null
	cols = 0
	rows = 0
	progress_matched = 0
	progress_total = 0
	_rounds.clear()
	_round = 0
	_done_pairs = 0
	_refresh_floor()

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


## Título de la partida (materia, nivel y modo): va en una franja de la mesa del tablero.
## Hay que fijarlo antes de `start`, para que la primera distribución ya cuente con la franja.
func set_title(d: Dictionary) -> void:
	game_title = d

## Parejas ya emparejadas: la franja del título muestra el avance de la partida.
func set_progress(matched: int) -> void:
	matched = clampi(matched, 0, progress_total)
	if matched == progress_matched:
		return
	progress_matched = matched
	_refresh_title()

## Parejas resueltas en el nivel: las de las rondas ya terminadas más las de la ronda en curso.
func matched_pairs() -> int:
	var n: int = 0
	for t in tiles:
		if (t as Tile).matched:
			n += 1
	return _done_pairs + n / 2

## Texto del subtítulo con el contador, si la partida tiene parejas.
func _title_now() -> Dictionary:
	if progress_total <= 0 or game_title.is_empty():
		return game_title
	var d: Dictionary = game_title.duplicate()
	var base: String = str(d.get("sub", ""))
	if _rounds.size() > 1:
		# Con varias rondas la franja (2 columnas de ancho) no da para el modo: se quita el último
		# tramo ("Nivel 3 · Memoria" -> "Nivel 3") y se añade la ronda.
		var cut: int = base.rfind(" · ")
		if cut >= 0:
			base = base.substr(0, cut)
		base = "%s · Ronda %d/%d" % [base, _round + 1, _rounds.size()]
	d["sub"] = "%s · %d de %d" % [base, progress_matched, progress_total]
	return d

## Vuelve a hornear la franja con el contador nuevo. Se hace una vez por pareja
## (no en cada frame) y el rótulo mantiene la textura vieja hasta que la nueva
## está pintada, así no parpadea.
func _refresh_title() -> void:
	if _title_label == null or not is_instance_valid(_title_label):
		return
	var w: int = int(_title_label.size.x * float(TITLE_PPU))
	var h: int = int(_title_label.size.y * float(TITLE_PPU))
	_title_label.update(Cards.label(_title_now(), w, h), w, h)

func _title_extra() -> float:
	return TITLE_H if not game_title.is_empty() else 0.0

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

func _clear_tiles() -> void:
	for t in tiles:
		t.node.queue_free()
	tiles.clear()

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

func _make_textures() -> void:
	back_tex = TileLook.back_texture()
	bezel_tex = TileLook.bezel_texture()
	gold = TileLook.gold_material(bezel_tex)

func _face_material(tex: Texture2D) -> StandardMaterial3D:
	return TileLook.face_material(tex, CLEARCOAT)

func _make_tile(id: String, tex: Texture2D) -> Tile:
	var t := Tile.new()
	t.pair = id
	t.node = Node3D.new()
	t.flip = Node3D.new()
	t.node.add_child(t.flip)
	add_child(t.node)
	t.body_mat = gold.duplicate() as StandardMaterial3D
	var body := MeshInstance3D.new()
	body.mesh = tile_body
	body.material_override = t.body_mat
	t.flip.add_child(body)
	var face := MeshInstance3D.new()
	face.mesh = face_up
	t.face_mat = _face_material(tex)
	face.material_override = t.face_mat
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.flip.add_child(face)
	var back := MeshInstance3D.new()
	back.mesh = face_down
	t.back_mat = _face_material(back_tex)
	back.material_override = t.back_mat
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.flip.add_child(back)
	t.up = mode == "assoc"
	t.flip.rotation.z = 0.0 if t.up else PI
	return t

func _layout() -> void:
	var n: int = tiles.size()
	if n == 0:
		return
	cols = mini(2, n)   # como mucho 2 columnas: fichas grandes y desplazamiento solo vertical
	rows = ceili(float(n) / float(cols))
	for i in n:
		var row: int = floori(float(i) / float(cols))
		var in_row: int = cols if row < rows - 1 else n - cols * (rows - 1)
		var col: int = i % cols
		var tl: Tile = tiles[i]
		tl.home = Vector3((float(col) - float(in_row - 1) * 0.5) * ST, MATCH_Y if tl.matched else REST_Y, (float(row) - float(rows - 1) * 0.5) * ST)
		tl.node.position = tl.home
	_build_board()
	# El tablero usa la misma distancia que las estaciones (`_pose()` la divide por el zoom).
	fit = CamView.VIEW_DIST
	# El degradado del suelo se ajusta a lo que ve la cámara en este nivel
	if ground_mesh != null:
		ground_mesh.size = Vector2.ONE * (fit * 0.92)
	if floor_cubes != null:
		_refresh_floor()

func _build_board() -> void:
	if board != null:
		board.queue_free()
	board = Node3D.new()
	add_child(board)
	var w: float = float(cols) * ST + 0.5
	var h: float = float(rows) * ST + 0.5
	var extra: float = _title_extra()
	# Con título, la mesa crece hacia arriba (−z) y el rótulo ocupa esa franja
	var tb: Node3D = TileLook.table(board, w, h + extra)
	tb.position.z = -extra * 0.5
	_title_label = null
	if extra > 0.0:
		var tw: float = float(cols) * ST
		var lb := FlatLabel.make(board, Vector2(tw, extra), _title_now(), 0.0, TITLE_PPU)
		lb.position.z = -(float(rows) * ST * 0.5 + 0.25 + extra * 0.5)
		FaceTex.settle(lb.views())
		_title_label = lb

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
	if board != null:
		board.visible = in_game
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

func _tile_at(pos: Vector2) -> Tile:
	var g: Vector3 = _ground_point(pos)
	for t in tiles:
		if absf(g.x - t.home.x) <= 0.5 and absf(g.z - t.home.z) <= 0.5:
			return t
	return null

func _blocked(pos: Vector2) -> bool:
	for c in blockers:
		if (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().has_point(pos):
			return true
	return false

func _apply_light() -> void:
	apply_lighting()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and (e as InputEventKey).pressed and OS.is_debug_build():
		var k: Key = (e as InputEventKey).keycode
		if k == KEY_UP or k == KEY_DOWN:
			light_scale = clampf(light_scale + (0.1 if k == KEY_UP else -0.1), 0.2, 2.0)
			_apply_light()
		return
	if not _settled or _t < 0.98:
		return
	if station == "game" and not active:
		return
	if e is InputEventScreenTouch:
		var te := e as InputEventScreenTouch
		if te.pressed:
			_down(te.index, te.position)
		else:
			_up(te.index)
	elif e is InputEventScreenDrag:
		var de := e as InputEventScreenDrag
		_move(de.index, de.position)
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_down(-1, mb.position)
			else:
				_up(-1)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_by(1.1)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_by(1.0 / 1.1)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION:
		var mm := e as InputEventMouseMotion
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_move(-1, mm.position)

func _down(id: int, pos: Vector2) -> void:
	if _blocked(pos):
		return  # tocar "Atrás" no debe cortar el deslizamiento de la ronda
	_stop_glide()
	ptrs[id] = pos
	last_pos = pos
	if ptrs.size() == 1:
		press_tile = _tile_at(pos) if station == "game" else null
		press_start = pos
		moved = false
		_pan_v = Vector2.ZERO
	else:
		moved = true
		press_tile = null
		pinch_d = _pinch_distance()
		_pan_v = Vector2.ZERO

func _move(id: int, pos: Vector2) -> void:
	if not ptrs.has(id):
		return
	var delta: Vector2 = pos - (ptrs[id] as Vector2)
	ptrs[id] = pos
	last_pos = pos
	if ptrs.size() >= 2:
		var d: float = _pinch_distance()
		if pinch_d > 1.0:
			_zoom_by(d / pinch_d)
		pinch_d = d
		_pan(delta * 0.5)
		return
	if not moved and pos.distance_to(press_start) > 12.0:
		moved = true
	if moved:
		_pan(delta)
		var dt: float = maxf(get_process_delta_time(), 0.001)
		_pan_v = _pan_v.lerp(delta / dt, 0.45)

func _up(id: int) -> void:
	if not ptrs.has(id):
		return
	ptrs.erase(id)
	if ptrs.size() == 2:
		pinch_d = _pinch_distance()  # al levantar el tercer dedo, la pareja que pellizca cambia
	if not ptrs.is_empty():
		return
	if not moved and press_tile != null:
		_tap(press_tile)
	elif not moved and station != "game":
		_station_tap(last_pos)
	press_tile = null
	# La inercia sigue tras arrastrar; un toque la corta
	if not moved:
		_pan_v = Vector2.ZERO

## Toque corto en las estaciones: la loseta que hay bajo el dedo.
func _station_tap(pos: Vector2) -> void:
	var st: Station = stations.get(station)
	if st != null:
		st.tap(pos, cam)

func _pinch_distance() -> float:
	var k: Array = ptrs.keys()
	return (ptrs[k[0]] as Vector2).distance_to(ptrs[k[1]] as Vector2)

# ---------- Reglas ----------

func _tap(t: Tile) -> void:
	_focus_warm(Vector3(t.home.x, 0.0, t.home.z))
	if mode == "assoc":
		_tap_assoc(t)
	else:
		_tap_mem(t)

func _partner(t: Tile) -> Tile:
	for o in tiles:
		if o != t and o.pair == t.pair:
			return o
	return null

func _tap_mem(t: Tile) -> void:
	if lock or t.up or t.matched:
		return
	t.seen = true
	_flip(t, true)
	sfx.emit("flip")
	revealed.append(t)
	if revealed.size() < 2:
		return
	lock = true
	var g: int = gen
	await get_tree().create_timer(0.45).timeout
	if g != gen:
		return
	var a: Tile = revealed[0]
	var b: Tile = revealed[1]
	revealed.clear()
	if a.pair == b.pair:
		_resolve_ok(a, b)
		lock = false
	else:
		var pa: Tile = _partner(a)
		if pa != null and pa.seen:
			err[a.pair] = true  # la pareja de la primera ya se había visto: error de memoria
		sfx.emit("err")
		await get_tree().create_timer(0.55).timeout
		if g != gen:
			return
		_flip(a, false)
		_flip(b, false)
		await get_tree().create_timer(0.35).timeout
		if g != gen:
			return
		lock = false

func _tap_assoc(t: Tile) -> void:
	if t.matched or lock:
		return
	if sel == null:
		sfx.emit("flip")
		sel = t
		_lift(t, 0.3)
		fx.glow(t, Color("3b82f6"), 0.55)
		TileLook.sheen(self, t.face_mat)
		return
	var a: Tile = sel
	sel = null
	_unsel(a)
	if a != t:
		_resolve_assoc(a, t)

func _resolve_assoc(a: Tile, b: Tile) -> void:
	if a.pair == b.pair:
		_resolve_ok(a, b)
	else:
		err[a.pair] = true  # error de la ficha elegida primero
		sfx.emit("err")
		fx.shake(a)
		fx.shake(b)

func _resolve_ok(a: Tile, b: Tile) -> void:
	_focus_warm(Vector3((a.home.x + b.home.x) * 0.5, 0.0, (a.home.z + b.home.z) * 0.5))
	fx.unglow(a)
	fx.unglow(b)
	_match(a)
	_match(b)
	fx.sparks(a)
	fx.sparks(b)
	sfx.emit("ok")
	pair_done.emit(a.pair, not err.has(a.pair))
	_check_win()

func _match(t: Tile) -> void:
	t.matched = true
	t.home.y = MATCH_Y
	# Resuelta: bisel verde, imagen atenuada, un poco translúcida y ficha hundida
	t.body_mat.emission_enabled = false
	var body := Color("5ac489")
	body.a = MATCH_ALPHA
	t.body_mat.albedo_color = body
	t.body_mat.roughness = 0.38
	t.face_mat.albedo_color = Color(0.70, 0.80, 0.74, MATCH_ALPHA)
	t.back_mat.albedo_color = Color(0.70, 0.80, 0.74, MATCH_ALPHA)
	# Las resueltas se apagan un poco también por emisión, no solo por albedo.
	t.face_mat.emission_energy_multiplier = TileLook.FACE_GLOW * 0.35
	t.back_mat.emission_energy_multiplier = TileLook.FACE_GLOW * 0.35
	# Las superficies transparentes no escriben profundidad: el cuerpo va antes que las caras
	for m in [t.body_mat, t.face_mat, t.back_mat]:
		(m as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	t.body_mat.render_priority = 0
	t.face_mat.render_priority = 1
	t.back_mat.render_priority = 1
	var tw := t.node.create_tween()
	tw.tween_property(t.node, "position:y", MATCH_Y, 0.1)
	tw.parallel().tween_property(t.node, "scale", Vector3.ONE * 1.12, 0.12)
	tw.tween_property(t.node, "scale", Vector3.ONE * 0.95, 0.18)
	fx.flash(t, Color(1.0, 0.94, 0.66, 1.0))

func _check_win() -> void:
	for t in tiles:
		if not t.matched:
			return
	var g: int = gen
	lock = true
	var last: bool = _round >= _rounds.size() - 1
	for i in tiles.size():
		var t: Tile = tiles[i]
		var tw := t.node.create_tween()
		tw.tween_interval(0.4 + i * 0.05)
		tw.tween_property(t.node, "position:y", 0.45, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(fx.sparks.bind(t))  # estallido de estrellas en lo alto del salto
		tw.tween_property(t.node, "position:y", MATCH_Y, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(1.1 + tiles.size() * 0.05).timeout
	if g != gen or not active:
		return
	if last:
		sfx.emit("win")
		won.emit()
	else:
		_next_round()

# ---------- Animaciones ----------

func _flip(t: Tile, up: bool) -> void:
	t.up = up
	# El brillo va en la cara que queda a la vista al terminar el giro.
	TileLook.sheen(self, t.face_mat if up else t.back_mat)
	TileLook.rim(self, t.body_mat)
	var tw := t.node.create_tween()
	tw.tween_property(t.flip, "rotation:z", 0.0 if up else PI, 0.33).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var hop := t.node.create_tween()
	hop.tween_property(t.node, "position:y", 0.5, 0.165).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	hop.tween_property(t.node, "position:y", REST_Y, 0.165).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

func _lift(t: Tile, y: float) -> void:
	var tw := t.node.create_tween()
	tw.tween_property(t.node, "position:y", y, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _unsel(t: Tile) -> void:
	_lift(t, MATCH_Y if t.matched else REST_Y)
	fx.unglow(t)
