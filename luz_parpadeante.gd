class_name LuzParpadeante
extends OmniLight3D
# Tarea B · Nivel 1 — La luz con vida (antorchas de la sala sellada).
# Parpadea con RUIDO (suave), no con randf() (que saltaría cada frame).
# Con la misma semilla la FORMA del parpadeo es idéntica en todos los PC; la
# fase inicial es aleatoria por instancia para que no titilen en sincronía.

@export var energia_base := 2.0
@export var amplitud := 0.3        # 0.3 = sube o baja hasta un 30 %
@export var velocidad := 4.0       # qué tan rápido recorre el ruido
@export var semilla := 7
@export var periodo := 0.1        # s entre muestras: la luz cambia lento, sobra
@export var depurar := false       # true = imprime la energía (para las capturas)

var ruido := FastNoiseLite.new()
var t := 0.0
var _acumulado := 0.0


func _ready() -> void:
	ruido.seed = semilla
	ruido.frequency = 1.0          # sin esto casi no cambia (viene en 0.01)
	t = randf() * 64.0             # fase aleatoria por instancia (no titilan juntas)


func _process(delta: float) -> void:
	# Throttle: el ruido es suave, así que muestrear 10 veces por segundo se ve
	# igual que cada cuadro (antes eran ~40 luces muestreando a 60 Hz).
	_acumulado += delta
	if _acumulado < periodo:
		return
	t += _acumulado
	_acumulado = 0.0
	light_energy = energia(energia_base, amplitud, ruido.get_noise_1d(t * velocidad))
	if depurar:
		print(name, " energía ", snappedf(light_energy, 0.01))


# Si algo apaga esta luz por visibilidad (p. ej. el GestorLuces con las
# antorchas lejanas), el parpadeo deja de correr hasta que vuelve a verse.
func _notification(que: int) -> void:
	if que == NOTIFICATION_VISIBILITY_CHANGED:
		set_process(is_visible_in_tree())


# Función pura: energía = base × (1 + amplitud × ruido), nunca negativa.
static func energia(base: float, amp: float, valor_ruido: float) -> float:
	return maxf(0.0, base * (1.0 + amp * valor_ruido))
