# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

extends SceneTree
## Escritorio y web: Esc como "Atrás" y texturas para ambos formatos:
## godot --headless --path . --script res://tests/test_desktop.gd

var fails: int = 0

func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FALLA ") + msg)
	if not ok:
		fails += 1

func _init() -> void:
	_run()

func _key(main: Node, code: Key, pressed: bool = true, echo: bool = false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = pressed
	e.echo = echo
	main._unhandled_key_input(e)

func _run() -> void:
	Progress.path = "user://test_desktop.json"
	PackImport.dir = "user://test_packs_empty"
	if FileAccess.file_exists(Progress.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))

	print("Texturas")
	check(bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_s3tc_bptc")), "se importan texturas S3TC/BPTC (Linux, Windows y web)")
	check(bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc")), "se importan texturas ETC2/ASTC (Android)")
	var imp := FileAccess.get_file_as_string("res://packs/mat/01a.png.import")
	check(imp.contains("path.s3tc") and imp.contains("path.etc2"), "las imágenes de los paquetes traen los dos formatos")

	print("Esc como Atrás")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 4:
		await process_frame
	check(main.state == main.S.MENU, "arranca en el menú")
	_key(main, KEY_ESCAPE)
	check(main.state == main.S.MENU, "en el menú, Esc no hace nada (cerrar es cosa de la ventana)")
	main._go_subjects()
	await process_frame
	_key(main, KEY_A)
	check(main.state == main.S.SUBJECTS, "otra tecla no hace nada")
	_key(main, KEY_ESCAPE, true, true)
	check(main.state == main.S.SUBJECTS, "mantener Esc apretada (repetición) no retrocede varias veces")
	_key(main, KEY_ESCAPE, false)
	check(main.state == main.S.SUBJECTS, "soltar Esc tampoco")
	_key(main, KEY_ESCAPE)
	check(main.state == main.S.MENU, "Esc en Materias vuelve al menú")
	main._go_help()
	await process_frame
	_key(main, KEY_ESCAPE)
	check(main.state == main.S.MENU, "Esc en Cómo jugar vuelve al menú")
	main._go_album()
	await process_frame
	main._open_album_pack("mat")
	await process_frame
	check(main.state == main.S.ALBUM, "se abre el álbum de un paquete")
	main.ui.show_fact(null, null, "Dato")
	_key(main, KEY_ESCAPE)
	check(main.state == main.S.ALBUM and not main.ui.fact.visible, "Esc en el álbum cierra primero el dato curioso")
	_key(main, KEY_ESCAPE)
	await process_frame
	check(main.state == main.S.SUBJECTS, "y luego vuelve a la lista de paquetes del álbum")
	_key(main, KEY_ESCAPE)
	await process_frame
	check(main.state == main.S.MENU, "y de ahí al menú")

	print("Resultado: " + ("TODO OK" if fails == 0 else "%d FALLAS" % fails))
	quit(1 if fails > 0 else 0)
