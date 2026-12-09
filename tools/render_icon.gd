# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

extends SceneTree
## Rasteriza los SVG del icono a PNG con el propio Godot (mismo motor de SVG que usa al importar):
##   godot --headless --path . --script res://tools/render_icon.gd
## Antes: python3 tools/make_icon.py  (deja los SVG en assets/icon/src/)

const SRC := "res://assets/icon/src/"
const OUT := "res://assets/icon/"
# [svg, png, lado en píxeles]
const JOBS := [
	["icon_full.svg", "main_192.png", 192],
	["icon_square.svg", "play_store_512.png", 512],
	["adaptive_foreground.svg", "adaptive_foreground_432.png", 432],
	["adaptive_background.svg", "adaptive_background_432.png", 432],
	["adaptive_monochrome.svg", "adaptive_monochrome_432.png", 432],
]

func _init() -> void:
	var fails: int = 0
	for j in JOBS:
		var text: String = FileAccess.get_file_as_string(SRC + str(j[0]))
		var side: int = int(j[2])
		var img := Image.new()
		# El SVG mide 512: el factor lo lleva al lado pedido
		var err: int = img.load_svg_from_string(text, float(side) / 512.0)
		if err != OK or img.is_empty():
			printerr("falló ", j[0])
			fails += 1
			continue
		img.save_png(OUT + str(j[1]))
		print("%s -> %s (%dx%d)" % [j[0], j[1], img.get_width(), img.get_height()])
	quit(fails)
