#!/usr/bin/env python3
"""Agrega los presets de exportación de escritorio (y web) a `export_presets.cfg`.

  python3 tools/desktop_presets.py                 # Linux y Windows
  python3 tools/desktop_presets.py linux windows web
  python3 tools/desktop_presets.py --check         # solo dice qué falta

`export_presets.cfg` no se versiona (puede llevar contraseñas del keystore de Android), así que cada
máquina lo arma. Este script solo AGREGA los presets que falten, con el número siguiente: nunca toca los
que ya existen (el de Android incluido). Usa solo la biblioteca estándar de Python.
Después: godot --headless --path . --export-release "Linux"   (o "Windows" / "Web")
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CFG = ROOT / "export_presets.cfg"

# Lo que es solo de desarrollo queda fuera del paquete: el MISMO filtro que el preset de Android (ver README).
# El complemento `godot_ai` quita por su cuenta el autoload `_mcp_game_helper` al exportar.
EXCLUDE = ("tests/*, docs/*, tools/*, .agents/*, addons/godot_ai/*, addons/godot_ai/**/*, scripts/dev_taller.gd, "
           "scripts/dev_knobs.gd, scenes/dev_taller.tscn, AGENTS.md, README.md, skills-lock.json")

COMMON = '''export_filter="all_resources"
include_filter=""
exclude_filter="%s"
export_path="%s"
patches=PackedStringArray()
encryption_include_filters=""
encryption_exclude_filters=""
seed=0
encrypt_pck=false
encrypt_directory=false
script_export_mode=2
'''

PRESETS = {
    "linux": ("Linux", "Linux", "build/linux/Fichitas.x86_64", '''custom_template/debug=""
custom_template/release=""
debug/export_console_wrapper=1
binary_format/embed_pck=true
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
binary_format/architecture="x86_64"
'''),
    "windows": ("Windows", "Windows Desktop", "build/windows/Fichitas.exe", '''custom_template/debug=""
custom_template/release=""
debug/export_console_wrapper=1
binary_format/embed_pck=true
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
binary_format/architecture="x86_64"
codesign/enable=false
application/modify_resources=false
application/product_name="Fichitas"
application/file_description="Fichitas"
'''),
    "web": ("Web", "Web", "build/web/index.html", '''custom_template/debug=""
custom_template/release=""
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=true
html/custom_html_shell=""
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
'''),
}


def existing_names(text):
    names = []
    for m in re.finditer(r'^\[preset\.(\d+)\]\s*\nname="([^"]*)"', text, re.M):
        names.append((int(m.group(1)), m.group(2)))
    return names


def build(n, key):
    name, platform, path, options = PRESETS[key]
    head = '[preset.%d]\n\nname="%s"\nplatform="%s"\nrunnable=true\nadvanced_options=false\ndedicated_server=false\ncustom_features=""\n' % (n, name, platform)
    return head + COMMON % (EXCLUDE, path) + '\n[preset.%d.options]\n\n' % n + options


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    check = "--check" in sys.argv
    keys = [a.lower() for a in args] or ["linux", "windows"]
    for k in keys:
        if k not in PRESETS:
            sys.exit("Plataforma desconocida %r (válidas: %s)" % (k, ", ".join(PRESETS)))
    text = CFG.read_text(encoding="utf-8") if CFG.exists() else ""
    have = existing_names(text)
    names = {n for _, n in have}
    missing = [k for k in keys if PRESETS[k][0] not in names]
    for k in keys:
        if k not in missing:
            print("Ya existe el preset %r: no se toca." % PRESETS[k][0])
    if not missing:
        return 0
    if check:
        print("Faltan los presets: %s" % ", ".join(PRESETS[k][0] for k in missing))
        return 1
    n = max([i for i, _ in have], default=-1) + 1
    out = text.rstrip("\n") + ("\n\n" if text.strip() else "")
    for k in missing:
        out += build(n, k) + "\n"
        print("Agregado el preset %r (preset.%d)." % (PRESETS[k][0], n))
        n += 1
    CFG.write_text(out.rstrip("\n") + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
