extends Node3D
# Sala temática: base común de las salas con ambiente propio y puzzle
# (jardín, lava, runas, cristal, cripta). Se pone como script del nodo de la sala
# (SalaNorte, SalaSur...), así que la sala sigue siendo la misma que ve SistemaPuertas.
#
# Lo que da esta base a las salas hijas:
#   - Patrón "plantilla": las hijas solo sobrescriben _construir() (se llama una vez) y,
#     si lo necesitan, _proceso_sala(delta) (se llama cada frame). Nunca sobrescriben _ready()
#     ni _process(), por eso no hay que acordarse de llamar a super().
#   - Puzzle: la sala llama _resolver(mensaje) cuando el jugador lo resuelve.
#     SistemaPuertas pregunta puzzle_completo(): la puerta de la SIGUIENTE sala solo se abre
#     cuando se derrotó a todos los esqueletos Y el puzzle está resuelto.
#   - Interacciones con la tecla E (acción "abrir"): _registrar() con un aviso flotante.
#   - Trampas cíclicas (fuego / pinchos), luces que parpadean y partículas.
#   - Cambiar el piso, el color de las antorchas y crear materiales en pixel art.

signal puzzle_resuelto
signal evento(posicion: Vector3)    # SistemaEventos (grupo "disparadores") hace un destello de luz

@export var pista_entrada := ""                          # aviso al entrar a la sala por primera vez
@export var pista_puerta := "Resuelve el puzzle de esta sala"   # lo que dice la puerta sellada

const AVISO_TRAMPA := 0.9      # s que la trampa avisa antes de dañar
const ACTIVA_TRAMPA := 0.8     # s que la trampa está activa

# Lejanía: sin héroe cerca, la sala no procesa (parpadeos, trampas, interacciones).
# Ahorra el _process de las 5 salas cuando el héroe está en otra punta del nivel.
const CERCA_SALA := 28.0   # m: por debajo, la sala procesa
const LEJOS_SALA := 31.0   # m: por encima, se pausa (histéresis para no oscilar)

var resuelto := false

var _jugador: Node3D
var _interacciones: Array = []
var _parpadeantes: Array = []
var _trampas: Array = []
var _tiempo := 0.0
var _aviso_e: Label3D
var _aviso_texto: Label3D
var _entro := false


# ---------------------------------------------------------------------------
# Ciclo de vida (no se sobrescribe en las hijas)
# ---------------------------------------------------------------------------
func _ready() -> void:
	add_to_group("disparadores")      # el destello de luz al resolver el puzzle
	_crear_avisos()
	_crear_zona_entrada()
	_construir()
	_arrancar_vigilancia()


# Timer barato (2 revisiones por segundo): enciende/apaga el _process según la
# distancia plana del héroe al centro de la sala. Con el héroe lejos las trampas
# quedan congeladas en su fase (son funciones del tiempo acumulado acá, no del
# reloj del juego), así que al volver siguen justo donde estaban: nada injusto.
func _arrancar_vigilancia() -> void:
	var t := Timer.new()
	t.wait_time = 0.5
	t.timeout.connect(_vigilar_lejania)
	add_child(t)
	t.start()


func _vigilar_lejania() -> void:
	if _jugador == null or not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("jugador") as Node3D
		if _jugador == null:
			return   # menú o carga: la escena se recarga sola, no hay nada que vigilar
	var d := global_position.distance_to(_jugador.global_position)
	if not is_processing() and d < CERCA_SALA:
		set_process(true)
	elif is_processing() and d > LEJOS_SALA:
		set_process(false)


func _process(delta: float) -> void:
	_tiempo += delta
	if _jugador == null or not is_instance_valid(_jugador):
		_jugador = get_tree().get_first_node_in_group("jugador") as Node3D
	for p in _parpadeantes:
		var luz: Light3D = p[0]
		if is_instance_valid(luz):
			luz.light_energy = p[1] * (1.0 + p[2] * sin(_tiempo * (5.0 + p[3]) + p[3] * 7.0))
	_actualizar_trampas()
	_proceso_sala(delta)
	_actualizar_interaccion()


# Las hijas sobrescriben estas dos.
func _construir() -> void:
	pass


func _proceso_sala(_delta: float) -> void:
	pass


# ---------------------------------------------------------------------------
# Puzzle
# ---------------------------------------------------------------------------
# La consulta SistemaPuertas.
func puzzle_completo() -> bool:
	return resuelto


func _resolver(mensaje: String, donde := Vector3.ZERO) -> void:
	if resuelto:
		return
	resuelto = true
	puzzle_resuelto.emit()
	evento.emit(global_position + donde + Vector3(0, 0.5, 0))
	_avisar(mensaje)


func _avisar(texto: String, segundos := 10.0) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_aviso"):
		hud.mostrar_aviso(texto, segundos)


func _crear_zona_entrada() -> void:
	var zona := Area3D.new()
	zona.collision_layer = 0
	zona.collision_mask = 8
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(11.0, 3.0, 11.0)
	forma.shape = caja
	forma.position = Vector3(0, 1.5, 0)
	zona.add_child(forma)
	add_child(zona)
	zona.body_entered.connect(_on_entra_jugador)


func _on_entra_jugador(cuerpo: Node3D) -> void:
	if _entro or not cuerpo.is_in_group("jugador"):
		return
	_entro = true
	if pista_entrada != "":
		_avisar(pista_entrada)


# ---------------------------------------------------------------------------
# Interacción con la tecla E
# ---------------------------------------------------------------------------
# Devuelve el diccionario de la interacción: se puede cambiar d["activo"], d["texto"], d["radio"].
func _registrar(nodo: Node3D, radio: float, texto: String, accion: Callable, altura := 1.3) -> Dictionary:
	var d := {"nodo": nodo, "radio": radio, "texto": texto, "accion": accion,
		"activo": true, "altura": altura}
	_interacciones.append(d)
	return d


func _crear_avisos() -> void:
	_aviso_e = _etiqueta("E", 64, Color(1.0, 0.85, 0.3))
	_aviso_texto = _etiqueta("", 32, Color(1.0, 0.96, 0.85))


func _etiqueta(texto: String, tam_fuente: int, color: Color) -> Label3D:
	var e := Label3D.new()
	e.text = texto
	e.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	e.no_depth_test = true
	e.font_size = tam_fuente
	e.pixel_size = 0.01
	e.modulate = color
	e.outline_size = 12
	e.outline_modulate = Color(0.1, 0.08, 0.05)
	e.visible = false
	add_child(e)
	return e


func _actualizar_interaccion() -> void:
	var mejor = null
	var mejor_dist := 1000000.0
	if _jugador != null and not resuelto_por_muerte():
		var pj := _jugador.global_position
		for d in _interacciones:
			if not d["activo"]:
				continue
			var n: Node3D = d["nodo"]
			var dist := Vector2(pj.x - n.global_position.x, pj.z - n.global_position.z).length()
			if dist <= d["radio"] and dist < mejor_dist:
				mejor = d
				mejor_dist = dist
	if mejor == null:
		_aviso_e.visible = false
		_aviso_texto.visible = false
		return
	var nodo: Node3D = mejor["nodo"]
	var base := nodo.global_position + Vector3(0, mejor["altura"], 0)
	_aviso_e.global_position = base + Vector3(0, 0.37, 0)
	_aviso_texto.global_position = base
	_aviso_texto.text = mejor["texto"]
	_aviso_e.visible = true
	_aviso_texto.visible = true
	if Input.is_action_just_pressed("abrir"):
		var accion: Callable = mejor["accion"]
		accion.call()


# Un héroe muerto no interactúa.
func resuelto_por_muerte() -> bool:
	if _jugador == null:
		return true
	var salud := _jugador.get_node_or_null("Salud")
	return salud != null and salud.muerto


# ---------------------------------------------------------------------------
# Trampas cíclicas: reposo -> aviso (parpadea) -> activa (daña 1 corazón)
# tipo = "fuego" (géiser de magma) o "pinchos"
# ---------------------------------------------------------------------------
func _crear_trampa(pos: Vector3, radio: float, periodo: float, fase: float, tipo: String) -> void:
	var raiz := Node3D.new()
	raiz.position = pos
	add_child(raiz)

	var aviso_mat := _material(Color("#FF3A1A"), 2.0)
	aviso_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aviso_mat.albedo_color = Color(1.0, 0.23, 0.1, 0.6)
	var disco := CylinderMesh.new()
	disco.top_radius = radio
	disco.bottom_radius = radio
	disco.height = 0.03
	disco.radial_segments = 16
	disco.rings = 1
	var aviso := _malla(raiz, disco, Vector3(0, 0.05, 0), aviso_mat)
	aviso.visible = false

	var activo := Node3D.new()
	raiz.add_child(activo)
	activo.visible = false
	if tipo == "fuego":
		var col := CylinderMesh.new()
		col.top_radius = radio * 0.3
		col.bottom_radius = radio * 0.85
		col.height = 2.2
		col.radial_segments = 8
		col.rings = 1
		_malla(activo, col, Vector3(0, 1.1, 0), _material(Color("#FF8A1F"), 3.0))
		_luz(activo, Vector3(0, 1.2, 0), Color("#FF7A1A"), 3.0, 5.0)
	else:
		var pincho := CylinderMesh.new()
		pincho.top_radius = 0.0
		pincho.bottom_radius = 0.12
		pincho.height = 0.7
		pincho.radial_segments = 4
		pincho.rings = 1
		var mat := _material(Color("#D9D4C0"), 0.0, 0.5)
		_malla(activo, pincho, Vector3.ZERO, mat)
		for i in range(6):
			var ang := float(i) / 6.0 * TAU
			_malla(activo, pincho, Vector3(cos(ang), 0, sin(ang)) * radio * 0.6, mat)
	_trampas.append({"raiz": raiz, "radio": radio, "periodo": periodo, "fase": fase,
		"tipo": tipo, "aviso": aviso, "activo": activo, "estado": 0})


func _actualizar_trampas() -> void:
	for t in _trampas:
		var ciclo: float = fmod(_tiempo + t["fase"], t["periodo"])
		var estado := 0
		if ciclo < AVISO_TRAMPA:
			estado = 1
		elif ciclo < AVISO_TRAMPA + ACTIVA_TRAMPA:
			estado = 2
		t["estado"] = estado
		var aviso: Node3D = t["aviso"]
		aviso.visible = estado == 1 and int(_tiempo * 10.0) % 2 == 0
		var activo: Node3D = t["activo"]
		if t["tipo"] == "fuego":
			activo.visible = estado == 2
		else:
			activo.visible = estado != 0
			activo.position.y = -0.25 if estado == 1 else 0.3
		if estado == 2:
			var raiz: Node3D = t["raiz"]
			_danar_cerca(raiz.global_position, t["radio"], 1.0)


# Quita vida al héroe si está a menos de "radio" (en el plano) de "centro".
func _danar_cerca(centro: Vector3, radio: float, danio: float) -> void:
	if _jugador == null:
		return
	var pj := _jugador.global_position
	if Vector2(pj.x - centro.x, pj.z - centro.z).length() > radio:
		return
	var salud := _jugador.get_node_or_null("Salud")
	if salud != null:
		salud.recibir_danio(danio, centro)


# ---------------------------------------------------------------------------
# Constructores de piezas
# ---------------------------------------------------------------------------
func _material(color: Color, emision := 0.0, rugosidad := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rugosidad
	if emision > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emision
	return m


# Material con textura pixel art generada por código (se repite en el mundo, sin suavizar).
func _material_pixel(textura: Texture2D, escala := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = textura
	m.roughness = 0.95
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(escala, escala, escala)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return m


# Textura de ruido en pixel art: color base con variación, manchas opcionales y losas opcionales.
func _textura_pixel(base: Color, variacion: float, semilla: int, mancha := Color(0, 0, 0, 0),
		prob_mancha := 0.0, losas := false) -> ImageTexture:
	var tam := 16
	var img := Image.create(tam, tam, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	for y in range(tam):
		for x in range(tam):
			var v := rng.randf_range(-variacion, variacion)
			var c := Color(clampf(base.r + v, 0.0, 1.0), clampf(base.g + v, 0.0, 1.0),
				clampf(base.b + v, 0.0, 1.0), 1.0)
			if prob_mancha > 0.0 and rng.randf() < prob_mancha:
				c = Color(mancha.r, mancha.g, mancha.b, 1.0)
			if losas and (x % 8 == 0 or y % 8 == 0):
				c = c.darkened(0.45)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _malla(padre: Node, malla: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malla
	mi.position = pos
	mi.material_override = mat
	padre.add_child(mi)
	return mi


func _caja(padre: Node, tam: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = tam
	return _malla(padre, b, pos, mat)


func _esfera(padre: Node, radio: float, pos: Vector3, mat: Material, aplastada := 1.0) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radio
	s.height = radio * 2.0 * aplastada
	s.radial_segments = 10
	s.rings = 5
	return _malla(padre, s, pos, mat)


# Cilindro o cono: top_radius = 0 da un cono.
func _cilindro(padre: Node, r_abajo: float, r_arriba: float, alto: float, pos: Vector3,
		mat: Material, lados := 8) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r_abajo
	c.top_radius = r_arriba
	c.height = alto
	c.radial_segments = lados
	c.rings = 1
	return _malla(padre, c, pos, mat)


# Cuerpo sólido (malla + colisión de caja). Bloquea al héroe, a los enemigos y a la espada.
func _bloque_solido(padre: Node, tam: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var cuerpo := StaticBody3D.new()
	cuerpo.position = pos
	padre.add_child(cuerpo)
	var cs := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tam
	cs.shape = forma
	cuerpo.add_child(cs)
	_caja(cuerpo, tam, Vector3.ZERO, mat)
	return cuerpo


# Columna sólida redonda (colisión de cilindro) con la malla que le pases ya armada en "visual".
func _colision_cilindro(padre: Node, radio: float, alto: float, pos: Vector3) -> StaticBody3D:
	var cuerpo := StaticBody3D.new()
	cuerpo.position = pos
	padre.add_child(cuerpo)
	var cs := CollisionShape3D.new()
	var forma := CylinderShape3D.new()
	forma.radius = radio
	forma.height = alto
	cs.shape = forma
	cs.position = Vector3(0, alto / 2.0, 0)
	cuerpo.add_child(cs)
	return cuerpo


func _luz(padre: Node, pos: Vector3, color: Color, energia: float, alcance: float,
		parpadeo := 0.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energia
	l.omni_range = alcance
	l.omni_attenuation = 2.0
	padre.add_child(l)
	if parpadeo > 0.0:
		_parpadeantes.append([l, energia, parpadeo, float(_parpadeantes.size()) * 1.7 + 0.5])
	return l


# Partículas sin sombra (luciérnagas, brasas, copos): suben o flotan dentro de una caja.
func _particulas(padre: Node, pos: Vector3, color: Color, cantidad: int, caja: Vector3,
		vel: float, vida: float, tam: float, gravedad := Vector3.ZERO) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = cantidad
	p.lifetime = vida
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = caja
	p.direction = Vector3.UP
	p.spread = 45.0
	p.gravity = gravedad
	p.initial_velocity_min = vel * 0.4
	p.initial_velocity_max = vel
	var esfera := SphereMesh.new()
	esfera.radius = tam
	esfera.height = tam * 2.0
	esfera.radial_segments = 4
	esfera.rings = 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	esfera.material = mat
	p.mesh = esfera
	padre.add_child(p)
	p.emitting = true
	return p


# ---------------------------------------------------------------------------
# Retoques a lo que ya trae la sala en Level_1.tscn
# ---------------------------------------------------------------------------
func _cambiar_piso(mat: Material) -> void:
	var piso := get_node_or_null("Piso/MeshInstance3D") as MeshInstance3D
	if piso != null:
		piso.set_surface_override_material(0, mat)


# Cambia el color de la luz y de la llama de las 4 antorchas de la sala.
func _tintar_antorchas(color_luz: Color, color_llama: Color) -> void:
	var cont := get_node_or_null("Antorchas")
	if cont == null:
		return
	for a in cont.get_children():
		var luz := a.get_node_or_null("Luz") as Light3D
		if luz != null:
			luz.light_color = color_luz
		var fuego := a.get_node_or_null("Fuego") as Sprite3D
		if fuego != null:
			fuego.modulate = color_llama


# Mueve un nodo de la sala (esqueleto, barril, cofre...) si existe.
func _colocar(ruta: String, pos: Vector3) -> void:
	var n := get_node_or_null(ruta) as Node3D
	if n != null:
		n.position = pos


# El decorado viene de una escena (decor_*.tscn) y sus materiales se comparten entre partidas.
# Para poder cambiarlos en el juego (iluminar una runa, enfriar la lava...) se duplica el
# material del primer nodo y se reparte esa copia a todos los nodos de la lista.
func _material_propio(nodos: Array) -> Material:
	var copia: Material = null
	for n in nodos:
		if n is MeshInstance3D and n.material_override != null:
			if copia == null:
				copia = n.material_override.duplicate()
			n.material_override = copia
	return copia


# Todas las mallas hijas (a cualquier profundidad) de un nodo.
func _mallas_de(raiz: Node) -> Array:
	var lista: Array = []
	if raiz == null:
		return lista
	for h in raiz.find_children("*", "MeshInstance3D", true, false):
		lista.append(h)
	return lista
