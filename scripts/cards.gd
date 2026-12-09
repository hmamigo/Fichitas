# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

class_name Cards
extends RefCounted
## Caras 2D de las losetas del mundo. Se dibujan con los controles del tema y se
## hornean una sola vez (FaceTex). No llevan botones ni filo dorado: el filo lo
## pone la losa 3D y el toque lo resuelve `Pick3D`.

static var _th: Theme

# ---------- Patrón de las losetas del mundo ----------
# Una sola fuente de verdad para el tamaño de las losetas: todas comparten ancho y separación,
# y hay dos alturas (acción compacta y materia). Las estaciones (`StationMenu`, `StationMode`,
# `StationSubjects`) leen estas constantes en vez de tener las suyas, así los botones siguen el
# mismo patrón. La textura de cada cara mide `unidades × PX` píxeles.
const PX := 128                 # píxeles de la cara por unidad del mundo
# Ajustables en caliente desde el taller de desarrollo (`scenes/dev_taller.tscn`):
# son `static var` para que el panel pueda cambiarlas sin recompilar.
static var TILE_W := 4.5        # ancho de toda loseta
static var TILE_GAP := 0.3      # separación entre losetas de una misma mesa
static var ACTION_H := 1.5      # alto de las acciones (menú, paso de modo y botón de victoria)
static var SUBJECT_H := 1.5     # alto de las tarjetas de materia

# Resolución de las caras horneadas con texto chico (victoria y ayuda): se dibujan al doble.
# Las medidas de diseño van en píxeles base y la textura mide K veces más.
const WIN_K := 2
const HELP_K := 2

# Colores propios de las caras (el resto sale de `UiTheme`).
const BADGE_BG := UiTheme.CREAM          # fondo de la insignia del icono de una materia
const BAR_FILL := Color("f0b232")        # relleno de la barra de progreso de las materias
const MORE_BG := Color("fff7e3")         # cara de la ficha resumen "+N"

# ---------- Calibración manual ----------
# Todas las medidas de diseño en píxeles base (128 px = 1 unidad del mundo). Cambiá un valor
# aquí y se aplica a todas las caras de ese tipo; no hay que buscar números dentro de las funciones.

# Acción (menú y paso de modo): icono a la izquierda; título y subtítulo en columna.
const ACTION_PAD_X := 30#18        # margen lateral
const ACTION_PAD_Y := 8         # margen arriba y abajo
const ACTION_ICON := 60 #54         # lado del icono
const ACTION_DOT := 30          # punto de color, si la acción lleva punto en vez de icono
const ACTION_GAP := 32 #14          # icono <-> texto
const ACTION_TEXT_SEP := -10 #4      # título <-> subtítulo
const ACTION_TITLE_MAX := 36    # tamaño de fuente del título (se encoge si no cabe)
const ACTION_TITLE_MIN := 26
const ACTION_SUB_MIN := 24      # el máximo del subtítulo es UiTheme.T_SMALL

# Materia (lista de Materias).
const SUBJECT_PAD_X := 30 #12
const SUBJECT_PAD_Y := 8 #10
const SUBJECT_GAP := 32 #14         # insignia <-> texto
const SUBJECT_TEXT_SEP := -10 #3     # entre líneas de texto
const SUBJECT_BADGE := 76       # lado de la insignia del icono
const SUBJECT_BADGE_ICON := 60 #48
const SUBJECT_TITLE_MIN := 22
const SUBJECT_BAR_H := 14
const SUBJECT_BAR_GAP := 8              # hueco visible entre el último texto y la barra
const SUBJECT_BAR_AT_BOTTOM := true     # true: la barra se pega al borde inferior; false: justo bajo el texto

# Rótulo plano (cabeceras de mesa): se escala con el alto (`sc` = h / 128).
const LABEL_PAD_X := 30 #8
const LABEL_PAD_TOP := 8 #2
const LABEL_PAD_BOTTOM := 8 #6
const LABEL_ICON := 70
const LABEL_GAP := 14           # icono <-> texto
const LABEL_BAR_SEP := 8        # fila <-> barra
const LABEL_TEXT_SEP := -10 #0       # título <-> subtítulo
const LABEL_TITLE_MAX := 44
const LABEL_TITLE_MIN := 20
const LABEL_SUB_MAX := 30
const LABEL_SUB_MIN := 16
const LABEL_ICON_RESERVED := 84.0   # ancho que quita el icono al texto
const LABEL_BAR_H := 14         # barra de progreso
const LABEL_LINE_H := 7         # línea de color (sin progreso)
const LABEL_BAR_R := 8
# Relieve falso de las letras de los rótulos: sombra desplazada + filete claro en el horneado.
# No es geometría: el rótulo sigue siendo plano. 0 lo apaga. Ajustable en el taller (layout).
static var LABEL_RAISE := 1.5

static func theme() -> Theme:
	if _th == null:
		_th = UiTheme.build()
	return _th

static func _label(text: String, size: int, color: Color, title: bool = false, raise: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if title:
		l.add_theme_font_override("font", UiTheme.title_font())
	if raise > 0.0:
		# Se hornea una vez: en reposo no cuesta nada y el rótulo sigue sin grosor.
		var shadow: Color = color.darkened(0.62)
		shadow.a = 0.42
		var rim: Color = color.lerp(Color.WHITE, 0.82)
		rim.a = 0.30
		l.add_theme_color_override("font_shadow_color", shadow)
		l.add_theme_constant_override("shadow_offset_x", maxi(1, roundi(raise)))
		l.add_theme_constant_override("shadow_offset_y", maxi(1, roundi(raise)))
		l.add_theme_constant_override("shadow_outline_size", 1)
		l.add_theme_color_override("font_outline_color", rim)
		l.add_theme_constant_override("outline_size", 1)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func _icon(name: String, size: int, col: Color) -> TextureRect:
	var t := TextureRect.new()
	t.texture = UiTheme.icon(name, size, col)
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## Cara de la loseta: color de la materia con filo fino. El borde redondeado lo
## recorta la malla de la cara, así que aquí no hace falta radio grande.
static func _face_box(col: Color, locked: bool = false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col.lightened(0.08)
	s.set_corner_radius_all(10)
	s.border_color = Color("d7dce6") if locked else col.lightened(0.62)
	s.set_border_width_all(3)
	return s

static func _root(w: int, h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.size = Vector2(w, h)
	c.theme = theme()
	return c

## Fondo plano a sangre: el recorte redondeado lo hace la malla, y así las
## esquinas de la textura no muestran el color de limpieza del viewport.
static func _bg(root: Control, col: Color) -> void:
	var bg := ColorRect.new()
	bg.color = col
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)

## Márgenes de un MarginContainer en una sola llamada.
static func _margins(m: MarginContainer, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_bottom", bottom)
	return m

## Cara de loseta: fondo a sangre + panel con el color y el filo fino. Devuelve el panel,
## donde va el contenido. Lo usan las materias, las acciones y el botón de la victoria.
static func _tile_face(root: Control, col: Color, locked: bool = false) -> PanelContainer:
	_bg(root, col.lightened(0.08))
	var pc := PanelContainer.new()
	pc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pc.add_theme_stylebox_override("panel", _face_box(col, locked))
	root.add_child(pc)
	return pc

## Barra plana de `h` px de alto: de progreso si `frac` está entre 0 y 1 (pista translúcida y
## relleno más oscuro) y, con `frac` negativo, una línea de color. Nada de esto se toca.
static func _bar(h: float, radius: int, col: Color, frac: float) -> Control:
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, h)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track := Panel.new()
	track.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tb := StyleBoxFlat.new()
	tb.bg_color = Color(col.r, col.g, col.b, 0.6 if frac >= 0.0 else 0.95)
	tb.set_corner_radius_all(radius)
	track.add_theme_stylebox_override("panel", tb)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(track)
	if frac > 0.0:
		var fill := Panel.new()
		fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fill.anchor_right = clampf(frac, 0.0, 1.0)
		var fb := StyleBoxFlat.new()
		fb.bg_color = col.darkened(0.12)
		fb.set_corner_radius_all(radius)
		fill.add_theme_stylebox_override("panel", fb)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(fill)
	return bar

## Tarjeta de una materia: insignia con el icono a la izquierda y el texto a la derecha.
static func subject(d: Dictionary, w: int, h: int) -> Control:
	var locked: bool = bool(d.get("locked", false))
	var col: Color = d["color"]
	if locked:
		col = col.lerp(UiTheme.LOCKED, 0.55)
	var ink: Color = UiTheme.INK if not locked else UiTheme.INK.lerp(Color.WHITE, 0.15)
	var root := _root(w, h)
	var pc := _tile_face(root, col, locked)
	var m := _margins(MarginContainer.new(), SUBJECT_PAD_X, SUBJECT_PAD_Y, SUBJECT_PAD_X, SUBJECT_PAD_Y)
	pc.add_child(m)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", SUBJECT_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(row)
	row.add_child(_subject_badge(d, col, ink))
	row.add_child(_subject_texts(d, ink, locked, w))
	if locked:
		var lk := _icon("lock", 34, UiTheme.INK)
		lk.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
		root.add_child(lk)
	return root

## Insignia de una materia: el icono (o su nombre, si no tiene) en un cuadrado crema con filo.
static func _subject_badge(d: Dictionary, col: Color, ink: Color) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(SUBJECT_BADGE, SUBJECT_BADGE)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := StyleBoxFlat.new()
	bs.bg_color = BADGE_BG
	bs.set_corner_radius_all(24)
	bs.border_color = col.darkened(0.14)
	bs.set_border_width_all(3)
	bs.set_content_margin_all(4)
	badge.add_theme_stylebox_override("panel", bs)
	var icon_name: String = str(d.get("icon", ""))
	if icon_name != "":
		badge.add_child(_icon(icon_name, SUBJECT_BADGE_ICON, ink))
	else:
		badge.add_child(_label(str(d["name"]), UiTheme.T_WIN - 8, ink, true))
	return badge

## Columna de texto de una materia: nombre, subtítulo, detalles ("Dominadas…", "por repasar")
## y, al final, la barra de progreso.
static func _subject_texts(d: Dictionary, ink: Color, locked: bool, w: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", SUBJECT_TEXT_SEP)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_txt: String = str(d["name"])
	# Lo que dejan los márgenes, la insignia y su separación: se calcula con las constantes, así
	# cambiar la calibración no desajusta el título. Si aun así no cabe (paquetes externos largos),
	# el nombre se encoge y, en último caso, se corta con elipsis en vez de a media palabra.
	var avail: float = float(w - SUBJECT_PAD_X * 2 - SUBJECT_GAP - SUBJECT_BADGE)
	var tsize: int = UiTheme.fit_font_size(name_txt, UiTheme.title_font(), UiTheme.T_NAME - 6, SUBJECT_TITLE_MIN, avail)
	var title := _label(name_txt, tsize, ink, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(title)
	var subtitle := _label(str(d.get("sub", "")), UiTheme.T_SMALL, ink)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(subtitle)
	for key in ["sub2", "sub3"]:
		var txt: String = str(d.get(key, ""))
		if txt != "":
			var detail := _label(txt, UiTheme.T_TINY, ink if key == "sub2" else UiTheme.BLUE_DARK)
			detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			v.add_child(detail)
	var frac: float = float(d.get("frac", -1.0))
	if frac >= 0.0 and not locked:
		# Hueco sobre la barra. Con separación negativa entre líneas (SUBJECT_TEXT_SEP < 0) hay que
		# compensarla: el hueco visible es alto + 2 × separación. Si SUBJECT_BAR_AT_BOTTOM, el hueco
		# se estira y empuja la barra al borde inferior de la tarjeta.
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, maxf(float(SUBJECT_BAR_GAP - 2 * SUBJECT_TEXT_SEP), 0.0))
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if SUBJECT_BAR_AT_BOTTOM:
			gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(gap)
		v.add_child(_subject_bar(frac))
	return v

## Barra de progreso de niveles de una materia (pista clara y relleno dorado).
static func _subject_bar(frac: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = frac
	bar.custom_minimum_size = Vector2(0, SUBJECT_BAR_H)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.65)
	track.set_corner_radius_all(7)
	var fill := StyleBoxFlat.new()
	fill.bg_color = BAR_FILL
	fill.set_corner_radius_all(7)
	bar.add_theme_stylebox_override("background", track)
	bar.add_theme_stylebox_override("fill", fill)
	return bar

## Rótulo plano (no se toca): icono, título, una línea y, debajo, una barra de color o de
## progreso (`frac` entre 0 y 1). Fondo transparente: se pinta directo sobre la mesa.
## Las medidas escalan con el alto `h` (128 px = 1 unidad del mundo).
static func label(d: Dictionary, w: int, h: int) -> Control:
	var sc: float = float(h) / 128.0
	var col: Color = d["color"]
	var ink: Color = d["ink"] if d.has("ink") else col.darkened(0.6)
	var root := _root(w, h)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margins(m, int(LABEL_PAD_X * sc), int(LABEL_PAD_TOP * sc), int(LABEL_PAD_X * sc), int(LABEL_PAD_BOTTOM * sc))
	root.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(LABEL_BAR_SEP * sc))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(LABEL_GAP * sc))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	var has_icon: bool = str(d.get("icon", "")) != ""
	if has_icon:
		row.add_child(_icon(str(d["icon"]), int(LABEL_ICON * sc), ink))
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", int(LABEL_TEXT_SEP * sc))
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tv)
	# Los textos se encogen hasta caber (un tablero estrecho deja poco ancho)
	var avail: float = float(w) - float(LABEL_PAD_X * 2) * sc - (LABEL_ICON_RESERVED * sc if has_icon else 0.0)
	var tsize: int = UiTheme.fit_font_size(str(d["name"]), UiTheme.title_font(), int(LABEL_TITLE_MAX * sc), int(LABEL_TITLE_MIN * sc), avail)
	var title := _label(str(d["name"]), tsize, ink, true, LABEL_RAISE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(title)
	# El subtítulo va con el mismo `ink` que el título: sobre la mesa clara y con
	# puntos, un gris aclarado se perdía (contraste < 3:1 en las cabeceras).
	var ssize: int = UiTheme.fit_font_size(str(d.get("sub", "")), UiTheme.body_font(), int(LABEL_SUB_MAX * sc), int(LABEL_SUB_MIN * sc), avail)
	var sub := _label(str(d.get("sub", "")), ssize, ink, false, LABEL_RAISE * 0.6)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(sub)
	# Barra de abajo: de progreso si hay `frac`, y si no una línea de color
	var frac: float = float(d.get("frac", -1.0))
	v.add_child(_bar(float(LABEL_BAR_H if frac >= 0.0 else LABEL_LINE_H) * sc, int(LABEL_BAR_R * sc), col, frac))
	return root

## Cara de una acción del menú y del paso de modo: icono (o punto de color) a la izquierda y,
## al lado, el título con el subtítulo debajo. Las medidas están en `ACTION_*`.
static func action(title: String, sub: String, icon: String, dot: bool, bg: Color, ink: Color, w: int, h: int) -> Control:
	var root := _root(w, h)
	var pc := _tile_face(root, bg)
	var m := _margins(MarginContainer.new(), ACTION_PAD_X, ACTION_PAD_Y, ACTION_PAD_X, ACTION_PAD_Y)
	pc.add_child(m)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", ACTION_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(row)
	var has_icon: bool = dot or icon != ""
	if dot:
		var d := TextureRect.new()
		d.texture = UiTheme.icon_dot(ACTION_DOT, Color.WHITE)
		d.custom_minimum_size = Vector2(ACTION_ICON, ACTION_ICON)
		d.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		d.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(d)
	elif icon != "":
		row.add_child(_icon(icon, ACTION_ICON, ink))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", ACTION_TEXT_SEP)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	# Ancho que dejan los márgenes, el icono y la separación (peor caso)
	var avail: float = float(w - ACTION_PAD_X * 2 - ACTION_GAP - (ACTION_ICON if has_icon else 0))
	var title_label := _label(title, UiTheme.fit_font_size(title, UiTheme.title_font(), ACTION_TITLE_MAX, ACTION_TITLE_MIN, avail), ink, true)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(title_label)
	if sub != "":
		var subtitle := _label(sub, UiTheme.fit_font_size(sub, UiTheme.body_font(), UiTheme.T_SMALL, ACTION_SUB_MIN, avail), ink)
		subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(subtitle)
	return root

# ---------- Estación de "Nivel completado" ----------
# Las caras de la victoria se dibujan al doble de resolución (WIN_K): llevan
# icono y texto. Las medidas de diseño (`w`, `h`...)
# van en píxeles base (128 por unidad del mundo); la textura mide WIN_K veces más.

static func _wrap(l: Label, width: int) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l

## Cabecera plana (no se toca): trofeo, título y mensaje, sin fondo, sobre la mesa.
static func win_header(title: String, msg: String, w: int, h: int) -> Control:
	var k: int = WIN_K
	var root := _root(w * k, h * k)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10 * k)
	root.add_child(m)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4 * k)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	var trophy := _icon("trofeo", 84 * k, Color.WHITE)
	trophy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(trophy)
	var inner: int = (w - 20) * k
	v.add_child(_wrap(_label(title, 38 * k, UiTheme.BLUE_DARK, true), inner))
	v.add_child(_wrap(_label(msg, 26 * k, UiTheme.INK), inner))
	return root

## Alto mínimo (en píxeles base, sin WIN_K) que necesita `win_header` para que el trofeo, el
## título y el mensaje quepan sin salirse hacia el botón. Se mide con las mismas fuentes y el
## mismo ancho, así un mensaje largo (o un nombre de materia largo) también entra.
static func win_header_min_h(title: String, msg: String, w: int) -> float:
	var k: int = WIN_K
	var inner: float = float((w - 20) * k)
	var th: float = UiTheme.title_font().get_multiline_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, inner, 38 * k).y
	var mh: float = UiTheme.body_font().get_multiline_string_size(msg, HORIZONTAL_ALIGNMENT_CENTER, inner, 26 * k).y
	# márgenes (2 × 10), trofeo, dos separaciones y un poco de holgura por el interlineado
	return (float(20 * k + 84 * k + 2 * 4 * k + 8 * k) + th + mh) / float(k)

## Cara de la ficha resumen "+N": las parejas que no entran en la victoria. Va sobre una
## ficha más del álbum (cuerpo dorado y bisel), así que solo pinta la crema y el número.
static func more_face(n: int, px: int) -> Control:
	var root := _root(px, px)
	_bg(root, MORE_BG)
	var sb := StyleBoxFlat.new()
	sb.bg_color = MORE_BG
	sb.set_corner_radius_all(maxi(int(float(px) * 0.08), 8))
	sb.set_content_margin_all(maxi(int(float(px) * 0.04), 4))
	sb.set_border_width_all(maxi(int(float(px) * 0.02), 3))
	sb.border_color = Color("e3d4ad")
	var pc := PanelContainer.new()
	pc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pc.add_theme_stylebox_override("panel", sb)
	root.add_child(pc)
	var more := _label("+%d" % n, int(float(px) * 0.40), UiTheme.INK, true)
	more.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pc.add_child(more)
	return root

# ---------- Estación "¿Cómo jugar?" ----------
# Las caras de la ayuda llevan texto chico: se dibujan al doble (HELP_K), como la victoria.

## Paso de la ayuda: icono, título, explicación de hasta dos líneas y una barra del
## color del paso. Es plano: la ayuda solo informa, no se toca.
static func help_row(title: String, text: String, icon: String, col: Color, w: int, h: int) -> Control:
	var k: int = HELP_K
	var sc: float = float(h * k) / 128.0
	var root := _root(w * k, h * k)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", int(12 * sc))
	m.add_theme_constant_override("margin_right", int(12 * sc))
	m.add_theme_constant_override("margin_top", int(5 * sc))
	m.add_theme_constant_override("margin_bottom", int(6 * sc))
	root.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(6 * sc))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(12 * sc))
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	var ic := _icon(icon, int(60 * sc), Color.WHITE)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", int(2 * sc))
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tv)
	var avail: float = float(w * k) - float(int(24 * sc) + int(60 * sc) + int(12 * sc))
	var tsize: int = UiTheme.fit_font_size(title, UiTheme.title_font(), int(36 * sc), int(22 * sc), avail)
	var t := _label(title, tsize, UiTheme.INK, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(t)
	var s := _label(text, int(25 * sc), UiTheme.INK)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.custom_minimum_size.x = avail
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(s)
	v.add_child(_bar(float(int(7 * sc)), int(8 * sc), col, -1.0))
	return root

## Pie de una demo de la ayuda: una línea chica y suave que resume lo que se acaba de ver.
static func help_caption(text: String, w: int, h: int) -> Control:
	var k: int = HELP_K
	var root := _root(w * k, h * k)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 8 * k)
	m.add_theme_constant_override("margin_right", 8 * k)
	m.add_theme_constant_override("margin_top", 2 * k)
	m.add_theme_constant_override("margin_bottom", 2 * k)
	root.add_child(m)
	var avail: float = float((w - 16) * k)
	var size: int = UiTheme.fit_font_size(text, UiTheme.body_font(), 22 * k, 15 * k, avail)
	var l := _label(text, size, UiTheme.INK_SOFT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	m.add_child(l)
	return root
