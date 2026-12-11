# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

extends Node
## Orquestador: menús, niveles y guardado. El tablero y la interfaz solo emiten señales.

enum S { MENU, SUBJECTS, MODE, GAME, WIN, ALBUM, HELP, ABOUT }
const COMING := ["Historia", "Más materias"]
const TOUR := ":tour:"             # id de sesión: recorrido de una materia con temas (":tour:<id de la materia>")
const GROUP_REVIEW := ":review:"   # id de loseta: repaso de una materia (":review:<id de la materia>")
## Vibración de cada efecto: [duración en ms, amplitud de 0,0 a 1,0]. Menos de ~20 ms casi no
## se siente (el motor no alcanza a arrancar) y con amplitud -1 Android elige una suave. Se
## distinguen por el tacto: toque corto y suave, acierto firme, error largo y victoria larguísima.
## La amplitud solo la respetan los móviles que la controlan; los demás usan solo la duración.
const VIBE := {
	"tap": [25, 0.7],
	"flip": [35, 0.8],
	"ok": [50, 1.0],
	"err": [90, 1.0],
	"win": [160, 1.0],
}
const VIBE_DEFAULT := [35, 0.8]   # un efecto sin entrada en VIBE
const VIBE_TEST := [80, 1.0]      # al activar la vibración en los ajustes: una prueba bien clara

var board: Board
var ui: GameUI
var audio: GameAudio
var packs: Array = []
var groups: Array = []              # materias que agrupan temas (Packs.load_groups)
var _nav: Array = []                # camino por la navegación de materias: [] = nivel 0, ["cat:<id>"] = materias de una categoría, ["cat:<id>", "grp:<id>"] = temas de una materia
var state: int = S.MENU
var cur_sid: String = ""
var cur_level: int = 1
var cur_last: bool = false
var cur_review: bool = false
var cur_group: String = ""          # materia de la sesión actual: su recorrido o su repaso ("" = ninguna)
var cur_pairs: Array = []
var _pack_dialog: FileDialog
# Sesión preparada para el paso "¿Cómo quieres jugar?".
var _pending_pairs: Array = []
var _pending_label: String = ""
var _album_pairs: Array = []       # parejas hidratadas que muestra el álbum (para soltarlas)
var _album_mode: bool = false      # la navegación de materias es la del álbum (el mismo árbol, otra hoja)
var _mode_from: int = S.SUBJECTS   # estación a la que vuelve "Atrás" desde el modo

func _ready() -> void:
	Progress.load_data()
	groups = Packs.load_groups()
	packs = Packs.load_catalog()
	audio = GameAudio.new()
	add_child(audio)
	audio.enabled = bool(Progress.data["sound"])
	board = Board.new()
	add_child(board)
	ui = GameUI.new()
	add_child(ui)
	board.blockers = [ui.hud_back_button]
	board.won.connect(_on_won)
	board.sfx.connect(_on_sfx)
	board.pair_done.connect(func(id: String, clean: bool) -> void:
		Progress.record(id, clean)
		board.set_progress(board.matched_pairs()))
	board.menu_station.play_general.connect(func() -> void: _play("", S.MENU))
	board.menu_station.open_subjects.connect(_go_subjects)
	board.menu_station.open_help.connect(_go_help)
	board.menu_station.open_album.connect(_go_album)
	board.cat_station.chosen.connect(_on_subject)
	board.cat_station.info.connect(ui.toast)
	board.subject_station.chosen.connect(_on_subject)
	board.subject_station.info.connect(ui.toast)
	board.theme_station.chosen.connect(_on_subject)
	board.theme_station.info.connect(ui.toast)
	board.mode_station.chosen.connect(_on_mode_chosen)
	board.album_station.opened.connect(_on_album_open)
	board.album_station.hint.connect(ui.toast)
	ui.back_pressed.connect(_on_back)
	ui.sfx.connect(_on_sfx)
	board.win_station.next.connect(_on_next)
	ui.sound_toggled.connect(_on_sound)
	ui.vib_toggled.connect(_on_vib)
	ui.about_pressed.connect(_go_about)
	get_viewport().size_changed.connect(_on_view_resized)
	_go_menu()

func _remember_mode(m: String) -> void:
	Progress.data["mode"] = m
	Progress.save()
	board.mode = m
	_on_sfx("flip")

func _on_subject(id: String) -> void:
	if id == ":review":
		_play_review()
	elif id.begins_with(GROUP_REVIEW):
		_play_review(id.substr(GROUP_REVIEW.length()))
	elif id == ":continue":
		_continue()
	elif id.begins_with(TOUR):
		_play(id)
	elif id == ":import":
		_pick_pack()
	elif id == "":
		_play("")
	elif id.begins_with("cat:"):
		_open_category(id.substr(4))
	elif id.begins_with("grp:"):
		_open_group(id.substr(4))
	elif _album_mode:
		_open_album_pack(id)   # en el álbum, un paquete abre su mesa de parejas en vez de jugarse
	else:
		_play(id)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:  # botón Atrás de Android
		if state == S.MENU:
			get_tree().quit()
		else:
			_on_back()

func _pack(id: String) -> Dictionary:
	for p in packs:
		if p["id"] == id:
			return p
	return {}

func _go_menu() -> void:
	state = S.MENU
	board.build_menu(Progress.level())
	ui.show_menu({
		"sound": bool(Progress.data["sound"]),
		"vib": bool(Progress.data["vib"]),
		"vib_visible": OS.has_feature("mobile"),
	})
	_center_menu()
	board.fly_to_station("menu", 0.9 if board.station != "menu" else 0.0)
	_nav.clear()   # salir al menú vuelve la navegación de materias al nivel 0
	_album_mode = false
	if not _album_pairs.is_empty():
		_release_album_later()
	_center_menu_later()  # el primer layout del arranque puede llegar un frame tarde

## La mesa 3D del menú se encuadra en el hueco que dejan la cabecera y los ajustes 2D.
func _center_menu() -> void:
	if state == S.MENU:
		board.center_menu(ui.menu_band_center())

## Recalcula un frame después: al cambiar el tamaño, los contenedores aún no tienen
## su rectángulo nuevo cuando llega `size_changed`.
func _center_menu_later() -> void:
	await get_tree().process_frame
	_center_menu()

## Al cambiar la proporción de la ventana, la franja 2D se mueve y la cámara la sigue.
func _on_view_resized() -> void:
	if state == S.MENU:
		_center_menu_later()

## Sonido y vibración: los efectos llegan del tablero y de la interfaz.
func _on_sfx(name: String) -> void:
	audio.play(name)
	if bool(Progress.data["vib"]) and OS.has_feature("mobile"):
		_vibrate(VIBE.get(name, VIBE_DEFAULT))

func _vibrate(v: Array) -> void:
	Input.vibrate_handheld(int(v[0]), float(v[1]))

func _on_sound(on: bool) -> void:
	Progress.data["sound"] = on
	Progress.save()
	audio.enabled = on
	if on:
		audio.play("flip")

func _on_vib(on: bool) -> void:
	Progress.data["vib"] = on
	Progress.save()
	if on and OS.has_feature("mobile"):
		_vibrate(VIBE_TEST)

## Muestra el nivel actual de la navegación de materias (`_nav`). Cada nivel es una estación
## propia a la derecha del anterior: la cámara avanza al entrar y retrocede con Atrás.
##   nivel 0  `cats`      recorridos, las tres categorías y "Más"        (botón "Menú")
##   nivel 1  `subjects`  las materias de una categoría                   (botón "Categorías")
##   nivel 2  `themes`    los temas de una materia                        (botón "Materias")
func _go_subjects() -> void:
	state = S.SUBJECTS
	_nav = _valid_nav(_nav)   # una rama que ya no existe (p. ej. tras recargar los paquetes) se corta
	var level: int = _nav.size()
	var name: String = "cats"
	if level == 1:
		name = "subjects"
		board.build_subjects(_category_cards(_nav_id(0)))
	elif level >= 2:
		name = "themes"
		board.build_themes(_group_cards(Packs.group_by_id(groups, _nav_id(1))))
	else:
		board.build_cats(_level0_cards())
	board.fly_to_station(name, 0.9 if board.station != name else 0.0)
	ui.show_subjects()
	ui.set_subjects_back(["Menú", "Categorías", "Materias"][mini(level, 2)])
	_show_pan_hint()

## Id (sin el prefijo `cat:`/`grp:`) del nodo de `_nav` en ese nivel.
func _nav_id(level: int) -> String:
	return str(_nav[level]).substr(4)

## Recorta el camino hasta donde todavía hay datos: una categoría conocida y, dentro de ella,
## una materia que exista y sea de esa categoría.
func _valid_nav(path: Array) -> Array:
	var out: Array = []
	if path.size() >= 1:
		var cat: String = str(path[0]).substr(4)
		if str(path[0]).begins_with("cat:") and not Catalog.category(cat).is_empty():
			out.append(path[0])
			if path.size() >= 2 and str(path[1]).begins_with("grp:"):
				var g: Dictionary = Packs.group_by_id(groups, str(path[1]).substr(4))
				if not g.is_empty() and str(g["category"]) == cat:
					out.append(path[1])
	return out

## Abre una categoría: la cámara se desliza a la derecha, a la mesa de sus materias.
func _open_category(cat: String) -> void:
	if Catalog.category(cat).is_empty():
		return
	_nav = ["cat:" + cat]
	board.forget_view("subjects")   # la lista de materias empieza por arriba, no donde se dejó otra categoría
	_go_subjects()

## Abre una materia con temas: la cámara se desliza a la derecha, a la mesa de sus temas.
## Si no se venía de su categoría, el camino se completa para que Atrás pase por ella.
func _open_group(gid: String) -> void:
	var g: Dictionary = Packs.group_by_id(groups, gid)
	if g.is_empty():
		return
	var cat: String = str(g["category"])
	if _nav.is_empty() or _nav[0] != "cat:" + cat:
		board.forget_view("subjects")
	_nav = ["cat:" + cat, "grp:" + gid]
	board.forget_view("themes")   # la lista de temas empieza por arriba, no donde se dejó otra materia
	_go_subjects()

## Atrás dentro de las materias: sube un nivel. La cámara regresa a la izquierda y la lista de
## ese nivel está donde se había dejado.
func _close_level() -> void:
	_nav.pop_back()
	_go_subjects()

## Nivel 0: los recorridos ("Para todos"), las categorías como losetas grandes y "Más".
func _level0_cards() -> Array:
	if _album_mode:
		return _album_level0_cards()
	var cards: Array = []
	var due: Array = Levels.due_pairs(packs)
	var due_txt: String = ("%d por repasar" % due.size()) if not due.is_empty() else ""
	# Cada cabecera abre una mesa nueva con su rótulo plano (no se toca) y el color de su marco
	cards.append({"id": "hdr:todos", "header": true, "name": "Para todos", "sub": "Continúa o mezcla las principales",
		"icon": "juego", "color": "9cc8ff", "ink": "1f5fa8", "frame": "2f86d6"})
	var cont: Dictionary = _continue_card()
	if not cont.is_empty():
		cards.append(cont)
	cards.append({"id": "", "name": "Recorrido general", "icon": "brujula", "sub": "Nivel %d de %d" % [mini(Progress.level(), Levels.max_level()), Levels.max_level()], "sub2": "", "frac": float(mini(Progress.level(), Levels.max_level()) - 1) / float(Levels.max_level()), "sub3": due_txt, "color": Color("9cc8ff")})
	if due.size() >= 3:  # el repaso necesita al menos tres parejas
		cards.append({"id": ":review", "name": "Repaso", "icon": "cerebro", "sub": "%d parejas esperando" % due.size(),
			"sub2": "De todas las materias", "color": Color("ffce6b")})
	cards.append({"id": "hdr:cats", "header": true, "name": "Categorías", "sub": "Elige qué quieres explorar",
		"icon": "book", "color": "ffd27a", "ink": "6b4300", "frame": "e9b949"})
	for c in Packs.CATEGORIES:
		var ents: Array = Catalog.entries(packs, groups, str(c["id"]))
		if not ents.is_empty():   # una categoría sin paquetes no se muestra
			cards.append(_category_card(c, ents))
	cards.append({"id": "hdr:mas", "header": true, "name": "Más", "sub": "Tus paquetes y lo que viene",
		"icon": "magia", "color": "b9c6d9", "ink": "3f526e", "frame": "6b82a3"})
	cards.append({"id": ":import", "name": "Cargar paquete", "icon": "paquete", "sub": "Una materia tuya (.zip)",
		"sub2": "", "color": Color("b8e6c9")})
	for n in COMING:
		var exists: bool = false
		for p in packs:
			if p["name"] == n:
				exists = true
		if not exists:
			cards.append({"id": "coming:" + n, "name": n, "icon": "templo" if n == "Historia" else "magia", "sub": "Próximamente", "sub2": "", "color": Color("c9cfdb"), "locked": true,
				"info": "«%s» llegará pronto." % n})
	return cards

## Nivel 0 del álbum: solo las categorías, con lo dominado de cada una. El total de la colección va
## en el subtítulo del rótulo (plano: no se toca).
func _album_level0_cards() -> Array:
	var open: Array = packs.filter(func(p: Dictionary) -> bool: return Levels.is_open(p))
	var st: Dictionary = Catalog.stats(open)
	var cards: Array = [{"id": "hdr:album", "header": true, "name": "Álbum",
		"sub": "Dominadas %d de %d parejas" % [int(st["dom"]), int(st["pairs"])],
		"icon": "cuaderno", "color": "c9b8ff", "ink": "4b3a9a", "frame": "7656d8"}]
	for c in Packs.CATEGORIES:
		var ents: Array = Catalog.entries(packs, groups, str(c["id"]))
		if not ents.is_empty():
			cards.append(_category_card(c, ents))
	return cards

## Nivel 1: la cabecera de la categoría y una tarjeta por materia (con temas) o paquete suelto.
func _category_cards(cat: String) -> Array:
	var cards: Array = [_category_header(cat)]
	for e in Catalog.entries(packs, groups, cat):
		cards.append(_group_card(e["group"], e["packs"]) if e.has("group") else _pack_card(e["pack"]))
	return cards

## Nivel 2: la cabecera de la materia y un paquete por cada tema.
func _group_cards(g: Dictionary) -> Array:
	var kids: Array = Catalog.group_packs(packs, str(g["id"]))
	var head: Dictionary = _category_header(str(g["category"]))
	head["id"] = "hdr:grp"
	head["name"] = g["name"]
	head["sub"] = _themes_text(kids.size())
	head["icon"] = g["icon"]
	var cards: Array = [head]
	if not _album_mode:
		cards.append_array(_group_session_cards(g, kids))
	for p in kids:
		cards.append(_pack_card(p))
	return cards

## Recorrido y repaso de una materia, arriba de sus temas. El recorrido mezcla los temas abiertos y
## solo tiene sentido con dos o más; el repaso pide al menos tres parejas pendientes, como el global.
func _group_session_cards(g: Dictionary, kids: Array) -> Array:
	var out: Array = []
	var open_kids: Array = kids.filter(func(p: Dictionary) -> bool: return Levels.is_open(p))
	if open_kids.size() < 2:
		return out
	var steps: Array = Levels.group_steps(kids)
	var due: int = Levels.due_pairs(kids).size()
	var col: Color = _group_color(g, kids)
	if not steps.is_empty():
		var v: int = Progress.grp_level(str(g["id"]))
		out.append({"id": TOUR + str(g["id"]), "name": "Recorrido de %s" % g["name"], "icon": "brujula",
			"sub": "Completado" if v > steps.size() else "Nivel %d de %d" % [v, steps.size()],
			"sub2": "Mezcla sus %d temas" % open_kids.size(),
			"sub3": ("%d por repasar" % due) if due > 0 else "",
			"frac": 1.0 if v > steps.size() else float(v - 1) / float(steps.size()),
			"color": col})
	if due >= 3:
		out.append({"id": GROUP_REVIEW + str(g["id"]), "name": "Repaso de %s" % g["name"], "icon": "cerebro",
			"sub": "%d parejas esperando" % due, "sub2": "De sus temas", "color": Color("ffce6b")})
	return out

## Color de una materia con temas: el suyo, o el del primer tema.
func _group_color(g: Dictionary, kids: Array) -> Color:
	if str(g.get("color", "")) != "":
		return Color(str(g["color"]))
	return UiTheme.pack_color(str(kids[0]["id"])) if not kids.is_empty() else Color("9cc8ff")

## "Continuar": datos de la última sesión jugada si todavía hay algo que seguir, o {} si no.
## {sid, name, icon, color, level, steps}; `sid` "" es el recorrido general.
func _continue_info() -> Dictionary:
	if not Progress.has_last():
		return {}
	var sid: String = Progress.last_sid()
	if sid == "":
		var top: int = Levels.max_level()
		return {"sid": "", "name": "Recorrido general", "icon": "brujula", "color": Color("9cc8ff"),
			"level": mini(Progress.level(), top), "steps": top}
	if sid.begins_with(TOUR):
		var g: Dictionary = Packs.group_by_id(groups, sid.substr(TOUR.length()))
		if g.is_empty():
			return {}
		var kids: Array = Catalog.group_packs(packs, str(g["id"]))
		var steps_g: Array = Levels.group_steps(kids)
		var vg: int = Progress.grp_level(str(g["id"]))
		if steps_g.is_empty() or vg > steps_g.size():
			return {}   # completado: no hay nada que continuar
		return {"sid": sid, "name": "Recorrido de %s" % g["name"], "icon": "brujula",
			"color": _group_color(g, kids), "level": vg, "steps": steps_g.size()}
	var p: Dictionary = _pack(sid)
	if p.is_empty() or not Levels.is_open(p):
		return {}
	var steps_p: Array = Levels.steps_for(p)
	var vp: int = Progress.subj_level(sid)
	if steps_p.is_empty() or vp > steps_p.size():
		return {}
	return {"sid": sid, "name": p["name"], "icon": UiTheme.pack_icon(sid), "color": UiTheme.pack_color(sid),
		"level": vp, "steps": steps_p.size()}

func _continue_card() -> Dictionary:
	var info: Dictionary = _continue_info()
	if info.is_empty():
		return {}
	return {"id": ":continue", "name": "Continuar", "icon": info["icon"], "sub": info["name"],
		"sub2": "Nivel %d de %d" % [info["level"], info["steps"]],
		"frac": float(int(info["level"]) - 1) / float(maxi(int(info["steps"]), 1)), "color": info["color"]}

## Toca "Continuar": prepara la última sesión (en su nivel actual) y va al paso de modo.
func _continue() -> void:
	var info: Dictionary = _continue_info()
	if not info.is_empty():
		_play(str(info["sid"]))

## Barra de una tarjeta: los niveles hechos al jugar, o las parejas dominadas en el álbum.
func _frac(st: Dictionary) -> float:
	if _album_mode:
		return float(st["dom"]) / float(maxi(int(st["pairs"]), 1))
	return float(st["done_lv"]) / float(maxi(int(st["all_lv"]), 1))

func _themes_text(n: int) -> String:
	return "1 tema" if n == 1 else "%d temas" % n

func _subjects_text(n: int) -> String:
	return "1 materia" if n == 1 else "%d materias" % n

func _category_header(cat: String) -> Dictionary:
	var c: Dictionary = Catalog.category(cat)
	if c.is_empty():
		return {}
	return {"id": "hdr:" + cat, "header": true, "name": c["name"], "sub": c["sub"],
		"icon": c["icon"], "color": c["color"], "ink": c["ink"], "frame": c["frame"]}

## Loseta de una categoría: suma lo de todas sus materias y temas.
func _category_card(c: Dictionary, ents: Array) -> Dictionary:
	var st: Dictionary = Catalog.stats(Catalog.packs_of(ents))
	var locked: bool = int(st["open_n"]) == 0
	return {"id": "cat:" + str(c["id"]), "name": c["name"], "icon": c["icon"], "sub": _subjects_text(ents.size()),
		"sub2": "" if locked else "Dominadas %d de %d" % [int(st["dom"]), int(st["pairs"])],
		"sub3": "" if _album_mode else (("%d por repasar" % int(st["due"])) if int(st["due"]) > 0 else ""),
		"frac": _frac(st),
		"color": Color(str(c["color"])), "locked": locked,
		"info": "«%s» todavía no está disponible." % c["name"] if locked else ""}

## Tarjeta de una materia con temas: suma lo de todos sus temas.
func _group_card(g: Dictionary, kids: Array) -> Dictionary:
	var st: Dictionary = Catalog.stats(kids)
	var locked: bool = int(st["open_n"]) == 0
	return {"id": "grp:" + str(g["id"]), "name": g["name"], "icon": g["icon"], "sub": _themes_text(kids.size()),
		"sub2": "" if locked else "Dominadas %d de %d" % [int(st["dom"]), int(st["pairs"])],
		"sub3": "" if _album_mode else (("%d por repasar" % int(st["due"])) if int(st["due"]) > 0 else ""),
		"frac": _frac(st),
		"color": _group_color(g, kids),
		"locked": locked, "info": "«%s» todavía no está disponible." % g["name"] if locked else ""}

## Tarjeta de un paquete (materia suelta o tema).
func _pack_card(p: Dictionary) -> Dictionary:
	var steps: Array = Levels.steps_for(p)
	var v: int = Progress.subj_level(p["id"])
	var dom: int = 0
	for pr in p["pairs"]:
		if Progress.pair_stage(pr["id"]) == 2:
			dom += 1
	var locked: bool = not Levels.is_open(p)
	var pdue: int = 0 if locked else Levels.due_count(p)
	return {
		"id": p["id"], "name": p["name"], "icon": UiTheme.pack_icon(p["id"]),
		"sub": "No disponible" if locked else ("%d parejas" % (p["pairs"] as Array).size() if _album_mode else ("Completada" if v > steps.size() else "Nivel %d de %d" % [v, steps.size()])),
		"sub2": "" if locked else "Dominadas %d de %d" % [dom, (p["pairs"] as Array).size()],
		"sub3": ("%d por repasar" % pdue) if (pdue > 0 and not _album_mode) else ("Paquete propio" if bool(p.get("external", false)) else ""),
		"frac": (float(dom) / float(maxi((p["pairs"] as Array).size(), 1))) if _album_mode else (1.0 if v > steps.size() else float(v - 1) / float(maxi(steps.size(), 1))),
		"color": UiTheme.pack_color(p["id"]), "locked": locked,
		"info": "«%s» todavía no está disponible." % p["name"] if locked else ""}

## Ayuda: mesa 3D a la izquierda del álbum con los pasos para jugar. Solo informa.
func _go_help() -> void:
	state = S.HELP
	board.build_help(_help_pairs())
	ui.show_help()
	board.fly_to_station("help", 0.9 if board.station != "help" else 0.0)
	_show_pan_hint()

## Dos parejas para las fichas de ejemplo de la ayuda: las de Animales (sin leer).
func _help_pairs() -> Array:
	var p: Dictionary = _pack("ani")
	if p.is_empty() and not packs.is_empty():
		p = packs[0]
	return Packs.hydrate((p["pairs"] as Array).slice(0, 2)) if not p.is_empty() else []

## Acerca de: copyright, licencia y créditos, en rótulos planos a la izquierda de la ayuda.
func _go_about() -> void:
	state = S.ABOUT
	board.build_about()
	ui.show_about()
	board.fly_to_station("about", 0.9 if board.station != "about" else 0.0)

## Álbum: se navega el mismo árbol que en Materias (categorías → materias → temas) y la "hoja" es la
## mesa de parejas de un paquete, con las dominadas boca arriba. Así la mesa nunca tiene más de las
## parejas de un paquete (60 como máximo) y el suelo de cubos no crece con el catálogo.
func _go_album() -> void:
	_album_mode = true
	_nav.clear()
	_go_subjects()

## La mesa de parejas de un paquete. Sus texturas se cargan acá y se sueltan al salir.
func _open_album_pack(id: String) -> void:
	var p: Dictionary = _pack(id)
	if p.is_empty() or not Levels.is_open(p):
		return
	state = S.ALBUM
	Packs.release(_album_pairs)
	_album_pairs = Packs.hydrate(p["pairs"])
	var pairs: Array = []
	for pr in _album_pairs:
		pairs.append({"id": pr["id"], "a": pr["a"], "b": pr["b"], "fact": str(pr.get("fact", "")),
			"stage": Progress.pair_stage(pr["id"])})
	board.album_station.clear()   # suelta las fichas (y texturas) del paquete anterior
	board.mode_station.clear()    # el modo y el álbum comparten lugar: no deben verse a la vez en el vuelo
	board.forget_view("album")    # cada paquete empieza por arriba, no donde se dejó el anterior
	board.build_album([{"id": p["id"], "name": p["name"], "icon": UiTheme.pack_icon(p["id"]),
		"color": UiTheme.pack_color(p["id"]), "category": str(p.get("category", Packs.DEFAULT_CATEGORY)),
		"locked": false, "pairs": pairs}], false)   # sin cabecera de categoría: es un solo paquete
	board.fly_to_station("album", 0.9 if board.station != "album" else 0.0)
	ui.show_album()
	ui.set_album_back(["Categorías", "Materias", "Temas"][clampi(_nav.size(), 0, 2)])   # la lista a la que vuelve
	_show_pan_hint()

## Atrás desde la mesa de un paquete: vuelve a la lista de la que venía, a la izquierda.
func _close_album_pack() -> void:
	state = S.SUBJECTS
	_go_subjects()
	_release_album_later()

## La primera vez que se abre una lista larga: cómo se recorre (se recuerda en el guardado).
func _show_pan_hint() -> void:
	if bool(Progress.data.get("hint", false)):
		return
	Progress.data["hint"] = true
	Progress.save()
	ui.toast("Deslizá para recorrer y usá dos dedos para acercar.")

func _on_album_open(pr: Dictionary) -> void:
	ui.show_fact(pr["a"], pr["b"], str(pr.get("fact", "")))

## Cargar paquete: el selector de archivos del sistema (en Android, el de documentos) devuelve un .zip.
func _pick_pack() -> void:
	if _pack_dialog == null:
		_pack_dialog = FileDialog.new()
		_pack_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_pack_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_pack_dialog.use_native_dialog = true
		_pack_dialog.title = "Cargar paquete"
		_pack_dialog.add_filter("*.zip", "Paquetes de Fichitas", "application/zip,application/x-zip-compressed")
		_pack_dialog.file_selected.connect(_on_pack_file)
		add_child(_pack_dialog)
	_pack_dialog.popup_centered_ratio(0.85)

func _on_pack_file(path: String) -> void:
	var res: Dictionary = PackImport.import_file(path, Packs.official_ids())
	if not bool(res["ok"]):
		ui.toast(str(res["error"]))
		return
	packs = Packs.load_catalog()
	groups = Packs.load_groups()
	# Se abre la lista donde quedó la materia nueva para que se vea (por omisión, en Exploradores)
	var added: Dictionary = _pack(str(res["id"]))
	if not added.is_empty():
		_nav = ["cat:" + str(added["category"])]
		if str(added.get("group", "")) != "":
			_nav.append("grp:" + str(added["group"]))
		board.forget_view("subjects")
		board.forget_view("themes")
	_go_subjects()
	ui.toast("«%s» agregada: %d parejas." % [res["name"], res["pairs"]])

## Prepara la sesión y lleva al paso "¿Cómo quieres jugar?".
## `origin` es la estación a la que vuelve "Atrás" si no se empieza la partida.
func _play(sid: String, origin: int = S.SUBJECTS) -> void:
	if not _prepare(sid):
		return
	_go_mode(origin)

## Calcula las parejas del nivel y deja la sesión lista. Devuelve false si no hay
## suficientes parejas para jugar.
func _prepare(sid: String) -> bool:
	cur_sid = sid
	cur_review = false
	cur_group = ""
	var pairs: Array = []
	var label: String = ""
	var last_level: int = Levels.max_level()
	if sid == "":
		cur_level = clampi(Progress.level(), 1, Levels.max_level())
		pairs = Levels.pick_general(packs, cur_level)
		label = "Nivel %d" % cur_level
	elif sid.begins_with(TOUR):
		var g: Dictionary = Packs.group_by_id(groups, sid.substr(TOUR.length()))
		if g.is_empty():
			return false
		var kids: Array = Catalog.group_packs(packs, str(g["id"]))
		var steps_g: Array = Levels.group_steps(kids)
		if steps_g.is_empty():
			return false
		last_level = steps_g.size()
		var vg: int = Progress.grp_level(str(g["id"]))
		cur_level = 1 if vg > steps_g.size() else vg
		pairs = Levels.pick_group(kids, cur_level)
		cur_group = str(g["id"])
		label = "%s · Nivel %d" % [g["name"], cur_level]
	else:
		var p: Dictionary = _pack(sid)
		if p.is_empty():
			return false
		var steps: Array = Levels.steps_for(p)
		last_level = steps.size()
		var v: int = Progress.subj_level(sid)
		cur_level = 1 if v > steps.size() else v
		pairs = Levels.pick_subject(p, cur_level)
		label = "%s · Nivel %d" % [p["name"], cur_level]
	if pairs.size() < 3:
		return false
	var hydrated: Array = Packs.hydrate(pairs)
	if hydrated.size() < 3:
		return false
	cur_last = cur_level >= last_level
	Packs.release(_pending_pairs)
	Packs.release(cur_pairs)
	_pending_pairs = hydrated
	_pending_label = label
	return true

## Icono y color de la sesión actual (repaso, recorrido general o una materia).
func _session_look() -> Dictionary:
	if cur_review:
		return {"icon": "cerebro", "color": Color("ffce6b")}
	if cur_sid == "":
		return {"icon": "brujula", "color": Color("9cc8ff")}
	if _is_tour():
		var g: Dictionary = Packs.group_by_id(groups, cur_group)
		return {"icon": "brujula", "color": _group_color(g, Catalog.group_packs(packs, cur_group))}
	return {"icon": UiTheme.pack_icon(cur_sid), "color": UiTheme.pack_color(cur_sid)}

## Nombre de la sesión actual: la materia, el recorrido general o el repaso.
func _session_name() -> String:
	if cur_review:
		return "Repaso" if cur_group == "" else "Repaso de %s" % _group_name()
	if cur_sid == "":
		return "Recorrido general"
	if _is_tour():
		return "Recorrido de %s" % _group_name()
	return str(_pack(cur_sid)["name"])

func _is_tour() -> bool:
	return cur_sid.begins_with(TOUR)

func _group_name() -> String:
	return str(Packs.group_by_id(groups, cur_group).get("name", ""))

## Nombre de lo que se está recorriendo (la materia o el tema), para los mensajes de la victoria.
func _subject_name() -> String:
	return _group_name() if _is_tour() else str(_pack(cur_sid)["name"])

## Niveles de la sesión actual: los de su materia con temas o los de su paquete.
func _steps_now() -> Array:
	if _is_tour():
		return Levels.group_steps(Catalog.group_packs(packs, cur_group))
	return Levels.steps_for(_pack(cur_sid))

## Guarda el nivel de la sesión actual donde corresponde: general, recorrido de materia o paquete.
func _store_level(v: int) -> void:
	if cur_sid == "":
		Progress.data["level"] = v
	elif _is_tour():
		Progress.set_grp_level(cur_group, v)
	else:
		(Progress.data["subj"] as Dictionary)[cur_sid] = v

## Rótulo plano que va sobre una mesa: lo que antes decía la barra superior 2D.
func _title_data(name: String, sub: String) -> Dictionary:
	var look: Dictionary = _session_look()
	var col: Color = look["color"]
	return {"name": name, "sub": sub, "icon": look["icon"], "color": col, "ink": col.darkened(0.62)}

## Detalle de la sesión que se muestra en el rótulo del paso de modo.
func _pending_detail() -> String:
	if cur_review:
		return "%s · %d parejas" % [_session_name(), _pending_pairs.size()]
	return "%s · Nivel %d" % [_session_name(), cur_level]

## Estación del modo: la cámara se detiene sobre las dos losetas y espera la elección.
func _go_mode(origin: int) -> void:
	_mode_from = origin
	state = S.MODE
	Packs.release(_album_pairs)   # el álbum comparte lugar con el modo: se vacía antes de armarlo
	_album_pairs = []
	board.album_station.clear()
	ui.show_mode()
	board.build_mode(str(Progress.data["mode"]), _title_data("¿Cómo quieres jugar?", _pending_detail()))
	board.fly_to_station("mode", 0.9 if board.station != "mode" else 0.0)

func _on_mode_chosen(m: String) -> void:
	if state != S.MODE:
		return  # un segundo toque no debe reiniciar la partida que acaba de arrancar
	state = S.GAME
	_remember_mode(m)
	_start(_pending_pairs, _pending_label)

## Repaso: hasta 10 parejas pendientes, en una sola sesión. Sin `gid`, de todas las materias
## abiertas; con él, solo de los temas de esa materia.
func _play_review(gid: String = "") -> void:
	if gid != "" and Packs.group_by_id(groups, gid).is_empty():
		return
	var due: Array = Levels.due_pairs(packs if gid == "" else Catalog.group_packs(packs, gid))
	if due.size() < 3:
		return
	var chosen: Array = Packs.hydrate(due.slice(0, mini(10, due.size())))
	if chosen.size() < 3:
		return
	Packs.release(_pending_pairs)
	Packs.release(cur_pairs)
	cur_review = true
	cur_sid = ""
	cur_group = gid
	cur_level = 0
	cur_last = true
	_pending_pairs = chosen
	_pending_label = "Repaso"
	_go_mode(S.SUBJECTS)

func _start(pairs: Array, label: String) -> void:
	cur_pairs = pairs
	if not cur_review:
		Progress.set_last(cur_sid)   # para "Continuar" en el nivel 0
	var from_win: bool = state == S.WIN
	state = S.GAME
	board.mode = str(Progress.data["mode"])
	var mode_name: String = "Memoria" if board.mode == "mem" else "Asociación"
	var tname: String = _session_name()
	var tsub: String = "%d parejas · %s" % [pairs.size(), mode_name] if cur_review else "Nivel %d · %s" % [cur_level, mode_name]
	board.set_title(_title_data(tname, tsub))   # va en la franja de la mesa del tablero
	ui.show_hud()
	# Desde el paso de modo, la cámara baja hasta el tablero; desde la victoria, vuelve a la izquierda
	# (más corto: al repetir nivel el jugador ya conoce el camino)
	board.fly_to_station("game", 0.85 if from_win else 0.95)
	board.start(pairs, 0.4 if from_win else 0.78)

func _on_won() -> void:
	state = S.WIN
	var msg: String
	var btn: String
	var btn_icon: String = "siguiente"
	var btn_sub: String = ""
	if cur_review:
		msg = "Has repasado %d parejas." % cur_pairs.size()
		btn = "Volver a materias"
		btn_icon = "juego"
		btn_sub = "Elige una asignatura"
	else:
		if cur_sid != "" and cur_last:
			_store_level(_steps_now().size() + 1)
			Progress.save()
		msg = "Has emparejado %d parejas." % cur_pairs.size()
		if cur_last:
			msg = ("Has completado todos los niveles de %s. ¡Gran trabajo!" % _subject_name()) if cur_sid != "" else "Has recorrido todas las colecciones disponibles. ¡Gran trabajo!"
		btn = "Siguiente nivel"
		btn_sub = "Nivel %d" % (cur_level + 1)
		if cur_last:
			btn = "Volver a materias" if cur_sid != "" else "Volver al menú"
			btn_icon = "juego" if cur_sid != "" else "home"
			btn_sub = "Elige una asignatura" if cur_sid != "" else "Elige qué quieres hacer"
	var title: String = "¡Repaso completado!" if cur_review else "¡Nivel %d completado!" % cur_level
	# La victoria es una estación del mundo: una mesa a la derecha del tablero, como una
	# materia del álbum, con todas las parejas del nivel (dominadas o boca abajo).
	ui.hide_all()
	var look: Dictionary = _session_look()
	var col: Color = look["color"]
	board.build_win({"title": title, "msg": msg, "button": btn, "button_icon": btn_icon, "button_sub": btn_sub, "name": _session_name(),
		"icon": look["icon"], "color": col, "ink": col.darkened(0.62), "pairs": _win_pairs()})
	board.fly_to_station("win", 0.9)

## Todas las parejas de la sesión con su dominio actual: las dominadas van boca arriba
## y el resto boca abajo, como en el álbum.
func _win_pairs() -> Array:
	var out: Array = []
	for pr in cur_pairs:
		out.append({"a": pr["a"], "b": pr["b"], "stage": Progress.pair_stage(pr["id"])})
	return out

func _on_next() -> void:
	if cur_review:
		_go_subjects()
		return
	if cur_last:
		# El recorrido general entra desde materias con `cur_sid == ""`: manda el origen,
		# no el id de la sesión (si no, volvería al menú principal).
		if _mode_from == S.SUBJECTS:
			_go_subjects()
		else:
			_go_menu()
		return
	_store_level(cur_level + 1)
	Progress.save()
	# Siguiente nivel: se conserva el modo elegido, sin volver al paso de modo.
	if not _prepare(cur_sid):
		if cur_sid == "":
			_go_menu()
		else:
			_go_subjects()
		return
	_start(_pending_pairs, _pending_label)

## En escritorio y en web no hay botón Atrás: Esc hace lo mismo que el de la interfaz.
## En el menú no hace nada (cerrar el juego es cosa de la ventana, no de una tecla).
func _unhandled_key_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k == null or not k.pressed or k.echo or k.keycode != KEY_ESCAPE or state == S.MENU:
		return
	get_viewport().set_input_as_handled()
	_on_back()

func _on_back() -> void:
	match state:
		S.MODE:
			if _mode_from == S.MENU:
				_go_menu()
			else:
				_go_subjects()
		S.GAME, S.WIN:
			if _mode_from == S.SUBJECTS:
				_go_subjects()
			else:
				_go_menu()
		S.SUBJECTS:
			if not _nav.is_empty():
				_close_level()
			else:
				_go_menu()
		S.HELP, S.ABOUT:
			_go_menu()
		S.ALBUM:
			if not ui.close_fact():
				_close_album_pack()

## Suelta las texturas del álbum recién al terminar el vuelo de salida: si se vaciara en el
## acto, la mesa desaparecería mientras la cámara todavía la está dejando atrás.
func _release_album_later() -> void:
	await get_tree().create_timer(1.0).timeout
	if state != S.ALBUM:
		Packs.release(_album_pairs)
		_album_pairs = []
		board.album_station.clear()
