# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

extends SceneTree
## BoardGame (las reglas de Board): godot --headless --path . --script res://tests/test_board_game.gd

var fails: int = 0

func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FALLA ") + msg)
	if not ok:
		fails += 1

func _init() -> void:
	_run()

func _pairs(n: int) -> Array:
	var out: Array = []
	var tex := ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	for i in n:
		out.append({"id": "p%d" % i, "a": tex, "b": tex})
	return out

func _run() -> void:
	var b := Board.new()
	root.add_child(b)
	await process_frame
	var g: BoardGame = b.game

	print("Atajos de Board")
	b.mode = "assoc"
	b.active = true
	b.lock = true
	b.gen = 7
	b.progress_total = 9
	b.progress_matched = 4
	b.game_title = {"name": "X"}
	check(g.mode == "assoc" and g.active and g.lock and g.gen == 7 and g.progress_total == 9 and g.progress_matched == 4 and g.game_title.has("name"), "escribir en Board escribe en el juego")
	g.cols = 2
	g.rows = 5
	g.fit = 12.5
	check(b.cols == 2 and b.rows == 5 and is_equal_approx(b.fit, 12.5), "leer de Board lee del juego (cols, rows, fit)")
	b.mode = "mem"
	b.active = false
	b.lock = false
	b.progress_total = 0
	b.progress_matched = 0
	b.game_title = {}
	b.cols = 0
	b.rows = 0

	print("Partida")
	b.start(_pairs(14))
	await process_frame
	check(b.tiles == g.tiles and b.tiles.size() == 10 and b.active and g.cols == 2 and g.rows == 5, "start arma la primera ronda (5 parejas, 2 columnas)")
	check(b._rounds == g._rounds and b._round == 0 and b.progress_total == 14, "las rondas y el total salen de las 14 parejas")
	check(b._tile_at(b.cam.unproject_position(b.tiles[0].node.global_position)) == b.tiles[0], "tile_at devuelve la ficha bajo el punto")
	check(g.board != null and g.board.visible, "la mesa del tablero existe")
	var gen0: int = b.gen
	b.stop()
	check(b.tiles.is_empty() and not b.active and b.cols == 0 and b.rows == 0 and g.board == null, "stop limpia fichas, mesa y medidas")
	check(b.gen == gen0 + 1 and b.progress_total == 0 and b._rounds.is_empty(), "stop invalida lo pendiente y reinicia el contador")

	print("Contador y título")
	b.set_title({"name": "Mates", "sub": "Nivel 2 · Memoria", "icon": "abaco", "color": Color.WHITE, "ink": Color.BLACK})
	check(is_equal_approx(b._title_extra(), Board.TITLE_H), "con título, la mesa reserva la franja")
	b.start(_pairs(14))
	await process_frame
	check(str(b._title_now()["sub"]) == "Nivel 2 · Ronda 1/3 · 0 de 14", "varias rondas: se quita el modo y se añade la ronda (%s)" % str(b._title_now()["sub"]))
	b.set_progress(3)
	check(b.progress_matched == 3 and str(b._title_now()["sub"]).ends_with("3 de 14"), "set_progress actualiza el contador")
	b.set_progress(99)
	check(b.progress_matched == 14, "set_progress se acota al total")
	b.stop()
	b.set_title({})
	check(b._title_extra() == 0.0, "sin título no hay franja")

	print("La cámara y la entrada consultan al juego")
	b.start(_pairs(4))
	await create_timer(Board.INTRO_SECS + 0.4).timeout
	check(b.rig.pan_bounds(b.rig.pose()["dist"]) == b.rig.game_bounds(b.rig.pose()["dist"]) and b.input.host.game == g, "el rig y la entrada llegan al juego por board.game")
	var t0: Board.Tile = b.tiles[0]
	var spot: Vector2 = b.cam.unproject_position(t0.node.global_position)
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = spot
	e.pressed = true
	b._unhandled_input(e)
	e = InputEventScreenTouch.new()
	e.index = 0
	e.position = spot
	e.pressed = false
	b._unhandled_input(e)
	check(g.revealed.has(t0) and t0.up, "un toque llega a las reglas: en Memoria destapa la ficha")

	print("Resultado: " + ("TODO OK" if fails == 0 else "%d FALLAS" % fails))
	quit(1 if fails > 0 else 0)
