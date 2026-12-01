extends RefCounted
class_name FlashDanio
# Flash ROJO de material al recibir daño: lo usan el jugador (salud.gd), los
# esqueletos (esqueleto_pequeno.gd, lo heredan todos) y el jefe (jefe.gd).
# Un ÚNICO material de flash compartido, creado una sola vez (perezosamente).
# Restauración segura: guarda el material_override ORIGINAL de cada malla
# (puede ser null), usa un SceneTreeTimer y valida is_instance_valid antes de
# restaurar; si el enemigo murió (queue_free) durante el flash, no revienta.

const DURACION := 0.1   # s de destello antes de restaurar (rango sano: 0.08-0.12)

static var _material: StandardMaterial3D = null


# Material compartido: albedo rojo oscuro + emisión roja. Sombreado NORMAL
# (NO unshaded) para no romper la iluminación de la escena.
static func _mat() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = Color("#6E0F0F")   # rojo oscuro
		_material.emission_enabled = true
		_material.emission = Color("#FF2626")
		_material.emission_energy_multiplier = 1.5
	return _material


# Pinta de rojo todas las MeshInstance3D que cuelgan del nodo del modelo
# (las .glb instanciadas bajo "Modelo") y restaura los overrides originales
# tras `duracion` segundos. find_children con owned=false recorre la instancia.
static func aplicar(modelo: Node, duracion := DURACION) -> void:
	if modelo == null or not is_instance_valid(modelo):
		return
	var flash := _mat()
	for malla in modelo.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = malla
		if m.material_override == flash:
			continue   # ya está flasheando (golpe repetido): no pisa el original guardado
		_restaurar_despues(m, m.material_override, duracion)
		m.material_override = flash


# El timer cuelga del SceneTree (no de la malla): sobrevive al queue_free del
# enemigo y el callback solo toca la malla si sigue viva y nadie puso encima
# otro material distinto del flash.
static func _restaurar_despues(malla: MeshInstance3D, original: Material, duracion: float) -> void:
	var arbol := Engine.get_main_loop() as SceneTree
	if arbol == null:
		return
	arbol.create_timer(duracion).timeout.connect(
		func() -> void:
			if is_instance_valid(malla) and malla.material_override == _mat():
				malla.material_override = original
	)
