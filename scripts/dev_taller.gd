extends Node
## Taller de desarrollo: el mundo real con contenido de mentira y un panel de perillas
## para ajustar el encuadre, el tamaño de las mesas y el suelo sin exportar el juego.
##
## Abrir con el editor (F6 sobre esta escena) o por consola:
##   godot --path . scenes/dev_taller.tscn
## No forma parte del juego: el panel solo existe en compilaciones de desarrollo y
## `main.tscn` no lo referencia.
##
## Los valores se guardan en `user://tuning.json` y el botón "Imprimir valores" deja en
## la consola el bloque listo para pegar en el código.

const SAVE_PATH := "user://tuning.json"
const PANEL_W := 560.0   # ancho de la columna de ajustes (a la derecha)
const VIEW_ASPECT := 960.0 / 1707.0   # proporción del juego en el celular (project.godot)
const WINDOW_MIN := Vector2i(1500, 950)
const UI_SCALE := 0.6   # tamaño de textos y controles del panel (1.0 = píxeles reales de la PC)
const GROUP_NAMES := {"cam": "Cámara", "layout": "Mesas y losetas", "floor": "Suelo de cubos"}

var board: Board
var audio: GameAudio
var packs: Array = []
var _station: String = "menu"
var _rows: Array = []            # {knob, slider, value}
var _defaults: Dictionary = {}   # key -> valor de fábrica
var _game_pairs: Array = []
var _panel: PanelContainer
var _layer: CanvasLayer
var _hbox: HBoxContainer
var _apply_timer: Timer
var _save_timer: Timer
var _pending: Dictionary = {}    # "layout"/"floor" -> true

func _ready() -> void:
	if not OS.is_debug_build():
		push_error("El taller de ajuste solo corre en compilaciones de desarrollo.")
		return
	audio = GameAudio.new()
	add_child(audio)
	packs = Packs.load_all()
	_game_pairs = _pack_pairs(0, 6)
	_setup_window()
	_build_view()
	board.sfx.connect(func(name: String) -> void: audio.play(name))
	_build_panel()
	_load_saved()
	_go(_start_station())

## Estación inicial: `--station=album` en la línea de comandos (por omisión, el menú).
func _start_station() -> String:
	var want: String = "menu"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--station="):
			want = arg.substr(10)
	if want in ["menu", "cats", "subjects", "themes", "mode", "game", "album", "help", "win"]:
		return want
	return "menu"

# ---------- Contenido de mentira ----------

func _pack_pairs(index: int, n: int) -> Array:
	var out: Array = []
	if packs.is_empty():
		return out
	var p: Dictionary = packs[index % packs.size()]
	var prs: Array = p["pairs"]
	for i in mini(n, prs.size()):
		var pr: Dictionary = prs[i]
		out.append({"id": pr["id"], "a": pr["a"], "b": pr["b"], "fact": str(pr.get("fact", ""))})
	return out

## Tarjetas de Materias: una cabecera por categoría y una tarjeta por materia, como `main`.
func _subject_cards() -> Array:
	var cards: Array = []
	for c in Packs.CATEGORIES:
		var subs: Array = []
		for p in packs:
			if str(p.get("category", Packs.DEFAULT_CATEGORY)) == str(c["id"]):
				subs.append(p)
		if subs.is_empty():
			continue
		cards.append({"id": "hdr:" + str(c["id"]), "header": true, "name": c["name"],
			"sub": c["sub"], "icon": c["icon"], "color": c["color"], "ink": c["ink"],
			"frame": c["frame"]})
		for p in subs:
			var total: int = (p["pairs"] as Array).size()
			cards.append({"id": p["id"], "name": p["name"], "icon": UiTheme.pack_icon(p["id"]),
				"sub": "Nivel 2 de 4", "sub2": "Dominadas 3 de %d" % total,
				"frac": 0.45, "color": UiTheme.pack_color(p["id"])})
	return cards

## Álbum: dos materias alcanzan para ver la mesa corta y la larga.
func _album_data() -> Array:
	var data: Array = []
	for i in mini(2, packs.size()):
		var p: Dictionary = packs[i]
		var prs: Array = []
		var k: int = 0
		for pr in p["pairs"]:
			prs.append({"id": pr["id"], "a": pr["a"], "b": pr["b"],
				"fact": str(pr.get("fact", "")), "stage": 2 if k % 3 != 0 else 0})
			k += 1
		data.append({"id": p["id"], "name": p["name"], "icon": UiTheme.pack_icon(p["id"]),
			"color": UiTheme.pack_color(p["id"]),
			"category": str(p.get("category", Packs.DEFAULT_CATEGORY)),
			"locked": false, "pairs": prs})
	return data

func _win_data() -> Dictionary:
	# Diez parejas (más de una fila del álbum) con un tercio dominadas: así se ve la
	# cuadrícula completa y la mezcla de fichas boca arriba y boca abajo.
	var prs: Array = []
	if not packs.is_empty():
		var all: Array = packs[0]["pairs"]
		for i in mini(10, all.size()):
			prs.append({"a": all[i]["a"], "b": all[i]["b"], "stage": 2 if i % 3 != 0 else 0})
	return {"title": "¡Nivel completado!", "msg": "Sumaste un nivel. ¡Seguí así!",
		"button": "Siguiente nivel", "name": "Matemáticas", "icon": "cuaderno",
		"color": Color("9cc8ff"), "ink": Color("1f5fa8"), "pairs": prs}

# ---------- Estaciones ----------

func _go(name: String) -> void:
	_station = name
	match name:
		"menu":
			board.build_menu(3)
		"cats":
			board.build_cats(_subject_cards())
		"subjects":
			board.build_subjects(_subject_cards())
		"themes":
			board.build_themes(_subject_cards())
		"mode":
			board.build_mode("mem", {"name": "¿Cómo quieres jugar?",
				"sub": "Matemáticas · Nivel 2", "icon": "juego",
				"color": Color("9cc8ff"), "ink": Color("1f5fa8")})
		"game":
			board.mode = "mem"
			board.set_title({"name": "Matemáticas", "sub": "Nivel 2 · Memoria · 1 de 6",
				"icon": "cuaderno", "color": Color("9cc8ff"), "ink": Color("1f5fa8")})
			board.start(_game_pairs)
		"album":
			board.build_album(_album_data())
		"help":
			board.build_help(_game_pairs)
		"win":
			board.build_win(_win_data())
	board.fly_to_station(name, 0.0)
	board.refresh_floor()

## Vuelve a construir la estación visible con los valores de ajuste actuales.
func _rebuild() -> void:
	if board == null:
		return
	_go(_station)

# ---------- Aplicar cambios ----------

func _on_knob(knob: Dictionary, value: float, value_label: Label, save: bool = true) -> void:
	value_label.text = _fmt(value)
	(knob["set"] as Callable).call(value)
	# Al arrastrar se guarda solo; al cargar el archivo, no hace falta reescribirlo.
	if save:
		_save_timer.start()
	# El grupo de la perilla decide qué hay que refrescar: "cam", "layout", "floor" o "luz".
	var apply: String = str(knob.get("group", "cam"))
	if apply == "cam":
		return
	_pending[apply] = true
	_apply_timer.start()

func _flush() -> void:
	if _pending.has("luz"):
		_pending.erase("luz")
		if board != null:
			board.apply_lighting()
	if _pending.has("floor"):
		_pending.erase("floor")
		if board != null and board.floor_cubes != null:
			board.floor_cubes.refresh()
			board.sync_ground_planes()
	if _pending.has("layout"):
		_pending.erase("layout")
		_rebuild()

# ---------- Guardar y cargar ----------

func _save() -> void:
	var d: Dictionary = {}
	for r in _rows:
		d[str((r["knob"] as Dictionary)["key"])] = float((r["slider"] as HSlider).value)
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d, "\t"))
	f.close()

func _load_saved() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	for r in _rows:
		var key: String = str((r["knob"] as Dictionary)["key"])
		if (parsed as Dictionary).has(key):
			_apply_row(r, float((parsed as Dictionary)[key]))

## Aplica un valor a una fila aunque venga de código (arrastrar ya emite `value_changed`).
## No guarda: cargar el archivo no debe reescribirlo.
func _apply_row(r: Dictionary, v: float) -> void:
	(r["slider"] as HSlider).set_value_no_signal(v)
	_on_knob(r["knob"], v, r["value"] as Label, false)

## Deja en consola (y en el portapapeles) las declaraciones listas para pegar, agrupadas
## por archivo. `static var TILT := 0.35` reemplaza la línea del valor en `board.gd`.
func _print_values() -> void:
	var groups: Dictionary = {}   # script -> líneas
	var order: Array = []
	for r in _rows:
		var k: Dictionary = r["knob"]
		var key: String = str(k["key"])
		var path: String = DevKnobs.script_path(key)
		if not groups.has(path):
			groups[path] = []
			order.append(path)
		(groups[path] as Array).append("static var %s := %s" % [key.get_slice(".", 1),
			_fmt(float((r["slider"] as HSlider).value))])
	var lines: Array = ["# Taller de ajuste — valores actuales"]
	for path in order:
		lines.append("")
		lines.append("# " + str(path).get_file())
		lines.append_array(groups[path])
	var text: String = "\n".join(lines)
	print(text)
	DisplayServer.clipboard_set(text)

func _reset() -> void:
	for r in _rows:
		var key: String = str((r["knob"] as Dictionary)["key"])
		_apply_row(r, float(_defaults.get(key, (r["slider"] as HSlider).value)))
	_save()

# ---------- Ventana y vista ----------

## La interfaz del taller usa píxeles reales de la PC (sin el estiramiento del juego) y la
## ventana tiene lugar para la vista vertical más la columna de ajustes.
func _setup_window() -> void:
	var w: Window = get_window()
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var screen: Vector2i = DisplayServer.screen_get_size()
	var want := Vector2i(mini(WINDOW_MIN.x, screen.x - 40), mini(WINDOW_MIN.y, screen.y - 80))
	if w.size.x < want.x or w.size.y < want.y:
		w.size = want
		w.move_to_center()

## Mundo 3D en un SubViewport con la proporción del celular, a la izquierda; el panel de
## ajustes va a su lado en vez de tapar el juego.
func _build_view() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 10
	add_child(_layer)
	_hbox = HBoxContainer.new()
	_hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hbox.add_theme_constant_override("separation", 0)
	_layer.add_child(_hbox)
	RenderingServer.set_default_clear_color(Color(0.05, 0.06, 0.09))   # franjas a los lados de la vista
	var aspect := AspectRatioContainer.new()
	aspect.ratio = VIEW_ASPECT
	aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	aspect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aspect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hbox.add_child(aspect)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	aspect.add_child(svc)
	var svp := SubViewport.new()
	svp.handle_input_locally = true
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(svp)
	board = Board.new()
	svp.add_child(board)

# ---------- Panel ----------

func _build_panel() -> void:
	_apply_timer = Timer.new()
	_apply_timer.one_shot = true
	_apply_timer.wait_time = 0.12
	_apply_timer.timeout.connect(_flush)
	add_child(_apply_timer)
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.6
	_save_timer.timeout.connect(_save)
	add_child(_save_timer)

	var toggle := Button.new()
	toggle.text = "Ajustes"
	toggle.position = Vector2(8, 8)
	toggle.custom_minimum_size = Vector2(_u(150), _u(64))
	toggle.add_theme_font_size_override("font_size", _u(26))
	toggle.pressed.connect(func() -> void: _panel.visible = not _panel.visible)
	_layer.add_child(toggle)

	_panel = PanelContainer.new()
	# Columna a la derecha, fuera de la vista del juego (ver `_build_view`)
	_panel.custom_minimum_size = Vector2(PANEL_W, 0.0)
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.07, 0.09, 0.13, 0.94)
	ps.border_color = Color(0.35, 0.47, 0.62, 0.9)
	ps.border_width_left = 2
	ps.corner_radius_top_left = 18
	ps.corner_radius_bottom_left = 18
	ps.content_margin_left = 4
	ps.content_margin_right = 4
	ps.content_margin_top = 4
	_panel.add_theme_stylebox_override("panel", ps)
	_hbox.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	_panel.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	margin.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "Taller de ajuste"
	title.add_theme_font_size_override("font_size", _u(32))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.text = "Cerrar"
	close.pressed.connect(func() -> void: _panel.visible = false)
	head.add_child(close)

	var stations := HFlowContainer.new()
	stations.add_theme_constant_override("h_separation", 6)
	stations.add_theme_constant_override("v_separation", 4)
	col.add_child(stations)
	for e in [["menu", "Menú"], ["cats", "Categorías"], ["subjects", "Materias"], ["themes", "Temas"],
			["mode", "Modo"], ["game", "Tablero"], ["album", "Álbum"],
			["help", "Ayuda"], ["win", "Victoria"]]:
		var b := Button.new()
		b.text = str(e[1])
		b.add_theme_font_size_override("font_size", _u(24))
		var target: String = str(e[0])
		b.pressed.connect(func() -> void: _go(target))
		stations.add_child(b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)

	var knobs: Array = DevKnobs.all()
	var last: String = ""
	for knob in knobs:
		var k: Dictionary = knob
		var g: String = str(k["group"])
		if g != last:
			last = g
			var gh := Label.new()
			gh.text = str(GROUP_NAMES.get(g, g))
			gh.add_theme_font_size_override("font_size", _u(30))
			gh.add_theme_color_override("font_color", Color("1f5fa8"))
			list.add_child(gh)
		var line := HBoxContainer.new()
		list.add_child(line)
		var name_label := Label.new()
		name_label.text = str(k["label"])
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_font_size_override("font_size", _u(24))
		line.add_child(name_label)
		var value_label := Label.new()
		value_label.text = _fmt(float((k["get"] as Callable).call()))
		value_label.custom_minimum_size = Vector2(_u(90), 0)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_label.add_theme_font_size_override("font_size", _u(24))
		line.add_child(value_label)
		# La expresión tal cual está en el código: con eso se busca el valor en el archivo.
		var key_label := Label.new()
		key_label.text = str(k["key"])
		key_label.add_theme_font_size_override("font_size", _u(18))
		key_label.add_theme_color_override("font_color", Color(0.58, 0.74, 0.92))
		key_label.tooltip_text = "Buscar «%s» en scripts/." % str(k["key"])
		list.add_child(key_label)

		var slider := HSlider.new()
		slider.min_value = float(k["min"])
		slider.max_value = float(k["max"])
		slider.step = float(k["step"])
		slider.value = float((k["get"] as Callable).call())
		slider.custom_minimum_size = Vector2(0, _u(56))
		list.add_child(slider)
		_defaults[str(k["key"])] = slider.value
		var vl: Label = value_label
		slider.value_changed.connect(func(v: float) -> void: _on_knob(k, v, vl))
		slider.drag_ended.connect(func(_changed: bool) -> void: _flush())
		_rows.append({"knob": k, "slider": slider, "value": value_label})

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	col.add_child(actions)
	var print_btn := Button.new()
	print_btn.text = "Imprimir valores"
	print_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	print_btn.pressed.connect(_print_values)
	actions.add_child(print_btn)
	var reset_btn := Button.new()
	reset_btn.text = "Restablecer"
	reset_btn.pressed.connect(_reset)
	actions.add_child(reset_btn)

## Escala un tamaño de diseño (pensado para el celular) al de la PC.
func _u(v: float) -> int:
	return maxi(1, roundi(v * UI_SCALE))

func _fmt(v: float) -> String:
	return String.num(v, 2)
