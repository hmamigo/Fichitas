# Efectos visuales de la entrega de diciembre de 2026

Registro de los experimentos visuales integrados en `main` (los de las ramas `experiment/effects-v2` y `experiment/effects-v3`, más el seguimiento de la lámpara posterior). Todos respetan el renderizador **Compatibility** y Android: sin glow en móvil, 3D al 75 % de resolución y el 2D nítido. Las cifras de cuadro se tomaron en escritorio con Radeon R7; sirven para descartar costos grandes, no para estimar fps de un celular. Lo que manda siempre es el móvil y `AGENTS.md`.

## 1. Polvo de luz retirado

Se sacó el `CPUParticles3D` de 150 partículas que flotaba alrededor de las mesas (`Board._make_motes`, `_mote_ramp`, constantes `MOTE_*`) y su perilla del taller. Era simulación en CPU y una pasada transparente en cada estación, y en este formato no aportaba nada. No queda código muerto: `UiTheme.radial_glow()` sigue usándolo el halo de las chispas.

## 2. Luz ambiental en 0,20

`Board.AMBIENT_ENERGY` se probó en 0,12 en `experiment/effects-v2` y los retoques de `experiment/effects-v3` volvieron a 0,20. En Compatibility es un uniform sumado al shader de los materiales iluminados: **no agrega pasadas ni llamadas de dibujo** (59/59 medidas, cuadro 10,28 vs 10,48 ms dentro del ruido). La perilla del taller permite barrer el rango; el valor de fábrica es 0,20.

## 3. Luz interna en los cubos del suelo

- Archivo: `assets/shaders/floor_cubes.gdshader`, reemplaza el `StandardMaterial3D` del `MultiMesh` (`scripts/floor_cubes.gd`).
- Cada `FloorCubes.PULSE_PERIOD` (12 s) una onda sale de la mesa que mira la cámara y recorre el suelo. `Board._update_cam()` actualiza el centro.
- La emisión es del color del propio cubo, concentrada en la tapa (`up²`), con un jitter por celda para romper el círculo perfecto. En móvil no hay glow, así que se lee como color, no como halo.
- Parámetros: `PULSE_ENERGY` 0,25 · `PULSE_PERIOD` 6 s · `PULSE_SPEED` 7 u/s · `PULSE_FLASH` 0,07. Los retoques de `experiment/effects-v3` bajaron la energía, acortaron el período y redujeron la velocidad (antes 0,45, 12 s y 10 u/s). Perillas del taller, grupo **Luz**: "Luz interna del suelo" y "Ritmo de la luz del suelo (s)".
- Costo: mismas llamadas de dibujo (37/37) y cuadro 12,28 vs 12,32 ms. `PULSE_ENERGY = 0` apaga el efecto por completo.

## 4. Charco de luz bajo los rótulos

`FlatLabel` es `unshaded`, así que una lámpara real no cambiaría el texto. Se puso un quad aditivo con `UiTheme.radial_glow()` entre la cara de la mesa y el rótulo (`FlatLabel.GLOW = 0,16`), que entra con el mismo fundido. Perilla "Luz de los rótulos", grupo **Luz**; 0 lo apaga. Llamadas de dibujo 29/29 y cuadro 9,75 vs 9,82 ms (ruido).

## 5. Tipografía

El problema no era la familia sino un archivo mal etiquetado: `nunito-700.woff2` era en realidad **Nunito ExtraLight (200)**, así que todo el texto secundario se dibujaba finísimo. Se reemplazó por `fonts/nunito-variable.woff2` (woff2 variable, ~39 KB, OFL) y se fija el peso con `FontVariation`:

- `UiTheme.body_font()` → Nunito 500, fuente por omisión del tema y de los rótulos.
- `UiTheme.body_bold_font()` → Nunito 700, botones y píldoras.
- `UiTheme.title_font()` → Baloo 2 800, logo y títulos cortos (sin cambios).

En Godot 4.7 el eje `wght` se escribe con `variation_opentype = {2003265652: peso}`. No volver a cargar Nunito sin peso explícito: el valor por omisión del archivo es ExtraLight.

## 6. Relieve falso en las letras de los rótulos

`Cards.LABEL_RAISE = 1,5` px hornea una sombra desplazada y un filete claro en los títulos de `Cards.label()` (el subtítulo recibe el 60 %). Es solo textura: el rótulo sigue siendo plano, sin geometría ni costo por cuadro. Perilla "Relieve de las letras", grupo **Layout**; 0 lo apaga. Verificado con recortes ampliados: 1,5 da un relieve sutil y 3 ya ensucia el texto chico.

## 7. La lámpara sigue al toque

La lámpara cálida ya existente (`Board.warm`, `OmniLight3D` sin sombras) se desvía hacia la ficha tocada —o al centro de la pareja recién formada— y vuelve al punto de mira. Todo pasa en `Board._update_cam()`: una interpolación exponencial del desplazamiento de esa misma luz, sin tween, nodos ni mapas de sombras nuevos. Al salir del tablero o cambiar de ronda el desplazamiento se pone en cero, así el vuelo no arrastra la luz hacia una ficha que ya no se ve.

- Parámetros (`static var` de `board.gd`): `WARM_FOLLOW` 1,2 u de desvío máximo · `WARM_FOLLOW_SECS` 0,18 s de ida · `WARM_HOLD_SECS` 0,35 s de permanencia · `WARM_RETURN_SECS` 0,55 s de vuelta.
- Perillas del taller, grupo **Luz**: "Desvío de la lámpara al toque", "Ida de la lámpara al toque (s)", "Permanencia en el toque (s)" y "Vuelta de la lámpara al centro (s)". `WARM_FOLLOW = 0` apaga el desvío; la energía y la respiración no cambian.
- Costo: es la luz que ya se reposicionaba cada cuadro; no suma llamadas de dibujo ni sombras. `test_game` comprueba que se desvía y vuelve, y `test_tuning` que las cuatro perillas existen y devuelven lo escrito.

## 8. Balanceo de inclinación en los vuelos

Llegado desde `experiment/effects-v3`. Durante el vuelo entre estaciones, `Board._update_cam()` suma `TILT_SWING * sin(PI * _t)` a la inclinación: empieza en 0, llega a un pico a mitad de camino y vuelve a 0 al llegar. Usa el mismo `_t` del `Tween` de vuelo y el mismo seno que el arco de distancia (`_arc`), sin tween, nodos ni luces nuevas.

- Parámetro: `Board.TILT_SWING = 0,20` rad (~11°) en el punto medio (se probó 0,10 y el retoque lo duplicó). `TILT` sigue siendo 0,35 en reposo y **no cambia por estación**: el balanceo es solo transitorio, así que `test_flow` sigue comprobando una sola inclinación.
- Perilla del taller, grupo **Cámara**: "Balanceo de inclinación en vuelos", de −0,4 a 0,4 (negativo inclina hacia la vista cenital en vez de hacia el horizonte). `0` apaga el efecto por completo.
- `test_flow` comprueba que a mitad de vuelo la cámara está más inclinada que en reposo y que al terminar vuelve al ángulo de siempre.

## 9. Retoques de luz de `experiment/effects-v3`

Junto con el balanceo de cámara se ajustaron tres energías de `board.gd`: `MOON_ENERGY` 0,60 (antes 0,40), `WARM_ENERGY` 0,35 (antes 0,55) y `AMBIENT_ENERGY` 0,20 (antes 0,12 en effects-v2). La luna sigue siendo la única luz con sombras y la lámpara la única cálida sin sombras: cambia el equilibrio, no el número de luces ni de pasadas. Las tres tienen perilla en el taller, grupo **Luz**.

## Verificación

Las 13 pruebas de `tests/` pasan (`run_tests`, `test_game`, `test_rounds`, `test_groups`, `test_nav`, `test_flow`, `test_review`, `test_packs`, `test_catalog`, `test_floor`, `test_ui_menu`, `test_tuning`, `compile_shaders`). Las capturas de comparación quedaron en `/tmp/opencode/` de la sesión de desarrollo y no forman parte del repositorio.
