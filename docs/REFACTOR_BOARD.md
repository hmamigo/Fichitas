# Plan: partir `board.gd`

Estado: **propuesta aprobada (8 de diciembre de 2026)**. **Plan completo**: los 4 pasos están hechos (ver abajo).

## Diagnóstico (medido sobre `main` a3cf113)

`scripts/board.gd` tiene 1 402 líneas, 91 funciones, 74 variables y 37 constantes: es el archivo más grande del proyecto (`ui.gd` 892, `main.gd` 811). El problema no es solo el tamaño: mezcla varias responsabilidades.

| Responsabilidad | Líneas aprox. | Ejemplos |
|---|---|---|
| Entorno, luces, cielo y suelo | ~250 | `_build_environment` (79 líneas), `_make_sky`, `_ground_texture` |
| Cámara y vuelos entre estaciones | ~300 | `_pose`, `_blend`, `_update_cam`, `fly_to_station`, límites de paneo |
| Entrada táctil | ~140 | `_unhandled_input`, `_down`, `_move`, `_up`, pellizco e inercia |
| Reglas de juego, rondas y fichas | ~280 | `start`, `_build_round`, `_tap_mem`, `_tap_assoc`, `_check_win` |
| Efectos de ficha | ~120 | `_sparks`, `_flash`, `_glow`, `_shake` |
| Registro de estaciones y suelo | resto | `build_*`, `_refresh_floor` |

Los últimos commits que lo tocaron son experimentos visuales (lámpara que sigue la ficha, pulso del suelo, inclinación de cámara) y cada uno le suma líneas.

## Principios

- `Board` sigue siendo la **fachada**: conserva las señales (`won`, `pair_done`, `sfx`) y los nombres públicos que usan `main.gd` y las pruebas. Las piezas nuevas son objetos o nodos hijos.
- Un paso por parche, con todas las pruebas en verde y capturas del tablero y del menú antes y después (`tests/_shot.gd`, necesita pantalla).
- Una prueba que mira un detalle interno se actualiza solo cuando ese detalle se mueve.
- No se parte "porque sí": cada paso se hace antes de la siguiente función visual que tocaría `board.gd`.

## Pasos, de menor a mayor riesgo

1. **Entorno y efectos** (**hecho**, sin cambios visibles): `world_look.gd` (entorno, luces, cielo, suelo cercano y lejano) y `tile_fx.gd` (chispas, destello, brillo, sacudida). ~370 líneas.
2. **Cámara** (**hecho**, `cam_rig.gd`: pose, mezcla, vuelos, límites de paneo y memoria de la vista). Las pruebas leen `board.cam_z`, `zoom`, `station` y `_t`, así que `Board` los mantiene como propiedades que delegan.
3. **Entrada** (**hecho**, `board_input.gd`: toques, arrastre, pellizco e inercia).
4. **Reglas** (**hecho**, `board_game.gd`: rondas, modos, fichas). Es lo más enredado: comparte estado con la entrada (`ptrs`, `tiles`, `lock`, `sel`) y casi todas las pruebas llaman a `_tap`, `_rounds` o `_next_round`.

Criterio de cierre de cada paso: `godot --headless --path . --script res://tests/<prueba>.gd` en verde para todas las pruebas y el aspecto igual en el móvil.

## Paso 1: resultado

- `scripts/world_look.gd` (`WorldLook`, nodo hijo de `Board`): entorno, cielo, luna, lámpara cálida, suelo cercano y lejano y `FloorCubes`. `scripts/tile_fx.gd` (`TileFx`, objeto de `Board`): destello, onda, chispas, brillo y sacudida.
- `board.gd` pasó de **1 402 a 1 078 líneas** (-324). El código movido es el mismo, salvo los prefijos (`fx.`, `Board.`): se comprobó línea por línea.
- Se quedan en `Board`: las constantes y `static var` ajustables de luz (`MOON_ENERGY`, `WARM_ENERGY`, `AMBIENT_ENERGY`, `SKY_ENERGY`, `MOBILE_SCALE_3D`, ...), porque `dev_knobs` y `test_floor` los leen como `Board.X`; y la lámpara que sigue al toque (`_focus_warm`, `_warm_offset`, su avance en `_update_cam`), que depende de la cámara y se mueve con el paso 2.
- `Board` mantiene la API pública (`apply_render_scale`, `apply_lighting`, `sync_ground_planes`, `floor_cubes`, `sun`, `env`, `warm`). Las pruebas que cambiaron: `test_floor` (el plano lejano ahora cuelga de `Board.look`) y `test_game` (`TileFx.SPARK_AMOUNT`).
- Las 13 pruebas sin ventana pasan. Pendiente del autor: mirar en el móvil el tablero y el menú (luces, sombras, chispas y destello al emparejar, brillo y sacudida) y confirmar que se ven igual.

## Paso 2: resultado

- `scripts/cam_rig.gd` (`CamRig`, objeto de `Board`): pose, mezcla de vuelos, paneo con inercia, zoom, límites de paneo de cada mesa, memoria de la vista de las listas, vuelo entre estaciones (`fly_to`), acercamiento de entrada al tablero y centrado del menú.
- `board.gd` pasó de **1 078 a 929 líneas** (de 1 402 al empezar: -473, un 34 %). El código movido es el mismo salvo los prefijos (`host.`, `Board.`) y los nombres internos del estado (`_t` es `mix`, `_from` es `from_pose`...): se comprobó línea por línea.
- `Board` mantiene los nombres de siempre: `cam_x`, `cam_z`, `zoom`, `_t`, `_settled`, `_pan_v` y `_fly` son propiedades que leen y escriben en `rig` (un tween sobre ellas, como el deslizamiento entre rondas, sigue funcionando), y `fly_to_station`, `center_menu`, `forget_view`, `_pose`, `_pose_now`, `_pan_bounds`, `_game_bounds`, `_zoom_by`, `_pan`, `_game_rest_zoom`, `_zoom_to_rest` y `_stop_intro` delegan. Las 13 pruebas anteriores pasan **sin cambios**; se agregó `tests/test_cam_rig.gd`.
- `_update_cam` se partió en dos: `CamRig.update()` mueve la cámara y devuelve `{dist, target}`; `Board._update_world(d, target)` actualiza niebla, alcance de las sombras, lámpara cálida y onda del suelo. Esa parte es candidata a pasar a `WorldLook` más adelante (la lámpara que sigue al toque depende de `station` y `active`, que siguen en `Board`).
- Deuda declarada: `CamRig` consulta a `Board` (`host.station`, `host.stations`, `host.tiles`, `host.fit`, `host.cols`/`rows`, `host.ptrs`, `host._title_extra()`). Es un acoplamiento a propósito; desaparece al hacer los pasos 3 y 4.
- Pendiente del autor: mirar en el móvil los vuelos entre estaciones (arco y balanceo), el acercamiento al entrar al tablero, el deslizamiento entre rondas, el paneo con inercia, el zoom de dos dedos, y que las listas recuerden dónde las dejaste.

## Paso 3: resultado

- `scripts/board_input.gd` (`BoardInput`, objeto de `Board`): `handle(e)` (toque, arrastre, rueda y ratón), `down`, `move`, `up`, bloqueo por controles 2D y toque en estaciones. Se llevó el estado de los gestos (`ptrs`, `press_tile`, `press_start`, `last_pos`, `moved`, `pinch_d`).
- `board.gd` pasó de **929 a 826 líneas** (de 1 402 al empezar: -576, un 41 %). `_unhandled_input` quedó con las teclas de depuración de la luz y delega en `input.handle`. El código movido es el mismo salvo los prefijos (`host.`, `host.rig.`): se comprobó línea por línea.
- Se quedan en `Board`: `_ground_point` y `_tile_at` (el rayo contra el plano y la ficha bajo el dedo, que pertenecen a las reglas y se mueven en el paso 4) y `blockers` (lo asigna `main`).
- Cambió una prueba: `test_rounds` llama a `g.input.down(...)` en vez de `g._down(...)`. Las demás pasan sin cambios.
- Se agregó `tests/test_board_input.gd`, con eventos táctiles reales. No existía ninguna prueba de gestos; se comprobó que detecta errores rompiendo a propósito el código (umbral de arrastre, guarda del vuelo, bloqueo por controles y zoom del pellizco) y la guarda del vuelo no estaba cubierta hasta entonces: se agregó.
- Deuda declarada: `BoardInput` consulta a `Board` (`host.station`, `host.active`, `host.stations`, `host.cam`, `host.blockers`, `host._tile_at`, `host._tap`). Desaparece con el paso 4.
- Pendiente del autor: en el móvil, tocar fichas en los dos modos, arrastrar la lista de materias y el tablero (con inercia), pellizcar para acercar, tocar Atrás durante el deslizamiento entre rondas y que un toque corto sobre una loseta siga eligiéndola.

## Paso 4: resultado

- `scripts/board_game.gd` (`BoardGame`, objeto de `Board`): las fichas y la mesa (`start`, `layout`, `_make_tile`, `_build_board`), los dos modos (`_tap_mem`, `_tap_assoc`), `resolve_ok`, `_match`, `_check_win`, las rondas (`_build_round`, `next_round`, deslizamiento entre rondas), el contador (`set_progress`, `matched_pairs`) y la franja del título. Se llevó todo el estado de la partida (`tiles`, `mode`, `active`, `lock`, `sel`, `revealed`, `err`, `gen`, rondas, título) y las texturas y mallas de la ficha.
- `board.gd` pasó de **840 a 500 líneas** (de 1 402 al empezar: -902, un 64 %). Con `board_game.gd` (446), `cam_rig.gd` (245), `board_input.gd` (122), `world_look.gd` (194) y `tile_fx.gd` (175), cada responsabilidad tiene su archivo y ninguno pasa de 450 líneas.
- Se quedan en `Board`: las señales (`won`, `pair_done`, `sfx`), el registro y la visibilidad de estaciones, `_refresh_floor`, la lámpara cálida que sigue al toque, `_ground_point` y las constantes que lee `dev_knobs`. `Board` es ahora una fachada: 14 atajos de estado y 13 delegados con los nombres de siempre, para que `main`, las estaciones, el taller y las pruebas no cambien.
- `CamRig` y `BoardInput` ya no pasan por los atajos de `Board`: preguntan a `board.game` directamente (la deuda declarada en los pasos 2 y 3 queda saldada). Lo que todavía consultan a `Board` es la estación y el registro de estaciones, que es lo que hace de `Board` el dueño del mundo.
- Las 15 pruebas anteriores pasan **sin cambios**; se agregó `tests/test_board_game.gd`. Se comprobó, rompiendo a propósito el código, que la batería detecta: pareja correcta que no se resuelve, rondas que no suman parejas, `won` antes de tiempo y un contador sin tope.
- Se sigue pudiendo reducir más: los atajos y delegados de `Board` pueden desaparecer si `main` y las pruebas pasan a usar `board.game.*` y `board.rig.*`, y `_update_world` (niebla, sombras, lámpara) puede pasar a `WorldLook`. No se hizo: cambiaría muchas líneas de pruebas sin ganar claridad por ahora.
- Pendiente del autor: en el móvil, jugar un nivel completo en Memoria y otro en Asociación (error, acierto, chispas), uno con varias rondas (contador y deslizamiento), ganar y seguir al nivel siguiente, y volver atrás a mitad de partida.
