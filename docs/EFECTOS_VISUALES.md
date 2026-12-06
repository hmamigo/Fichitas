# Efectos visuales de la entrega de diciembre de 2026

Registro de los experimentos visuales integrados en `main` (los de la rama `experiment/effects-v2` y el seguimiento de la lámpara posterior). Todos respetan el renderizador **Compatibility** y Android: sin glow en móvil, 3D al 75 % de resolución y el 2D nítido. Las cifras de cuadro se tomaron en escritorio con Radeon R7; sirven para descartar costos grandes, no para estimar fps de un celular. Lo que manda siempre es el móvil y `AGENTS.md`.

## 1. Polvo de luz retirado

Se sacó el `CPUParticles3D` de 150 partículas que flotaba alrededor de las mesas (`Board._make_motes`, `_mote_ramp`, constantes `MOTE_*`) y su perilla del taller. Era simulación en CPU y una pasada transparente en cada estación, y en este formato no aportaba nada. No queda código muerto: `UiTheme.radial_glow()` sigue usándolo el halo de las chispas.

## 2. Luz ambiental en 0,12

`Board.AMBIENT_ENERGY` pasó de 0,20 a 0,12. En Compatibility es un uniform sumado al shader de los materiales iluminados: **no agrega pasadas ni llamadas de dibujo** (59/59 medidas, cuadro 10,28 vs 10,48 ms dentro del ruido). Quitarla por completo oscurecía las caras verticales de los cubos y volvía marrón la placa crema; 0,12 conserva el relleno frío y devuelve saturación al suelo.

## 3. Luz interna en los cubos del suelo

- Archivo: `assets/shaders/floor_cubes.gdshader`, reemplaza el `StandardMaterial3D` del `MultiMesh` (`scripts/floor_cubes.gd`).
- Cada `FloorCubes.PULSE_PERIOD` (12 s) una onda sale de la mesa que mira la cámara y recorre el suelo. `Board._update_cam()` actualiza el centro.
- La emisión es del color del propio cubo, concentrada en la tapa (`up²`), con un jitter por celda para romper el círculo perfecto. En móvil no hay glow, así que se lee como color, no como halo.
- Parámetros: `PULSE_ENERGY` 0,45 · `PULSE_PERIOD` 12 s · `PULSE_SPEED` 10 u/s · `PULSE_FLASH` 0,07. Perillas del taller, grupo **Luz**: "Luz interna del suelo" y "Ritmo de la luz del suelo (s)".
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

## Verificación

Las 13 pruebas de `tests/` pasan (`run_tests`, `test_game`, `test_rounds`, `test_groups`, `test_nav`, `test_flow`, `test_review`, `test_packs`, `test_catalog`, `test_floor`, `test_ui_menu`, `test_tuning`, `compile_shaders`). Las capturas de comparación quedaron en `/tmp/opencode/` de la sesión de desarrollo y no forman parte del repositorio.
