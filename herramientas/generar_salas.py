#!/usr/bin/env python3
"""Genera el decorado de las salas temáticas como escenas de Godot (.tscn) editables.

Uso (desde la carpeta del proyecto):   python3 herramientas/generar_salas.py

Escribe:
  escenas_salas/decor_jardin.tscn, decor_lava.tscn, decor_runas.tscn, decor_cristal.tscn, decor_cripta.tscn
  texturas_salas/*.png            texturas pixel art
  materiales_salas/piso_*.tres    materiales de piso (se ponen en Piso/MeshInstance3D de cada sala)
  lava.gdshader + materiales_salas/lava.tres

Las escenas se pueden abrir y editar en Godot a mano. Si vuelves a ejecutar este script se
sobrescriben (pierdes los cambios hechos a mano en esas escenas).
Los puzzles (sala_*.gd) buscan estas piezas por NOMBRE: si renombras algo, cambia también el script.
"""
import math
import os
import random
import sys

from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def f(v):
    return ("%.4f" % v).rstrip("0").rstrip(".") if isinstance(v, float) else str(v)


def vec3(x, y, z):
    return "Vector3(%s, %s, %s)" % (f(float(x)), f(float(y)), f(float(z)))


def color(c, a=1.0):
    c = c.lstrip("#")
    r, g, b = (int(c[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    return "Color(%s, %s, %s, %s)" % (f(round(r, 4)), f(round(g, 4)), f(round(b, 4)), f(a))


def tf(pos=(0, 0, 0), rot_y=0.0, rot_x=0.0, esc=(1, 1, 1)):
    """Transform3D de Godot. Filas de la base: R * S. Solo giros en Y o en X."""
    sx, sy, sz = esc
    if rot_x:
        c, s = math.cos(rot_x), math.sin(rot_x)
        b = [1, 0, 0, 0, c, -s, 0, s, c]
    else:
        c, s = math.cos(rot_y), math.sin(rot_y)
        b = [c * sx, 0, s * sz, 0, sy, 0, -s * sx, 0, c * sz]
    b = [f(round(float(v), 5) + 0.0) for v in b]
    b = ["0" if v in ("-0", "-0.0") else v for v in b]
    return "Transform3D(%s, %s, %s)" % (", ".join(b), f(float(pos[0])), ", ".join([f(float(pos[1])), f(float(pos[2]))]))


# ---------------------------------------------------------------------------
# Texturas pixel art (mismo algoritmo que tenía el código de las salas)
# ---------------------------------------------------------------------------
def textura(nombre, base, variacion, semilla, mancha=None, prob=0.0, losas=False):
    rng = random.Random(semilla)
    img = Image.new("RGBA", (16, 16))
    b = [int(base.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)]
    for y in range(16):
        for x in range(16):
            v = rng.uniform(-variacion, variacion) * 255
            c = [max(0, min(255, int(b[i] + v))) for i in range(3)]
            if mancha and prob > 0 and rng.random() < prob:
                c = [int(mancha.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)]
            if losas and (x % 8 == 0 or y % 8 == 0):
                c = [int(v * 0.55) for v in c]
            img.putpixel((x, y), (c[0], c[1], c[2], 255))
    os.makedirs(os.path.join(RAIZ, "texturas_salas"), exist_ok=True)
    img.save(os.path.join(RAIZ, "texturas_salas", nombre + ".png"))
    return "res://texturas_salas/%s.png" % nombre


def material_piso(nombre, ruta_tex):
    os.makedirs(os.path.join(RAIZ, "materiales_salas"), exist_ok=True)
    txt = (
        '[gd_resource type="StandardMaterial3D" format=3]\n\n'
        '[ext_resource type="Texture2D" path="%s" id="1_tex"]\n\n'
        "[resource]\nalbedo_texture = ExtResource(\"1_tex\")\nroughness = 0.95\n"
        "uv1_scale = Vector3(0.5, 0.5, 0.5)\nuv1_triplanar = true\nuv1_world_triplanar = true\n"
        "texture_filter = 0\n" % ruta_tex
    )
    with open(os.path.join(RAIZ, "materiales_salas", nombre + ".tres"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write(txt)
    return "res://materiales_salas/%s.tres" % nombre


# ---------------------------------------------------------------------------
# Constructor de escenas .tscn
# ---------------------------------------------------------------------------
class Escena:
    def __init__(self, nombre):
        self.nombre = nombre
        self.ext = []           # (tipo, ruta, id)
        self.subs = []          # (id, tipo, [lineas])
        self._cache = {}
        self.nodos = []         # bloques de texto
        self._n = 0
        self._nombres = {}

    def _id(self, pref):
        self._n += 1
        return "%s_%d" % (pref, self._n)

    def ext_res(self, tipo, ruta):
        for t, r, i in self.ext:
            if r == ruta:
                return i
        i = "ext_%d" % (len(self.ext) + 1)
        self.ext.append((tipo, ruta, i))
        return i

    def sub(self, tipo, props, unico=None):
        clave = (tipo, tuple(props), unico)
        if clave in self._cache:
            return self._cache[clave]
        i = self._id(tipo)
        self.subs.append((i, tipo, list(props)))
        self._cache[clave] = i
        return i

    # --- recursos -----------------------------------------------------
    def mat(self, col, emision=0.0, rug=0.9, tex=None, escala=1.0, unico=None):
        p = ["albedo_color = " + color(col), "roughness = " + f(float(rug))]
        if tex:
            p.append('albedo_texture = ExtResource("%s")' % self.ext_res("Texture2D", tex))
            p += ["uv1_scale = " + vec3(escala, escala, escala), "uv1_triplanar = true",
                  "uv1_world_triplanar = true", "texture_filter = 0"]
        if emision > 0:
            p += ["emission_enabled = true", "emission = " + color(col),
                  "emission_energy_multiplier = " + f(float(emision))]
        return self.sub("StandardMaterial3D", p, unico)

    def mat_ext(self, tipo, ruta):
        return 'ExtResource("%s")' % self.ext_res(tipo, ruta)

    def m_caja(self, tam):
        return self.sub("BoxMesh", ["size = " + vec3(*tam)])

    def m_cil(self, r_abajo, r_arriba, alto, lados=8):
        return self.sub("CylinderMesh", ["top_radius = " + f(float(r_arriba)), "bottom_radius = " + f(float(r_abajo)),
                                          "height = " + f(float(alto)), "radial_segments = %d" % lados, "rings = 1"])

    def m_esf(self, r, aplast=1.0, seg=10, anillos=5):
        return self.sub("SphereMesh", ["radius = " + f(float(r)), "height = " + f(float(r * 2 * aplast)),
                                        "radial_segments = %d" % seg, "rings = %d" % anillos])

    def m_toro(self, ri, ro):
        return self.sub("TorusMesh", ["inner_radius = " + f(float(ri)), "outer_radius = " + f(float(ro)),
                                       "rings = 32", "ring_segments = 4"])

    def s_caja(self, tam):
        return self.sub("BoxShape3D", ["size = " + vec3(*tam)])

    def s_cil(self, r, h):
        return self.sub("CylinderShape3D", ["radius = " + f(float(r)), "height = " + f(float(h))])

    # --- nodos --------------------------------------------------------
    def ruta(self, padre, nombre):
        return nombre if padre == "." else padre + "/" + nombre

    def grupo(self, nombre, padre=".", pos=(0, 0, 0), rot_y=0.0, extra=()):
        props = []
        if pos != (0, 0, 0) or rot_y:
            props.append("transform = " + tf(pos, rot_y))
        props += list(extra)
        n = self._unico(nombre, padre)
        self.nodos.append(self._bloque(n, "Node3D", padre, props))
        return self.ruta(padre, n)

    def _unico(self, nombre, padre):
        k = (padre, nombre)
        if k in self._nombres:
            self._n += 1
            nombre = "%s_%d" % (nombre, self._n)
        self._nombres[(padre, nombre)] = True
        return nombre

    def _bloque(self, nombre, tipo, padre, props):
        cab = '[node name="%s" type="%s" parent="%s"]' % (nombre, tipo, padre)
        return cab + "".join("\n" + p for p in props)

    def malla(self, padre, nombre, mesh, mat, pos=(0, 0, 0), rot_y=0.0, rot_x=0.0, esc=(1, 1, 1), extra=()):
        props = []
        if pos != (0, 0, 0) or rot_y or rot_x or esc != (1, 1, 1):
            props.append("transform = " + tf(pos, rot_y, rot_x, esc))
        props.append('mesh = SubResource("%s")' % mesh)
        props.append('material_override = SubResource("%s")' % mat if not mat.startswith("ExtResource") else "material_override = " + mat)
        props += list(extra)
        n = self._unico(nombre, padre)
        self.nodos.append(self._bloque(n, "MeshInstance3D", padre, props))
        return self.ruta(padre, n)

    def caja(self, padre, nombre, tam, pos, mat, rot_y=0.0):
        return self.malla(padre, nombre, self.m_caja(tam), mat, pos, rot_y)

    def cil(self, padre, nombre, r_abajo, r_arriba, alto, pos, mat, lados=8):
        return self.malla(padre, nombre, self.m_cil(r_abajo, r_arriba, alto, lados), mat, pos)

    def esf(self, padre, nombre, r, pos, mat, aplast=1.0, seg=10, anillos=5):
        return self.malla(padre, nombre, self.m_esf(r, aplast, seg, anillos), mat, pos)

    def solido_caja(self, padre, nombre, tam, pos, mat, rot_y=0.0):
        g = self.nodo_cuerpo(padre, nombre, pos, rot_y)
        n = self._unico("Colision", g)
        self.nodos.append(self._bloque(n, "CollisionShape3D", g, ['shape = SubResource("%s")' % self.s_caja(tam)]))
        self.malla(g, "Malla", self.m_caja(tam), mat)
        return g

    def nodo_cuerpo(self, padre, nombre, pos, rot_y=0.0):
        n = self._unico(nombre, padre)
        props = []
        if pos != (0, 0, 0) or rot_y:
            props.append("transform = " + tf(pos, rot_y))
        self.nodos.append(self._bloque(n, "StaticBody3D", padre, props))
        return self.ruta(padre, n)

    def col_cil(self, padre, nombre, radio, alto, pos):
        g = self.nodo_cuerpo(padre, nombre, pos)
        self.nodos.append(self._bloque("Colision", "CollisionShape3D", g, [
            "transform = " + tf((0, alto / 2.0, 0)), 'shape = SubResource("%s")' % self.s_cil(radio, alto)]))
        return g

    def luz(self, padre, nombre, pos, col, energia, rango, visible=True):
        props = ["transform = " + tf(pos), "light_color = " + color(col), "light_energy = " + f(float(energia)),
                 "omni_range = " + f(float(rango)), "omni_attenuation = 2.0"]
        if not visible:
            props.append("visible = false")
        n = self._unico(nombre, padre)
        self.nodos.append(self._bloque(n, "OmniLight3D", padre, props))
        return self.ruta(padre, n)

    # --- salida -------------------------------------------------------
    def escribir(self):
        out = ["[gd_scene format=3]", ""]
        for t, r, i in self.ext:
            out.append('[ext_resource type="%s" path="%s" id="%s"]' % (t, r, i))
        if self.ext:
            out.append("")
        for i, t, props in self.subs:
            out.append('[sub_resource type="%s" id="%s"]' % (t, i))
            out += props
            out.append("")
        out.append('[node name="Decorado" type="Node3D"]')
        out.append("")
        for n in self.nodos:
            out.append(n)
            out.append("")
        os.makedirs(os.path.join(RAIZ, "escenas_salas"), exist_ok=True)
        ruta = os.path.join(RAIZ, "escenas_salas", "decor_%s.tscn" % self.nombre)
        with open(ruta, "w", encoding="utf-8", newline="\n") as fh:
            fh.write("\n".join(out))
        return ruta


# ===========================================================================
# JARDÍN (SalaNorte)
# ===========================================================================
COLS, FILAS, CELDA, X0, Z0, GROSOR, ALTO_SETO = 8, 5, 1.5, -6.0, -6.0, 0.4, 1.35
DIRS = [(0, -1), (1, 0), (0, 1), (-1, 0)]


def laberinto(semilla=4242):
    rng = random.Random(semilla)
    h = [[True] * COLS for _ in range(FILAS + 1)]      # h[r][c]: seto en el borde norte de la celda
    v = [[True] * (COLS + 1) for _ in range(FILAS)]    # v[r][c]: seto en el borde oeste de la celda
    vis = [[False] * COLS for _ in range(FILAS)]
    pila = [(3, FILAS - 1)]
    vis[FILAS - 1][3] = True
    while pila:
        x, y = pila[-1]
        libres = [d for d in DIRS if 0 <= x + d[0] < COLS and 0 <= y + d[1] < FILAS and not vis[y + d[1]][x + d[0]]]
        if not libres:
            pila.pop()
            continue
        d = rng.choice(libres)
        if d == (0, -1):
            h[y][x] = False
        elif d == (0, 1):
            h[y + 1][x] = False
        elif d == (1, 0):
            v[y][x + 1] = False
        else:
            v[y][x] = False
        vis[y + d[1]][x + d[0]] = True
        pila.append((x + d[0], y + d[1]))
    h[FILAS][3] = False
    h[FILAS][4] = False
    v[FILAS - 1][4] = False

    def abierto(c, r, d):
        if d == (0, -1):
            return not h[r][c]
        if d == (0, 1):
            return not h[r + 1][c]
        if d == (1, 0):
            return not v[r][c + 1]
        return not v[r][c]

    dist = [[-1] * COLS for _ in range(FILAS)]
    cola = [(3, FILAS - 1), (4, FILAS - 1)]
    for c, r in cola:
        dist[r][c] = 0
    while cola:
        c, r = cola.pop(0)
        for d in DIRS:
            if not abierto(c, r, d):
                continue
            nc, nr = c + d[0], r + d[1]
            if 0 <= nc < COLS and 0 <= nr < FILAS and dist[nr][nc] == -1:
                dist[nr][nc] = dist[r][c] + 1
                cola.append((nc, nr))
    finales = []
    for r in range(FILAS):
        for c in range(COLS):
            if r == FILAS - 1 and c in (3, 4):
                continue
            ab = [d for d in DIRS if 0 <= c + d[0] < COLS and 0 <= r + d[1] < FILAS and abierto(c, r, d)]
            if len(ab) == 1:
                finales.append({"celda": (c, r), "dir": ab[0], "pasos": dist[r][c]})
    finales.sort(key=lambda e: -e["pasos"])
    return h, v, finales


def centro_celda(c, r):
    return (X0 + (c + 0.5) * CELDA, 0.0, Z0 + (r + 0.5) * CELDA)


def jardin():
    e = Escena("jardin")
    rng = random.Random(7)
    h, v, finales = laberinto()
    t_seto = textura("seto", "#2D6A2A", 0.09, 5, "#4E9E3C", 0.18)
    t_tapa = textura("seto_tapa", "#3E8A33", 0.10, 6, "#6FBF4A", 0.20)
    t_hoja = textura("hoja", "#3A8D35", 0.10, 21, "#7BCB55", 0.15)
    t_hoja2 = textura("hoja_oscura", "#276B2B", 0.08, 22)
    t_piso = textura("piso_jardin", "#3F7A34", 0.07, 11, "#6FB34A", 0.12)
    piso = material_piso("piso_jardin", t_piso)
    m_seto = e.mat("#FFFFFF", tex=t_seto)
    m_tapa = e.mat("#FFFFFF", tex=t_tapa)
    m_hoja = e.mat("#FFFFFF", tex=t_hoja)
    m_hoja2 = e.mat("#FFFFFF", tex=t_hoja2)
    m_corteza = e.mat("#5B3A22")

    lab = e.grupo("Laberinto")
    for r in range(1, FILAS + 1):
        for c in range(COLS):
            if h[r][c]:
                tam = (CELDA + GROSOR, ALTO_SETO, GROSOR)
                pos = (X0 + (c + 0.5) * CELDA, ALTO_SETO / 2, Z0 + r * CELDA)
                g = e.solido_caja(lab, "Seto", tam, pos, m_seto)
                e.caja(g, "Copete", (tam[0] + 0.14, 0.22, tam[2] + 0.14), (0, tam[1] / 2 - 0.02, 0), m_tapa)
    for r in range(FILAS):
        for c in range(1, COLS):
            if v[r][c]:
                tam = (GROSOR, ALTO_SETO, CELDA + GROSOR)
                pos = (X0 + c * CELDA, ALTO_SETO / 2, Z0 + (r + 0.5) * CELDA)
                g = e.solido_caja(lab, "Seto", tam, pos, m_seto)
                e.caja(g, "Copete", (tam[0] + 0.14, 0.22, tam[2] + 0.14), (0, tam[1] / 2 - 0.02, 0), m_tapa)

    # Flor dorada en el callejón más lejano
    meta = finales[0]["celda"]
    fx, _, fz = centro_celda(*meta)
    flor = e.grupo("FlorDorada", pos=(fx, 0, fz))
    e.cil(flor, "Tallo", 0.05, 0.05, 0.7, (0, 0.35, 0), e.mat("#2F8F3A"), 6)
    m_oro = e.mat("#FFD23A", 2.2)
    m_pet = e.mat("#FFB020", 1.6)
    e.esf(flor, "Centro", 0.16, (0, 0.82, 0), m_oro)
    for i in range(8):
        a = i / 8.0 * math.tau
        e.malla(flor, "Petalo", e.m_caja((0.1, 0.04, 0.26)), m_pet, (math.cos(a) * 0.25, 0.82, math.sin(a) * 0.25), -a)
    e.luz(flor, "Luz", (0, 1.0, 0), "#FFD23A", 2.2, 4.5)

    # Cofre en el segundo callejón más lejano
    cofre = None
    if len(finales) > 1:
        c2 = finales[1]
        cx, _, cz = centro_celda(*c2["celda"])
        dx, dz = c2["dir"]
        cofre = ((cx - dx * 0.22, 0.0, cz - dz * 0.22), math.atan2(dx, dz))

    # Árboles, arbustos
    for (px, pz, mh) in [(-5.0, 2.6, m_hoja), (5.0, 2.4, m_hoja2)]:
        g = e.grupo("Arbol", pos=(px, 0, pz))
        e.cil(g, "Tronco", 0.22, 0.17, 1.5, (0, 0.75, 0), m_corteza, 6)
        e.col_cil(g, "Colision", 0.25, 1.6, (0, 0, 0))
        e.esf(g, "Copa", 0.95, (0, 2.0, 0), mh, 0.85)
        e.esf(g, "Copa2", 0.65, (0.45, 2.55, 0.1), mh, 0.85)
    for (px, pz) in [(-3.0, 5.4), (3.3, 5.4), (5.3, 4.0), (-5.4, 3.8)]:
        g = e.grupo("Arbusto", pos=(px, 0, pz))
        e.esf(g, "Hoja", 0.5, (0, 0.3, 0), m_hoja, 0.8)
        e.esf(g, "Hoja2", 0.38, (0.4, 0.22, 0.15), m_hoja, 0.8)

    # Flores
    colores = ["#FF6FA5", "#FFF176", "#B388FF", "#FF8A65", "#FFFFFF"]
    m_tallo = e.mat("#2F8F3A")
    flores = e.grupo("Flores")
    n = 0
    while n < 18:
        x, z = rng.uniform(-5.4, 5.4), rng.uniform(2.0, 5.5)
        if abs(x) < 1.6 and z > 4.0:
            continue
        n += 1
        g = e.grupo("Flor", flores, pos=(x, 0, z))
        e.cil(g, "Tallo", 0.015, 0.015, 0.25, (0, 0.125, 0), m_tallo, 4)
        e.caja(g, "Corola", (0.12, 0.08, 0.12), (0, 0.28, 0), e.mat(rng.choice(colores)))

    # Hongos brillantes y luz
    hon = e.grupo("Hongos")
    m_h = e.mat("#7FFFD4", 2.0)
    m_pie = e.mat("#E8E4D0")
    for (px, pz) in [(-5.7, -4.0), (5.7, -1.0), (-5.7, 0.5), (5.7, -5.4)]:
        g = e.grupo("Hongo", hon, pos=(px, 0, pz))
        e.cil(g, "Pie", 0.05, 0.05, 0.18, (0, 0.09, 0), m_pie, 6)
        e.esf(g, "Sombrero", 0.15, (0, 0.2, 0), m_h, 0.55)
    e.luz(hon, "Luz", (-5.5, 0.5, -1.8), "#7FFFD4", 0.8, 3.5)

    # Enredaderas
    lia = e.grupo("Enredaderas")
    m_l1, m_l2 = e.mat("#2E7D32"), e.mat("#4CAF50")
    for i in range(12):
        largo = rng.uniform(0.9, 2.2)
        m = m_l1 if i % 2 == 0 else m_l2
        lado = i % 3
        if lado == 0:
            e.caja(lia, "Liana", (0.1, largo, 0.04), (rng.uniform(-5.4, 5.4), 3.0 - largo / 2, -5.97), m)
        else:
            sx = -5.97 if lado == 1 else 5.97
            e.caja(lia, "Liana", (0.04, largo, 0.1), (sx, 3.0 - largo / 2, rng.uniform(-5.4, 5.4)), m)

    e.escribir()
    return {"piso": piso, "cofre": cofre}


# ===========================================================================
# LAVA (SalaSur)
# ===========================================================================
MAPA_LAVA = [
    "........",
    ".~~..~~.",
    ".~~..~~.",
    "....~~..",
    "~~~G~~G~",
    "~......~",
    "~.~~~~.~",
    "...PP...",
]
LOSA, ORIGEN = 1.5, -6.0

SHADER_LAVA = """shader_type spatial;
render_mode unshaded;

uniform vec4 color_roca : source_color = vec4(0.16, 0.03, 0.02, 1.0);
uniform vec4 color_magma : source_color = vec4(1.0, 0.28, 0.02, 1.0);
uniform vec4 color_brillo : source_color = vec4(1.0, 0.85, 0.2, 1.0);
uniform vec4 color_obsidiana : source_color = vec4(0.07, 0.06, 0.1, 1.0);
uniform float enfriar : hint_range(0.0, 1.0) = 0.0;

varying vec3 pos_mundo;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Pixelado: las coordenadas se redondean para que el magma se vea a bloques.
	vec2 p = floor(pos_mundo.xz * 5.0) / 5.0;
	float n = ruido(p * 1.3 + vec2(TIME * 0.18, TIME * 0.11));
	n += 0.5 * ruido(p * 2.7 - vec2(TIME * 0.22, 0.0));
	n = n / 1.5;
	vec3 c = mix(color_roca.rgb, color_magma.rgb, smoothstep(0.25, 0.5, n));
	c = mix(c, color_brillo.rgb, smoothstep(0.55, 0.78, n));
	vec3 obs = color_obsidiana.rgb + vec3(0.05) * ruido(p * 3.0);
	ALBEDO = mix(c, obs, enfriar);
}
"""


def lava():
    e = Escena("lava")
    t_piso = textura("piso_lava", "#2A2024", 0.05, 31, "#4A3036", 0.10, True)
    piso = material_piso("piso_lava", t_piso)
    with open(os.path.join(RAIZ, "lava.gdshader"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write(SHADER_LAVA)
    os.makedirs(os.path.join(RAIZ, "materiales_salas"), exist_ok=True)
    with open(os.path.join(RAIZ, "materiales_salas", "lava.tres"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write('[gd_resource type="ShaderMaterial" format=3]\n\n[ext_resource type="Shader" path="res://lava.gdshader" id="1_sh"]\n\n'
                 '[resource]\nshader = ExtResource("1_sh")\nshader_parameter/enfriar = 0.0\n')
    m_lava = e.mat_ext("Material", "res://materiales_salas/lava.tres")
    m_borde = e.mat("#1D1418", rug=1.0)
    lav = e.grupo("Lava")
    for fi in range(8):
        for c in range(8):
            if MAPA_LAVA[fi][c] != "~":
                continue
            cx, cz = ORIGEN + (c + 0.5) * LOSA, ORIGEN + (fi + 0.5) * LOSA
            g = e.grupo("Losa_%d_%d" % (c, fi), lav, pos=(cx, 0, cz))
            e.malla(g, "Magma", e.m_caja((LOSA, 0.06, LOSA)), m_lava, (0, 0.02, 0))
            e.caja(g, "BordeN", (LOSA, 0.1, 0.06), (0, 0.03, -LOSA / 2), m_borde)
            e.caja(g, "BordeS", (LOSA, 0.1, 0.06), (0, 0.03, LOSA / 2), m_borde)
            e.caja(g, "BordeO", (0.06, 0.1, LOSA), (-LOSA / 2, 0.03, 0), m_borde)
            e.caja(g, "BordeE", (0.06, 0.1, LOSA), (LOSA / 2, 0.03, 0), m_borde)

    deco = e.grupo("Roca")
    m_obs = e.mat("#17121C", rug=0.3)
    m_bri = e.mat("#FF5A1F", 1.8)
    for (c, fi) in [(1, 1), (6, 2), (2, 4), (5, 6)]:
        cx, cz = ORIGEN + (c + 0.5) * LOSA, ORIGEN + (fi + 0.5) * LOSA
        alto = 1.5 + 0.35 * ((c + fi) % 3)
        e.cil(deco, "ColumnaObsidiana", 0.42, 0.28, alto, (cx, 0.7, cz), m_obs, 6)
        e.cil(deco, "AnilloMagma", 0.43, 0.43, 0.08, (cx, 0.45, cz), m_bri, 6)
    m_roca = e.mat("#33262B")
    for (x, z) in [(-5.7, -2.9), (5.6, -5.4), (-5.7, 1.0), (5.7, 2.0), (-5.6, 5.6), (5.6, 5.5)]:
        e.cil(deco, "Estalagmita", 0.4, 0.0, 1.3, (x, 0.65, z), m_roca, 5)
        e.cil(deco, "Estalagmita", 0.25, 0.0, 0.8, (x + 0.35, 0.4, z + 0.2), m_roca, 5)
    for i in range(5):
        e.caja(deco, "Grieta", (0.05, 0.6 + 0.2 * (i % 3), 0.04), (-4.0 + 2.0 * i, 0.5, 5.96), m_bri)

    # Palanca de enfriamiento (el script gira "Mango")
    pal = e.grupo("Palanca", pos=(0, 0, 5.55))
    e.caja(pal, "Base", (1.0, 0.5, 0.5), (0, 0.25, 0), e.mat("#3A2E33"))
    g = e.grupo("Mango", pal, pos=(0, 0.5, 0))
    # el giro inicial (palanca hacia arriba) lo pone el script; aquí queda en reposo
    e.cil(g, "Barra", 0.05, 0.05, 0.9, (0, 0.45, 0), e.mat("#8A8A94", rug=0.4), 6)
    e.esf(g, "Bola", 0.13, (0, 0.95, 0), e.mat("#FF4A1A", 2.0))
    e.luz(pal, "Luz", (0, 1.2, -0.2), "#FF7A3A", 1.2, 3.0)
    e.escribir()
    return {"piso": piso}


# ===========================================================================
# RUNAS (SalaOeste)
# ===========================================================================
COL_RUNAS = ["#E8453C", "#4A8CF2", "#46D67A", "#F2D24A"]
POS_PILARES = [(-2.4, -2.4), (2.4, -2.4), (2.4, 2.4), (-2.4, 2.4)]


def runas():
    e = Escena("runas")
    t_piso = textura("piso_runas", "#262A44", 0.05, 41, "#3A4070", 0.08, True)
    piso = material_piso("piso_runas", t_piso)
    m_circ = e.mat("#8A6CFF", 1.2, unico="circulo")
    an = e.grupo("Anillos")
    for ri, ro in [(3.3, 3.45), (1.1, 1.22)]:
        e.malla(an, "Anillo", e.m_toro(ri, ro), m_circ, (0, 0.03, 0), esc=(1, 0.15, 1))
    for (px, pz) in POS_PILARES:
        largo = math.hypot(px, pz) - 1.3
        e.malla(an, "Linea", e.m_caja((0.1, 0.03, largo)), m_circ, (px * 0.5, 0.03, pz * 0.5), math.atan2(px, pz))
    m_pie = e.mat("#2E3150")
    for i, (px, pz) in enumerate(POS_PILARES):
        col = COL_RUNAS[i]
        g = e.grupo("Pilar%d" % i, pos=(px, 0, pz))
        e.malla(g, "Baldosa", e.m_caja((1.1, 0.04, 1.1)), e.mat(col, 0.35, unico="baldosa%d" % i), (0, 0.03, 0))
        e.cil(g, "Base", 0.38, 0.3, 0.9, (0, 0.45, 0), m_pie, 8)
        e.col_cil(g, "Colision", 0.38, 0.9, (0, 0, 0))
        e.malla(g, "Runa", e.m_esf(0.26, 1.5, 4, 5), e.mat(col, 0.35, unico="runa%d" % i), (0, 1.2, 0))
        e.luz(g, "Luz", (0, 1.3, 0), col, 2.6, 4.5, visible=False)
    alt = e.grupo("Altar")
    m_alt = e.mat("#3B3F66")
    e.cil(alt, "Base", 0.95, 0.85, 0.3, (0, 0.15, 0), m_alt, 10)
    e.cil(alt, "Columna", 0.45, 0.35, 0.55, (0, 0.55, 0), m_alt, 8)
    e.col_cil(alt, "Colision", 0.9, 0.9, (0, 0, 0))
    e.esf(alt, "Orbe", 0.22, (0, 1.0, 0), e.mat("#C9B8FF", 2.4))

    deco = e.grupo("Obeliscos")
    m_pi, m_gl = e.mat("#2B2E4B"), e.mat("#8A6CFF", 1.6)
    for (x, z) in [(-2.0, -5.4), (2.0, -5.4), (-5.4, 2.6), (-5.4, -2.6)]:
        g = e.grupo("Obelisco", deco, pos=(x, 0, z))
        e.caja(g, "Cuerpo", (0.7, 1.6, 0.7), (0, 0.8, 0), m_pi)
        e.col_cil(g, "Colision", 0.4, 1.6, (0, 0, 0))
        for k in range(3):
            e.caja(g, "Glifo", (0.36, 0.06, 0.72), (0, 0.45 + 0.4 * k, 0), m_gl)
    for i in range(7):
        alto = 0.35 + 0.18 * (i % 3)
        e.caja(deco, "GlifoPared", (0.08, alto, 0.03), (-5.4 + 1.8 * i, 1.6, -5.97), m_gl)
        e.caja(deco, "GlifoPared", (0.28, 0.07, 0.03), (-5.4 + 1.8 * i, 1.6 + alto / 2, -5.97), m_gl)
    e.escribir()
    return {"piso": piso}


# ===========================================================================
# CRISTAL (SalaEste)
# ===========================================================================
def cristal():
    e = Escena("cristal")
    rng = random.Random(77)
    t_piso = textura("piso_hielo", "#7FB4D6", 0.07, 51, "#B8E4F5", 0.10)
    piso = material_piso("piso_hielo", t_piso)
    m_hielo = e.mat("#9FD8F0", rug=0.25)
    centro = (1.5, 0.0)
    for fi in range(3):
        for c in range(3):
            i = fi * 3 + c
            g = e.grupo("Cristal%d" % i, pos=(centro[0] + (c - 1) * 2.0, 0, centro[1] + (fi - 1) * 2.0))
            e.cil(g, "Pedestal", 0.5, 0.42, 0.25, (0, 0.125, 0), m_hielo, 8)
            e.col_cil(g, "Colision", 0.42, 0.8, (0, 0, 0))
            mat = e.mat("#5AE6FF", 2.6, 0.2, unico="cristal%d" % i)
            e.cil(g, "Punta", 0.26, 0.0, 0.95, (0, 0.75, 0), mat, 6)
            e.cil(g, "PuntaMenor", 0.15, 0.0, 0.55, (0.2, 0.55, 0.1), mat, 6)
    deco = e.grupo("Hielo")
    m_h1, m_h2, m_n = e.mat("#B6E6FA", 0.5, 0.2), e.mat("#6FA8CC", rug=0.3), e.mat("#F2FAFF")
    for i in range(9):
        x = -5.4 + 1.35 * i
        alto, rad = rng.uniform(0.7, 1.7), rng.uniform(0.22, 0.38)
        z = 5.55 * (-1.0 if i % 2 == 0 else 1.0)
        if i % 3 == 0:
            e.cil(deco, "Estalagmita", rad, 0.0, alto, (x, alto / 2, z), m_h1, 5)
        else:
            e.cil(deco, "Estalagmita", rad * 0.8, 0.0, alto * 0.8, (x, alto * 0.4, z), m_h2, 5)
    for (x, z) in [(-5.4, -2.4), (5.4, -3.2), (-5.4, 2.6), (5.4, 3.2)]:
        e.esf(deco, "Nieve", 0.7, (x, 0, z), m_n, 0.5)
        e.esf(deco, "Nieve", 0.45, (x + 0.5, 0, z + 0.25), m_n, 0.5)
    for i in range(8):
        largo = 0.5 + 0.15 * (i % 4)
        e.malla(deco, "Carambano", e.m_cil(0.0, 0.1, largo, 4), m_h1, (-5.0 + 1.4 * i, 3.0 - largo / 2, -5.9))
    e.escribir()
    return {"piso": piso}


# ===========================================================================
# CRIPTA (SalaExtremaEste)
# ===========================================================================
def cripta():
    e = Escena("cripta")
    rng = random.Random(99)
    t_piso = textura("piso_cripta", "#3C4238", 0.05, 61, "#586050", 0.08, True)
    piso = material_piso("piso_cripta", t_piso)
    m_p = e.mat("#4A4F46")
    m_brasa, m_amar = e.mat("#FF8A1F", 2.8), e.mat("#FFE27A", 3.0)
    for i, (px, pz) in enumerate([(-3.6, -3.6), (3.6, -3.6), (3.6, 3.6), (-3.6, 3.6)]):
        g = e.grupo("Brasero%d" % i, pos=(px, 0, pz))
        e.cil(g, "Pie", 0.4, 0.3, 0.7, (0, 0.35, 0), m_p, 8)
        e.cil(g, "Cuenco", 0.5, 0.58, 0.25, (0, 0.8, 0), m_p, 8)
        e.col_cil(g, "Colision", 0.5, 0.95, (0, 0, 0))
        ll = e.grupo("Llama", g, pos=(0, 0.95, 0), extra=["visible = false"])
        e.cil(ll, "Fuego", 0.32, 0.0, 0.8, (0, 0.4, 0), m_brasa, 6)
        e.cil(ll, "Nucleo", 0.18, 0.0, 0.55, (0.1, 0.3, 0.05), m_amar, 6)
        e.luz(g, "Luz", (0, 1.8, 0), "#FF9A3A", 2.2, 6.5, visible=False)
    deco = e.grupo("Cripta")
    m_pi, m_hu, m_ho = e.mat("#555B50"), e.mat("#E6E2CC"), e.mat("#B8B49C")
    for x in (-3.4, 3.4):
        g = e.solido_caja(deco, "Sarcofago", (1.5, 0.7, 0.8), (x, 0.35, -5.4), m_pi)
        e.caja(g, "Tapa", (1.6, 0.14, 0.9), (0, 0.42, 0), m_ho)
    for x in (-1.8, 1.8):
        e.solido_caja(deco, "Tumba", (0.6, 0.55, 0.9), (x, 0.27, 5.4), m_pi)
    for (px, pz) in [(-5.3, -2.6), (5.3, 2.6), (-5.3, 2.8), (5.2, -4.7), (0.0, -4.9)]:
        g = e.grupo("Huesos", deco, pos=(px, 0, pz))
        for k in range(4):
            e.esf(g, "Calavera", 0.14, (rng.uniform(-0.35, 0.35), 0.14 + 0.02 * k, rng.uniform(-0.3, 0.3)), m_hu)
        for k in range(3):
            e.malla(g, "Hueso", e.m_caja((0.5, 0.06, 0.07)), m_ho, (rng.uniform(-0.4, 0.4), 0.05, rng.uniform(-0.4, 0.4)),
                    rng.uniform(0, math.pi))
    m_g = e.mat("#7CFFB0", 1.4)
    for i in range(6):
        e.caja(deco, "Grieta", (0.05, 0.5 + 0.15 * (i % 3), 0.03), (-5.0 + 2.0 * i, 1.0, 5.97), m_g)
    e.escribir()
    return {"piso": piso}


if __name__ == "__main__":
    info = {"jardin": jardin(), "lava": lava(), "runas": runas(), "cristal": cristal(), "cripta": cripta()}
    print(info)
