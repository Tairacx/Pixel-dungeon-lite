extends Area3D
# Daño por contacto del enemigo: mientras el héroe esté dentro de esta área, le quita vida.
# La frecuencia la limita la invulnerabilidad del Salud del héroe (1 s por defecto).
# Capa 0 / máscara 8: solo ve al Personaje (que está en la capa 8).

@export var danio := 1.0   # en corazones: 0.5 = medio corazón
@export var suena_impacto := true   # false en enemigos a distancia (esqueleto mago)

# Lo activan el pícaro y el jefe mientras dura su embestida: si la Garra conecta
# en ese momento, suena el puñetazo de embestida en vez del impacto normal.
var sonido_embestida := false


func _physics_process(_delta: float) -> void:
	for cuerpo in get_overlapping_bodies():
		var salud = cuerpo.get_node_or_null("Salud")
		if salud != null:
			# Solo suena cuando el golpe entra de verdad (Salud devuelve false
			# mientras el héroe es invulnerable o ya está muerto).
			if salud.recibir_danio(danio, global_position):
				var donde: Vector3 = cuerpo.global_position + Vector3(0, 0.6, 0)
				if sonido_embestida:
					Sonidos.reproducir_embestida(donde)
				elif suena_impacto:
					Sonidos.reproducir_impacto(donde)
