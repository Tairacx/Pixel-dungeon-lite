extends Node3D
# Sala del jefe (Zona C) como pieza del Level_1: se instancia al final del nivel.
# zona_c.tscn sigue existiendo tal cual para probar la sala sola (F6).
#
# Lo que hace al fusionar la sala con el nivel:
#  1. Conecta al jefe con el Personaje del nivel (en zona_c.tscn eran hermanos).
#  2. perseguidor.gd compara su patrulla contra global_position, o sea que los puntos
#     son del MUNDO. La sala ya no está en el origen, así que se convierten aquí.
#  3. Los avisos de ataque (AnimationPlayer "Ataques") arrancan cuando el héroe entra
#     a la sala; en zona_c.tscn arrancaban solos con autoplay.
#  4. Los avisos ahora SÍ pegan: cuando el aviso termina, si el héroe sigue dentro de
#     la zona roja, pierde vida. Además el jefe hace daño por contacto (nodo Garra).
#  5. Los avisos se visten como las trampas de las salas temáticas (mismos tiempos
#     y daño): mientras la animación los muestra PARPADEAN en rojo, y al caer el
#     golpe arden en naranja: chispas de fuego, columna de géiser, la zona del
#     aviso encendida medio segundo y un flash de luz. Sin sonido.

@export var personaje: Node3D   # si queda vacío se busca el nodo "Personaje" de la escena
@export var danio_barrido := 2
@export var danio_estallido := 2
# Ritmo de los ataques del jefe:
@export var velocidad_ataques := 1.0   # 1 = normal, 0.5 = el doble de lento (avisos incluidos), 0.25 = cuatro veces más lento
@export var pausa_extra := 0.0         # segundos de descanso extra entre una ronda de ataques y la siguiente

# Segundos de la animación "demo" en los que termina cada aviso y cae el golpe.
const T_BARRIDO := 1.8
const T_ESTALLIDO := 6.2
const LARGO_CICLO := 9.0     # segundos que dura la animación "demo" en la escena
const RADIO_JUGADOR := 0.35   # m: mitad del ancho de la cápsula del héroe

# VFX de las zonas rojas: solo el look, las reglas de daño quedan intactas.
const HZ_PARPADEO := 9.0                         # Hz del pulso rojo durante el aviso
const T_ARDIENDO := 0.5                          # s que dura la fase activa naranja
const COLOR_AVISO := Color(0.839, 0.227, 0.227)  # rojo translúcido original del aviso
const COLOR_FUEGO := Color(1.0, 0.42, 0.12)     # naranja del impacto

@onready var jefe: CharacterBody3D = $JefePerseguidor/Perseguidor
@onready var ataques: AnimationPlayer = $Ataques
@onready var zona: Area3D = $ZonaJefe
@onready var aviso_barrido: MeshInstance3D = $AvisoBarrido
@onready var aviso_estallido: MeshInstance3D = $AvisoEstallido

var _antes := 0.0
var _jefe_muerto := false
var _mat_barrido: StandardMaterial3D    # copia propia del material del aviso (parpadeo)
var _mat_estallido: StandardMaterial3D
var _impactos: Node3D                   # chispas, columnas y zonas que arden
var _luz_flash: OmniLight3D             # flash naranja del momento del golpe
var _tween_flash: Tween
var _ardiendo_barrido := 0.0            # s que le queda de fase activa a cada aviso
var _ardiendo_estallido := 0.0
var _fase_parpadeo := 0.0


func _ready() -> void:
	# Material propio por aviso: el .tscn comparte un sub_resource entre los dos meshes
	# y no hay que mutarlo (parpadeo y emisión son por instancia).
	_mat_barrido = (aviso_barrido.material_override as StandardMaterial3D).duplicate()
	_mat_barrido.emission_enabled = true
	aviso_barrido.material_override = _mat_barrido
	_mat_estallido = (aviso_estallido.material_override as StandardMaterial3D).duplicate()
	_mat_estallido.emission_enabled = true
	aviso_estallido.material_override = _mat_estallido

	# Los efectos de impacto viven acá: cada uno se libera solo al terminar y todo
	# desaparece con la escena al recargar (o al morir el jefe, en _on_jefe_murio).
	_impactos = Node3D.new()
	_impactos.name = "Impactos"
	add_child(_impactos)

	# Flash compartido de los golpes: salta a energía 5-6 y baja con un tween. Va
	# aparte de las luces rojas del aviso, que las sigue animando el AnimationPlayer.
	_luz_flash = OmniLight3D.new()
	_luz_flash.name = "LuzFlash"
	_luz_flash.light_color = COLOR_FUEGO
	_luz_flash.light_energy = 0.0
	_luz_flash.omni_range = 6.5
	_luz_flash.omni_attenuation = 2.0
	_luz_flash.visible = false
	add_child(_luz_flash)

	ataques.speed_scale = velocidad_ataques
	ataques.get_animation("demo").length = LARGO_CICLO + pausa_extra
	if personaje == null:
		personaje = get_tree().current_scene.get_node_or_null("Personaje")
	if personaje == null:
		push_warning("SalaJefe: no encontré al Personaje; el jefe queda quieto.")
		jefe.set_physics_process(false)
		return

	jefe.objetivo = personaje

	var puntos_mundo: Array[Vector3] = []
	for p in jefe.puntos:
		puntos_mundo.append(to_global(p))
	jefe.puntos = puntos_mundo

	zona.body_entered.connect(_on_entra)
	if jefe.has_signal("murio"):
		jefe.murio.connect(_on_jefe_murio)


func _on_entra(cuerpo: Node3D) -> void:
	if cuerpo == personaje and not ataques.is_playing() and not _jefe_muerto:
		_antes = 0.0
		ataques.play("demo")


# Jefe vencido: se apagan los ataques, los avisos, su luz roja y los VFX de golpe.
func _on_jefe_murio() -> void:
	_jefe_muerto = true
	ataques.stop()
	for nodo in [$AvisoBarrido, $AvisoEstallido]:
		nodo.visible = false
	for luz in [$LuzAvisoBarrido, $LuzAvisoEstallido]:
		luz.light_energy = 0.0
	$JefePerseguidor/LuzReyEsqueleto.visible = false
	# Fuera también el flash y cualquier efecto de impacto que quede vivo.
	if _tween_flash != null and _tween_flash.is_valid():
		_tween_flash.kill()
	_apagar_flash()
	for hijo in _impactos.get_children():
		hijo.queue_free()


func _physics_process(delta: float) -> void:
	if personaje == null or not ataques.is_playing():
		return
	var ahora := ataques.current_animation_position
	if _antes < T_BARRIDO and ahora >= T_BARRIDO:
		_golpe_barrido()
	if _antes < T_ESTALLIDO and ahora >= T_ESTALLIDO:
		_golpe_estallido()
	_antes = ahora

	# Fase de AVISO (mesh visible): el rojo parpadea como los discos de las
	# trampas. Fase ACTIVA: medio segundo de naranja encendido antes del ciclo.
	_fase_parpadeo = fmod(_fase_parpadeo + delta * HZ_PARPADEO, 2.0)
	_ardiendo_barrido = maxf(_ardiendo_barrido - delta, 0.0)
	_ardiendo_estallido = maxf(_ardiendo_estallido - delta, 0.0)
	if _ardiendo_barrido > 0.0:
		_arder(_mat_barrido)
	elif aviso_barrido.visible:
		_parpadear(_mat_barrido)
	if _ardiendo_estallido > 0.0:
		_arder(_mat_estallido)
	elif aviso_estallido.visible:
		_parpadear(_mat_estallido)


# Pulso encendido/apagado del rojo mientras dura el aviso (~9 Hz, como los
# discos rojos de las trampas de sala_tematica, que parpadean).
func _parpadear(mat: StandardMaterial3D) -> void:
	if _fase_parpadeo < 1.15:
		mat.albedo_color = Color(COLOR_AVISO, 0.85)
		mat.emission = COLOR_AVISO
		mat.emission_energy_multiplier = 1.8
	else:
		mat.albedo_color = Color(COLOR_AVISO, 0.30)
		mat.emission_energy_multiplier = 0.0


# Fase ACTIVA: el aviso pasa de rojo translúcido a naranja brillante.
func _arder(mat: StandardMaterial3D) -> void:
	mat.albedo_color = Color(COLOR_FUEGO, 0.90)
	mat.emission = COLOR_FUEGO
	mat.emission_energy_multiplier = 2.8


# Los ataques de área solo lastiman dentro de la sala (radio claro): si el héroe
# se quedó del otro lado de la puerta, la animación sigue pero no le llega el golpe.
func _dentro_de_la_sala() -> bool:
	return personaje != null and zona.overlaps_body(personaje)


# El aviso del barrido es una franja (BoxMesh) en el piso.
func _golpe_barrido() -> void:
	_ardiendo_barrido = T_ARDIENDO
	_impacto_barrido()
	if not _dentro_de_la_sala():
		return
	var tam: Vector3 = (aviso_barrido.mesh as BoxMesh).size
	var p := to_local(personaje.global_position) - aviso_barrido.position
	if absf(p.x) <= tam.x * 0.5 + RADIO_JUGADOR and absf(p.z) <= tam.z * 0.5 + RADIO_JUGADOR:
		_danar(danio_barrido, aviso_barrido.global_position)


# El aviso del estallido es un círculo (CylinderMesh) en el piso.
func _golpe_estallido() -> void:
	_ardiendo_estallido = T_ARDIENDO
	_impacto_estallido()
	if not _dentro_de_la_sala():
		return
	var radio: float = (aviso_estallido.mesh as CylinderMesh).top_radius
	var p := to_local(personaje.global_position) - aviso_estallido.position
	if Vector2(p.x, p.z).length() <= radio + RADIO_JUGADOR:
		_danar(danio_estallido, aviso_estallido.global_position)


func _danar(cantidad: int, desde: Vector3) -> void:
	var salud = personaje.get_node_or_null("Salud")
	if salud != null:
		salud.recibir_danio(cantidad, desde)


# ---------------------------------------------------------------------------
# Efectos de impacto tipo fuego (CPUParticles3D: seguro en GL Compatibility)
# ---------------------------------------------------------------------------

# Golpe del barrido: chispas repartidas a lo largo de la franja (3 bocados que
# cubren los 8 m), la franja ardiendo medio segundo y el flash de luz.
func _impacto_barrido() -> void:
	var base := aviso_barrido.position + Vector3(0, 0.06, 0)
	var largo: float = (aviso_barrido.mesh as BoxMesh).size.z
	for i in range(3):
		var z := -largo / 2.0 + (float(i) + 0.5) * (largo / 3.0)
		var color := Color("#FF8A1F") if i % 2 == 0 else Color("#FF4A1A")
		_chispas(base + Vector3(0, 0, z), Vector3(0.6, 0.05, largo / 6.0), 0.0, 22, 3.4, 0.55, color)
	_zona_ardiendo(aviso_barrido)
	_flash(aviso_barrido.global_position + Vector3(0, 0.9, 0), 5.0, 6.5)


# Golpe del estallido: burst radial desde el círculo, columna de fuego central
# tipo géiser de sala_lava, el disco ardiendo y el flash de luz.
func _impacto_estallido() -> void:
	var base := aviso_estallido.position + Vector3(0, 0.06, 0)
	var radio: float = (aviso_estallido.mesh as CylinderMesh).top_radius
	_chispas(base, Vector3.ZERO, radio, 80, 3.0, 0.6, Color("#FF8A1F"))
	_chispas(base, Vector3(0.15, 0.05, 0.15), 0.0, 24, 4.2, 0.5, Color("#FFC23A"))
	_columna_fuego(base, radio * 0.4, 2.0)
	_zona_ardiendo(aviso_estallido)
	_flash(aviso_estallido.global_position + Vector3(0, 1.1, 0), 5.5, 6.0)


# Chispas de fuego de un solo disparo. Con "caja" emiten repartidas en una caja
# (a lo largo de la franja del barrido); con "radio" estallan desde una esfera.
func _chispas(pos: Vector3, caja: Vector3, radio: float, cantidad: int, vel: float,
		vida: float, color: Color) -> void:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = cantidad
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = vida
	p.direction = Vector3.UP
	p.spread = 40.0 if caja != Vector3.ZERO else 75.0
	if caja != Vector3.ZERO:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = caja
	else:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = radio
	p.initial_velocity_min = vel * 0.5
	p.initial_velocity_max = vel
	p.gravity = Vector3(0, 2.2, 0)   # el fuego tiende a subir
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.4
	var esfera := SphereMesh.new()
	esfera.radius = 0.045
	esfera.height = 0.09
	esfera.radial_segments = 4
	esfera.rings = 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	esfera.material = mat
	p.mesh = esfera
	_impactos.add_child(p)
	p.emitting = true
	# Autolimpieza: cuando muere la última chispa, fuera el nodo.
	get_tree().create_timer(vida + 0.15).timeout.connect(_liberar.bind(p))


# Columna de fuego central (como el géiser de las trampas "fuego" de sala_lava).
func _columna_fuego(pos: Vector3, radio: float, alto: float) -> void:
	var col := CylinderMesh.new()
	col.top_radius = radio * 0.3
	col.bottom_radius = radio
	col.height = alto
	col.radial_segments = 8
	col.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#FF8A1F")
	mat.emission_enabled = true
	mat.emission = Color("#FF7A1A")
	mat.emission_energy_multiplier = 3.0
	var mi := MeshInstance3D.new()
	mi.mesh = col
	mi.material_override = mat
	mi.position = pos + Vector3(0, alto * 0.5, 0)
	_impactos.add_child(mi)
	var t := create_tween()
	t.tween_property(mat, "emission_energy_multiplier", 0.0, T_ARDIENDO) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_callback(_liberar.bind(mi))


# La zona del aviso queda encendida en naranja medio segundo (la "fase activa"),
# en una copia propia: así no hay que pelear con el AnimationPlayer por la
# visibilidad del aviso original.
func _zona_ardiendo(aviso: MeshInstance3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(COLOR_FUEGO, 0.90)
	mat.emission_enabled = true
	mat.emission = COLOR_FUEGO
	mat.emission_energy_multiplier = 2.5
	var mi := MeshInstance3D.new()
	mi.mesh = aviso.mesh          # misma geometría del aviso, otro material
	mi.material_override = mat
	mi.position = aviso.position + Vector3(0, 0.012, 0)   # un pelo más arriba
	mi.rotation = aviso.rotation
	_impactos.add_child(mi)
	var t := create_tween()
	t.tween_property(mat, "emission_energy_multiplier", 0.0, T_ARDIENDO) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(mat, "albedo_color", Color(COLOR_FUEGO, 0.0), T_ARDIENDO)
	t.tween_callback(_liberar.bind(mi))


# Flash naranja en el punto del golpe: energía alta (4-6) y vuelta a 0 con tween.
func _flash(pos: Vector3, energia: float, alcance: float) -> void:
	if _tween_flash != null and _tween_flash.is_valid():
		_tween_flash.kill()
	_luz_flash.global_position = pos
	_luz_flash.omni_range = alcance
	_luz_flash.light_energy = energia
	_luz_flash.visible = true
	_tween_flash = create_tween()
	_tween_flash.tween_property(_luz_flash, "light_energy", 0.0, T_ARDIENDO) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween_flash.tween_callback(_apagar_flash)


func _apagar_flash() -> void:
	if _luz_flash != null:
		_luz_flash.light_energy = 0.0
		_luz_flash.visible = false


# Libera un nodo de impacto si todavía vive (puede haberlo limpiado antes el
# _on_jefe_murio o la recarga de la escena).
func _liberar(nodo: Node) -> void:
	if is_instance_valid(nodo):
		nodo.queue_free()
