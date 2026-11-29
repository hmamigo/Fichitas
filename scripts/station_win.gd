class_name StationWin
extends Node3D
## Estación de "Nivel completado": una mesa a la derecha del tablero con la misma lógica y
## estética que una materia del álbum. Arriba van la cabecera plana (trofeo, título y
## mensaje) y el botón de seguir, la única acción. Debajo, la sección del nivel: un rótulo
## plano con el nombre de la sesión, "Dominadas X de Y" y su barra, y todas las parejas
## como fichas del álbum, de dos en dos y seis por fila: boca arriba si están dominadas y
## boca abajo si no. La mesa se recorre como las listas: paneo vertical, zoom de dos dedos
## y empezando por arriba.

signal next
signal sfx(name: String)

const PPU := 96                # píxeles de diseño por unidad del mundo (texto a la vista del álbum)
static var HEAD_H := 1.9       # cabecera con mensaje corto (una línea)
static var HEAD_H_LONG := 2.7  # mensaje largo (dos o tres líneas)
const HEAD_LONG_CHARS := 32    # a partir de aquí el mensaje no entra en una línea
static var BTN_H := 0.82       # la acción principal, más baja: no compite con las fichas
const BTN_GAP := 0.26          # más aire antes de la acción principal

# Encuadre y desplazamiento: como el álbum, así la sección se recorre igual.
static var FIT_PAD_W := 0.4    # aire a los lados de la mesa al encuadrar el ancho
static var FIT_VIEW_H := 8.0   # alto mínimo que debe caber en pantalla
static var FIT_MARGIN := 1.2   # alejamiento sobre el ajuste justo (1.0 = justo)
static var PAN_PAD_X := 0.10
static var PAN_PAD_Y := 0.11   # aire arriba y abajo al recorrer (fracción del alto visible)

var tiles: Array = []          # Plaque: solo el botón de seguir
var pairs: Array = []          # AlbumTile: todas las parejas del nivel
var labels: Array = []         # FlatLabel: la cabecera y el rótulo de la sección
var title: String = ""
var pairs_total: int = 0       # parejas del nivel (dos fichas cada una)
var dom_count: int = 0         # parejas dominadas: van boca arriba
var _table: Node3D
var _height: float = 0.0
var _shared: Dictionary = {}

## `data`: {title, msg, button, name, icon, color, ink, pairs}; cada `pairs[i]` es
## {a, b, stage}. Las parejas con `stage` 2 están dominadas y van boca arriba.
func build(data: Dictionary) -> void:
	clear()
	title = str(data.get("title", ""))
	var prs: Array = data.get("pairs", [])
	pairs_total = prs.size()
	for d in prs:
		if int((d as Dictionary).get("stage", 0)) == 2:
			dom_count += 1
	# La cuadrícula es la de una materia del álbum: seis fichas (tres parejas) por fila.
	var w: float = StationAlbum.grid_width()
	var col: Color = data.get("color", Color("9cc8ff"))
	var ink: Color = data.get("ink", col.darkened(0.62))
	var msg: String = str(data.get("msg", ""))
	# La cabecera se ajusta al mensaje: con una línea no necesita el alto de tres.
	var head_h: float = HEAD_H_LONG if msg.length() > HEAD_LONG_CHARS else HEAD_H
	var rows: int = ceili(float(pairs_total * 2) / float(StationAlbum.COLS))
	var grid_h: float = float(rows) * StationAlbum.PITCH
	var sec_h: float = StationAlbum.HEAD_H + StationAlbum.HEAD_GAP + grid_h
	# Contenido de la mesa: cabecera, botón y, debajo, la sección de parejas con su rótulo.
	var content: float = head_h + BTN_GAP + BTN_H + StationAlbum.SEC_GAP + sec_h
	_height = content + 0.5
	_table = TileLook.table(self, w + 0.5, _height, col)
	var views: Array = []
	var z: float = -content * 0.5
	var w_px: int = int(w * float(PPU))
	var head_px: int = int(round(head_h * float(PPU)))
	var k: int = Cards.WIN_K
	var head := FlatLabel.new()
	head.setup(Vector2(w, head_h))
	head.position.z = z + head_h * 0.5
	add_child(head)
	head.bake(Cards.win_header(title, msg, w_px, head_px), w_px * k, head_px * k)
	head.pop_in(0.55)   # aparece cuando la cámara llega
	views.append_array(head.views())
	labels.append(head)
	z += head_h + BTN_GAP
	var pl := Plaque.new()
	pl.setup(Vector2(w, BTN_H), "next")
	pl.position.z = z + BTN_H * 0.5
	add_child(pl)
	pl.bake(Cards.win_button(str(data.get("button", "Seguir")), w_px, int(round(BTN_H * float(PPU)))),
		w_px * k, int(round(BTN_H * float(PPU))) * k)
	pl.set_selected(true, true)   # la acción principal brilla
	pl.pop_in(0.69)
	views.append_array(pl.views())
	tiles.append(pl)
	z += BTN_H + StationAlbum.SEC_GAP
	# Rótulo de la sección, igual al de una materia del álbum (nombre, dominadas y barra).
	var fw: int = int(w * float(StationAlbum.PX))
	var fh: int = int(StationAlbum.HEAD_H * float(StationAlbum.PX))
	var sec := FlatLabel.new()
	sec.setup(Vector2(w, StationAlbum.HEAD_H))
	sec.position.z = z + StationAlbum.HEAD_H * 0.5
	add_child(sec)
	sec.bake(Cards.label({"name": str(data.get("name", "")),
		"sub": "Dominadas %d de %d" % [dom_count, pairs_total],
		"icon": str(data.get("icon", "")), "color": col, "ink": ink,
		"frac": -1.0 if pairs_total == 0 else float(dom_count) / float(pairs_total)}, fw, fh), fw, fh)
	sec.pop_in(0.62)
	views.append_array(sec.views())
	labels.append(sec)
	z += StationAlbum.HEAD_H + StationAlbum.HEAD_GAP
	_build_pairs(prs, z, w, views)
	FaceTex.settle(views)

## Todas las parejas del nivel, colocadas como en una materia del álbum: las dos fichas
## juntas y más aire entre parejas. La dominada va boca arriba; la que todavía no se
## aprendió, boca abajo.
func _build_pairs(prs: Array, top: float, w: float, views: Array) -> void:
	_shared = AlbumTile.shared()
	for i in prs.size():
		var pr: Dictionary = prs[i]
		var up: bool = int(pr.get("stage", 0)) == 2
		for side in 2:
			var idx: int = i * 2 + side
			var t := AlbumTile.new()
			t.setup(_shared, pr["a"] if side == 0 else pr["b"], up, StationAlbum.PITCH, pr)
			var col: int = idx % StationAlbum.COLS
			var row: int = floori(float(idx) / float(StationAlbum.COLS))
			var cx: float = -w * 0.5 + StationAlbum.PITCH + float(col / 2) * (2.0 * StationAlbum.PITCH + StationAlbum.PAIR_GAP)
			var x: float = cx + (float(col % 2) - 0.5) * StationAlbum.PITCH
			t.position = Vector3(x, AlbumTile.REST, top + (float(row) + 0.5) * StationAlbum.PITCH)
			add_child(t)
			t.pop_in(0.65 + minf(0.02 * float(idx), 0.55))
			pairs.append(t)

func clear() -> void:
	for t in tiles:
		(t as Node).queue_free()
	tiles.clear()
	for p in pairs:
		(p as Node).queue_free()
	pairs.clear()
	for l in labels:
		(l as Node).queue_free()
	labels.clear()
	if _table != null:
		_table.queue_free()
		_table = null
	_height = 0.0
	title = ""
	pairs_total = 0
	dom_count = 0

## Distancia de cámara para que quepa el ancho de la mesa (como en el álbum).
func fit_distance() -> float:
	var need := Vector2(StationAlbum.grid_width() + FIT_PAD_W, FIT_VIEW_H)
	return CamView.distance_for(get_viewport(), need) * FIT_MARGIN

## Cuánto se puede desplazar la cámara sin perder de vista la mesa (solo al acercar).
func pan_bounds(dist: float) -> Vector2:
	if _height <= 0.0:
		return Vector2.ZERO
	var view: Vector2 = CamView.visible_size(get_viewport(), dist)
	var w: float = StationAlbum.grid_width() + 0.5
	var h: float = _height + 0.5
	var extra: float = view.y * PAN_PAD_Y
	return Vector2(maxf((w - view.x) * 0.5 + PAN_PAD_X, 0.0),
		maxf((h - view.y) * 0.5 + extra, 0.0))

## Desplazamiento inicial: empezar por arriba (la cabecera y el botón a la vista).
func initial_z(dist: float) -> float:
	return -pan_bounds(dist).y

## Zona libre del suelo bajo la mesa, en coordenadas del mundo.
func clear_rect() -> Rect2:
	if _height <= 0.0:
		return Rect2()
	var w: float = StationAlbum.grid_width() + 0.7
	var h: float = _height + 0.7
	return Rect2(global_position.x - w * 0.5, global_position.z - h * 0.5, w, h)

func tap(pos: Vector2, cam: Camera3D) -> void:
	var p: Plaque = Pick3D.plaque(tiles, cam, pos)
	if p != null and p.key == "next":
		p.press()
		sfx.emit("tap")
		next.emit()
