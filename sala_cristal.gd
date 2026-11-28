extends "res://sala_tematica.gd"
# SALA ESTE - CUEVA DE CRISTAL HELADO (puzzle de cristales, tipo "Lights Out").
#
# Nueve cristales en una cuadrícula de 3x3. Al tocar uno con E se invierte ese cristal
# y sus vecinos de arriba, abajo, izquierda y derecha (encendido <-> apagado).
# PUZZLE: deja los 9 cristales encendidos.
# El estado inicial se arma a partir del tablero resuelto aplicando unos toques al azar,
# así que SIEMPRE tiene solución (y casi nunca es el mismo tablero).
#
# Los cristales están a 2 m unos de otros. La cuadrícula queda a la derecha del centro
# para dejar libre el paso de la entrada (oeste) y de la salida (este).

const LADO := 3

var _estado: Array = []          # 9 booleanos: true = encendido
var _cristales: Array = []       # [{"nodo": Node3D, "mat": StandardMaterial3D, "punta": Node3D}]
var _toques := 0
var _etiqueta_toques: Label3D
var _luz_sala: OmniLight3D


# El DECORADO (cuadrícula de cristales, hielo, nieve, carámbanos) es la escena editable
# escenas_salas/decor_cristal.tscn, instanciada como "Decorado". Los cristales se buscan por
# nombre: Decorado/Cristal0 .. Cristal8 (fila a fila), cada uno con un hijo "Punta".
func _construir() -> void:
	pista_entrada = "Cueva de cristal: enciende los 9 cristales (cada toque cambia también a sus vecinos)"
	pista_puerta = "Enciende los 9 cristales de la cueva"
	_tintar_antorchas(Color("#7FDFFF"), Color(0.55, 0.85, 1.0))

	for i in range(LADO * LADO):
		var nodo := get_node_or_null("Decorado/Cristal%d" % i) as Node3D
		if nodo == null:
			push_warning("SalaCristal: falta Decorado/Cristal%d; el puzzle se da por resuelto." % i)
			resuelto = true
			return
		var punta := nodo.get_node("Punta") as MeshInstance3D
		var menor := nodo.get_node_or_null("PuntaMenor") as MeshInstance3D
		var mat := _material_propio([punta, menor]) as StandardMaterial3D
		_cristales.append({"nodo": nodo, "mat": mat, "punta": punta})
		_registrar(nodo, 1.15, "Tocar el cristal", Callable(self, "_tocar").bind(i), 1.55)

	_etiqueta_toques = _etiqueta("", 36, Color(0.75, 0.95, 1.0))
	_etiqueta_toques.global_position = to_global(Vector3(1.5, 2.3, -3.2))
	_etiqueta_toques.visible = true

	_estado_inicial()

	# Una sola luz para toda la cueva: se vuelve más intensa con cada cristal encendido
	# (nueve luces pequeñas pasarían el límite de luces por objeto del renderizador Compatibilidad).
	_luz_sala = _luz(self, Vector3(1.5, 2.4, 0), Color("#8FE8FF"), 1.0, 9.0)
	_actualizar_visual()
	# Niebla fría y copos de nieve.
	_particulas(self, Vector3(0, 2.6, 0), Color("#E6F8FF"), 34, Vector3(5.5, 0.2, 5.5),
		0.2, 6.0, 0.03, Vector3(0, -0.35, 0))


func _estado_inicial() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_estado = []
	for i in range(LADO * LADO):
		_estado.append(true)
	# Se parte del tablero resuelto y se aplican entre 4 y 6 toques distintos.
	# Mientras el resultado sea "todo encendido" se vuelve a intentar.
	var intentos := 0
	while intentos < 20:
		intentos += 1
		for i in range(LADO * LADO):
			_estado[i] = true
		var pendientes: Array = []
		for i in range(LADO * LADO):
			pendientes.append(i)
		for k in range(4 + rng.randi() % 3):
			var j := rng.randi() % pendientes.size()
			_invertir_con_vecinos(pendientes[j])
			pendientes.remove_at(j)
		if not _todos_encendidos():
			break
	if _todos_encendidos():
		_invertir_con_vecinos(4)      # por si acaso: el centro cambia a 5 cristales


func _invertir_con_vecinos(i: int) -> void:
	var f := floori(float(i) / float(LADO))
	var c := i % LADO
	_estado[i] = not _estado[i]
	if f > 0:
		_estado[i - LADO] = not _estado[i - LADO]
	if f < LADO - 1:
		_estado[i + LADO] = not _estado[i + LADO]
	if c > 0:
		_estado[i - 1] = not _estado[i - 1]
	if c < LADO - 1:
		_estado[i + 1] = not _estado[i + 1]


func _todos_encendidos() -> bool:
	for e in _estado:
		if not e:
			return false
	return true


func _tocar(i: int) -> void:
	if resuelto:
		return
	_invertir_con_vecinos(i)
	_toques += 1
	_actualizar_visual()
	if _todos_encendidos():
		_resolver("¡Todos los cristales brillan! La puerta se abre", _cristales[4]["nodo"].position)
		for d in _interacciones:
			d["activo"] = false
		_etiqueta_toques.text = "¡Resuelto en %d toques!" % _toques


func _actualizar_visual() -> void:
	var encendidos := 0
	for i in range(_cristales.size()):
		var cr: Dictionary = _cristales[i]
		var mat: StandardMaterial3D = cr["mat"]
		var punta: Node3D = cr["punta"]
		if _estado[i]:
			encendidos += 1
			mat.albedo_color = Color("#5AE6FF")
			mat.emission = Color("#5AE6FF")
			mat.emission_energy_multiplier = 2.6
			punta.scale = Vector3.ONE
		else:
			mat.albedo_color = Color("#3A4658")
			mat.emission = Color("#1A2A44")
			mat.emission_energy_multiplier = 0.2
			punta.scale = Vector3(0.85, 0.8, 0.85)
	if _luz_sala != null:
		_luz_sala.light_energy = 0.5 + 0.2 * float(encendidos)
	if not resuelto and _etiqueta_toques != null:
		_etiqueta_toques.text = "Cristales: %d / %d   ·   Toques: %d" % [encendidos, LADO * LADO, _toques]
