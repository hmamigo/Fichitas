# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

extends SceneTree
## Contenido oficial: godot --headless --path . --script res://tests/test_catalog.gd
## Guarda del catálogo (F7a): valida packs/index.json, cada pack.json y groups.json, y que el
## árbol categoría → materia → tema respete los topes de docs/PLAN_ESCALABILIDAD.md.

const SIDE := 512   # lado de las imágenes oficiales
const ID_CHARS := "abcdefghijklmnopqrstuvwxyz0123456789_-"
const EXTS := ["png", "jpg", "jpeg", "webp"]

var fails: int = 0
var image_paths: Array = []   # imágenes oficiales, para comprobar que el arranque no las carga

func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FALLA ") + msg)
	if not ok:
		fails += 1

func _valid_id(id: String) -> bool:
	if id.is_empty() or id.length() > 32:
		return false
	for c in id:
		if not ID_CHARS.contains(c):
			return false
	return true

## Ruta relativa segura dentro de un paquete (sin absolutas, sin "..", con extensión de imagen).
func _rel_path(p: String) -> bool:
	var s: String = p.replace("\\", "/")
	while s.begins_with("./"):
		s = s.substr(2)
	if s.is_empty() or s.begins_with("/") or s.contains(":") or s.contains("//"):
		return false
	for seg in s.split("/"):
		if seg == ".." or seg == "." or seg.is_empty():
			return false
	return EXTS.has(s.get_extension().to_lower())

## Lado de una imagen sin cargarla como textura: lee la cabecera del PNG (las oficiales lo son).
func _image_side(path: String) -> Vector2i:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return Vector2i.ZERO
	var head: PackedByteArray = f.get_buffer(24)
	f.close()
	if head.size() >= 24 and head[0] == 0x89 and head[1] == 0x50 and head[2] == 0x4E and head[3] == 0x47:
		return Vector2i((head[16] << 24) | (head[17] << 16) | (head[18] << 8) | head[19],
			(head[20] << 24) | (head[21] << 16) | (head[22] << 8) | head[23])
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return Vector2i.ZERO
	return img.get_size()

func _category_known(id: String) -> bool:
	for c in Packs.CATEGORIES:
		if c["id"] == id:
			return true
	return false

func _hex_ok(s: String) -> bool:
	if s.is_empty():
		return true
	if s.length() != 6:
		return false
	for c in s:
		if not "0123456789abcdefABCDEF".contains(c):
			return false
	return true

## Valida las materias con temas. Devuelve {id: categoría} para comprobar los paquetes.
func _check_groups(raw: Array) -> Dictionary:
	var by_id: Dictionary = {}
	for g in raw:
		if not (g is Dictionary):
			check(false, "groups.json: entrada que no es un objeto")
			continue
		var id: String = str((g as Dictionary).get("id", ""))
		var name: String = str((g as Dictionary).get("name", "")).strip_edges()
		var cat: String = str((g as Dictionary).get("category", ""))
		var icon: String = str((g as Dictionary).get("icon", "paquete"))
		var color: String = str((g as Dictionary).get("color", ""))
		check(_valid_id(id) and not by_id.has(id), "materia «%s»: id válido y único" % id)
		check(not name.is_empty(), "materia «%s»: tiene nombre" % id)
		check(_category_known(cat), "materia «%s»: categoría válida (%s)" % [id, cat])
		check(UiTheme.has_icon(icon), "materia «%s»: icono existente (%s)" % [id, icon])
		check(_hex_ok(color), "materia «%s»: color en hex (%s)" % [id, color])
		by_id[id] = cat
	return by_id

## "" si todas las parejas son válidas; si no, el primer problema encontrado.
func _pairs_error(base: String, raw: Array) -> String:
	var used: Array = []
	for k in raw.size():
		var pr = raw[k]
		if not (pr is Dictionary):
			return "la pareja %d no es un objeto" % (k + 1)
		var d: Dictionary = pr
		if d.has("id") and typeof(d["id"]) != TYPE_STRING:
			return "el id de la pareja %d no es texto" % (k + 1)
		var pid: String = str(d.get("id", k)).strip_edges().to_lower()
		if not _valid_id(pid):
			return "id de pareja inválido («%s»)" % pid
		if used.has(pid):
			return "id de pareja repetido («%s»)" % pid
		used.append(pid)
		if d.has("fact") and typeof(d["fact"]) != TYPE_STRING:
			return "el dato de la pareja %d no es texto" % (k + 1)
		var fact: String = str(d.get("fact", ""))
		if fact.length() > PackImport.MAX_FACT:
			return "el dato de la pareja %d es demasiado largo (%d)" % [k + 1, fact.length()]
		for side in ["a", "b"]:
			if typeof(d.get(side)) != TYPE_STRING:
				return "la pareja %d no tiene imagen «%s»" % [k + 1, side]
			var img: String = str(d[side])
			if not _rel_path(img):
				return "ruta inválida en la pareja %d («%s»)" % [k + 1, img]
			var path: String = base + img
			if not FileAccess.file_exists(path):
				return "falta la imagen «%s»" % img
			var sz: Vector2i = _image_side(path)
			if sz != Vector2i(SIDE, SIDE):
				return "«%s» mide %dx%d (debe ser %dx%d)" % [img, sz.x, sz.y, SIDE, SIDE]
			if not image_paths.has(path):
				image_paths.append(path)
	return ""

func _init() -> void:
	_run()

func _run() -> void:
	print("Índice")
	var idx = JSON.parse_string(FileAccess.get_file_as_string(Packs.OFFICIAL_DIR + "index.json"))
	var ids: Array = []
	if idx is Dictionary and (idx as Dictionary).get("packs") is Array:
		ids = (idx as Dictionary)["packs"]
	check(not ids.is_empty(), "index.json tiene la lista de paquetes")
	var seen: Array = []
	var dup: bool = false
	for id in ids:
		if seen.has(id):
			dup = true
		seen.append(id)
	check(not dup, "ids del índice sin repetir (%d paquetes)" % ids.size())

	print("Materias con temas")
	var raw_groups = JSON.parse_string(FileAccess.get_file_as_string(Packs.GROUPS_FILE))
	check(raw_groups is Dictionary and (raw_groups as Dictionary).get("groups") is Array,
		"groups.json tiene la lista de materias")
	var glist: Array = []
	if raw_groups is Dictionary and (raw_groups as Dictionary).get("groups") is Array:
		glist = (raw_groups as Dictionary)["groups"]
	var group_cat: Dictionary = _check_groups(glist)

	print("Paquetes")
	var entries: Array = []
	var total_pairs: int = 0
	for id in ids:
		var base: String = Packs.OFFICIAL_DIR + str(id) + "/"
		var j = JSON.parse_string(FileAccess.get_file_as_string(base + "pack.json"))
		check(j is Dictionary, "%s: pack.json válido" % id)
		if not (j is Dictionary):
			continue
		var p: Dictionary = j
		var pid: String = str(p.get("id", ""))
		var cat: String = str(p.get("category", ""))
		var gid: String = str(p.get("group", ""))
		var unlock: int = int(p.get("unlock", 0))
		check(int(p.get("format", 0)) == 1, "%s: format 1" % id)
		check(_valid_id(pid) and pid == str(id), "%s: id válido y coincide con su carpeta (%s)" % [id, pid])
		check(not str(p.get("name", "")).strip_edges().is_empty(), "%s: tiene nombre" % id)
		check(unlock >= 1 and unlock <= PackImport.NO_UNLOCK, "%s: unlock entre 1 y %d (%d)" % [id, PackImport.NO_UNLOCK, unlock])
		check(_category_known(cat), "%s: categoría válida (%s)" % [id, cat])
		if gid != "":
			check(group_cat.has(gid), "%s: materia existente (%s)" % [id, gid])
			check(not group_cat.has(gid) or cat == "" or cat == group_cat[gid],
				"%s: categoría igual a la de su materia (%s)" % [id, cat])
		var raw_pairs = p.get("pairs", null)
		check(raw_pairs is Array, "%s: tiene la lista de parejas" % id)
		if not (raw_pairs is Array):
			continue
		var n: int = (raw_pairs as Array).size()
		check(n >= PackImport.MIN_PAIRS and n <= PackImport.MAX_PAIRS,
			"%s: %d parejas (entre %d y %d)" % [id, n, PackImport.MIN_PAIRS, PackImport.MAX_PAIRS])
		var err: String = _pairs_error(base, raw_pairs)
		check(err == "", "%s: parejas válidas%s" % [id, "" if err == "" else " (%s)" % err])
		total_pairs += n
		entries.append({"id": pid, "name": str(p.get("name", pid)), "category": cat, "group": gid})
	print("Contenido: %d paquetes, %d parejas" % [ids.size(), total_pairs])

	print("Árbol de listas")
	Packs.apply_groups(entries, Packs.load_groups())
	# Nivel 0 (main._level0_cards): Continuar (F5), recorrido general y repaso, las categorías,
	# "Cargar paquete" y los "Próximamente".
	var coming: int = ((load("res://scripts/main.gd") as GDScript).get_script_constant_map()["COMING"] as Array).size()
	var level0: int = 3 + Packs.CATEGORIES.size() + 1 + coming
	check(level0 <= Packs.MAX_LIST, "nivel 0: %d losetas (máximo %d)" % [level0, Packs.MAX_LIST])
	var group_list: Array = Packs.load_groups()
	for c in Packs.CATEGORIES:
		# Lo que se ve en la lista de una categoría son materias: un grupo cuenta una vez, no una por tema
		var n: int = Catalog.entries(entries, group_list, str(c["id"])).size()
		check(n <= Packs.MAX_LIST, "categoría %s: %d materias (máximo %d)" % [c["name"], n, Packs.MAX_LIST])
	for g in Packs.load_groups():
		var themes: int = 0
		for e in entries:
			if e["group"] == g["id"]:
				themes += 1
		check(themes <= Packs.MAX_THEMES, "materia %s: %d temas (máximo %d)" % [g["name"], themes, Packs.MAX_THEMES])
		check(themes + 2 <= Packs.MAX_LIST, "materia %s: %d losetas con su recorrido y repaso (máximo %d)" % [g["name"], themes + 2, Packs.MAX_LIST])

	var orphans: String = ""
	for d in DirAccess.get_directories_at(Packs.OFFICIAL_DIR):
		if not ids.has(d):
			orphans += " " + d
	check(orphans.is_empty(), "todas las carpetas de packs/ están en index.json%s" % orphans)

	print("Arranque sin texturas")
	Progress.path = "user://test_catalog_progress.json"
	PackImport.dir = "user://test_catalog_packs"   # sin paquetes externos del usuario
	if FileAccess.file_exists(Progress.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 3:
		await process_frame
	var with_tex: int = 0
	for p in main.packs:
		for pr in p["pairs"]:
			if (pr as Dictionary).has("a") or (pr as Dictionary).has("b"):
				with_tex += 1
	var cached: int = 0
	for path in image_paths:
		if ResourceLoader.has_cached(path):
			cached += 1
	check(with_tex == 0, "el catálogo arranca sin texturas de parejas (%d)" % with_tex)
	check(cached == 0, "ninguna de las %d imágenes de paquete quedó cargada" % image_paths.size())
	main.queue_free()
	await process_frame

	print("Resultado: %s" % ("TODO OK" if fails == 0 else "%d fallos" % fails))
	quit(0 if fails == 0 else 1)
