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
# Las estaciones van en fila a lo largo de X: ayuda, menú, categorías, materias, temas, modo (o álbum),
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
const WIN_X := STATION_GAP            # nivel completado: a la derecha del tablero
const MENU_LOOK_Y := -0.2             # altura del punto de mira del menú
const MENU_LOOK_DZ := -0.2            # z de partida; `center_menu` la ajusta al hueco 2D
# Vuelos largos entre estaciones: la cámara se aleja un poco a mitad de camino (0 = sin arco)
static var ARC_GAIN := 0.30        # fracción del recorrido que se suma a la distancia en el punto medio
static var ARC_MAX := 6.0
static var ARC_MIN_TRAVEL := 4.0   # por debajo (p. ej. entre niveles) no hay arco
const HY := 0.065     # mitad del grosor de la ficha
const FACE := 0.425   # semiancho de la cara con la imagen
const REST_Y := 0.06   # altura de las fichas pendientes: separadas de la losa
const MATCH_Y := -0.09  # las resueltas se hunden en la losa
const FLASH_Y := 0.15      # altura del destello sobre las fichas pendientes
const WAVE_Y := -0.10      # la onda plana apoya sobre la losa de la mesa, debajo de las fichas
const MATCH_ALPHA := 0.68  # opacidad de las fichas resueltas (un poco translúcidas)
# Iluminación de noche: luna fría que dibuja las sombras y una lámpara cálida que sigue a la mesa.
# Ajustables en el taller (dev_knobs) y con las flechas ↑ ↓ del taller de pruebas de luz.
static var MOON_ENERGY := 0.40     # luz direccional (la que proyecta sombras)
static var WARM_ENERGY := 0.55     # lámpara cálida sobre la mesa, sin sombras propias
static var WARM_BREATH := 0.03     # cuánto late la lámpara (fracción de su energía)
static var AMBIENT_ENERGY := 0.2  # luz ambiental fría: lo justo para no perder el relieve
static var SKY_ENERGY := 0.13      # brillo del entorno (reflejos del metal)
const CLEARCOAT := 0.8             # barniz de las caras
# Motas de luz: polvo tenue que flota detrás de las mesas y acompaña a la cámara en cada estación.
static var MOTE_ALPHA := 1.5    # opacidad máxima de cada mota (se ajusta en el taller, grupo Luz)
const MOTE_COUNT := 150
const MOTE_LIFE := 14.0
const MOTE_DROP := 2.0           # altura del centro del campo por debajo del punto de mira
const MOTE_BOX := Vector3(7.0, 1.6, 7.0)  # alrededor de la mesa; lo que queda bajo la losa se oculta solo
const WARM_HEIGHT := 2.4          # altura de la lámpara sobre el punto de mira
const WARM_RANGE := 16.0
# Chispas al emparejar (ajustables)
const MOBILE_SCALE_3D := 0.75   # en móvil el 3D se dibuja a esta fracción de la resolución; la interfaz (2D) sigue nítida
static var SHADOW_REACH := 20.0 #7.0      # hasta dónde llegan las sombras desde la mesa que mira la cámara: menos alcance, texeles más finos
static var PAN_PAD_Y := 0.12        # aire arriba y abajo al recorrer el tablero (fracción del alto visible)
static var GLIDE_SECS := 0.45       # lo que tarda la cámara en volver a la primera fila al pasar de ronda
static var GAME_VIEW_DIST := 11.0   # distancia de reposo del tablero: el vuelo llega a `CamView.VIEW_DIST` y después se acerca
static var INTRO_SECS := 0.65       # lo que tarda el acercamiento al entrar al tablero
const ZOOM_MIN := 0.5            # límites del zoom táctil (y del zoom de reposo del tablero)
const ZOOM_MAX := 3.0
const SPARK_AMOUNT := 26         # estrellas por ficha
const SPARK_LIFE := 0.95         # segundos que viven
const SPARK_SIZE := 0.28         # lado de cada estrella (incluye el halo)
# Colores por encima de 1: el glow de escritorio los recoge y en móvil siguen siendo blancos cálidos.
const SPARK_PALE := Color(2.4, 2.3, 2.0)
const SPARK_GOLD := Color(2.2, 1.4, 0.35)
const SPARK_ORANGE := Color(1.6, 0.62, 0.12)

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
var station: String = "menu"  # "menu", "cats", "subjects", "themes", "mode", "album", "help", "game" o "win"
var menu_look_z: float = MENU_LOOK_DZ  # lo ajusta `center_menu` según la franja 2D
var menu_station: StationMenu
var cat_station: StationSubjects     # nivel 0 de la navegación: recorridos, categorías y "Más"
var subject_station: StationSubjects  # nivel 1: las materias de una categoría
var theme_station: StationSubjects   # los temas de una materia con temas: su propia mesa, a la derecha de las materias
var mode_station: StationMode
var album_station: StationAlbum
var help_station: StationHelp
var win_station: StationWin
var stations: Dictionary = {}   # nombre de la estación -> Station, en el orden en que se crearon (ver `_add_station`)
var game_title: Dictionary = {}   # {name, sub, icon, color}: rótulo sobre la mesa del tablero ({} = sin franja)
var progress_matched: int = 0     # parejas ya emparejadas en la partida actual
var progress_total: int = 0       # parejas del nivel (0 = sin contador)
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var ground_pad: MeshInstance3D
var ground_mesh: PlaneMesh
var far_plane: MeshInstance3D   # plano lejano del suelo (sigue a FloorCubes.GROUND_Y)
var light_scale: float = 1.0
var board: Node3D
var tiles: Array = []
var cols: int = 0
var rows: int = 0
var fit: float = 10.0   # distancia del tablero: se recalcula en `_layout` con las filas del nivel
var zoom: float = 1.0
var floor_cubes: FloorCubes
var _fly: Tween
var _from: Dictionary = {}     # pose de la cámara al empezar un vuelo
var _title_label: FlatLabel    # franja del título, para actualizar el contador sin rehornear la mesa
var _view_mem: Dictionary = {} # "subjects"/"themes"/"album"/"help" -> {x, z, zoom}: dónde quedó cada lista
var _t: float = 1.0            # mezcla del vuelo (0 = origen, 1 = estación)
var _arc: float = 0.0          # alejamiento extra de la cámara a mitad del vuelo actual
var _settled: bool = true      # la cámara ya llegó: se puede tocar
var _pan_v: Vector2 = Vector2.ZERO  # inercia del arrastre, en píxeles por segundo
var cam_x: float = 0.0
var cam_z: float = 0.0
var lock: bool = false
var gen: int = 0
var revealed: Array = []
var err: Dictionary = {}
var sel: Tile = null
var _rounds: Array = []       # parejas de cada ronda del nivel (Levels.round_sizes)
var _round: int = 0            # ronda en curso
var _done_pairs: int = 0       # parejas de las rondas ya terminadas
var _glide: Tween              # deslizamiento de la cámara hacia la ronda nueva
var _intro: Tween              # acercamiento al entrar al tablero desde otra estación
var ptrs: Dictionary = {}
var press_tile: Tile = null
var press_start: Vector2 = Vector2.ZERO
var last_pos: Vector2 = Vector2.ZERO
var moved: bool = false
var pinch_d: float = 0.0
var back_tex: ImageTexture
var bezel_tex: ImageTexture
var spark_tex: ImageTexture
var spark_mesh: QuadMesh
var gold: StandardMaterial3D
var tile_body: ArrayMesh
var face_up: ArrayMesh
var face_down: ArrayMesh
var ring_mesh: ArrayMesh
var halo_mesh: ArrayMesh
var wave_mesh: ArrayMesh
var ground_mat: StandardMaterial3D
var far_mat: StandardMaterial3D
var warm: OmniLight3D          # lámpara cálida: acompaña al punto de mira, sin sombras
var motes: CPUParticles3D      # polvo luminoso detrás de las mesas, sigue a la cámara

const FOG_COLOR := Color("101d38")   # fondo y niebla de la noche
const MOON_COLOR := Color("a9c8ff")
const WARM_COLOR := Color("ffd6a0")
const AMBIENT_COLOR := Color("93aedb")

## Color del suelo al borde de la pantalla: también es el fondo lejano de la escena.
func _ground_edge() -> Color:
	return Color("22345c")

func _ready() -> void:
	_make_textures()
	_build_environment()
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.1
	cam.far = 200.0
	add_child(cam)
	cam.current = true
	tile_body = TileMesh.slab(0.49, 0.49, 0.16, HY * 2.0, 0.03, 5, 8)
	face_up = TileMesh.face(FACE, HY + 0.003, true)
	face_down = TileMesh.face(FACE, -HY - 0.003, false)
	# Destello y halo con la silueta de la ficha (losa de 0.49 y esquinas de 0.16, desplazada 0.01)
	ring_mesh = TileMesh.ring(0.50, 0.74, 0.0, 8, 0.17)
	halo_mesh = TileMesh.ring(0.50, 0.565, 0.0, 8, 0.17)
	# Onda plana sobre la mesa: arranca en el borde de la ficha y se abre hacia afuera.
	wave_mesh = TileMesh.ring(0.52, 0.58, 0.0, 20)
	# Mesas del mundo (vacías hasta que main las vista). Todas pasan por `_add_station`: el orden
	# de aquí es el del registro y fija el de los huecos del suelo.
	menu_station = _add_station("menu", StationMenu.new(), MENU_X) as StationMenu
	cat_station = _add_station("cats", StationSubjects.new(), CATS_X) as StationSubjects
	subject_station = _add_station("subjects", StationSubjects.new(), SUBJ_X) as StationSubjects
	theme_station = _add_station("themes", StationSubjects.new(), THEMES_X) as StationSubjects
	mode_station = _add_station("mode", StationMode.new(), MODE_X) as StationMode
	album_station = _add_station("album", StationAlbum.new(), ALBUM_X) as StationAlbum
	help_station = _add_station("help", StationHelp.new(), HELP_X) as StationHelp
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
	gen += 1
	err.clear()
	revealed.clear()
	sel = null
	lock = false
	_build_round(0.15, true)

func stop() -> void:
	_stop_glide()
	_stop_intro()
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

## Nivel completado: construye las losetas de la estación de victoria.
func build_win(data: Dictionary) -> void:
	win_station.build(data)
	_refresh_floor()

## Centra la mesa del menú en la franja libre entre la cabecera y los ajustes 2D.
## `band_center` es la fracción vertical desde arriba (0 = borde superior, 1 = inferior).
func center_menu(band_center: float) -> void:
	menu_look_z = _menu_look_for_band(band_center)

func _clear_tiles() -> void:
	for t in tiles:
		t.node.queue_free()
	tiles.clear()

# ---------- Construcción de la escena ----------

## Estrella con halo: cada chispa lleva su propio resplandor, así se ve brillante incluso en
## móvil (donde el glow de pantalla completa está apagado por coste).
func _spark_texture() -> ImageTexture:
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

func _make_textures() -> void:
	back_tex = TileLook.back_texture()
	bezel_tex = TileLook.bezel_texture()
	# Chispas: estrella con halo suave, blanca, para teñirla desde el color de la partícula
	spark_tex = _spark_texture()
	spark_mesh = _spark_mesh() if spark_tex != null else null
	gold = TileLook.gold_material(bezel_tex)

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
	sm.energy_multiplier = SKY_ENERGY
	var sky := Sky.new()
	sky.sky_material = sm
	return sky

## Polvo de luz detrás de las mesas: puntos difusos que derivan sin rumbo. El emisor acompaña a la
## cámara para que haya motas en todas las estaciones, pero las partículas viven en el mundo: al
## desplazarse, se mueven con el suelo y las mesas, no pegadas a la pantalla.
func _make_motes() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.24, 0.24)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = UiTheme.radial_glow(64, Color.WHITE)
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.render_priority = 1
	q.material = m
	motes = CPUParticles3D.new()
	# Antes del `preprocess`: si no, el campo se rellena en el origen y algunas motas salen
	# por encima de la mesa del tablero (y se ven sobre las fichas).
	motes.position = Vector3(MENU_X, -MOTE_DROP, 0.0)
	motes.mesh = q
	motes.amount = MOTE_COUNT
	motes.lifetime = MOTE_LIFE
	motes.preprocess = MOTE_LIFE  # el campo nace lleno, no tarda en aparecer
	motes.emitting = true
	motes.local_coords = false    # coordenadas del mundo: con el paneo se mueven como el suelo y las mesas
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = MOTE_BOX
	motes.direction = Vector3.ZERO
	motes.spread = 180.0
	motes.initial_velocity_min = 0.06
	motes.initial_velocity_max = 0.22
	motes.gravity = Vector3.ZERO
	motes.damping_min = 0.0
	motes.damping_max = 0.0
	motes.scale_amount_min = 0.45
	motes.scale_amount_max = 1.05
	motes.color_ramp = _mote_ramp()
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)

## Fundido de entrada y salida para que las motas no aparezcan ni desaparezcan de golpe.
func _mote_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 0.85, 1.0])
	var c := Color(0.78, 0.87, 1.0)
	g.colors = PackedColorArray([
		Color(c.r, c.g, c.b, 0.0),
		Color(c.r, c.g, c.b, MOTE_ALPHA),
		Color(c.r, c.g, c.b, MOTE_ALPHA),
		Color(c.r, c.g, c.b, 0.0)])
	return g

## Resolución del 3D según la plataforma: en móvil baja (mucho menos trabajo por pantalla) y se
## amplía con filtro bilineal; la capa 2D (interfaz y textos) no se ve afectada.
func apply_render_scale(mobile: bool) -> void:
	get_viewport().scaling_3d_scale = MOBILE_SCALE_3D if mobile else 1.0

func _build_environment() -> void:
	apply_render_scale(OS.has_feature("mobile"))
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = FOG_COLOR
	env.sky = _make_sky()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = AMBIENT_COLOR
	env.ambient_light_energy = AMBIENT_ENERGY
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
	sun.light_energy = MOON_ENERGY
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
	warm.light_energy = WARM_ENERGY
	warm.omni_range = WARM_RANGE
	warm.shadow_enabled = false
	add_child(warm)
	_make_motes()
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

func _process(delta: float) -> void:
	_drift(delta)
	_update_cam()

## Inercia del arrastre (estaciones y tablero): sigue un poco después de soltar.
func _drift(delta: float) -> void:
	if _pan_v.length() < 2.0 or not ptrs.is_empty():
		return
	_pan(_pan_v * delta)
	_pan_v *= exp(-7.0 * delta)
	if _pan_v.length() < 2.0:
		_pan_v = Vector2.ZERO

## z del punto de mira que deja el marco del menú centrado en `band_center`.
## Se resuelve por bisección porque la tapa del marco es un rectángulo en perspectiva.
func _menu_look_for_band(band_center: float) -> float:
	var corners: Array = menu_station.frame_corners()
	if corners.is_empty():
		return MENU_LOOK_DZ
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
	var target := Vector3(MENU_X, MENU_LOOK_Y, look_z)
	var tan_half: float = tan(deg_to_rad(FOV * 0.5))
	var top: float = INF
	var bottom: float = -INF
	for p in corners:
		var v: Vector3 = (p as Vector3) - target
		var y_cam: float = v.y * sin(TILT) - v.z * cos(TILT)
		var depth: float = CamView.VIEW_DIST - v.y * cos(TILT) - v.z * sin(TILT)
		var f: float = 0.5 - 0.5 * (y_cam / depth) / tan_half
		top = minf(top, f)
		bottom = maxf(bottom, f)
	return (top + bottom) * 0.5

## Pose de la estación activa: a dónde mira la cámara, a qué distancia y con cuánto balanceo.
func _pose() -> Dictionary:
	if station == "menu":
		return {"target": Vector3(MENU_X, MENU_LOOK_Y, menu_look_z), "dist": CamView.VIEW_DIST, "tilt": TILT, "yaw": 0.0}
	var st: Station = stations.get(station)
	if st != null:
		var p: Vector3 = st.position
		return {
			"target": Vector3(p.x + cam_x, p.y, p.z + cam_z),
			"dist": st.fit_distance() / zoom,
			"tilt": TILT,
			"yaw": 0.0,
		}
	# La mesa del tablero crece hacia arriba con el título: la cámara mira un poco más allá del centro
	return {"target": Vector3(cam_x, 0.0, cam_z - _title_extra() * 0.5), "dist": fit / zoom, "tilt": TILT, "yaw": 0.0}

## Pose que se está viendo ahora mismo (a mitad de un vuelo, la mezcla).
func _pose_now() -> Dictionary:
	if _from.is_empty() or _t >= 1.0:
		return _pose()
	return _blend(_from, _pose(), _t)

func _blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	return {
		"target": (a["target"] as Vector3).lerp(b["target"] as Vector3, t),
		"dist": lerpf(float(a["dist"]), float(b["dist"]), t),
		"tilt": lerpf(float(a["tilt"]), float(b["tilt"]), t),
		"yaw": lerpf(float(a["yaw"]), float(b["yaw"]), t),
	}

func _update_cam() -> void:
	var to: Dictionary = _pose()
	var b: Vector2 = _pan_bounds(float(to["dist"]))
	cam_x = clampf(cam_x, -b.x, b.x)
	cam_z = clampf(cam_z, -b.y, b.y)
	to = _pose()  # con el paneo ya corregido
	var p: Dictionary = to if _t >= 1.0 else _blend(_from, to, _t)
	var d: float = float(p["dist"])
	if _t < 1.0:
		d += _arc * sin(PI * _t)
	var tilt: float = float(p["tilt"])
	var target: Vector3 = p["target"]
	var yaw: float = float(p["yaw"])
	var off := Vector3(0.0, d * cos(tilt), d * sin(tilt)).rotated(Vector3.UP, yaw)
	cam.position = target + off
	# La niebla empieza detrás de la mesa: no la tiñe, pero difumina el fondo lejano
	env.fog_depth_begin = d + 4.0
	env.fog_depth_end = d + 22.0
	# El alcance de las sombras sigue a la cámara: con un límite fijo desaparecían al alejarse
	# (niveles grandes, menú, materias), justo cuando más se ve el suelo bajo las mesas.
	sun.directional_shadow_max_distance = d + SHADOW_REACH
	# La lámpara cálida viaja con la mesa mirada (también durante el vuelo entre estaciones).
	if warm != null:
		warm.position = target + Vector3(0.0, WARM_HEIGHT, 0.0)
		# Respiración muy leve: la lámpara late despacio, no parpadea.
		warm.light_energy = WARM_ENERGY * light_scale * (1.0 + WARM_BREATH * sin(Time.get_ticks_msec() * 0.0007))
	# El polvo va más abajo que las mesas: se ve detrás de ellas en cualquier estación.
	if motes != null:
		motes.position = target - Vector3(0.0, MOTE_DROP, 0.0)
	cam.look_at(target, Vector3.UP)

## Límites del paneo (semiejes en X y Z) de la estación activa.
func _pan_bounds(dist: float) -> Vector2:
	var st: Station = stations.get(station)
	if st != null:
		return st.pan_bounds(dist)   # las que no se recorren (menú, modo) devuelven cero
	return _game_bounds(dist)

## Cuánto se puede desplazar la cámara en el tablero sin perder de vista la mesa: como en las listas,
## solo en vertical mientras el ancho quepa (en horizontal solo si se acerca con el zoom).
func _game_bounds(dist: float) -> Vector2:
	if cols <= 0 or rows <= 0:
		return Vector2.ZERO
	var view: Vector2 = CamView.visible_size(get_viewport(), dist)
	var w: float = float(cols) * ST + 0.5
	var h: float = float(rows) * ST + 0.5 + _title_extra()
	return Vector2(maxf((w - view.x) * 0.5, 0.0), maxf((h - view.y) * 0.5 + view.y * PAN_PAD_Y, 0.0))

## Lleva la cámara de una estación a otra. `start_at` salta el principio del vuelo
## (entre niveles basta un acercamiento corto).
## Olvida el desplazamiento guardado de una lista: la próxima vez empieza por arriba
## (al abrir otra materia con temas, la lista de temas no hereda el de la anterior).
func forget_view(name: String) -> void:
	_view_mem.erase(name)

func fly_to_station(name: String, secs: float, start_at: float = 0.0) -> void:
	_stop_glide()  # si venimos de cambiar de ronda, su deslizamiento no debe pelear con el vuelo
	_stop_intro()
	if _fly != null:
		_fly.kill()
	_remember_view()
	_from = _pose_now()
	station = name
	_apply_station_visibility(true)
	cam_x = 0.0
	cam_z = 0.0
	zoom = 1.0
	_pan_v = Vector2.ZERO
	# Las listas largas vuelven donde el jugador las dejó (el desplazamiento se
	# recorta solo con los límites de la mesa en `_update_cam`).
	var mem: Dictionary = _view_mem.get(name, {})
	if not mem.is_empty():
		cam_x = float(mem["x"])
		cam_z = float(mem["z"])
		zoom = float(mem["zoom"])
	else:
		# Primera visita: las mesas largas (materias, temas, álbum, ayuda, victoria) empiezan por arriba;
		# las demás devuelven 0. El tablero no es una estación del registro.
		var target: Station = stations.get(name)
		if target != null:
			cam_z = target.initial_z(target.fit_distance())
	_arc = 0.0
	if secs > 0.0 and start_at <= 0.0:
		var travel: float = ((_from["target"] as Vector3) - (_pose()["target"] as Vector3)).length()
		if travel > ARC_MIN_TRAVEL:
			_arc = minf(travel * ARC_GAIN, ARC_MAX)
	if secs <= 0.0:
		_t = 1.0
		_arrive()
		return
	_t = clampf(start_at, 0.0, 0.95)
	_settled = false
	_fly = create_tween()
	_fly.tween_property(self, "_t", 1.0, secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_fly.finished.connect(_arrive)

## Guarda el desplazamiento de las listas largas antes de cambiar de estación.
func _remember_view() -> void:
	var st: Station = stations.get(station)
	if st == null or not st.remembers_view():
		return
	_view_mem[station] = {"x": cam_x, "z": cam_z, "zoom": zoom}

## Fin del vuelo: la mesa de destino queda sola y el tablero se limpia recién ahora,
## así el mundo no se vacía antes de que la cámara se vaya.
func _arrive() -> void:
	_settled = true
	_apply_station_visibility()
	if station != "game" and not tiles.is_empty():
		stop()
	elif station == "game" and active and zoom < _game_rest_zoom() - 0.01:
		# El vuelo llega a la distancia de las estaciones; recién acá la cámara se acerca al tablero.
		_zoom_to_rest()

## Zoom del tablero en reposo: `VIEW_DIST` dividido por la distancia de juego (dentro del rango táctil).
func _game_rest_zoom() -> float:
	return clampf(CamView.VIEW_DIST / maxf(GAME_VIEW_DIST, 0.1), ZOOM_MIN, ZOOM_MAX)

## Efecto de entrada al tablero: acerca la cámara hasta el encuadre de juego mientras arranca
## por la primera fila. Mientras corre, la pantalla no responde (el gesto cortaría la animación).
func _zoom_to_rest() -> void:
	_stop_intro()
	var rest: float = _game_rest_zoom()
	var top: float = -_game_bounds(fit / rest).y
	_settled = false
	_intro = create_tween().set_parallel(true)
	_intro.tween_property(self, "zoom", rest, INTRO_SECS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro.tween_property(self, "cam_x", 0.0, INTRO_SECS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro.tween_property(self, "cam_z", top, INTRO_SECS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro.finished.connect(func() -> void: _settled = true)

## Corta el acercamiento de entrada (al salir del tablero) y devuelve el control de la pantalla.
func _stop_intro() -> void:
	if _intro != null and _intro.is_valid():
		_intro.kill()
		_settled = true
	_intro = null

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

func _pan(delta: Vector2) -> void:
	var h: float = maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var upp: float = 2.0 * float(_pose()["dist"]) * tan(deg_to_rad(FOV * 0.5)) / h
	cam_x -= delta.x * upp
	cam_z -= delta.y * upp

func _zoom_by(f: float) -> void:
	zoom = clampf(zoom * f, ZOOM_MIN, ZOOM_MAX)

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

func apply_lighting() -> void:
	if sun == null or env == null:
		return
	sun.light_energy = MOON_ENERGY * light_scale
	env.ambient_light_energy = AMBIENT_ENERGY * light_scale
	if warm != null:
		warm.light_energy = WARM_ENERGY * light_scale
	if motes != null:
		motes.color_ramp = _mote_ramp()   # la perilla de opacidad se aplica en caliente
	print("Luz x%.2f: luna %.2f, cálida %.2f, ambiental %.2f" % [
		light_scale, sun.light_energy, warm.light_energy if warm != null else -1.0,
		env.ambient_light_energy])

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
		_glow(t, Color("3b82f6"), 0.55)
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
		_shake(a)
		_shake(b)

func _resolve_ok(a: Tile, b: Tile) -> void:
	_unglow(a)
	_unglow(b)
	_match(a)
	_match(b)
	_sparks(a)
	_sparks(b)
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
	_flash(t, Color(1.0, 0.94, 0.66, 1.0))

## Anillo que se abre y se apaga sobre la ficha resuelta.
func _flash(t: Tile, col: Color) -> void:
	var mi := _ring_node(col, ring_mesh)
	# La ficha se hunde al resolverse; el destello se mantiene por encima del resto
	mi.position.y = FLASH_Y - MATCH_Y
	mi.scale = Vector3.ONE * 0.8
	t.node.add_child(mi)
	var mat: StandardMaterial3D = mi.material_override
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 1.45, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(mi.queue_free)
	# Segunda onda, plana sobre la mesa: sale del borde de la ficha y se abre hacia afuera.
	var wave := _ring_node(Color(col.r, col.g, col.b, 0.60), wave_mesh)
	wave.position.y = WAVE_Y - MATCH_Y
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
func _sparks(t: Tile) -> void:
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
func _spark_mesh() -> QuadMesh:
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

## Anillo sin iluminar, translúcido, para halos y destellos.
func _ring_node(col: Color, mesh: ArrayMesh) -> MeshInstance3D:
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
		tw.tween_callback(_sparks.bind(t))  # estallido de estrellas en lo alto del salto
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

func _glow(t: Tile, col: Color, energy: float) -> void:
	t.body_mat.emission_enabled = true
	t.body_mat.emission = col
	t.body_mat.emission_energy_multiplier = energy
	if t.halo == null:
		t.halo = _ring_node(Color(col.r, col.g, col.b, 0.85), halo_mesh)
		t.halo.position.y = -0.075
		t.node.add_child(t.halo)
		var tw := t.halo.create_tween()
		tw.set_loops()
		tw.tween_property(t.halo, "scale", Vector3.ONE * 1.05, 0.9).set_trans(Tween.TRANS_SINE)
		tw.tween_property(t.halo, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_SINE)

func _unglow(t: Tile) -> void:
	t.body_mat.emission_enabled = false
	if t.halo != null:
		t.halo.queue_free()
		t.halo = null

func _unsel(t: Tile) -> void:
	_lift(t, MATCH_Y if t.matched else REST_Y)
	_unglow(t)

func _shake(t: Tile) -> void:
	var tw := t.flip.create_tween()
	tw.tween_property(t.flip, "position:x", 0.1, 0.06)
	tw.tween_property(t.flip, "position:x", -0.1, 0.09)
	tw.tween_property(t.flip, "position:x", 0.0, 0.06)
