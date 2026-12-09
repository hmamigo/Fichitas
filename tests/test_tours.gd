# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

extends SceneTree
## F5: recorrido y repaso por materia, "Continuar" y recorrido general solo con paquetes `core`:
## godot --headless --path . --script res://tests/test_tours.gd

var fails: int = 0

func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FALLA ") + msg)
	if not ok:
		fails += 1

func _init() -> void:
	_run()

func _pack(id: String, n: int, extra: Dictionary = {}) -> Dictionary:
	var pairs: Array = []
	for i in n:
		pairs.append({"id": "%s:%d" % [id, i], "a": null, "b": null})
	var p: Dictionary = {"id": id, "name": id, "unlock": 1, "pairs": pairs}
	p.merge(extra, true)
	return p

func _ids(pairs: Array) -> Array:
	return pairs.map(func(p: Dictionary) -> String: return str(p["id"]))

## Loseta del paso de modo con la clave pedida.
func _mode_tile(main: Node, key: String) -> Plaque:
	for t in main.board.mode_station.tiles:
		if (t as Plaque).key == key:
			return t
	return null

func _card_ids(cards: Array) -> Array:
	return cards.filter(func(c: Dictionary) -> bool: return not bool(c.get("header", false))).map(func(c: Dictionary) -> String: return str(c["id"]))

func _run() -> void:
	Progress.path = "user://test_tours.json"
	PackImport.dir = "user://test_packs_empty"  # sin paquetes externos del usuario
	if FileAccess.file_exists(Progress.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	Progress.data = Progress.defaults()

	print("Recorrido general: solo paquetes core")
	var packs: Array = [_pack("x", 6, {"core": false}), _pack("y", 6), _pack("z", 6, {"unlock": 99})]
	check(not Levels.is_core(packs[0]) and Levels.is_core(packs[1]) and not Levels.is_core(packs[2]), "core explícito manda; sin él, unlock < 99 es core")
	var only_core: bool = true
	for k in 20:
		for id in _ids(Levels.pick_general(packs, 5)):
			only_core = only_core and id.begins_with("y:")
	check(only_core, "el recorrido general solo mezcla paquetes core")
	check(Levels.pick_general([_pack("z", 6, {"unlock": 99})], 5).is_empty(), "sin paquetes core no hay recorrido (no falla)")
	var catalog: Array = Packs.load_catalog()
	var ani: Dictionary = {}
	for p in catalog:
		if p["id"] == "ani":
			ani = p
	check(not ani.is_empty() and not bool(ani["core"]) and bool(catalog[0]["core"] if catalog[0]["id"] != "ani" else true), "en el catálogo real, Peques no es core y las demás sí")
	var leaked: bool = false
	for k in 10:
		for id in _ids(Levels.pick_general(catalog, 20)):
			leaked = leaked or id.begins_with("ani:") or id.begins_with("contar:") or id.begins_with("colores:")
	check(not leaked, "el recorrido general real no trae parejas de Peques")

	print("Recorrido de una materia")
	var kids: Array = [_pack("a", 8), _pack("b", 9), _pack("c", 4, {"premium": true})]
	check(Levels.group_steps(kids) == [3, 4, 5, 6, 8, 10, 12, 14, 16], "niveles según las parejas de los temas abiertos (el de pago no cuenta) %s" % str(Levels.group_steps(kids)))
	var lvl4: Array = Levels.pick_group(kids, 4)
	var ids4: Array = _ids(lvl4)
	check(lvl4.size() == 6 and not ids4.any(func(i) -> bool: return i.begins_with("c:")), "el nivel 4 trae 6 parejas, solo de temas abiertos")
	var from_a: bool = false
	var from_b: bool = false
	for k in 12:
		for id in _ids(Levels.pick_group(kids, 8)):
			from_a = from_a or id.begins_with("a:")
			from_b = from_b or id.begins_with("b:")
	check(from_a and from_b, "mezcla los temas de la materia")
	check(Levels.pick_group(kids, 99).size() == 16 and Levels.pick_group([], 1).is_empty(), "un nivel fuera de rango se acota; sin temas no hay recorrido")

	print("Repaso de un conjunto")
	var now: int = int(Time.get_unix_time_from_system())
	Progress.data["sr"]["a:0"] = {"b": 1, "d": now - 500}
	Progress.data["sr"]["a:1"] = {"b": 1, "d": now - 900}
	Progress.data["sr"]["b:0"] = {"b": 1, "d": now - 100}
	check(_ids(Levels.due_pairs([kids[0]])) == ["a:1", "a:0"], "due_pairs sobre un solo tema, la más atrasada primero")
	check(Levels.due_pairs(kids).size() == 3 and Levels.due_pairs([kids[1]]).size() == 1, "due_pairs sobre un conjunto de paquetes")

	print("Progreso")
	Progress.data = Progress.defaults()
	check(Progress.data["grp"] is Dictionary and Progress.data["last"] is Dictionary and not Progress.has_last(), "las claves nuevas empiezan vacías")
	check(Progress.grp_level("matematicas") == 1, "el recorrido de una materia empieza en el nivel 1")
	Progress.set_grp_level("matematicas", 4)
	check(Progress.grp_level("matematicas") == 4, "el nivel del recorrido se guarda")
	Progress.set_last("")
	check(Progress.has_last() and Progress.last_sid() == "", "'' (recorrido general) también cuenta como última sesión")
	# Un guardado viejo (sin `grp` ni `last`) se carga con los valores por omisión
	var f := FileAccess.open(Progress.path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"v": 1, "level": 5, "subj": {"qui": 3}, "mp": {"qui:0": 3}, "sr": {}}))
	f.close()
	Progress.load_data()
	check(Progress.level() == 5 and Progress.subj_level("qui") == 3 and Progress.grp_level("musica") == 1 and not Progress.has_last(), "un guardado viejo se carga sin perder nada y con las claves nuevas")

	print("Listas")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 4:
		await process_frame
	var g: Dictionary = Packs.group_by_id(main.groups, "matematicas")
	var cards: Array = main._group_cards(g)
	var ids: Array = _card_ids(cards)
	check(ids[0] == ":tour:matematicas" and not ids.has(":review:matematicas"), "la lista de temas empieza por el recorrido; sin pendientes no hay repaso %s" % str(ids))
	var mat_pairs: Array = (main._pack("alg")["pairs"] as Array)
	for i in 4:
		Progress.data["sr"][mat_pairs[i]["id"]] = {"b": 1, "d": now - 3600 * (i + 1)}
	ids = _card_ids(main._group_cards(g))
	check(ids[0] == ":tour:matematicas" and ids[1] == ":review:matematicas" and ids.size() == 2 + 5, "con 3 o más pendientes aparece 'Repaso de Matemáticas' (%s)" % str(ids))
	check(_card_ids(main._group_cards(Packs.group_by_id(main.groups, "musica"))).has(":review:musica") == false, "el repaso de otra materia no se mezcla")
	main._album_mode = true
	check(not _card_ids(main._group_cards(g)).has(":tour:matematicas"), "el álbum no ofrece recorridos")
	main._album_mode = false

	print("Recorrido de materia: partida")
	main._nav = ["cat:exploradores", "grp:matematicas"]
	main._on_subject(":tour:matematicas")
	await process_frame
	check(main.state == main.S.MODE and main.cur_sid == ":tour:matematicas" and main.cur_group == "matematicas" and main.cur_level == 1, "tocar el recorrido abre el paso de modo")
	check(main._pending_pairs.size() == 3 and main._pending_pairs.all(func(p) -> bool: return p["a"] != null), "el nivel 1 trae 3 parejas ya hidratadas")
	check(main._pending_detail() == "Recorrido de Matemáticas · Nivel 1", "el rótulo del modo dice qué se va a jugar (%s)" % main._pending_detail())
	var tile: Plaque = _mode_tile(main, "mem")
	main.board.mode_station.tap(main.board.cam.unproject_position(tile.global_position), main.board.cam)
	await create_timer(Station.TAP_DELAY + 0.1).timeout
	check(main.state == main.S.GAME and str(main.board.game_title.get("name", "")) == "Recorrido de Matemáticas", "la mesa del tablero lleva 'Recorrido de Matemáticas'")
	check(Progress.has_last() and Progress.last_sid() == ":tour:matematicas", "la partida queda como última sesión")
	main._on_won()
	main._on_next()
	await process_frame
	check(Progress.grp_level("matematicas") == 2 and main.board.tiles.size() == 8 and main.cur_level == 2, "ganar sube el nivel del recorrido y sigue con 4 parejas")
	check((Progress.data["subj"] as Dictionary).keys() == ["qui"] and Progress.subj_level("qui") == 3, "el recorrido no toca el progreso de los temas")
	var steps: Array = Levels.group_steps(Catalog.group_packs(main.packs, "matematicas"))
	Progress.set_grp_level("matematicas", steps.size())
	check(main._prepare(":tour:matematicas"), "se prepara el último nivel")
	main._start(main._pending_pairs, main._pending_label)
	check(main.cur_last and main.cur_level == steps.size(), "el último nivel del recorrido se marca como último")
	main._on_won()
	check(Progress.grp_level("matematicas") == steps.size() + 1 and main.board.win_station.title == "¡Nivel %d completado!" % steps.size(), "terminarlo marca el recorrido como completado")
	check(main._continue_info().is_empty(), "un recorrido completado ya no ofrece Continuar")
	main._on_next()
	check(main.state == main.S.SUBJECTS, "al terminar vuelve a la lista de materias")

	print("Continuar")
	Progress.set_grp_level("matematicas", 3)
	Progress.set_last(":tour:matematicas")
	main._nav.clear()
	var l0: Array = _card_ids(main._level0_cards())
	check(l0[0] == ":continue" and l0[1] == "", "'Continuar' va primero en el nivel 0 (%s)" % str(l0.slice(0, 3)))
	var cc: Dictionary = main._continue_card()
	check(cc["sub"] == "Recorrido de Matemáticas" and cc["sub2"] == "Nivel 3 de %d" % steps.size(), "la loseta dice qué y en qué nivel (%s · %s)" % [cc["sub"], cc["sub2"]])
	main._on_subject(":continue")
	await process_frame
	check(main.state == main.S.MODE and main.cur_sid == ":tour:matematicas" and main.cur_level == 3, "tocarla lleva al paso de modo en ese nivel")
	Progress.set_last("qui")
	check(main._continue_info()["name"] == "Química" and main._continue_info()["level"] == 3, "también sigue un tema suelto")
	Progress.set_last("materia_que_ya_no_existe")
	check(main._continue_info().is_empty() and not _card_ids(main._level0_cards()).has(":continue"), "si la sesión ya no existe, no hay Continuar")
	Progress.set_last("")
	check(main._continue_info()["name"] == "Recorrido general", "y el recorrido general")

	print("Repaso de una materia")
	main._on_subject(":review:matematicas")
	await process_frame
	check(main.state == main.S.MODE and main.cur_review and main.cur_group == "matematicas", "el repaso de la materia abre el paso de modo")
	check(main._pending_pairs.size() == 4 and main._pending_pairs.all(func(p) -> bool: return str(p["id"]).begins_with("alg:")), "solo trae las pendientes de esa materia (4)")
	check(main._session_name() == "Repaso de Matemáticas" and main._pending_detail() == "Repaso de Matemáticas · 4 parejas", "el rótulo dice de qué materia es el repaso")
	var before: String = Progress.last_sid()
	main._on_mode_chosen("assoc")
	check(Progress.last_sid() == before, "un repaso no cambia 'Continuar'")
	main._play_review("")
	check(main.cur_group == "" and main._session_name() == "Repaso", "el repaso global se conserva")
	main._play_review("no_existe")
	check(main.cur_review and main.cur_group == "", "una materia desconocida no cambia nada")

	print("Resultado: " + ("TODO OK" if fails == 0 else "%d FALLAS" % fails))
	quit(1 if fails > 0 else 0)
