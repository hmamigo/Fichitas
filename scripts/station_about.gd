# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

class_name StationAbout
extends Station
## Estación "Acerca de": una sola mesa a la izquierda de la ayuda, con el título y cinco
## rótulos planos (qué es Fichitas, copyright, licencia, garantía y dónde leer la licencia).
## Es solo información, así que todo va pintado plano (`FlatLabel`): no hay nada que tocar,
## la única acción es el botón "Atrás" de la capa 2D.

# Patrón de las losetas: se relee de `Cards` en cada `build()` para poder ajustarlo en vivo.
var CARD_W: float = Cards.TILE_W
const PPU := 128                    # píxeles de diseño por unidad del mundo
static var SEC_HEAD_H := 1.2        # cabecera plana de la mesa (no se toca)
static var ROW_H := 1.14            # alto de cada rótulo
static var GAP := 0.16              # aire entre cabecera y rótulos, y entre rótulos
const FRAME := Color("2f86d6")      # marco azul, igual que la ayuda
const INK := Color("1f5fa8")

var labels: Array = []              # FlatLabel: la cabecera y los cinco rótulos (nada se toca)
var rows: Array = []                # los rótulos en orden: {name, sub, icon, color}
var _table: Node3D
var _height: float = 0.0

## Relee el patrón de losetas de `Cards` (el taller de desarrollo lo cambia en vivo).
func _sync_pattern() -> void:
	CARD_W = Cards.TILE_W

func build() -> void:
	clear()
	_sync_pattern()
	var head := {"name": "Acerca de", "sub": "Fichitas, su licencia y sus créditos.",
		"icon": "book", "color": Color("4a8ff5"), "ink": INK}
	var defs: Array = [
		{"name": "Fichitas", "sub": "Juego 3D de fichas para aprender jugando.",
			"icon": "juego", "color": Color("4a8ff5")},
		{"name": "Copyright", "sub": "© 2026 Hernán Manuel Amigo.",
			"icon": "cuaderno", "color": UiTheme.LAVENDER},
		{"name": "Licencia GPL-3.0", "sub": "GNU GPL 3.0 o posterior; también en LICENSE.",
			"icon": "book", "color": Color("f59e0b")},
		{"name": "Sin garantía", "sub": "Se ofrece tal cual, sin garantías.",
			"icon": "dialogo", "color": Color("0ea5e9")},
		{"name": "Licencia completa", "sub": "gnu.org/licenses/gpl-3.0.html",
			"icon": "laptop", "color": Color("42cd84")},
	]
	rows = defs
	_height = SEC_HEAD_H + GAP + float(defs.size()) * (ROW_H + GAP)
	var total: float = _height + 0.5
	_table = TileLook.table(self, CARD_W + 0.5, _height + 0.5, FRAME)
	var z: float = -total * 0.5 + 0.25
	var views: Array = []
	var w: int = int(CARD_W * PPU)
	var k: int = Cards.HELP_K
	var sec_px: int = int(SEC_HEAD_H * PPU)
	var row_px: int = int(ROW_H * PPU)
	var head_lb := FlatLabel.new()
	head_lb.setup(Vector2(CARD_W, SEC_HEAD_H))
	head_lb.position.z = z + SEC_HEAD_H * 0.5
	add_child(head_lb)
	head_lb.bake(Cards.label(head, w, sec_px), w, sec_px)
	head_lb.pop_in(0.0)
	views.append_array(head_lb.views())
	labels.append(head_lb)
	z += SEC_HEAD_H + GAP
	for i in defs.size():
		var d: Dictionary = defs[i]
		var lb := FlatLabel.new()
		lb.setup(Vector2(CARD_W, ROW_H))
		lb.position.z = z + ROW_H * 0.5
		add_child(lb)
		lb.bake(Cards.help_row(str(d["name"]), str(d["sub"]), str(d["icon"]), d["color"], w, row_px),
			w * k, row_px * k)
		lb.pop_in(minf(0.05 * float(i + 1), 0.6))
		views.append_array(lb.views())
		labels.append(lb)
		z += ROW_H + GAP
	FaceTex.settle(views)

func clear() -> void:
	for l in labels:
		(l as Node).queue_free()
	labels.clear()
	rows.clear()
	_height = 0.0
	if _table != null:
		_table.queue_free()
		_table = null

## Zona libre del suelo bajo la mesa, en coordenadas del mundo (la mesa es el origen).
func clear_rect() -> Rect2:
	if labels.is_empty():
		return Rect2()
	var w: float = CARD_W + 0.7
	var h: float = _height + 0.7
	return Rect2(global_position.x - w * 0.5, global_position.z - h * 0.5, w, h)
