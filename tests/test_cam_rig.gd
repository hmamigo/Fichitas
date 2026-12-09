# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

extends SceneTree
## CamRig (la cámara de Board): godot --headless --path . --script res://tests/test_cam_rig.gd

var fails: int = 0

func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FALLA ") + msg)
	if not ok:
		fails += 1

func _init() -> void:
	_run()

func _run() -> void:
	var b := Board.new()
	root.add_child(b)
	await process_frame
	var rig: CamRig = b.rig

	print("Atajos de Board")
	b.cam_x = 1.5
	b.cam_z = -2.5
	b.zoom = 1.8
	check(rig.cam_x == 1.5 and rig.cam_z == -2.5 and rig.zoom == 1.8, "escribir en Board escribe en el rig")
	rig.cam_z = 3.0
	rig._init(b)
	check(b.cam_z == 3.0, "leer de Board lee del rig")
	b._t = 0.4
	b._settled = false
	b._pan_v = Vector2(3, 4)
	check(is_equal_approx(rig.mix, 0.4) and not rig.settled and rig.pan_v == Vector2(3, 4), "_t, _settled y _pan_v también")
	b._t = 1.0
	b._settled = true
	b._pan_v = Vector2.ZERO
	var tw := b.create_tween()
	tw.tween_property(b, "zoom", 2.2, 0.2)   # como el deslizamiento entre rondas: anima el atajo de Board
	await create_timer(0.35).timeout
	check(is_equal_approx(rig.zoom, 2.2), "una animación sobre el atajo de Board mueve el rig")

	print("Pose y mezcla")
	b.fly_to_station("mode", 0.0)
	check(b.station == "mode" and rig.settled and is_equal_approx(rig.mix, 1.0), "un vuelo de 0 s llega al instante")
	var p: Dictionary = b._pose()
	check(p == rig.pose() and p["tilt"] == Board.TILT, "Board._pose es la del rig, con la inclinación de reposo")
	var a: Dictionary = {"target": Vector3.ZERO, "dist": 10.0, "tilt": 0.2, "yaw": 0.0}
	var c: Dictionary = {"target": Vector3(10, 0, 0), "dist": 20.0, "tilt": 0.4, "yaw": 0.0}
	var m: Dictionary = CamRig.blend(a, c, 0.5)
	check(m["target"] == Vector3(5, 0, 0) and is_equal_approx(float(m["dist"]), 15.0) and is_equal_approx(float(m["tilt"]), 0.3), "blend mezcla a medias")
	check(b._pan_bounds(p["dist"]) == rig.pan_bounds(p["dist"]) and b._game_bounds(10.0) == rig.game_bounds(10.0), "los límites de paneo coinciden")

	print("Cámara")
	b.fly_to_station("menu", 0.0)
	b._update_cam()
	var look: Dictionary = rig.update()
	var tgt: Vector3 = look["target"]
	var fwd: Vector3 = -b.cam.global_transform.basis.z
	var to_t: Vector3 = (tgt - b.cam.global_position).normalized()
	check(fwd.dot(to_t) > 0.999, "la cámara mira al punto de mira")
	check(absf((b.cam.global_position - tgt).length() - float(look["dist"])) < 0.001, "update devuelve la distancia real a la que queda la cámara")

	print("Vuelo con tween")
	b.fly_to_station("mode", 0.3)
	check(not rig.settled and rig.mix < 0.96, "durante el vuelo no está asentada")
	check(b._fly != null and b._fly == rig.fly, "Board._fly es el vuelo del rig")
	await create_timer(0.5).timeout
	check(rig.settled and is_equal_approx(rig.mix, 1.0) and b.station == "mode", "al terminar queda asentada en la estación")

	print("Memoria de las listas")
	b.fly_to_station("subjects", 0.0)
	b.cam_z = 1.25
	b.zoom = 1.4
	b.fly_to_station("mode", 0.0)
	check(rig.view_mem.has("subjects"), "salir de una lista guarda dónde estaba")
	b.fly_to_station("subjects", 0.0)
	check(is_equal_approx(rig.view_mem["subjects"]["z"], 1.25) and is_equal_approx(b.cam_z, 1.25) and is_equal_approx(b.zoom, 1.4), "al volver, la lista está donde se dejó")
	b.forget_view("subjects")
	check(not rig.view_mem.has("subjects"), "forget_view la olvida")

	print("Resultado: " + ("TODO OK" if fails == 0 else "%d FALLAS" % fails))
	quit(1 if fails > 0 else 0)
