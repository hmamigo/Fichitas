# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

extends Node
## Taller de desarrollo: el mundo real con contenido de mentira y un panel de perillas
## para ajustar el encuadre, el tamaño de las mesas y el suelo sin exportar el juego.
##
## Abrir con el editor (F6 sobre esta escena) o por consola:
##   godot --path . scenes/dev_taller.tscn
## No forma parte del juego: el panel solo existe en compilaciones de desarrollo y
## `main.tscn` no lo referencia.
##
## Los valores se guardan en `user://tuning.json` y el botón "Imprimir cambios" deja en
## la consola (y en el portapapeles) solo lo que se apartó de fábrica, listo para pegar.
## El valor de cada perilla también se puede escribir a mano y "↺" vuelve una sola a fábrica.

const SAVE_PATH := "user://tuning.json"
const PANEL_W := 560.0   # ancho de la columna de ajustes (a la derecha)
const VIEW_ASPECT := 960.0 / 1707.0   # proporción del juego en el celular (project.godot)
const WINDOW_MIN := Vector2i(1500, 950)
const UI_SCALE := 0.6   # tamaño de textos y controles del panel (1.0 = píxeles reales de la PC)
const GROUP_NAMES := {"cam": "Cámara", "layout": "Mesas y losetas", "luz": "Luz de noche",
	"floor": "Suelo de cubos"}
const INK := Color(0.86, 0.92, 1.0)        # texto de una perilla en su valor de fábrica
const INK_MOD := Color("ffd27a")           # perilla fuera de fábrica
const DIM_ALPHA := 0.38                    # perilla que no es de la estación visible
## Scripts que solo afectan a algunas estaciones: el panel atenúa sus perillas cuando la
## estación visible no es una de ellas. `Board`, `CamView`, `Cards`, `TileLook`, etc. son
## globales y nunca se atenúan.
const STATION_SCRIPTS := {
	"StationMenu": ["menu"],
	"StationSubjects": ["cats", "subjects", "themes"],
	"StationMode": ["mode"],
	"StationAlbum": ["album", "win"],
	"StationWin": ["win"],
	"StationHelp": ["help"],
	"StationAbout": ["about"],
}
## Perillas de `layout` que no necesitan reconstruir la estación: el tablero solo se re-encuadra.
const LIVE_LAYOUT := ["Board.GAME_VIEW_DIST"]
## Estaciones del taller, en el orden del panel. También se usan para el botón de repetir vuelo.
const STATIONS := [["menu", "Menú"], ["cats", "Categorías"], ["subjects", "Materias"],
	["themes", "Temas"], ["mode", "Modo"], ["game", "Tablero"], ["album", "Álbum"],
	["help", "Ayuda"], ["about", "Acerca de"], ["win", "Victoria"]]
const FLY_SECS := 0.9     # duración del vuelo entre estaciones, como `main` (0,85–0,95 s)
## Tamaños de partida para ver una ronda (6), el paso entre rondas (14) y un nivel largo (24).
const PAIR_CHOICES := [6, 14, 24]
const MEASURE_SECS := 5.0     # duración de "Medir": suficiente para que el promedio se estabilice
const HUD_REFRESH := 0.25     # cada cuánto se refresca el HUD (no en cada cuadro)

var board: Board
var audio: GameAudio
var packs: Array = []
var _station: String = "menu"
var _prev_station: String = ""   # de dónde se llegó: el botón "Repetir vuelo" repite ese tramo
var _pair_count: int = 6
var _rows: Array = []            # {knob, slider, value, name, reset}
var _defaults: Dictionary = {}   # key -> valor de fábrica
var _game_pairs: Array = []
var _panel: PanelContainer
var _layer: CanvasLayer
var _hbox: HBoxContainer
var _apply_timer: Timer
var _save_timer: Timer
var _pending: Dictionary = {}    # "layout"/"floor" -> true
var _dragging: bool = false      # un slider se está arrastrando: aplicar recién al soltar
var _saved_note: HBoxContainer
var _saved_label: Label
var _confirm: ConfirmationDialog
var _flight_btn: Button
var _round_btn: Button
var _search: LineEdit
var _hint: Label
var _group_headers: Dictionary = {}   # grupo -> botón de la cabecera
var _collapsed: Dictionary = {}       # grupo -> true si está plegado
var _live_dirty: bool = false         # una perilla "live" cambió y hay que re-encuadrar al soltar
var _hud_label: Label
var _measure_btn: Button
var _mobile_check: CheckButton
var _frame_ms: float = 0.0
var _live_max: float = 0.0
var _hud_clock: float = 0.0
var _measuring: bool = false
var _measure_time: float = 0.0
var _samples: Array[float] = []
var _draw_sum: int = 0
var _draw_n: int = 0
var _result: String = ""
var _mobile_profile: bool = false
var _desktop_msaa: int = 0

func _ready() -> void:
	if not OS.is_debug_build():
		push_error("El taller de ajuste solo corre en compilaciones de desarrollo.")
		return
	audio = GameAudio.new()
	add_child(audio)
	packs = Packs.load_all()
	_game_pairs = _pairs_from_packs(_pair_count)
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
	for e in STATIONS:
		if str(e[0]) == want:
			return want
	return "menu"

# ---------- Contenido de mentira ----------

## Parejas de mentira para la partida: recorre los paquetes en orden y corta en `n`.
## Los ids ya vienen con el paquete como prefijo (`Packs`), así no se cruzan entre materias.
func _pairs_from_packs(n: int) -> Array:
	var out: Array = []
	for p in packs:
		for pr in p["pairs"]:
			out.append({"id": pr["id"], "a": pr["a"], "b": pr["b"],
				"fact": str(pr.get("fact", ""))})
			if out.size() >= n:
				return out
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

## Va a una estación. Con `secs > 0` vuela de verdad (para ver arco, inclinación y acercamiento);
## con 0 salta directo, como antes. En el tablero el vuelo va antes de repartir las fichas,
## igual que `main._start`, así el acercamiento de `INTRO_SECS` se ve con el vuelo real.
func _go(name: String, secs: float = 0.0) -> void:
	if name != _station:
		_prev_station = _station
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
			board.set_title({"name": "Matemáticas", "sub": "Nivel 2 · Memoria",
				"icon": "cuaderno", "color": Color("9cc8ff"), "ink": Color("1f5fa8")})
			board.fly_to_station("game", secs)
			board.start(_game_pairs)
			board.refresh_floor()
			_update_buttons()
			_refresh_station_style()
			return
		"album":
			board.build_album(_album_data())
		"help":
			board.build_help(_game_pairs.slice(0, 2))
		"about":
			board.build_about()
		"win":
			board.build_win(_win_data())
	board.fly_to_station(name, secs)
	board.refresh_floor()
	_update_buttons()
	_refresh_station_style()

## Repite el último tramo con la duración real: salta atrás sin vuelo y vuelve a volar.
## Es la forma de mirar `ARC_*`, `TILT_SWING` e `INTRO_SECS` sin exportar.
func _replay_flight() -> void:
	if _prev_station == "" or _prev_station == _station:
		return
	var target: String = _station
	var from: String = _prev_station
	_go(from, 0.0)
	_go(target, FLY_SECS)

## Cambia el tamaño de la partida de mentira (6 = una ronda, 14 y 24 = varias).
func _set_pair_count(n: int) -> void:
	if n == _pair_count:
		return
	_pair_count = n
	_game_pairs = _pairs_from_packs(n)
	if _station == "game":
		_go("game")

## Pasa a la ronda siguiente sin jugar la actual, para ver el deslizamiento (`GLIDE_SECS`).
## Corta cualquier volteo en curso: `_next_round()` invalida los `await` con `gen`.
func _skip_round() -> void:
	if board == null or _station != "game":
		return
	if board._round + 1 >= board._rounds.size():
		return
	board._next_round()
	board.set_progress(board.matched_pairs())
	_update_buttons()

func _update_buttons() -> void:
	if _flight_btn != null:
		var can: bool = _prev_station != "" and _prev_station != _station
		_flight_btn.disabled = not can
		_flight_btn.text = "Repetir vuelo" if not can else "Repetir vuelo: %s → %s" % [
			_station_name(_prev_station), _station_name(_station)]
	if _round_btn != null:
		var more: bool = board != null and _station == "game" \
			and board._round + 1 < board._rounds.size()
		_round_btn.disabled = not more
		_round_btn.text = "Pasar de ronda" if not more else "Pasar de ronda (%d/%d)" % [
			board._round + 1, board._rounds.size()]

func _station_name(name: String) -> String:
	for e in STATIONS:
		if str(e[0]) == name:
			return str(e[1])
	return name

## Vuelve a construir la estación visible con los valores de ajuste actuales.
func _rebuild() -> void:
	if board == null:
		return
	_go(_station)

# ---------- Aplicar cambios ----------

## Aplica un valor a una perilla y refresca lo que dependa de ella. Durante un arrastre no
## se reconstruye nada: `_end_drag()` aplica al soltar, así el mundo no se rehace en cada tick.
func _on_knob(r: Dictionary, value: float, save: bool = true) -> void:
	var k: Dictionary = r["knob"]
	(k["set"] as Callable).call(value)
	_set_row_text(r, value)
	_refresh_row_style(r)
	_sync_rows(str(k["key"]))
	if save:
		_update_note()   # el aviso de "fuera de fábrica" cambia al instante
	# Al arrastrar se guarda solo; al cargar el archivo, no hace falta reescribirlo.
	if save and not _dragging:
		_save_timer.start()
	# El grupo de la perilla decide qué hay que refrescar: "cam", "layout", "floor" o "luz".
	var apply: String = str(k.get("group", "cam"))
	if apply == "cam":
		return
	if apply == "layout":
		var key: String = str(k["key"])
		if key in LIVE_LAYOUT:
			# No hace falta reconstruir: el tablero se re-encuadra (y muestra el acercamiento).
			_live_dirty = true
			if not _dragging:
				_apply_live()
			return
		# Una perilla de otra estación no obliga a reconstruir la visible: se aplica sola
		# cuando la cámara llegue a esa estación.
		if not _knob_in_station(key):
			return
	_pending[apply] = true
	if not _dragging:
		_apply_timer.start()

func _end_drag() -> void:
	_dragging = false
	if _live_dirty:
		_apply_live()
	_save_timer.start()
	_flush()

## Re-encuadra el tablero sin repartir fichas: así se prueba `GAME_VIEW_DIST` (y `INTRO_SECS`)
## sin reiniciar la partida. Si hay un vuelo entre estaciones en curso, se deja para después.
func _apply_live() -> void:
	_live_dirty = false
	if board == null or _station != "game":
		return
	if board._fly != null and board._fly.is_valid() and board._fly.is_running():
		return
	board._zoom_to_rest()

## ¿La perilla toca la estación visible? Las de `Board`, `CamView`, `Cards` y compañía son
## globales; las de una `Station*` solo importan en sus estaciones.
func _knob_in_station(key: String) -> bool:
	var cls: String = key.get_slice(".", 0)
	if not STATION_SCRIPTS.has(cls):
		return true
	return _station in (STATION_SCRIPTS[cls] as Array)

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

# ---------- Valores: formato, edición y estado ----------

## Decimales que necesita un paso: 0.005 -> 3, 0.05 -> 2, 0.5 -> 1, 1 -> 0.
func _decimals(step: float) -> int:
	if step <= 0.0:
		return 2
	var s: String = String.num(step, 6)
	if not s.contains("."):
		return 0
	return s.get_slice(".", 1).rstrip("0").length()

## Formatea sin perder precisión: con dos decimales fijos, 0,015 se leía y se imprimía 0,01.
func _fmt(v: float, step: float = 0.01) -> String:
	if is_zero_approx(v):
		v = 0.0
	var s: String = String.num(v, _decimals(step))
	if s.contains("."):
		s = s.rstrip("0").rstrip(".")
	return s

func _set_row_text(r: Dictionary, v: float) -> void:
	var le: LineEdit = r["value"]
	if le.has_focus():
		return   # no pelear con lo que la persona está escribiendo
	le.text = _fmt(v, float((r["knob"] as Dictionary)["step"]))

## Toma el número escrito en el campo: lo recorta al rango, lo pega al paso y lo aplica.
func _commit_text(r: Dictionary) -> void:
	var k: Dictionary = r["knob"]
	var le: LineEdit = r["value"]
	var slider: HSlider = r["slider"]
	var step: float = float(k["step"])
	var txt: String = le.text.strip_edges().replace(",", ".")
	if not txt.is_valid_float():
		le.text = _fmt(slider.value, step)
		return
	var lo: float = float(k["min"])
	var hi: float = float(k["max"])
	var v: float = clampf(float(txt), lo, hi)
	if step > 0.0:
		v = clampf(lo + snappedf(v - lo, step), lo, hi)
	slider.set_value(v)
	le.text = _fmt(slider.value, step)

func _is_modified(r: Dictionary) -> bool:
	var k: Dictionary = r["knob"]
	var key: String = str(k["key"])
	if not _defaults.has(key):
		return false
	var step: float = float(k["step"])
	return absf(float((r["slider"] as HSlider).value) - float(_defaults[key])) > maxf(step * 0.5, 0.0001)

## Pinta la perilla de ámbar y habilita su botón de fábrica cuando no está en el valor original.
## Si no toca la estación visible, se atenúa (pero se puede seguir ajustando).
func _refresh_row_style(r: Dictionary) -> void:
	var modified: bool = _is_modified(r)
	var col: Color = INK_MOD if modified else INK
	if not _knob_in_station(str((r["knob"] as Dictionary)["key"])):
		col = Color(col.r, col.g, col.b, col.a * DIM_ALPHA)
	(r["name"] as Label).add_theme_color_override("font_color", col)
	(r["value"] as LineEdit).add_theme_color_override("font_color", col)
	(r["reset"] as Button).disabled = not modified

## Reaplica el atenuado cuando cambia la estación visible.
func _refresh_station_style() -> void:
	for r in _rows:
		_refresh_row_style(r)

## Mantiene al día las perillas que copian a otra (`Cards.ACTION_H` -> `StationWin.BTN_H`):
## si no, el panel mostraba un valor viejo y el bloque impreso revertía el cambio.
func _sync_rows(active_key: String) -> void:
	for r in _rows:
		var k: Dictionary = r["knob"]
		if str(k["key"]) == active_key:
			continue
		var v: float = float((k["get"] as Callable).call())
		var slider: HSlider = r["slider"]
		if absf(slider.value - v) <= maxf(float(k["step"]) * 0.51, 0.0001):
			continue
		slider.set_value_no_signal(v)
		_set_row_text(r, slider.value)
		_refresh_row_style(r)

func _count_modified() -> int:
	var n: int = 0
	for r in _rows:
		if _is_modified(r):
			n += 1
	return n

func _update_note() -> void:
	if _saved_note == null:
		return
	var n: int = _count_modified()
	_saved_note.visible = n > 0
	if n == 1:
		_saved_label.text = "tuning.json: 1 perilla fuera de fábrica"
	elif n > 1:
		_saved_label.text = "tuning.json: %d perillas fuera de fábrica" % n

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
	_update_note()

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
			_apply_row(r, float((parsed as Dictionary)[key]), false)
	_update_note()

## Aplica un valor a una fila aunque venga de código (arrastrar ya emite `value_changed`).
## No guarda: cargar el archivo no debe reescribirlo.
func _apply_row(r: Dictionary, v: float, save: bool = true) -> void:
	var slider: HSlider = r["slider"]
	slider.set_value_no_signal(v)   # recorta al rango y al paso
	_on_knob(r, slider.value, save)

## Deja en consola (y en el portapapeles) las declaraciones listas para pegar, agrupadas
## por archivo. Solo lo que se apartó de fábrica, con el valor anterior como comentario.
func _print_values() -> void:
	var text: String = _print_text()
	print(text)
	DisplayServer.clipboard_set(text)

func _print_text() -> String:
	var current: Dictionary = {}   # key -> valor actual, para las perillas que copian a otra
	for r in _rows:
		current[str((r["knob"] as Dictionary)["key"])] = float((r["slider"] as HSlider).value)
	var groups: Dictionary = {}   # script -> líneas
	var order: Array = []
	for r in _rows:
		if not _is_modified(r):
			continue
		var k: Dictionary = r["knob"]
		var key: String = str(k["key"])
		# Una perilla que solo copia a otra no se imprime: la línea de la que manda ya la deja así.
		var follows: String = str(k.get("follows", ""))
		if follows != "" and current.has(follows) \
				and is_equal_approx(float(current[follows]), float(current[key])):
			continue
		var path: String = DevKnobs.script_path(key)
		if not groups.has(path):
			groups[path] = []
			order.append(path)
		var step: float = float(k["step"])
		(groups[path] as Array).append("static var %s := %s   # antes %s" % [
			key.get_slice(".", 1), _fmt(float(current[key]), step),
			_fmt(float(_defaults.get(key, current[key])), step)])
	var lines: Array = ["# Taller de ajuste — cambios respecto de fábrica"]
	if order.is_empty():
		lines.append("# (ninguno: todas las perillas están en su valor de fábrica)")
	for path in order:
		lines.append("")
		lines.append("# " + str(path).get_file())
		lines.append_array(groups[path])
	return "\n".join(lines)

## Una sola perilla vuelve a fábrica desde su botón «↺».
func _reset_row(r: Dictionary) -> void:
	var key: String = str((r["knob"] as Dictionary)["key"])
	_apply_row(r, float(_defaults.get(key, (r["slider"] as HSlider).value)))
	_save()

## Todas las perillas a fábrica y se borra el ajuste guardado (el juego vuelve a verse como
## el código). Es lo mismo que hace el botón «Volver a fábrica» del aviso.
func _factory_all() -> void:
	for r in _rows:
		var key: String = str((r["knob"] as Dictionary)["key"])
		_apply_row(r, float(_defaults.get(key, (r["slider"] as HSlider).value)), false)
	_save_timer.stop()
	if FileAccess.file_exists(SAVE_PATH):
		var dir := DirAccess.open("user://")
		if dir != null:
			dir.remove(SAVE_PATH.get_file())
	_update_note()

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
	# El juego dibuja el 3D con MSAA en escritorio (`project.godot`); el taller también, así
	# las medidas y el aspecto coinciden. "Perfil móvil" lo apaga.
	_desktop_msaa = int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0))
	svp.msaa_3d = _desktop_msaa
	svc.add_child(svp)
	board = Board.new()
	svp.add_child(board)
	_build_hud()

# ---------- HUD de rendimiento ----------

## Datos en vivo y una medición de 5 s para comparar perillas (suelo, luces, sombras).
## No mide en un móvil: el taller corre en la PC; "Perfil móvil" aplica su recorte de 3D.
func _build_hud() -> void:
	var hud := PanelContainer.new()
	hud.position = Vector2(8, _u(64) + 16)
	hud.mouse_filter = Control.MOUSE_FILTER_STOP
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.07, 0.09, 0.13, 0.9)
	ps.border_color = Color(0.35, 0.47, 0.62, 0.9)
	ps.set_border_width_all(1)
	ps.set_corner_radius_all(_u(10))
	ps.content_margin_left = _u(10)
	ps.content_margin_right = _u(10)
	ps.content_margin_top = _u(6)
	ps.content_margin_bottom = _u(6)
	hud.add_theme_stylebox_override("panel", ps)
	_layer.add_child(hud)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	hud.add_child(col)
	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", _u(20))
	_hud_label.add_theme_color_override("font_color", INK)
	col.add_child(_hud_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	_measure_btn = Button.new()
	_measure_btn.text = "Medir %d s" % int(MEASURE_SECS)
	_measure_btn.add_theme_font_size_override("font_size", _u(18))
	_measure_btn.tooltip_text = "Mide %d segundos y deja media, p95 y máximo en la consola" % int(MEASURE_SECS)
	_measure_btn.pressed.connect(_measure)
	row.add_child(_measure_btn)
	_mobile_check = CheckButton.new()
	_mobile_check.text = "Perfil móvil"
	_mobile_check.add_theme_font_size_override("font_size", _u(18))
	_mobile_check.tooltip_text = "3D al %d %%, sin MSAA y sin glow, como en el celular" \
		% int(Board.MOBILE_SCALE_3D * 100.0)
	_mobile_check.toggled.connect(_set_mobile_profile)
	row.add_child(_mobile_check)
	_refresh_hud()

func _process(delta: float) -> void:
	if _hud_label == null:
		return
	var ms: float = delta * 1000.0
	_frame_ms = ms if _frame_ms <= 0.0 else lerpf(_frame_ms, ms, 0.12)
	_live_max = maxf(_live_max, ms)
	if _measuring:
		_measure_time += delta
		_samples.append(ms)
		_draw_sum += _draw_calls()
		_draw_n += 1
		if _measure_time >= MEASURE_SECS:
			_finish_measure()
	_hud_clock += delta
	if _hud_clock >= HUD_REFRESH:
		_hud_clock = 0.0
		_refresh_hud()

func _refresh_hud() -> void:
	if _hud_label == null:
		return
	var fps: int = int(Performance.get_monitor(Performance.TIME_FPS))
	var lines: Array = []
	if _measuring:
		lines.append("%d fps · %s ms" % [fps, _fmt(_frame_ms, 0.1)])
		lines.append("Midiendo… %s s" % _fmt(maxf(MEASURE_SECS - _measure_time, 0.0), 0.1))
	else:
		lines.append("%d fps · %s ms (máx %s)" % [fps, _fmt(_frame_ms, 0.1), _fmt(_live_max, 0.1)])
		lines.append("%d dibujos%s" % [_draw_calls(), " · móvil" if _mobile_profile else ""])
		if not _result.is_empty():
			lines.append(_result)
	_hud_label.text = "\n".join(lines)
	_live_max = 0.0

func _draw_calls() -> int:
	return int(RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

func _measure() -> void:
	_measuring = true
	_measure_time = 0.0
	_samples.clear()
	_draw_sum = 0
	_draw_n = 0
	_result = ""
	_measure_btn.disabled = true
	_measure_btn.text = "Midiendo…"
	_refresh_hud()

func _finish_measure() -> void:
	_measuring = false
	_measure_btn.disabled = false
	_measure_btn.text = "Medir %d s" % int(MEASURE_SECS)
	var n: int = _samples.size()
	if n == 0:
		return
	var sorted: Array = _samples.duplicate()
	sorted.sort()
	var sum: float = 0.0
	for s in _samples:
		sum += s
	var avg: float = sum / float(n)
	var p95: float = float(sorted[mini(int(ceil(float(n) * 0.95)) - 1, n - 1)])
	var mx: float = float(sorted[n - 1])
	var dc: int = int(round(float(_draw_sum) / float(maxi(_draw_n, 1))))
	_result = "5 s: media %s · máx %s ms · %d dibujos" % [_fmt(avg, 0.1), _fmt(mx, 0.1), dc]
	print("[taller] %s · p95 %s ms · %d cuadros" % [_result, _fmt(p95, 0.1), n])
	_refresh_hud()

## Aplica el recorte del móvil (3D al 75 %, sin MSAA y sin glow) o vuelve al perfil de la PC.
func _set_mobile_profile(on: bool) -> void:
	_mobile_profile = on
	if board == null:
		return
	board.apply_render_scale(on)
	if board.env != null:
		board.env.glow_enabled = not on
	var vp: Viewport = board.get_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_DISABLED if on else _desktop_msaa
	_refresh_hud()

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
	close.add_theme_font_size_override("font_size", _u(24))
	close.pressed.connect(func() -> void: _panel.visible = false)
	head.add_child(close)

	# Aviso de estado: cuántas perillas están fuera de fábrica (y si vienen de `tuning.json`).
	# Sin esto, abrir el taller con un ajuste guardado parecía que el código había cambiado.
	var note := HBoxContainer.new()
	note.add_theme_constant_override("separation", 8)
	note.visible = false
	col.add_child(note)
	_saved_note = note
	_saved_label = Label.new()
	_saved_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_saved_label.add_theme_font_size_override("font_size", _u(20))
	_saved_label.add_theme_color_override("font_color", INK_MOD)
	note.add_child(_saved_label)
	var factory := Button.new()
	factory.text = "Volver a fábrica"
	factory.add_theme_font_size_override("font_size", _u(20))
	factory.pressed.connect(_factory_all)
	note.add_child(factory)

	var stations := HFlowContainer.new()
	stations.add_theme_constant_override("h_separation", 6)
	stations.add_theme_constant_override("v_separation", 4)
	col.add_child(stations)
	for e in STATIONS:
		var b := Button.new()
		b.text = str(e[1])
		b.add_theme_font_size_override("font_size", _u(24))
		var target: String = str(e[0])
		b.pressed.connect(func() -> void: _go(target))
		stations.add_child(b)

	# Vuelo real entre estaciones: repetir el último tramo para ver arco, inclinación y acercamiento.
	_flight_btn = Button.new()
	_flight_btn.add_theme_font_size_override("font_size", _u(22))
	_flight_btn.tooltip_text = "Repite el último tramo con la duración real (%s s)" % _fmt(FLY_SECS, 0.01)
	_flight_btn.pressed.connect(_replay_flight)
	col.add_child(_flight_btn)

	# Partida de mentira: una ronda (6) o varias (14, 24) para ver el paso entre rondas.
	var play := HBoxContainer.new()
	play.add_theme_constant_override("separation", 6)
	col.add_child(play)
	var play_label := Label.new()
	play_label.text = "Parejas"
	play_label.add_theme_font_size_override("font_size", _u(22))
	play.add_child(play_label)
	var pair_group := ButtonGroup.new()
	for n in PAIR_CHOICES:
		var count: int = int(n)
		var pb := Button.new()
		pb.text = str(count)
		pb.toggle_mode = true
		pb.button_group = pair_group
		pb.button_pressed = (count == _pair_count)
		pb.add_theme_font_size_override("font_size", _u(22))
		pb.tooltip_text = "Partida de %d parejas" % count
		pb.pressed.connect(func() -> void: _set_pair_count(count))
		play.add_child(pb)
	_round_btn = Button.new()
	_round_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_round_btn.add_theme_font_size_override("font_size", _u(22))
	_round_btn.tooltip_text = "Salta a la ronda siguiente para ver el deslizamiento (GLIDE_SECS)"
	_round_btn.pressed.connect(_skip_round)
	play.add_child(_round_btn)

	# Buscador: filtra por nombre o por clave (`StationHelp.ROW_H`). Los grupos se pueden plegar
	# desde su cabecera y las perillas de otras estaciones se ven atenuadas.
	var find := HBoxContainer.new()
	find.add_theme_constant_override("separation", 6)
	col.add_child(find)
	_search = LineEdit.new()
	_search.placeholder_text = "Buscar perilla (nombre o clave)…"
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.add_theme_font_size_override("font_size", _u(22))
	_search.add_theme_stylebox_override("normal", _field_style(false))
	_search.add_theme_stylebox_override("focus", _field_style(true))
	_search.text_changed.connect(func(_t: String) -> void: _apply_filter())
	find.add_child(_search)
	_hint = Label.new()
	_hint.text = "Atenuadas: no son de esta estación."
	_hint.add_theme_font_size_override("font_size", _u(18))
	_hint.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0, 0.55))
	col.add_child(_hint)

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
			var gh := Button.new()
			gh.flat = true
			gh.alignment = HORIZONTAL_ALIGNMENT_LEFT
			gh.focus_mode = Control.FOCUS_NONE
			gh.text = _group_title(g)
			gh.add_theme_font_size_override("font_size", _u(30))
			for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				gh.add_theme_color_override(state, Color("1f5fa8"))
			gh.tooltip_text = "Plegar o desplegar el grupo"
			gh.pressed.connect(func() -> void: _toggle_group(g))
			list.add_child(gh)
			_group_headers[g] = gh
		var step: float = float(k["step"])
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 4)
		list.add_child(line)
		var name_label := Label.new()
		name_label.text = str(k["label"])
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_font_size_override("font_size", _u(24))
		line.add_child(name_label)
		# El valor se puede escribir a mano (Enter o clic afuera) además de arrastrar el slider.
		var value := LineEdit.new()
		value.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.custom_minimum_size = Vector2(_u(100), _u(40))
		value.add_theme_font_size_override("font_size", _u(24))
		value.select_all_on_focus = true
		value.add_theme_stylebox_override("normal", _field_style(false))
		value.add_theme_stylebox_override("focus", _field_style(true))
		value.tooltip_text = "Escribí el valor y Enter · rango %s a %s" % [
			_fmt(float(k["min"]), step), _fmt(float(k["max"]), step)]
		line.add_child(value)
		# Vuelve esta perilla sola a fábrica; se habilita únicamente cuando está fuera de fábrica.
		var reset := Button.new()
		reset.text = "↺"
		reset.flat = true
		reset.focus_mode = Control.FOCUS_NONE
		reset.custom_minimum_size = Vector2(_u(40), _u(40))
		reset.add_theme_font_size_override("font_size", _u(24))
		line.add_child(reset)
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
		slider.step = step
		slider.value = float((k["get"] as Callable).call())
		slider.custom_minimum_size = Vector2(0, _u(56))
		list.add_child(slider)
		var r := {"knob": k, "slider": slider, "value": value, "name": name_label,
			"reset": reset, "group": g, "nodes": [line, key_label, slider]}
		_rows.append(r)
		_defaults[str(k["key"])] = slider.value
		reset.tooltip_text = "Volver «%s» a fábrica (%s)" % [str(k["label"]),
			_fmt(float(_defaults[str(k["key"])]), step)]
		_set_row_text(r, slider.value)
		value.text_submitted.connect(func(_t: String) -> void: _commit_text(r))
		value.focus_exited.connect(func() -> void: _commit_text(r))
		reset.pressed.connect(func() -> void: _reset_row(r))
		slider.value_changed.connect(func(v: float) -> void: _on_knob(r, v))
		slider.drag_started.connect(func() -> void: _dragging = true)
		slider.drag_ended.connect(func(_changed: bool) -> void: _end_drag())
		_refresh_row_style(r)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	col.add_child(actions)
	var print_btn := Button.new()
	print_btn.text = "Imprimir cambios"
	print_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	print_btn.add_theme_font_size_override("font_size", _u(24))
	print_btn.tooltip_text = "Deja en el portapapeles solo las perillas que se apartaron de fábrica"
	print_btn.pressed.connect(_print_values)
	actions.add_child(print_btn)
	var reset_btn := Button.new()
	reset_btn.text = "Restablecer"
	reset_btn.add_theme_font_size_override("font_size", _u(24))
	reset_btn.pressed.connect(func() -> void: _confirm.popup_centered())
	actions.add_child(reset_btn)

	_confirm = ConfirmationDialog.new()
	_confirm.title = "Restablecer todo"
	_confirm.dialog_text = "¿Volver todas las perillas a los valores de fábrica y borrar el ajuste guardado?"
	_confirm.ok_button_text = "Restablecer"
	_confirm.confirmed.connect(_factory_all)
	add_child(_confirm)
	_update_buttons()
	_apply_filter()

## Plegar o desplegar un grupo; el estado vive mientras el taller está abierto.
func _toggle_group(g: String) -> void:
	_collapsed[g] = not bool(_collapsed.get(g, false))
	var gh: Button = _group_headers.get(g)
	if gh != null:
		gh.text = _group_title(g)
	_apply_filter()

func _group_title(g: String) -> String:
	var open: bool = not bool(_collapsed.get(g, false)) or _searching()
	return "%s %s" % ["▾" if open else "▸", str(GROUP_NAMES.get(g, g))]

func _searching() -> bool:
	return _search != null and not _search.text.strip_edges().is_empty()

## Muestra solo las perillas que coinciden con la búsqueda. Al buscar, los grupos plegados
## se abren para que ningún resultado quede escondido; al limpiar, vuelven a su estado.
func _apply_filter() -> void:
	if _rows.is_empty():
		return
	var q: String = _normalize(_search.text) if _search != null else ""
	var matches: Dictionary = {}   # grupo -> true si tiene alguna coincidencia
	for r in _rows:
		var k: Dictionary = r["knob"]
		var g: String = str(k["group"])
		var hit: bool = q.is_empty() or _normalize(str(k["label"])).contains(q) \
			or _normalize(str(k["key"])).contains(q)
		if hit:
			matches[g] = true
		var vis: bool = hit and (not q.is_empty() or not bool(_collapsed.get(g, false)))
		for n in (r["nodes"] as Array):
			(n as CanvasItem).visible = vis
	for g in _group_headers:
		(_group_headers[g] as Button).visible = matches.has(g)
	if _hint != null:
		_hint.text = "Sin resultados." if not q.is_empty() and matches.is_empty() \
			else "Atenuadas: no son de esta estación."

## Minúsculas y sin acentos, para que "album" encuentre "Álbum".
func _normalize(s: String) -> String:
	return s.to_lower().strip_edges() \
		.replace("á", "a").replace("é", "e").replace("í", "i") \
		.replace("ó", "o").replace("ú", "u").replace("ü", "u").replace("ñ", "n")

## Escala un tamaño de diseño (pensado para el celular) al de la PC.
func _u(v: float) -> int:
	return maxi(1, roundi(v * UI_SCALE))

## Campo de valor: fondo oscuro con un borde que se enciende al escribir.
func _field_style(focus: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.16, 0.22, 0.95)
	sb.border_color = Color(0.55, 0.72, 0.95) if focus else Color(0.26, 0.35, 0.46)
	sb.set_border_width_all(2 if focus else 1)
	sb.set_corner_radius_all(_u(6))
	sb.content_margin_left = _u(6)
	sb.content_margin_right = _u(6)
	sb.content_margin_top = _u(2)
	sb.content_margin_bottom = _u(2)
	return sb
