# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

class_name StationAlbum
extends Station
## Mesas del álbum: una mesa por categoría (Peques, Exploradores, Nerds), como en Materias,
## cada una con su rótulo plano arriba y el marco de su color. Dentro de cada mesa va una
## sección por materia (rótulo plano con nombre, dominadas y barra) y las parejas como fichas
## iguales a las del juego, de dos en dos: boca arriba si están dominadas, boca abajo si no.
## Se recorre con la cámara (paneo vertical), igual que la mesa de materias.

signal opened(pair: Dictionary)   # tocó una pareja dominada: {id, a, b, fact, stage, subject}
signal hint(text: String)         # tocó una pareja todavía no dominada

const COLS := 4                  # fichas por fila (2 parejas)
static var PITCH := 1.41         # casilla de cada ficha en el mundo: con 4 columnas mantiene el ancho de la mesa
static var PAIR_GAP := 0.26      # aire extra entre parejas: dentro de la pareja van juntas
static var TITLE_H := 1.0        # rótulo plano "Álbum" arriba de las mesas (no se toca)
static var CAT_HEAD_H := 1.3     # rótulo plano de la categoría (no se toca)
static var HEAD_H := 1.2         # alto de la cabecera de cada materia
static var HEAD_GAP := 0.22      # aire entre la cabecera y sus fichas
static var SEC_GAP := 0.5        # aire entre secciones
const PX := 133                  # píxeles de la cara horneada por unidad del mundo

# Encuadre de la cámara: la distancia es la misma que en todas las estaciones (`CamView.VIEW_DIST`).
static var PAN_PAD_X := 0.10
static var PAN_PAD_Y := 0.11     # aire arriba y abajo al recorrer (fracción del alto visible)

var tiles: Array = []            # AlbumTile
var _heads: Array = []           # FlatLabel (planos: no se tocan)
var _tables: Array = []          # mesas: la del título y una por categoría
var _height: float = 0.0         # alto total de las mesas (sin marco)
var _shared: Dictionary = {}
var _with_cat_head: bool = true   # si cada mesa de categoría lleva su cabecera

## `data`: Array de {id, name, icon, color, category, locked, pairs: [{id, a, b, fact, stage}]}.
## `with_category`: con cabecera de categoría sobre sus materias (varias materias en una mesa) o sin ella
## (la vista de un solo paquete del álbum jerárquico).
func build(data: Array, with_category: bool = true) -> void:
	clear()
	_with_cat_head = with_category
	if data.is_empty():
		return
	_shared = AlbumTile.shared()
	var w: float = _width()
	# Agrupa por categoría en el orden de Materias (Peques, Exploradores, Nerds)
	var cats: Array = []
	for c in Packs.CATEGORIES:
		var subs: Array = []
		for d in data:
			if str((d as Dictionary).get("category", Packs.DEFAULT_CATEGORY)) == str(c["id"]):
				subs.append(d)
		if not subs.is_empty():
			cats.append({"cat": c, "subs": subs})
	var heights: Array = []
	var total: float = TITLE_H + 0.5
	if not cats.is_empty():
		total += TileLook.TABLE_GAP
	for e in cats:
		var th: float = _cat_height(e["subs"])
		heights.append(th)
		total += th + 0.5
	total += TileLook.TABLE_GAP * float(maxi(cats.size() - 1, 0))
	_height = total
	var views: Array = []
	var z: float = -total * 0.5
	var order: int = 0
	var fw: int = int(w * float(PX))
	var fh: int = int(HEAD_H * float(PX))
	var fh_cat: int = int(CAT_HEAD_H * float(PX))
	# Rótulo "Álbum" en su propia mesa, arriba de las categorías
	var tt: Node3D = TileLook.table(self, w + 0.5, TITLE_H + 0.5)
	tt.position.z = z + (TITLE_H + 0.5) * 0.5
	_tables.append(tt)
	var title := FlatLabel.make(self, Vector2(w, TITLE_H), {"name": "Álbum", "sub": "Completa tu colección de parejas.",
		"icon": "cuaderno", "color": Color("c9b8ff"), "ink": Color("4b3a9a")}, 0.0, PX)
	title.position.z = z + 0.25 + TITLE_H * 0.5
	views.append_array(title.views())
	_heads.append(title)
	z += TITLE_H + 0.5 + TileLook.TABLE_GAP
	for gi in cats.size():
		var c: Dictionary = cats[gi]["cat"]
		var subs: Array = cats[gi]["subs"]
		var th: float = heights[gi]
		var frame := Color(str(c["frame"]))
		var tb: Node3D = TileLook.table(self, w + 0.5, th + 0.5, frame)
		tb.position.z = z + (th + 0.5) * 0.5
		_tables.append(tb)
		var cz: float = z + 0.25
		# Cabecera de la categoría: lo dominado de todas sus materias (la vista de un solo paquete
		# no la lleva: sumaría solo ese paquete y repetiría la cifra de su propia cabecera)
		if _with_cat_head:
			# Cabecera de la categoría: lo dominado de todas sus materias
			var dom: int = 0
			var all: int = 0
			for d in subs:
				for q in ((d as Dictionary)["pairs"] as Array):
					all += 1
					if int((q as Dictionary)["stage"]) == 2:
						dom += 1
			var ch := FlatLabel.new()
			ch.setup(Vector2(w, CAT_HEAD_H))
			ch.position.z = cz + CAT_HEAD_H * 0.5
			add_child(ch)
			ch.bake(Cards.label({"name": c["name"], "sub": "Dominadas %d de %d" % [dom, all],
				"icon": c["icon"], "color": Color(str(c["color"])), "ink": Color(str(c["ink"])),
				"frac": -1.0 if all == 0 else float(dom) / float(all)}, fw, fh_cat), fw, fh_cat)
			ch.pop_in(minf(0.02 * float(order), 0.8))
			views.append_array(ch.views())
			_heads.append(ch)
			order += 1
			cz += CAT_HEAD_H + SEC_GAP
		for s in subs.size():
			var d: Dictionary = subs[s]
			var pairs: Array = d["pairs"]
			var locked: bool = bool(d.get("locked", false))
			var sdom: int = 0
			for q in pairs:
				if int((q as Dictionary)["stage"]) == 2:
					sdom += 1
			var head := FlatLabel.new()
			head.setup(Vector2(w, HEAD_H))
			head.position.z = cz + HEAD_H * 0.5
			add_child(head)
			var face_d: Dictionary = d.duplicate()
			face_d["sub"] = "No disponible" if locked else "Dominadas %d de %d" % [sdom, pairs.size()]
			face_d["frac"] = -1.0 if (locked or pairs.is_empty()) else float(sdom) / float(pairs.size())
			head.bake(Cards.label(face_d, fw, fh), fw, fh)
			head.pop_in(minf(0.02 * float(order), 0.8))
			views.append_array(head.views())
			_heads.append(head)
			cz += HEAD_H
			var rows: int = ceili(float(pairs.size() * 2) / float(COLS))
			if rows > 0:
				cz += HEAD_GAP
				for k in pairs.size():
					# Copia con el nombre de la materia, para el aviso de una pareja no dominada
					var pr: Dictionary = (pairs[k] as Dictionary).duplicate()
					pr["subject"] = str(d.get("name", ""))
					var up: bool = int(pr["stage"]) == 2
					for side in 2:
						var i: int = k * 2 + side
						var t := AlbumTile.new()
						t.setup(_shared, pr["a"] if side == 0 else pr["b"], up, PITCH, pr)
						var col: int = i % COLS
						var row: int = floori(float(i) / float(COLS))
						# Las dos fichas de una pareja quedan juntas y entre parejas hay más aire
						var cx: float = -w * 0.5 + PITCH + float(col / 2) * (2.0 * PITCH + PAIR_GAP)
						var x: float = cx + (float(col % 2) - 0.5) * PITCH
						t.position = Vector3(x, AlbumTile.REST, cz + (float(row) + 0.5) * PITCH)
						add_child(t)
						order += 1
						t.pop_in(minf(0.012 * float(order), 0.8))
						tiles.append(t)
				cz += float(rows) * PITCH
			cz += SEC_GAP
			order += 1
		z += th + 0.5
		if gi < cats.size() - 1:
			z += TileLook.TABLE_GAP
	FaceTex.settle(views)

## Alto de la mesa de una categoría: su cabecera y una sección por materia.
func _cat_height(subs: Array) -> float:
	var h: float = (CAT_HEAD_H + SEC_GAP) if _with_cat_head else 0.0
	for d in subs:
		var rows: int = ceili(float(((d as Dictionary)["pairs"] as Array).size() * 2) / float(COLS))
		h += HEAD_H + SEC_GAP
		if rows > 0:
			h += HEAD_GAP + float(rows) * PITCH
	return h

func clear() -> void:
	for t in tiles:
		(t as Node).queue_free()
	tiles.clear()
	for h in _heads:
		(h as Node).queue_free()
	_heads.clear()
	for tb in _tables:
		(tb as Node).queue_free()
	_tables.clear()
	_height = 0.0

## Ancho de una fila de fichas: el de la mesa y el de la sección de la victoria, que usa
## la misma cuadrícula (`COLS / 2` parejas por fila). Las dos mesas cambian juntas desde el taller.
static func grid_width() -> float:
	return float(COLS) * PITCH + float(COLS / 2 - 1) * PAIR_GAP

## Ancho de la mesa: las fichas de una fila más el aire extra entre parejas.
func _width() -> float:
	return grid_width()

## Cuánto se puede desplazar la cámara sin perder de vista la mesa.
func pan_bounds(dist: float) -> Vector2:
	if _height <= 0.0:
		return Vector2.ZERO
	var view: Vector2 = CamView.visible_size(get_viewport(), dist)
	var w: float = _width() + 0.5
	var h: float = _height + 0.5
	var extra: float = view.y * PAN_PAD_Y
	return Vector2(maxf((w - view.x) * 0.5 + PAN_PAD_X, 0.0), maxf((h - view.y) * 0.5 + extra, 0.0))

## Desplazamiento inicial: empezar por la primera materia (arriba de la mesa).
func initial_z(dist: float) -> float:
	return -pan_bounds(dist).y

## Zona libre del suelo bajo la mesa, en coordenadas del mundo.
func clear_rect() -> Rect2:
	if _height <= 0.0:
		return Rect2()
	var w: float = _width() + 0.7
	var h: float = _height + 0.7
	return Rect2(global_position.x - w * 0.5, global_position.z - h * 0.5, w, h)

func tap(pos: Vector2, cam: Camera3D) -> void:
	var n: Node3D = Pick3D.item(tiles, cam, pos)
	if n == null:
		return
	var t: AlbumTile = n as AlbumTile
	t.press()
	sfx.emit("tap")
	if t.mastered:
		opened.emit(t.pair)
		return
	# Las fichas boca abajo también se pueden tocar: sin este aviso parecía que el toque fallaba
	var subject: String = str(t.pair.get("subject", ""))
	if subject != "":
		hint.emit("Aún no está dominada: juégala en %s." % subject)
	else:
		hint.emit("Aún no está dominada. Juega sus parejas para descubrirla.")

## Recuerda dónde quedó la vista al salir (`Board._view_mem`).
func remembers_view() -> bool:
	return true
