# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

extends SceneTree
## BoardInput (toques y gestos de Board): godot --headless --path . --script res://tests/test_board_input.gd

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

func _touch(b: Board, idx: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	b._unhandled_input(e)

func _drag(b: Board, idx: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	e.relative = rel
	b._unhandled_input(e)

func _run() -> void:
	var b := Board.new()
	root.add_child(b)
	await process_frame
	var inp: BoardInput = b.input
	b.mode = "assoc"
	b.start(_pairs(6))
	await create_timer(Board.INTRO_SECS + 0.4).timeout
	check(b.rig.settled and b.station == "game" and b.active, "la partida está lista para recibir toques")
	b.rig.zoom = 1.0   # el acercamiento de entrada ya terminó: ahora el zoom lo mueve el jugador
	var t0: Board.Tile = b.tiles[0]
	var spot: Vector2 = b.cam.unproject_position(t0.node.global_position)

	print("Toque sobre una ficha")
	_touch(b, 0, spot, true)
	check(inp.ptrs.size() == 1 and inp.press_tile == t0 and not inp.moved, "al apoyar el dedo se recuerda la ficha y no es un arrastre")
	_touch(b, 0, spot, false)
	check(inp.ptrs.is_empty() and b.sel == t0, "al soltar sin moverse se toca la ficha (asociación: queda elegida)")
	b.sel = null
	b._unsel(t0)

	print("Arrastre")
	var z0: float = b.cam_z
	_touch(b, 0, spot, true)
	_drag(b, 0, spot + Vector2(0, 5), Vector2(0, 5))
	check(not inp.moved, "menos de 12 px todavía es un toque")
	_drag(b, 0, spot + Vector2(0, 40), Vector2(0, 35))
	check(inp.moved and not is_equal_approx(b.cam_z, z0), "pasados los 12 px es un arrastre y mueve la cámara")
	check(b._pan_v.length() > 0.0, "el arrastre deja inercia")
	_touch(b, 0, spot + Vector2(0, 40), false)
	check(b.sel == null and inp.press_tile == null, "un arrastre no toca la ficha")
	b._pan_v = Vector2.ZERO

	print("Pellizco")
	var zm: float = b.zoom
	_touch(b, 1, Vector2(30, 30), true)
	_touch(b, 2, Vector2(60, 30), true)
	check(inp.ptrs.size() == 2 and inp.moved and inp.press_tile == null and inp.pinch_d > 1.0, "con dos dedos no hay ficha pulsada y se mide el pellizco")
	_drag(b, 2, Vector2(120, 30), Vector2(60, 0))
	check(b.zoom > zm, "separar los dedos acerca (zoom %.2f -> %.2f)" % [zm, b.zoom])
	_touch(b, 1, Vector2(30, 30), false)
	_touch(b, 2, Vector2(120, 30), false)
	check(inp.ptrs.is_empty(), "al soltar ambos no queda ningún dedo")

	print("Rueda del ratón")
	var zw: float = b.zoom
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	b._unhandled_input(wheel)
	check(is_equal_approx(b.zoom, minf(zw * 1.1, Board.ZOOM_MAX)), "la rueda hacia arriba acerca un 10 %")

	print("Cuándo se ignora la entrada")
	b.rig.settled = false
	_touch(b, 0, spot, true)
	check(inp.ptrs.is_empty(), "con la cámara en vuelo no se atiende")
	b.rig.settled = true
	b.rig.mix = 0.5
	_touch(b, 0, spot, true)
	check(inp.ptrs.is_empty(), "a mitad de un vuelo (mezcla 0,5) tampoco")
	b.rig.mix = 1.0
	var btn := Control.new()
	btn.position = spot - Vector2(10, 10)
	btn.size = Vector2(20, 20)
	root.add_child(btn)
	b.blockers = [btn]
	_touch(b, 0, spot, true)
	check(inp.ptrs.is_empty(), "un control 2D (como Atrás) que cubre el punto bloquea el toque")
	b.blockers = []
	btn.queue_free()
	b.active = false
	_touch(b, 0, spot, true)
	check(inp.ptrs.is_empty(), "sin partida activa no se atiende el tablero")
	b.active = true

	print("Toque en una estación")
	b.build_mode("mem", {})
	b.fly_to_station("mode", 0.0)
	await process_frame
	var chosen: Array = []
	b.mode_station.chosen.connect(func(m: String) -> void: chosen.append(m))
	var mem_tile: Plaque = null
	for t in b.mode_station.tiles:
		if (t as Plaque).key == "mem":
			mem_tile = t
	var ms: Vector2 = b.cam.unproject_position(mem_tile.global_position)
	_touch(b, 0, ms, true)
	_touch(b, 0, ms, false)
	await create_timer(0.6).timeout
	check(chosen == ["mem"], "un toque corto sobre una loseta de la estación la elige (%s)" % str(chosen))
	check(inp.press_tile == null, "fuera del tablero no hay ficha pulsada")

	print("Resultado: " + ("TODO OK" if fails == 0 else "%d FALLAS" % fails))
	quit(1 if fails > 0 else 0)
