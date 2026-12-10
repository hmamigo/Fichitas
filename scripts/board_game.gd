# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

class_name BoardGame
extends RefCounted
## Las reglas del tablero: las fichas, los dos modos (Memoria y Asociación), las rondas de un nivel, el
## contador de parejas y la franja del título. Construye las fichas y la mesa, resuelve cada toque y
## avisa de lo que pasa por las señales de `Board` (`won`, `pair_done`, `sfx`).
##
## Consulta a `Board` (su `host`) lo que no es suyo: la estación actual, la cámara (`host.rig`), la
## lámpara cálida, los efectos (`host.fx`) y el suelo. `Board` conserva los nombres de siempre (`tiles`,
## `mode`, `start`, `_tap`...) como atajos y delegados. `CamRig` y `BoardInput` preguntan directamente
## a `Board.game`.

var mode: String = "mem"
var active: bool = false
var tiles: Array = []
var cols: int = 0
var rows: int = 0
var fit: float = 10.0   # distancia del tablero: se recalcula en `layout` con las filas del nivel
var board: Node3D       # la mesa (marco, losa y franja del título)
var lock: bool = false
var gen: int = 0        # se incrementa al empezar o cortar una partida: invalida los `await` pendientes
var revealed: Array = []
var err: Dictionary = {}
var sel: Board.Tile = null
var game_title: Dictionary = {}   # {name, sub, icon, color}: rótulo sobre la mesa del tablero ({} = sin franja)
var progress_matched: int = 0     # parejas ya emparejadas en la partida actual
var progress_total: int = 0       # parejas del nivel (0 = sin contador)
var _rounds: Array = []       # parejas de cada ronda del nivel (Levels.round_sizes)
var _round: int = 0            # ronda en curso
var _done_pairs: int = 0       # parejas de las rondas ya terminadas
var _glide: Tween              # deslizamiento de la cámara hacia la ronda nueva
var _title_label: FlatLabel    # franja del título, para actualizar el contador sin rehornear la mesa
var host: Board
var back_tex: ImageTexture
var bezel_tex: ImageTexture
var gold: StandardMaterial3D
var tile_body: ArrayMesh
var face_up: ArrayMesh
var face_down: ArrayMesh

func _init(h: Board) -> void:
	host = h
	back_tex = TileLook.back_texture()
	bezel_tex = TileLook.bezel_texture()
	gold = TileLook.gold_material(bezel_tex)
	tile_body = TileMesh.slab(0.49, 0.49, 0.16, Board.HY * 2.0, 0.03, 5, 8)
	face_up = TileMesh.face(Board.FACE, Board.HY + 0.003, true)
	face_down = TileMesh.face(Board.FACE, -Board.HY - 0.003, false)

func start(pairs: Array, pop_delay: float = 0.0) -> void:
	# El vuelo lo pide `main` antes de llamar aquí; si nadie lo hizo (pruebas), se salta.
	if host.station != "game" and host.rig.settled:
		host.fly_to_station("game", 0.0)
	host._clear_warm()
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
	stop_glide()
	var from_x: float = host.rig.cam_x
	var from_z: float = host.rig.cam_z
	var from_zoom: float = host.rig.zoom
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
	host.rig.zoom = 1.0
	host.rig.cam_x = 0.0
	layout()
	var rest: float = host.rig.game_rest_zoom()
	var top: float = -host.rig.game_bounds(fit / rest).y   # empieza por la primera fila, como las listas
	host.rig.cam_z = top
	if glide:
		# Entre rondas la cámara no salta: parte de donde estaba y se desliza a la primera fila
		host.rig.cam_x = from_x
		host.rig.cam_z = from_z
		host.rig.zoom = from_zoom
		_glide = host.create_tween().set_parallel(true)
		_glide.tween_property(host.rig, "cam_x", 0.0, Board.GLIDE_SECS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_glide.tween_property(host.rig, "cam_z", top, Board.GLIDE_SECS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_glide.tween_property(host.rig, "zoom", rest, Board.GLIDE_SECS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	elif host.rig.settled:
		# Sin vuelo en curso (pruebas, o repetir nivel ya estando en el tablero): encuadre directo.
		host.rig.zoom = rest
	else:
		# Con un vuelo en curso la cámara llega lejos y `_arrive()` hace el acercamiento como efecto.
		host.rig.zoom = 1.0
		host.rig.cam_z = 0.0
	# Cascada de entrada: con 12 fichas un paso fijo de 0,03 s es poco, pero se acota igual
	var step: float = minf(0.03, 0.75 / float(maxi(tiles.size(), 1)))
	for i in tiles.size():
		var t: Board.Tile = tiles[i]
		t.node.scale = Vector3.ONE * 0.001
		var tw := t.node.create_tween()
		tw.tween_interval(pop_delay + float(i) * step)
		tw.tween_property(t.node, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Corta el deslizamiento entre rondas (al tocar la pantalla manda el dedo, no la animación).
func stop_glide() -> void:
	if _glide != null and _glide.is_valid():
		_glide.kill()
	_glide = null

## Pasa a la ronda siguiente del mismo nivel (el contador sigue sumando parejas).
func next_round() -> void:
	_done_pairs += tiles.size() / 2
	_round += 1
	host._clear_warm()
	gen += 1
	err.clear()
	revealed.clear()
	sel = null
	lock = false
	_build_round(0.15, true)

func stop() -> void:
	stop_glide()
	host._stop_intro()
	host._clear_warm()
	gen += 1
	active = false
	host.input.ptrs.clear()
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
	host._refresh_floor()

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
		if (t as Board.Tile).matched:
			n += 1
	return _done_pairs + n / 2

## Texto del subtítulo con el contador, si la partida tiene parejas.
func title_now() -> Dictionary:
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
	var w: int = int(_title_label.size.x * float(Board.TITLE_PPU))
	var h: int = int(_title_label.size.y * float(Board.TITLE_PPU))
	_title_label.update(Cards.label(title_now(), w, h), w, h)

func title_extra() -> float:
	return Board.TITLE_H if not game_title.is_empty() else 0.0

func _clear_tiles() -> void:
	for t in tiles:
		t.node.queue_free()
	tiles.clear()

func _face_material(tex: Texture2D) -> StandardMaterial3D:
	return TileLook.face_material(tex, Board.CLEARCOAT)

func _make_tile(id: String, tex: Texture2D) -> Board.Tile:
	var t := Board.Tile.new()
	t.pair = id
	t.node = Node3D.new()
	t.flip = Node3D.new()
	t.node.add_child(t.flip)
	host.add_child(t.node)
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

func layout() -> void:
	var n: int = tiles.size()
	if n == 0:
		return
	cols = mini(2, n)   # como mucho 2 columnas: fichas grandes y desplazamiento solo vertical
	rows = ceili(float(n) / float(cols))
	for i in n:
		var row: int = floori(float(i) / float(cols))
		var in_row: int = cols if row < rows - 1 else n - cols * (rows - 1)
		var col: int = i % cols
		var tl: Board.Tile = tiles[i]
		tl.home = Vector3((float(col) - float(in_row - 1) * 0.5) * Board.ST, Board.MATCH_Y if tl.matched else Board.REST_Y, (float(row) - float(rows - 1) * 0.5) * Board.ST)
		tl.node.position = tl.home
	_build_board()
	# El tablero usa la misma distancia que las estaciones (`_pose()` la divide por el zoom).
	fit = CamView.VIEW_DIST
	# El degradado del suelo se ajusta a lo que ve la cámara en este nivel
	if host.ground_mesh != null:
		host.ground_mesh.size = Vector2.ONE * (fit * 0.92)
	if host.floor_cubes != null:
		host._refresh_floor()

func _build_board() -> void:
	if board != null:
		board.queue_free()
	board = Node3D.new()
	host.add_child(board)
	var w: float = float(cols) * Board.ST + 0.5
	var h: float = float(rows) * Board.ST + 0.5
	var extra: float = title_extra()
	# Con título, la mesa crece hacia arriba (−z) y el rótulo ocupa esa franja
	var tb: Node3D = TileLook.table(board, w, h + extra)
	tb.position.z = -extra * 0.5
	_title_label = null
	if extra > 0.0:
		var tw: float = float(cols) * Board.ST
		var lb := FlatLabel.make(board, Vector2(tw, extra), title_now(), 0.0, Board.TITLE_PPU)
		lb.position.z = -(float(rows) * Board.ST * 0.5 + 0.25 + extra * 0.5)
		FaceTex.settle(lb.views())
		_title_label = lb

func tile_at(pos: Vector2) -> Board.Tile:
	var g: Vector3 = host._ground_point(pos)
	for t in tiles:
		if absf(g.x - t.home.x) <= 0.5 and absf(g.z - t.home.z) <= 0.5:
			return t
	return null

func tap(t: Board.Tile) -> void:
	host._focus_warm(Vector3(t.home.x, 0.0, t.home.z))
	if mode == "assoc":
		_tap_assoc(t)
	else:
		_tap_mem(t)

func _partner(t: Board.Tile) -> Board.Tile:
	for o in tiles:
		if o != t and o.pair == t.pair:
			return o
	return null

func _tap_mem(t: Board.Tile) -> void:
	if lock or t.up or t.matched:
		return
	t.seen = true
	_flip(t, true)
	host.sfx.emit("flip")
	revealed.append(t)
	if revealed.size() < 2:
		return
	lock = true
	var g: int = gen
	await host.get_tree().create_timer(0.45).timeout
	if g != gen:
		return
	var a: Board.Tile = revealed[0]
	var b: Board.Tile = revealed[1]
	revealed.clear()
	if a.pair == b.pair:
		resolve_ok(a, b)
		lock = false
	else:
		var pa: Board.Tile = _partner(a)
		if pa != null and pa.seen:
			err[a.pair] = true  # la pareja de la primera ya se había visto: error de memoria
		host.sfx.emit("err")
		await host.get_tree().create_timer(0.55).timeout
		if g != gen:
			return
		_flip(a, false)
		_flip(b, false)
		await host.get_tree().create_timer(0.35).timeout
		if g != gen:
			return
		lock = false

func _tap_assoc(t: Board.Tile) -> void:
	if t.matched or lock:
		return
	if sel == null:
		host.sfx.emit("flip")
		sel = t
		_lift(t, 0.3)
		host.fx.glow(t, Color("3b82f6"), 0.55)
		TileLook.sheen(host, t.face_mat)
		return
	var a: Board.Tile = sel
	sel = null
	unsel(a)
	if a != t:
		_resolve_assoc(a, t)

func _resolve_assoc(a: Board.Tile, b: Board.Tile) -> void:
	if a.pair == b.pair:
		resolve_ok(a, b)
	else:
		err[a.pair] = true  # error de la ficha elegida primero
		host.sfx.emit("err")
		host.fx.shake(a)
		host.fx.shake(b)

func resolve_ok(a: Board.Tile, b: Board.Tile) -> void:
	host._focus_warm(Vector3((a.home.x + b.home.x) * 0.5, 0.0, (a.home.z + b.home.z) * 0.5))
	host.fx.unglow(a)
	host.fx.unglow(b)
	_match(a)
	_match(b)
	host.fx.sparks(a)
	host.fx.sparks(b)
	host.sfx.emit("ok")
	host.pair_done.emit(a.pair, not err.has(a.pair))
	_check_win()

func _match(t: Board.Tile) -> void:
	t.matched = true
	t.home.y = Board.MATCH_Y
	# Resuelta: bisel verde, imagen atenuada, un poco translúcida y ficha hundida
	t.body_mat.emission_enabled = false
	var body := Color("5ac489")
	body.a = Board.MATCH_ALPHA
	t.body_mat.albedo_color = body
	t.body_mat.roughness = 0.38
	t.face_mat.albedo_color = Color(0.70, 0.80, 0.74, Board.MATCH_ALPHA)
	t.back_mat.albedo_color = Color(0.70, 0.80, 0.74, Board.MATCH_ALPHA)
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
	tw.tween_property(t.node, "position:y", Board.MATCH_Y, 0.1)
	tw.parallel().tween_property(t.node, "scale", Vector3.ONE * 1.12, 0.12)
	tw.tween_property(t.node, "scale", Vector3.ONE * 0.95, 0.18)
	host.fx.flash(t, Color(1.0, 0.94, 0.66, 1.0))

func _check_win() -> void:
	for t in tiles:
		if not t.matched:
			return
	var g: int = gen
	lock = true
	var last: bool = _round >= _rounds.size() - 1
	for i in tiles.size():
		var t: Board.Tile = tiles[i]
		var tw := t.node.create_tween()
		tw.tween_interval(0.4 + i * 0.05)
		tw.tween_property(t.node, "position:y", 0.45, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(host.fx.sparks.bind(t))  # estallido de estrellas en lo alto del salto
		tw.tween_property(t.node, "position:y", Board.MATCH_Y, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await host.get_tree().create_timer(1.1 + tiles.size() * 0.05).timeout
	if g != gen or not active:
		return
	if last:
		host.sfx.emit("win")
		host.won.emit()
	else:
		next_round()

func _flip(t: Board.Tile, up: bool) -> void:
	t.up = up
	# El brillo va en la cara que queda a la vista al terminar el giro.
	TileLook.sheen(host, t.face_mat if up else t.back_mat)
	TileLook.rim(host, t.body_mat)
	var tw := t.node.create_tween()
	tw.tween_property(t.flip, "rotation:z", 0.0 if up else PI, 0.33).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var hop := t.node.create_tween()
	hop.tween_property(t.node, "position:y", 0.5, 0.165).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	hop.tween_property(t.node, "position:y", Board.REST_Y, 0.165).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

func _lift(t: Board.Tile, y: float) -> void:
	var tw := t.node.create_tween()
	tw.tween_property(t.node, "position:y", y, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func unsel(t: Board.Tile) -> void:
	_lift(t, Board.MATCH_Y if t.matched else Board.REST_Y)
	host.fx.unglow(t)
