# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

class_name Catalog
extends RefCounted
## El árbol del catálogo, para navegar sin recorrerlo entero cada vez:
##
##   Categoría (Packs.CATEGORIES: peques, exploradores, nerds)
##     └─ Materia = un grupo de packs/groups.json, o un paquete suelto
##          └─ Tema = un paquete con "group": "<id de la materia>"
##
## Son solo funciones sobre el catálogo (`Packs.load_catalog`) y los grupos: no guardan estado.
## Ver docs/PLAN_ESCALABILIDAD.md, sección 4.3.

## Los topes de cada lista están en `Packs.MAX_LIST` y `Packs.MAX_THEMES`: con más losetas el suelo
## de cubos se agranda (ver `Board._fit_floor_depth`) y la lista cuesta de recorrer.

## Datos de una categoría (`Packs.CATEGORIES`), o {} si no existe.
static func category(id: String) -> Dictionary:
	for c in Packs.CATEGORIES:
		if c["id"] == id:
			return c
	return {}

## Entradas de la lista de una categoría, en el orden del catálogo: un paquete suelto
## ({"pack"}) o una materia con todos sus temas ({"group", "packs"}).
static func entries(packs: Array, groups: Array, cat: String) -> Array:
	var out: Array = []
	for e in Packs.top_level(packs, groups):
		var src: Dictionary = e["group"] if e.has("group") else e["pack"]
		if str(src.get("category", Packs.DEFAULT_CATEGORY)) == cat:
			out.append(e)
	return out

## Los paquetes (temas) de una materia, en el orden del catálogo.
static func group_packs(packs: Array, gid: String) -> Array:
	var out: Array = []
	for p in packs:
		if str(p.get("group", "")) == gid:
			out.append(p)
	return out

## Todos los paquetes de una lista de entradas (los temas de las materias y los sueltos).
static func packs_of(ents: Array) -> Array:
	var out: Array = []
	for e in ents:
		if e.has("group"):
			out.append_array(e["packs"])
		else:
			out.append(e["pack"])
	return out

## Suma lo de varios paquetes: parejas, dominadas, por repasar, niveles hechos y totales, y
## cuántos están abiertos. Con eso se arman las tarjetas de una materia o una categoría.
static func stats(packs: Array) -> Dictionary:
	var pairs: int = 0
	var dom: int = 0
	var due: int = 0
	var done_lv: int = 0
	var all_lv: int = 0
	var open_n: int = 0
	for p in packs:
		var steps: int = Levels.steps_for(p).size()
		done_lv += mini(Progress.subj_level(p["id"]) - 1, steps)
		all_lv += steps
		for pr in p["pairs"]:
			pairs += 1
			if Progress.pair_stage(pr["id"]) == 2:
				dom += 1
		if Levels.is_open(p):
			open_n += 1
			due += Levels.due_count(p)
	return {"pairs": pairs, "dom": dom, "due": due, "done_lv": done_lv, "all_lv": all_lv, "open_n": open_n}
