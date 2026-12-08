#!/usr/bin/env python3
"""Herramienta de contenido de Fichitas (F7b). Solo usa la biblioteca estándar de Python.

  python3 tools/pack_tool.py list                 # estado de cada materia y tema
  python3 tools/pack_tool.py check [id ...]       # valida paquetes, materias e índice
  python3 tools/pack_tool.py new <id> --name "Álgebra" --group matematicas --pairs 10
  python3 tools/pack_tool.py new-group <id> --name "Música" --category exploradores --icon musica
  python3 tools/pack_tool.py index [--check]      # regenera packs/index.json

La verdad sobre qué es válido la tiene `tests/test_catalog.gd` (corre dentro de Godot). Esta herramienta
repite sus reglas para avisar antes y sin abrir el editor; si alguna vez discrepan, manda el test.
Las categorías y los topes se leen de `scripts/packs.gd` y `scripts/pack_import.gd`: no se copian acá.
"""
import argparse
import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ID_CHARS = set("abcdefghijklmnopqrstuvwxyz0123456789_-")
EXTS = {".png", ".jpg", ".jpeg", ".webp"}
SIDE = 512                  # lado de las imágenes oficiales
IDEAL_PAIRS = (8, 12)       # rango de los oficiales: da niveles útiles (aviso, no error)


def die(msg):
    print("Error: " + msg, file=sys.stderr)
    sys.exit(2)


# ---------- Constantes del juego (una sola fuente: los .gd) ----------

def gd_consts():
    """Topes y categorías leídos de los scripts, para no tener dos copias."""
    packs = (ROOT / "scripts" / "packs.gd").read_text(encoding="utf-8")
    imp = (ROOT / "scripts" / "pack_import.gd").read_text(encoding="utf-8")

    def const(src, name):
        m = re.search(r"^const %s\s*:?=\s*(\d+)" % name, src, re.M)
        if not m:
            die("no encuentro la constante %s en los scripts" % name)
        return int(m.group(1))

    block = packs[packs.index("const CATEGORIES"):packs.index("const GROUPS_FILE")]
    cats = re.findall(r'\{"id":\s*"([a-z0-9_]+)",\s*"name":\s*"([^"]+)"', block)
    if not cats:
        die("no pude leer las categorías de scripts/packs.gd")
    return {
        "max_list": const(packs, "MAX_LIST"), "max_themes": const(packs, "MAX_THEMES"),
        "min_pairs": const(imp, "MIN_PAIRS"), "max_pairs": const(imp, "MAX_PAIRS"),
        "max_fact": const(imp, "MAX_FACT"), "no_unlock": const(imp, "NO_UNLOCK"),
        "categories": [c[0] for c in cats], "category_names": dict(cats),
        "default_category": re.search(r'DEFAULT_CATEGORY\s*:?=\s*"(\w+)"', packs).group(1),
    }


# ---------- Lectura del catálogo ----------

def read_json(path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        return {"__error__": str(e)}


def index_ids():
    j = read_json(ROOT / "packs" / "index.json")
    return list(j.get("packs", [])) if isinstance(j, dict) else []


def load_groups():
    j = read_json(ROOT / "packs" / "groups.json")
    return list(j.get("groups", [])) if isinstance(j, dict) else []


def load_pack(pid):
    j = read_json(ROOT / "packs" / pid / "pack.json")
    return j if isinstance(j, dict) else {"__error__": "no es un objeto"}


def folders():
    d = ROOT / "packs"
    return sorted(p.name for p in d.iterdir() if p.is_dir() and (p / "pack.json").exists())


# ---------- Imágenes ----------

def png_info(path):
    """(ancho, alto, tiene_transparencia) de un PNG leyendo solo la cabecera; None si no es PNG."""
    with open(path, "rb") as f:
        head = f.read(33)
        if len(head) < 26 or head[:8] != b"\x89PNG\r\n\x1a\n":
            return None
        w, h = struct.unpack(">II", head[16:24])
        color_type = head[25]
        alpha = color_type in (4, 6)
        if not alpha:   # un PNG sin canal alfa puede llevar transparencia en un chunk tRNS
            f.seek(33)
            rest = f.read(4096)
            alpha = b"tRNS" in rest
    return w, h, alpha


# ---------- Validación ----------

def valid_id(s):
    return bool(s) and len(s) <= 32 and all(c in ID_CHARS for c in s)


def rel_path_ok(p):
    s = p.replace("\\", "/")
    while s.startswith("./"):
        s = s[2:]
    if not s or s.startswith("/") or ":" in s or "//" in s:
        return False
    if any(seg in ("..", ".", "") for seg in s.split("/")):
        return False
    return Path(s).suffix.lower() in EXTS


def check_pack(pid, c, groups_by_id):
    """Devuelve (errores, avisos) de un paquete oficial."""
    errs, warns = [], []
    base = ROOT / "packs" / pid
    p = load_pack(pid)
    if "__error__" in p:
        return ["pack.json no se puede leer (%s)" % p["__error__"]], warns
    if p.get("format") != 1:
        errs.append("format debe ser 1")
    if p.get("id") != pid or not valid_id(str(p.get("id", ""))):
        errs.append("el id (%r) debe ser válido y coincidir con la carpeta (%s)" % (p.get("id"), pid))
    if not str(p.get("name", "")).strip():
        errs.append("falta el nombre")
    unlock = p.get("unlock")
    if not isinstance(unlock, int) or not (1 <= unlock <= c["no_unlock"]):
        errs.append("unlock debe ser un entero de 1 a %d (es %r)" % (c["no_unlock"], unlock))
    cat = p.get("category", "")
    if cat not in c["categories"]:
        errs.append("categoría desconocida (%r); válidas: %s" % (cat, ", ".join(c["categories"])))
    gid = p.get("group", "")
    if gid:
        g = groups_by_id.get(gid)
        if g is None:
            errs.append("la materia %r no existe en packs/groups.json" % gid)
        elif cat and cat != g.get("category"):
            errs.append("la categoría (%s) debe ser la de su materia (%s)" % (cat, g.get("category")))
    if "core" in p and not isinstance(p["core"], bool):
        errs.append("core debe ser true o false")
    pairs = p.get("pairs")
    if not isinstance(pairs, list):
        return errs + ["falta la lista de parejas (pairs)"], warns
    n = len(pairs)
    if not (c["min_pairs"] <= n <= c["max_pairs"]):
        errs.append("%d parejas (deben ser de %d a %d)" % (n, c["min_pairs"], c["max_pairs"]))
    elif not (IDEAL_PAIRS[0] <= n <= IDEAL_PAIRS[1]):
        warns.append("%d parejas: los oficiales llevan de %d a %d" % (n, *IDEAL_PAIRS))
    used = set()
    for k, d in enumerate(pairs, 1):
        if not isinstance(d, dict):
            errs.append("la pareja %d no es un objeto" % k)
            continue
        pid_pair = str(d.get("id", k - 1)).strip().lower()
        if not valid_id(pid_pair):
            errs.append("id de pareja inválido en la %d (%r)" % (k, pid_pair))
        elif pid_pair in used:
            errs.append("id de pareja repetido (%r)" % pid_pair)
        used.add(pid_pair)
        fact = d.get("fact", "")
        if not isinstance(fact, str):
            errs.append("el dato de la pareja %d no es texto" % k)
        else:
            if len(fact) > c["max_fact"]:
                errs.append("el dato de la pareja %d tiene %d caracteres (máximo %d)" % (k, len(fact), c["max_fact"]))
            if not fact.strip():
                warns.append("la pareja %d no tiene dato curioso" % k)
        for side in ("a", "b"):
            img = d.get(side)
            if not isinstance(img, str):
                errs.append("la pareja %d no tiene imagen %r" % (k, side))
            elif not rel_path_ok(img):
                errs.append("ruta inválida en la pareja %d (%r)" % (k, img))
            elif not (base / img).is_file():
                errs.append("falta la imagen %s" % img)
            elif Path(img).suffix.lower() != ".png":
                warns.append("%s no es PNG: no puedo medirla (las oficiales son 512x512)" % img)
            else:
                info = png_info(base / img)
                if info is None:
                    errs.append("%s tiene extensión .png pero no es un PNG" % img)
                else:
                    w, h, alpha = info
                    if (w, h) != (SIDE, SIDE):
                        errs.append("%s mide %dx%d (debe ser %dx%d)" % (img, w, h, SIDE, SIDE))
                    if alpha:
                        warns.append("%s tiene transparencia (las oficiales van con fondo claro)" % img)
    lic = base / "LICENSE.txt"
    if lic.exists() and "anota aquí" in lic.read_text(encoding="utf-8", errors="ignore"):
        warns.append("LICENSE.txt sigue con el texto de ejemplo: anota el autor y la licencia de las imágenes")
    return errs, warns


def check_groups(c, groups):
    errs = []
    seen = set()
    for g in groups:
        gid = str(g.get("id", ""))
        if not valid_id(gid) or gid in seen:
            errs.append("materia %r: id inválido o repetido" % gid)
        seen.add(gid)
        if not str(g.get("name", "")).strip():
            errs.append("materia %r: falta el nombre" % gid)
        if g.get("category") not in c["categories"]:
            errs.append("materia %r: categoría desconocida (%r)" % (gid, g.get("category")))
        icon = str(g.get("icon", "paquete"))
        if not icon_exists(icon):
            errs.append("materia %r: no existe el icono %r" % (gid, icon))
        col = str(g.get("color", ""))
        if col and not re.fullmatch(r"[0-9a-fA-F]{6}", col):
            errs.append("materia %r: color %r no es hex de 6 dígitos" % (gid, col))
    return errs


def icon_exists(name):
    return (ROOT / "assets" / "emoji" / (name + ".png")).exists() or (ROOT / "assets" / "icons" / (name + ".svg")).exists()


# ---------- Comandos ----------

def cmd_check(args):
    c = gd_consts()
    groups = load_groups()
    groups_by_id = {g.get("id"): g for g in groups}
    ids = index_ids()
    total_err = total_warn = 0
    print("Materias con temas")
    ge = check_groups(c, groups)
    for e in ge:
        print("  ERROR  " + e)
    print("  %s" % ("%d errores" % len(ge) if ge else "OK (%d materias)" % len(groups)))
    total_err += len(ge)
    print("Índice")
    on_disk = folders()
    problems = []
    if len(set(ids)) != len(ids):
        problems.append("el índice repite algún id")
    problems += ["«%s» está en el índice pero no tiene carpeta con pack.json" % i for i in ids if i not in on_disk]
    problems += ["«%s» tiene carpeta pero no está en el índice (el juego no lo ve): corre `index`" % d for d in on_disk if d not in ids]
    for e in problems:
        print("  ERROR  " + e)
    print("  %s" % ("%d errores" % len(problems) if problems else "OK (%d paquetes)" % len(ids)))
    total_err += len(problems)
    wanted = args.ids or [i for i in ids if i in on_disk]
    print("Paquetes")
    for pid in wanted:
        if not (ROOT / "packs" / pid / "pack.json").exists():
            print("  %-12s ERROR  no existe packs/%s/pack.json" % (pid, pid))
            total_err += 1
            continue
        errs, warns = check_pack(pid, c, groups_by_id)
        status = "ERROR" if errs else ("aviso" if warns else "OK")
        print("  %-12s %s" % (pid, status))
        for e in errs[:8]:
            print("      ERROR  " + e)
        if len(errs) > 8:
            print("      ERROR  … y %d errores más" % (len(errs) - 8))
        for w in warns[:3]:
            print("      aviso  " + w)
        if len(warns) > 3:
            print("      aviso  … y %d avisos más" % (len(warns) - 3))
        total_err += len(errs)
        total_warn += len(warns)
    print("Topes del catálogo")
    entries = []
    for i in ids:
        p = load_pack(i)
        if "__error__" not in p:
            entries.append(p)
    for g in groups:
        n = sum(1 for p in entries if p.get("group") == g.get("id"))
        if n > c["max_themes"]:
            print("  ERROR  materia %s: %d temas (máximo %d)" % (g["id"], n, c["max_themes"]))
            total_err += 1
    for cat in c["categories"]:
        shown = set()
        for p in entries:
            cat_p = (groups_by_id.get(p.get("group")) or {}).get("category", p.get("category", c["default_category"]))
            if cat_p == cat:
                shown.add("g:" + p["group"] if p.get("group") in groups_by_id else "p:" + str(p.get("id")))
        flag = len(shown) > c["max_list"]
        print("  %s categoría %s: %d materias (máximo %d)" % ("ERROR " if flag else "OK    ", cat, len(shown), c["max_list"]))
        total_err += 1 if flag else 0
    print("\nResultado: %s (%d avisos)" % ("TODO OK" if total_err == 0 else "%d ERRORES" % total_err, total_warn))
    if total_err == 0:
        print("Siguiente paso: godot --headless --path . --import  y  tests/test_catalog.gd (la verdad final).")
    return 1 if total_err else 0


def cmd_list(_args):
    c = gd_consts()
    groups = load_groups()
    groups_by_id = {g.get("id"): g for g in groups}
    ids = index_ids()
    rows = []
    for i in ids:
        p = load_pack(i)
        if "__error__" in p:
            rows.append((i, "?", "?", "?", "?", "?", 0))
            continue
        g = groups_by_id.get(p.get("group", ""))
        cat = g["category"] if g else p.get("category", c["default_category"])
        core = p.get("core", int(p.get("unlock", 99)) < c["no_unlock"])
        rows.append((cat, (g or {}).get("name", "(suelto)"), i, p.get("name", i), len(p.get("pairs", [])),
                     p.get("unlock", "?"), "sí" if core else "no"))
    order = {cat: k for k, cat in enumerate(c["categories"])}
    rows.sort(key=lambda r: (order.get(r[0], 99),))
    print("%-13s %-14s %-11s %-18s %7s %6s %5s" % ("Categoría", "Materia", "Id", "Tema", "Parejas", "Unlock", "Core"))
    total = 0
    for r in rows:
        print("%-13s %-14s %-11s %-18s %7s %6s %5s" % r)
        total += r[4] if isinstance(r[4], int) else 0
    print("\n%d paquetes, %d parejas, %d materias con temas" % (len(rows), total, len(groups)))
    return 0


def cmd_new(args):
    c = gd_consts()
    pid = args.id
    if not valid_id(pid):
        die("el id debe usar minúsculas, números, - y _ (máximo 32)")
    if (ROOT / "packs" / pid).exists():
        die("ya existe packs/%s" % pid)
    groups_by_id = {g.get("id"): g for g in load_groups()}
    cat = args.category
    if args.group:
        if args.group not in groups_by_id:
            die("la materia %r no existe en packs/groups.json (créala con new-group)" % args.group)
        cat = groups_by_id[args.group]["category"]   # un tema toma la categoría de su materia
        if args.category and args.category != cat:
            die("la categoría de la materia %r es %s, no %s" % (args.group, cat, args.category))
    cat = cat or c["default_category"]
    if cat not in c["categories"]:
        die("categoría desconocida; válidas: %s" % ", ".join(c["categories"]))
    if not (c["min_pairs"] <= args.pairs <= c["max_pairs"]):
        die("--pairs debe estar entre %d y %d" % (c["min_pairs"], c["max_pairs"]))
    pack = {"format": 1, "id": pid, "name": args.name, "unlock": args.unlock, "category": cat}
    if args.group:
        pack["group"] = args.group
    pack["pairs"] = [{"a": "%02da.png" % k, "b": "%02db.png" % k, "fact": ""} for k in range(1, args.pairs + 1)]
    d = ROOT / "packs" / pid
    d.mkdir(parents=True)
    (d / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    (d / "LICENSE.txt").write_text("Imágenes de «%s»: anota aquí el autor y la licencia.\n" % args.name, encoding="utf-8")
    print("Creado packs/%s/ con %d parejas de ejemplo (pack.json y LICENSE.txt)." % (pid, args.pairs))
    cmd_index(argparse.Namespace(check=False))
    print("\nFalta:\n  1. Poner las imágenes %s … %s (PNG %dx%d, fondo claro) en packs/%s/ y completar los `fact`."
          % (pack["pairs"][0]["a"], pack["pairs"][-1]["b"], SIDE, SIDE, pid))
    print("  2. `python3 tools/pack_tool.py check %s`" % pid)
    print("  3. godot --headless --path . --import   y   tests/test_catalog.gd")
    if args.unlock >= c["no_unlock"]:
        print("  (unlock %d: el tema no entra al recorrido general; para que entre, pon unlock < %d o `\"core\": true`)"
              % (args.unlock, c["no_unlock"]))
    return 0


def cmd_new_group(args):
    c = gd_consts()
    if not valid_id(args.id):
        die("el id debe usar minúsculas, números, - y _ (máximo 32)")
    if args.category not in c["categories"]:
        die("categoría desconocida; válidas: %s" % ", ".join(c["categories"]))
    if not icon_exists(args.icon):
        die("no existe el icono %r en assets/emoji/ ni en assets/icons/" % args.icon)
    if args.color and not re.fullmatch(r"[0-9a-fA-F]{6}", args.color):
        die("--color debe ser hex de 6 dígitos, sin #")
    path = ROOT / "packs" / "groups.json"
    groups = load_groups()
    if any(g.get("id") == args.id for g in groups):
        die("ya existe la materia %r" % args.id)
    g = {"id": args.id, "name": args.name, "icon": args.icon, "category": args.category}
    if args.color:
        g["color"] = args.color.lower()
    groups.append(g)
    path.write_text(json.dumps({"groups": groups}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print("Materia «%s» agregada a packs/groups.json. Ahora: new <id> --group %s ..." % (args.name, args.id))
    return 0


def wanted_index():
    """Orden del índice: el actual se respeta; un paquete nuevo va después del último de su
    materia (si tiene) o al final; un id sin carpeta se quita."""
    on_disk = set(folders())
    order = [i for i in index_ids() if i in on_disk]
    for pid in folders():
        if pid in order:
            continue
        gid = load_pack(pid).get("group", "")
        at = len(order)
        if gid:
            mates = [k for k, i in enumerate(order) if load_pack(i).get("group") == gid]
            if mates:
                at = mates[-1] + 1
        order.insert(at, pid)
    return order


def cmd_index(args):
    path = ROOT / "packs" / "index.json"
    new = wanted_index()
    if new == index_ids():
        print("packs/index.json ya está al día (%d paquetes)." % len(new))
        return 0
    old = index_ids()
    added = [i for i in new if i not in old]
    removed = [i for i in old if i not in new]
    if args.check:
        print("packs/index.json NO está al día: +%s -%s" % (added or "[]", removed or "[]"))
        return 1
    path.write_text(json.dumps({"packs": new}, ensure_ascii=False) + "\n", encoding="utf-8")
    print("packs/index.json actualizado: agregados %s, quitados %s." % (added or "ninguno", removed or "ninguno"))
    return 0


def main():
    ap = argparse.ArgumentParser(description="Herramienta de contenido de Fichitas")
    ap.add_argument("--root", help="raíz del proyecto (por omisión, la del repositorio)")
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("list", help="estado de cada materia y tema").set_defaults(fn=cmd_list)
    p = sub.add_parser("check", help="valida paquetes, materias e índice")
    p.add_argument("ids", nargs="*")
    p.set_defaults(fn=cmd_check)
    p = sub.add_parser("new", help="crea el esqueleto de un paquete")
    p.add_argument("id")
    p.add_argument("--name", required=True)
    p.add_argument("--group", default="")
    p.add_argument("--category", default="")
    p.add_argument("--pairs", type=int, default=10)
    p.add_argument("--unlock", type=int, default=99, help="99 = no entra al recorrido general")
    p.set_defaults(fn=cmd_new)
    p = sub.add_parser("new-group", help="agrega una materia con temas a packs/groups.json")
    p.add_argument("id")
    p.add_argument("--name", required=True)
    p.add_argument("--category", required=True)
    p.add_argument("--icon", default="paquete")
    p.add_argument("--color", default="")
    p.set_defaults(fn=cmd_new_group)
    p = sub.add_parser("index", help="regenera packs/index.json")
    p.add_argument("--check", action="store_true", help="no escribe: sale con 1 si no está al día")
    p.set_defaults(fn=cmd_index)
    args = ap.parse_args()
    global ROOT
    if args.root:
        ROOT = Path(args.root).resolve()
    sys.exit(args.fn(args))


if __name__ == "__main__":
    main()
