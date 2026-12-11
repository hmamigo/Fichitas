# AGENTS.md

Guía para agentes (y personas) que trabajan en **Fichitas**: un juego 3D educativo de fichas hecho con Godot. Android es la plataforma principal; también se exporta a Linux y Windows, y la web es experimental. Leé esto antes de tocar el código.

## Idioma y trato

- Comunicación y comentarios en **español**.
- Mensajes de commit en **inglés**.
- Los nombres de código (variables, funciones, nodos) pueden estar en inglés o español, pero hay que seguir el criterio que ya use el archivo que se edita.
- El autor está aprendiendo inglés: si aparece vocabulario técnico en inglés, está bien, pero explicalo brevemente cuando no sea obvio.

## Stack

- **Godot 4.7.2**, GDScript.
- Renderizador **Compatibility**. No usar funciones que ese renderizador no soporte ni efectos pesados (iluminación global, reflejos en pantalla, sombras costosas, etc.).
- Plataforma: **Android**, orientación **vertical**, es la principal: es la que se prueba en el móvil antes de cada cambio. **Linux y Windows** se exportan con los presets de `tools/desktop_presets.py` (ventana vertical de 540×960, redimensionable) y la **web** es experimental y sin validar (ver README). Las tres usan el mismo código: el aspecto móvil (`mobile`) sigue siendo solo del móvil.
- Entrada **táctil primero**: tocar, deslizar, zoom con dos dedos. **No se arrastran fichas**: en Asociación se toca una y luego su pareja.

## Concepto del juego

- Dos modos, elegibles en un paso aparte, después de elegir la materia y antes de entrar al tablero:
  - **Memoria**: fichas boca abajo, descubrir parejas.
  - **Asociación**: fichas visibles; se toca una y luego su pareja (sin arrastrar).
- Relaciones entre fichas: pregunta ↔ respuesta, imagen ↔ palabra, concepto ↔ definición, elemento ↔ símbolo.
- Niveles progresivos: cada nivel suma más parejas.
- Tablero: **siempre 2 columnas** (fichas grandes), con el mismo desplazamiento y zoom que Materias: vertical (el horizontal solo aparece al acercar), con inercia, empezando por la primera fila. El tablero comparte la distancia única de cámara (`CamView.VIEW_DIST`) con todas las estaciones: no tiene `FIT_ROWS` ni encuadre propio. Al entrar hay un **efecto de acercamiento**: el vuelo llega a `VIEW_DIST` y recién al llegar la cámara se acerca hasta `Board.GAME_VIEW_DIST` (`Board.INTRO_SECS`, 0,65 s, con la primera fila como destino); durante ese gesto la pantalla no responde. El zoom de reposo del juego es `VIEW_DIST / GAME_VIEW_DIST`, así una sola perilla manda en todo el mundo. Con la distancia de fábrica cabe una ronda entera y el recorrido vertical aparece al acercar (además del aire de `Board.PAN_PAD_Y`). Los niveles se dividen en **rondas** de como mucho `Levels.ROUND_PAIRS` (6) parejas, repartidas parejo (`Levels.round_sizes`: 14 -> 5+5+4); al terminar una ronda salen fichas nuevas y la cámara se desliza (`Board.GLIDE_SECS`, 0,45 s; un toque del jugador la corta) desde donde estaba hasta la primera fila y el zoom de reposo, el contador sigue sumando (`matched_pairs` incluye las rondas hechas), el subtítulo muestra "Ronda 1/3" (sin el modo, por falta de ancho) y `won` se emite solo al terminar la última. `main` cuenta las parejas del nivel con `cur_pairs`, no con las fichas en pantalla.
- Al completar un nivel: solo avanzar. **Sin cronómetro ni estrellas.**
- Sonido: efectos simples (giro de ficha, toque, acierto, error). **Sin música** por ahora.

## Arquitectura visual: un solo mundo con estaciones

Todo ocurre sobre el **mismo suelo de cubos de colores**. No se cambia de pantalla 2D: la **cámara viaja** entre estaciones. El suelo (`FloorCubes`) se define en unidades del mundo (`X_MIN`/`X_MAX`/`Z_FAR`/`Z_NEAR`) y debe cubrir todo lo que ve la cámara, también en los extremos de paneo de las listas largas (materias y álbum), en pantallas muy altas y en ventanas apaisadas de escritorio (solo para desarrollo); `test_flow` lo comprueba. Si una mesa crece, hay que ampliar el suelo.

- Estaciones: **menú**, **materias**, **modo**, **tablero**, **nivel completado**, **álbum de datos curiosos**, **cómo jugar** y **acerca de**.
- Las estaciones están en **fila horizontal** (acerca de −70, ayuda −60, menú −50, categorías −40, materias −30, temas −20, modo o álbum −10, tablero 0, victoria +10; todas a 10 de distancia) y la cámara se mueve en horizontal entre ellas. El modo y la mesa del álbum **comparten lugar** (−10, la "hoja" de la navegación: el modo para jugar y las parejas de un paquete para mirar) y nunca se arman a la vez: `main._go_mode` y `main._open_album_pack` vacían la otra, para que no se superpongan durante el vuelo. El tablero ancho (hasta ±5,5) no debe tocar la mesa del modo: si se mueve una estación, revisar el vuelo en pantalla ancha y la cobertura del suelo.
- El paso **modo** ("¿Cómo quieres jugar?") va entre materias y tablero: el jugador elige Memoria o Asociación recién cuando ya eligió qué practicar. El menú principal no cambia modos.
- El álbum de datos curiosos **navega el mismo árbol que Materias** (categorías → materias → temas, con `main._album_mode`; las tarjetas muestran lo dominado en vez del nivel) y su "hoja" es una estación 3D con la mesa de parejas de **un solo paquete** (las fichas iguales a las del juego, la cámara moviéndose en vertical, sin cabecera de categoría porque sumaría solo ese paquete). Así la mesa nunca pasa de las parejas de un paquete (60 como máximo) y el suelo no crece con el catálogo. La cámara debe estar algo más alejada que en otras estaciones.
- "Nivel completado" es una **estación 3D** a la derecha del tablero: mesa tipo sección de álbum (cabecera plana, rótulo con dominadas/barra, todas las parejas del nivel boca arriba o abajo, y botón de seguir), recorrible en vertical. Se llega solo moviendo la cámara.
- Materias se navega **por niveles, cada uno una estación a la derecha del anterior**: categorías (nivel 0) → materias de una categoría (nivel 1) → temas de una materia (nivel 2) → modo. Cada lista tiene un tope (`Packs.MAX_LIST`, 15 losetas, y `Packs.MAX_THEMES`, 12 temas por materia: `test_catalog` y `test_nav` fallan si se pasan), así el suelo de cubos no crece con el catálogo. Dentro de una lista hay **varias mesas** (una por cabecera), no una columna única; el usuario hace zoom y recorre la lista a mano, igual que en el tablero. Ver `docs/PLAN_ESCALABILIDAD.md`.
- La cámara **no rota libremente**: solo zoom y desplazamiento. La inclinación es **una sola** (`Board.TILT`, en radianes) para todas las estaciones: las mesas no tienen su propio `TILT`, porque el vuelo entre estaciones interpola el ángulo y dos valores distintos harían que la cámara se incline a mitad de camino (`test_flow` lo comprueba).
- El fondo de cubos va algo alejado, y el menú un poco más abajo, no pegado al logo.
- Suelo: **cubos de colores de distinta profundidad**, de **dos tamaños** (grandes de 2×2 y medianos) repartidos por bloques sin solaparse, en un solo `MultiMesh` de cajas simples de 12 triángulos (~6 700 con la profundidad mínima, más mientras el álbum sea una sola mesa larga (F4 del plan lo acota): pensado para móviles antiguos; no subirlo sin medir en un móvil modesto, `test_floor` falla por encima de 7 500). **La profundidad del suelo no es fija**: `FloorCubes.Z_FAR`/`Z_NEAR` son el mínimo y `Board._fit_floor_depth` (al construir cualquier estación) mide hasta dónde ve la cámara en los extremos de cada lista y del álbum, con el viewport real, y llama a `FloorCubes.set_depth()`; así un paquete nuevo no obliga a tocar constantes. Las pruebas leen `board.floor_cubes.z_far`/`z_near`, no las constantes. No hay cubos chicos, edificios con ventanas ni modo alternativo: se probó y se descartó. La altura de cada cubo (`FloorCubes._height_for`) es el grosor mínimo más un relieve **cercano** (`NEAR_RISE`, ya pegado a la mesa, porque en la vista casi cenital del tablero solo se ve esa franja) y uno **lejano** (`FAR_RISE`) que crece con la distancia a la mesa desde `RISE_START`; los más profundos se aclaran (`TALL_LIGHT`) para que la profundidad también se lea desde arriba. **Distancia a las mesas**: los cubos apoyan `SINK` más abajo que las mesas (`FloorCubes.GROUND_Y` es también la altura del plano lejano de `Board`) y los cercanos nunca llegan a la parte baja del marco (y = −0,325; `test_floor` lo comprueba). Las mesas proyectan su sombra sobre el suelo: el alcance de las sombras del sol sigue a la cámara (`Board.SHADOW_REACH` sumado a su distancia); con un límite fijo desaparecían al alejarse (niveles grandes, menú, materias). La niebla de profundidad empieza detrás de la mesa (distancia de la cámara + 4), así que apenas se nota en pantalla; el tono azulado de los cubos viene de `FloorCubes.FADE`.
- **Rendimiento en móvil** (solo con el tag `mobile`, el escritorio no cambia): sin MSAA, glow apagado, mapa de sombras de 2048, filtro de sombras suave muy bajo (`project.godot` y `Board`) y el 3D dibujado al 75 % de la resolución (`Board.MOBILE_SCALE_3D`, filtro bilineal; la interfaz 2D sigue nítida). Medido por software en el tablero (indicativo, no son fps de un móvil): MSAA 4× fue lo más caro por mucho (319 → 171 ms por cuadro al quitarlo), luego sombras y glow juntos, y el suelo de cubos pesó poco (~14 %). Antes de tocar el suelo por rendimiento, probar estos ajustes en el móvil.
- No agregar pantallas 2D ni paneles de UI que rompan esta lógica. Si hace falta algo de interfaz (botones de volver, avisos), debe tener la misma estética que las fichas. **La capa 2D no lleva títulos**: la barra superior solo tiene el botón de volver y todo texto que informa (menú principal, "¿Cómo quieres jugar?", título y nivel de la partida, álbum, victoria, acerca de) es un rótulo plano sobre su mesa.

## Estilo visual (no romper)

- Educativo: colores vivos, aspecto de juguete de calidad.
- Fichas cuadradas de esquinas redondeadas, como pines esmaltados, con bisel metálico fino en ambas caras.
- Filo dorado, placas color crema, marco azul del tablero.
- **Es de noche, a propósito**: fondo y cubos azul oscuro, luna fría que dibuja las sombras (`Board.MOON_ENERGY`, la única luz con sombra) y una lámpara cálida sin sombras que sigue a la mesa (`Board.WARM_ENERGY`, situada en `_update_cam`) y que en el tablero se desvía hacia la ficha o la pareja tocada antes de volver al centro (`WARM_FOLLOW`, `WARM_FOLLOW_SECS`, `WARM_HOLD_SECS`, `WARM_RETURN_SECS`): es la misma luz, sin sombras ni nodos nuevos. Los cubos del suelo guardan una luz interna: cada `FloorCubes.PULSE_PERIOD` (12 s) una onda sale de la mesa mirada y enciende las tapas de los cubos hacia afuera (`assets/shaders/floor_cubes.gdshader`; `PULSE_ENERGY` la apaga y se ajusta en el taller, grupo Luz). En móvil no hay glow, así que se lee como color: la tapa se enciende y la base queda apagada, como si la lámpara estuviera adentro. Las chispas al emparejar llevan halo y colores por encima de 1. La luz sigue siendo suave: una versión anterior se veía exagerada, así que ante la duda, bajarla. Las caras de las fichas (`TileLook.FACE_GLOW`) y las losetas/rótulos (sin iluminar) conservan su brillo propio para que nada deje de leerse. No volver al fondo celeste de día: si algo compite con una loseta, bajar la luz, no subir la loseta.
- Todo elemento nuevo (menú, botón de volver, modo, materias, nivel completado, álbum, ayuda, acerca de) debe parecer parte del mismo juego.
- Lo que se toca y lo que no se ven distinto: **lo tocable es una loseta dorada con relieve** (`Plaque` en 3D, `_enamel_tile` en 2D); **lo que solo informa va plano**, sin filo dorado ni grosor (`FlatLabel` pintado sobre la mesa; en 2D no hay equivalente porque no debe haber títulos). Un rótulo nuevo que no se toca no debe parecer un botón. **Excepción**: las fichas de las parejas en "Nivel completado" son las del álbum (`AlbumTile`) aunque no se tocan; la única acción de esa mesa es el botón de seguir. **Segunda excepción**: las fichas de ejemplo de "Cómo jugar" (`StationHelp.demos`) también son `AlbumTile` y no se tocan: se animan solas en bucle (Memoria y Asociación, con los toques marcados por anillos; el recorrido muestra el paneo y el zoom) y solo corren mientras la mesa está visible.
- **Patrón de tamaño de las losetas**: el ancho (`Cards.TILE_W`), la separación (`Cards.TILE_GAP`), los píxeles por unidad (`Cards.PX`) y las dos alturas (`Cards.ACTION_H` para menú y modo, `Cards.SUBJECT_H` para materias) viven en `cards.gd`; las estaciones las leen de ahí. Para cambiar el tamaño de un tipo de botón se toca una sola constante. La separación entre mesas apiladas (Materias y Álbum) también es una sola: `TileLook.TABLE_GAP` (el marco sobresale 0,225 por lado).
- **Tipografía**: Baloo 2 800 para el logo y los títulos cortos (`UiTheme.TITLE`); cuerpo en Nunito variable (`UiTheme.BODY`) con peso 500 (`UiTheme.body_font()`) y peso 700 para botones y énfasis (`UiTheme.body_bold_font()`), fijados con `FontVariation`. El peso por omisión del archivo Nunito es ExtraLight: cargarlo sin peso explícito deja el texto casi invisible (pasó con el antiguo `nunito-700.woff2`). No bajar los textos horneados de ~24 px.
- **Luz de los rótulos**: los rótulos van sin iluminar (`unshaded`), así que una lámpara real no cambia su texto. Para que una cabecera no parezca pegada se pone un charco cálido aditivo sobre la mesa, justo debajo del rótulo (`FlatLabel.GLOW`, perilla "Luz de los rótulos" del taller). Agregar una luz de verdad no iluminaría el texto y sí costaría sombreado en todos los materiales. Si se quiere un relieve suave, se hornea una sombra desplazada y un filete claro en las letras (`Cards.LABEL_RAISE`, perilla "Relieve de las letras"): sigue siendo un rótulo plano, sin geometría extra.
- Los iconos de menús y materias son PNG a color de `assets/emoji/` (Noto Emoji); `UiTheme.icon()` los prefiere a los SVG de línea del mismo nombre.
- El fondo de cubos se mezcla con la niebla del tablero (`FloorCubes.FADE`) y se aclara cerca de cada mesa: la mesa, las fichas y el texto mandan. Si un color de fondo compite con una loseta, bajar el fondo, no subir la loseta.

## Experiencia de uso (UX)

- **Sonido y vibración al tocar**: toda loseta de una estación emite `sfx("tap")`, que suena y vibra corto (duración y amplitud por efecto en `main.VIBE`; menos de ~20 ms casi no se siente en un móvil). `Board` repite la señal de cada estación (`_relay_sfx`) y `main` la reproduce. Al agregar una estación, heredá de `Station` y registrala con `Board._add_station()`, que ya conecta su `sfx` al relé.
- **Botones con relieve**: las losetas 2D (`_enamel_tile`) se hunden al pulsar (se achata el filo inferior, se acorta la sombra y el contenido baja) y vuelven al soltar; las losetas 3D (`Plaque`) bajan por un instante por debajo del reposo con un pequeño *squash* y vuelven. La acción de una loseta 3D recién se ejecuta `Station.TAP_DELAY` (0,10 s) después del toque, para que el hundido se vea antes de que el mundo se rehaga: sin esa pausa, el armado de la estación destino cae en el mismo cuadro y su tirón (cientos de ms) se comía la animación entera, y en el taller no se notaba porque los botones no ejecutan su acción. Un segundo toque mientras tanto se ignora. Objetivos táctiles: botón de volver 112 px lógicos e íconos de ajustes y Acerca de 104; las losetas de acción del mundo comparten `Cards.ACTION_H` (1,5 unidades) y el botón de victoria usa ese mismo patrón. Las variantes de `Button` tienen estado deshabilitado definido.
- **Brillo al tocar**: cada ficha o loseta enciende un barrido diagonal en la cara (`TileLook.sheen`) y un pulso dorado en el borde (`TileLook.rim`); al emparejar, una onda plana sale del borde de cada ficha sobre la mesa. Son pasadas aditivas de 0,34–0,55 s que se retiran solas, así en reposo no cuestan nada. La lámpara cálida respira ±3 % muy despacio y en el tablero sigue el toque sin cambiar su energía.
- **Las listas recuerdan dónde estabas**: Materias, Álbum y Cómo jugar guardan desplazamiento y zoom al cambiar de estación (`Board._view_mem`) y los restauran al volver; la primera visita empieza por arriba. El valor guardado se recorta solo con los límites de la mesa, así que nunca queda fuera.
- **Aviso de desplazamiento**: la primera vez que se abre una lista larga, `main._show_pan_hint()` muestra "Deslizá para recorrer y usá dos dedos para acercar." y lo recuerda en `Progress.data["hint"]`.
- **El tablero se limpia al llegar**: `Board._arrive()` retira las fichas recién al terminar el vuelo (si la estación destino no es la partida), así el mundo no se vacía antes de que la cámara se vaya. No hay que llamar `board.stop()` al salir de una estación.
- **Contador de parejas**: la franja del título del tablero muestra "Nivel 2 · Memoria · 1 de 3". Se actualiza una vez por pareja (`Board.set_progress` + `FlatLabel.update`), no en cada frame.
- **Álbum legible**: la mesa de un paquete lleva el rótulo "Álbum", la cabecera plana del paquete (con "Dominadas X de Y" y su barra) y sus parejas. `StationAlbum` también sabe armar una mesa por categoría con una sección por materia (`with_category`), que usan el taller y la victoria. Las dos fichas de una pareja van juntas y entre parejas hay más aire (`PAIR_GAP`). Las fichas van en filas de dos parejas (cuatro por fila), con más filas y recorrido vertical. Tocar una pareja no dominada avisa en qué materia jugarla.
- **Victoria**: la mesa se arma como una sección del álbum (`StationWin` + `StationAlbum` para la cuadrícula): cabecera plana, rótulo con "Dominadas X de Y" y barra, todas las parejas del nivel (dos fichas juntas, dos parejas por fila, boca arriba si dominadas, boca abajo si no) y, **al final de todo**, el botón de seguir. Se recorre en vertical como las listas y empieza por arriba. La cabecera se ajusta al largo del mensaje (`HEAD_H`/`HEAD_H_LONG`, y nunca menos de lo que mide el texto). El botón es una loseta como las del menú (`Cards.action`: cara pastel, icono, título y subtítulo; mismo alto y ancho, `BTN_H`/`BTN_W`) y no lleva marca de "elegida"; `main` le pasa `button_icon` (`siguiente`, `juego` o `home`) y `button_sub`.
- **Menú sin ruido**: el lema va plano con halo (nunca en una pastilla, que parecería un botón) y no hay pie de texto. La capa 2D del menú solo lleva el logo, el título y, abajo a la izquierda, tres íconos en losetas esmaltadas (sonido, vibración y acerca de), sin texto a la vista.

## Flujo de pantallas y estados

`main.gd` guarda un único estado (`enum S`) y lo recorre así:

| Estado | Estación / capa | Qué se ve | Se llega desde |
|---|---|---|---|
| `MENU` | `StationMenu` (x = -50) | Logo, lema plano e íconos de sonido, vibración y acerca de abajo a la izquierda (2D) y, en la mesa, el rótulo "Menú principal" y cuatro losetas (Materias, Recorrido general, Cómo jugar y Álbum). | Arranque, "Atrás". |
| `SUBJECTS` | `StationSubjects` ×3, un nivel por estación (`main._nav` guarda el camino): `cats` (x = -40), `subjects` (x = -30) y `themes` (x = -20) | **Nivel 0** (`cats`): mesas "Para todos" ("Continuar" si hay una sesión que seguir, Recorrido general y, si hay al menos tres parejas por repasar, Repaso), "Categorías" (Peques, Exploradores y Nerds como losetas grandes, con "N materias" y lo dominado) y "Más" (cargar paquete y próximamente). **Nivel 1** (`subjects`): las materias y paquetes sueltos de la categoría. **Nivel 2** (`themes`): "Recorrido de «Materia»" y, con tres o más pendientes, "Repaso de «Materia»" (si la materia tiene dos o más temas abiertos), y los temas de la materia. El botón de volver dice "Menú", "Categorías" o "Materias". Cada lista recuerda desplazamiento y zoom. | Jugar, "Atrás" desde modo/juego. |
| `MODE` | `StationMode` (x = -10) | Rótulo "¿Cómo quieres jugar?" (con la sesión) y las losetas Memoria y Asociación. | Tocar materia, recorrido general o repaso. |
| `GAME` | Tablero (x = 0) | Fichas sobre su mesa, con el título de la partida (materia, nivel y modo) y el avance "N de M" en una franja plana arriba; la capa 2D solo tiene "Atrás". | Tocar una loseta de modo o "Siguiente nivel". |
| `WIN` | `StationWin` (x = +10) | Mesa como una sección del álbum: cabecera plana, rótulo con "Dominadas X de Y", todas las parejas del nivel (boca arriba si dominadas, boca abajo si no) y la loseta "Siguiente nivel". Se recorre en vertical como las listas. | Al emparejar todo. |
| `ALBUM` | `StationAlbum` (x = -10, el lugar del modo) | La mesa de un paquete: rótulo "Álbum", cabecera plana del paquete y sus parejas (las dos fichas juntas, boca arriba si están dominadas) y dato curioso. Antes se recorre el mismo árbol que en Materias (estaciones `cats`, `subjects` y `themes`, tarjetas con "Dominadas X de Y" y botón de volver "Menú" / "Categorías" / "Materias"); el botón de volver de la mesa dice "Materias" o "Temas". Cada paquete empieza por arriba. | Loseta Álbum, y un paquete en la lista. |
| `HELP` | `StationHelp` (x = -60) | Dos mesas como Materias y Álbum: "¿Cómo jugar?" (título) y "Paso a paso" (cuatro pasos con una sola numeración: elegir qué practicar, elegir el modo con las demos de Memoria y Asociación, recorrer la mesa con demo de paneo/zoom y sumar niveles). Solo informa; se recorre como Materias (paneo vertical, zoom y recuerda dónde quedó). | Loseta Cómo jugar. |
| `ABOUT` | `StationAbout` (x = -70) | Una mesa con rótulos planos: "Acerca de", qué es Fichitas, copyright, licencia GPL-3.0, "sin garantía" y dónde leer la licencia completa. Solo informa; no se toca nada. | Ícono Acerca de, abajo a la izquierda del menú. |

- Elegir una materia, el recorrido general o el repaso **no** reparte fichas: `_prepare()` deja la sesión lista y `_go_mode()` viaja a `MODE`. La partida arranca recién en `_on_mode_chosen()`.
- "Siguiente nivel" (`_on_next()`) prepara el nivel siguiente y entra directo al tablero, sin volver a preguntar el modo.
- "Atrás" (`_on_back()`) desde `MODE` vuelve a `SUBJECTS` (al mismo nivel y lista en que estaba, `_nav`) o `MENU` según `_mode_from`; desde `SUBJECTS` sube un nivel (`_close_level()`) y desde el nivel 0 vuelve al menú; desde `GAME`/`WIN` vuelve a materias o al menú según el origen; desde `ALBUM` cierra primero el dato curioso; desde `HELP` o `ABOUT` vuelve al menú.
- Los modos nunca se eligen desde el menú principal.

## Paquetes de contenido

- Los paquetes de fichas son **JSON**. Hay paquetes incluidos en el juego y también se pueden cargar paquetes externos ("Cargar paquete", con el selector de archivos de Android).
- **El arranque no carga imágenes de paquetes**: `Packs.load_catalog()` lee solo JSON y rutas; `Packs.hydrate()` carga las texturas de las parejas que se van a mostrar (nivel, victoria, álbum, ayuda) y `Packs.release()` las suelta. `Packs.load_all()` queda como envoltorio para pruebas, taller y herramientas.
- Las imágenes (símbolos, fórmulas, gráficas) las crea el autor y se usan como imagen, sin renderizar fórmulas dentro del juego.
- Pendiente: pulir los paquetes externos y la carga de imágenes del usuario.
- Cualquier cambio en el formato de los paquetes debe mantener compatibilidad con los existentes, o actualizarlos todos.
- **Para agregar un tema o una materia** se usa `python3 tools/pack_tool.py` (`new`, `new-group`, `check`, `list`, `index`) y se sigue `docs/AGREGAR_TEMAS.md`. La herramienta lee las categorías y los topes de `scripts/packs.gd` y `scripts/pack_import.gd` y repite las reglas de `tests/test_catalog.gd`; si discrepan, manda el test. Un `pack.json` nuevo se sube con sus imágenes y sus `.import`.

### Formato

`packs/index.json` es el índice de los paquetes oficiales y su orden:

```json
{"packs": ["mat", "qui", "fis", "ing", "bio", "geo", "ast", "inf", "ani", "contar", "colores", "formas", "mama", "mus_inst", "mus_notas", "alg", "geom", "trig", "calc"]}
```

Cada materia vive en `packs/<id>/pack.json`:

```json
{
  "format": 1,
  "id": "qui",
  "name": "Química",
  "unlock": 2,
  "category": "nerds",
  "pairs": [
    {"id": "01", "a": "01a.png", "b": "01b.png", "fact": "Au viene del latín «aurum»."}
  ]
}
```

- `format`: si está, debe ser `1`.
- `id`: minúsculas, números, `-` y `_`, hasta 32 caracteres; no puede repetir un id oficial.
- `unlock`: número de 1 a 99; indica desde qué nivel del recorrido general entra la materia. Un paquete externo sin `unlock` queda en 99 y solo se juega desde su propia materia.
- `core` (opcional, bool): si el paquete entra al **recorrido general**. Sin él vale `unlock < 99`, así que los paquetes de Peques y los externos sin `unlock` quedan fuera y un tema nuevo oficial entra solo si se marca (`Levels.is_core`).
- **Recorridos y "Continuar"** (F5): una materia con dos o más temas abiertos tiene su propio **recorrido** (`Levels.pick_group`, niveles de `Levels.group_steps`: la misma progresión de `PAIRS` sobre todas las parejas de sus temas) con progreso propio en `Progress.data["grp"][<id de materia>]`, y un **repaso de la materia** (`Levels.due_pairs` sobre sus temas; el repaso global se conserva). Las sesiones se identifican como `":tour:<id>"` (`main.TOUR`) y la loseta de repaso como `":review:<id>"`; `main.cur_group` dice a qué materia pertenece la sesión. `Progress.data["last"] = {"sid"}` se guarda en `main._start()` (no en repasos) y "Continuar" (`":continue"`, primera loseta del nivel 0) retoma esa sesión en su nivel actual; no aparece si el paquete o la materia ya no existe o está completada. Las claves `grp` y `last` son aditivas: un guardado viejo se carga con los valores por omisión.
- `category`: `peques`, `exploradores` o `nerds` (opcional; sin ella, o con otra, cae en `exploradores`). Agrupa las materias en la pantalla de materias (una cabecera por categoría) y en el álbum. Las categorías, su orden, nombre, icono y colores (`color` del rótulo, `ink` del texto y `frame` del marco de su mesa) están en `Packs.CATEGORIES`: para renombrar una basta cambiar su `name`. Peques = sin leer, solo imágenes (Animales, Contar, Colores, Formas, Mamá y cría); Exploradores = lo básico (Matemáticas, Inglés, Geografía, Astronomía); Nerds = a fondo (Química, Física, Biología, Informática). Las materias de Peques llevan `unlock` 99, así que no entran en el recorrido general (sí en el Repaso).
- `group` (opcional): id de una **materia con temas** definida en `packs/groups.json`; el paquete pasa a ser un tema de esa materia y toma su categoría. Sin él, o con un id desconocido, se ve suelto como siempre. Los paquetes propios (.zip) también pueden declararlo.
- `packs/groups.json`: `{"groups": [{"id", "name", "icon", "category", "color"}]}` (`icon`: nombre de `assets/emoji/` o `assets/icons/`; si no existe cae a `book`; `color` opcional, en hex). **Materias con temas**: en la lista de materias de su categoría (nivel 1) aparece una sola tarjeta ("N temas", con lo dominado de todos sus temas); al tocarla, la cámara se desliza **a la derecha, a la mesa de temas** (`Board.theme_station`, estación `"themes"`, nivel 2), que muestra sus paquetes (cada uno es un paquete normal, con sus niveles y progreso) y el botón de volver dice "Materias". Atrás regresa a la izquierda: cada lista conserva su desplazamiento como cualquier lista (`_view_mem`, por estación), y al abrir otra categoría o materia `Board.forget_view("subjects")`/`forget_view("themes")` hace que su lista empiece por arriba; salir al menú vuelve la navegación al nivel 0 (`main._nav`). Del tema se sigue a modo y tablero, siempre hacia la derecha, y Atrás desde el modo vuelve a la mesa de temas. Un paquete sin materia es una materia de un solo tema: va suelto en la lista de su categoría y se toca directo al modo. Recorrido general, Repaso y Álbum no cambian (ven los paquetes sueltos). Una materia está disponible si alguno de sus temas lo está. Hay dos materias con temas, ambas en Exploradores. **Matemáticas** (`matematicas`): Aritmética (`mat`, el paquete de siempre: conserva su `id` y su progreso), Álgebra (`alg`), Geometría (`geom`), Trigonometría (`trig`) y Cálculo (`calc`), con 8 a 10 parejas cada uno; las imágenes con fórmulas se hicieron con matplotlib (fuente Baloo 2 y símbolos STIX). **Música**: Instrumentos (`mus_inst`: emoji ↔ nombre, 10 parejas) y Notas y figuras (`mus_notas`: notas en el pentagrama de clave de sol y figuras ↔ nombre, 12 parejas; imágenes hechas con las fuentes Noto Music y Baloo 2).
- `pairs`: entre 3 y 60 parejas. `a` y `b` son rutas relativas a imágenes PNG, JPG o WebP dentro del paquete. `id` de pareja es opcional (por omisión, el índice) y único dentro del paquete; `fact` es el dato curioso, opcional, hasta 300 caracteres.
- Imágenes: lado entre 32 y 4096 px. Al importar un paquete externo se decodifican y se guardan recodificadas como PNG de hasta 1024 px.
- Un `.zip` externo lleva `pack.json` en la raíz o dentro de una única carpeta de primer nivel. Límites: 50 MB y 600 archivos. Si el id ya existe, el paquete se reemplaza entero.

## Decisiones cerradas (no reintroducir sin que el autor lo pida)

- **No** hay materias premium, códigos de desbloqueo, Play Billing ni publicidad. Las propinas voluntarias externas están previstas para después del lanzamiento, fuera del flujo del jugador chico, sin contraprestación (no dan contenido, acceso ni beneficios) y no se implementan ahora. La app no tiene enlace de propinas hoy; si algún día se agrega, va en una sección "Para adultos" con *parental gate* y no cambia la jugabilidad.
- **No** hay servidor.
- **No** hay cronómetro, estrellas ni música.
- **Reabierta el 11 de diciembre de 2026:** ya hay exportación a Linux y Windows (y web experimental). Android sigue siendo la plataforma que manda; las demás se prueban a mano de vez en cuando y no deben condicionar el diseño táctil. En escritorio y web, **Esc equivale a Atrás** (no hace nada en el menú).
- El modo de juego **no** vuelve al menú principal: se elige en su propia estación antes de jugar.
- En Android, el juego se mantiene dentro del ecosistema de Google Play. Dónde se distribuyen las versiones de escritorio y web no está decidido.

## Cómo trabajar

- Cambios pequeños y verificables. Después de cada cambio visual, el autor prueba en su móvil Android, así que explicá qué debería verse distinto.
- Para calibrar a ojo un número espacial, usá el **taller de ajuste** (más abajo) en vez de editar, exportar y mirar el móvil.
- Cuidar el rendimiento en móviles modestos: pocas luces, pocas sombras, materiales simples, instanciar con `MultiMesh` cuando haya muchos cubos iguales.
- Mantener el código simple y legible. No agregar dependencias ni plugins sin motivo.
- No tocar la carpeta `.godot/` ni archivos generados.
- Antes de reorganizar escenas o scripts, explicar el plan.
- Para depurar en Android se usa ADB inalámbrico.
- **Exportación Android**: el preset excluye del paquete `tests/`, `docs/`, `tools/`, `.agents/`, `addons/godot_ai/`, los archivos de agentes (`AGENTS.md`, `README.md`, `skills-lock.json`) y el taller de ajuste (`scripts/dev_taller.gd`, `scripts/dev_knobs.gd`, `scenes/dev_taller.tscn`). El filtro completo está en el README. `export_presets.cfg` no se versiona: si se regenera el preset, hay que volver a pegar el filtro. Comprobalo exportando un `.zip` con `--export-pack` y listando su contenido.
- **Crecimiento del catálogo**: el plan para llegar a unos 200 temas (listas acotadas, carga perezosa de texturas, tamaño de la app) está en `docs/PLAN_ESCALABILIDAD.md`. Antes de agregar una estación, una lista larga o algo que cargue paquetes, leerlo y respetar sus presupuestos (≤ 15 losetas por lista, ≤ 7 500 cubos de suelo, ninguna textura de paquete cargada al arrancar). `tests/test_catalog.gd` comprueba el contenido, los topes de lista (`Packs.MAX_LIST` y `Packs.MAX_THEMES`) y que el arranque no cargue texturas de paquetes. Para retomar el trabajo en una conversación nueva: `docs/ENTREGA_2026-12-08.md`.
- **Efectos visuales**: el registro de la iluminación, el suelo, las fuentes y los rótulos de esta entrega está en `docs/EFECTOS_VISUALES.md`, con las perillas del taller y cómo apagar cada efecto.

## Estructura del proyecto

```
Fichitas/
├── scenes/            main.tscn (el juego) y dev_taller.tscn (taller de ajuste, solo desarrollo); el resto se arma por código
├── scripts/           mundo 3D, interfaz, contenido, progreso y utilidades
├── tests/             pruebas sin ventana y capturas
├── packs/             paquetes oficiales: index.json + una carpeta por materia
├── assets/            iconos (SVG de línea en icons/, PNG a color en emoji/), icono del juego (icon/), shaders (fondo y efectos) y licencias de terceros
├── fonts/             Nunito variable y Baloo 2 (OFL), empaquetadas en el juego
├── addons/godot_ai/   plugin de editor y ayudante de depuración (MCP); no es jugabilidad
├── tools/             utilidades del autor (make_icon.py y render_icon.gd regeneran el icono del juego; probe_escala.gd mide cómo crecen las listas y el suelo; desktop_presets.py agrega los presets de Linux, Windows y web a `export_presets.cfg`; pack_tool.py crea, valida y lista paquetes, ver docs/AGREGAR_TEMAS.md)
├── project.godot      Compatibility, 960×1707 vertical, escena principal
├── export_presets.cfg preset Android (no se versiona: puede llevar contraseñas)
├── icon.svg           icono del juego (dos fichas con estrella sobre el mosaico de cubos)
├── LICENSE            texto de la GNU GPL 3.0 (el juego es GPL-3.0-or-later; ver README.md)
├── AGENTS.md
└── README.md
```

### Scripts

| Archivo | Rol |
|---|---|
| `main.gd` | Orquesta estados, niveles, guardado y vuelos de cámara; conecta las señales. |
| `board.gd` | El mundo 3D, como fachada: guarda las estaciones y el suelo, emite las señales (`won`, `pair_done`, `sfx`) y crea `BoardGame` (fichas, modos, rondas y contador), `CamRig` (la cámara), `BoardInput` (toques y gestos), `WorldLook` (entorno, luces, suelo) y `TileFx` (efectos de ficha) y guarda atajos a sus nodos (`sun`, `env`, `warm`, `floor_cubes`) y al estado de la cámara (`cam_x`, `cam_z`, `zoom`, `_t`, `_settled`, `_pan_v`, `_fly`, que viven en `rig`) y al del juego (`tiles`, `mode`, `active`, `fit`, `cols`, `rows`, `sel`, `lock`, `gen`, `game_title`, `progress_*`, `_rounds`, `_round`, que viven en `game`); `fly_to_station`, `center_menu`, `forget_view`, `_pose` y demás son delegados de `CamRig`, y `start`, `stop`, `set_title`, `set_progress`, `matched_pairs`, `_tap`, `_tile_at`, `_next_round`, `_resolve_ok`, `_unsel`, `_title_now` y `_title_extra` lo son de `BoardGame`. Los valores ajustables de luz (`MOON_ENERGY`, `WARM_ENERGY`...) siguen acá porque `dev_knobs` los busca por nombre. Plan de partición en `docs/REFACTOR_BOARD.md`. Emite `won`, `pair_done` y `sfx` (repite el de las estaciones). Guarda las estaciones en un registro (`stations`, por nombre: pose, paneo, visibilidad, suelo y toque recorren el registro y no hay una rama por estación), el encuadre (pose, paneo, huecos del suelo), el avance de la partida y dónde quedó cada lista. |
| `station.gd` | Base de todas las mesas del mundo (`Station`): el contrato común (encuadre, paneo, desplazamiento inicial, huecos del suelo, toque y si recuerda la vista) con valores neutros. La distancia de cámara es una sola para todas (`CamView.VIEW_DIST`). Cada estación sobrescribe solo lo que cambia. |
| `station_menu.gd` | Mesa del menú: rótulo "Menú principal" y las losetas Materias, Recorrido general, Cómo jugar y Álbum. |
| `station_subjects.gd` | Mesas de una lista de la navegación de materias (una por cabecera). Hay tres instancias: categorías, materias y temas. |
| `catalog.gd` | El árbol del catálogo (`Catalog`): categoría → materia (grupo o paquete suelto) → tema, y las estadísticas que suman las tarjetas de una materia o una categoría. Solo funciones, sin estado. |
| `flat_label.gd` | Rótulo plano 3D (no se toca) pintado sobre la mesa; su contenido lo dibuja `Cards.label`. `FlatLabel.make()` lo crea ya horneado y `update()` cambia el contenido sin parpadeo (doble búfer). |
| `station_mode.gd` | Paso "¿Cómo quieres jugar?": rótulo con la sesión y las losetas Memoria y Asociación. |
| `station_win.gd` | Mesa de nivel completado: cabecera plana, rótulo de sesión, todas las parejas del nivel como en el álbum y la loseta de seguir; desplazamiento vertical. |
| `station_album.gd` | Mesas del álbum: rótulo, una mesa por categoría (cabecera plana y marco de su color), secciones por materia y parejas en fichas. |
| `station_help.gd` | Mesas de la ayuda: dos secciones (título e instrucciones) con cabecera plana y marco de color, cuatro pasos numerados y tres demos con pie (Memoria, Asociación y recorrido); no se toca nada. |
| `station_about.gd` | Mesa "Acerca de": una cabecera plana y cinco rótulos (qué es Fichitas, copyright, licencia GPL-3.0, garantía y enlace a la licencia); no se toca nada. |
| `album_tile.gd` | Ficha del álbum (boca arriba si la pareja está dominada). |
| `plaque.gd` | Loseta genérica del mundo: cara horneada, pulsación y animación de entrada. |
| `tile_look.gd` | Piezas visuales compartidas: metal dorado, dorso con emblema, mesas con marco y los efectos de toque (`sheen` y `rim`) de fichas y losetas. |
| `tile_mesh.gd` | Mallas procedurales: losa redondeada con bisel y caras planas. |
| `pick3d.gd` | Toques sobre piezas planas: rayo desde la cámara contra el plano de la mesa. |
| `face_tex.gd` | Hornea controles 2D a textura para usarlos como cara de una loseta. |
| `cards.gd` | Caras 2D que se hornean a textura: losetas (`subject`, `action`), rótulos planos (`label`, `win_header`) y la cara "+N" de la victoria (`more_face`). |
| `ui.gd` | Capas 2D: botones de volver y dato curioso, sin títulos. Solo dibuja y emite señales. |
| `ui_theme.gd` | Tema de interfaz: relieve, fuentes, iconos (a color de `assets/emoji/` o SVG de línea) y logo. |
| `audio.gd` | Efectos de sonido sintetizados en memoria. |
| `progress.gd` | Guardado JSON en `user://`: nivel, dominio, calendario de repaso, nivel de cada recorrido de materia (`grp`), última sesión (`last`) y ajustes (incluido `hint`, el aviso de desplazamiento ya visto). |
| `levels.gd` | Tamaños de nivel, selección de parejas (general solo con paquetes `core`, por materia con `pick_group`) y repaso espaciado. |
| `packs.gd` | Catálogo liviano (solo JSON y rutas, sin texturas), carga bajo demanda (`hydrate`/`release`), paquetes oficiales y externos, y categorías (`CATEGORIES`). |
| `pack_import.gd` | Importa `.zip` externos con validación estricta. |
| `cam_view.gd` | Geometría de la vista: qué entra en pantalla y a qué distancia; guarda `VIEW_DIST`, la distancia única de la cámara a todas las estaciones. |
| `floor_cubes.gd` | Suelo de cubos de colores, dos tamaños y distinta profundidad, en un solo `MultiMesh` de cajas simples. |
| `cam_rig.gd` | La cámara: pose (a dónde mira, distancia, inclinación), vuelos entre estaciones, paneo con inercia, zoom, límites de cada mesa y memoria de la vista de las listas. Consulta a `Board` (su `host`) la estación y el registro de estaciones, y a `board.game` las fichas y el encuadre del tablero. |
| `board_input.gd` | Entrada táctil y de ratón: distingue toque, arrastre con inercia, pellizco y rueda, y se lo pide a quien corresponde (paneo y zoom al `CamRig`, toque de ficha a `Board`, toque de loseta a la estación actual). Respeta `blockers` (controles 2D como Atrás) y no atiende con la cámara en vuelo. Consulta a `Board` (su `host`) la estación y la cámara, y a `board.game` la partida activa, la ficha bajo el dedo y el toque de ficha. |
| `board_game.gd` | Las reglas del tablero: construye las fichas y la mesa, resuelve cada toque en Memoria y Asociación, reparte el nivel en rondas, lleva el contador de parejas y la franja del título. Avisa por las señales de `Board`. Consulta a `Board` (su `host`) la estación, la cámara (`host.rig`), la lámpara y los efectos; `CamRig` y `BoardInput` le preguntan a `board.game` directamente. |
| `world_look.gd` | El aspecto del mundo sin reglas de juego: entorno nocturno (cielo, niebla, reflejos), la luna con sombras, la lámpara cálida, el suelo cercano y lejano y el `FloorCubes`. Lo crea `Board`. |
| `tile_fx.gd` | Efectos de ficha: destello y onda al emparejar, chispas, brillo de la ficha elegida y sacudida del error. Lo crea `Board` (`Board.fx`). |
| `dev_taller.gd` | Taller de ajuste (solo desarrollo): contenido de mentira, botones de estación y panel de perillas. No se exporta. |
| `dev_knobs.gd` | Tabla de perillas del taller: rango, lectura, escritura y qué refrescar de cada número ajustable. |

## Taller de ajuste (solo desarrollo)

Los números espaciales (encuadre de cámara, tamaño de mesas y losetas, suelo de cubos) se
calibran **mirando**, no editando, exportando y mirando el móvil. Para eso está
`scenes/dev_taller.tscn`:

```bash
godot --path . scenes/dev_taller.tscn                     # empieza en el menú
godot --path . scenes/dev_taller.tscn -- --station=album  # empieza en otra estación
```

- Levanta el `Board` real con los paquetes oficiales como contenido de mentira y botones
  para saltar entre estaciones (menú, categorías, materias, temas, modo, tablero, álbum,
  ayuda, victoria).
- **Repetir vuelo** repite el último tramo con la duración real (`FLY_SECS`), para mirar
  `ARC_*`, `TILT_SWING` e `INTRO_SECS`; los botones de estación saltan sin vuelo. El selector
  **Parejas** (6, 14 o 24) cambia la partida de mentira: con 6 hay una sola ronda y con 14 o
  24 se puede usar **Pasar de ronda** para ver el deslizamiento (`GLIDE_SECS`) y el contador
  acumulado.
- **Buscar** filtra las perillas por nombre o clave; las cabeceras de grupo se pliegan con un
  clic y las de otras estaciones se ven atenuadas (las globales, como `Board`, `CamView` o
  `FloorCubes`, nunca). Cambiar una perilla de otra estación no reconstruye la visible, y
  `GAME_VIEW_DIST` solo re-encuadra el tablero (con su acercamiento) sin reiniciar la partida.
- **HUD de rendimiento** (arriba a la izquierda): fps, ms por cuadro, máximo reciente y
  llamadas de dibujo. **Medir 5 s** deja la media, el p95 y el máximo en el HUD y en la
  consola. **Perfil móvil** aplica el recorte del celular (3D al 75 %, sin MSAA y sin glow)
  para comparar; el taller arranca con el perfil de escritorio del juego (MSAA 4×).
- El panel de perillas vive en `scripts/dev_knobs.gd`. Cada perilla declara su rango y sus
  funciones de lectura/escritura. El grupo decide qué refrescar: `cam` (la cámara relee el
  valor en cada cuadro), `layout` (vuelve a construir la estación y rehornea las caras),
  `floor` (regenera los cubos) y `luz` (vuelve a aplicar luna, lámpara y ambiente con
  `Board.apply_lighting()`).
- **Imprimir cambios** deja en la consola y en el portapapeles solo las perillas que se
  apartaron de fábrica, agrupadas por archivo (`static var TILT := 0.35   # antes 0.3` bajo
  `# board.gd`). El valor también se puede escribir a mano en su campo y el botón «↺» vuelve
  una sola perilla a fábrica; las que están fuera de fábrica se pintan en ámbar y el aviso de
  arriba dice cuántas son. El ajuste se guarda en `user://tuning.json` y se vuelve a aplicar
  al abrir el taller; "Volver a fábrica" (y "Restablecer", con confirmación) lo borra.
- El juego usa siempre los valores de fábrica: el taller solo los cambia en su propio
  proceso. Para fijar un ajuste hay que pegarlo en el código.
- El panel y la escena solo existen en compilaciones de desarrollo (`OS.is_debug_build()`)
  y `main.tscn` no los referencia, así que no llegan al APK.
- **Regla**: los números calibrables son `static var`, no `const` (si no, no se pueden
  cambiar en caliente). Para agregar una perilla alcanza con sumar un diccionario en
  `DevKnobs.all()`; no hay que tocar el panel.

## Pruebas

No se usa GUT: cada archivo de `tests/` es un `SceneTree` que corre sin ventana y termina con código 0 si todo pasa (imprime `Resultado: TODO OK`). Ejecutar todas después de cada cambio:

```bash
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/test_game.gd
godot --headless --path . --script res://tests/test_rounds.gd
godot --headless --path . --script res://tests/test_groups.gd
godot --headless --path . --script res://tests/test_nav.gd
godot --headless --path . --script res://tests/test_tours.gd
godot --headless --path . --script res://tests/test_cam_rig.gd
godot --headless --path . --script res://tests/test_board_input.gd
godot --headless --path . --script res://tests/test_board_game.gd
godot --headless --path . --script res://tests/test_desktop.gd
godot --headless --path . --script res://tests/test_flow.gd
godot --headless --path . --script res://tests/test_review.gd
godot --headless --path . --script res://tests/test_packs.gd
godot --headless --path . --script res://tests/test_catalog.gd
godot --headless --path . --script res://tests/test_floor.gd
godot --headless --path . --script res://tests/test_ui_menu.gd
godot --headless --path . --script res://tests/test_tuning.gd
godot --headless --path . --script res://tests/compile_shaders.gd
```

| Prueba | Qué cubre |
|---|---|
| `run_tests` | Malla de ficha y carga de los paquetes oficiales (las cifras salen de `packs/index.json`). |
| `test_game` | Reglas del tablero: parejas (por toque), victoria, chispas, brillo y borde al tocar (se encienden y se retiran solos) y nivel de 24 parejas (4 rondas de 6). |
| `test_groups` | Materias con temas: datos (`apply_groups`, `top_level`), apertura de una categoría y de una materia, vuelo a la mesa de temas (a la derecha de las materias) y de regreso, botón de volver en cada nivel, Atrás paso a paso y recuperación del desplazamiento. |
| `test_nav` | Navegación por niveles: camino completo categorías → materias → temas → modo y de vuelta, caminos inválidos, y con un catálogo sintético de más de 200 temas: tope de losetas por lista, todos los temas alcanzables, suelo dentro de presupuesto y vista sobre el suelo en los extremos de cada lista. |
| `test_tours` | F5: recorrido general solo con paquetes `core`, recorrido de una materia (niveles, mezcla de temas, progreso propio y fin), repaso por conjunto de paquetes, claves nuevas del guardado (con un guardado viejo), loseta "Continuar" y repaso de una materia. |
| `test_cam_rig` | `CamRig`: los atajos de `Board` (`cam_x`, `cam_z`, `zoom`, `_t`...) y el rig no se desincronizan (ni al animarlos con un tween), pose y mezcla, vuelo de 0 s y con tween, la cámara mira al punto de mira y la memoria de las listas. |
| `test_board_input` | Gestos con eventos reales: toque sobre una ficha, arrastre (umbral de 12 px, inercia, no toca), pellizco, rueda, toque en una estación, y cuándo se ignora la entrada (cámara en vuelo, control 2D encima, sin partida). Se verificó rompiendo a propósito el código (mutación). |
| `test_board_game` | `BoardGame`: los atajos de `Board` y el juego no se desincronizan, `start`/`stop`, rondas, contador y título (el modo se quita al haber varias rondas), `tile_at`, y que `CamRig` y `BoardInput` lleguen al juego por `board.game`. Las reglas de los modos las cubren `test_game`, `test_rounds` y `test_flow`; se verificó rompiendo a propósito resolución de parejas, suma entre rondas, `won` y el tope del contador. |
| `test_desktop` | Escritorio y web: se importan texturas S3TC y ETC2 (los `.import` traen los dos formatos) y Esc funciona como Atrás (no en el menú, ni repetida, ni al soltar; cierra primero el dato curioso del álbum). |
| `test_rounds` | Reparto en rondas (`Levels.round_sizes`), 2 columnas, límites de desplazamiento vertical, paso entre rondas con el contador acumulado y `won` una sola vez. |
| `test_flow` | Flujo completo: menú → materias → modo → tablero → victoria → álbum, encuadre de cámara, cobertura del suelo en los extremos de las listas, contador de parejas, memoria de la posición de las listas y guardado. |
| `test_review` | Repaso espaciado, calendario, sesión de repaso y sonidos. |
| `test_packs` | Importación de paquetes externos: validación, imágenes, reemplazo, borrado, catálogo y carga bajo demanda (`hydrate`/`release`). |
| `test_catalog` | Contenido oficial: `index.json`, cada `pack.json` (formato, id, 3 a 60 parejas con ids únicos, imágenes 512×512, dato ≤ 300 caracteres, categoría y materia válidas) y `groups.json`; que ninguna lista supere `Packs.MAX_LIST` (15) ni una materia `Packs.MAX_THEMES` (12) temas; y que el arranque no cargue texturas de paquetes. |
| `test_floor` | Suelo de cubos: presupuesto de instancias, solo cubos medianos y grandes, relieve ya pegado a la mesa sin tocarla, cubos más profundos lejos, distancia vertical y plano lejano. En headless Godot no guarda las transformaciones del `MultiMesh`, así que la prueba lee los datos propios del suelo (`_cells`, `_heights`); el aspecto se revisa con capturas. |
| `test_ui_menu` | Íconos de sonido, vibración y acerca de: nombre accesible, icono y color que cambian con el estado, y objetivos táctiles cómodos. |
| `test_tuning` | Perillas del taller: claves únicas, cada clave existe como `static var` en su script (así se puede buscar) y escribir un valor lo devuelve igual, sin recortes. |
| `compile_shaders` | Compila todos los `.gdshader` de `assets/shaders/` con el compilador de headless; un `SHADER ERROR` en la salida delata sintaxis, built-ins o uniforms mal declarados. |

- Al agregar un script con `class_name`, ejecutar una vez `godot --headless --path . --import` para actualizar la caché de clases (`.godot/global_script_class_cache.cfg`); si no, Godot falla con "Could not resolve external class member".
- `tests/_shot.gd` guarda capturas en `/tmp/opencode/m_*.png` y necesita pantalla (`DISPLAY`), así que no corre en headless. No es una prueba.
- En Android: exportar con el preset **Android**, instalar con `adb install -r <apk>` y mirar los errores con `adb logcat -s godot`. La depuración usa ADB inalámbrico.
