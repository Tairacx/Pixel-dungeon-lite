extends "res://sala_tematica.gd"
# SALA NORTE - JARDÍN ABANDONADO (vegetación + laberinto de setos).
#
# El DECORADO (césped, laberinto de setos, árboles, flores, hongos, enredaderas, la Flor Dorada)
# es una escena editable: escenas_salas/decor_jardin.tscn, instanciada como "Decorado".
# Se puede abrir y mover/borrar cosas en el editor. Este script solo pone la lógica:
#
# PUZZLE: llega a la Flor Dorada (nodo "Decorado/FlorDorada", en el rincón más lejano del
# laberinto) y tómala con E. La puerta de la siguiente sala solo se abre con la flor tomada
# y los esqueletos derrotados.
#
# Los esqueletos no saben rodear paredes, por eso están en la antesala (sur), fuera del laberinto.

var _flor: Node3D
var _flor_y := 0.0
var _rng := RandomNumberGenerator.new()


func _construir() -> void:
	pista_entrada = "Jardín abandonado: encuentra la Flor Dorada en el laberinto"
	pista_puerta = "Toma la Flor Dorada del laberinto de setos"
	_rng.seed = 4242
	_tintar_antorchas(Color("#B8E060"), Color(0.75, 1.0, 0.55))

	_flor = get_node_or_null("Decorado/FlorDorada") as Node3D
	if _flor != null:
		_flor_y = _flor.position.y
		_registrar(_flor, 1.2, "Tomar la flor", Callable(self, "_tomar_flor"), 1.4)
	else:
		push_warning("SalaJardin: no encontré Decorado/FlorDorada; el puzzle se da por resuelto.")
		resuelto = true

	# Luz verdosa sobre el laberinto, una cálida sobre la antesala y luciérnagas.
	_luz(self, Vector3(0, 2.6, -2.0), Color("#7FE08A"), 1.6, 9.0, 0.15)
	_luz(self, Vector3(0, 2.2, 4.0), Color("#D8F08A"), 1.0, 7.0, 0.1)
	_particulas(self, Vector3(0, 0.8, -1.0), Color("#E8FF7A"), 22, Vector3(5.5, 0.6, 5.0),
		0.25, 5.0, 0.04)


func _tomar_flor() -> void:
	if resuelto:
		return
	_flor.visible = false
	for d in _interacciones:
		if d["nodo"] == _flor:
			d["activo"] = false
	_resolver("¡Flor Dorada! El jardín florece y las puertas ceden", _flor.position)
	# Flores brillantes por todos lados como celebración.
	for i in range(14):
		_flor_festiva(Vector3(_rng.randf_range(-5.4, 5.4), 0, _rng.randf_range(-5.4, 5.4)))


func _proceso_sala(_delta: float) -> void:
	if _flor != null and _flor.visible:
		_flor.rotation.y = _tiempo * 1.2
		_flor.position.y = _flor_y + 0.06 * sin(_tiempo * 2.5)


func _flor_festiva(pos: Vector3) -> void:
	var colores := [Color("#FF6FA5"), Color("#FFF176"), Color("#B388FF"), Color("#FF8A65"), Color("#FFFFFF")]
	var color: Color = colores[_rng.randi() % colores.size()]
	var raiz := Node3D.new()
	raiz.position = pos
	add_child(raiz)
	_cilindro(raiz, 0.015, 0.015, 0.25, Vector3(0, 0.125, 0), _material(Color("#2F8F3A")), 4)
	_caja(raiz, Vector3(0.12, 0.08, 0.12), Vector3(0, 0.28, 0), _material(color, 1.4))
