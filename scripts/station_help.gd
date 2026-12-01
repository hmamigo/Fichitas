class_name StationHelp
extends Station
## Estación "¿Cómo jugar?": tres mesas apiladas a la izquierda del álbum, como Materias y
## Álbum. Cada mesa lleva su cabecera plana y el marco de su color: "¿Cómo se juega?"
## (elegir qué practicar y el modo), "Los dos modos" (Memoria y Asociación, con su demo) y
## "En la mesa" (recorrer y sumar niveles). Es solo información, así que todo va pintado
## plano (`FlatLabel`): la única acción es el botón "Atrás" de la capa 2D.

# Patrón de las losetas: se relee de `Cards` en cada `build()` para poder ajustarlo en vivo.
var CARD_W: float = Cards.TILE_W    # mismo ancho que las mesas de Materias
const PPU := 128                    # píxeles de diseño por unidad del mundo
static var SEC_HEAD_H := 1.2        # cabecera plana de cada mesa (no se toca)
static var ROW_H := 1.14            # alto de cada paso
static var GAP := 0.16              # aire entre cabecera y pasos, y entre pasos

# Encuadre y desplazamiento: los mismos valores que la mesa de Materias (`StationSubjects`),
# así la ayuda se recorre igual: vertical, con zoom de dos dedos y recordando dónde quedó.
static var FIT_PAD_W := 0.15   # aire a los lados de la mesa al encuadrar el ancho
static var FIT_VIEW_H := 4.55  # alto que debe caber
static var FIT_MARGIN := 1.6   # alejamiento sobre el ajuste justo
static var PAN_PAD_X := 0.10
static var PAN_PAD_Y := 0.11   # aire arriba y abajo al recorrer (fracción del alto visible)

static var DEMO_PITCH := 0.82     # ficha de ejemplo (igual que la victoria)
static var DEMO_TILES_H := 0.92   # alto de la fila de fichas de ejemplo
static var CAPTION_H := 0.4       # pie chico debajo de cada demo
var DEMO_H: float = DEMO_TILES_H + 0.02 + CAPTION_H
const BLUE := Color("3b82f6")

var labels: Array = []          # FlatLabel: cabeceras, pasos y pies (nada se toca)
var demos: Array = []           # AlbumTile: fichas de ejemplo animadas (tampoco se tocan)
var steps: Array = []           # pasos en orden: {name, sub, icon, color, demo?, cap?}
var _loops: Array = []          # animaciones en bucle de las demos
var _shared: Dictionary = {}
var _tables: Array = []         # una mesa por sección
var _height: float = 0.0

## Relee el patrón de losetas de `Cards` (el taller de desarrollo lo cambia en vivo).
func _sync_pattern() -> void:
	CARD_W = Cards.TILE_W
	DEMO_H = DEMO_TILES_H + 0.02 + CAPTION_H

## `pairs`: parejas {id, a, b} para las fichas de ejemplo (si faltan, se usan colores lisos).
func build(pairs: Array = []) -> void:
	clear()
	_sync_pattern()
	var sections: Array = [
		{"name": "¿Cómo se juega?", "sub": "Elegí materia y modo.", "icon": "dialogo",
			"color": Color("4a8ff5"), "ink": Color("1f5fa8"), "frame": Color("2f86d6"),
			"rows": [
				{"name": "1 · Elegí qué practicar", "sub": "Una materia, el recorrido general o el repaso.",
					"icon": "cuaderno", "color": Color("4a8ff5")},
				{"name": "2 · Elegí el modo", "sub": "Memoria o Asociación: elegí cómo buscar parejas.",
					"icon": "dialogo", "color": UiTheme.LAVENDER},
			]},
		{"name": "Los dos modos", "sub": "Memoria y Asociación.", "icon": "cerebro",
			"color": UiTheme.LAVENDER, "ink": Color("4f35a8"), "frame": Color("7656d8"),
			"rows": [
				{"name": "3 · Memoria", "sub": "Boca abajo: destapá dos y buscá la pareja.",
					"icon": "cerebro", "color": UiTheme.LAVENDER, "demo": "mem",
					"cap": "Si no coinciden se tapan; si coinciden, ¡pareja!"},
				{"name": "4 · Asociación", "sub": "A la vista: tocá una y después su pareja.",
					"icon": "dialogo", "color": UiTheme.MINT, "demo": "assoc",
					"cap": "Si no es su pareja tiembla; si acierta, ¡pareja!"},
			]},
		{"name": "En la mesa", "sub": "Recorré y sumá niveles.", "icon": "mobile_phone",
			"color": Color("f5b83d"), "ink": Color("7a4b00"), "frame": Color("d99a2b"),
			"rows": [
				{"name": "5 · Recorré la mesa", "sub": "Deslizá para ver más y pellizcá para acercar.",
					"icon": "mobile_phone", "color": Color("0ea5e9")},
				{"name": "6 · Sumá niveles", "sub": "Cada nivel trae más parejas. ¡Seguí jugando!",
					"icon": "sprout", "color": Color("f59e0b")},
			]},
	]
	var heights: Array = []
	var total: float = 0.0
	for s in sections:
		var th: float = _section_height(s["rows"])
		heights.append(th)
		total += th + 0.5
	total += TileLook.TABLE_GAP * float(maxi(sections.size() - 1, 0))
	_height = total
	_shared = AlbumTile.shared()
	var dp: Array = _demo_pairs(pairs)
	var views: Array = []
	var w: int = int(CARD_W * PPU)
	var k: int = Cards.HELP_K
	var sec_px: int = int(SEC_HEAD_H * PPU)
	var row_px: int = int(ROW_H * PPU)
	var cap_px: int = int(CAPTION_H * PPU)
	var z: float = -total * 0.5
	var order: int = 0
	for si in sections.size():
		var s: Dictionary = sections[si]
		var rows: Array = s["rows"]
		var th: float = heights[si]
		var tb: Node3D = TileLook.table(self, CARD_W + 0.5, th + 0.5, s["frame"])
		tb.position.z = z + (th + 0.5) * 0.5
		_tables.append(tb)
		var cz: float = z + 0.25
		var head := FlatLabel.new()
		head.setup(Vector2(CARD_W, SEC_HEAD_H))
		head.position.z = cz + SEC_HEAD_H * 0.5
		add_child(head)
		head.bake(Cards.label({"name": s["name"], "sub": s["sub"], "icon": s["icon"],
			"color": s["color"], "ink": s["ink"]}, w, sec_px), w, sec_px)
		head.pop_in(minf(0.04 * float(order), 0.8))
		views.append_array(head.views())
		labels.append(head)
		order += 1
		cz += SEC_HEAD_H + GAP
		for d in rows:
			steps.append(d)
			var lb := FlatLabel.new()
			lb.setup(Vector2(CARD_W, ROW_H))
			lb.position.z = cz + ROW_H * 0.5
			add_child(lb)
			lb.bake(Cards.help_row(str(d["name"]), str(d["sub"]), str(d["icon"]), d["color"], w, row_px),
				w * k, row_px * k)
			lb.pop_in(minf(0.04 * float(order), 0.8))
			views.append_array(lb.views())
			labels.append(lb)
			order += 1
			cz += ROW_H + GAP
			if d.has("demo"):
				_add_demo(str(d["demo"]), dp, cz)
				var cap := FlatLabel.new()
				cap.setup(Vector2(CARD_W, CAPTION_H))
				cap.position.z = cz + DEMO_TILES_H + 0.02 + CAPTION_H * 0.5
				add_child(cap)
				cap.bake(Cards.help_caption(str(d["cap"]), w, cap_px), w * k, cap_px * k)
				cap.pop_in(minf(0.4 + 0.05 * float(order), 0.9))
				views.append_array(cap.views())
				labels.append(cap)
				order += 1
				cz += DEMO_H + GAP
		z += th + 0.5
		if si < sections.size() - 1:
			z += TileLook.TABLE_GAP
	FaceTex.settle(views)
	_sync_loops()

## Alto de una mesa: su cabecera y sus pasos (con demo y pie si los tienen).
func _section_height(rows: Array) -> float:
	var h: float = SEC_HEAD_H + GAP
	for d in rows:
		h += ROW_H + GAP
		if (d as Dictionary).has("demo"):
			h += DEMO_H + GAP
	return h

## Dos parejas para las demos: las que pasa `main` o, si no hay, dos de colores lisos.
func _demo_pairs(pairs: Array) -> Array:
	if pairs.size() >= 2:
		return pairs.slice(0, 2)
	var out: Array = []
	for c in [[Color("ff9fcb"), Color("8ee3b0")], [Color("9cc8ff"), Color("ffd966")]]:
		out.append({"id": "d%d" % out.size(), "a": _solid(c[0]), "b": _solid(c[1])})
	return out

func _solid(c: Color) -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return ImageTexture.create_from_image(img)

## Cuatro fichas en fila y una animación en bucle que muestra cómo se juega.
## `top_z` es el borde de arriba del bloque de la demo (las fichas van en la franja de
## arriba y el pie de texto, que arma `build`, queda debajo).
func _add_demo(kind: String, dp: Array, top_z: float) -> void:
	var p0: Dictionary = dp[0]
	var p1: Dictionary = dp[1]
	var mem: bool = kind == "mem"
	var z: float = top_z + DEMO_TILES_H * 0.5
	# memoria: [a0, a1, b0, b1] boca abajo; asociación: [a0, b1, a1, b0] a la vista
	var set: Array = []
	if mem:
		set = [[p0["a"], p0], [p1["a"], p1], [p0["b"], p0], [p1["b"], p1]]
	else:
		set = [[p0["a"], p0], [p1["b"], p1], [p1["a"], p1], [p0["b"], p0]]
	var ts: Array = []
	for i in 4:
		var t := AlbumTile.new()
		t.setup(_shared, set[i][0], not mem, DEMO_PITCH, set[i][1])
		t.position = Vector3((float(i) - 1.5) * (DEMO_PITCH + 0.06), AlbumTile.REST, z)
		add_child(t)
		t.pop_in(0.3 + 0.05 * float(i))
		ts.append(t)
		demos.append(t)
	var tw := create_tween().set_loops()
	tw.tween_interval(1.2)
	if mem:
		# 1) dos fichas distintas: no es pareja, se vuelven a tapar
		tw.tween_callback(func() -> void: ts[0].ping(BLUE); ts[0].flip_to(true))
		tw.tween_interval(0.8)
		tw.tween_callback(func() -> void: ts[1].ping(BLUE); ts[1].flip_to(true))
		tw.tween_interval(1.0)
		tw.tween_callback(func() -> void: ts[0].flip_to(false); ts[1].flip_to(false))
		tw.tween_interval(0.9)
		# 2) una ficha y su pareja: acierto
		tw.tween_callback(func() -> void: ts[0].ping(BLUE); ts[0].flip_to(true))
		tw.tween_interval(0.8)
		tw.tween_callback(func() -> void: ts[2].ping(BLUE); ts[2].flip_to(true))
		tw.tween_interval(0.7)
		tw.tween_callback(func() -> void: ts[0].celebrate(); ts[2].celebrate())
		tw.tween_interval(1.6)
		tw.tween_callback(func() -> void:
			for i in [0, 2]:
				ts[i].reset_state()
				ts[i].flip_to(false))
		tw.tween_interval(0.6)
	else:
		# 1) se elige una ficha y se toca otra que no es su pareja: tiembla
		tw.tween_callback(func() -> void: ts[0].ping(BLUE); ts[0].select(true))
		tw.tween_interval(0.9)
		tw.tween_callback(func() -> void: ts[1].ping(BLUE))
		tw.tween_interval(0.3)
		tw.tween_callback(func() -> void: ts[0].select(false); ts[0].shake(); ts[1].shake())
		tw.tween_interval(1.1)
		# 2) se elige la misma ficha y su pareja: acierto
		tw.tween_callback(func() -> void: ts[0].ping(BLUE); ts[0].select(true))
		tw.tween_interval(0.9)
		tw.tween_callback(func() -> void: ts[3].ping(BLUE))
		tw.tween_interval(0.3)
		tw.tween_callback(func() -> void: ts[0].celebrate(); ts[3].celebrate())
		tw.tween_interval(1.8)
		tw.tween_callback(func() -> void: ts[0].reset_state(); ts[3].reset_state())
	_loops.append(tw)

## Las animaciones solo corren mientras la mesa se ve (no gastan nada en las demás estaciones).
func _sync_loops() -> void:
	for tw in _loops:
		if (tw as Tween).is_valid():
			if is_visible_in_tree():
				(tw as Tween).play()
			else:
				(tw as Tween).pause()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_sync_loops()

func clear() -> void:
	for tw in _loops:
		if (tw as Tween).is_valid():
			(tw as Tween).kill()
	_loops.clear()
	for t in demos:
		(t as Node).queue_free()
	demos.clear()
	for l in labels:
		(l as Node).queue_free()
	labels.clear()
	steps.clear()
	for tb in _tables:
		(tb as Node).queue_free()
	_tables.clear()
	_height = 0.0

## Distancia de cámara para que quepa el ancho de la mesa (como en Materias).
func fit_distance() -> float:
	var need := Vector2(CARD_W + FIT_PAD_W, FIT_VIEW_H)
	return CamView.distance_for(get_viewport(), need) * FIT_MARGIN

## Cuánto se puede desplazar la cámara sin perder de vista la mesa.
func pan_bounds(dist: float) -> Vector2:
	if labels.is_empty():
		return Vector2.ZERO
	var view: Vector2 = CamView.visible_size(get_viewport(), dist)
	var w: float = CARD_W + 0.5
	var h: float = _height + 0.5
	var extra: float = view.y * PAN_PAD_Y
	return Vector2(maxf((w - view.x) * 0.5 + PAN_PAD_X, 0.0), maxf((h - view.y) * 0.5 + extra, 0.0))

## Desplazamiento inicial: empezar por arriba (la cabecera).
func initial_z(dist: float) -> float:
	return -pan_bounds(dist).y

## Zona libre del suelo bajo la mesa, en coordenadas del mundo (la mesa es el origen).
func clear_rect() -> Rect2:
	if labels.is_empty():
		return Rect2()
	var w: float = CARD_W + 0.7
	var h: float = _height + 0.7
	return Rect2(global_position.x - w * 0.5, global_position.z - h * 0.5, w, h)

## Recuerda dónde quedó la vista al salir (`Board._view_mem`).
func remembers_view() -> bool:
	return true
