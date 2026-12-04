extends Node
# GestorLuces (autoload) — apaga por DISTANCIA la luz y las chispas de las
# antorchas lejanas. En GL Compatibility cada OmniLight3D con sombras es cara
# aunque la cámara no la muestre, y hay ~40 antorchas (36 en Level_1 + 4 en la
# sala del jefe): con la cámara cenital solo se ven las de la sala actual.
# Cada `intervalo` s se mira dónde está el jugador:
#   lejos (> distancia_apagado)  -> luz y chispas apagadas (visible=false);
#   cerca                         -> reenciende.
# NO se toca el mesh de la antorcha ni el audio (el audio 3D se atenúa solo),
# y NUNCA se cambia shadow_enabled: solo la visibilidad de lejos.
# Si no hay jugador (menú/carga), se reenciende todo UNA vez y luego no se
# hace nada hasta que vuelva a haber jugador.

@export var distancia_apagado := 18.0   # m: más lejos, luz y chispas apagadas
@export var intervalo := 0.4            # s entre revisiones (la vista es cenital: sobra)

var _t := 0.0
var _restauradas := false    # true = ya se reencendió todo tras perder al jugador


func _process(delta: float) -> void:
	_t += delta
	if _t < intervalo:
		return
	_t = 0.0
	_revisar()


func _revisar() -> void:
	var arbol := get_tree()
	if arbol == null:
		return
	var antorchas := arbol.get_nodes_in_group("antorchas")
	if antorchas.is_empty():
		return
	var pj := arbol.get_first_node_in_group("jugador")
	if not (pj is Node3D):
		# Sin héroe (menú o carga): todo encendido una sola vez y a no hacer nada.
		if _restauradas:
			return
		_restauradas = true
		for a in antorchas:
			if is_instance_valid(a) and a is Antorcha:
				(a as Antorcha).set_visual_encendida(true)
		return
	_restauradas = false
	var pos: Vector3 = (pj as Node3D).global_position
	for a in antorchas:
		if not is_instance_valid(a) or not (a is Antorcha):
			continue
		var ant := a as Antorcha
		# El dedup lo hace la propia antorcha: solo escribe si cambió de estado.
		ant.set_visual_encendida(ant.global_position.distance_to(pos) <= distancia_apagado)
