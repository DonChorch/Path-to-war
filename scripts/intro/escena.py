"""Introducción de Planetbreakers. Uso: blender -b --factory-startup -P escena.py -- salida desde hasta [escala] [muestras] [paso]
Ejes: la pantalla es XY, la cámara mira a -Z. 10 unidades = alto de pantalla sobre el planeta.
Antes, `disparo.gd` filma el Planetbreaker del juego en la carpeta `salida` + `_disparo`. Hace los cuadros; `video.py` los une en `resources/menu/intro.ogv`. Todo el video (0 a 741) tarda unos 20 minutos en una RTX 3090.
`nodriza.webp` es la pintura de `resources/ships/terran_mother.webp` en grande; `cielo.webp`, una captura del fondo de la portada."""
import bpy, bmesh, sys, math, random, os
import numpy as np
from mathutils import Vector, Matrix, Euler, Quaternion, noise
A = sys.argv[sys.argv.index('--') + 1:]
OUT, F0, F1 = A[0], int(A[1]), int(A[2])
SCALE = float(A[3]) if len(A) > 3 else 1.0
SPP = int(A[4]) if len(A) > 4 else 48
STEP = int(A[5]) if len(A) > 5 else 1
HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/')
FPS, END = 60, 12.35
DIST, W, H = 24.0, 2048 / 864 * 10, 10.0
BACK = 6.8                           # cuánto más lejos se mira la nave; vuelve a 0 al llegar al planeta
CROP = W / 2 - 16 / 9 * 5            # centro de la parte 16:9, que va pegada a la derecha
ART_W, ART_H = 16.8, 11.2
ART_X, ART_Y = W / 2 - 15.624, 5.7    # esquina superior izquierda, igual que MenuSkin._place
HIT = Vector((ART_X + .8 * ART_W, ART_Y - .34 * ART_H, 0))
START = Vector((-38.0, 15.0))
DOWN, ARRIVE, STOP, CHARGE, PAN, SHOT, IMPACT, BURST = 1.9, .5, 3.1, 2.9, 5.1, 6.9, 7.3, 9.3
FIRE = 5.4                           # sale de la proa; la cámara lo acompaña desde `PAN` hasta `SHOT`
SHOT_R = .95                         # radio de la cabeza del disparo
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene
COL = S.collection
def smooth(a, b, t):
    x = min(max((t - a) / (b - a), 0), 1); return x * x * (3 - 2 * x)
def srgb(h): return tuple((lambda c: c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4)(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4)) + (1,)
CYAN, SHOT_C, WARM = srgb('2ee6ff'), (1, .52, .06, 1), srgb('ffc46b')
def key(target, path, fn, a=0.0, b=END, every=1):
    """Una clave por cuadro: el movimiento sale de la fórmula."""
    for f in range(int(a * FPS), int(b * FPS) + 1, every):
        setattr(target, path, fn(f / FPS)); target.keyframe_insert(path, frame=f)
def link(mesh, name):
    o = bpy.data.objects.new(name, mesh); COL.objects.link(o); return o
def mat(name):
    m = bpy.data.materials.new(name); m.use_nodes = True; m.node_tree.nodes.clear()
    n = m.node_tree.nodes; out = n.new('ShaderNodeOutputMaterial'); return m, n, m.node_tree.links, out
def emit(name, color, power):
    m, n, l, out = mat(name); e = n.new('ShaderNodeEmission'); e.inputs[0].default_value = color; e.inputs[1].default_value = power
    l.new(e.outputs[0], out.inputs[0]); return m, e
def math_(n, l, op, a, b=None, clamp=False):
    x = n.new('ShaderNodeMath'); x.operation = op; x.use_clamp = clamp
    for i, v in enumerate((a, b)):
        if v is None: continue
        if hasattr(v, 'links'): l.new(v, x.inputs[i])
        else: x.inputs[i].default_value = v
    return x.outputs[0]
def lathe(bm, profile, seg=48, at=(0, 0, 0), mi=0):
    """Revolución alrededor de X; profile = [(x, radio)]."""
    rings = [[bm.verts.new((at[0] + x, at[1] + r * math.cos(k * math.tau / seg), at[2] + r * math.sin(k * math.tau / seg))) for k in range(seg)] for x, r in profile]
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            f = bm.faces.new((a[k], b[k], b[(k + 1) % seg], a[(k + 1) % seg])); f.material_index = mi; f.smooth = True
def box(bm, c, s, mi=0, rot=None):
    m = Matrix.Translation(c) @ (rot or Matrix()) @ Matrix.Diagonal((*s, 1))
    for v in (r := bmesh.ops.create_cube(bm, size=1, matrix=m))['verts']:
        for f in v.link_faces: f.material_index = mi

# ---- Materiales de la nave ----
def hull(name, base, rough):
    m, n, l, out = mat(name); p = n.new('ShaderNodeBsdfPrincipled'); l.new(p.outputs[0], out.inputs[0])
    co = n.new('ShaderNodeTexCoord'); mp = n.new('ShaderNodeMapping'); l.new(co.outputs['Object'], mp.inputs[0])
    # Paneles: ladrillos vistos de costado, con tonos distintos y junta hundida.
    br = n.new('ShaderNodeTexBrick'); br.inputs['Scale'].default_value = 2.3; br.inputs['Mortar Size'].default_value = .012
    br.inputs['Color1'].default_value = (.55, .55, .55, 1); br.inputs['Color2'].default_value = (1, 1, 1, 1); br.inputs['Mortar'].default_value = (.12, .12, .12, 1)
    br.inputs['Brick Width'].default_value = .9; br.inputs['Row Height'].default_value = .42
    l.new(mp.outputs[0], br.inputs[0])
    ns = n.new('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value = 3.5; ns.inputs['Detail'].default_value = 9; l.new(co.outputs['Object'], ns.inputs[0])
    fine = n.new('ShaderNodeTexNoise'); fine.inputs['Scale'].default_value = 1.2; fine.inputs['Detail'].default_value = 12; fine.inputs['Roughness'].default_value = .75
    st = n.new('ShaderNodeMapping'); st.inputs['Scale'].default_value = (.5, 6, 6); l.new(co.outputs['Object'], st.inputs[0]); l.new(st.outputs[0], fine.inputs[0])
    wear = math_(n, l, 'MULTIPLY', math_(n, l, 'ADD', ns.outputs[0], fine.outputs[0]), .95)
    mix = n.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'; mix.inputs[0].default_value = 1
    mix.inputs[6].default_value = base; l.new(br.outputs[0], mix.inputs[7])
    mx2 = n.new('ShaderNodeVectorMath'); mx2.operation = 'SCALE'; l.new(mix.outputs[2], mx2.inputs[0]); l.new(wear, mx2.inputs['Scale'])
    l.new(mx2.outputs[0], p.inputs['Base Color']); p.inputs['Metallic'].default_value = .55
    l.new(math_(n, l, 'ADD', math_(n, l, 'MULTIPLY', ns.outputs[0], .4), rough - .2), p.inputs['Roughness'])
    bp = n.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = .5; bp.inputs['Distance'].default_value = .03
    l.new(br.outputs[1], bp.inputs['Height']); bp.invert = True; l.new(bp.outputs[0], p.inputs['Normal'])
    return m
M_HULL, M_DARK, M_LIGHT = hull('casco', (.36, .38, .42, 1), .5), hull('oscuro', (.09, .1, .125, 1), .45), hull('placa', (.62, .63, .65, 1), .45)
M_WIN, _ = emit('ventanas', WARM, 5); M_STRIP, _ = emit('franjas', CYAN, 7)
SHIP_MATS = [M_HULL, M_DARK, M_LIGHT, M_WIN, M_STRIP]

# ---- Nave ----
SHIP = bpy.data.objects.new('nave', None); COL.objects.link(SHIP)
def part(bm, name, mats, bevel=.018):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    o = link(me, name); o.parent = SHIP
    if bevel:
        b = o.modifiers.new('b', 'BEVEL'); b.width = bevel; b.segments = 1; b.limit_method = 'ANGLE'; b.angle_limit = .6
    return o
def nodriza():
    """La nodriza terrana del juego: su pintura y su relieve, vistos desde arriba, hechos volumen."""
    def px(f): i = bpy.data.images.load(f'{HERE}/{f}'); i.colorspace_settings.name = 'Non-Color'; return np.array(i.pixels[:], np.float32).reshape(i.size[1], i.size[0], 4)
    c, al = px('nodriza.webp'), px('nodriza_altura.webp')[..., 0]; Hh, Ww = c.shape[:2]; U = 100.0
    if al.shape != (Hh, Ww): al = al[np.linspace(0, al.shape[0] - 1, Hh).astype(int)][:, np.linspace(0, al.shape[1] - 1, Ww).astype(int)]
    green = c[..., 1] - np.maximum(c[..., 0], c[..., 2]); solid = green < .15
    def soft(f, n_):
        for _ in range(n_): f = (f + np.roll(f, 1, 0) + np.roll(f, -1, 0) + np.roll(f, 1, 1) + np.roll(f, -1, 1)) / 5
        return f
    st = 2; al = soft(al, 3)[::st, ::st]; on = solid[::st, ::st]; on[:, :1] = on[:1] = False; h_, w_ = on.shape
    paint = np.clip((np.minimum(c[..., 0], c[..., 2]) - c[..., 1]) * 2.2, 0, 1); lum = c[..., :3].mean(-1)
    out_ = np.ones((Hh, Ww, 4), np.float32); g = np.where(paint > .3, .62, c[..., 1]); out_[..., :3] = np.where((paint > .05)[..., None], g[..., None], c[..., :3])
    warm = np.clip((c[..., 0] - c[..., 2] - .22) * 4, 0, 1) * (paint < .05) * (c[..., 0] > .45); cold = np.clip((lum - .72) * 6, 0, 1) * (paint < .05)
    # Tinta de fondo hacia adentro del borde verde, para que no se vea un filo.
    rim = soft((green > .08).astype(np.float32), 3) > .02; out_[rim, :3] = np.minimum(out_[rim, :3], .16)
    def img(name, data, linear):
        i = bpy.data.images.new(name, Ww, Hh, float_buffer=False); i.colorspace_settings.name = 'Non-Color' if linear else 'sRGB'; i.pixels.foreach_set(data.astype(np.float32).ravel()); i.pack(); return i
    im_c = img('nod_c', out_, False); m4 = np.ones((Hh, Ww, 4), np.float32); m4[..., 0], m4[..., 1], m4[..., 2] = paint, warm, cold; im_m = img('nod_m', m4, True)
    top = .42 + 1.75 * al; low = -.34 - .75 * np.minimum(al, .55)
    idx = -np.ones((h_, w_), int); vis = np.zeros((h_, w_), bool); q = on[:-1, :-1] & on[1:, :-1] & on[:-1, 1:] & on[1:, 1:]
    for dy, dx in ((0, 0), (1, 0), (0, 1), (1, 1)): vis[dy:h_ - 1 + dy, dx:w_ - 1 + dx] |= q
    n_ = int(vis.sum()); idx[vis] = np.arange(n_); yy, xx = np.nonzero(vis); X = (xx * st - Ww / 2) / U; Y = (yy * st - Hh / 2) / U
    co = np.concatenate([np.stack([X, Y, top[vis]], 1), np.stack([X, Y, low[vis]], 1)])
    qy, qx = np.nonzero(q); A_, B_, C_, D_ = idx[qy, qx], idx[qy, qx + 1], idx[qy + 1, qx + 1], idx[qy + 1, qx]
    faces = [np.stack([A_, B_, C_, D_], 1), np.stack([D_, C_, B_, A_], 1) + n_]
    p = np.pad(q, 1); walls = []
    for (dy, dx), (a, b) in (((-1, 0), (A_, B_)), ((0, 1), (B_, C_)), ((1, 0), (C_, D_)), ((0, -1), (D_, A_))):
        e = ~p[qy + 1 + dy, qx + 1 + dx]; walls.append(np.stack([b[e], a[e], a[e] + n_, b[e] + n_], 1))
    nt = len(faces[0]); faces = np.concatenate(faces + walls); me = bpy.data.meshes.new('nodriza')
    me.from_pydata(co.tolist(), [], faces.tolist()); uv = me.uv_layers.new(); lv = np.zeros(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', lv)
    base = np.stack([np.tile(xx * st / Ww, 2), np.tile(yy * st / Hh, 2)], 1); uv.data.foreach_set('uv', base[lv].astype(np.float32).ravel())
    mi = np.ones(len(faces), np.int32); mi[:nt] = 0; me.polygons.foreach_set('material_index', mi); sm = np.zeros(len(faces), bool); sm[:2 * nt] = True; me.polygons.foreach_set('use_smooth', sm)
    m, n, l, out = mat('pintura'); P = n.new('ShaderNodeBsdfPrincipled'); l.new(P.outputs[0], out.inputs[0]); ic, ik = n.new('ShaderNodeTexImage'), n.new('ShaderNodeTexImage'); ic.image, ik.image = im_c, im_m
    sp = n.new('ShaderNodeSeparateColor'); l.new(ik.outputs[0], sp.inputs[0]); mx = n.new('ShaderNodeMix'); mx.data_type = 'RGBA'; l.new(sp.outputs[0], mx.inputs[0])
    gm = n.new('ShaderNodeGamma'); gm.inputs[1].default_value = .92; l.new(ic.outputs[0], gm.inputs[0]); cool = n.new('ShaderNodeVectorMath'); cool.operation = 'MULTIPLY'; cool.inputs[1].default_value = (.92, 1.02, 1.2); l.new(gm.outputs[0], cool.inputs[0]); l.new(cool.outputs[0], mx.inputs[6])
    ns = n.new('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value = 5; ns.inputs['Detail'].default_value = 12; ns.inputs['Roughness'].default_value = .75; cc = n.new('ShaderNodeTexCoord'); l.new(cc.outputs['Object'], ns.inputs[0])
    dy_ = n.new('ShaderNodeVectorMath'); dy_.operation = 'SCALE'; dy_.inputs[0].default_value = (.01, .27, .385); l.new(math_(n, l, 'ADD', .75, math_(n, l, 'MULTIPLY', ns.outputs[0], .5)), dy_.inputs['Scale']); l.new(dy_.outputs[0], mx.inputs[7]); l.new(mx.outputs[2], P.inputs['Base Color'])
    P.inputs['Metallic'].default_value = .35; l.new(math_(n, l, 'ADD', .38, math_(n, l, 'MULTIPLY', ns.outputs[0], .2)), P.inputs['Roughness'])
    bw = n.new('ShaderNodeRGBToBW'); l.new(ic.outputs[0], bw.inputs[0]); bp = n.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = .1; bp.inputs['Distance'].default_value = .05; l.new(bw.outputs[0], bp.inputs['Height']); l.new(bp.outputs[0], P.inputs['Normal'])
    # Luces: ventanas cálidas, tiras frías y la espina, que se enciende con la carga y corre hacia la proa.
    oz = n.new('ShaderNodeSeparateXYZ'); l.new(cc.outputs['Object'], oz.inputs[0]); near = math_(n, l, 'LESS_THAN', math_(n, l, 'ABSOLUTE', oz.outputs[1]), .36); mid = math_(n, l, 'MULTIPLY', math_(n, l, 'MULTIPLY', near, math_(n, l, 'LESS_THAN', oz.outputs[0], 4.9)), math_(n, l, 'GREATER_THAN', oz.outputs[0], -4.0))
    dark = math_(n, l, 'MULTIPLY', math_(n, l, 'SUBTRACT', .055, bw.outputs[0]), 22, True); ph = n.new('ShaderNodeValue'); key(ph.outputs[0], 'default_value', lambda t: -t * 9, 0, SHOT); wv = math_(n, l, 'POWER', math_(n, l, 'ADD', .5, math_(n, l, 'MULTIPLY', math_(n, l, 'SINE', math_(n, l, 'ADD', math_(n, l, 'MULTIPLY', oz.outputs[0], 2.6), ph.outputs[0])), .5)), 5)
    pw = n.new('ShaderNodeValue'); spine = math_(n, l, 'MULTIPLY', math_(n, l, 'MULTIPLY', math_(n, l, 'MULTIPLY', mid, dark), math_(n, l, 'ADD', .06, wv)), pw.outputs[0])
    e1 = n.new('ShaderNodeEmission'); e1.inputs[0].default_value = WARM; l.new(math_(n, l, 'MULTIPLY', sp.outputs[1], 7), e1.inputs[1]); e2 = n.new('ShaderNodeEmission'); e2.inputs[0].default_value = CYAN; l.new(math_(n, l, 'MULTIPLY', sp.outputs[2], 5), e2.inputs[1]); e3 = n.new('ShaderNodeEmission'); e3.inputs[0].default_value = SHOT_C; l.new(spine, e3.inputs[1])
    a1, a2 = n.new('ShaderNodeAddShader'), n.new('ShaderNodeAddShader'); l.new(P.outputs[0], a1.inputs[0]); l.new(e1.outputs[0], a1.inputs[1]); l.new(a1.outputs[0], a2.inputs[0]); l.new(e2.outputs[0], a2.inputs[1]); a3 = n.new('ShaderNodeAddShader'); l.new(a2.outputs[0], a3.inputs[0]); l.new(e3.outputs[0], a3.inputs[1]); l.new(a3.outputs[0], out.inputs[0])
    me.materials.append(m); me.materials.append(M_DARK); o = link(me, 'nodriza'); o.parent = SHIP
    # Costados: maquinaria, refuerzos y ventanas a lo largo del borde.
    bm = bmesh.new(); cols = [(x, np.nonzero(vis[:, x])[0]) for x in range(0, w_, 5)]
    for side in (0, -1):
        for x, r in cols:
            if len(r) == 0: continue
            X_, Y_ = (x * st - Ww / 2) / U, (r[side] * st - Hh / 2) / U
            if X_ < -5.2: continue
            d = -1 if side == 0 else 1
            box(bm, (X_, Y_ - d * .06, random.uniform(-.25, .32)), (random.uniform(.1, .5), .2, random.uniform(.04, .16)), random.choice((0, 0, 1, 2)))
            if random.random() < .55: box(bm, (X_, Y_ + d * .035, random.choice((-.12, .02, .16))), (.05, .035, .035), 3)
    part(bm, 'costados', SHIP_MATS); return pw.outputs[0]
if F0 <= (SHOT) * FPS:
    SPINE = nodriza()
    ENG = [(0, .12)]
    # Chorros: conos con emisión que se apaga hacia atrás.
    m, n, l, out = mat('chorro'); co = n.new('ShaderNodeTexCoord'); sp = n.new('ShaderNodeSeparateXYZ'); l.new(co.outputs['Generated'], sp.inputs[0])
    lw = n.new('ShaderNodeLayerWeight'); lw.inputs[0].default_value = .35
    a = math_(n, l, 'MULTIPLY', math_(n, l, 'POWER', sp.outputs[0], 5), math_(n, l, 'POWER', math_(n, l, 'SUBTRACT', 1, lw.outputs[1]), 1.6))
    e = n.new('ShaderNodeEmission'); e.inputs[0].default_value = CYAN; t = n.new('ShaderNodeBsdfTransparent'); ad = n.new('ShaderNodeAddShader')
    pw = n.new('ShaderNodeValue'); JET = pw.outputs[0]; l.new(math_(n, l, 'MULTIPLY', a, JET), e.inputs[1]); l.new(e.outputs[0], ad.inputs[0]); l.new(t.outputs[0], ad.inputs[1]); l.new(ad.outputs[0], out.inputs[0])
    bm = bmesh.new()
    for y, z in ENG: lathe(bm, [(-14.5, .08), (-10.5, .45), (-8.2, .95), (-6.6, 1.15)], 32, (0, y, z))
    part(bm, 'chorros', [m], 0)
    key(JET, 'default_value', lambda t: 9 * (1 - .82 * smooth(STOP - 1.2, STOP + .3, t)) * (1 + .1 * math.sin(t * 57)))
    # Llega de tres cuartos y termina casi de costado.
    SHIP.scale = (1, 1, 1); base = Vector((START.x + CROP - .1, .1, 0))
    def glide(t): return 1 - (1 - min(max((t - ARRIVE) / (STOP - ARRIVE), 0), 1)) ** 3
    SHIP.rotation_mode = 'XYZ'
    key(SHIP, 'location', lambda t: base + Vector((-34 * (1 - glide(t)) - .3 * smooth(CHARGE, PAN, t) - 1.1 * smooth(FIRE, FIRE + .3, t), 0, 7 * (1 - glide(t)))) + .015 * smooth(CHARGE, PAN, t) * Vector((math.sin(t * 71), math.cos(t * 83), 0)), 0, SHOT)
    key(SHIP, 'rotation_euler', lambda t: Euler((math.radians(-66 + 26 * glide(t)), math.radians(-32 + 14 * glide(t)), 0)), 0, SHOT)
    charge = lambda t: smooth(CHARGE, FIRE, t) ** 1.5 * (1 - smooth(FIRE, FIRE + .35, t))
    key(SPINE, 'default_value', lambda t: 7 * charge(t), 0, SHOT)
    # Chispas que caen hacia la boca.
    ms, _ = emit('chispa_carga', (1, .68, .2, 1), 16); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1); sm = bpy.data.meshes.new('chispa'); bm.to_mesh(sm); bm.free(); sm.materials.append(ms)
    for i in range(130):
        o = link(sm, 'c'); o.parent = SHIP; way = Vector((random.uniform(-.25, 1), random.gauss(0, 1), random.gauss(0, 1))).normalized(); far = random.uniform(2, 5); a = CHARGE + random.random() * 1.8; d = random.uniform(.5, .9)
        o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = way.to_track_quat('X', 'Y'); r = random.uniform(.008, .022)
        for f in range(int(a * FPS) - 1, int((a + d) * FPS) + 2):
            u = (f / FPS - a) / d; live = 0 < u < 1; u = min(max(u, 0), 1)
            o.location = Vector((7.3, 0, .3)) + way * far * (1 - u) ** 1.7; o.scale = (r * (4 + 14 * u), r, r) if live else (0, 0, 0); o.keyframe_insert('location', frame=f); o.keyframe_insert('scale', frame=f)
    for col, e, rot in (((1, .97, .93), 7.5, (-.62, .5, 0)), (CYAN[:3], 1.2, (2.5, -.7, 0)), ((.6, .5, 1), .8, (.9, -.4, 0))):
        ld = bpy.data.lights.new('sol', 'SUN'); ld.color = col; ld.energy = e; ld.angle = .02; o = link(ld, 'sol'); o.rotation_euler = rot

# ---- Cielo ----
def image(n, file):
    t = n.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f'{HERE}/{file}'); t.extension = 'EXTEND'; return t
def plane(name, x0, y1, w, h, z, m):
    me = bpy.data.meshes.new(name); me.from_pydata([(x0, y1 - h, z), (x0 + w, y1 - h, z), (x0 + w, y1, z), (x0, y1, z)], [], [(0, 1, 2, 3)])
    uv = me.uv_layers.new(); [setattr(uv.data[i], 'uv', c) for i, c in enumerate(((0, 0), (1, 0), (1, 1), (0, 1)))]; me.materials.append(m); o = link(me, name); return o
m, n, l, out = mat('cielo'); e = n.new('ShaderNodeEmission'); l.new(image(n, 'cielo.webp').outputs[0], e.inputs[0]); l.new(e.outputs[0], out.inputs[0])
sky = plane('cielo', -85, 34, 128, 53, -60, m)
for k in ('visible_diffuse', 'visible_glossy', 'visible_shadow'): setattr(sky, k, False)

# ---- Planeta: la misma lámina de la portada, en el mismo lugar ----
def art_uv(p): return ((p.x - ART_X) / ART_W, 1 - (ART_Y - p.y) / ART_H)
random.seed(11)      # igual en cada tanda, aunque no arme la nave
if F1 >= PAN * FPS:
    m, n, l, out = mat('planeta'); a, b = image(n, 'planeta_entero.webp'), image(n, '../../resources/menu/planeta_roto.webp')
    geo = n.new('ShaderNodeNewGeometry'); far = n.new('ShaderNodeVectorMath'); far.operation = 'DISTANCE'; l.new(geo.outputs['Position'], far.inputs[0]); far.inputs[1].default_value = HIT
    ns = n.new('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value = .8; ns.inputs['Detail'].default_value = 6; l.new(geo.outputs['Position'], ns.inputs[0])
    d = math_(n, l, 'ADD', far.outputs['Value'], math_(n, l, 'MULTIPLY', math_(n, l, 'SUBTRACT', ns.outputs[0], .5), 2.2))
    fr = n.new('ShaderNodeValue'); FRONT = fr.outputs[0]; open_ = math_(n, l, 'MULTIPLY', math_(n, l, 'SUBTRACT', FRONT, d), 2.5, True)
    mix = n.new('ShaderNodeMix'); mix.data_type = 'RGBA'; l.new(open_, mix.inputs[0]); l.new(a.outputs[0], mix.inputs[6]); l.new(b.outputs[0], mix.inputs[7])
    sp = n.new('ShaderNodeSeparateColor'); l.new(b.outputs[0], sp.inputs[0]); fire = math_(n, l, 'MULTIPLY', math_(n, l, 'SUBTRACT', sp.outputs[0], sp.outputs[2]), 2.5, True)
    ht = n.new('ShaderNodeValue'); HEAT = ht.outputs[0]
    e = n.new('ShaderNodeEmission'); l.new(mix.outputs[2], e.inputs[0]); l.new(math_(n, l, 'ADD', 1, math_(n, l, 'MULTIPLY', math_(n, l, 'MULTIPLY', fire, open_), HEAT)), e.inputs[1])
    uv = n.new('ShaderNodeUVMap'); sx = n.new('ShaderNodeSeparateXYZ'); l.new(uv.outputs[0], sx.inputs[0]); mr = n.new('ShaderNodeMapRange'); mr.interpolation_type = 'SMOOTHSTEP'; mr.inputs[2].default_value = .2; l.new(sx.outputs[0], mr.inputs[0])
    t = n.new('ShaderNodeBsdfTransparent'); ms = n.new('ShaderNodeMixShader'); l.new(mr.outputs[0], ms.inputs[0]); l.new(t.outputs[0], ms.inputs[1]); l.new(e.outputs[0], ms.inputs[2]); l.new(ms.outputs[0], out.inputs[0])
    plane('planeta', ART_X, ART_Y, ART_W, ART_H, 0, m)
    key(FRONT, 'default_value', lambda t: -3 + 5.2 * smooth(IMPACT, BURST, t) if t < BURST else 2.2 + 22 * smooth(BURST, BURST + .55, t), IMPACT - .1, BURST + .7)
    key(HEAT, 'default_value', lambda t: 2.5 * smooth(IMPACT, BURST, t) if t < BURST else 7 * math.exp(-(t - BURST) * 2.6) * (1 - smooth(BURST + 1.65, BURST + 2.25, t)), IMPACT - .1, BURST + 2.35)

    # ---- El incendio: nace en el golpe y cubre el planeta antes de que estalle ----
    CEN, RAD = Vector((10.401, -4.263, 0)), 10.194     # disco del planeta en la lámina
    m, n, l, out = mat('incendio'); val = lambda fn, a, b: (lambda v: (key(v.outputs[0], 'default_value', fn, a, b), v.outputs[0])[1])(n.new('ShaderNodeValue'))
    def vec(op, a, b=None, k=None):
        x = n.new('ShaderNodeVectorMath'); x.operation = op; l.new(a, x.inputs[0])
        if b is not None: x.inputs[1].default_value = b
        if k is not None: x.inputs['Scale'].default_value = k
        return x.outputs['Value' if op in ('LENGTH', 'DISTANCE') else 'Vector']
    def cloud(co, scale, detail, twist, w):
        x = n.new('ShaderNodeTexNoise'); x.noise_dimensions = '4D'; x.inputs['Scale'].default_value = scale; x.inputs['Detail'].default_value = detail; x.inputs['Roughness'].default_value = .62; x.inputs['Distortion'].default_value = twist
        l.new(co, x.inputs['Vector']); l.new(val(w, IMPACT - .1, BURST + 2.3), x.inputs['W']); return x.outputs[0]
    M = lambda op, a, b=None, c=False: math_(n, l, op, a, b, c)
    geo = n.new('ShaderNodeNewGeometry'); flat = vec('MULTIPLY', geo.outputs['Position'], (DIST / (DIST - .35),) * 2 + (0,))
    off = vec('SUBTRACT', flat, CEN); far = vec('LENGTH', off); rr = M('DIVIDE', far, RAD)
    # Coordenadas sobre la esfera: el fuego se curva con ella.
    sx = n.new('ShaderNodeSeparateXYZ'); l.new(off, sx.inputs[0]); cx = n.new('ShaderNodeCombineXYZ'); l.new(sx.outputs[0], cx.inputs[0]); l.new(sx.outputs[1], cx.inputs[1])
    l.new(M('SQRT', M('MAXIMUM', M('SUBTRACT', RAD * RAD, M('MULTIPLY', far, far)), 0)), cx.inputs[2]); ball = cx.outputs[0]
    reach = val(lambda t: -2 + 19 * min(max((t - IMPACT) / (BURST - .2 - IMPACT), 0), 1) ** 1.25, IMPACT - .1, BURST + 2.3)
    ahead = M('SUBTRACT', reach, M('ADD', vec('DISTANCE', flat, HIT), M('MULTIPLY', M('SUBTRACT', cloud(ball, .32, 7, .6, lambda t: t * .3), .5), 8)))
    hole = val(lambda t: -2 + 8.5 * smooth(BURST, BURST + .45, t), IMPACT - .1, BURST + 2.3)      # donde estalló ya no hay corteza que arda
    burn = M('MULTIPLY', M('MULTIPLY', ahead, 1.1, True), M('MULTIPLY', M('SUBTRACT', M('ADD', vec('DISTANCE', flat, HIT), M('MULTIPLY', M('SUBTRACT', cloud(ball, .9, 4, 0, lambda t: 0), .5), 4)), hole), .7, True)); edge = M('MULTIPLY', burn, M('SUBTRACT', 1, M('DIVIDE', ahead, 2.6), True))
    lick = cloud(ball, .85, 9, 1.3, lambda t: t * 1.1); inside = M('MULTIPLY', M('SUBTRACT', 1, rr), 70, True)
    heat = M('MULTIPLY', inside, M('ADD', M('MULTIPLY', burn, M('MULTIPLY', M('SUBTRACT', lick, .43), 3.6, True)), M('MULTIPLY', edge, M('MULTIPLY', lick, 1.5))))
    # Llamaradas que asoman por el borde y suben hacia afuera.
    up = M('SUBTRACT', far, RAD); nv = vec('NORMALIZE', off); ns_ = n.new('ShaderNodeVectorMath'); ns_.operation = 'SCALE'; l.new(nv, ns_.inputs[0]); l.new(M('ADD', RAD, M('SUBTRACT', M('MULTIPLY', up, .8), val(lambda t: t * 2.6, IMPACT - .1, BURST + 2.3))), ns_.inputs['Scale'])
    tongue = M('MULTIPLY', M('SUBTRACT', M('SUBTRACT', M('MULTIPLY', cloud(ns_.outputs[0], 1.1, 6, .5, lambda t: t * .5), 2.0), .72), M('DIVIDE', M('MAXIMUM', up, 0), .85)), 2.2, True)
    rim = M('MULTIPLY', M('SUBTRACT', 1, M('MULTIPLY', M('ABSOLUTE', up), 1.6), True), .35)
    heat = M('ADD', heat, M('MULTIPLY', M('SUBTRACT', 1, inside), M('MULTIPLY', burn, M('ADD', tongue, rim))))
    cr = n.new('ShaderNodeValToRGB'); q = cr.color_ramp; q.elements[0].color = (0, 0, 0, 1); q.elements[1].color = (1, .86, .5, 1)
    for at, c in ((.22, (.3, .012, .002, 1)), (.5, (1, .16, .012, 1)), (.78, (1, .5, .09, 1))): q.elements.new(at).color = c
    l.new(heat, cr.inputs[0]); live = val(lambda t: (1 - .3 * smooth(BURST, BURST + .3, t)) * (1 - smooth(BURST + .5, BURST + 2.2, t)), IMPACT - .1, BURST + 2.3)
    e = n.new('ShaderNodeEmission'); l.new(cr.outputs[0], e.inputs[0]); l.new(M('MULTIPLY', M('ADD', .7, M('MULTIPLY', heat, 1.3)), live), e.inputs[1])
    t = n.new('ShaderNodeBsdfTransparent'); l.new(M('SUBTRACT', 1, M('MULTIPLY', M('MULTIPLY', burn, inside), M('MULTIPLY', live, .8))), t.inputs[0])      # lo quemado queda negro
    ad = n.new('ShaderNodeAddShader'); l.new(e.outputs[0], ad.inputs[0]); l.new(t.outputs[0], ad.inputs[1]); l.new(ad.outputs[0], out.inputs[0])
    o = plane('incendio', ART_X - 2, ART_Y + 2, ART_W + 4, ART_H + 4, .35, m); o.visible_shadow = o.visible_diffuse = o.visible_glossy = False
    for f, h in ((0, True), (int(IMPACT * FPS), False), (int((BURST + 2.25) * FPS), True)): o.hide_render = h; o.keyframe_insert('hide_render', frame=f)

    # ---- Placas de corteza ----
    def px(f):
        i = bpy.data.images.load(f'{HERE}/{f}', check_existing=True); return np.array(i.pixels[:]).reshape(i.size[1], i.size[0], 4)[..., :3]
    ro, en = px('planeta_roto_vivo.webp'), px('planeta_entero.webp'); diff = np.abs(ro - en).sum(-1)
    def lost(p, r):
        u, v = art_uv(p); x, y, q = int(u * 1536), int(v * 1024), int(r / ART_H * 1024 * .7)
        if not (0 <= y < 1024 and 0 <= x < 1536 + q): return 0
        w = diff[max(y - q, 0):y + q, max(x - q, 0):x + q]; return w.mean() if w.size else 0
    m, n, l, out = mat('corteza'); im = image(n, 'planeta_entero.webp'); uv = n.new('ShaderNodeUVMap'); l.new(uv.outputs[0], im.inputs[0])
    tan = n.new('ShaderNodeHueSaturation'); l.new(im.outputs[0], tan.inputs['Color'])
    key(tan.inputs['Saturation'], 'default_value', lambda t: 1 - .85 * smooth(IMPACT + .4, BURST - .2, t), IMPACT, BURST); key(tan.inputs['Value'], 'default_value', lambda t: 1 - .72 * smooth(IMPACT + .4, BURST - .2, t), IMPACT, BURST)      # se carbonizan bajo el fuego
    p = n.new('ShaderNodeBsdfPrincipled'); l.new(tan.outputs[0], p.inputs['Base Color']); p.inputs['Roughness'].default_value = .8; p.inputs['Specular IOR Level'].default_value = .1; l.new(tan.outputs[0], p.inputs['Emission Color']); p.inputs['Emission Strength'].default_value = 1; l.new(p.outputs[0], out.inputs[0]); M_TOP = m
    m, n, l, out = mat('roca'); p = n.new('ShaderNodeBsdfPrincipled'); co = n.new('ShaderNodeTexCoord'); ns = n.new('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value = 5; ns.inputs['Detail'].default_value = 10; ns.inputs['Roughness'].default_value = .7
    st = n.new('ShaderNodeMapping'); st.inputs['Scale'].default_value = (1, 1, 2.6); l.new(co.outputs['Object'], st.inputs[0]); l.new(st.outputs[0], ns.inputs[0])
    cr = n.new('ShaderNodeValToRGB'); cr.color_ramp.elements[0].position = .35; cr.color_ramp.elements[0].color = (.012, .009, .009, 1); cr.color_ramp.elements[1].position = .7; cr.color_ramp.elements[1].color = (.13, .085, .06, 1); l.new(ns.outputs[0], cr.inputs[0]); l.new(cr.outputs[0], p.inputs['Base Color']); p.inputs['Roughness'].default_value = .95
    sz = n.new('ShaderNodeSeparateXYZ'); l.new(co.outputs['Object'], sz.inputs[0]); deep = math_(n, l, 'POWER', math_(n, l, 'MULTIPLY', sz.outputs[2], -1.6, True), 2.2)
    vo = n.new('ShaderNodeTexVoronoi'); vo.feature = 'DISTANCE_TO_EDGE'; vo.inputs['Scale'].default_value = 1.9; wv = n.new('ShaderNodeVectorMath'); wv.operation = 'ADD'; w2 = n.new('ShaderNodeVectorMath'); w2.operation = 'SCALE'; w2.inputs['Scale'].default_value = .55; l.new(ns.outputs['Color'], w2.inputs[0]); l.new(co.outputs['Object'], wv.inputs[0]); l.new(w2.outputs[0], wv.inputs[1]); l.new(wv.outputs[0], vo.inputs['Vector'])
    vein = math_(n, l, 'POWER', math_(n, l, 'SUBTRACT', 1, math_(n, l, 'MULTIPLY', vo.outputs[0], 17), True), 3)      # grietas al rojo que se enfrían
    cl = n.new('ShaderNodeValue'); key(cl.outputs[0], 'default_value', lambda t: 7 * math.exp(-max(t - BURST, 0) * 1.3), BURST - .1, BURST + 2.45)
    gl = math_(n, l, 'MULTIPLY', math_(n, l, 'MULTIPLY', math_(n, l, 'ADD', vein, math_(n, l, 'MULTIPLY', deep, .12)), math_(n, l, 'POWER', math_(n, l, 'MULTIPLY', ns.outputs[0], 1.8), 7)), cl.outputs[0]); p.inputs['Emission Color'].default_value = (1, .2, .03, 1); l.new(gl, p.inputs['Emission Strength'])
    bp = n.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = 1; bp.inputs['Distance'].default_value = .12; l.new(ns.outputs[0], bp.inputs['Height']); l.new(bp.outputs[0], p.inputs['Normal']); l.new(p.outputs[0], out.inputs[0]); M_ROCK = m
    R = .62
    def warp(v):
        """Rompe la cuadrícula: placas vecinas comparten el mismo canto irregular."""
        a, b = Vector((v.x * 1.3, v.y * 1.3, 3.3)), Vector((v.x * 5, v.y * 5, 7.1)); o = Vector((40, 9, 2))
        return Vector((v.x + .62 * noise.noise(a) + .16 * noise.noise(b), v.y + .62 * noise.noise(a + o) + .16 * noise.noise(b + o), 0))
    def slab(cor, c):
        """Placa con canto roto: capas que se estrechan hacia abajo."""
        bm = bmesh.new(); ring = []
        for a, b in zip(cor, cor[1:] + cor[:1]):
            for k in range(8): ring.append(warp(a.lerp(b, k / 8)))
        deep = random.uniform(.3, .75); rows = []
        for j in range(5):
            g = j / 4; rows.append([bm.verts.new((q - c) * (1 - .3 * g * g) + (Vector((random.gauss(0, .035), random.gauss(0, .035), random.gauss(0, .03))) if j else Vector()) + Vector((0, 0, -deep * g))) for q in ring])
        bm.faces.new(rows[0]).material_index = 0; bm.faces.new(rows[-1][::-1]).material_index = 1
        for a, b in zip(rows, rows[1:]):
            for k in range(len(ring)): bm.faces.new((a[k], b[k], b[(k + 1) % len(ring)], a[(k + 1) % len(ring)])).material_index = 1
        uvl = bm.loops.layers.uv.new()
        for f in bm.faces:
            for lp in f.loops: lp[uvl].uv = art_uv(lp.vert.co + c)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); me = bpy.data.meshes.new('placa'); bm.to_mesh(me); bm.free(); me.materials.append(M_TOP); me.materials.append(M_ROCK); return link(me, 'placa')
    count = 0
    for i in range(-3, 14):
        for j in range(-2, 14):
            cx = ART_X + .5 * ART_W + i * R * 1.5; cy = ART_Y + .4 - (j + .5 * (i % 2)) * R * math.sqrt(3); c = Vector((cx, cy, 0))
            if lost(c, R) < .24: continue
            cor = [Vector((cx + R * math.cos(k * math.tau / 6), cy + R * math.sin(k * math.tau / 6), 0)) for k in range(6)]
            k = random.randrange(6); cor = cor[k:] + cor[:k]; r = random.random()
            pieces = [cor] if r < .35 else ([cor[:4], [cor[3], cor[4], cor[5], cor[0]]] if r < .75 else [[cor[0], cor[1], cor[2]], [cor[0], cor[2], cor[3], cor[4]], [cor[0], cor[4], cor[5]]])
            for q in pieces:
                c = warp(sum(q, Vector()) / len(q)); o = slab(q, c); o.rotation_mode = 'QUATERNION'; count += 1
                for f, h in ((0, True), (int(IMPACT * FPS), False)): o.hide_render = h; o.keyframe_insert('hide_render', frame=f)     # antes del golpe la luz de la nave las delataría
                off = c - HIT; dist = off.length; way = Vector((off.x, off.y, 0)).normalized() if dist > .05 else Vector((0, 1, 0))
                v = way * random.uniform(2.6, 6.5) * (1.25 - min(dist, 5) * .1) + Vector((random.gauss(-.5, .7), random.gauss(.2, .7), random.uniform(2.5, 9)))
                ax = Vector((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, .5))).normalized(); w = random.uniform(.5, 2.8); a = BURST + dist * .045 + random.random() * .05
                for f in range(int(IMPACT * FPS) - 1, int((BURST + 2.45) * FPS)):
                    t = f / FPS; u = max(t - a, 0); s = u * (.35 + .65 * min(u * 3, 1)); near = max(1 - dist / 3.2, 0)
                    lift = .1 * smooth(IMPACT, BURST, t) * near; tr = lift * .12
                    o.location = c + way * lift * .6 + Vector((math.sin(t * 90 + cx), math.cos(t * 80 + cy), 0)) * tr + Vector((0, 0, .012 + lift)) + v * s
                    o.rotation_quaternion = Quaternion(ax, w * s); k = (1 - .05 * near * smooth(IMPACT, BURST, t)) * (1 - smooth(1.5, 2.3, u)); o.scale = (k, k, k)
                    for p_ in ('location', 'rotation_quaternion', 'scale'): o.keyframe_insert(p_, frame=f)
    print('PLACAS', count)
    # Rocas sueltas.
    for i in range(170):
        if i < 6:
            bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1)
            for v in bm.verts: v.co *= 1 + .55 * noise.noise(v.co * 1.3 + Vector((i * 9, 0, 0))) + .2 * noise.noise(v.co * 4 + Vector((i * 5, 3, 0)))
            me = bpy.data.meshes.new('roca'); bm.to_mesh(me); bm.free(); me.materials.append(M_ROCK); ROCKS = (ROCKS if i else []) + [me]
        o = link(random.choice(ROCKS), 'roca'); r = .025 + .13 * random.random() ** 3; ang = random.random() * math.tau; v = Vector((math.cos(ang), math.sin(ang), 0)) * random.uniform(2, 11) + Vector((-.6, .2, random.uniform(1, 11))); w = random.uniform(1, 6)
        for f in range(int(BURST * FPS), int((BURST + 2.45) * FPS)):
            u = max(f / FPS - BURST, 0); k = r * min(u * 12, 1) * (1 - smooth(1.5, 2.3, u)); o.location = HIT + v * (u ** .85) + Vector((0, 0, .1)); o.rotation_euler = (w * u, w * .7 * u, i); o.scale = (k, k, k)
            for p_ in ('location', 'rotation_euler', 'scale'): o.keyframe_insert(p_, frame=f)
    # Chispas.
    ms, _ = emit('chispa', (1, .42, .1, 1), 14); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1); sm = bpy.data.meshes.new('brasa'); bm.to_mesh(sm); bm.free(); sm.materials.append(ms)
    for i in range(420):
        o = link(sm, 'b'); way = Vector((random.gauss(0, 1), random.gauss(0, 1), random.uniform(.1, 1.4))).normalized(); far = random.uniform(2, 15); L = random.uniform(.6, 1.9); r = random.uniform(.007, .022); o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = way.to_track_quat('X', 'Y')
        for f in range(int(BURST * FPS), int((BURST + L) * FPS) + 2, 1):
            u = min(max((f / FPS - BURST) / L, 0), 1); o.location = HIT + way * far * (1 - (1 - u) ** 2.4); o.scale = (r * (3 + 22 * (1 - u) ** 2), r, r) if 0 < u < 1 else (0, 0, 0); o.keyframe_insert('location', frame=f); o.keyframe_insert('scale', frame=f)
    # Bola de fuego: volumen con ruido, que se abre y se apaga.
    m, n, l, out = mat('fuego'); co = n.new('ShaderNodeTexCoord'); ns = n.new('ShaderNodeTexNoise'); ns.noise_dimensions = '4D'; ns.inputs['Scale'].default_value = 1.7; ns.inputs['Detail'].default_value = 7; ns.inputs['Roughness'].default_value = .62; ns.inputs['Distortion'].default_value = .5
    l.new(co.outputs['Object'], ns.inputs['Vector']); key(ns.inputs['W'], 'default_value', lambda t: t * .9, BURST - .1, BURST + 2.05)
    ln = n.new('ShaderNodeVectorMath'); ln.operation = 'LENGTH'; l.new(co.outputs['Object'], ln.inputs[0])
    th = n.new('ShaderNodeValue'); THIN = th.outputs[0]
    body = math_(n, l, 'MULTIPLY', math_(n, l, 'SUBTRACT', math_(n, l, 'SUBTRACT', math_(n, l, 'MULTIPLY', ns.outputs[0], 2.1), math_(n, l, 'POWER', ln.outputs['Value'], 2.0)), THIN), 3, True)
    cr = n.new('ShaderNodeValToRGB'); q = cr.color_ramp; q.elements[0].color = (.5, .03, .005, 1); q.elements[1].color = (1, .72, .3, 1); q.elements.new(.45).color = (1, .22, .03, 1); l.new(body, cr.inputs[0])
    vol = n.new('ShaderNodeVolumePrincipled'); vol.inputs['Color'].default_value = (.05, .035, .03, 1); l.new(math_(n, l, 'MULTIPLY', body, 2.2), vol.inputs['Density']); l.new(cr.outputs[0], vol.inputs['Emission Color'])
    ps = n.new('ShaderNodeValue'); GLOW = ps.outputs[0]; l.new(math_(n, l, 'MULTIPLY', math_(n, l, 'POWER', body, 1.6), GLOW), vol.inputs['Emission Strength']); l.new(vol.outputs[0], out.inputs['Volume'])
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.3); me = bpy.data.meshes.new('fuego'); bm.to_mesh(me); bm.free(); me.materials.append(m); o = link(me, 'fuego'); o.location = HIT + Vector((0, 0, .5))
    key(o, 'scale', lambda t: Vector((1, 1, .8)) * (.001 + 4.6 * (1 - math.exp(-max(t - BURST, 0) * 2.6))), BURST - .1, BURST + 2.05)
    key(THIN, 'default_value', lambda t: .12 + 1.75 * smooth(BURST + .15, BURST + 1.45, t), BURST - .1, BURST + 2.05); key(GLOW, 'default_value', lambda t: 26 * math.exp(-max(t - BURST, 0) * 2.2) + 1, BURST - .1, BURST + 2.05)
    for f, h in ((0, True), (int(BURST * FPS), False), (int((BURST + 1.5) * FPS), True)): o.hide_render = h; o.keyframe_insert('hide_render', frame=f)
    # Resplandor del golpe y de la explosión; ilumina placas y rocas.
    for z, k, d in ((1.2, 2600, 2.2), (3.5, 5200, 4.5)):
        ld = bpy.data.lights.new('golpe', 'POINT'); ld.color = (1, .5, .2); ld.shadow_soft_size = .6; o = link(ld, 'golpe'); o.location = HIT + Vector((0, 0, z))
        key(ld, 'energy', lambda t, k=k, d=d: 0 if t < IMPACT else (k * .1 * smooth(IMPACT, BURST, t) if t < BURST else k * math.exp(-(t - BURST) * d)), IMPACT - .1, BURST + 2.45)
    m, n, l, out = mat('halo'); g = n.new('ShaderNodeTexGradient'); g.gradient_type = 'SPHERICAL'; co = n.new('ShaderNodeTexCoord'); l.new(co.outputs['Object'], g.inputs[0])
    e = n.new('ShaderNodeEmission'); hv = n.new('ShaderNodeValue'); HALO = hv.outputs[0]; l.new(math_(n, l, 'MULTIPLY', math_(n, l, 'POWER', g.outputs[1], 3), HALO), e.inputs[1]); hc = e.inputs[0]; t = n.new('ShaderNodeBsdfTransparent'); ad = n.new('ShaderNodeAddShader'); l.new(e.outputs[0], ad.inputs[0]); l.new(t.outputs[0], ad.inputs[1]); l.new(ad.outputs[0], out.inputs[0])
    o = plane('halo', -1, 1, 2, 2, 0, m); o.location = HIT + Vector((0, 0, 2.2))
    key(o, 'scale', lambda t: Vector((1, 1, 1)) * (.01 + (1.5 * smooth(IMPACT - .02, IMPACT + .1, t) + 3.4 * math.exp(-max(t - IMPACT, 0) * 7) * smooth(IMPACT - .03, IMPACT + .03, t) + 1.9 * smooth(IMPACT, BURST, t)) if t < BURST else 3.4 + 9 * (1 - math.exp(-(t - BURST) * 6))), IMPACT - .1, BURST + 2.05)
    key(HALO, 'default_value', lambda t: 1.3 + 7 * math.exp(-max(t - IMPACT, 0) * 7) + 2.6 * smooth(IMPACT, BURST, t) if t < BURST else 15 * math.exp(-(t - BURST) * 8), IMPACT - .1, BURST + 2.05)
    key(hc, 'default_value', lambda t: tuple(a + (b - a) * smooth(IMPACT, BURST, t) for a, b in zip((1, .5, .16, 1), (1, .72, .4, 1))), IMPACT - .1, BURST)
    # Onda de choque.
    m, n, l, out = mat('onda'); co = n.new('ShaderNodeTexCoord'); ln = n.new('ShaderNodeVectorMath'); ln.operation = 'LENGTH'; l.new(co.outputs['Object'], ln.inputs[0]); ns = n.new('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value = 5; ns.inputs['Detail'].default_value = 5; l.new(co.outputs['Object'], ns.inputs[0])
    rim = math_(n, l, 'POWER', math_(n, l, 'SUBTRACT', 1, math_(n, l, 'MULTIPLY', math_(n, l, 'ABSOLUTE', math_(n, l, 'SUBTRACT', ln.outputs['Value'], .9)), 9), True), 4)
    trail = math_(n, l, 'MULTIPLY', math_(n, l, 'POWER', math_(n, l, 'MULTIPLY', ln.outputs['Value'], math_(n, l, 'LESS_THAN', ln.outputs['Value'], .9)), 7), .35)
    e = n.new('ShaderNodeEmission'); e.inputs[0].default_value = (1, .5, .2, 1); ov = n.new('ShaderNodeValue'); WAVE = ov.outputs[0]; l.new(math_(n, l, 'MULTIPLY', math_(n, l, 'MULTIPLY', math_(n, l, 'ADD', rim, trail), math_(n, l, 'POWER', math_(n, l, 'MULTIPLY', ns.outputs[0], 1.7), 2)), WAVE), e.inputs[1]); t = n.new('ShaderNodeBsdfTransparent'); ad = n.new('ShaderNodeAddShader'); l.new(e.outputs[0], ad.inputs[0]); l.new(t.outputs[0], ad.inputs[1]); l.new(ad.outputs[0], out.inputs[0])
    o = plane('onda', -1, 1, 2, 2, 0, m); o.location = HIT + Vector((0, 0, 2.5)); o.rotation_euler = (math.radians(-62), math.radians(24), 0)
    key(o, 'scale', lambda t: Vector((1, 1, 1)) * (.01 + 19 * (1 - math.exp(-max(t - BURST, 0) * 1.7))), BURST - .1, BURST + 2.05); key(WAVE, 'default_value', lambda t: 0 if t < BURST else 5 * math.exp(-(t - BURST) * 3), BURST - .1, BURST + 2.05)

# ---- El disparo: el mismo de la partida, filmado por `disparo.gd` ----
if F1 >= CHARGE * FPS and F0 <= (IMPACT + .2) * FPS:
    BOW = Vector((START.x + CROP - .4, .1, 0)) + Euler((math.radians(-40), math.radians(-18), 0)).to_matrix() @ Vector((7.5, 0, .3)) + Vector((0, 0, .9))
    AIM = HIT + Vector((0, 0, 1.1)); FIRST = int(CHARGE * FPS)
    gone = lambda t: min(max((t - FIRE) / (IMPACT - FIRE), 0), 1) ** 1.15
    grown = lambda t: .02 + .98 * smooth(CHARGE, FIRE, t) ** 1.5
    m, n, l, out = mat('disparo'); im = n.new('ShaderNodeTexImage'); im.image = bpy.data.images.load(f'{OUT}_disparo/0001.png'); im.image.source = 'SEQUENCE'; im.image.alpha_mode = 'CHANNEL_PACKED'; im.extension = 'CLIP'
    im.image_user.frame_start = FIRST; im.image_user.frame_duration = len(os.listdir(f'{OUT}_disparo')); im.image_user.use_auto_refresh = True
    e = n.new('ShaderNodeEmission'); l.new(im.outputs[0], e.inputs[0]); e.inputs[1].default_value = 1.05; t = n.new('ShaderNodeBsdfTransparent'); l.new(math_(n, l, 'SUBTRACT', 1, im.outputs[1]), t.inputs[0])
    ad = n.new('ShaderNodeAddShader'); l.new(e.outputs[0], ad.inputs[0]); l.new(t.outputs[0], ad.inputs[1]); l.new(ad.outputs[0], out.inputs[0])
    # La cabeza está al 80 % del cuadro, que mide 22,4 x 9,6 radios.
    o = plane('disparo', -.8 * 22.4, 4.8, 22.4, 9.6, 0, m); o.visible_shadow = o.visible_diffuse = o.visible_glossy = False
    o.rotation_euler = (0, 0, math.atan2(AIM.y - BOW.y, AIM.x - BOW.x))
    key(o, 'location', lambda t: BOW.lerp(AIM, gone(t)), CHARGE - .1, IMPACT + .2)
    key(o, 'scale', lambda t: Vector((1, 1, 1)) * SHOT_R * grown(t) * (1 - smooth(IMPACT - .02, IMPACT + .16, t) * .999), CHARGE - .1, IMPACT + .2)
    for f, h in ((0, True), (FIRST, False), (int((IMPACT + .17) * FPS), True)): o.hide_render = h; o.keyframe_insert('hide_render', frame=f)
    ld = bpy.data.lights.new('carga', 'POINT'); ld.color = (1, .5, .16); ld.shadow_soft_size = .4; o = link(ld, 'carga')
    key(o, 'location', lambda t: BOW.lerp(AIM, gone(t)) + Vector((.6, 0, .4)), CHARGE - .1, IMPACT + .2)
    key(ld, 'energy', lambda t: 1500 * grown(t) * (1 - smooth(IMPACT, IMPACT + .1, t)), CHARGE - .1, IMPACT + .2)

# ---- Cámara ----
cd = bpy.data.cameras.new('camara'); cd.sensor_width = 36; cd.lens = 36 * DIST / W; cd.clip_end = 400; cam = link(cd, 'camara'); S.camera = cam
def shake(t):
    f = .035 * smooth(CHARGE + .8, PAN, t) * (1 - smooth(PAN, SHOT, t))
    if t >= FIRE: f += .13 * math.exp(-(t - FIRE) * 6)
    if t >= IMPACT: f += .06 * math.exp(-(t - IMPACT) * 5)
    if t < BURST: f += .035 * smooth(IMPACT + .3, BURST, t)
    if t >= BURST: f += .26 * math.exp(-(t - BURST) * 2.8)
    return Vector((math.sin(t * 61), math.cos(t * 53), 0)) * f * (1 - smooth(BURST + 1.45, BURST + 2.05, t))
# Baja, espera a la nave y corre recto a la derecha.
key(cam, 'location', lambda t: Vector((START.x * (1 - smooth(PAN, SHOT + .05, t)), START.y * (1 - smooth(0, DOWN, t)), DIST + BACK * (1 - smooth(PAN, SHOT + .05, t)))) + shake(t))

# ---- Salida ----
S.frame_start, S.frame_end, S.frame_step = F0, F1, STEP
S.render.fps = FPS; S.render.resolution_x, S.render.resolution_y = 2048, 864; S.render.resolution_percentage = int(100 * SCALE)
S.render.engine = 'CYCLES'; pref = bpy.context.preferences.addons['cycles'].preferences; pref.compute_device_type = 'OPTIX'; pref.get_devices()
for d in pref.devices: d.use = d.type == 'OPTIX'
C = S.cycles; C.device = 'GPU'; C.samples = SPP; C.use_adaptive_sampling = True; C.use_denoising = True; C.denoiser = 'OPTIX'; C.max_bounces = 5; C.transparent_max_bounces = 24; C.volume_bounces = 0; C.sample_clamp_indirect = 4
S.render.use_motion_blur = True; S.render.motion_blur_shutter = .5; S.render.use_persistent_data = True
S.view_settings.view_transform = 'Standard'
S.world = bpy.data.worlds.new('w'); S.world.use_nodes = True; S.world.node_tree.nodes['Background'].inputs[0].default_value = (.012, .016, .035, 1)
g = bpy.data.node_groups.new('brillo', 'CompositorNodeTree'); g.interface.new_socket('Image', in_out='OUTPUT', socket_type='NodeSocketColor'); S.compositing_node_group = g
rl = g.nodes.new('CompositorNodeRLayers'); gl = g.nodes.new('CompositorNodeGlare'); go = g.nodes.new('NodeGroupOutput')
gl.inputs['Type'].default_value = 'Bloom'; gl.inputs['Threshold'].default_value = 1.15; gl.inputs['Strength'].default_value = .3; gl.inputs['Size'].default_value = .62; gl.inputs['Maximum'].default_value = 14; gl.inputs['Clamp'].default_value = True
g.links.new(rl.outputs[0], gl.inputs[0]); g.links.new(gl.outputs[0], go.inputs[0])
S.render.image_settings.file_format = 'PNG'; S.render.filepath = OUT + '/'
bpy.ops.render.render(animation=True)
