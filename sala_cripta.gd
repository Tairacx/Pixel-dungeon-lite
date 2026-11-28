extends "res://sala_tematica.gd"
# SALA EXTREMA - CRIPTA DE LOS HUESOS (braseros + trampas de pinchos).
#
# Cuatro braseros apagados, uno en cada rincón. Cada uno se enciende con E y arde solo
# unos segundos (se ve la cuenta atrás sobre el brasero).
# PUZZLE: haz que los 4 estén encendidos A LA VEZ. Hay que correr de brasero en brasero
# antes de que se apague el primero... y esquivar las trampas de pinchos del camino
# (avisan parpadeando en rojo y salen cada pocos segundos).
# Cuando lo logras los braseros quedan encendidos para siempre.

const DURACION := 11.0     # s que arde cada brasero
var _braseros: Array = []       # [{"nodo", "llama", "luz", "etiqueta", "resta"}]


# El DECORADO (braseros, sarcófagos, tumbas, huesos) es la escena editable
# escenas_salas/decor_cripta.tscn, instanciada como "Decorado". Los braseros se buscan por
# nombre: Decorado/Brasero0 .. Brasero3, cada uno con hijos "Llama" y "Luz".
func _construir() -> void:
	pista_entrada = "Cripta: enciende los 4 braseros a la vez (cada uno arde %d s) y cuidado con los pinchos" % int(DURACION)
	pista_puerta = "Enciende los 4 braseros de la cripta a la vez"
	_tintar_antorchas(Color("#7CFFB0"), Color(0.55, 1.0, 0.75))

	for i in range(4):
		var raiz := get_node_or_null("Decorado/Brasero%d" % i) as Node3D
		if raiz == null:
			push_warning("SalaCripta: falta Decorado/Brasero%d; el puzzle se da por resuelto." % i)
			resuelto = true
			return
		var llama := raiz.get_node("Llama") as Node3D
		var luz := raiz.get_node("Luz") as OmniLight3D
		llama.visible = false
		luz.visible = false
		var cuenta := _etiqueta("", 40, Color(1.0, 0.85, 0.5))
		cuenta.position = raiz.position + Vector3(0, 2.3, 0)
		_braseros.append({"nodo": raiz, "llama": llama, "luz": luz, "etiqueta": cuenta, "resta": 0.0})
		_registrar(raiz, 1.4, "Encender", Callable(self, "_encender").bind(i), 1.5)

	# Trampas de pinchos: en el centro y a mitad de camino entre los braseros del norte y del sur.
	_crear_trampa(Vector3(0, 0, 0), 1.25, 3.6, 0.0, "pinchos")
	_crear_trampa(Vector3(0, 0, -3.6), 1.0, 3.6, 1.2, "pinchos")
	_crear_trampa(Vector3(0, 0, 3.6), 1.0, 3.6, 2.4, "pinchos")

	_luz(self, Vector3(0, 2.6, 0), Color("#7CFFB0"), 1.0, 9.0, 0.1)
	# Almas que flotan.
	_particulas(self, Vector3(0, 0.6, 0), Color("#A8FFD0"), 18, Vector3(5.5, 0.5, 5.5),
		0.3, 5.0, 0.04)


func _encender(i: int) -> void:
	if resuelto:
		return
	var b: Dictionary = _braseros[i]
	b["resta"] = DURACION
	_mostrar_brasero(i, true)
	if _cuantos_encendidos() >= 4:
		_completar()


func _mostrar_brasero(i: int, encendido: bool) -> void:
	var b: Dictionary = _braseros[i]
	var llama: Node3D = b["llama"]
	var luz: OmniLight3D = b["luz"]
	var etiqueta: Label3D = b["etiqueta"]
	llama.visible = encendido
	luz.visible = encendido
	etiqueta.visible = encendido and not resuelto


func _cuantos_encendidos() -> int:
	var n := 0
	for b in _braseros:
		if b["resta"] > 0.0:
			n += 1
	return n


func _proceso_sala(delta: float) -> void:
	if resuelto:
		return
	for i in range(_braseros.size()):
		var b: Dictionary = _braseros[i]
		var resta: float = b["resta"]
		if resta <= 0.0:
			continue
		resta -= delta
		b["resta"] = resta
		var etiqueta: Label3D = b["etiqueta"]
		if resta <= 0.0:
			b["resta"] = 0.0
			_mostrar_brasero(i, false)
		else:
			etiqueta.text = "%.1f" % resta
			# Se pone roja cuando queda poco.
			etiqueta.modulate = Color(1.0, 0.35, 0.25) if resta < 3.0 else Color(1.0, 0.85, 0.5)
			var llama: Node3D = b["llama"]
			llama.scale = Vector3.ONE * (0.55 + 0.45 * minf(resta / 4.0, 1.0))


func _completar() -> void:
	for i in range(_braseros.size()):
		var b: Dictionary = _braseros[i]
		b["resta"] = 99999.0
		var llama: Node3D = b["llama"]
		llama.scale = Vector3.ONE
		llama.visible = true
		var luz: OmniLight3D = b["luz"]
		luz.visible = true
		luz.light_color = Color("#7CFFB0")
		var etiqueta: Label3D = b["etiqueta"]
		etiqueta.visible = false
	# Los pinchos se guardan para siempre.
	for t in _trampas:
		t["periodo"] = 100000.0
		t["fase"] = 5000.0
	_resolver("¡Los 4 braseros arden! La cripta queda en calma y la puerta se abre", Vector3.ZERO)
