# Fichitas

Juego 3D de fichas para aprender jugando. Las fichas parecen pines esmaltados sobre un suelo de cubos de colores, y la cámara viaja de una zona a otra del mismo mundo: menú, materias, modo, tablero, nivel completado y álbum.

Hecho con **Godot 4.7.2** (renderizador *Compatibility*) para **Android**, en vertical (también se exporta a Linux y Windows, y a la web de forma experimental; ver más abajo).

## Cómo se juega

Hay dos modos, que se eligen en un paso aparte justo antes de jugar (después de elegir la materia o el recorrido general):

- **Memoria**: las fichas están boca abajo y hay que descubrir las parejas.
- **Asociación**: las fichas están visibles y hay que unir cada una con su pareja tocando una y luego la otra.

Las parejas pueden ser de varios tipos: pregunta ↔ respuesta, imagen ↔ palabra, concepto ↔ definición, elemento ↔ símbolo.

Los niveles son progresivos: cada uno suma más parejas. Al completar un nivel no hay cronómetro ni estrellas; solo se avanza al siguiente. El tablero tiene siempre 2 columnas y se recorre como las listas: deslizando en vertical y con zoom de dos dedos. Los niveles con muchas parejas se dividen en rondas de hasta 6 parejas; el contador sigue sumando entre rondas y la victoria llega al terminar la última.

### Cómo empieza una partida

1. En el menú, tocar **Jugar** (o **Recorrido general**).
2. Elegir una materia (o el recorrido general).
3. Elegir **Memoria** o **Asociación** en el paso "¿Cómo quieres jugar?".
4. Jugar el nivel. Al completarlo, **Siguiente nivel** conserva el modo elegido.

El álbum de datos curiosos se abre como una loseta más del menú y se recorre igual que Materias (categorías → materias → temas); al llegar a un tema se ve la mesa de sus parejas.

### Detalles de uso

- La franja del tablero lleva el avance de la partida: por ejemplo, "Nivel 2 · Memoria · 1 de 3".
- Materias y Álbum recuerdan dónde estabas: al volver seguís con el mismo desplazamiento y zoom.
- La primera vez que abrís una lista larga, un aviso explica cómo recorrerla y acercarla.
- En el álbum, las dos fichas de una pareja van juntas y van dos parejas por fila (fichas más grandes y más filas); si tocás una que todavía no dominás, te dice en qué materia jugarla. Cada paquete tiene su propia mesa, así que el álbum no se alarga al crecer el catálogo.
- Al ganar, la victoria muestra todas las parejas del nivel como en el álbum (dos parejas por fila, boca arriba si están dominadas, boca abajo si no), con "Dominadas X de Y"; la mesa se recorre en vertical.

## Un solo mundo, varias estaciones

No hay pantallas 2D que se cambian. Todo ocurre sobre el mismo suelo de cubos de colores, y la cámara se mueve en horizontal entre estaciones:

| Estación | Qué es |
|---|---|
| **Menú** | Vista lejana, con el logo, el lema y una mesa "Menú principal" con cuatro opciones: materias, recorrido general, cómo jugar y álbum. Abajo a la izquierda hay tres íconos en losetas, sin texto: sonido, vibración y acerca de. |
| **Materias** | Se navega por niveles, y cada nivel es una mesa a la derecha de la anterior: **categorías** (Peques, Exploradores y Nerds como losetas grandes, además de los recorridos y "Más"), **materias** de la categoría y **temas** de la materia. Se hace zoom y se recorre a mano, igual que en el tablero; cada lista recuerda dónde quedaste. |
| **Modo** | Paso "¿Cómo quieres jugar?": dos losetas grandes, Memoria y Asociación. La partida empieza al tocar una. |
| **Tablero** | La partida, con su título (materia, nivel y modo) y el avance ("1 de 3") sobre la mesa. La cámara baja hasta la posición de juego. |
| **Nivel completado** | Mesa a la derecha del tablero, estilo álbum: cabecera, "Dominadas X de Y", todas las parejas del nivel y el botón de seguir; se recorre en vertical. |
| **Álbum de datos curiosos** | Se llega por categoría, materia y tema; la última mesa tiene las fichas del paquete (iguales a las del juego, cada pareja agrupada) y la cámara se mueve en vertical. Comparte lugar con el paso de modo. |
| **Cómo jugar** | Dos mesas a la izquierda del menú: una con el título y otra con cuatro pasos numerados (elegir qué practicar, elegir el modo, recorrer la mesa y sumar niveles) en rótulos planos. El modo lleva dos demos animadas (Memoria y Asociación) y el recorrido una tercera de paneo y zoom, cada una con su pie de texto. |
| **Acerca de** | Una mesa a la izquierda de la ayuda, con rótulos planos: qué es Fichitas, copyright, licencia GPL-3.0, "sin garantía" y dónde leer la licencia completa. Solo informa; se abre con el ícono Acerca de del menú. |

La cámara no rota libremente: solo hace zoom y se desplaza. Todas las estaciones comparten una única distancia de cámara (`CamView.VIEW_DIST`, ajustable desde el taller); el tablero de juego conserva su encuadre según las filas del nivel.

## Estilo visual

- Estilo educativo, con colores vivos y aspecto de juguete de calidad, ahora de noche: el fondo y los cubos son azul oscuro, una luna fría dibuja las sombras y una lámpara cálida ilumina cada mesa (en el tablero se desvía hacia lo que tocas y vuelve al centro); un charco cálido resalta los rótulos de las cabeceras y cada tanto una onda de luz sale de la mesa y enciende los cubos del suelo desde adentro, y las chispas al acertar llevan halo. Las imágenes y los textos conservan brillo propio para seguir siendo legibles.
- Fichas cuadradas de esquinas redondeadas, como pines esmaltados, con bisel metálico fino en ambas caras.
- Filo dorado, placas color crema y marco azul en el tablero. Esta misma estética se usa en el menú, el paso de modo, las materias, "Nivel completado", el álbum y la ayuda. Lo que se toca es una loseta dorada con relieve; los títulos y datos van planos sobre la mesa, y la barra superior solo lleva el botón de volver. El menú no tiene pie de texto: solo el logo, el título, el lema y, abajo a la izquierda, tres íconos en losetas (sonido, vibración y acerca de).
- Cada grupo de materias tiene su mesa con el marco de su color, y los iconos son a color.
- El suelo son cubos de colores de distinta profundidad (grandes y medianos), ya con relieve pegado a las mesas y cada vez más profundos hacia los lados. Las mesas flotan sobre ellos, y todos se mezclan con el color del fondo para no competir con las fichas. Son cajas simples (~6 700 instancias), pensadas para móviles antiguos.

## Contenido

Las materias son colecciones temáticas: matemáticas, química, física, inglés, biología, geografía, astronomía e informática, y, para los más pequeños, Animales (cada animal con su comida), Contar (cantidades y números), Colores (un objeto con su color) Formas (una forma con un objeto que la tiene) y Mamá y cría (un animal con su cría), que se juegan sin leer. Las materias se agrupan en tres categorías: Peques, Exploradores y Nerds. Los símbolos, fórmulas y gráficas se incluyen como imágenes. Las materias de Peques no entran en el recorrido general: solo se juegan desde su propia materia.

Los paquetes de fichas son archivos JSON. Hay paquetes incluidos en el juego y también se pueden cargar paquetes externos desde el selector de archivos del celular ("Cargar paquete").

## Sonido

Efectos simples: giro de ficha, toque, acierto y error. Por ahora no hay música.

## Requisitos para desarrollar

- Godot **4.7.2**
- Renderizador **Compatibility**
- Un dispositivo Android (o emulador) para probar el tacto, el rendimiento y el vuelo de cámara

## Ejecutar el proyecto

1. Clonar el repositorio:
   ```bash
   git clone https://github.com/hmamigo/Fichitas.git
   ```
2. Abrir la carpeta del proyecto con Godot 4.7.2.
3. Ejecutar la escena principal (F5), o exportar a Android para probar en el dispositivo.

## Taller de ajuste

Los números espaciales (encuadre de cámara, tamaño de mesas y losetas, luz y suelo) se calibran mirando, sin exportar:

```bash
godot --path . scenes/dev_taller.tscn                     # empieza en el menú
godot --path . scenes/dev_taller.tscn -- --station=album  # empieza en otra estación
```

El panel de la derecha agrupa las perillas por tema. El valor se arrastra en el control o se escribe en el campo; «↺» vuelve una sola perilla a fábrica e **Imprimir cambios** deja en el portapapeles solo lo que se apartó, listo para pegar en el código. Un buscador filtra por nombre o clave, las cabeceras de grupo se pliegan y las perillas de otras estaciones se ven atenuadas. Arriba a la izquierda, un HUD muestra fps, ms por cuadro y llamadas de dibujo, con **Medir 5 s** y un **Perfil móvil** (3D al 75 %, sin MSAA ni glow) para comparar. **Repetir vuelo** repite el último tramo con su duración real, y **Parejas** (6, 14 o 24) arma una partida de una o varias rondas con **Pasar de ronda** para ver el deslizamiento.

El taller solo existe en compilaciones de desarrollo y no llega al APK; los ajustes se guardan en `user://tuning.json`. El detalle está en `AGENTS.md`.

## Pruebas

Pruebas automáticas sin ventana (terminan con código 0 si todo pasa e imprimen `Resultado: TODO OK`):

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

`tests/_shot.gd` genera capturas en `/tmp/opencode/` para revisar el aspecto; necesita pantalla y no forma parte de las pruebas.

## Exportar a Android (pruebas)

El preset **Android** genera un APK de depuración firmado con el keystore de debug de Godot (no sirve para Google Play). El nombre de aplicación es «Fichitas», el package id es `com.soft3s.fichitas` y la versión es `1.0` (`versionCode` 1).

```bash
godot --headless --path . --export-debug Android ../Fichitas.apk
adb install -r ../Fichitas.apk
adb logcat -s godot
```

El SDK y el JDK se configuran una vez por máquina en **Editor > Editor Settings > Export > Android** (no se versionan): `Android SDK Path` y `Java SDK Path`. Para subir a Play hace falta un keystore de release propio y exportar un AAB con Gradle; todavía no está configurado.

El preset deja fuera del paquete todo lo que es solo de desarrollo (campo **Excluir filtros** / *Exclude filters*):

```text
tests/*, docs/*, tools/*, .agents/*, addons/godot_ai/*, addons/godot_ai/**/*, scripts/dev_taller.gd, scripts/dev_knobs.gd, scenes/dev_taller.tscn, AGENTS.md, README.md, skills-lock.json
```

`addons/godot_ai/` es el complemento de depuración (unos 3 MB); su propio complemento de exportación quita el autoload `_mcp_game_helper` del paquete, así que el juego exportado no lo necesita. `export_presets.cfg` no se versiona, así que si se regenera el preset hay que volver a pegar este filtro.

## Exportar a Linux, Windows y web

Android sigue siendo la plataforma principal. Las otras salen del mismo código y **se prueban a mano de vez en cuando**: en escritorio la ventana es vertical (540×960) y se puede redimensionar, el ratón hace lo mismo que el dedo (arrastrar, rueda para el zoom) y **Esc** equivale a Atrás.

Con las plantillas de exportación de Godot 4.7.2 instaladas (**Editor > Gestionar plantillas de exportación**):

```bash
python3 tools/desktop_presets.py                 # agrega los presets Linux y Windows (con "web", también Web)
godot --headless --path . --export-release "Linux" build/linux/Fichitas.x86_64
godot --headless --path . --export-release "Windows" build/windows/Fichitas.exe
```

`tools/desktop_presets.py` solo **agrega** los presets que falten a `export_presets.cfg` (que no se versiona) y nunca toca los existentes, el de Android incluido. Usan el mismo filtro de exclusión que Android, el ejecutable lleva el paquete embebido (un solo archivo) y solo se incluyen las texturas S3TC/BPTC. El de Windows no modifica el icono ni la versión del `.exe` (eso necesita `rcedit` y Wine fuera de Windows) y no está firmado.

Medido el 11 de diciembre de 2026 (exportando en Linux, sin ejecutar en Windows ni en navegador):

| Salida | Tamaño | Comprimido (deflate/gzip) |
|---|---|---|
| Linux (`Fichitas.x86_64`) | 140 MB | ~34 MB |
| Windows (`Fichitas.exe`) | 176 MB | ~43 MB |
| Web (sin hilos, `.pck` + `.wasm`) | ~106 MB | ~15 MB |

El tamaño en bruto lo domina el `.pck` (~67 MB de texturas con compresión VRAM, que no se reduce al exportar pero sí al comprimir: ~5 MB). Lo que pesa para quien lo descarga es la columna de la derecha.

**Web: experimental y sin validar.** Se exporta con `thread_support=false`, para que funcione en cualquier servidor estático sin cabeceras especiales. No se probó en un navegador. Falta resolver "Cargar paquete" (el selector nativo de archivos no existe en navegador; los paquetes del usuario vivirían en IndexedDB y se perderían al borrar los datos del sitio).

## Estado

En desarrollo. Lo que viene:

- Probar el rendimiento y el tacto en un celular real, incluidos los recorridos por materia y "Continuar" (F5).
- Medir el AAB cada ~10 temas y decidir si hace falta comprimir texturas o usar paquetes de recursos de Play (F6).
- Más materias para Peques (colores, formas, mamá y cría).
- Paquetes externos de fichas, con más pulido, y carga de imágenes del usuario.
- Probar Linux y Windows en máquinas reales, y decidir si la web sigue adelante (y qué hacer con "Cargar paquete").

Por ahora el juego no tiene materias premium, códigos de desbloqueo, publicidad ni donaciones dentro de la app. Primero se termina el juego y se ve si gusta; las propinas voluntarias, si las hay, serán por fuera de la app y después del lanzamiento.

## Licencia

Fichitas es **software libre** y se distribuye bajo la **GNU General Public License, versión 3 o posterior** (GPL-3.0-or-later). El texto completo está en [`LICENSE`](LICENSE).

```text
Fichitas — juego 3D de fichas para aprender jugando
Copyright (C) 2026 Hernán Manuel Amigo

This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

This program is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with this program.  If not, see <https://www.gnu.org/licenses/>.
```

La GPL-3.0 pide que quien recibe el APK pueda obtener el código fuente correspondiente y una copia de la licencia. Conviene publicar este repositorio (o dar acceso a él) junto con la descarga del juego. Dentro del juego, el ícono **Acerca de** del menú muestra el copyright, la licencia y el enlace para leerla completa.

Los recursos de terceros conservan su licencia y no se relicencian:

- Motor **Godot 4.7.2**: licencia MIT, compatible con la GPL-3.0.
- Iconos de `assets/icons/`: @icons, licencia MIT (ver `assets/icons/LICENSE.txt`).
- Fuentes Nunito y Baloo 2: SIL Open Font License 1.1 (ver `fonts/LICENSE-*.txt`). Los archivos de fuente son obras separadas y siguen bajo OFL.
- Ilustraciones de `packs/ani/`, `packs/contar/`, `packs/colores/`, `packs/formas/` y `packs/mama/` e iconos a color de `assets/emoji/`: Noto Emoji (Google), Apache License 2.0, compatible con la GPL-3.0 (ver `packs/ani/LICENSE.txt`, `assets/emoji/LICENSE.txt` y los `LICENSE-Apache-2.0.txt` de cada carpeta).
