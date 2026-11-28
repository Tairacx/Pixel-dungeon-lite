extends Node
# Sistema de puertas: todas empiezan cerradas.
# Cada puerta se abre SOLO cuando el héroe derrota a TODOS los esqueletos de la sala que tiene
# asignada en "sala_requerida". Las salas se encadenan, así que las puertas se abren una tras otra
# y la última en abrirse es la del jefe.
#
<<<<<<< HEAD
# Salas con puzzle (sala_tematica.gd): además de los esqueletos, la sala tiene que tener
# su puzzle resuelto. Una sala sin el método puzzle_completo() solo pide los esqueletos.

@export var mensaje_jefe := "¡Se abrió la puerta del Rey Esqueleto!"
=======
# Presentación: acá ya no se dibuja nada ni se mandan mensajes largos. El HUD tiene una flecha
# guía que apunta a la próxima puerta cerrada (objetivo_camara) y se tiñe de rojo mientras esa
# puerta siga sellada (objetivo_sellado). La lógica de apertura no cambió.
>>>>>>> c1ba2cde05c01647374b9a07bcb8307c75137466

var _puertas: Array = []
var _sala_de := {}        # puerta -> sala que hay que despejar
var _restantes := {}      # sala -> cuántos esqueletos vivos le quedan
var _ultimo_bloqueo := -10.0


func _ready() -> void:
	call_deferred("_iniciar")     # espera a que existan todas las puertas y enemigos


func _iniciar() -> void:
	_puertas = get_tree().get_nodes_in_group("puertas")
	_puertas.sort_custom(func(a, b): return a.orden < b.orden)
	var esqueletos := get_tree().get_nodes_in_group("esqueletos")

	for p in _puertas:
		var sala = p.get_node_or_null(p.sala_requerida)
		if sala == null:
			push_warning("SistemaPuertas: " + p.name + " no tiene 'Sala Requerida'; no se abrirá nunca.")
			continue
		_sala_de[p] = sala
		if not _restantes.has(sala):
			var vivos := 0
			for e in esqueletos:
				if sala.is_ancestor_of(e):
					vivos += 1
			_restantes[sala] = vivos
		p.bloqueada.connect(_on_bloqueada.bind(p))
		if sala.has_signal("puzzle_resuelto") and not sala.puzzle_resuelto.is_connected(_on_puzzle):
			sala.puzzle_resuelto.connect(_on_puzzle)

	for e in esqueletos:
		e.murio.connect(_on_murio.bind(e))

	_revisar()                    # por si alguna sala empieza sin esqueletos
	print("SistemaPuertas: ", _puertas.size(), " puertas, ", esqueletos.size(), " esqueletos")


# Nodo al que debe apuntar la flecha del HUD: la próxima puerta cerrada, en orden
# (aunque siga sellada, así el jugador sabe hacia dónde ir). Si ya no queda ninguna
# cerrada, el jefe. Devuelve null si no hay ninguno de los dos.
func objetivo_camara() -> Node3D:
	for p in _puertas:
		if is_instance_valid(p) and p.cerrada:
			return p
	return get_tree().get_first_node_in_group("jefe") as Node3D


# true si la puerta objetivo todavía pide derrotar esqueletos: la flecha se pinta de rojo.
func objetivo_sellado() -> bool:
	var p := objetivo_camara()
	if p == null or not _sala_de.has(p):
		return false
	return _restantes[_sala_de[p]] > 0


func _on_murio(esqueleto: Node) -> void:
	for sala in _restantes.keys():
		if sala.is_ancestor_of(esqueleto):
			_restantes[sala] = maxi(_restantes[sala] - 1, 0)
	_revisar()


func _on_puzzle() -> void:
	_revisar()
	_actualizar_contador()


# ¿La sala no tiene puzzle, o ya está resuelto?
func _puzzle_ok(sala: Node) -> bool:
	if sala.has_method("puzzle_completo"):
		return sala.puzzle_completo()
	return true


func _pista(sala: Node) -> String:
	var pista = sala.get("pista_puerta")
	return str(pista) if pista != null and str(pista) != "" else "resuelve el puzzle de la sala"


# Abre las puertas cuya sala ya no tiene esqueletos vivos (y cuyo puzzle, si lo hay, está resuelto).
func _revisar() -> void:
	for p in _puertas:
		if p.cerrada and _sala_de.has(p) and _restantes[_sala_de[p]] <= 0 and _puzzle_ok(_sala_de[p]):
			p.abrir()


# El héroe chocó con una puerta sellada. La flecha ya está roja; acá pedimos un
# parpadeo extra y un aviso corto con cuántos esqueletos faltan (con el throttle
# de 3 s para no repetirlo en cada empujón contra la puerta).
func _on_bloqueada(p: Node) -> void:
	var ahora := Time.get_ticks_msec() / 1000.0
	if ahora - _ultimo_bloqueo < 3.0:
		return
<<<<<<< HEAD
	_ultimo_aviso = ahora
	var sala = _sala_de[p]
	var faltan: int = _restantes[sala]
	var puzzle_pendiente := not _puzzle_ok(sala)
	if faltan <= 0:
		_avisar("Puerta sellada: " + _pista(sala))
		return
	var texto: String = "Puerta sellada: derrota a " + str(faltan) + (" esqueleto" if faltan == 1 else " esqueletos") \
		+ " de " + p.nombre_requisito
	if puzzle_pendiente:
		texto += " y resuelve su puzzle"
	_avisar(texto)


func _avisar(texto: String) -> void:
=======
	_ultimo_bloqueo = ahora
>>>>>>> c1ba2cde05c01647374b9a07bcb8307c75137466
	var hud := get_tree().get_first_node_in_group("hud")
	var faltan: int = _restantes[_sala_de[p]] if _sala_de.has(p) else 0
	if hud != null and hud.has_method("mostrar_aviso"):
<<<<<<< HEAD
		hud.mostrar_aviso(texto)


# Contador arriba al centro: puertas abiertas y esqueletos que faltan para la siguiente.
func _crear_contador() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 9
	add_child(capa)
	_etiqueta = Label.new()
	_etiqueta.anchor_left = 0.5
	_etiqueta.anchor_right = 0.5
	_etiqueta.offset_left = -260
	_etiqueta.offset_right = 260
	_etiqueta.offset_top = 14
	_etiqueta.offset_bottom = 70
	_etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_etiqueta.add_theme_font_size_override("font_size", 20)
	_etiqueta.add_theme_color_override("font_color", Color("#E8DCC0"))
	_etiqueta.add_theme_color_override("font_outline_color", Color("#1B1626"))
	_etiqueta.add_theme_constant_override("outline_size", 6)
	capa.add_child(_etiqueta)


func _actualizar_contador() -> void:
	if _etiqueta == null:
		return
	var abiertas := 0
	var siguiente = null
	for p in _puertas:
		if p.cerrada:
			if siguiente == null:
				siguiente = p
		else:
			abiertas += 1
	var texto := "Puertas abiertas  " + str(abiertas) + " / " + str(_puertas.size())
	if siguiente == null:
		texto = "¡Todas las puertas abiertas! Ve por el Rey Esqueleto"
		_etiqueta.add_theme_color_override("font_color", Color("#F2A33A"))
	elif _sala_de.has(siguiente):
		var sala = _sala_de[siguiente]
		var n: int = _restantes[sala]
		if n > 0:
			texto += "\nQuedan " + str(n) + (" esqueleto" if n == 1 else " esqueletos") + " en " + siguiente.nombre_requisito
			if not _puzzle_ok(sala):
				texto += " · puzzle pendiente"
		elif not _puzzle_ok(sala):
			texto += "\nFalta el puzzle: " + _pista(sala)
	_etiqueta.text = texto
=======
		hud.mostrar_aviso("Falta 1 esqueleto" if faltan == 1 else "Faltan %d esqueletos" % faltan)
	if hud != null and hud.has_method("parpadeo_flecha"):
		hud.parpadeo_flecha()
>>>>>>> c1ba2cde05c01647374b9a07bcb8307c75137466
