class_name DevKnobs
extends RefCounted
## Tabla de perillas del taller de desarrollo (`scenes/dev_taller.tscn`).
## Cada perilla sabe leer y escribir un valor ajustable y qué hay que refrescar después:
##   "cam"    -> nada: la cámara relee el valor en cada cuadro.
##   "layout" -> volver a construir la estación visible (rehornea las caras).
##   "floor"  -> regenerar el suelo de cubos.
## `key` es la expresión GDScript del valor (`Board.TILT`): sirve de clave al guardar
## el ajuste y de texto al imprimir el bloque para pegar en el código.
## Para agregar un ajuste nuevo alcanza con sumar un diccionario acá.

static func all() -> Array:
	return [
		# ---------- Cámara ----------
		_knob("cam", "Inclinación de la cámara", "Board.TILT", 0.0, 0.9, 0.01,
			func() -> float: return Board.TILT, func(v: float) -> void: Board.TILT = v),
		_knob("cam", "Campo de visión (FOV)", "Board.FOV", 20.0, 55.0, 0.5,
			func() -> float: return Board.FOV, func(v: float) -> void: Board.FOV = v),
		_knob("cam", "Distancia del menú", "Board.MENU_DIST", 6.0, 40.0, 0.5,
			func() -> float: return Board.MENU_DIST, func(v: float) -> void: Board.MENU_DIST = v),
		_knob("cam", "Arco de vuelo (ganancia)", "Board.ARC_GAIN", 0.0, 0.6, 0.01,
			func() -> float: return Board.ARC_GAIN, func(v: float) -> void: Board.ARC_GAIN = v),
		_knob("cam", "Arco de vuelo (máximo)", "Board.ARC_MAX", 0.0, 12.0, 0.5,
			func() -> float: return Board.ARC_MAX, func(v: float) -> void: Board.ARC_MAX = v),
		_knob("cam", "Recorrido mínimo para el arco", "Board.ARC_MIN_TRAVEL", 0.0, 12.0, 0.5,
			func() -> float: return Board.ARC_MIN_TRAVEL,
			func(v: float) -> void: Board.ARC_MIN_TRAVEL = v),
		_knob("cam", "Duración del deslizamiento entre rondas", "Board.GLIDE_SECS", 0.1, 1.5, 0.05,
			func() -> float: return Board.GLIDE_SECS,
			func(v: float) -> void: Board.GLIDE_SECS = v),
		_knob("cam", "Alcance de las sombras", "Board.SHADOW_REACH", 1.0, 20.0, 0.5,
			func() -> float: return Board.SHADOW_REACH, func(v: float) -> void: Board.SHADOW_REACH = v),
		_knob("cam", "Filas visibles en el tablero", "Board.FIT_ROWS", 1.0, 8.0, 0.1,
			func() -> float: return Board.FIT_ROWS, func(v: float) -> void: Board.FIT_ROWS = v),
		_knob("cam", "Aire del paneo (tablero)", "Board.PAN_PAD_Y", 0.0, 0.5, 0.01,
			func() -> float: return Board.PAN_PAD_Y, func(v: float) -> void: Board.PAN_PAD_Y = v),
		_knob("cam", "Materias: alejamiento", "StationSubjects.FIT_MARGIN", 0.8, 3.0, 0.05,
			func() -> float: return StationSubjects.FIT_MARGIN,
			func(v: float) -> void: StationSubjects.FIT_MARGIN = v),
		_knob("cam", "Materias: filas que caben", "StationSubjects.FIT_ROWS", 0.5, 6.0, 0.1,
			func() -> float: return StationSubjects.FIT_ROWS,
			func(v: float) -> void: StationSubjects.FIT_ROWS = v),
		_knob("cam", "Materias: aire lateral", "StationSubjects.FIT_PAD_W", 0.0, 2.0, 0.05,
			func() -> float: return StationSubjects.FIT_PAD_W,
			func(v: float) -> void: StationSubjects.FIT_PAD_W = v),
		_knob("cam", "Álbum: alejamiento", "StationAlbum.FIT_MARGIN", 0.6, 2.5, 0.05,
			func() -> float: return StationAlbum.FIT_MARGIN,
			func(v: float) -> void: StationAlbum.FIT_MARGIN = v),
		_knob("cam", "Álbum: alto visible", "StationAlbum.FIT_VIEW_H", 3.0, 16.0, 0.25,
			func() -> float: return StationAlbum.FIT_VIEW_H,
			func(v: float) -> void: StationAlbum.FIT_VIEW_H = v),
		_knob("cam", "Ayuda: alejamiento", "StationHelp.FIT_MARGIN", 0.8, 3.0, 0.05,
			func() -> float: return StationHelp.FIT_MARGIN,
			func(v: float) -> void: StationHelp.FIT_MARGIN = v),
		_knob("cam", "Ayuda: alto visible", "StationHelp.FIT_VIEW_H", 2.0, 10.0, 0.05,
			func() -> float: return StationHelp.FIT_VIEW_H,
			func(v: float) -> void: StationHelp.FIT_VIEW_H = v),
		_knob("cam", "Modo: aire lateral", "StationMode.FIT_PAD_W", 0.0, 8.0, 0.1,
			func() -> float: return StationMode.FIT_PAD_W,
			func(v: float) -> void: StationMode.FIT_PAD_W = v),
		_knob("cam", "Victoria: aire lateral", "StationWin.FIT_PAD_W", 0.0, 4.0, 0.05,
			func() -> float: return StationWin.FIT_PAD_W,
			func(v: float) -> void: StationWin.FIT_PAD_W = v),
		_knob("cam", "Victoria: alejamiento", "StationWin.FIT_MARGIN", 0.6, 2.5, 0.05,
			func() -> float: return StationWin.FIT_MARGIN,
			func(v: float) -> void: StationWin.FIT_MARGIN = v),
		_knob("cam", "Victoria: alto visible", "StationWin.FIT_VIEW_H", 3.0, 16.0, 0.25,
			func() -> float: return StationWin.FIT_VIEW_H,
			func(v: float) -> void: StationWin.FIT_VIEW_H = v),
		_knob("cam", "Paneo vertical de las listas", "StationSubjects.PAN_PAD_Y", 0.0, 0.4, 0.01,
			func() -> float: return StationSubjects.PAN_PAD_Y,
			func(v: float) -> void:
				StationSubjects.PAN_PAD_Y = v
				StationAlbum.PAN_PAD_Y = v
				StationHelp.PAN_PAD_Y = v
				StationWin.PAN_PAD_Y = v),

		# ---------- Mesas y losetas ----------
		_knob("layout", "Ancho de la loseta", "Cards.TILE_W", 1.5, 6.0, 0.05,
			func() -> float: return Cards.TILE_W, func(v: float) -> void: Cards.TILE_W = v),
		_knob("layout", "Separación entre losetas", "Cards.TILE_GAP", 0.0, 0.8, 0.01,
			func() -> float: return Cards.TILE_GAP, func(v: float) -> void: Cards.TILE_GAP = v),
		_knob("layout", "Alto de las acciones", "Cards.ACTION_H", 0.5, 2.5, 0.05,
			func() -> float: return Cards.ACTION_H, func(v: float) -> void: Cards.ACTION_H = v),
		_knob("layout", "Alto de las materias", "Cards.SUBJECT_H", 0.6, 3.0, 0.05,
			func() -> float: return Cards.SUBJECT_H, func(v: float) -> void: Cards.SUBJECT_H = v),
		_knob("layout", "Aire entre mesas apiladas", "TileLook.TABLE_GAP", 0.0, 2.5, 0.05,
			func() -> float: return TileLook.TABLE_GAP, func(v: float) -> void: TileLook.TABLE_GAP = v),
		_knob("layout", "Menú: alto del rótulo", "StationMenu.LABEL_H", 0.5, 1.6, 0.05,
			func() -> float: return StationMenu.LABEL_H, func(v: float) -> void: StationMenu.LABEL_H = v),
		_knob("layout", "Álbum: casilla de ficha", "StationAlbum.PITCH", 0.5, 1.5, 0.02,
			func() -> float: return StationAlbum.PITCH, func(v: float) -> void: StationAlbum.PITCH = v),
		_knob("layout", "Álbum: aire entre parejas", "StationAlbum.PAIR_GAP", 0.0, 1.0, 0.02,
			func() -> float: return StationAlbum.PAIR_GAP, func(v: float) -> void: StationAlbum.PAIR_GAP = v),
		_knob("layout", "Álbum: alto de la cabecera", "StationAlbum.HEAD_H", 0.6, 2.0, 0.05,
			func() -> float: return StationAlbum.HEAD_H, func(v: float) -> void: StationAlbum.HEAD_H = v),
		_knob("layout", "Ayuda: alto de cada paso", "StationHelp.ROW_H", 0.6, 2.0, 0.02,
			func() -> float: return StationHelp.ROW_H, func(v: float) -> void: StationHelp.ROW_H = v),
		_knob("layout", "Ayuda: aire entre pasos", "StationHelp.GAP", 0.0, 0.5, 0.01,
			func() -> float: return StationHelp.GAP, func(v: float) -> void: StationHelp.GAP = v),
		# La cuadrícula de fichas de la victoria es la del álbum: se ajusta con sus perillas.
		_knob("layout", "Victoria: alto del botón", "StationWin.BTN_H", 0.4, 1.6, 0.02,
			func() -> float: return StationWin.BTN_H, func(v: float) -> void: StationWin.BTN_H = v),
		_knob("layout", "Victoria: alto de la cabecera", "StationWin.HEAD_H", 0.8, 3.0, 0.05,
			func() -> float: return StationWin.HEAD_H, func(v: float) -> void: StationWin.HEAD_H = v),
		_knob("layout", "Victoria: cabecera con mensaje largo", "StationWin.HEAD_H_LONG", 0.8, 3.5, 0.05,
			func() -> float: return StationWin.HEAD_H_LONG,
			func(v: float) -> void: StationWin.HEAD_H_LONG = v),
		_knob("layout", "Modo: alto del rótulo", "StationMode.LABEL_H", 0.5, 2.0, 0.05,
			func() -> float: return StationMode.LABEL_H,
			func(v: float) -> void: StationMode.LABEL_H = v),
		_knob("layout", "Modo: aire vertical del encuadre", "StationMode.FIT_PAD_H", 0.0, 4.0, 0.1,
			func() -> float: return StationMode.FIT_PAD_H,
			func(v: float) -> void: StationMode.FIT_PAD_H = v),
		_knob("layout", "Álbum: alto del rótulo", "StationAlbum.TITLE_H", 0.5, 2.0, 0.05,
			func() -> float: return StationAlbum.TITLE_H,
			func(v: float) -> void: StationAlbum.TITLE_H = v),
		_knob("layout", "Álbum: alto del rótulo de categoría", "StationAlbum.CAT_HEAD_H", 0.6, 2.5, 0.05,
			func() -> float: return StationAlbum.CAT_HEAD_H,
			func(v: float) -> void: StationAlbum.CAT_HEAD_H = v),
		_knob("layout", "Álbum: aire bajo la cabecera", "StationAlbum.HEAD_GAP", 0.0, 0.8, 0.01,
			func() -> float: return StationAlbum.HEAD_GAP,
			func(v: float) -> void: StationAlbum.HEAD_GAP = v),
		_knob("layout", "Álbum: aire entre secciones", "StationAlbum.SEC_GAP", 0.0, 1.5, 0.05,
			func() -> float: return StationAlbum.SEC_GAP,
			func(v: float) -> void: StationAlbum.SEC_GAP = v),
		_knob("layout", "Ayuda: alto de la cabecera", "StationHelp.SEC_HEAD_H", 0.6, 2.5, 0.05,
			func() -> float: return StationHelp.SEC_HEAD_H,
			func(v: float) -> void: StationHelp.SEC_HEAD_H = v),
		_knob("layout", "Ayuda: casilla de la demo", "StationHelp.DEMO_PITCH", 0.4, 1.4, 0.02,
			func() -> float: return StationHelp.DEMO_PITCH,
			func(v: float) -> void: StationHelp.DEMO_PITCH = v),
		_knob("layout", "Ayuda: alto de las fichas de la demo", "StationHelp.DEMO_TILES_H", 0.4, 2.0, 0.02,
			func() -> float: return StationHelp.DEMO_TILES_H,
			func(v: float) -> void: StationHelp.DEMO_TILES_H = v),
		_knob("layout", "Ayuda: alto del pie de la demo", "StationHelp.CAPTION_H", 0.1, 1.2, 0.02,
			func() -> float: return StationHelp.CAPTION_H,
			func(v: float) -> void: StationHelp.CAPTION_H = v),

		# ---------- Suelo ----------
		_knob("floor", "Distancia mesa-suelo (SINK)", "FloorCubes.SINK", 0.0, 8.0, 0.1,
			func() -> float: return FloorCubes.SINK,
			func(v: float) -> void: FloorCubes.set_sink(v)),
		_knob("floor", "Relieve cercano", "FloorCubes.NEAR_RISE", 0.0, 2.5, 0.02,
			func() -> float: return FloorCubes.NEAR_RISE,
			func(v: float) -> void: FloorCubes.NEAR_RISE = v),
		_knob("floor", "Relieve lejano", "FloorCubes.FAR_RISE", 0.0, 6.0, 0.05,
			func() -> float: return FloorCubes.FAR_RISE,
			func(v: float) -> void: FloorCubes.FAR_RISE = v),
		_knob("floor", "Dónde empieza el relieve lejano", "FloorCubes.RISE_START", 0.0, 6.0, 0.1,
			func() -> float: return FloorCubes.RISE_START,
			func(v: float) -> void: FloorCubes.RISE_START = v),
		_knob("floor", "Dónde termina el relieve", "FloorCubes.RISE_END", 2.0, 15.0, 0.5,
			func() -> float: return FloorCubes.RISE_END,
			func(v: float) -> void: FloorCubes.RISE_END = v),
		_knob("floor", "Reparto de alturas", "FloorCubes.DEPTH_POW", 0.5, 4.0, 0.05,
			func() -> float: return FloorCubes.DEPTH_POW,
			func(v: float) -> void: FloorCubes.DEPTH_POW = v),
		_knob("floor", "Mezcla con la niebla", "FloorCubes.FADE", 0.0, 1.0, 0.01,
			func() -> float: return FloorCubes.FADE, func(v: float) -> void: FloorCubes.FADE = v),
		_knob("floor", "Palidez junto a la mesa", "FloorCubes.NEAR_PALE", 0.0, 0.6, 0.01,
			func() -> float: return FloorCubes.NEAR_PALE,
			func(v: float) -> void: FloorCubes.NEAR_PALE = v),
		_knob("floor", "Aclarado de los altos", "FloorCubes.TALL_LIGHT", 0.0, 0.6, 0.01,
			func() -> float: return FloorCubes.TALL_LIGHT,
			func(v: float) -> void: FloorCubes.TALL_LIGHT = v),
		_knob("floor", "Margen libre de las mesas", "FloorCubes.CLEAR_MARGIN", 0.0, 1.5, 0.05,
			func() -> float: return FloorCubes.CLEAR_MARGIN,
			func(v: float) -> void: FloorCubes.CLEAR_MARGIN = v),
	]

static func _knob(group: String, label: String, key: String, lo: float, hi: float, step: float,
		getter: Callable, setter: Callable) -> Dictionary:
	return {"group": group, "label": label, "key": key, "min": lo, "max": hi, "step": step,
		"get": getter, "set": setter}

static var _class_files: Dictionary = {}   # clase -> script que la declara

## Script dueño de una clave: `Board.TILT` -> `res://scripts/board.gd`.
## Sirve para agrupar el bloque que imprime el taller y para comprobar que la clave existe.
static func script_path(key: String) -> String:
	var cls: String = key.get_slice(".", 0)
	if _class_files.is_empty():
		var dir := DirAccess.open("res://scripts")
		if dir == null:
			return ""
		var re := RegEx.new()
		re.compile("(?m)^class_name\\s+(\\w+)")
		for f in dir.get_files():
			if not f.ends_with(".gd"):
				continue
			var txt: String = FileAccess.get_file_as_string("res://scripts/" + f)
			var m := re.search(txt)
			if m != null:
				_class_files[m.get_string(1)] = "res://scripts/" + f
	return str(_class_files.get(cls, ""))
