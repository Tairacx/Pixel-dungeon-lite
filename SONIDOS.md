# Efectos de sonido (SFX)

Solo quedan siete fuentes de sonido:

1. **Antorchas**: el crepitar de `fuego.wav`, reproducido por `antorcha.tscn` y
   `antorcha.gd`. No se ha tocado.
2. **Espada**: los dos MP3 que añadiste a `sonidos/`, reproducidos por el autoload
   `Sonidos` (`sonidos.gd`) al empezar cada ataque (`Espada.ataque_iniciado`).
3. **Hechizo de fuego**: se reproduce una vez por cada ataque a distancia del
   esqueleto mago y de la lluvia de huesos del Rey Esqueleto. El MP3 original
   traía tres variaciones seguidas (13,5 s); se separaron en tres WAV y cada
   disparo elige una al azar.
4. **Impacto cuerpo a cuerpo**: suena cuando la `Garra` de un esqueleto que se
   acerca a golpear le quita vida al héroe. Solo una vez por golpe real: la
   invulnerabilidad del héroe evita que se repita cada cuadro. El esqueleto mago
   es a distancia, así que su `Garra` tiene `suena_impacto = false`.
5. **Embestida**: sustituye al impacto normal cuando la carga del pícaro o del
   Rey Esqueleto conecta. Solo suena si el golpe entra de verdad; si falla, no
   hay sonido.
6. **Golpe de área**: suena al ejecutarse el sismo del esqueleto tanque y la onda
   radial del Rey Esqueleto, conecten o no con el héroe.
7. **Recogida**: suena al recoger los corazones y armas que sueltan las cajas y
   los barriles, y al abrir un cofre que cura al instante. Si el cofre suelta un
   arma, el sonido llega cuando la recoges.

| Parte del combo | Archivo |
|---|---|
| Golpes 1 y 2 (`paso_actual` 0 y 1) | `sonidos/dragon-studio-sword-slice-393847.mp3` |
| Golpe final / ¡GIRO FINAL! (`paso_actual` 2) | `sonidos/dragon-studio-sword-slice-2-393845.mp3` |
| Disparo a distancia (mago / lluvia del jefe) | `sonidos/hechizo_1.wav`, `hechizo_2.wav` o `hechizo_3.wav` |
| Golpe cuerpo a cuerpo (esqueletos y jefe) | `sonidos/impacto_esqueleto.wav` |
| Embestida que conecta (pícaro / jefe) | `sonidos/impacto_embestida.wav` |
| Golpe de área (tanque / onda del jefe) | `sonidos/impacto_area.wav` |
| Recoger botín (cofres, cajas y barriles) | `sonidos/item_recogida.wav` |

Los tres `hechizo_*.wav` salen de
`sonidos/estudiocoati-hechizo-de-fuego-3-variaciones-fire-spell-cast-3-variations-217103.mp3`
(0–2,72 s · 4,52–7,22 s · 9,52–11,56 s). El MP3 original se conserva como
fuente, pero el juego ya no lo reproduce.

`impacto_esqueleto.wav` sale de `u_68csiaifb5-bulletimpact3-442719.mp3`,
recortado de 0,08 a 1,155 s. El MP3 original también se conserva como fuente.

`impacto_embestida.wav` sale de `universfield-punch-impact-hit-567196.mp3`,
recortado de 0,04 a 1,35 s. El MP3 original también se conserva como fuente.

`impacto_area.wav` sale de `lordsonny-small-rock-break-194553.mp3`, recortado de
0,09 a 3,3 s. El MP3 original también se conserva como fuente.

`item_recogida.wav` sale de `yodguard-item-pickup-3-540193.mp3`, recortado de
0,015 a 1,05 s. El MP3 original también se conserva como fuente.

No hay sonido de huesos, puerta, héroe ni pasos. Tampoco hay música ni bucles
nuevos.

Si añades más archivos a `sonidos/`, dime cuál va en cada parte y lo añado aquí
y en `sonidos.gd`. Godot importa los `.mp3` automáticamente al abrir el
proyecto.

Para subir o bajar **todos** los SFX de golpe, cambia `ganancia_db` en el
autoload `Sonidos` (por defecto **+6 dB**; no afecta a las antorchas). Si hace
falta afinar uno solo, usa `volumen` (espada), `volumen_hechizo` (disparos),
`volumen_impacto` (golpes cuerpo a cuerpo), `volumen_embestida` (embestidas),
`volumen_area` (golpes de área) o `volumen_recogida` (botín) en el mismo autoload
o en su Inspector.
