extends Node
# Sistema de puertas: todas empiezan cerradas.
# Cada puerta se abre SOLO cuando el héroe derrota a TODOS los esqueletos de la sala que tiene
# asignada en "sala_requerida" y resuelve su puzzle (si la sala implementa puzzle_completo()).
#
# Presentación: el HUD gestiona la flecha guía (objetivo_camara / objetivo_sellado / parpadeo_flecha)
# y los avisos cortos (mostrar_aviso). La flecha señala la ÚLTIMA puerta que se abrió durante
# duracion_flecha_ms y, cuando ya no queda ninguna cerrada, apunta al jefe para siempre.

@export var mensaje_jefe := "¡Se abrió la puerta del Rey Esqueleto!"
@export var duracion_flecha_ms := 50000   # ms (50 s): cuánto señala la flecha a la puerta recién abierta

var _puertas: Array = []
var _sala_de := {}          # puerta -> sala que hay que despejar
var _restantes := {}        # sala -> cuántos esqueletos vivos le quedan
var _ultimo_bloqueo := -10.0
var _ultima_abierta: Node = null   # última puerta abierta: la señala la flecha
var _t_apertura := 0               # marca de tiempo (ms) de esa apertura
var _aviso_jefe_dado := false      # el aviso de la puerta del jefe se da una sola vez
var _flecha_apagada_para: Node = null   # puerta cuya sala destino ya se visitó
var _jugador: Node3D = null


func _ready() -> void:
	call_deferred("_iniciar") # espera a que existan todas las puertas y enemigos


func _iniciar() -> void:
	_puertas = get_tree().get_nodes_in_group("puertas")
	_puertas.sort_custom(func(a, b): return a.orden < b.orden)
	var esqueletos := get_tree().get_nodes_in_group("esqueletos")

	for p in _puertas:
		var sala = p.get_node_or_null(p.sala_requerida)
		if sala == null:
			push_warning("SistemaPuertas: " + p.name + " no tiene 'sala_requerida'; no se abrirá nunca.")
			continue
		_sala_de[p] = sala
		if not _restantes.has(sala):
			var vivos := 0
			for e in esqueletos:
				if sala.is_ancestor_of(e):
					vivos += 1
			_restantes[sala] = vivos
		if not p.bloqueada.is_connected(_on_bloqueada):
			p.bloqueada.connect(_on_bloqueada.bind(p))
		if sala.has_signal("puzzle_resuelto") and not sala.puzzle_resuelto.is_connected(_on_puzzle):
			sala.puzzle_resuelto.connect(_on_puzzle)

	for e in esqueletos:
		if not e.murio.is_connected(_on_murio):
			e.murio.connect(_on_murio.bind(e))

	_revisar() # por si alguna sala empieza sin esqueletos ni puzzle pendiente
	print("SistemaPuertas: ", _puertas.size(), " puertas, ", esqueletos.size(), " esqueletos")
	_mensaje_inicial()


# Aviso de bienvenida (15 s en el HUD): cómo empezar y el primer objetivo real.
func _mensaje_inicial() -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud == null or not hud.has_method("mostrar_aviso"):
		return
	var texto := "Explora la mazmorra y derrota esqueletos"
	if not _puertas.is_empty() and _sala_de.has(_puertas[0]):
		var n: int = _restantes[_sala_de[_puertas[0]]]
		if n > 0:
			texto = "Haz clic para atacar · derrota a los %d esqueletos" % n
	hud.mostrar_aviso(texto, 15.0)


# Nodo al que debe apuntar la flecha del HUD:
#   1) la última puerta que se abrió, durante duracion_flecha_ms;
#   2) si ya no queda NINGUNA puerta cerrada, el jefe (para siempre);
#   3) en cualquier otro caso, null (sin flecha).
func objetivo_camara() -> Node:
	if _ultima_abierta != null and is_instance_valid(_ultima_abierta) \
			and Time.get_ticks_msec() - _t_apertura < duracion_flecha_ms:
		# Si el héroe ya entró a la sala a la que apunta, la flecha se apaga
		# para esa puerta (no vuelve a salir aunque el jugador se aleje).
		if _flecha_apagada_para == _ultima_abierta:
			return null
		if _jugador == null or not is_instance_valid(_jugador):
			_jugador = get_tree().get_first_node_in_group("jugador") as Node3D
		if _jugador != null and _en_sala_destino(_ultima_abierta):
			_flecha_apagada_para = _ultima_abierta
			return null
		return _ultima_abierta
	if _quedan_cerradas() == 0:
		var jefe := get_tree().get_first_node_in_group("jefe") as Node3D
		# En la sala del jefe ya no hace falta flecha: la barra del jefe guía.
		if jefe != null:
			if _jugador == null or not is_instance_valid(_jugador):
				_jugador = get_tree().get_first_node_in_group("jugador") as Node3D
			if _jugador != null and _jugador.global_position.distance_to(jefe.global_position) < 9.0:
				return null
		return jefe
	return null


# La sala a la que lleva la puerta: la sala más cercana a ella que no es su
# sala de origen (la puerta queda en el pasillo entre las dos).
func _sala_destino(p: Node) -> Node3D:
	var mazmorra := get_tree().current_scene.get_node_or_null("Mazmorra") if get_tree().current_scene else null
	if mazmorra == null:
		return null
	var origen: Node = _sala_de.get(p)
	var mejor: Node3D = null
	var mejor_d := INF
	for hijo in mazmorra.get_children():
		if not (hijo is Node3D) or not str(hijo.name).begins_with("Sala"):
			continue
		if hijo == origen:
			continue
		var d: float = (hijo as Node3D).global_position.distance_to(p.global_position)
		if d < mejor_d:
			mejor_d = d
			mejor = hijo
	return mejor


# ¿El héroe está dentro de la sala a la que lleva esa puerta?
func _en_sala_destino(p: Node) -> bool:
	var destino := _sala_destino(p)
	if destino == null or _jugador == null:
		return false
	return _jugador.global_position.distance_to(destino.global_position) <= 6.5


# Cuántas puertas siguen cerradas.
func _quedan_cerradas() -> int:
	var n := 0
	for p in _puertas:
		if is_instance_valid(p) and p.cerrada:
			n += 1
	return n


# true si la puerta objetivo sigue bloqueada (por esqueletos vivos o por puzzle sin
# resolver). Una puerta YA ABIERTA (o el jefe) no es peligro: la flecha va en crema.
func objetivo_sellado() -> bool:
	var p := objetivo_camara()
	if p == null or not _sala_de.has(p) or not p.cerrada:
		return false
	var sala: Node = _sala_de[p]
	return _restantes[sala] > 0 or not _puzzle_ok(sala)


func _on_murio(esqueleto: Node) -> void:
	for sala in _restantes.keys():
		if sala.is_ancestor_of(esqueleto):
			_restantes[sala] = maxi(_restantes[sala] - 1, 0)
	_revisar()


func _on_puzzle() -> void:
	_revisar()


# ¿La sala no tiene puzzle, o ya está resuelto?
func _puzzle_ok(sala: Node) -> bool:
	if sala.has_method("puzzle_completo"):
		return sala.puzzle_completo()
	return true


func _pista(sala: Node) -> String:
	var pista = sala.get("pista_puerta")
	return str(pista) if pista != null and str(pista) != "" else "resuelve el puzzle de la sala"


# Abre las puertas cuya sala ya no tiene esqueletos vivos y cuyo puzzle está resuelto.
# Registra la última abierta (para la flecha) y avisa una sola vez cuando se abre
# la puerta final, la del jefe.
func _revisar() -> void:
	for p in _puertas:
		if not is_instance_valid(p) or not p.cerrada or not _sala_de.has(p):
			continue
		var sala: Node = _sala_de[p]
		if _restantes[sala] <= 0 and _puzzle_ok(sala):
			p.abrir()
			_ultima_abierta = p
			_t_apertura = Time.get_ticks_msec()
			_flecha_apagada_para = null   # puerta nueva: la flecha vuelve a guiar
			if not _aviso_jefe_dado and _quedan_cerradas() == 0:
				_aviso_jefe_dado = true
				var hud := get_tree().get_first_node_in_group("hud")
				if hud != null and hud.has_method("mostrar_aviso"):
					hud.mostrar_aviso(mensaje_jefe)


# El héroe chocó con una puerta sellada. Avisamos con throttle de 3 s y pedimos parpadeo al HUD.
func _on_bloqueada(p: Node) -> void:
	var ahora := Time.get_ticks_msec() / 1000.0
	if ahora - _ultimo_bloqueo < 3.0:
		return
	_ultimo_bloqueo = ahora

	var hud := get_tree().get_first_node_in_group("hud")
	if hud == null:
		return

	if hud.has_method("parpadeo_flecha"):
		hud.parpadeo_flecha()

	if not _sala_de.has(p) or not hud.has_method("mostrar_aviso"):
		return

	var sala: Node = _sala_de[p]
	var faltan: int = _restantes[sala]
	var puzzle_pendiente := not _puzzle_ok(sala)

	if faltan <= 0:
		if puzzle_pendiente:
			hud.mostrar_aviso("Puerta sellada: " + _pista(sala))
		return

	var texto: String = ("Falta 1 esqueleto en " if faltan == 1 else "Faltan %d esqueletos en " % faltan) + p.nombre_requisito
	if puzzle_pendiente:
		texto += " y " + _pista(sala)
	hud.mostrar_aviso(texto)
