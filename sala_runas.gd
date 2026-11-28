extends "res://sala_tematica.gd"
# SALA OESTE - CÁMARA DE RUNAS (puzzle de memoria tipo "Simón dice").
#
# Cuatro pilares con una runa de color (rojo, azul, verde, amarillo) rodean un altar.
# PUZZLE: usa el altar del centro (E) para ESCUCHAR la secuencia: las runas se iluminan en
# orden. Luego repítela tocando los pilares con E. Son 3 rondas (2, 3 y 4 runas).
# Si te equivocas, las runas se apagan y la secuencia se repite desde el principio de la ronda.
# La secuencia es distinta en cada partida.

const NOMBRES := ["roja", "azul", "verde", "amarilla"]
const RONDAS := 3

var _runas: Array = []            # [{"mat": runa, "mat_suelo": baldosa, "luz": OmniLight3D}]
var _secuencia: Array = []        # 4 índices de runa
var _ronda := 0                   # 0..RONDAS-1 (la ronda r muestra r + 2 runas)
var _entrada := 0                 # runas correctas en lo que va de la ronda
var _mostrando := false
var _generacion := 0              # sirve para cancelar secuencias viejas
var _altar: Node3D
var _mat_circulo: StandardMaterial3D
var _luz_altar: OmniLight3D


# El DECORADO (pilares, altar, anillos del suelo, obeliscos) es la escena editable
# escenas_salas/decor_runas.tscn, instanciada como "Decorado". Aquí solo se busca por nombre:
#   Decorado/Pilar0..Pilar3 (hijos: Baldosa, Runa, Luz)   Decorado/Altar   Decorado/Anillos
func _construir() -> void:
	pista_entrada = "Cámara de runas: usa el altar del centro (E) y repite la secuencia"
	pista_puerta = "Repite la secuencia de runas del altar"
	_tintar_antorchas(Color("#9A7CFF"), Color(0.7, 0.6, 1.0))

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(4):
		_secuencia.append(rng.randi() % 4)

	_mat_circulo = _material_propio(_mallas_de(get_node_or_null("Decorado/Anillos"))) as StandardMaterial3D
	for i in range(4):
		var pilar := get_node_or_null("Decorado/Pilar%d" % i) as Node3D
		if pilar == null:
			push_warning("SalaRunas: falta Decorado/Pilar%d; el puzzle se da por resuelto." % i)
			resuelto = true
			return
		var baldosa := pilar.get_node("Baldosa") as MeshInstance3D
		var runa := pilar.get_node("Runa") as MeshInstance3D
		var luz := pilar.get_node("Luz") as OmniLight3D
		var m_suelo := _material_propio([baldosa]) as StandardMaterial3D
		var m_runa := _material_propio([runa]) as StandardMaterial3D
		luz.visible = false
		_runas.append({"mat": m_runa, "mat_suelo": m_suelo, "luz": luz})
		_registrar(pilar, 1.4, "Tocar la runa " + NOMBRES[i], Callable(self, "_tocar").bind(i), 1.9)

	_altar = get_node_or_null("Decorado/Altar") as Node3D
	if _altar != null:
		_luz_altar = _luz(_altar, Vector3(0, 1.3, 0), Color("#B9A6FF"), 1.6, 5.0, 0.2)
		_registrar(_altar, 1.9, "Escuchar las runas", Callable(self, "_escuchar"), 1.7)

	_luz(self, Vector3(0, 2.5, 0), Color("#8A6CFF"), 1.8, 9.0, 0.12)
	_particulas(self, Vector3(0, 0.4, 0), Color("#B9A6FF"), 26, Vector3(5.0, 0.3, 5.0),
		0.35, 4.0, 0.035)


# ---------------------------------------------------------------------------
# Lógica del puzzle
# ---------------------------------------------------------------------------
func _escuchar() -> void:
	if resuelto or _mostrando:
		return
	_entrada = 0
	_mostrar_secuencia()


func _longitud_ronda() -> int:
	return _ronda + 2


func _mostrar_secuencia() -> void:
	_generacion += 1
	var mi_generacion := _generacion
	_mostrando = true
	_avisar("Ronda %d de %d: memoriza las runas" % [_ronda + 1, RONDAS])
	await get_tree().create_timer(0.9).timeout
	for i in range(_longitud_ronda()):
		if mi_generacion != _generacion or resuelto:
			return
		_encender(_secuencia[i], 0.55)
		await get_tree().create_timer(0.85).timeout
	if mi_generacion == _generacion:
		_mostrando = false
		_avisar("¡Ahora repite la secuencia!")


func _encender(i: int, duracion: float) -> void:
	var r: Dictionary = _runas[i]
	var mat: StandardMaterial3D = r["mat"]
	var suelo: StandardMaterial3D = r["mat_suelo"]
	var luz: OmniLight3D = r["luz"]
	mat.emission_energy_multiplier = 4.5
	suelo.emission_energy_multiplier = 3.0
	luz.visible = true
	await get_tree().create_timer(duracion).timeout
	if resuelto:
		return
	mat.emission_energy_multiplier = 0.35
	suelo.emission_energy_multiplier = 0.35
	luz.visible = false


func _tocar(i: int) -> void:
	if resuelto or _mostrando:
		if not resuelto:
			_avisar("Espera: las runas aún están hablando")
		return
	_encender(i, 0.35)
	if i == _secuencia[_entrada]:
		_entrada += 1
		if _entrada >= _longitud_ronda():
			_ronda += 1
			if _ronda >= RONDAS:
				_completar()
			else:
				_entrada = 0
				_mostrando = true      # mientras espera, los pilares no cuentan
				_avisar("¡Correcto! Siguiente ronda…")
				await get_tree().create_timer(1.0).timeout
				_mostrar_secuencia()
	else:
		_entrada = 0
		_mostrando = true
		_avisar("Runa equivocada… escucha otra vez")
		await get_tree().create_timer(0.9).timeout
		_mostrar_secuencia()


func _completar() -> void:
	_generacion += 1
	_mostrando = false
	for r in _runas:
		var mat: StandardMaterial3D = r["mat"]
		var suelo: StandardMaterial3D = r["mat_suelo"]
		var luz: OmniLight3D = r["luz"]
		mat.emission_energy_multiplier = 3.0
		suelo.emission_energy_multiplier = 2.0
		luz.light_energy = 1.6
		luz.visible = true
	if _mat_circulo != null:
		_mat_circulo.emission_energy_multiplier = 3.0
	if _luz_altar != null:
		_luz_altar.light_color = Color("#46D67A")
	_resolver("¡Las runas responden! La puerta se abre")
