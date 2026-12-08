# Cómo agregar un tema o una materia

Guía corta para sumar contenido sin romper nada. Las reglas completas están en `docs/PLAN_ESCALABILIDAD.md` (sección 7) y la verdad final la tiene `tests/test_catalog.gd`. La herramienta `tools/pack_tool.py` repite esas reglas para avisar antes, sin abrir Godot. Solo necesita Python 3 (sin instalar nada).

## Un tema nuevo en una materia que ya existe

```bash
python3 tools/pack_tool.py list                      # ver qué hay y qué ids están usados
python3 tools/pack_tool.py new alg2 --name "Álgebra 2" --group matematicas --pairs 10
```

Esto crea `packs/alg2/` con un `pack.json` de ejemplo (parejas `01a.png`/`01b.png`…, `fact` vacío) y un `LICENSE.txt`, y lo agrega a `packs/index.json` justo después del último tema de su materia. Después:

1. Poner las imágenes en `packs/alg2/` (PNG de **512×512**, fondo claro, un solo concepto por imagen) con los nombres que dice `pack.json`, y completar los `fact` (hasta 300 caracteres).
2. Anotar en `LICENSE.txt` quién hizo las imágenes y con qué licencia.
3. `python3 tools/pack_tool.py check alg2` hasta que diga `OK`.
4. `godot --headless --path . --import` (genera los `.import` de las imágenes nuevas) y correr `tests/test_catalog.gd` y `tests/test_nav.gd`.
5. Probar en el Álbum y en una partida de cada modo.
6. Subir **juntos** el `pack.json`, las imágenes **y sus `.import`**.

## Una materia nueva (un grupo de temas)

```bash
python3 tools/pack_tool.py new-group quimica --name "Química" --category nerds --icon alembic
python3 tools/pack_tool.py new qui_organica --name "Orgánica" --group quimica --pairs 10
```

El icono es el nombre de un archivo de `assets/emoji/` (PNG a color) o de `assets/icons/` (SVG). El color es opcional (`--color ffd966`). Un tema con `--group` toma la categoría de su materia.

## Reglas que conviene recordar

- **Ids:** minúsculas, números, `-` y `_`, hasta 32 caracteres. Un id **nunca se renombra** una vez publicado: rompería el progreso del jugador. Si hace falta otro, se crea uno nuevo.
- **Topes** (los vigila `test_catalog`): hasta 12 temas por materia, 15 materias por categoría y 15 losetas por lista. Con 8 a 12 parejas por tema salen niveles útiles (el importador admite de 3 a 60).
- **Recorrido general:** un tema nuevo **no** entra por omisión (`--unlock 99`). Para que entre, usa `--unlock <nivel>` (menor que 99) o agrega `"core": true` al `pack.json`.
- **Orden:** el de `packs/index.json`. `python3 tools/pack_tool.py index` lo regenera (un tema nuevo va tras el último de su materia, y quita los ids sin carpeta); con `--check` no escribe y avisa si está desactualizado.
- **Tamaño:** al pasar de un múltiplo de 10 temas, repetir la medición del AAB (sección 6.3 del plan).

## Comandos

| Comando | Qué hace |
|---|---|
| `list` | Tabla de paquetes: categoría, materia, parejas, `unlock`, `core`. |
| `check [id …]` | Valida materias, índice, paquetes (`pack.json`, parejas, imágenes 512×512, datos) y los topes. Sale con código 1 si hay errores. |
| `new <id> --name … [--group …] [--pairs N] [--unlock N]` | Crea el esqueleto de un paquete y actualiza el índice. |
| `new-group <id> --name … --category … [--icon …] [--color …]` | Agrega una materia a `packs/groups.json`. |
| `index [--check]` | Regenera `packs/index.json`. |
