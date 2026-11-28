extends "res://sala_tematica.gd"
# SALA SUR - CÁMARA DE MAGMA (lava + géiseres).
#
# El DECORADO (losas de lava con shader, obsidiana, estalagmitas, la palanca) es una escena
# editable: escenas_salas/decor_lava.tscn, instanciada como "Decorado".
# Este script pone la lógica:
#   - Las losas de lava ("Decorado/Lava/Losa_columna_fila") queman al héroe (1 corazón).
#   - Géiseres (letra 'G' del mapa): avisan parpadeando en rojo y luego escupen fuego.
#   - PUZZLE: llega a la palanca del fondo ("Decorado/Palanca") y tírala con E.
#     La lava se enfría (obsidiana, ya no quema) y se abre la puerta de la siguiente sala.
#
# MAPA debe coincidir con el de herramientas/generar_salas.py (de ahí salen las losas).
#   '.' roca   '~' lava   'G' roca con géiser   'P' roca junto a la palanca

const N := 8
const LOSA := 1.5
const ORIGEN := -6.0       # esquina (x, z) del tablero en coordenadas de la sala
const MAPA := [
	"........",
	".~~..~~.",
	".~~..~~.",
	"....~~..",
	"~~~G~~G~",
	"~......~",
	"~.~~~~.~",
	"...PP...",
]

var _mat_lava: ShaderMaterial
var _luz_lava: OmniLight3D
var _fria := false
var _enfriando := 0.0
var _palanca: Node3D
var _mango: Node3D
var _interaccion_palanca: Dictionary


func _construir() -> void:
	pista_entrada = "Cámara de magma: cruza por la roca, esquiva los géiseres y enfría la lava"
	pista_puerta = "Tira de la palanca del fondo para enfriar la lava"
	_tintar_antorchas(Color("#FF5A1F"), Color(1.0, 0.45, 0.25))

	# Todas las losas comparten una copia propia del material (para poder enfriarlo).
	_mat_lava = _material_propio(_mallas_de(get_node_or_null("Decorado/Lava"))) as ShaderMaterial
	if _mat_lava != null:
		_mat_lava.set_shader_parameter("enfriar", 0.0)

	for f in range(N):
		for c in range(N):
			if MAPA[f][c] == "G":
				_crear_trampa(_centro_losa(c, f), 0.65, 4.0, 0.0 if c == 3 else 2.0, "fuego")

	# Resplandor de la lava y brasas que suben.
	_luz_lava = _luz(self, Vector3(0, 1.4, 0.5), Color("#FF6A20"), 3.0, 9.0, 0.22)
	_particulas(self, Vector3(0, 0.3, 0.8), Color("#FFB347"), 30, Vector3(4.0, 0.2, 3.5),
		0.9, 3.0, 0.035, Vector3(0, 0.3, 0))

	_palanca = get_node_or_null("Decorado/Palanca") as Node3D
	_mango = get_node_or_null("Decorado/Palanca/Mango") as Node3D
	if _palanca != null:
		if _mango != null:
			_mango.rotation.x = -0.9          # palanca arriba, sin tirar
		_interaccion_palanca = _registrar(_palanca, 1.5, "Enfriar la lava", Callable(self, "_tirar_palanca"), 1.5)
	else:
		push_warning("SalaLava: no encontré Decorado/Palanca; el puzzle se da por resuelto.")
		resuelto = true


# Centro de la losa (c = columna, f = fila) en coordenadas de la sala.
func _centro_losa(c: int, f: int) -> Vector3:
	return Vector3(ORIGEN + (c + 0.5) * LOSA, 0.0, ORIGEN + (f + 0.5) * LOSA)


func _es_lava_en(pos_local: Vector3) -> bool:
	if absf(pos_local.x) > 6.0 or absf(pos_local.z) > 6.0:
		return false
	var c := int(floor((pos_local.x - ORIGEN) / LOSA))
	var f := int(floor((pos_local.z - ORIGEN) / LOSA))
	if c < 0 or c >= N or f < 0 or f >= N:
		return false
	var tipo: String = MAPA[f][c]
	if tipo != "~":
		return false
	# Solo cuenta el centro de la losa: pisar el borde de la roca no quema.
	var centro := _centro_losa(c, f)
	return absf(pos_local.x - centro.x) < LOSA / 2.0 - 0.12 and absf(pos_local.z - centro.z) < LOSA / 2.0 - 0.12


func _proceso_sala(delta: float) -> void:
	# La lava quema.
	if not _fria and _jugador != null:
		var local := to_local(_jugador.global_position)
		if _es_lava_en(local):
			var c := int(floor((local.x - ORIGEN) / LOSA))
			var f := int(floor((local.z - ORIGEN) / LOSA))
			var salud := _jugador.get_node_or_null("Salud")
			if salud != null:
				salud.recibir_danio(1.0, to_global(_centro_losa(c, f)))
	# Animación de enfriamiento.
	if _fria and _enfriando < 1.0:
		_enfriando = minf(_enfriando + delta * 0.6, 1.0)
		if _mat_lava != null:
			_mat_lava.set_shader_parameter("enfriar", _enfriando)
		_luz_lava.light_color = Color("#FF6A20").lerp(Color("#5A6AA0"), _enfriando)
	if _mango != null and _fria:
		_mango.rotation.x = lerpf(_mango.rotation.x, 0.9, 1.0 - exp(-8.0 * delta))


func _tirar_palanca() -> void:
	if _fria:
		return
	_fria = true
	_interaccion_palanca["activo"] = false
	_resolver("La lava se enfría y se vuelve obsidiana: la puerta se abre", _palanca.position)
	# Los géiseres también se apagan.
	for t in _trampas:
		t["periodo"] = 100000.0
		t["fase"] = 5000.0
