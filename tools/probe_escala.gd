# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

extends SceneTree
## Sonda de escala: mide cuánto pesan hoy las listas (categorías y la mesa de un paquete del Álbum), el
## suelo de cubos y la carga de paquetes, y compara con el modelo anterior del Álbum (todo el catálogo en
## una sola mesa, simulado N veces mayor repitiendo el actual). No cambia nada.
##   godot --headless --path . --script res://tools/probe_escala.gd              (×1, ×5 y ×10)
##   godot --headless --path . --script res://tools/probe_escala.gd -- 20        (solo ×20)
## Las cifras de tiempo son de escritorio y sin GPU (no suben texturas): sirven para comparar
## antes y después de un cambio, no como tiempos de un móvil. Ver docs/PLAN_ESCALABILIDAD.md.

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	Progress.path = "user://probe_progress.json"
	PackImport.dir = "user://probe_packs_empty"   # sin paquetes externos del usuario
	var mults: Array = []
	for a in OS.get_cmdline_user_args():
		if str(a).is_valid_int():
			mults.append(int(a))
	if mults.is_empty():
		mults = [1, 5, 10]
	var t0: int = Time.get_ticks_msec()
	var catalog: Array = Packs.load_catalog()
	var cat_ms: int = Time.get_ticks_msec() - t0
	var pairs: int = 0
	for p in catalog:
		pairs += (p["pairs"] as Array).size()
	var t_load: int = Time.get_ticks_msec()
	var packs: Array = Packs.load_all()
	var load_ms: int = Time.get_ticks_msec() - t_load
	print("CARGA      paquetes=%d parejas=%d  catalogo=%d ms  load_all=%d ms" % [catalog.size(), pairs, cat_ms, load_ms])
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 4:
		await process_frame
	var b: Board = main.board
	main._go_subjects()
	await create_timer(1.2).timeout
	print("CATEGORIAS losetas=%d alto_mesa=%.0f u  suelo=%d cubos (z_far %d)" % [
		b.cat_station.tiles.size(), b.cat_station._height, b.floor_cubes.instance_count(), b.floor_cubes.z_far])
	# Álbum jerárquico: la mesa del paquete más largo del catálogo (la que más pesa)
	var big_id: String = ""
	var big_n: int = 0
	for p in packs:
		if (p["pairs"] as Array).size() > big_n:
			big_n = (p["pairs"] as Array).size()
			big_id = str(p["id"])
	main._go_menu()
	await create_timer(0.5).timeout
	main._go_album()
	await create_timer(1.2).timeout
	main._open_album_pack(big_id)
	await create_timer(1.5).timeout
	var d: float = b.album_station.fit_distance()
	print("ALBUM      paquete=%s parejas=%d fichas=%d alto_mesa=%.0f u recorrido=%.0f u  suelo=%d cubos (z_far %d)" % [
		big_id, big_n, b.album_station.tiles.size(), b.album_station._height, b.album_station.pan_bounds(d).y * 2.0,
		b.floor_cubes.instance_count(), b.floor_cubes.z_far])
	main._go_menu()
	# Modelo anterior (todo el catálogo en una sola mesa), para comparar: ya no lo usa el juego
	b.album_station.clear()
	var all_data: Array = []
	for p in packs:
		var prs0: Array = []
		for pr in p["pairs"]:
			prs0.append({"id": pr["id"], "a": pr["a"], "b": pr["b"], "fact": "", "stage": 0})
		all_data.append({"id": p["id"], "name": p["name"], "icon": "book", "color": Color("ffd966"),
			"category": p.get("category", "exploradores"), "locked": false, "pairs": prs0})
	b.build_album(all_data)
	var d0: float = b.album_station.fit_distance()
	print("ANTERIOR  (todo en una mesa) fichas=%d alto_mesa=%.0f u recorrido=%.0f u  suelo=%d cubos (z_far %d)" % [
		b.album_station.tiles.size(), b.album_station._height, b.album_station.pan_bounds(d0).y * 2.0,
		b.floor_cubes.instance_count(), b.floor_cubes.z_far])
	for mult in mults:
		if mult <= 1:
			continue
		var data: Array = []
		for k in mult:
			for p in packs:
				var prs: Array = []
				for pr in p["pairs"]:
					prs.append({"id": pr["id"], "a": pr["a"], "b": pr["b"], "fact": "", "stage": 0})
				data.append({"id": p["id"], "name": p["name"], "icon": "book", "color": Color("ffd966"), "locked": false, "pairs": prs})
		var t1: int = Time.get_ticks_msec()
		b.build_album(data)
		var build_ms: int = Time.get_ticks_msec() - t1
		print("ANTERIOR x%-4d paquetes=%d fichas=%d alto_mesa=%.0f u  suelo=%d cubos (tope de test_floor: 7500)  construir=%d ms" % [
			mult, data.size(), b.album_station.tiles.size(), b.album_station._height, b.floor_cubes.instance_count(), build_ms])
	quit()
