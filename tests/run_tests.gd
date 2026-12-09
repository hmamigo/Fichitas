# Fichitas — juego 3D de fichas para aprender jugando.
# Copyright (C) 2026 Hernán Manuel Amigo
# GPL-3.0-or-later: software libre, sin garantía. Ver LICENSE o <https://www.gnu.org/licenses/>.

extends SceneTree
## Pruebas sin interfaz: godot --headless --path . --script res://tests/run_tests.gd

var fails: int = 0

func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FALLA ") + msg)
	if not ok:
		fails += 1

func _tris_ok(m: ArrayMesh) -> bool:
	var arr: Array = m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var bad: int = 0
	for i in range(0, v.size(), 3):
		var pn: Vector3 = Plane(v[i], v[i + 1], v[i + 2]).normal
		var avg: Vector3 = n[i] + n[i + 1] + n[i + 2]
		if is_nan(pn.x) or pn.length() < 0.5:
			continue  # triángulo degenerado
		if pn.dot(avg) <= 0.0:
			bad += 1
	return bad == 0

func _init() -> void:
	print("Malla de ficha")
	var m: ArrayMesh = TileMesh.slab(0.49, 0.49, 0.16, 0.13, 0.03)
	var bb: AABB = m.get_aabb()
	check(absf(bb.size.x - 0.98) < 0.01 and absf(bb.size.z - 0.98) < 0.01, "ancho 0.98 (%s)" % bb.size)
	check(absf(bb.size.y - 0.13) < 0.005, "grosor 0.13")
	check(_tris_ok(m), "caras frontales coinciden con las normales")
	var f: ArrayMesh = TileMesh.face(0.41, 0.0685, true)
	var uv: PackedVector2Array = f.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var ok_uv: bool = true
	for u in uv:
		if u.x < -0.001 or u.x > 1.001 or u.y < -0.001 or u.y > 1.001:
			ok_uv = false
	check(ok_uv and _tris_ok(f), "cara con UV en 0..1 y orientación correcta")
	var fd: ArrayMesh = TileMesh.face(0.41, -0.0685, false)
	check(_tris_ok(fd), "dorso orientado hacia abajo")
	var rr: ArrayMesh = TileMesh.ring(0.50, 0.74, 0.0, 8, 0.17)
	var rv: PackedVector3Array = rr.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var far: float = 0.0
	for p in rv:
		far = maxf(far, Vector2(p.x, p.z).length())
	check(absf(rr.get_aabb().size.x - 1.48) < 0.01 and far > 0.80 and _tris_ok(rr), "destello con esquinas de la ficha (radio máx %.2f)" % far)
	var rc: ArrayMesh = TileMesh.ring(0.50, 0.62, 0.0, 8, 0.17)
	var rcv: PackedVector3Array = rc.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var fhalo: float = 0.0
	for p in rcv:
		fhalo = maxf(fhalo, Vector2(p.x, p.z).length())
	check(absf(rc.get_aabb().size.x - 1.24) < 0.01 and fhalo > 0.68 and _tris_ok(rc), "halo con esquinas de la ficha (radio máx %.2f)" % fhalo)
	var rcir: ArrayMesh = TileMesh.ring(0.50, 0.74, 0.0, 12)
	var rcv2: PackedVector3Array = rcir.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var fcirc: float = 0.0
	for p in rcv2:
		fcirc = maxf(fcirc, Vector2(p.x, p.z).length())
	check(absf(fcirc - 0.74) < 0.005 and _tris_ok(rcir), "anillo circular por omisión")
	print("Paquetes")
	var ids: Array = Packs.official_ids()
	var expected_pairs: int = 0
	for id in ids:
		var j = JSON.parse_string(FileAccess.get_file_as_string(Packs.OFFICIAL_DIR + str(id) + "/pack.json"))
		if j is Dictionary:
			expected_pairs += ((j as Dictionary).get("pairs", []) as Array).size()
	var packs: Array = Packs.load_all()
	var total: int = 0
	var found: int = 0
	var tex_ok: bool = true
	for p in packs:
		if bool(p["external"]):
			continue
		found += 1
		total += (p["pairs"] as Array).size()
		for pr in p["pairs"]:
			if not (pr["a"] is Texture2D) or (pr["a"] as Texture2D).get_width() != 512:
				tex_ok = false
	check(found == ids.size(), "%d paquetes oficiales según index.json (%d)" % [ids.size(), found])
	check(total == expected_pairs, "%d parejas según index.json (%d)" % [expected_pairs, total])
	check(tex_ok, "texturas 512x512 cargadas")
	print("Resultado: %s" % ("TODO OK" if fails == 0 else "%d fallos" % fails))
	quit(0 if fails == 0 else 1)
