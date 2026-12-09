# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

extends SceneTree
## Perillas del taller de ajuste: godot --headless --path . --script res://tests/test_tuning.gd
## Comprueba que cada perilla tenga una clave única, que la clave exista como `static var` en
## su script (así el nombre que muestra el panel se puede buscar en el código) y que escribir
## un valor lo devuelva igual, sin recortes por el rango.

var fails: int = 0

func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FALLA ") + msg)
	if not ok:
		fails += 1

func _init() -> void:
	_run()

func _run() -> void:
	var knobs: Array = DevKnobs.all()
	print("Tabla")
	check(knobs.size() >= 40, "%d perillas en tres grupos" % knobs.size())
	var keys: Dictionary = {}
	var groups: Dictionary = {}
	for k in knobs:
		var key: String = str(k["key"])
		check(not keys.has(key), "clave única: " + key)
		keys[key] = true
		groups[str(k["group"])] = true
	check(groups.has("cam") and groups.has("layout") and groups.has("floor"),
		"están los tres grupos (cámara, mesas, suelo)")

	print("Claves localizables")
	for k in knobs:
		var key: String = str(k["key"])
		var path: String = DevKnobs.script_path(key)
		var member: String = key.get_slice(".", 1)
		var txt: String = FileAccess.get_file_as_string(path) if path != "" else ""
		check(path != "" and txt.contains("static var " + member),
			"%s vive en %s" % [key, path.get_file() if path != "" else "?"])

	print("Ida y vuelta")
	for k in knobs:
		var key: String = str(k["key"])
		var get := k["get"] as Callable
		var set := k["set"] as Callable
		var orig: float = float(get.call())
		var lo: float = float(k["min"])
		var hi: float = float(k["max"])
		var step: float = float(k["step"])
		check(orig >= lo - 0.0001 and orig <= hi + 0.0001,
			"%s de fábrica (%.2f) entra en el rango %.2f–%.2f" % [key, orig, lo, hi])
		var probe: float = clampf(orig + step * 3.0, lo, hi)
		if is_equal_approx(probe, orig):
			probe = clampf(orig - step * 3.0, lo, hi)
		set.call(probe)
		check(is_equal_approx(float(get.call()), probe), "%s devuelve lo escrito" % key)
		set.call(orig)
		check(is_equal_approx(float(get.call()), orig), "%s vuelve al valor original" % key)

	print("Resultado: %s" % ("TODO OK" if fails == 0 else "%d fallos" % fails))
	quit(0 if fails == 0 else 1)
