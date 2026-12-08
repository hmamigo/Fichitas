# Plan de escalabilidad: de 19 a unos 200 temas

Estado: **propuesta aprobada en conversación (30 de noviembre de 2026)**. Objetivo declarado por el autor: unos **200 temas** en uno o dos años. Hechas hasta ahora: la sonda de medición (`tools/probe_escala.gd`), el test de contenido (F7a, `tests/test_catalog.gd`), el catálogo liviano con carga perezosa (F1), el registro de estaciones de `Board` (F2), la navegación por niveles (F3), el Álbum jerárquico (F4), los recorridos, el repaso por materia y "Continuar" (F5) y las herramientas de contenido (F7b). Falta F6 (tamaño y distribución); F8 (suelo que sigue a la cámara) queda en espera. Para retomar, ver `docs/ENTREGA_2026-12-08.md`.

Este documento sirve para retomar el trabajo en cualquier momento: explica por qué hay que reestructurar (con mediciones), cómo debe quedar el proyecto, en qué orden hacerlo, qué archivos se tocan en cada paso y cómo saber que cada paso salió bien. Las cifras marcadas como *estimación* o *propuesta* son juicio de diseño, no mediciones.

## 0. Resumen

- **Problema:** hoy cada pantalla de lista (Materias, Álbum) es una mesa larga que muestra todo a la vez, y todas las texturas se cargan al arrancar. Con 10 veces más contenido, el Álbum tendría 3 680 fichas 3D y el suelo de cubos pasaría de 9 600 a 73 000 instancias. En un móvil modesto eso no corre.
- **Solución en una frase:** *toda lista tiene un tamaño acotado* (navegación Categoría → Materia → Tema, y el Álbum con la misma jerarquía) y *solo se carga lo que se va a usar* (catálogo liviano + texturas bajo demanda).
- **Riesgo aparte, y grande:** el **tamaño de la app**. Con el formato de textura actual cada pareja pesa unos 0,35 MB; 200 temas serían unos 680 MB, muy por encima del límite de 200 MB del módulo base de Google Play. Hay que resolverlo antes de llegar a unos 50 temas (ver sección 6).
- **Orden recomendado:** F0 sonda (hecha) → F7a test de contenido (hecha) → F1 catálogo y carga perezosa (hecha) → F2 registro de estaciones (hecha) → F3 navegación por niveles (hecha) → F4 Álbum jerárquico (hecha) → F5 recorridos y "Continuar" (hecha) → F7b herramientas de contenido (hecha) → F6 tamaño y distribución. F8 (suelo que sigue a la cámara) solo si hace falta.
- **No se rompe nada guardado:** los ids de paquete y de pareja y el formato de `progress.json` se conservan (solo se agregan claves).

| Fase | Qué | Tamaño | Visible para el jugador |
|---|---|---|---|
| F0 | Sonda de medición y este documento | pequeño | no |
| F7a | Test que valida todo el contenido | pequeño | no |
| F1 | Catálogo liviano y texturas bajo demanda | medio | no (arranque más rápido) |
| F2 | Registro de estaciones en `Board` (refactor) | medio | no |
| F3 | Navegación Categoría → Materia → Tema | grande | sí |
| F4 | Álbum jerárquico | medio | sí |
| F5 | Recorrido por materia, repaso por materia, "Continuar" | medio | sí |
| F6 | Tamaño de la app y distribución | grande, con incertidumbre | no |
| F7b | Herramientas y guía de contenido | pequeño a medio | no |
| F8 | Suelo que sigue a la cámara (opcional) | medio | no |

El tamaño es relativo (pequeño ≈ un parche corto; grande ≈ varios parches y mucha prueba en el móvil).

---

## 1. Objetivo, alcance y restricciones

**Objetivo:** que el juego siga siendo fluido, ordenado y fácil de navegar con ~200 temas (≈ 2 000 parejas, ≈ 4 000 imágenes), sin cambiar el estilo visual ni las reglas de juego.

**Restricciones que se mantienen** (de `AGENTS.md`, decisiones cerradas): solo Android vertical; Godot 4.7.2, renderizador Compatibility; entrada táctil; un solo mundo con estaciones y la cámara que viaja; sin premium, sin servidor, sin Play Billing, sin cronómetro ni música; dentro del ecosistema de Google Play; compatibilidad con paquetes y progreso existentes.

**Fuera de alcance:** cambiar el formato de pareja (`id`, `a`, `b`, `fact`), el repaso espaciado, los modos de juego o el sistema de rondas.

---

## 2. Diagnóstico (con mediciones)

Todo lo de esta sección se reproduce con:

```bash
godot --headless --path . --script res://tools/probe_escala.gd            # ×1, ×5 y ×10
godot --headless --path . --script res://tools/probe_escala.gd -- 20      # solo ×20
```

Las simulaciones ×5 y ×10 repiten el catálogo actual; sirven para ver cómo crece cada cosa, no para predecir tiempos de un móvil. Los tiempos son de escritorio y sin GPU (no suben texturas).

### 2.1 Las listas largas

| | Hoy (19 paquetes, 184 parejas) | ×5 (~95 paquetes) | ×10 (~190 paquetes) |
|---|---|---|---|
| Losetas en Materias | 18 | — | — |
| Alto de la mesa de Materias | 42 u | — | — |
| Fichas 3D en el Álbum | 368 | 1 840 | 3 680 |
| Alto de la mesa del Álbum | 112 u | 507 u | 1 009 u |
| Cubos del suelo (en el Álbum) | 9 589 | 37 657 | 73 322 |
| Construir el Álbum (escritorio) | — | ~240 ms | ~450 ms |

El Álbum y Materias son **una mesa por pantalla**: su alto crece en línea recta con el contenido. Cada ficha del Álbum lleva 3 `MeshInstance3D` y un material propio; 3 680 fichas son más de 11 000 `MeshInstance3D`.

### 2.2 El suelo de cubos

`Board._fit_floor_depth()` mide hasta dónde ve la cámara en los extremos de Materias, Temas y Álbum y llama a `FloorCubes.set_depth()`. Es buena idea (un paquete nuevo no obliga a tocar constantes), pero **el suelo crece con la lista más larga**:

- Mínimo (menú, tablero): ~5 200 cubos (`z_far` 38).
- Materias hoy: 5 562.
- Álbum hoy: **9 589** (`z_far` 66). Ya supera los "~5 200 a ~6 500" que dice `AGENTS.md`; esa cifra quedó vieja cuando el Álbum creció.
- `tests/test_floor.gd` exige ≤ 7 500 con la profundidad mínima, pero **no mira el suelo ya ajustado al Álbum**, así que el exceso no salta en las pruebas.

Consecuencia: con listas acotadas el suelo vuelve a su mínimo en todas las estaciones.

### 2.3 Carga y memoria

- `main._ready()` llama a `Packs.load_all()`, que carga **todas** las texturas de **todos** los paquetes al arrancar. Hoy: 368 imágenes, ~0,4 a 0,8 s en escritorio sin GPU (la primera medición dio 428 ms y la última 800 ms: depende de la caché del disco; sirve la tendencia, no el número).
- En un móvil cada textura 512×512 comprimida (ETC2) ocupa ~175 KB de memoria de vídeo; 4 000 imágenes serían ~680 MB: **inviable** si se cargan todas.
- El resto del código (`Levels`, progreso, repaso) solo necesita los **ids** de las parejas, no las imágenes. Las imágenes solo hacen falta al jugar un nivel, al abrir una pareja en el Álbum y en la victoria.

### 2.4 Tamaño de la app

Medido sobre `.godot/imported` (formato ETC2, el de Android):

| | Valor |
|---|---|
| Parejas / imágenes | 184 / 368 |
| PNG fuente (sin comprimir a GPU) | 7,6 MB (21 KB por imagen) |
| Textura importada ETC2 con mipmaps | 64,3 MB (**175 KB por imagen**, ~0,35 MB por pareja) |
| Iconos y emoji (`assets/`) | ~1,9 MB |
| Parejas por paquete | mín. 8, máx. 12, media 9,7 |

Proyección con el formato actual (*estimación*): 200 temas × 9,7 parejas ≈ 1 940 parejas ≈ **680 MB**.

Límites de Google Play (verificados el 30/11/2026 en la ayuda de Play Console): módulo base **200 MB**, cada paquete de recursos hasta **1,5 GB**, total acumulado **4 GB**, máximo **100** paquetes de recursos por app; los límites se miden sobre el **tamaño de descarga comprimido**; por encima de 200 MB Play puede mostrar un aviso al descargar con datos móviles (comprobar el texto vigente en Play Console antes de depender de ello). Detalle y opciones en la sección 6.

Con el formato actual, sin ninguna otra compresión, el límite de 200 MB se alcanzaría hacia las ~570 parejas (**~59 temas**). La compresión adicional que aplica Play lo movería algo más allá; cuánto, hay que medirlo (sección 6.3).

### 2.5 `Board` repite cada estación en muchos lugares

Agregar la estación de temas obligó a tocar `board.gd` en unos diez puntos (variable, creación, relé de `sfx`, `build_*`, `_list_station`, `_pose`, `_pan_bounds`, `fly_to_station` para la posición inicial, `_remember_view`, `_apply_station_visibility`, `_fit_floor_depth`, `_refresh_floor`, `_station_tap`). Una estación más por la misma vía significa otro puñado de ediciones y de lugares donde olvidarse de una. Es la razón de F2.

### 2.6 El recorrido general

`Levels.pick_general()` mezcla todas las materias con `unlock <= nivel` y garantiza una pareja del paquete "más reciente". Con 200 temas deja de tener sentido como una sola mezcla; hay que decidir qué entra (sección 11) y ofrecer un recorrido por materia (F5).

### 2.7 Pruebas con cifras fijas

Estas pruebas se rompen por diseño al crecer el catálogo o cambiar la navegación y habrá que actualizarlas en la fase correspondiente:

- `tests/run_tests.gd`: cifras derivadas de `packs/index.json` (F7a).
- `tests/test_flow.gd`: 18 losetas en Materias, `_open_group("matematicas")`, estaciones y distancias.
- `tests/test_review.gd`: 19 losetas en Materias.
- `tests/test_groups.gd`: mesa de temas y botón de volver.
- `tests/test_flow.gd` (álbum): cuenta las fichas de **todas** las parejas.
- Varias comprobaciones de suelo usan `FloorCubes.X_MIN`/`X_MAX` (si se reubican estaciones hay que revisar el rango).

---

## 3. Principios de diseño

1. **Toda lista tiene un tope.** Ninguna estación de lista muestra más de `MAX_LIST` elementos (propuesta: **15** losetas). Se garantiza con jerarquía y con un test que revisa el contenido real.
2. **Se carga lo que se usa.** El arranque lee solo metadatos (JSON); las imágenes se cargan al jugar o al abrir un paquete en el Álbum, y se sueltan al salir.
3. **Los ids son sagrados.** No cambian los ids de paquete (`mat`, `qui`…), ni los de pareja (`"<paquete>:<id>"`), ni las claves de `progress.json`. Todo cambio de datos es aditivo.
4. **El mundo sigue siendo uno solo.** La navegación nueva usa los mismos vuelos de cámara y las mismas losetas; no se agregan pantallas 2D.
5. **Cambios pequeños y verificables.** Un parche por paso, con sus pruebas, y `AGENTS.md` actualizado en el mismo parche.
6. **Guardas permanentes.** Los presupuestos de la sección 4.7 se convierten en pruebas que fallan si alguien los rompe.

---

## 4. Arquitectura objetivo

### 4.1 Modelo de datos: el árbol ya existe

La jerarquía necesaria **ya está en los datos**, solo que la interfaz la aplana:

```
Categoría (Packs.CATEGORIES: peques, exploradores, nerds)
  └─ Materia  = un grupo de packs/groups.json,  o un paquete suelto
       └─ Tema = un paquete (packs/<id>/pack.json, campo "group")
            └─ Parejas (3 a 60)
```

- Un paquete **sin** `group` es una materia con un único tema: al tocarlo se pasa directo al modo.
- Un paquete **con** `group` es un tema de esa materia; toma la categoría de la materia (`Packs.apply_groups`).
- **Profundidad máxima: 3 niveles de lista** (categorías, materias, temas) más el paso de modo. Propuesta: no admitir un árbol arbitrario; es más simple y alcanza.

Capacidad con los topes propuestos: 3 categorías × 15 materias × 12 temas = **540 temas**, más del doble del objetivo.

Campos que se agregan (todos opcionales, con valor por omisión, para no romper paquetes existentes ni externos):

| Dónde | Campo | Para qué |
|---|---|---|
| `groups.json` | `sub` | línea descriptiva de la materia en su loseta |
| `pack.json` | `order` | orden manual dentro de su materia (sin él, el de `index.json`) |
| `pack.json` | `core` (bool) | si entra al recorrido general (sustituye el uso de `unlock` como "entra o no") |

Las categorías siguen en código (`Packs.CATEGORIES`); no hace falta mover a JSON.

### 4.2 Carga perezosa (F1)

Se separa el **catálogo** (liviano) del **contenido** (texturas):

```gdscript
# Catálogo: solo JSON. Arranca rápido y se mantiene en memoria todo el tiempo.
Packs.load_catalog() -> Array   # [{id, name, unlock, category, group, external, premium,
                                #   pairs: [{id, fact, a_path, b_path}]}]

# Contenido: texturas bajo demanda.
Packs.hydrate(pairs: Array) -> Array   # devuelve parejas con "a" y "b" como Texture2D
Packs.release(pairs: Array) -> void    # suelta las referencias (el motor libera lo no usado)
```

- `Packs.load_all()` queda como envoltorio (catálogo + `hydrate` de todo) mientras se migra el resto, y se elimina al final de F1.
- Quién necesita ids y **no** texturas: `Levels` (todo), `Progress`, `main._pack_card`, `_group_card`, `_go_album` (conteos), repaso.
- Quién necesita texturas: `_prepare()`/`_start()` (las parejas elegidas del nivel), el Álbum (solo el paquete abierto) y la victoria (ya hidratadas, son las del nivel).
- Los recursos de `res://` los cachea el motor mientras alguien los referencia: soltar las referencias basta para liberarlos. Los paquetes externos (`ImageTexture` desde disco) se hidratan igual.
- Para evitar un tirón al empezar el nivel: pedir la carga con `ResourceLoader.load_threaded_request()` mientras el jugador elige el modo (tarda ≥ 1 s), y empezar la partida cuando estén listas. Mientras tanto, nada visible cambia.

### 4.3 Navegación por niveles (F2 y F3)

**Fila de estaciones** (X del mundo; así quedó tras F3 y F4):

```
 ayuda   menú    categ.  materias  temas   hoja     tablero  victoria
 -60     -50     -40     -30       -20     -10       0       +10
```

- Todas las estaciones quedan a 10 unidades de la anterior (fila pareja).
- Desde F4 el álbum ya no es una estación propia a la izquierda del menú: su mesa de parejas vive en la posición "hoja" (-10), así que la ayuda quedó en -60.
- La estación "hoja" (-10) es la que sigue a un tema: **Modo** si se viene a jugar, **Álbum de un paquete** si se viene al Álbum (ver 4.4).
- `FloorCubes.X_MIN` (-69) cubre todo; revisarlo en el test al mover estaciones.

**Qué muestra cada nivel:**

| Nivel | Estación | Contenido (≤ 15 losetas) |
|---|---|---|
| 0 | `cats` | "Continuar" (si hay), Recorrido general, Repaso, las 3 categorías, "Más" (cargar paquete, próximamente) |
| 1 | `subjects` | "Recorrido de la categoría" opcional, y las materias y paquetes sueltos de esa categoría |
| 2 | `themes` | "Recorrido de «Materia»", y los temas de esa materia |
| hoja | `mode` o `album` | Modo (Memoria / Asociación) o las parejas del paquete |

**Piezas nuevas:**

- `scripts/catalog.gd` (`class_name Catalog`): construye el árbol a partir de paquetes, grupos y categorías; `children(node)`, `node(id)`, `path(id)`, y estadísticas agregadas por nodo (parejas, dominadas, por repasar, niveles) con caché que se invalida al cambiar el progreso.
- Navegador (en `main.gd` o un script aparte): pila de nodos y un "propósito" (`play` o `album`). Reemplaza a `_group_open`. Gestiona Atrás, el texto del botón de volver ("Menú", "Categorías", "Materias") y qué se recuerda de cada lista.
- `Board`: registro de estaciones (F2, hecho), con una interfaz común, la clase base `Station` (`fit_distance()`, `pan_bounds()`, `initial_z()`, `clear_rects()`, `tap()`, `remembers_view()` y la señal `sfx`), para que `_pose`, `_pan_bounds`, visibilidad, suelo y toques se escriban **una sola vez** para todas. Una estación nueva (la de categorías de F3) se agrega con una línea: `_add_station("cats", StationSubjects.new(), CATS_X)`.

**Memoria de la vista:** `_view_mem` se indexa por estación y por nodo (`"subjects:exploradores"`), así volver con Atrás deja la lista donde estaba y abrir otra rama empieza por arriba (`forget_view` ya existe y se generaliza).

**Atrás, paso a paso (propósito `play`):** modo → temas → materias → categorías → menú. Desde un paquete suelto (sin tema): modo → materias → categorías → menú.

### 4.4 Álbum jerárquico (F4)

El Álbum usa **el mismo navegador** con propósito `album`: menú → categorías → materias → temas → *álbum de ese paquete*.

- Las losetas de lista muestran "Dominadas X de Y" en lugar del nivel.
- La hoja es `StationAlbum.build()` con **una sola sección** (el paquete): cabecera, barra y las parejas. Con el tope de 60 parejas por paquete son ≤ 120 fichas, acomodadas en dos parejas por fila (≈ 42 unidades de fichas, ≈ 46 de mesa), acotado por construcción.
- El diálogo de dato curioso y el aviso de "aún no está dominada" no cambian.
- Se mantiene una loseta superior con el total de la colección ("Toda tu colección: X de Y parejas dominadas").
- La estación pasa a vivir en la posición "hoja" (-10). Su mesa (4 columnas, dos parejas por fila, ~6,4 de ancho) cabe entre la de temas (-20) y el tablero (0) sin tocarlos; verificarlo con la prueba de vuelo en pantalla ancha.

### 4.5 Recorridos, repaso y "Continuar" (F5)

- **Recorrido general:** se conserva, pero solo entran los paquetes con `core: true` (los que hoy tienen `unlock` < 99). Un paquete nuevo es `core: false` por omisión.
- **Recorrido de materia:** nuevo, en la lista de cada materia. Mezcla sus temas con la misma progresión de tamaños (`Levels.PAIRS`) y su propio progreso: `Progress.data["grp"][<id de materia>]` (clave nueva, aditiva).
- **Repaso por materia:** `Levels.due_pairs()` acepta un conjunto de paquetes; el repaso global se conserva.
- **Continuar donde quedaste:** `Progress.data["last"] = {sid, grp}` (clave nueva) se guarda en `_start()`; en el nivel 0 aparece una loseta "Continuar: <tema> · Nivel N" si el paquete existe.

### 4.6 El suelo

Con listas acotadas el suelo vuelve al mínimo (~5 200 cubos) en todas las estaciones. Aun así se mantiene como red de seguridad: **un test** recorre todas las estaciones con un catálogo sintético de 200 temas y exige ≤ 7 500 cubos. F8 describe la alternativa (suelo que sigue a la cámara) por si algún día hace falta que no dependa de la longitud de nada.

### 4.7 Presupuestos (propuesta; se vuelven pruebas)

| Presupuesto | Valor | Guarda |
|---|---|---|
| Losetas por lista | ≤ 15 (más cabeceras) | `test_catalog` sobre el contenido real |
| Cubos del suelo en cualquier estación | ≤ 7 500 | `test_floor` / `test_nav` |
| Texturas de paquete cargadas tras `_ready()` | 0 | `test_catalog` (cuenta recursos) |
| Paquetes hidratados a la vez | ≤ 2 (el del nivel y el que se prepara) | `test_catalog` |
| Fichas 3D en una estación de álbum | ≤ 120 | `test_flow` |
| Carga del catálogo (escritorio, sin GPU) | < 300 ms con 200 paquetes sintéticos | sonda (no automatizable con rigor) |

---

## 5. Plan por fases

Cada fase termina con un parche, sus pruebas en verde, `AGENTS.md` al día y una prueba en el móvil donde se indica.

### F0. Sonda de medición y documento (hecha)

`tools/probe_escala.gd` y este archivo. Criterio: las cifras de la sección 2 se reproducen.

### F7a. Test de contenido (hecha)

Una guarda barata que protege todo lo demás mientras se agrega contenido.

- Archivo nuevo `tests/test_catalog.gd`: recorre `packs/index.json` y valida cada `pack.json` (formato, `id` único y válido, 3 a 60 parejas, ids de pareja únicos, imágenes existentes y de 512×512 para los oficiales, `fact` ≤ 300 caracteres, `category` y `group` válidos) y, sobre el árbol de 4.1, que **ninguna lista supere `MAX_LIST`** y que ninguna materia tenga más de 12 temas. Los topes viven en `Packs.MAX_LIST` (15) y `Packs.MAX_THEMES` (12).
- `tests/run_tests.gd`: dejar de fijar "19 paquetes / 184 parejas"; contar desde `index.json`.
- Criterio: pasa hoy con el contenido actual; falla si se agrega un paquete mal formado.

### F1. Catálogo liviano y carga perezosa (hecha)

Objetivo: arrancar sin cargar ninguna imagen de paquetes, y cargarlas al jugar o abrir el Álbum.

- `scripts/packs.gd`: `load_catalog()`, `hydrate()`, `release()`; `load_all()` queda como envoltorio temporal para pruebas, taller y sonda.
- `scripts/main.gd`: `packs` es el catálogo. `_prepare()` hidrata las parejas elegidas (y `_play_review()` las del repaso); `_go_album()` hidrata las materias abiertas y suelta las del álbum anterior; `_help_pairs()` hidrata las dos fichas de ejemplo; `_on_pack_file()` recarga el catálogo.
- `scripts/levels.gd`: sin cambios funcionales (usa ids).
- Paquetes externos (`pack_import.gd`): sin cambio de formato; se hidratan desde `user://`.
- Pruebas: `test_packs` (importación y reemplazo siguen igual), `test_catalog` (0 texturas tras `_ready`), `test_game`/`test_rounds` (las parejas que reciben ya vienen hidratadas), `test_flow` y `test_review`.
- Criterio de aceptación: tras `_ready()` no hay texturas de paquetes cargadas; jugar un nivel, la victoria y el Álbum se ven idénticos; la sonda muestra un tiempo de carga de catálogo muy inferior al de `load_all` (7 ms contra 269 ms en escritorio, Apéndice A).
- Riesgos: un tirón al empezar el nivel (mitigar con la precarga durante el paso de modo); una ruta que olvida hidratar (la prueba la detecta porque `a`/`b` serían `null`).
- Prueba en el móvil: arranque, jugar un nivel de cada categoría, Álbum.

### F2. Registro de estaciones en `Board` (hecha)

Objetivo: que agregar o quitar una estación sea una línea, no doce.

- `scripts/station.gd` (nuevo): clase base `Station` con el contrato común y valores neutros (`fit_distance()` 0, `pan_bounds()` cero, `initial_z()` 0, `clear_rects()` a partir de `clear_rect()`, `tap()` vacío, `remembers_view()` falso) y la señal `sfx`. Las seis estaciones heredan de ella y solo sobrescriben lo que cambia; `StationSubjects`, `StationAlbum` y `StationHelp` recuerdan la vista.
- `scripts/board.gd`: `stations: Dictionary` (nombre → `Station`) y `_add_station()`, que coloca la estación, la cuelga, conecta su `sfx` y la registra. Una única implementación de `_pose()`, `_pan_bounds()`, `_apply_station_visibility()`, `_remember_view()`, `_refresh_floor()`, `_fit_floor_depth()`, `_station_tap()` y de la posición inicial en `fly_to_station()`, que recorren el registro. Se eliminó `_list_station()`. El menú conserva su punto de mira propio (`menu_look_z`) y todas las estaciones comparten la distancia `CamView.VIEW_DIST`; el tablero no es una estación del registro y conserva su encuadre de juego. Las variables tipadas (`menu_station`, `subject_station`…) siguen existiendo: `main` y las pruebas las usan.
- Sin cambios de comportamiento ni de posiciones.
- Criterio cumplido: las 11 pruebas pasan sin tocar sus expectativas; el estado numérico (pose, paneo, zoom, `z_far` y cubos del suelo) y las capturas de las 11 vistas (menú, materias arriba y abajo, temas, modo, partida, victoria, álbum arriba y abajo, ayuda, menú de nuevo) son idénticos antes y después, salvo las dos zonas animadas por el reloj (logo del menú y fichas de ejemplo de la ayuda), que ya difieren entre dos corridas del mismo código.
- Resultado: `board.gd` pierde unas 80 líneas netas; la última estación (`help`) ahora también participa del relé de `sfx` (no emite nada, sin efecto visible).

### F3. Navegación Categoría → Materia → Tema (hecha)

El cambio más visible y el más grande. Se probó con capturas de cada nivel (576×1280) y con la batería completa.

- `scripts/catalog.gd` (nuevo, `class_name Catalog`): solo funciones sobre el catálogo y los grupos: `category()`, `entries()` (las materias y paquetes sueltos de una categoría), `group_packs()`, `packs_of()` y `stats()` (parejas, dominadas, por repasar y niveles de varios paquetes). Los topes de lista siguen en `Packs.MAX_LIST` y `Packs.MAX_THEMES` (de F7a).
- `scripts/board.gd`: estación nueva `cats` (`cat_station`, otra instancia de `StationSubjects`) en x = -40, con una línea de `_add_station()`; `build_cats()`. La estación `subjects` pasa a ser el nivel 1 y `themes` el 2. Menú, álbum y ayuda se corren a la izquierda (-50, -60 y -70; la ayuda volverá a -50 cuando F4 saque el álbum de su posición). La fila quedó pareja, a 10 entre estaciones. `_view_mem` ya era por estación, así que cada lista recuerda su desplazamiento sin cambios.
- `scripts/floor_cubes.gd`: `X_MIN` pasa de -60 a -79 para que la vista de la ayuda siga sobre el suelo (unos 800 cubos más).
- `scripts/main.gd`: `_group_open` y `_top_cards()` se sustituyen por `_nav` (el camino: `[]`, `["cat:<id>"]` o `["cat:<id>", "grp:<id>"]`) y por `_level0_cards()`, `_category_cards()` y `_group_cards()`. `_go_subjects()` muestra el nivel actual y pone el texto del botón de volver ("Menú", "Categorías" o "Materias"); `_open_category()`, `_open_group()` (completa el camino con su categoría) y `_close_level()`; `_valid_nav()` corta una rama que ya no existe. `_on_subject()` entiende `cat:<id>`, `grp:<id>` y paquetes, y tras importar un paquete se abre la lista donde quedó.
- Las tarjetas de categoría reutilizan `Cards.subject` (icono, nombre, "N materias", "Dominadas X de Y" y la barra de niveles): no hizo falta tocar `cards.gd`.
- `scripts/dev_taller.gd`: el taller también abre la estación de categorías.
- Pruebas: `test_groups`, `test_flow` y `test_review` actualizados a los tres niveles; `test_catalog` corregido para contar **materias** por categoría (antes contaba paquetes, y con 200 temas habría fallado sin motivo); **`tests/test_nav.gd` nuevo** (camino completo de ida y vuelta, caminos inválidos y un catálogo sintético de 219 temas).
- Criterio cumplido: con 219 temas la lista más larga tiene 13 losetas (tope 15) y la de temas 7 (tope 12); se llega a los 219 temas navegando el árbol; el suelo se queda en 6 741 cubos y en su profundidad mínima con las listas más largas armadas (hoy, con el Álbum actual, son 9 589); en los extremos de las tres listas la vista cae sobre el suelo.
- Decisión del autor: las tres categorías son **losetas grandes** en el nivel 0 (no cabeceras con materias debajo).
- Pendiente de este paso: probarlo en el móvil (sobre todo el vuelo largo menú → categorías) y decidir si "Para todos" y "Más" se quedan en el nivel 0; "Continuar" llega en F5.
- Riesgo que se mantiene: es un toque más para llegar a una materia. No se dejó un interruptor para volver a la lista vieja: si en el móvil no convence, la marcha atrás es revertir el parche.

### F4. Álbum jerárquico (hecha)

- `scripts/main.gd`: `_go_album()` activa `_album_mode` y abre el nivel 0 del mismo árbol que Materias. En ese modo las tarjetas muestran lo dominado (y una barra de dominadas) en vez del nivel, y tocar un paquete llama a `_open_album_pack()` en lugar de jugar. `_open_album_pack()` hidrata solo las parejas de ese paquete, arma su mesa, vacía la del modo (comparten lugar), olvida el desplazamiento de la vista y vuela a la estación; `_close_album_pack()` vuelve a la lista de la que venía y las texturas se sueltan al terminar el vuelo. El total de la colección va en el subtítulo plano del rótulo "Álbum" del nivel 0 (no se agregó una loseta de resumen porque no haría nada al tocarla). `_go_menu()` termina el modo álbum.
- `scripts/board.gd`: `ALBUM_X` es ahora `MODE_X`; `HELP_X` pasa de -70 a -60. `build_album()` acepta `with_category`.
- `scripts/station_album.gd`: `build(data, with_category = true)`; la vista de un solo paquete va sin cabecera de categoría, porque sumaría solo ese paquete y repetiría la cifra de la cabecera del paquete.
- `scripts/ui.gd`: el botón de volver del álbum dice a qué lista regresa ("Materias" o "Temas", `set_album_back`).
- `scripts/floor_cubes.gd`: `X_MIN` pasa de -79 a -69 (con la ayuda en -60 conserva el mismo margen de 9).
- `tools/probe_escala.gd`: mide la mesa del paquete más largo y deja el modelo anterior (todo en una mesa) como comparación.
- Pruebas: `test_flow` (el bloque del Álbum se reescribió: camino, mesa de un paquete, modo vacío, dato curioso, Atrás y liberación de texturas) y `test_nav` (Álbum con el catálogo sintético y con un paquete de 60 parejas).
- Criterio cumplido: nunca hay más de 120 fichas 3D en el Álbum (con el catálogo real, la mesa más larga tiene 24); con el paquete más largo posible (60 parejas) el suelo se queda en 5 562 cubos, su mínimo; Atrás vuelve nivel a nivel; el dato curioso funciona.
- Medición (escritorio, sin GPU): el modelo anterior, todo en una mesa, tenía 368 fichas, 112 unidades de alto y 9 589 cubos; ×10 serían 3 680 fichas y 73 322 cubos. El modelo nuevo tiene 24 fichas y 9 unidades de alto en el paquete más largo, y el suelo no depende del catálogo.
- Pendiente de este paso: probarlo en el móvil. El botón de volver de la mesa nombra la lista de destino y no el nivel anterior del recorrido; si confunde, se cambia el texto en `_open_album_pack`.

### F5. Recorridos, repaso por materia y "Continuar" (hecha)

- `scripts/levels.gd`: `pick_group(packs, n)`, `due_pairs(packs, limit)` sobre un conjunto; `pick_general` filtra por `core`.
- `scripts/progress.gd`: claves nuevas `grp` y `last` con valor por omisión en `defaults()` (aditivas).
- `scripts/main.gd`: loseta "Recorrido de «X»" y "Repaso de «X»" en cada lista de materia; "Continuar" en el nivel 0.
- Pruebas: `test_review` (repaso por conjunto), `test_flow` (recorrido de materia y su progreso), `test_nav` ("Continuar" aparece y lleva al modo).
- Criterio: el progreso de materias existentes no cambia; una materia nueva tiene recorrido propio sin tocar el general.

**Resultado de F5:** `Levels.pick_group()` y `Levels.group_steps()` (recorrido de una materia, con `Progress.data["grp"]`); `Levels.is_core()` (el recorrido general solo mezcla paquetes `core`; `core` por omisión es `unlock < 99`, y el catálogo lo expone en cada paquete); repaso por materia con el mismo `Levels.due_pairs()` sobre sus temas; `Progress.data["last"]` y la loseta "Continuar" en el nivel 0. `tests/test_tours.gd` cubre todo, incluido un guardado viejo sin las claves nuevas. Las listas de temas suman hasta dos losetas (recorrido y repaso): `test_catalog` ahora exige `temas + 2 <= MAX_LIST`. Pendiente: probarlo en el móvil.

### F6. Tamaño de la app y distribución

Ver sección 6. Es la fase con más incertidumbre; se empieza **midiendo** en paralelo desde F1 y se decide con una puerta explícita.

### F7b. Herramientas y guía de contenido (hecha)

- `tools/pack_tool.py` (propuesta): crear el esqueleto de un paquete, validar, regenerar `packs/index.json` en el orden correcto y listar el estado de cada materia (cuántos temas, cuántas parejas).
- Convenciones de la sección 7.
- Criterio: agregar un tema nuevo es copiar una carpeta, correr la herramienta y ver `test_catalog` en verde.
- **Resultado:** `tools/pack_tool.py` (solo biblioteca estándar) con `list`, `check`, `new`, `new-group` e `index`, y la guía `docs/AGREGAR_TEMAS.md`. Se verificó creando con la herramienta una materia y un tema en una copia del repo, con imágenes de prueba, y `test_catalog` los aceptó. Decisión: no se implementó `order` dentro de la materia; el orden es el de `index.json`, y un tema nuevo se inserta tras el último de su materia. La herramienta repite las reglas de `test_catalog` (que sigue mandando) y lee categorías y topes de los `.gd`, así que no hay constantes duplicadas.

### F8. Suelo que sigue a la cámara (opcional; en espera: el presupuesto no se rompe)

Solo si, aun con listas acotadas, el presupuesto del suelo se rompe (por ejemplo, una materia con muchos temas y paneo largo).

- Idea: el `MultiMesh` cubre una **ventana fija** centrada en la cámara (ajustada a la cuadrícula de 2 unidades), con la altura y el color de cada cubo derivados de un hash de sus coordenadas (no de una secuencia aleatoria), de modo que el mismo cubo se ve igual al volver. Al cruzar una celda se reciclan solo la fila y columna que salen.
- Costo: reescribir `FloorCubes._generate()`/`_rebuild()`; el cálculo de distancia a las mesas (`_clear_dist`) se hace solo para las instancias que cambian. Con ello el suelo deja de depender de la longitud de cualquier lista.
- Se difiere porque F3 y F4 ya lo hacen innecesario en el diseño normal.
- **Medido el 7/12/2026 (en espera):** con el catálogo sintético de más de 200 temas (`test_nav`), el suelo se queda en **6 168 cubos** (tope 7 500) y en su profundidad mínima (`z_far` 38), con las listas de materias y temas y el álbum más largo ya armados; la vista cae sobre el suelo en los extremos de todas las listas. La condición de F8 (que el presupuesto se rompa) no se da, y reescribir `_generate()` cambiaría además qué cubo cae dónde (hoy salen de una secuencia con semilla), o sea el aspecto ya ajustado. Se retoma si `test_nav` o `test_floor` empiezan a fallar por el presupuesto.

---

## 6. Tamaño de la app y distribución (F6)

### 6.1 Lo que se sabe

- Hoy: ~0,35 MB por pareja en ETC2 (sección 2.4).
- Límites de Google Play (compresión de descarga): base 200 MB; cada paquete de recursos 1,5 GB; total 4 GB; máx. 100 paquetes de recursos.
- Play Asset Delivery (PAD) ofrece tres modos: *install-time* (con la instalación), *fast-follow* (justo después de instalar, sin bloquear la app) y *on-demand* (mientras se juega). Es parte de Google Play: **no requiere servidor propio** y encaja con las decisiones cerradas.

### 6.2 Opciones

| Opción | Idea | Ventaja | Dudas |
|---|---|---|---|
| T1. Reducir lo que se guarda | Guardar las imágenes como PNG/WebP sin pérdida (21 KB por imagen, ~8× menos que ETC2) y comprimirlas a ETC2 **al cargarlas** (`Image.compress`), o dejarlas sin comprimir mientras estén cargadas | Descarga y APK mucho menores; con carga perezosa solo hay unos pocos paquetes en memoria | Coste de CPU al hidratar (medir en el móvil); sin comprimir una imagen 512² ocupa ~1,4 MB de VRAM (un paquete de 60 parejas, 168 MB: habría que comprimir o limitar) |
| T2. Bajar la resolución | 384 px en lugar de 512 | ~44 % menos | Se ve más blando al acercar con zoom; revisar el tablero (el zoom llega a 3×) |
| T3. PAD | Dividir las categorías (o grupos de materias) en paquetes de recursos *install-time* o *fast-follow* | Resuelve el tope de 200 MB sin cambiar las texturas | **No encontré en la búsqueda soporte integrado de Godot para PAD**; habría que verificar un complemento de la comunidad o integrar la biblioteca de Play con Gradle. Es la mayor incógnita técnica |
| T4. Combinar | T1 (o T2) para reducir y T3 solo si hace falta | Menos riesgo | Más trabajo |

### 6.3 Puerta de decisión

1. **Medir sobre un AAB de verdad.** Exportar un AAB (el formato que exige Google Play) y medir el tamaño de descarga comprimido. Con `bundletool` 1.18.3 `get-size total` ya no acepta `--bundle`: primero se genera un APKS con `bundletool build-apks --bundle=<archivo>.aab --output=<archivo>.apks` (firmando con un keystore) y después se mide con `bundletool get-size total --apks=<archivo>.apks`. Repetirlo al agregar cada ~10 temas y anotarlo en este documento.
2. **Umbral de alarma (propuesta):** al llegar a **120 MB** de descarga comprimida, o a unos 40 temas, lo que ocurra primero, se abre F6. Deja margen de sobra antes del límite de 200 MB y de que Play avise a los usuarios en datos móviles.
3. **Primer experimento de F6:** T1 sobre un paquete (cargar, comprimir, medir tiempo en el móvil y VRAM). Si la hidratación cabe cómodamente en el paso de modo (≈ 1 s con precarga), T1 resuelve el tamaño sin PAD.
4. **Segundo:** verificar si Godot 4.7.2 puede producir un AAB con paquetes de recursos (complemento o Gradle). Hasta no verlo funcionar en un AAB de prueba, no se promete.

#### Línea base medida (7/12/2026)

Exportado con Godot 4.7.2 y Gradle desde un preset temporal (el de producción quedó intacto), con el catálogo actual de 19 paquetes oficiales y firmado con el **debug keystore**: todavía no hay keystore de release configurado (ver `README.md`). Medido con `bundletool` 1.18.3.

| Medida | Resultado |
|---|---|
| Archivo AAB | 61 MB |
| Descarga comprimida, APKS universal (`get-size total --apks=...`) | **66 063 973 B ≈ 63,0 MiB** |
| Descarga por ABI (`--dimensions=ABI`), arm64-v8a | 35 584 426 B ≈ 33,9 MiB |
| Descarga por ABI, armeabi-v7a | 38 983 441 B ≈ 37,2 MiB |

La cifra por ABI es la que más se acerca a lo que baja un dispositivo; la universal es el peor caso. Está muy por debajo del umbral de alarma de 120 MB y del límite de 200 MB del módulo base, así que F6 no aprieta todavía. Repetir al agregar ~10 temas. Salvedad: es un AAB de depuración; un AAB de release puede diferir un poco.

### 6.4 Otras consecuencias del volumen

- **Repositorio:** 4 000 imágenes ≈ 85 MB de PNG más 4 000 archivos `.import` pequeños. Es manejable con Git normal; considerar Git LFS solo si el repositorio pasa de ~1 GB.
- **Primera importación en el editor:** con compresión VRAM (ETC2 y S3TC) la primera apertura tras clonar importa todo; con 4 000 imágenes puede tardar varios minutos. Documentarlo en el README cuando ocurra.

---

## 7. Contenido: convenciones y topes

Convenciones propuestas para mantener el catálogo ordenado:

- **Ids de paquete** `<materia>_<tema>` en minúsculas, ≤ 32 caracteres (`mus_inst`, `mus_notas` ya siguen este patrón). Un id nunca se renombra una vez publicado (rompería el progreso); si hace falta, se agrega uno nuevo.
- **Topes** (los vigila `test_catalog`): ≤ 12 temas por materia, ≤ 15 materias por categoría, 8 a 12 parejas por tema (el importador admite 3 a 60; el rango 8–12 es el de los oficiales y da niveles útiles).
- **Imágenes** oficiales 512×512, sin transparencia, fondo claro, un solo concepto por imagen; `fact` ≤ 300 caracteres.
- **Orden:** el de `packs/index.json` (con `order` opcional dentro de la materia).
- **Una materia nueva** requiere: una entrada en `packs/groups.json` (`id`, `name`, `icon`, `category`, `color` opcional, `sub` opcional), los paquetes con `"group": "<id>"` y las licencias de los recursos (`LICENSE.txt` en la carpeta).

**Lista de verificación para agregar un tema:**

1. Crear `packs/<id>/` con `pack.json` e imágenes.
2. Agregar el id a `packs/index.json` (o, mejor, crear el esqueleto con `tools/pack_tool.py new` y regenerar el índice con `tools/pack_tool.py index`).
3. `godot --headless --path . --import` y las pruebas (`test_catalog`).
4. Revisar en el Álbum y en una partida de cada modo.
5. Anotar el tamaño de descarga si se supera un múltiplo de 10 temas (sección 6.3).

---

## 8. Migración y compatibilidad

| Elemento | Qué pasa |
|---|---|
| Ids de paquete y de pareja | No cambian |
| `progress.json` | Se agregan `grp` y `last` con valor por omisión (`Progress.load_data()` ya fusiona sobre `defaults()`); las claves viejas (`level`, `subj`, `mp`, `sr`) no se tocan |
| `unlock` | Se conserva y sigue valiendo; `core` es el nuevo interruptor del recorrido general, con `core = (unlock < 99)` como valor por omisión para los paquetes que no lo declaran |
| `group` / `groups.json` | Sin cambios de formato; se agregan campos opcionales |
| Paquetes externos (.zip) | Mismo formato; `group` y `category` ya se aceptan |
| `AGENTS.md` | Se actualiza en cada fase (flujo de pantallas, posiciones de estaciones, tabla de scripts, pruebas) |

---

## 9. Pruebas

**Se actualizan:** `run_tests` (cifras derivadas del índice), `test_flow`, `test_groups`, `test_review` (listas y estaciones), `test_floor` (suelo con el catálogo sintético).

**Nuevas:**

- `test_catalog` (F7a): validez del contenido, topes de lista y que el arranque no cargue texturas de paquetes (F1).
- `test_nav` (F3): recorrido completo y Atrás paso a paso, textos del botón, memoria de la vista, y presupuestos con el catálogo sintético de 200 temas.
- Un generador de catálogo sintético reutilizable por las pruebas (200 paquetes de 10 parejas con una imagen mínima compartida), para no depender de contenido real.

**Siguen siendo manuales (móvil):** sensación de los vuelos largos, rendimiento real, vibración y legibilidad. Después de cada fase visible (F3, F4, F5) se prueba en el móvil, como indica `AGENTS.md`.

---

## 10. Riesgos

| Riesgo | Impacto | Mitigación |
|---|---|---|
| Tamaño de la app (≈ 680 MB proyectados) | Bloquea publicar | Puerta de decisión (6.3); medir con AAB desde ahora |
| PAD sin soporte claro en Godot | Plan B más caro | Probar un AAB de prueba temprano; T1/T2 reducen la dependencia |
| Un toque más para llegar a una materia | Fricción de uso | "Continuar", recorridos propios, vuelos cortos |
| Regresiones al refactorizar `Board` (F2) | Errores visuales sutiles | Hacer F2 sin cambios visibles, con capturas antes y después y todas las pruebas |
| Tirón al hidratar texturas (F1) | Tropiezo al empezar un nivel | Precarga en el paso de modo |
| Rendimiento real distinto al medido en escritorio | Sorpresas | Medir en el móvil tras F1, F3 y F6; las cifras de la sonda son de comparación |
| Más contenido que topes (materias de 30 temas) | Lista larga otra vez | `test_catalog` falla; dividir la materia o subir un nivel |
| Cambio de posiciones de estaciones | Suelo sin cubierta en algún borde | Pruebas de cobertura de suelo ya existentes + `X_MIN`/`X_MAX` |

---

## 11. Decisiones abiertas

Cada una trae el valor por omisión con el que se trabajará hasta que el autor diga otra cosa.

1. **¿Qué entra en el recorrido general?** Por omisión, solo los paquetes que hoy tienen `unlock` < 99 (`core`); los temas nuevos no entran salvo que se marquen.
2. **¿Mantener "Para todos"/"Repaso" arriba del nivel 0?** Por omisión sí, junto a "Continuar".
3. **¿Profundidad fija de 3 niveles?** Por omisión sí; solo se revisa si una materia necesita más de 12 temas de forma sostenida.
4. **Tope de lista** (15) y tope de temas por materia (12): propuesta.
5. **Resolución de las imágenes nuevas** (512 o 384): decidir tras el experimento de F6.
6. **Buscador de temas:** no entra en este plan; se evalúa si, con la jerarquía, llegar a un tema sigue siendo lento.
7. **¿Paquetes de recursos de Play para las categorías pesadas?** Se decide con la puerta de 6.3.

---

## 12. Orden recomendado y dependencias

```
F0 ─┬─ F7a ─ F1 ─ F2 ─ F3 ─┬─ F4
    │                      └─ F5
    └─ F6 (medir desde ya; decidir en la puerta de 6.3)
                           F7b (cuando se agregue contenido en serio)      F8 (solo si hace falta)
```

- F1 no depende de F2 ni de F3; es el que más reduce el riesgo y casi no cambia la interfaz.
- F2 es requisito de F3 (evita copiar la estación una vez más).
- F4 y F5 dependen de F3.
- F6 se mide desde el principio, porque es la única fase que podría cambiar el rumbo.

---

## Apéndice A. Mediciones del 30/11/2026

Salida de `tools/probe_escala.gd` (escritorio, sin GPU; los tiempos varían con la caché del disco):

```
CARGA      paquetes=19 parejas=184  load_all=800 ms        (428 ms en una medición anterior)
MATERIAS   losetas=18 alto_mesa=42 u  suelo=5562 cubos (z_far 38)
ALBUM      fichas=368 alto_mesa=112 u recorrido=105 u  suelo=9589 cubos (z_far 66)
ALBUM x5   paquetes=95 fichas=1840 alto_mesa=507 u  suelo=37657 cubos  construir=237 ms
ALBUM x10  paquetes=190 fichas=3680 alto_mesa=1009 u  suelo=73322 cubos  construir=454 ms
```

Peso de texturas (formato ETC2 de `.godot/imported`): 368 imágenes, 64,3 MB, 175 KB por imagen, ~0,35 MB por pareja; PNG fuente 7,6 MB; 19 paquetes con 8 a 12 parejas (media 9,7).

Tras F1, la misma sonda separa el catálogo de las texturas: `CARGA paquetes=19 parejas=184 catalogo=7 ms load_all=269 ms` (escritorio, sin GPU).

## Apéndice B. Dónde toca el código

F2 (hecha) reunió en el registro los puntos de `scripts/board.gd` que antes enumeraban estaciones, para que quien lea el historial sepa qué había (los números de línea cambian; buscar por el nombre):

- Constantes de posición: `MODE_X`, `THEMES_X`, `SUBJ_X`, `MENU_X`, `ALBUM_X`, `HELP_X`, `WIN_X`.
- Variables y creación en `_ready()` (una por estación) y el relé `for st in [...]: connect("sfx", ...)`.
- `build_*()` y `_list_station()`.
- `_pose()` y `_pan_bounds()`.
- `fly_to_station()` (posición inicial de las listas), `_remember_view()`, `_apply_station_visibility()`.
- `_fit_floor_depth()` y `_refresh_floor()`.
- `_station_tap()`.

F1 (hecha) tocó `scripts/packs.gd` (catálogo, `hydrate`, `release`), `scripts/main.gd` (`_prepare`, `_play_review`, `_go_album`, `_help_pairs`, `_on_pack_file`) y la prueba `tests/test_catalog.gd`; `Levels` y `Progress` solo usan ids.

## Apéndice C. Glosario

- **Catálogo:** los metadatos de todos los paquetes (nombre, categoría, materia, ids de pareja), sin imágenes.
- **Hidratar:** cargar las texturas de unas parejas concretas.
- **Hoja:** la estación que sigue a un tema: Modo (jugar) o el Álbum de ese paquete.
- **Propósito:** para qué se navega la jerarquía: `play` o `album`.
- **Materia:** un grupo de `groups.json` o un paquete suelto. **Tema:** un paquete dentro de una materia.
- **PAD:** Play Asset Delivery, la entrega de recursos de Google Play.
