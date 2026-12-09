# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

extends SceneTree
## Navegación de materias (categorías -> materias -> temas) y presupuestos de F3:
##   godot --headless --path . --script res://tests/test_nav.gd
## Con un catálogo sintético de más de 200 temas comprueba que ninguna lista pasa de
## `Packs.MAX_LIST` losetas y que el suelo de cubos se queda dentro de su presupuesto en
## todas las estaciones. Ver docs/PLAN_ESCALABILIDAD.md (F3).

const FLOOR_BUDGET := 7500   # el mismo tope que test_floor

var fails: int = 0

func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FALLA ") + msg)
	if not ok:
		fails += 1

func _init() -> void:
	call_deferred("_run")

## Losetas que se tocan (las cabeceras son rótulos planos y no cuentan).
func _tiles(cards: Array) -> int:
	var n: int = 0
	for c in cards:
		if not bool((c as Dictionary).get("header", false)):
			n += 1
	return n

func _ids(cards: Array) -> Array:
	var out: Array = []
	for c in cards:
		if not bool((c as Dictionary).get("header", false)):
			out.append(str(c["id"]))
	return out

## Catálogo sintético: `cats` categorías × `groups` materias × `themes` temas, más `loose`
## paquetes sueltos por categoría, de `pairs` parejas cada uno (sin imágenes: solo ids).
func _synthetic(cats: Array, groups_n: int, themes: int, loose: int, pairs: int) -> Dictionary:
	var packs: Array = []
	var groups: Array = []
	for c in cats:
		var cid: String = str(c["id"])
		for g in groups_n:
			var gid: String = "%s_g%d" % [cid, g]
			groups.append({"id": gid, "name": "Materia %s %d" % [cid, g], "icon": "book", "category": cid, "color": ""})
			for t in themes:
				packs.append(_pack("%s_t%d" % [gid, t], cid, gid, pairs))
		for l in loose:
			packs.append(_pack("%s_l%d" % [cid, l], cid, "", pairs))
	return {"packs": packs, "groups": groups}

func _pack(id: String, cat: String, gid: String, pairs: int) -> Dictionary:
	var prs: Array = []
	for i in pairs:
		prs.append({"id": "%s:%d" % [id, i], "fact": "", "a_path": "", "b_path": ""})
	return {"id": id, "name": "Tema " + id, "unlock": 99, "category": cat, "group": gid,
		"premium": false, "external": false, "pairs": prs}

func _run() -> void:
	Progress.path = "user://test_nav_progress.json"
	PackImport.dir = "user://test_nav_packs_empty"
	if FileAccess.file_exists(Progress.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 6:
		await process_frame
	var b: Board = main.board

	print("Camino completo con el catálogo real")
	main._go_subjects()
	await create_timer(1.2).timeout
	check(main.state == main.S.SUBJECTS and b.station == "cats" and main._nav.is_empty() and main.ui.subjects_back_label.text == "Menú", "Materias abre el nivel 0 (botón Menú)")
	main._on_subject("cat:exploradores")
	await create_timer(1.2).timeout
	check(b.station == "subjects" and main._nav == ["cat:exploradores"] and main.ui.subjects_back_label.text == "Categorías", "tocar una categoría abre sus materias (botón Categorías)")
	var keys1: Array = _ids(main._category_cards("exploradores"))
	check(keys1.has("grp:matematicas") and keys1.has("ing") and keys1.has("geo") and keys1.has("grp:musica"), "Exploradores muestra sus materias con temas y sueltas %s" % str(keys1))
	main._on_subject("grp:matematicas")
	await create_timer(1.2).timeout
	check(b.station == "themes" and main._nav == ["cat:exploradores", "grp:matematicas"] and main.ui.subjects_back_label.text == "Materias", "tocar una materia abre sus temas (botón Materias)")
	var themes_n: int = b.theme_station.tiles.filter(func(t: Plaque) -> bool: return not t.key.begins_with(":")).size()   # sin el recorrido ni el repaso
	check(themes_n == 5, "Matemáticas tiene 5 temas (%d)" % themes_n)
	main._on_subject("mat")
	await create_timer(1.3).timeout
	check(main.state == main.S.MODE and main.cur_sid == "mat", "un tema abre el paso de modo")
	for esperado in ["themes", "subjects", "cats"]:
		main._on_back()
		await create_timer(1.3).timeout
		check(main.state == main.S.SUBJECTS and b.station == esperado, "Atrás deja la estación %s" % esperado)
	check(main._nav.is_empty(), "al llegar al nivel 0 el camino queda vacío")
	main._on_back()
	await create_timer(1.1).timeout
	check(main.state == main.S.MENU, "Atrás en el nivel 0 vuelve al menú")

	print("Camino inválido")
	check(main._valid_nav(["cat:nada"]).is_empty(), "una categoría desconocida corta el camino")
	check(main._valid_nav(["cat:nerds", "grp:matematicas"]) == ["cat:nerds"], "una materia de otra categoría se descarta")
	check(main._valid_nav(["cat:exploradores", "grp:nada"]) == ["cat:exploradores"], "una materia desconocida se descarta")
	check(main._valid_nav(["grp:matematicas"]).is_empty(), "el camino debe empezar por una categoría")
	main._nav = ["cat:exploradores", "grp:nada"]
	main._go_subjects()
	await create_timer(1.1).timeout
	check(b.station == "subjects" and main._nav == ["cat:exploradores"], "una materia que ya no existe deja la lista de su categoría")
	main._go_menu()
	await create_timer(1.0).timeout

	print("Catálogo sintético de más de 200 temas")
	var syn: Dictionary = _synthetic(Packs.CATEGORIES, 10, 7, 3, 10)
	main.packs = syn["packs"]
	main.groups = syn["groups"]
	var total_packs: int = (main.packs as Array).size()
	check(total_packs >= 200, "el catálogo sintético tiene %d temas" % total_packs)
	var lvl0: Array = main._level0_cards()
	var worst: int = _tiles(lvl0)
	check(_tiles(lvl0) <= Packs.MAX_LIST, "nivel 0: %d losetas (tope %d)" % [_tiles(lvl0), Packs.MAX_LIST])
	var reached: Dictionary = {}
	var worst_cat: int = 0
	var worst_group: int = 0
	b.build_cats(lvl0)
	var z_cats: int = b.floor_cubes.instance_count()
	for c in Packs.CATEGORIES:
		var cid: String = str(c["id"])
		var cards: Array = main._category_cards(cid)
		worst_cat = maxi(worst_cat, _tiles(cards))
		b.build_subjects(cards)
		for id in _ids(cards):
			if str(id).begins_with("grp:"):
				var g: Dictionary = Packs.group_by_id(main.groups, str(id).substr(4))
				var gc: Array = main._group_cards(g)
				var sess: int = _ids(gc).filter(func(i) -> bool: return str(i).begins_with(":")).size()   # recorrido y repaso de la materia
				worst_group = maxi(worst_group, _tiles(gc) - sess)
				check(_tiles(gc) <= Packs.MAX_LIST, "materia %s: %d losetas (tope %d)" % [g["name"], _tiles(gc), Packs.MAX_LIST])
				for pid in _ids(gc):
					if not str(pid).begins_with(":"):
						reached[pid] = true
			else:
				reached[id] = true
	check(worst_cat <= Packs.MAX_LIST, "materias de una categoría: como mucho %d losetas (tope %d)" % [worst_cat, Packs.MAX_LIST])
	check(worst_group <= Packs.MAX_THEMES, "temas de una materia: como mucho %d (tope %d)" % [worst_group, Packs.MAX_THEMES])
	check(reached.size() == total_packs, "se llega a todos los temas navegando el árbol (%d de %d)" % [reached.size(), total_packs])
	# Se arma la lista más larga de cada nivel y se mide el suelo con todas las estaciones juntas
	var big_cat: Array = main._category_cards("exploradores")
	b.build_subjects(big_cat)
	b.build_themes(main._group_cards(main.groups[0]))
	b.build_cats(lvl0)
	var cubes: int = b.floor_cubes.instance_count()
	check(cubes <= FLOOR_BUDGET, "suelo con las listas más largas armadas: %d cubos (tope %d)" % [cubes, FLOOR_BUDGET])
	check(b.floor_cubes.z_far == FloorCubes.Z_FAR, "el suelo se queda en su profundidad mínima (z_far %d)" % b.floor_cubes.z_far)
	check(cubes == z_cats or absi(cubes - z_cats) < 100, "armar las listas de materias y temas casi no cambia el suelo (%d -> %d)" % [z_cats, cubes])
	# La cámara en los extremos de paneo de cada lista sigue sobre el suelo
	var on_floor: bool = true
	for st_name in ["cats", "subjects", "themes"]:
		main.board.fly_to_station(st_name, 0.0)
		var st: StationSubjects = b.stations[st_name]
		for zsign in [-1.0, 1.0]:
			b.cam_z = zsign * st.pan_bounds(st.fit_distance()).y
			b._update_cam()
			var vp: Vector2 = main.get_viewport().get_visible_rect().size
			for corner in [Vector2.ZERO, Vector2(vp.x, 0.0), Vector2(0.0, vp.y), vp]:
				var g: Vector3 = b._ground_point(corner)
				on_floor = on_floor and g.x >= FloorCubes.X_MIN and g.x <= FloorCubes.X_MAX and g.z >= -b.floor_cubes.z_far and g.z <= b.floor_cubes.z_near
	check(on_floor, "en los extremos de las tres listas la vista cae sobre el suelo")

	print("Álbum jerárquico con el catálogo sintético")
	main._album_mode = true
	var alb0: Array = main._level0_cards()
	check(_ids(alb0) == ["cat:peques", "cat:exploradores", "cat:nerds"], "el nivel 0 del álbum son solo las tres categorías %s" % str(_ids(alb0)))
	var alb_worst: int = 0
	for c2 in Packs.CATEGORIES:
		alb_worst = maxi(alb_worst, _tiles(main._category_cards(str(c2["id"]))))
	check(alb_worst <= Packs.MAX_LIST, "materias de una categoría en el álbum: como mucho %d losetas (tope %d)" % [alb_worst, Packs.MAX_LIST])
	check(str(main._category_card(Packs.CATEGORIES[0], Catalog.entries(main.packs, main.groups, "peques"))["sub2"]).begins_with("Dominadas 0 de"), "las tarjetas del álbum muestran lo dominado")
	# La mesa de un paquete, el más largo que admite el importador (60 parejas)
	var tex := ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	var prs: Array = []
	for i in PackImport.MAX_PAIRS:
		prs.append({"id": "largo:%d" % i, "a": tex, "b": tex, "fact": "", "stage": i % 3})
	b.build_album([{"id": "largo", "name": "Tema largo", "icon": "book", "color": Color("ffd966"),
		"category": "exploradores", "locked": false, "pairs": prs}], false)
	check(b.album_station.tiles.size() == PackImport.MAX_PAIRS * 2, "la mesa de un paquete de 60 parejas tiene %d fichas (tope 120)" % b.album_station.tiles.size())
	var alb_cubes: int = b.floor_cubes.instance_count()
	check(alb_cubes <= FLOOR_BUDGET, "suelo con el álbum del paquete más largo armado: %d cubos (tope %d)" % [alb_cubes, FLOOR_BUDGET])
	b.fly_to_station("album", 0.0)
	var alb_ok: bool = true
	for zsign in [-1.0, 1.0]:
		b.cam_z = zsign * b.album_station.pan_bounds(b.album_station.fit_distance()).y
		b._update_cam()
		var vp2: Vector2 = main.get_viewport().get_visible_rect().size
		for corner in [Vector2.ZERO, Vector2(vp2.x, 0.0), Vector2(0.0, vp2.y), vp2]:
			var g2: Vector3 = b._ground_point(corner)
			alb_ok = alb_ok and g2.x >= FloorCubes.X_MIN and g2.x <= FloorCubes.X_MAX and g2.z >= -b.floor_cubes.z_far and g2.z <= b.floor_cubes.z_near
	check(alb_ok, "en los extremos de la mesa de 60 parejas la vista cae sobre el suelo")
	main._album_mode = false

	print("Resultado: " + ("TODO OK" if fails == 0 else "%d FALLAS" % fails))
	quit(1 if fails > 0 else 0)
