# Salas temáticas y puzzles

Orden de la mazmorra (cada puerta pide derrotar a TODOS los esqueletos de la sala anterior
**y resolver su puzzle**; el contador de arriba dice qué falta):

| Sala | Ambiente | Puzzle / peligro | Script |
|---|---|---|---|
| Central | Mazmorra de piedra (sin cambios) | – | – |
| Norte | **Jardín abandonado**: césped, árboles, flores, hongos que brillan, enredaderas, luciérnagas | **Laberinto de setos**: encuentra la *Flor Dorada* (rincón más lejano) y tómala con **E**. El cofre está en otro callejón. | `sala_jardin.gd` |
| Sur | **Cámara de magma**: lava con shader animado, obsidiana, brasas | Cruza por la roca (la lava quema 1 corazón), esquiva los **géiseres** (avisan parpadeando en rojo) y tira de la **palanca** del fondo con **E**: la lava se enfría. | `sala_lava.gd` |
| Oeste | **Cámara de runas**: piso arcano violeta, obeliscos, glifos | **Simón dice**: usa el altar (**E**) para escuchar la secuencia y repítela tocando los 4 pilares con **E**. 3 rondas (2, 3 y 4 runas); la secuencia cambia en cada partida. | `sala_runas.gd` |
| Este | **Cueva de cristal helado**: hielo, nieve, estalagmitas, copos | **Lights Out 3x3**: cada cristal (**E**) invierte él y sus 4 vecinos. Enciende los 9. Siempre tiene solución. | `sala_cristal.gd` |
| Extrema | **Cripta de huesos**: sarcófagos, calaveras, luz verde | **Braseros**: enciende los 4 a la vez (cada uno arde 11 s) esquivando **trampas de pinchos** cíclicas. | `sala_cripta.gd` |
| Jefe | (sin cambios) | – | – |

## Cómo funciona

- **Decorado = escenas editables.** Cada sala instancia una escena como hijo `Decorado`:
  `escenas_salas/decor_jardin.tscn`, `decor_lava.tscn`, `decor_runas.tscn`, `decor_cristal.tscn`,
  `decor_cripta.tscn`. Se abren en el editor de Godot y puedes mover, borrar, duplicar o cambiar
  materiales a mano. Los pisos son `materiales_salas/piso_*.tres` (texturas en `texturas_salas/`).
- **Lógica = scripts.** `sala_jardin.gd`, `sala_lava.gd`, `sala_runas.gd`, `sala_cristal.gd` y
  `sala_cripta.gd` (puestos en los nodos `SalaNorte`, `SalaSur`... de `Level_1.tscn`) buscan las piezas
  por NOMBRE (por ejemplo `Decorado/FlorDorada`, `Decorado/Pilar0`, `Decorado/Cristal4`,
  `Decorado/Brasero2`, `Decorado/Palanca`). Si renombras o borras una pieza clave, el script avisa en la
  consola y da el puzzle por resuelto para no dejarte encerrado.
- Siguen en código solo los efectos vivos: géiseres y pinchos, luces que parpadean, partículas y los
  avisos flotantes.
- `sala_tematica.gd`: base común (interacción con **E**, trampas cíclicas, señal `puzzle_resuelto`).
- `sistema_puertas.gd`: una puerta se abre cuando su sala no tiene esqueletos vivos **y**
  `puzzle_completo()` es verdadero (una sala sin ese método solo pide los esqueletos, como antes).
- `herramientas/generar_salas.py` (opcional, necesita Python + Pillow) volvió a generar esas
  escenas desde cero. Si lo ejecutas, **sobrescribe** los cambios que hayas hecho a mano en ellas.

## Para crear otra sala con puzzle

1. `extends "res://sala_tematica.gd"`.
2. Monta el decorado en una escena y ponla como hijo `Decorado` de la sala.
3. En `_construir()`: pon `pista_entrada` y `pista_puerta`, busca las piezas por nombre y registra
   interacciones con `_registrar(nodo, radio, texto, Callable(...))`.
4. Cuando el jugador gane, llama `_resolver("mensaje")`.
5. Ponle ese script al nodo de la sala en `Level_1.tscn`.

Los esqueletos no saben rodear paredes: déjalos en zonas abiertas (por eso el jardín tiene
una antesala sin setos para ellos).
