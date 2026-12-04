extends Control
# Barra de vida del héroe estilo pixel-dungeon: marco oscuro con espada grande al lado.
# Todo dibujado por código (sin imágenes). La espada es, además, el INDICADOR DE ESPADA:
#   - la hoja toma el color del nivel (la misma paleta que Arma.aplicar_mejora);
#   - las muescas de la hoja se encienden una por nivel conseguido;
#   - el daño aparece SIEMPRE como un número grande junto a la hoja: se lee de un
#     vistazo y se actualiza en cuanto cambia (mejora o cofre de ataque).

const COLOR_MARCO := Color("#1B1626")
const COLOR_MARCO_CLARO := Color("#3F3552")
const COLOR_FONDO := Color("#0D0A12")
const COLOR_LLENO := Color("#D63A3A")
const COLOR_LLENO_BRILLO := Color("#FF6A6A")
const COLOR_VACIO := Color("#2A2030")
const ACERO := Color("#C8C4B8")
const ACERO_BRILLO := Color("#F0EDE5")
const ACERO_SOMBRA := Color("#7A756A")
const ORO := Color("#C9A227")
const ORO_BRILLO := Color("#F2C14E")
const CUERO := Color("#6B3E1F")

# Un color por nivel, igual que Arma.aplicar_mejora (nivel 1..4). Nivel 0 = acero.
const COLORES_NIVEL := [Color("#46D9FF"), Color("#FFC94A"), Color("#FF6AD5"), Color("#FF4A4A")]
const COLOR_MUESCA_APAGADA := Color("#3F3552")   # hueco visible sobre el canal oscuro

const ANCHO_BARRA := 200.0
const ALTO_BARRA := 22.0
const ALTO_ESPADA := 92.0     # la espada es grande (×2) y se ve bien
const ANCHO_ESPADA := 28.0

const ANCHO_TOTAL := 230.0    # corazones + escudo-espada (sin número de daño)

# Escudo-espada del HUD: tamaño MEDIO, proporcionado con los corazones (30 px).
# Los corazones se centran verticalmente respecto a este alto.
const ESPADA_HUD_X := 180.0
const ESPADA_HUD_ALTO := 56.0

# Número de daño SIEMPRE visible junto a la hoja (crema con contorno oscuro).
const TAM_FUENTE_DANIO := 18
const COLOR_DANIO := Color("#E8DCC0")
const COLOR_DANIO_SOMBRA := Color("#14101C")


var vida := 5.0:
	set(valor):
		vida = valor
		queue_redraw()

var maxima := 5:
	set(valor):
		maxima = valor
		queue_redraw()

# --- Indicador de espada (lo alimenta el HUD desde Personaje/Apuntar) ---
var nivel_espada := 0:
	set(valor):
		nivel_espada = maxi(valor, 0)
		queue_redraw()

var nivel_maximo := 4:
	set(valor):
		nivel_maximo = maxi(valor, 0)
		queue_redraw()

var danio_espada := 1:
	set(valor):
		danio_espada = valor
		queue_redraw()

const RUTA_ESPADAS := "res://hud_iconos/"

var _espadas: Array = []      # [nv1..nv5] iconos de espada del HUD (si existen)
var _vida_texs: Array = []    # [lleno, medio, vacio] corazones del HUD (si existen)

var _tween_pulso: Tween

# Corazones: patrón pixel 9x8 (forma ancha con brillo y contorno).
const CORAZON := [
	".XX...XX.",
	"XXXX.XXXX",
	"XXXXXXXXX",
	"XXXXXXXXX",
	"XXXXXXXXX",
	".XXXXXXX.",
	"..XXXXX..",
	"...XXX...",
]
const PX_CORAZON := 3.0
const SEP_CORAZON := 6.0

# Paleta calcada del arte nuevo: rojo ladrillo, brillo melocotón, contorno
# casi negro y corazón vacío gris-carbón.
const COLOR_CORAZON := Color("#B23B2B")
const COLOR_CORAZON_BRILLO := Color("#CE8A72")
const COLOR_CORAZON_VACIO := Color("#2E2E2E")
const COLOR_CORAZON_BORDE := Color("#141414")

var _golpe := 0.0      # 1 justo al recibir daño: los corazones destellan blancos
var _tween_golpe: Tween


# Destello breve de los corazones al recibir daño (feedback del golpe).
func golpe() -> void:
	if not is_inside_tree():
		return
	if _tween_golpe != null and _tween_golpe.is_valid():
		_tween_golpe.kill()
	_golpe = 1.0
	_tween_golpe = create_tween()
	_tween_golpe.tween_property(self, "_golpe", 0.0, 0.35)

# 1.0 justo al subir de nivel y baja a 0: dibuja un halo dorado que se expande.
var _pulso := 0.0:
	set(valor):
		_pulso = clampf(valor, 0.0, 1.0)
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(ANCHO_TOTAL, maxi(ALTO_BARRA + 8, ALTO_ESPADA))
	_cargar_espadas()


# Carga los iconos de espada por nivel si están importados; si no, se dibuja
# la espada procedural de siempre (el HUD nunca se queda sin indicador).
func _cargar_espadas() -> void:
	for n in range(1, 6):
		var ruta := RUTA_ESPADAS + "espada_nv%d.png" % n
		_espadas.append(load(ruta) as Texture2D if ResourceLoader.exists(ruta) else null)
	for nombre in ["vida_lleno", "vida_medio", "vida_vacio"]:
		var ruta: String = RUTA_ESPADAS + str(nombre) + ".png"
		_vida_texs.append(load(ruta) as Texture2D if ResourceLoader.exists(ruta) else null)


# Pulso breve del indicador al subir de nivel de espada.
# El halo se dibuja a mano (no depende de brillos HDR, que en gl_compatibility no se ven).
func pulsar() -> void:
	if not is_inside_tree():
		return
	if _tween_pulso != null and _tween_pulso.is_valid():
		_tween_pulso.kill()
	_pulso = 1.0
	_tween_pulso = create_tween()
	_tween_pulso.tween_property(self, "_pulso", 0.0, 0.45)


func _draw() -> void:
	_dibujar_corazones()
	_dibujar_espada()


# Corazones: uno por punto de vida máximo; medio corazón si la vida llega a .5.
# Si están las imágenes del HUD (hud_iconos/vida_*.png) se usan esas; si no,
# se dibuja el corazón procedural de abajo.
func _dibujar_corazones() -> void:
	var tam := 30.0
	for i in maxi(maxima, 1):
		var x := i * (tam + 5.0)
		var y := (ESPADA_HUD_ALTO - tam) * 0.5   # centrados a la mitad de la espada
		var lleno := clampf(vida - i, 0.0, 1.0)
		var t: Texture2D = null
		if _vida_texs.size() == 3:
			if lleno >= 1.0:
				t = _vida_texs[0]
			elif lleno >= 0.5:
				t = _vida_texs[1]
			else:
				t = _vida_texs[2]
		if t != null:
			var mod := Color(1.0 + 0.8 * _golpe, 1.0 + 0.8 * _golpe, 1.0 + 0.8 * _golpe)
			draw_texture_rect(t, _rect_icono(t, x, y, tam), false, mod)
		else:
			_corazon_px(x, y, lleno)


# Rectángulo que respeta la proporción del icono (sin estirarlo a cuadrado).
func _rect_icono(t: Texture2D, x: float, y: float, lado: float) -> Rect2:
	if t == null or t.get_height() == 0:
		return Rect2(x, y, lado, lado)
	var a := float(t.get_width()) / float(t.get_height())
	var w := lado
	var h := lado
	if a > 1.0:
		h = lado / a
	else:
		w = lado * a
	return Rect2(x + (lado - w) * 0.5, y + (lado - h) * 0.5, w, h)


func _corazon_px(x: float, y: float, lleno: float) -> void:
	# 1) Contorno: el mismo patrón en negro un píxel más grande por lado.
	for f in CORAZON.size():
		var fila: String = CORAZON[f]
		for c in fila.length():
			if fila[c] == "X":
				_px(x + c * PX_CORAZON - 1, y + f * PX_CORAZON - 1,
					PX_CORAZON + 2, PX_CORAZON + 2, COLOR_CORAZON_BORDE)
	# 2) Relleno por estado: lleno, medio (mitad izquierda) o vacío.
	for f in CORAZON.size():
		var fila: String = CORAZON[f]
		for c in fila.length():
			if fila[c] != "X":
				continue
			var color := COLOR_CORAZON_VACIO
			if lleno >= 1.0 or (lleno >= 0.5 and c <= 4):
				color = COLOR_CORAZON
				if _golpe > 0.0:
					color = color.lerp(Color.WHITE, _golpe * 0.6)
				elif (f == 1 or f == 2) and c >= 1 and c <= 3:
					color = COLOR_CORAZON_BRILLO   # brillo superior izquierdo
			_px(x + c * PX_CORAZON, y + f * PX_CORAZON, PX_CORAZON, PX_CORAZON, color)


func _color_nivel() -> Color:
	if nivel_espada <= 0:
		return ACERO
	return COLORES_NIVEL[clampi(nivel_espada - 1, 0, COLORES_NIVEL.size() - 1)]


func _dibujar_espada() -> void:
	# --- Espada: si hay icono del HUD por nivel, se usa; si no, la procedural ---
	var ex := ANCHO_BARRA + 8.0
	var ey := 0.0
	var tex: Texture2D = null
	if _espadas.size() >= 5 and _espadas[clampi(nivel_espada, 0, 4)] != null:
		tex = _espadas[clampi(nivel_espada, 0, 4)]
	if tex != null:
		# escudo-espada de tamaño medio, respetando la proporción
		var h_alto := ESPADA_HUD_ALTO
		var h_ancho := h_alto * float(tex.get_width()) / float(tex.get_height())
		var r := Rect2(ESPADA_HUD_X, 0, h_ancho, h_alto)
		draw_texture_rect(tex, r, false)
		if _pulso > 0.0:
			var g := 14.0 * (1.0 - _pulso)
			var halo := Color(1.0, 1.0, 1.0, _pulso * 0.85)
			draw_rect(Rect2(r.position - Vector2(g, g), r.size + Vector2(2.0 * g, 2.0 * g)),
				halo, false, 2.0)
		return

	# La hoja cambia de color con el nivel; en nivel 0 queda en acero.
	var hoja := ACERO
	var brillo := ACERO_BRILLO
	var sombra := ACERO_SOMBRA
	if nivel_espada > 0:
		hoja = _color_nivel()
		brillo = hoja.lerp(Color.WHITE, 0.55)
		sombra = hoja.lerp(Color.BLACK, 0.30)

	# Punta (triángulo: 3 filas que se van ensanchando, a doble tamaño)
	_px(ex + 10, ey + 0, 8, 8, brillo)                                      # punta fina
	_px(ex + 8, ey + 8, 12, 8, hoja)                                       # punta media
	_px(ex + 6, ey + 16, 16, 8, hoja)                                      # punta ancha

	# Hoja (20×32, con brillo al centro y sombra en los bordes)
	_px(ex + 4, ey + 24, 20, 32, hoja)                                     # cuerpo
	_px(ex + 8, ey + 24, 12, 32, brillo)                                   # brillo central
	_px(ex + 4, ey + 24, 4, 32, sombra)                                    # sombra izq
	_px(ex + 20, ey + 24, 4, 32, sombra)                                   # sombra der

	# Canal oscuro en el centro de la hoja: hace que las muescas se lean sobre
	# cualquier color (sin él, una muesca blanca se perdería en el brillo de la hoja).
	_px(ex + 10, ey + 24, 8, 32, COLOR_MARCO)

	# Muescas de nivel sobre la hoja: una por mejora conseguida (4×4, agrandadas).
	# Encendidas en blanco; las que faltan quedan como huecos apagados.
	for i in nivel_maximo:
		var encendida := i < nivel_espada
		_px(ex + 12, ey + 26 + i * 8, 4, 4,
			Color.WHITE if encendida else COLOR_MUESCA_APAGADA)

	# Cruceta dorada (más ancha que la hoja, con remaches)
	_px(ex - 4, ey + 56, 36, 10, ORO)                                      # brazo horizontal
	_px(ex - 4, ey + 56, 36, 4, ORO_BRILLO)                                # brillo
	_px(ex + 8, ey + 58, 12, 6, ACERO_SOMBRA)                              # centro oscuro

	# Empuñadura de cuero (visible, más angosta que la hoja)
	_px(ex + 8, ey + 66, 12, 16, CUERO)
	_px(ex + 8, ey + 66, 4, 16, Color("#8B5A2B"))                           # brillo cuero

	# Pomo dorado (círculo pixelado)
	_px(ex + 6, ey + 82, 16, 8, ORO)
	_px(ex + 8, ey + 80, 12, 4, ORO_BRILLO)

	# Halo del pulso al subir de nivel: un contorno claro que se abre y se apaga.
	if _pulso > 0.0:
		var g := 14.0 * (1.0 - _pulso)
		var halo := Color(1.0, 1.0, 1.0, _pulso * 0.85)
		draw_rect(Rect2(ex + 4.0 - g, ey + 24.0 - g, 20.0 + 2.0 * g, 32.0 + 2.0 * g),
			halo, false, 2.0)


func _dibujar_danio() -> void:
	# Daño SIEMPRE visible: número grande a la derecha de la hoja, crema con
	# contorno oscuro para que se lea sobre cualquier fondo.
	var fuente := ThemeDB.fallback_font
	var texto := str(danio_espada)
	var pos := Vector2(ANCHO_BARRA + 66.0, 46.0)
	# Contorno oscuro: el mismo texto repetido alrededor (2 px, estilo pixel-art).
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			if dx == 0 and dy == 0:
				continue
			draw_string(fuente, pos + Vector2(dx, dy), texto,
				HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_FUENTE_DANIO, COLOR_DANIO_SOMBRA)
	draw_string(fuente, pos, texto,
		HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_FUENTE_DANIO, COLOR_DANIO)


func _px(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)
