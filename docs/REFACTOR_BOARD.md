# Plan: partir `board.gd`

Estado: **propuesta aprobada (8 de diciembre de 2026)**. Paso 1 hecho (ver abajo); pasos 2 a 4 pendientes.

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
2. **Cámara** (`cam_rig.gd`: pose, mezcla, vuelos, límites de paneo y memoria de la vista). Las pruebas leen `board.cam_z`, `zoom`, `station` y `_t`, así que `Board` los mantiene como propiedades que delegan.
3. **Entrada** (`board_input.gd`: toques, arrastre, pellizco e inercia).
4. **Reglas** (`board_game.gd`: rondas, modos, fichas). Es lo más enredado: comparte estado con la entrada (`ptrs`, `tiles`, `lock`, `sel`) y casi todas las pruebas llaman a `_tap`, `_rounds` o `_next_round`.

Criterio de cierre de cada paso: `godot --headless --path . --script res://tests/<prueba>.gd` en verde para todas las pruebas y el aspecto igual en el móvil.

## Paso 1: resultado

- `scripts/world_look.gd` (`WorldLook`, nodo hijo de `Board`): entorno, cielo, luna, lámpara cálida, suelo cercano y lejano y `FloorCubes`. `scripts/tile_fx.gd` (`TileFx`, objeto de `Board`): destello, onda, chispas, brillo y sacudida.
- `board.gd` pasó de **1 402 a 1 078 líneas** (-324). El código movido es el mismo, salvo los prefijos (`fx.`, `Board.`): se comprobó línea por línea.
- Se quedan en `Board`: las constantes y `static var` ajustables de luz (`MOON_ENERGY`, `WARM_ENERGY`, `AMBIENT_ENERGY`, `SKY_ENERGY`, `MOBILE_SCALE_3D`, ...), porque `dev_knobs` y `test_floor` los leen como `Board.X`; y la lámpara que sigue al toque (`_focus_warm`, `_warm_offset`, su avance en `_update_cam`), que depende de la cámara y se mueve con el paso 2.
- `Board` mantiene la API pública (`apply_render_scale`, `apply_lighting`, `sync_ground_planes`, `floor_cubes`, `sun`, `env`, `warm`). Las pruebas que cambiaron: `test_floor` (el plano lejano ahora cuelga de `Board.look`) y `test_game` (`TileFx.SPARK_AMOUNT`).
- Las 13 pruebas sin ventana pasan. Pendiente del autor: mirar en el móvil el tablero y el menú (luces, sombras, chispas y destello al emparejar, brillo y sacudida) y confirmar que se ven igual.
