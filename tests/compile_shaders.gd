# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

extends SceneTree
## Compila todos los shaders del proyecto sin ventana:
## godot --headless --path . --script res://tests/compile_shaders.gd
## El renderizador ficticio de headless igual ejecuta el compilador de Godot: los
## errores salen como `SHADER ERROR` en la salida. Además de mirar el código de
## salida, conviene buscar ese texto en el log (ver AGENTS.md).

const DIR := "res://assets/shaders"

var fails: int = 0

func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FALLA ") + msg)
	if not ok:
		fails += 1

func _init() -> void:
	var paths := _find(DIR)
	check(paths.size() > 0, "hay shaders en %s" % DIR)
	for path in paths:
		print("compilando ", path)
		var sh: Shader = load(path) as Shader
		check(sh != null, "carga %s" % path)
		if sh != null:
			# `get_shader_uniform_list` fuerza la compilación: `load` solo es perezoso.
			var uniforms: Array = sh.get_shader_uniform_list()
			check(uniforms is Array, "compila %s (%d uniforms)" % [path, uniforms.size()])
	print("Resultado: %s" % ("TODO OK" if fails == 0 else "%d fallos" % fails))
	quit(0 if fails == 0 else 1)

func _find(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == "gdshader":
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			found.append_array(_find(dir.path_join(sub)))
	return found
