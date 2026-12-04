extends Node
# Sonidos.gd - SFX además del crepitar de las antorchas (antorcha.tscn):
#   - Slices de espada (2D): golpes 1 y 2, y golpe final del combo.
#   - Hechizo de fuego (3D): disparo a distancia del mago y del Rey Esqueleto.
#   - Impacto y embestida (3D): golpes cuerpo a cuerpo y cargas del pícaro/jefe.
#   - Golpe de área (3D): sismo del tanque y onda del Rey Esqueleto.
#   - Recogida (3D): al recoger el botín de cofres, cajas y barriles.
# Si añades más archivos a sonidos/, dime cuál va en cada parte y lo añado aquí.
#
# El MP3 original traía TRES variaciones de 13,5 s seguidas; se separaron en
# sonidos/hechizo_1.wav .. hechizo_3.wav y cada disparo elige una al azar.

const SLICE_FINAL := "res://sonidos/dragon-studio-sword-slice-2-393845.mp3"
const SLICE_INICIAL := "res://sonidos/dragon-studio-sword-slice-393847.mp3"
const HECHIZOS := [
	"res://sonidos/hechizo_1.wav",
	"res://sonidos/hechizo_2.wav",
	"res://sonidos/hechizo_3.wav",
]
const IMPACTO := "res://sonidos/impacto_esqueleto.wav"
const EMBESTIDA := "res://sonidos/impacto_embestida.wav"
const AREA := "res://sonidos/impacto_area.wav"
const RECOGIDA := "res://sonidos/item_recogida.wav"
const VOCES := 4
const VOCES_3D := 8
const VOCES_IMPACTO := 8

@export_range(0.0, 1.0, 0.05) var volumen := 0.9
@export_range(0.0, 1.0, 0.05) var volumen_hechizo := 0.9
@export_range(0.0, 1.0, 0.05) var volumen_impacto := 0.8
@export_range(0.0, 1.0, 0.05) var volumen_embestida := 0.9
@export_range(0.0, 1.0, 0.05) var volumen_area := 0.85
@export_range(0.0, 1.0, 0.05) var volumen_recogida := 0.85
# Ganancia extra para todos los SFX de este autoload (no afecta a las antorchas).
# Positivo sube el volumen; si distorsiona, bájalo.
@export_range(-18.0, 12.0, 0.5) var ganancia_db := 6.0

var _flujos: Dictionary = {}
var _voces: Array[AudioStreamPlayer] = []
var _voces_3d: Array[AudioStreamPlayer3D] = []
var _voces_impacto: Array[AudioStreamPlayer3D] = []
var _escena_vista: Node = null


# El juego arranca en el menú (ahí no hay Personaje), así que la conexión con la
# espada se hace cuando CAMBIA la escena (menú → nivel, o nivel reiniciado).
# Antes esto era un _process que buscaba la Espada por el árbol cada cuadro.
# OJO: SceneTree no tiene señal "current_scene_changed" en Godot 4.7, así que se
# vigila con un Timer barato: una comparación de referencias cada 0.5 s.
func _ready() -> void:
	var rutas := [SLICE_FINAL, SLICE_INICIAL, IMPACTO, EMBESTIDA, AREA, RECOGIDA]
	rutas.append_array(HECHIZOS)
	for ruta in rutas:
		var flujo = load(ruta)
		if flujo == null:
			push_warning("Sonidos: no se pudo cargar " + ruta)
		else:
			_flujos[ruta] = flujo
	for i in VOCES:
		var p := AudioStreamPlayer.new()
		p.name = "Slice_%02d" % i
		add_child(p)
		_voces.append(p)
	_voces_3d = _crear_pool_3d("Hechizo", VOCES_3D)
	_voces_impacto = _crear_pool_3d("Impacto", VOCES_IMPACTO)
	var t := Timer.new()
	t.wait_time = 0.5
	t.timeout.connect(_vigilar_escena)
	add_child(t)
	t.start()
	# El autoload arranca antes de que exista la escena principal: se revisa diferido.
	call_deferred("_reconectar_espada")


func _vigilar_escena() -> void:
	var arbol := get_tree()
	if arbol == null or arbol.current_scene == _escena_vista:
		return
	_escena_vista = arbol.current_scene
	_reconectar_espada()


# Una búsqueda por cambio de escena (y una al arrancar), cero trabajo por cuadro.
func _reconectar_espada() -> void:
	var arbol := get_tree()
	if arbol == null or arbol.current_scene == null:
		return
	var pj = arbol.current_scene.get_node_or_null("Personaje")
	if pj == null:
		return
	var espada = pj.get_node_or_null("Espada")
	if espada != null and espada.has_signal("ataque_iniciado") \
			and not espada.ataque_iniciado.is_connected(_on_ataque_iniciado):
		espada.ataque_iniciado.connect(_on_ataque_iniciado)


func _on_ataque_iniciado(_duracion: float, _momento: float) -> void:
	var arbol := get_tree()
	if arbol == null or arbol.current_scene == null:
		return
	var pj := arbol.current_scene.get_node_or_null("Personaje")
	if pj == null:
		return
	var espada = pj.get_node_or_null("Espada")
	var paso := 0
	if espada != null and "paso_actual" in espada:
		paso = espada.paso_actual
	_reproducir(SLICE_FINAL if paso == 2 else SLICE_INICIAL)


func _flujo(ruta: String):
	var flujo = _flujos.get(ruta)
	if flujo == null:                 # por si Godot aún no había importado el MP3
		flujo = load(ruta)
		if flujo != null:
			_flujos[ruta] = flujo
	return flujo


func _reproducir(ruta: String) -> void:
	var flujo = _flujo(ruta)
	if flujo == null:
		return
	for p in _voces:
		if not p.playing:
			_asignar(p, flujo)
			p.play()
			return
	var mas_antigua := _voces[0]
	for p in _voces:
		if p.get_playback_position() > mas_antigua.get_playback_position():
			mas_antigua = p
	_asignar(mas_antigua, flujo)
	mas_antigua.play()


# Llamado por esqueleto_mago.gd y jefe.gd al soltar su ataque a distancia.
func reproducir_hechizo(posicion: Vector3) -> void:
	var ruta: String = HECHIZOS[randi() % HECHIZOS.size()]
	_reproducir_3d(ruta, posicion, volumen_hechizo, _voces_3d)


# Llamado por dano_contacto.gd cuando un esqueleto cuerpo a cuerpo conecta su golpe.
func reproducir_impacto(posicion: Vector3) -> void:
	_reproducir_3d(IMPACTO, posicion, volumen_impacto, _voces_impacto)


# Embestida del pícaro y del Rey Esqueleto: solo cuando la carga conecta.
func reproducir_embestida(posicion: Vector3) -> void:
	_reproducir_3d(EMBESTIDA, posicion, volumen_embestida, _voces_impacto)


# Golpe de área: sismo del esqueleto tanque y onda radial del Rey Esqueleto.
func reproducir_area(posicion: Vector3) -> void:
	_reproducir_3d(AREA, posicion, volumen_area, _voces_impacto)


# Recogida de botín: corazones y armas que sueltan cofres, cajas y barriles.
func reproducir_recogida(posicion: Vector3) -> void:
	_reproducir_3d(RECOGIDA, posicion, volumen_recogida, _voces_impacto)


func _reproducir_3d(ruta: String, posicion: Vector3, vol: float, pool: Array) -> void:
	var flujo = _flujo(ruta)
	if flujo == null:
		return
	var p := _voz_libre_3d(pool)
	p.stream = flujo
	p.global_position = posicion
	p.volume_db = linear_to_db(maxf(vol, 0.0001)) + ganancia_db
	p.pitch_scale = 1.0
	p.play()


func _voz_libre_3d(pool: Array) -> AudioStreamPlayer3D:
	for p: AudioStreamPlayer3D in pool:
		if not p.playing:
			return p
	var mas_antigua: AudioStreamPlayer3D = pool[0]
	for p: AudioStreamPlayer3D in pool:
		if p.get_playback_position() > mas_antigua.get_playback_position():
			mas_antigua = p
	return mas_antigua


func _crear_pool_3d(nombre: String, cantidad: int) -> Array[AudioStreamPlayer3D]:
	var pool: Array[AudioStreamPlayer3D] = []
	for i in cantidad:
		var p := AudioStreamPlayer3D.new()
		p.name = "%s_%02d" % [nombre, i]
		p.max_distance = 24.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.7
		add_child(p)
		pool.append(p)
	return pool


func _asignar(p: AudioStreamPlayer, flujo) -> void:
	p.stream = flujo
	p.volume_db = linear_to_db(maxf(volumen, 0.0001)) + ganancia_db
	p.pitch_scale = 1.0
