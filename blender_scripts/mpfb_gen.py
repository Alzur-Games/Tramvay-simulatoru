# MPFB2 əsaslı realistik insan generatoru (Tramvay Problemi, 7.D).
# İstifadə (Blender): G={}; exec(open(PATH).read(), G);  G['build_person']('V0')
import bpy, bmesh, math, os
import numpy as np
from mathutils import Vector, Matrix

ROOT = '/home/dragon/Tranvay simulatoru/trolley-simulator'
OUT_DIR = ROOT + '/assets/models/people'
TEX_DIR = '/tmp/mpfb_tex'
COL = 'MPFB_WORK'
RIG_NAME = 'PERSON_Rig'

# ---------------------------------------------------------------- ümumi
def col():
    c = bpy.data.collections.get(COL)
    if not c:
        c = bpy.data.collections.new(COL); bpy.context.scene.collection.children.link(c)
    return c

def link(ob):
    for c in list(ob.users_collection): c.objects.unlink(ob)
    col().objects.link(ob)
    return ob

def activate(ob):
    if bpy.context.object and bpy.context.object.mode != 'OBJECT':
        bpy.ops.object.mode_set(mode='OBJECT')
    for o in bpy.context.view_layer.objects: o.select_set(False)
    bpy.context.view_layer.objects.active = ob; ob.select_set(True)

def coords(ob):
    a = np.zeros(len(ob.data.vertices) * 3); ob.data.vertices.foreach_get('co', a); return a.reshape(-1, 3)

def set_coords(ob, a):
    ob.data.vertices.foreach_set('co', np.asarray(a, dtype=np.float64).ravel()); ob.data.update()

def group_members(ob, names, thr=0.5):
    gi = {ob.vertex_groups[n].index for n in names if n in ob.vertex_groups}
    out = []
    for v in ob.data.vertices:
        for g in v.groups:
            if g.group in gi and g.weight > thr: out.append(v.index); break
    return out

def copy_subset(src, keep_idx, name):
    """src mesh-inin yalnız keep_idx təpələrini (və tam daxil olan üzləri) saxlayan yeni obyekt."""
    me = src.data.copy(); ob = bpy.data.objects.new(name, me); link(ob)
    ob.matrix_world = src.matrix_world.copy()
    keep = np.zeros(len(me.vertices), bool); keep[keep_idx] = True
    b = bmesh.new(); b.from_mesh(me); b.verts.ensure_lookup_table()
    bmesh.ops.delete(b, geom=[v for v in b.verts if not keep[v.index]], context='VERTS')
    b.to_mesh(me); b.free()
    return ob

def delete_verts(ob, mask):
    b = bmesh.new(); b.from_mesh(ob.data); b.verts.ensure_lookup_table()
    bmesh.ops.delete(b, geom=[v for v in b.verts if mask[v.index]], context='VERTS')
    b.to_mesh(ob.data); b.free(); ob.data.update()

# ---------------------------------------------------------------- MPFB əsas
def _rotate_pb(pb, frm, to):
    q = (frm).normalized().rotation_difference(to.normalized())
    h = pb.matrix.to_translation()
    pb.matrix = Matrix.Translation(h) @ q.to_matrix().to_4x4() @ Matrix.Translation(-h) @ pb.matrix
    bpy.context.view_layer.update()

def make_base(name, macro, face=None, arm_out=7.0, leg_out=1.5):
    from bl_ext.blender_org.mpfb.services.humanservice import HumanService
    from bl_ext.blender_org.mpfb.services.targetservice import TargetService
    md = TargetService.get_default_macro_info_dict()
    macro = dict(macro)
    race = macro.pop('race', None)
    md.update(macro)
    md['race'] = race or {'asian': 0.04, 'caucasian': 0.92, 'african': 0.04}
    bm = HumanService.create_human(mask_helpers=False, detailed_helpers=True, extra_vertex_groups=True,
                                   feet_on_ground=True, scale=0.1, macro_detail_dict=md)
    link(bm); bm.name = 'MB_' + name
    tdir = '/home/dragon/.config/blender/5.3/extensions/blender_org/mpfb/data/targets/'
    for t, wv in (face or {}).items():
        if abs(wv) < 1e-3: continue
        TargetService.load_target(bm, tdir + t + '.target.gz', weight=wv)
    TargetService.bake_targets(bm)
    rig = HumanService.add_builtin_rig(bm, 'default')
    link(rig)
    bpy.context.view_layer.update()
    P = rig.pose.bones
    for s, sg in (('L', 1), ('R', -1)):
        a = math.radians(arm_out)
        _rotate_pb(P['upperarm01.' + s], P['lowerarm01.' + s].head - P['upperarm01.' + s].head,
                   Vector((sg * math.sin(a), 0, -math.cos(a))))
        _rotate_pb(P['lowerarm01.' + s], P['wrist.' + s].head - P['lowerarm01.' + s].head,
                   Vector((sg * math.sin(a + math.radians(2)), -math.sin(math.radians(6)), -math.cos(a))))
        l = math.radians(leg_out)
        _rotate_pb(P['upperleg01.' + s], P['lowerleg01.' + s].head - P['upperleg01.' + s].head,
                   Vector((sg * math.sin(l), 0.0, -math.cos(l))))
        _rotate_pb(P['lowerleg01.' + s], P['foot.' + s].head - P['lowerleg01.' + s].head,
                   Vector((sg * math.sin(l), 0.03, -math.cos(l))))
    for m in list(bm.modifiers):
        if m.type != 'ARMATURE': bm.modifiers.remove(m)
    activate(bm)
    bpy.ops.object.modifier_apply(modifier=bm.modifiers[0].name)
    bpy.data.objects.remove(rig, do_unlink=True)
    c = coords(bm); body = group_members(bm, ['body'])
    c[:, 2] -= c[body, 2].min(); set_coords(bm, c)
    return bm

def joints(bm):
    c = coords(bm); J = {}
    for vg in bm.vertex_groups:
        if vg.name.startswith('joint-'):
            idx = group_members(bm, [vg.name])
            if idx: J[vg.name[6:]] = Vector(c[idx].mean(0))
    return J

# MPFB sümük qrupları -> PERSON_Rig 11 sümüyü
def map_bone(n):
    s = n[-2:] if n[-2:] in ('.L', '.R') else ''
    b = n[:-2] if s else n
    side = s[1:] if s else ''
    if b in ('root', 'pelvis', 'spine05', 'genitals'): return 'hips'
    if b.startswith('spine') or b in ('breast', 'clavicle', 'shoulder01', 'nipple', 'nippleTip'): return 'spine'
    if b in ('scalp', 'oculi01', 'oculi02'): return 'head'
    if b.startswith('upperarm'): return 'upper_arm_' + side
    if b.startswith('lowerarm') or b == 'wrist' or b.startswith('finger') or b.startswith('metacarpal'): return 'forearm_' + side
    if b.startswith('upperleg'): return 'thigh_' + side
    if b.startswith('lowerleg') or b == 'foot' or b.startswith('toe'): return 'shin_' + side
    if b.startswith('neck') or b in ('head', 'jaw') or b.startswith(('eye', 'tongue', 'levator', 'oris', 'orbicularis',
            'risorius', 'temporalis', 'special', 'cheek', 'nose', 'lip', 'mouth', 'ear', 'brow', 'chin')): return 'head'
    return None

BONES11 = ['hips', 'spine', 'head', 'upper_arm_L', 'forearm_L', 'upper_arm_R', 'forearm_R', 'thigh_L', 'shin_L', 'thigh_R', 'shin_R']

def remap_weights(ob):
    """MPFB sümük qruplarını 11 sümüyə toplayır (normallaşdırılmış), qalan qrupları silir."""
    nv = len(ob.data.vertices)
    W = {b: np.zeros(nv) for b in BONES11}
    gmap = {}
    for vg in ob.vertex_groups:
        t = map_bone(vg.name)
        if t in W: gmap[vg.index] = t
    for v in ob.data.vertices:
        for g in v.groups:
            t = gmap.get(g.group)
            if t: W[t][v.index] += g.weight
    keep_groups = {vg.name for vg in ob.vertex_groups if vg.index not in gmap}
    S = sum(W.values()); S[S == 0] = 1
    for vg in list(ob.vertex_groups):
        if vg.name not in keep_groups: ob.vertex_groups.remove(vg)
    for b in BONES11:
        w = W[b] / S; g = ob.vertex_groups.new(name=b)
        for i in np.nonzero(w > 0.002)[0]: g.add([int(i)], float(w[i]), 'REPLACE')

def split_parts(bm, name):
    P = {}
    P['body'] = copy_subset(bm, group_members(bm, ['body']), 'SKIN_' + name)
    P['eyes'] = copy_subset(bm, group_members(bm, ['helper-l-eye', 'helper-r-eye']), 'EYES_' + name)
    P['lashes'] = copy_subset(bm, group_members(bm, ['helper-l-eyelashes-1', 'helper-r-eyelashes-1']), 'LASH_' + name)
    for h in ('tights', 'skirt', 'hair'):
        P[h] = copy_subset(bm, group_members(bm, ['helper-' + h]), 'REF_%s_%s' % (h, name))
        P[h].hide_set(True)
    for k, o in P.items():
        remap_weights(o)
        for vg in list(o.vertex_groups):
            if vg.name not in BONES11: o.vertex_groups.remove(vg)
    return P

RIG_SRC = ROOT + '/assets/models/person.glb'

def ensure_rig():
    rig = bpy.data.objects.get(RIG_NAME)
    if rig: return rig
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=RIG_SRC)
    for o in [o for o in bpy.data.objects if o not in before]:
        if o.type == 'ARMATURE':
            o.name = RIG_NAME; link(o); o.hide_set(True)
        else:
            bpy.data.objects.remove(o, do_unlink=True)
    return bpy.data.objects[RIG_NAME]

def ensure_lights():
    sc = bpy.context.scene
    for nm, loc, en, sz in (('KEY', (1.2, -1.6, 2.4), 45, 1.0), ('FILL', (-1.5, -1.0, 1.6), 15, 1.5), ('RIM', (0.3, 1.6, 2.2), 35, 0.8)):
        L_ = bpy.data.objects.get(nm)
        if not L_:
            L_ = bpy.data.objects.new(nm, bpy.data.lights.new(nm, 'AREA')); sc.collection.objects.link(L_)
        L_.location = loc; L_.data.energy = en; L_.data.size = sz
        L_.rotation_euler = (Vector((0, 0, 1.3)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    if sc.world is None: sc.world = bpy.data.worlds.new('W')
    sc.world.use_nodes = True; bg = sc.world.node_tree.nodes.get('Background')
    bg.inputs[0].default_value = (0.4, 0.42, 0.45, 1); bg.inputs[1].default_value = 0.25
    for o in bpy.data.objects:
        if o.type == 'LIGHT' and o.name not in ('KEY', 'FILL', 'RIM'): o.hide_render = True

def fit_rig(J, name):
    src = ensure_rig()
    rig = src.copy(); rig.data = src.data.copy(); rig.name = 'RIG_' + name; link(rig)
    rig.hide_set(False)
    activate(rig); bpy.ops.object.mode_set(mode='EDIT')
    E = rig.data.edit_bones
    zax = {b.name: b.z_axis.copy() for b in E}
    pel = J['pelvis']; nk = J['neck']
    hip_top = pel + Vector((0, 0, 0.06))
    def put(n, h, t):
        E[n].head = h; E[n].tail = t
    put('hips', pel, hip_top)
    put('spine', hip_top, nk)
    put('head', nk, Vector((nk.x, nk.y, J['head-2'].z)))
    for s, k in (('L', 'l'), ('R', 'r')):
        put('upper_arm_' + s, J[k + '-shoulder'], J[k + '-elbow'])
        put('forearm_' + s, J[k + '-elbow'], J[k + '-hand'])
        put('thigh_' + s, J[k + '-upper-leg'], J[k + '-knee'])
        put('shin_' + s, J[k + '-knee'], J[k + '-ankle'])
    for b in E: b.align_roll(zax[b.name])
    bpy.ops.object.mode_set(mode='OBJECT')
    return rig

# ---------------------------------------------------------------- bake
def isolate_render(objs):
    keep = set(objs)
    for o in bpy.data.objects:
        o.hide_render = o not in keep

def _bake_mat(ob, kind):
    m = bpy.data.materials.get('_BAKE_' + kind) or bpy.data.materials.new('_BAKE_' + kind)
    m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); em = nt.nodes.new('ShaderNodeEmission')
    nt.links.new(em.outputs[0], out.inputs[0])
    if kind == 'POS':
        g = nt.nodes.new('ShaderNodeNewGeometry'); vm = nt.nodes.new('ShaderNodeVectorMath'); vm.operation = 'MULTIPLY_ADD'
        vm.inputs[1].default_value = (0.25, 0.25, 0.25); vm.inputs[2].default_value = (0.5, 0.5, 0.5)
        nt.links.new(g.outputs['Position'], vm.inputs[0]); nt.links.new(vm.outputs[0], em.inputs['Color'])
    elif kind == 'NRM':
        g = nt.nodes.new('ShaderNodeNewGeometry'); vm = nt.nodes.new('ShaderNodeVectorMath'); vm.operation = 'MULTIPLY_ADD'
        vm.inputs[1].default_value = (0.5, 0.5, 0.5); vm.inputs[2].default_value = (0.5, 0.5, 0.5)
        nt.links.new(g.outputs['Normal'], vm.inputs[0]); nt.links.new(vm.outputs[0], em.inputs['Color'])
    elif kind == 'MASK':
        em.inputs['Color'].default_value = (1, 1, 1, 1)
    tn = nt.nodes.new('ShaderNodeTexImage'); tn.name = 'TARGET'; nt.nodes.active = tn
    return m

def bake_maps(ob, size, rig=None, ao_samples=24, uv=None):
    """POS (obyekt fəzası), NRM, AO, MASK xəritələri -> numpy (H,W,..). Rest pozada."""
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'
    if rig: rig.data.pose_position = 'REST'
    old = list(ob.data.materials)
    if uv: ob.data.uv_layers.active = ob.data.uv_layers[uv]
    res = {}
    for kind in ('POS', 'NRM', 'MASK', 'AO'):
        img = bpy.data.images.new('_bk_' + kind, size, size, float_buffer=True, alpha=False)
        m = _bake_mat(ob, 'AO' if kind == 'AO' else kind)
        m.node_tree.nodes['TARGET'].image = img
        ob.data.materials.clear(); ob.data.materials.append(m)
        activate(ob)
        sc.cycles.samples = ao_samples if kind == 'AO' else 1
        sc.render.bake.margin = 6 if kind != 'MASK' else 0
        sc.render.bake.use_clear = True
        bpy.ops.object.bake(type='AO' if kind == 'AO' else 'EMIT')
        a = np.array(img.pixels[:], dtype=np.float32).reshape(size, size, 4)[:, :, :3]
        if kind == 'POS': a = (a - 0.5) * 4.0
        elif kind == 'NRM': a = a * 2 - 1
        elif kind in ('AO', 'MASK'): a = a[:, :, 0]
        res[kind] = a
        bpy.data.images.remove(img)
    ob.data.materials.clear()
    for m in old: ob.data.materials.append(m)
    if rig: rig.data.pose_position = 'POSE'
    return res

# ---------------------------------------------------------------- numpy səs-küy
_PERM = np.random.RandomState(7).permutation(1024)
def vnoise(p, seed=0):
    """3D dəyər səs-küyü [0,1], p: (N,3) artıq tezliyə vurulmuş."""
    pi = np.floor(p).astype(np.int64); f = p - pi; f = f * f * (3 - 2 * f)
    def h(ix, iy, iz):
        return _PERM[(_PERM[(_PERM[(ix + seed) & 1023] + iy) & 1023] + iz) & 1023] / 1023.0
    x0, y0, z0 = pi[:, 0], pi[:, 1], pi[:, 2]
    r = 0
    for dx in (0, 1):
        wx = f[:, 0] if dx else 1 - f[:, 0]
        for dy in (0, 1):
            wy = f[:, 1] if dy else 1 - f[:, 1]
            for dz in (0, 1):
                wz = f[:, 2] if dz else 1 - f[:, 2]
                r = r + wx * wy * wz * h(x0 + dx, y0 + dy, z0 + dz)
    return r

def fbm(p, freq, oct=4, seed=0):
    s = 0; a = 1; t = 0
    for i in range(oct):
        s = s + a * vnoise(p * freq * (2 ** i), seed + i * 17); t += a; a *= 0.5
    return s / t

def hexc(h):
    h = h.lstrip('#'); return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])

def srgb2lin(c): c = np.asarray(c, float); return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
def lin2srgb(c): c = np.clip(c, 0, 1); return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)

def save_png(arr_srgb, path, alpha=None):
    h, w = arr_srgb.shape[:2]
    img = bpy.data.images.new(os.path.basename(path), w, h, alpha=alpha is not None)
    px = np.ones((h, w, 4), np.float32); px[:, :, :3] = np.clip(arr_srgb, 0, 1)
    if alpha is not None: px[:, :, 3] = alpha
    img.pixels.foreach_set(px.ravel())
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.filepath_raw = path; img.file_format = 'PNG'; img.save()
    img.reload(); return img

def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1); return t * t * (3 - 2 * t)

# ---------------------------------------------------------------- dəri
def face_landmarks(c, J):
    L = {}
    eL, eR = J['l-eye'], J['r-eye']
    L['eye_z'] = (eL.z + eR.z) / 2; L['eye_x'] = abs(eL.x); L['eye_y'] = eL.y
    hm = (c[:, 2] > L['eye_z'] - 0.09) & (c[:, 2] < L['eye_z'] + 0.01) & (np.abs(c[:, 0]) < 0.004)
    h = c[hm]; i = h[:, 1].argmin(); L['nose'] = h[i].copy()
    nz = L['nose'][2]
    def peak(z0, z1):
        s = h[(h[:, 2] > z0) & (h[:, 2] < z1)]
        return s[s[:, 1].argmin()]
    up = peak(nz - 0.034, nz - 0.014); lo = peak(nz - 0.052, nz - 0.034)
    L['up'] = up; L['lo'] = lo; L['mouth_z'] = (up[2] + lo[2]) / 2; L['mouth_y'] = min(up[1], lo[1])
    L['chin_z'] = lo[2] - 0.032
    L['head_c'] = Vector(J['head']); L['top'] = J['head-2'].z; L['neck'] = J['neck']
    return L

def paint_skin(R, J, L, cfg):
    """Pozisiya xəritəsindən dəri albedosu (sRGB) qurur: tonda çəkilər, qaş, dodaq, saqqal, qızartı."""
    m = R['MASK'] > 0.01
    P = R['POS'][m].astype(np.float64); N = R['NRM'][m]; ao = R['AO'][m]
    x, y, z = P[:, 0], P[:, 1], P[:, 2]; ax = np.abs(x)
    skin = srgb2lin(hexc(cfg['skin']))
    hair = srgb2lin(hexc(cfg.get('brow', cfg['hair'])))
    col = np.tile(skin, (len(P), 1))
    # tonda dəyişmə (ləkəli, məsamə)
    low = fbm(P, 9.0, 3, 1) - 0.5
    mid = fbm(P, 60.0, 3, 5) - 0.5
    pore = vnoise(P * 900.0, 11) - 0.5
    col *= (1 + 0.10 * low)[:, None] * np.array([1.0, 0.985, 0.98]) ** (low * 4)[:, None]
    col *= (1 + 0.05 * mid + 0.035 * pore)[:, None]
    head = z > L['neck'].z + 0.02
    front = y < L['eye_y'] + 0.035
    # qızartı: yanaqlar, burun, qulaqlar, oynaqlar
    red = np.array([1.04, 0.93, 0.92])
    def blob(cx, cz, r, extra=None):
        d = np.sqrt((ax - cx) ** 2 + (z - cz) ** 2) / r
        w = np.clip(1 - d, 0, 1) ** 2
        return w
    rw = 0.45 * blob(L['eye_x'] + 0.02, L['eye_z'] - 0.04, 0.035) * front * head
    nd = np.linalg.norm(P - L['nose'], axis=1); rw += 0.6 * np.clip(1 - nd / 0.022, 0, 1) ** 2
    rw += 0.5 * ((ax > L['eye_x'] + 0.04) & (np.abs(z - L['eye_z']) < 0.04) & (y > L['eye_y'] + 0.06) & head)
    for k in ('l-elbow', 'r-elbow', 'l-knee', 'r-knee'):
        rw += 0.35 * np.clip(1 - np.linalg.norm(P - np.array(J[k]), axis=1) / 0.06, 0, 1)
    for k in ('l-hand', 'r-hand'):
        hd = np.linalg.norm(P - np.array(J[k]), axis=1); rw += 0.3 * np.clip(1 - hd / 0.12, 0, 1) * (z < J[k].z)
    col *= red[None, :] ** np.clip(rw, 0, 1.2)[:, None]
    # dodaqlar
    mz = L['mouth_z']; up_h = (L['up'][2] - mz) + 0.006; lo_h = (mz - L['lo'][2]) + 0.008
    vz = np.where(z > mz, (z - mz) / up_h, (mz - z) / lo_h)
    lw = 0.024 - 0.003 * (z > mz)
    bow = 0.0025 * np.exp(-(ax / 0.006) ** 2) * (z > mz)   # kupidon yayı
    lip = (ax / lw) ** 2 + ((np.abs(z - mz) + bow * 0) / np.where(z > mz, up_h - bow, lo_h)) ** 2
    lipm = smoothstep(1.0, 0.75, lip) * front * (y < L['mouth_y'] + 0.02)
    lipc = skin * np.array([0.82, 0.62, 0.60]) * cfg.get('lip', 1.0)
    lipm = lipm * cfg.get('lip_a', 0.38)
    col = col * (1 - lipm[:, None]) + lipc[None, :] * lipm[:, None]
    line = smoothstep(0.0015, 0.0, np.abs(z - mz)) * (ax < 0.024) * front
    col *= (1 - 0.45 * line)[:, None]
    # qaşlar
    br = np.zeros(len(P))
    ex = L['eye_x']
    t = (ax - (ex - 0.017)) / (0.048 * cfg.get('brow_len', 1.0))
    zc = L['eye_z'] + 0.019 + 0.007 * np.sin(np.clip(t, 0, 1) * 2.6) - 0.004 * t
    hh = cfg.get('brow_w', 0.0050) * (1 - 0.5 * np.clip(t, 0, 1))
    bm_ = smoothstep(hh, hh * 0.45, np.abs(z - zc)) * smoothstep(-0.02, 0.06, t) * smoothstep(1.05, 0.85, t) * front * head
    strand = vnoise(P * np.array([150.0, 150.0, 1400.0]), 23)
    br = np.clip(bm_ * (0.55 + 0.6 * strand), 0, 1) * cfg.get('brow_d', 0.85)
    col = col * (1 - br[:, None]) + hair[None, :] * br[:, None]
    # saqqal / bığ / tükənək (tıraş kölgəsi)
    bd = cfg.get('beard', 0.0)
    if bd > 0:
        bcol = srgb2lin(hexc(cfg.get('beard_col', cfg['hair'])))
        # yuxarı sərhəd: yanaq xətti (burun qanadından qulağa doğru), yan sərhəd: qulaq önü
        ztop = L['eye_z'] - 0.050 + 0.030 * smoothstep(0.02, 0.07, ax)
        top_w = smoothstep(ztop + 0.012, ztop - 0.028, z) * (0.75 + 0.25 * fbm(P, 90.0, 2, 37))
        side_w = smoothstep(J['head'].y + 0.03, J['head'].y + 0.0, y)
        neck_w = smoothstep(L['neck'].z - 0.025, L['neck'].z + 0.025, z) if bd > 0.6 else smoothstep(L['chin_z'] - 0.02, L['chin_z'] + 0.01, z) * 0.0 + smoothstep(L['neck'].z - 0.0, L['neck'].z + 0.03, z)
        nose_ex = smoothstep(0.012, 0.022, np.linalg.norm((P - L['nose'])[:, [0, 2]], axis=1))
        lip_ex = smoothstep(1.05, 1.5, lip)
        w = top_w * side_w * neck_w * nose_ex * lip_ex * (ax < 0.085) * head
        # bığ (dolu saqqalda)
        mus = (z > L['up'][2]) & (z < L['nose'][2] - 0.012) & (ax < 0.028) & (y < L['eye_y']) & (lip > 1.0)
        w = np.maximum(w, mus * min(1.0, bd * 1.2) * (bd > 0.6))
        # sıxlıq: çana və ağız ətrafı daha sıx, yanaqlarda seyrək
        core = 1 - 0.45 * smoothstep(L['mouth_z'] - 0.02, ztop, z) * smoothstep(0.03, 0.06, ax)
        # tüklər: aşağı istiqamətdə uzanan incə xətlər (nöqtə yox), üstündən zəif ləkəlilik
        hairs = 0.6 * vnoise(P * np.array([5200.0, 5200.0, 900.0]), 31) + 0.4 * vnoise(P * np.array([2600.0, 2600.0, 500.0]), 33)
        speck = smoothstep(0.30, 0.70, hairs)
        patch = 0.85 + 0.3 * (fbm(P, 60.0, 2, 35) - 0.5)
        dens = np.clip(w * core * patch * (0.62 + 0.38 * speck) * (0.35 + 0.65 * bd), 0, 0.96)
        shadow = np.clip(w * core * 0.32 * min(1, bd * 2.5), 0, 0.35)       # tıraş kölgəsi (göyümtül)
        col = col * (1 - shadow[:, None] * np.array([0.9, 0.85, 0.75]))
        col = col * (1 - dens[:, None]) + bcol[None, :] * dens[:, None]
    if cfg.get('mustache_only', 0) > 0:
        bcol = srgb2lin(hexc(cfg.get('beard_col', cfg['hair'])))
        mus = (z > L['up'][2] - 0.002) & (z < L['nose'][2] - 0.012) & (ax < 0.03 - (L['nose'][2] - z) * 0.0) & front
        speck = smoothstep(0.3, 0.7, vnoise(P * np.array([2400.0, 2400.0, 600.0]), 37))
        w = mus * np.clip(0.6 + 0.4 * speck, 0, 1) * cfg['mustache_only']
        col = col * (1 - w[:, None]) + bcol[None, :] * w[:, None]
    # saç altı bafta (kök kölgəsi)
    sc = cfg.get('scalp', 0.0)
    if sc > 0:
        hc = L['head_c']
        phi = np.abs(np.arctan2(x - hc.x, -(y - hc.y)))
        hl = (L['eye_z'] + cfg.get('hairline', 0.055)) + (L['neck'].z + 0.07 - L['eye_z'] - cfg.get('hairline', 0.055)) * smoothstep(1.2, 2.6, phi)
        hl = np.where((phi > 0.9) & (phi < 2.0), np.minimum(hl, L['eye_z'] + 0.015 + 0.03 * (phi < 1.3)), hl)
        w = smoothstep(hl - 0.004, hl + 0.01, z) * head * sc
        speck = vnoise(P * 2000.0, 41)
        w = w * (0.6 + 0.4 * speck)
        col = col * (1 - w[:, None]) + srgb2lin(hexc(cfg['hair']))[None, :] * w[:, None]
    # kirpik xətti (üst qırpaq kənarı)
    for k in ('l-eye', 'r-eye'):
        e = np.array(J[k]); de = np.linalg.norm(P - e, axis=1); r0 = cfg.get('eye_r', 0.0122)
        lash = smoothstep(r0 + 0.0045, r0 + 0.0012, de) * smoothstep(r0 - 0.003, r0, de) * (z > e[2] - 0.0015) * (y < e[1] - 0.004)
        col *= (1 - 0.75 * lash)[:, None]
        low = smoothstep(r0 + 0.003, r0 + 0.001, de) * (z < e[2] - 0.002) * (y < e[1] - 0.004) * smoothstep(r0 - 0.003, r0, de)
        col *= (1 - 0.25 * low)[:, None]
    # AO
    col *= (0.35 + 0.65 * ao)[:, None] ** 0.8
    out = np.zeros(R['POS'].shape, np.float32)
    out[m] = lin2srgb(col)
    return out

def dilate(img, mask, it=12):
    img = img.copy(); m = mask.copy()
    for _ in range(it):
        acc = np.zeros_like(img); cnt = np.zeros(m.shape, np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sm = np.roll(m, (dy, dx), (0, 1)); si = np.roll(img, (dy, dx), (0, 1))
            acc += si * sm[..., None]; cnt += sm
        new = (~m) & (cnt > 0)
        img[new] = acc[new] / cnt[new][:, None]; m = m | new
    return img

def make_mat(name, img=None, color=None, rough=0.6, metal=0.0, alpha_img=None, blend=None):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True; nt = mat.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); b = nt.nodes.new('ShaderNodeBsdfPrincipled')
    nt.links.new(b.outputs[0], out.inputs[0])
    b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    if img is not None:
        t = nt.nodes.new('ShaderNodeTexImage'); t.image = img
        nt.links.new(t.outputs['Color'], b.inputs['Base Color'])
        if alpha_img:
            nt.links.new(t.outputs['Alpha'], b.inputs['Alpha'])
            mat.blend_method = 'CLIP' if blend is None else blend
    elif color is not None:
        c = srgb2lin(hexc(color)) if isinstance(color, str) else color
        b.inputs['Base Color'].default_value = (*c, 1)
    return mat

# ---------------------------------------------------------------- gözlər
def make_eyes(helper, name, iris='#3b2618', rig=None):
    """Helper göz həndəsəsinin yerinə UV-li göz almaşı (bŭbŭk, qızılı damar, parlaq)."""
    c = coords(helper)
    parts = [c[c[:, 0] > 0], c[c[:, 0] < 0]]
    me = bpy.data.meshes.new('EYES_' + name); b = bmesh.new()
    uvl = b.loops.layers.uv.new('UVMap')
    for p in parts:
        ctr = (p.max(0) + p.min(0)) / 2; r = float((p.max(0) - p.min(0)).max() / 2) * 0.98
        res = bmesh.ops.create_uvsphere(b, u_segments=32, v_segments=20, radius=r,
                                        matrix=Matrix.Translation(Vector(ctr)) @ Matrix.Rotation(math.radians(90), 4, 'X'))
        vs = set(res['verts'])
        for f in {f for v in vs for f in v.link_faces}:
            for lp in f.loops:
                d = (lp.vert.co - Vector(ctr)) / r
                # ön yarıkürə planar, arxa yarıkürə kənara (skləra)
                if d.y <= 0: lp[uvl].uv = (0.5 + d.x * 0.5, 0.5 + d.z * 0.5)
                else:
                    k = 1.0 / max(1e-6, math.hypot(d.x, d.z)); lp[uvl].uv = (0.5 + d.x * k * 0.5, 0.5 + d.z * k * 0.5)
    b.to_mesh(me); b.free()
    ob = bpy.data.objects.new('EYES_' + name, me); link(ob)
    for p_ in me.polygons: p_.use_smooth = True
    # tekstur
    S = 512; yy, xx = np.mgrid[0:S, 0:S]; u = (xx + 0.5) / S * 2 - 1; v = (yy + 0.5) / S * 2 - 1
    d = np.sqrt(u * u + v * v); ang = np.arctan2(v, u)
    scl = srgb2lin(hexc('#e9e3dc'))
    col = np.tile(scl, (S, S, 1))
    vein = smoothstep(0.55, 0.98, d) * (0.5 + 0.5 * np.sin(ang * 23 + 3 * np.sin(ang * 7))) ** 6
    col = col * (1 - 0.35 * vein[..., None]) + np.array([0.6, 0.12, 0.1]) * 0.35 * vein[..., None]
    col *= (1 - 0.25 * smoothstep(0.6, 1.0, d))[..., None]
    IR = 0.50; PR = 0.19
    ic = srgb2lin(hexc(iris))
    fib = 0.75 + 0.5 * (0.5 + 0.5 * np.sin(ang * 61 + 2.0 * np.sin(ang * 13))) * (0.6 + 0.4 * np.sin(d * 60))
    icol = ic[None, None, :] * fib[..., None] * (1.25 - 0.6 * smoothstep(0.25, IR, d))[..., None]
    icol = icol * (1 + 0.6 * smoothstep(0.32, 0.2, d))[..., None] * np.array([1.05, 1.0, 0.9])
    im = smoothstep(IR, IR - 0.025, d)
    limb = smoothstep(IR - 0.09, IR, d) * im
    icol = icol * (1 - 0.7 * limb[..., None])
    col = col * (1 - im[..., None]) + icol * im[..., None]
    pm = smoothstep(PR, PR - 0.02, d)
    col = col * (1 - pm[..., None]) + np.array([0.005, 0.005, 0.006]) * pm[..., None]
    img = save_png(lin2srgb(col), '%s/%s_eye.png' % (TEX_DIR, name))
    mat = make_mat('M_%s_eye' % name, img, rough=0.06)
    me.materials.append(mat)
    # çəkilər: hamısı başa
    g = ob.vertex_groups.new(name='head'); g.add(list(range(len(me.vertices))), 1.0, 'REPLACE')
    if rig:
        am = ob.modifiers.new('Armature', 'ARMATURE'); am.object = rig; ob.parent = rig
    return ob

def _seed(s): return sum((i + 1) * ord(ch) for i, ch in enumerate(s))

# ---------------------------------------------------------------- saç
def hair_region(P, L, cfg):
    """Baş dərisində saç bitmə çəkisi [0,1] (saç xətti öndə alın, yanlarda qulağın üstü, arxada boyun)."""
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    hc = L['head_c']
    phi = np.abs(np.arctan2(x - hc.x, -(y - hc.y)))          # 0 ön, pi arxa
    hlf = L['eye_z'] + cfg.get('hairline', 0.055)
    hlb = L['neck'].z + cfg.get('nape', 0.05)
    hl = hlf + (hlb - hlf) * smoothstep(1.3, 2.7, phi)
    # məbbəd (gəvgə) və qulaq çətiri
    side = smoothstep(0.55, 0.95, phi) * smoothstep(2.3, 1.7, phi)
    hl = hl - side * (cfg.get('hairline', 0.055) - 0.01)
    ear = smoothstep(1.25, 1.5, phi) * smoothstep(2.15, 1.85, phi) * (np.abs(x) > 0.06)
    hl = np.maximum(hl, ear * (L['eye_z'] + 0.012))
    w = smoothstep(hl - 0.003, hl + 0.008, z) * (z > L['neck'].z)
    if cfg.get('hat'):
        # 2026-12-17: saç örtüyü papağın altına HAT_OVERLAP qədər girir. Əvvəl tam papaq kənarında kəsilirdi; papaq qabığı
        # hamarlanınca kənarı ~1.5 sm qalxırdı, saç örtüyü də relax_boundary ilə kiçilirdi: arada çılpaq dəri xətti qalırdı.
        rim = hat_rim_z(L, cfg, y) + HAT_OVERLAP
        w = w * smoothstep(rim + 0.004, rim - 0.004, z)
    if cfg.get('bald', 0) > 0:   # keçəlləşmə: təpə və alın boş
        top = smoothstep(L['eye_z'] + 0.035, L['eye_z'] + 0.05, z) * smoothstep(2.0, 1.4, phi)
        top = np.maximum(top, smoothstep(L['eye_z'] + 0.075, L['eye_z'] + 0.09, z))
        w = w * (1 - top * cfg['bald'])
    return w

def strand_texture(name, hex_col, S=1024, n=1500, seed=3, curly=False, side_fade=True):
    rs = np.random.RandomState(seed)
    base = srgb2lin(hexc(hex_col))
    col = np.zeros((S, S, 3)); acc = np.zeros((S, S)); alpha = np.zeros((S, S))
    vv = (np.arange(S) + 0.5) / S
    for i in range(n):
        x0 = rs.rand() * S; w = rs.uniform(0.6, 1.5) * S / 1024
        L_ = rs.uniform(0.7, 1.0); amp = rs.uniform(0, 6) * S / 1024; ph = rs.rand() * 6.28
        xs = x0 + amp * np.sin(vv * rs.uniform(2, 9) + ph)
        xx = np.arange(S)[None, :]
        prof = np.clip(1 - np.abs(xx - xs[:, None]) / w, 0, 1)
        tip = smoothstep(L_, L_ - 0.25, vv)[:, None]
        root = smoothstep(0.0, 0.14, vv)[:, None]
        a = prof * tip * root * rs.uniform(0.6, 1.0)
        c = base * rs.uniform(0.8, 1.25) * (1 + rs.uniform(-0.05, 0.05) * np.array([1, 0, -1]))
        col += a[..., None] * c; acc += a
        alpha = 1 - (1 - alpha) * (1 - a)
    col = col / np.maximum(acc, 1e-6)[..., None]
    col[acc < 1e-6] = base
    shade = (0.75 + 0.35 * vv)[:, None, None]      # kök tünd, uç açıq
    col = col * shade
    ut = ((np.arange(S) + 0.5) / S * 4.0) % 1.0
    side = (smoothstep(0.0, 0.22, ut) * smoothstep(1.0, 0.78, ut))[None, :] if side_fade else 1.0
    img = save_png(lin2srgb(col), '%s/%s_hair.png' % (TEX_DIR, name), alpha=np.clip(alpha * 2.2, 0, 1) * side)
    return img

def hair_mat(name, img, rough=0.68):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True; nt = mat.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); b = nt.nodes.new('ShaderNodeBsdfPrincipled')
    nt.links.new(b.outputs[0], out.inputs[0]); b.inputs['Roughness'].default_value = rough
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = img
    nt.links.new(t.outputs['Color'], b.inputs['Base Color'])
    r = nt.nodes.new('ShaderNodeMath'); r.operation = 'ROUND'
    nt.links.new(t.outputs['Alpha'], r.inputs[0]); nt.links.new(r.outputs[0], b.inputs['Alpha'])
    try: mat.surface_render_method = 'DITHERED'
    except Exception: pass
    mat.use_backface_culling = False
    return mat

def _bvh(ob):
    from mathutils.bvhtree import BVHTree
    if isinstance(ob, (list, tuple)):
        b = bmesh.new()
        for o in ob:
            tmp = o.data.copy(); tmp.transform(o.matrix_world); b.from_mesh(tmp); bpy.data.meshes.remove(tmp)
        t = BVHTree.FromBMesh(b); b.free(); return t
    b = bmesh.new(); b.from_mesh(ob.data); b.transform(ob.matrix_world)
    t = BVHTree.FromBMesh(b); b.free(); return t

def make_hair(body, name, L, J, cfg, rig=None):
    """Saç: baş dərisindən qalınlaşdırılmış örtük + teksturlu saç kartları."""
    st = cfg.get('hair_style', 'short')
    if st == 'none': return None      # yalnız dəridə boyanmış kök kölgəsi (scalp)
    hcol = cfg['hair']
    c = coords(body)
    w = hair_region(c, L, cfg)
    keep = np.nonzero(w > 0.05)[0]
    if len(keep) == 0: return None
    cap = copy_subset(body, keep, 'HAIRCAP_' + name)
    bb = bmesh.new(); bb.from_mesh(cap.data)
    bmesh.ops.subdivide_edges(bb, edges=bb.edges[:], cuts=2, use_grid_fill=True, smooth=0.0)
    bb.to_mesh(cap.data); bb.free(); cap.data.update()
    cc = coords(cap); w2 = hair_region(cc, L, cfg)
    delete_verts(cap, w2 < cfg.get('cap_thr', 0.5))
    relax_boundary(cap, 25)
    cc = coords(cap); cap.data.update()
    nrm = np.zeros(len(cc) * 3); cap.data.vertices.foreach_get('normal', nrm); nrm = nrm.reshape(-1, 3)
    cc = cc + nrm * cfg.get('cap_off', 0.004)
    set_coords(cap, cc)
    tex = strand_texture(name, hcol, seed=_seed(name) % 1000, side_fade=st not in ('long', 'bob', 'ponytail'))
    mat_cap = make_mat('M_%s_haircap' % name, color=hcol, rough=0.75)
    # örtük üçün səthi saç görünüşü: teksturun rəngi (alfasız)
    nt = mat_cap.node_tree; bsdf = [n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'][0]
    ti = nt.nodes.new('ShaderNodeTexImage'); ti.image = tex
    nt.links.new(ti.outputs['Color'], bsdf.inputs['Base Color'])
    # örtük UV: silindrik (saç axarı boyunca)
    me = cap.data; uvl = me.uv_layers[0] if me.uv_layers else me.uv_layers.new()
    hc = np.array(J['head'])
    for lp in me.loops:
        p = np.array(me.vertices[lp.vertex_index].co) - hc
        a = math.atan2(p[0], -p[1]) / math.pi
        lp_uv = (a * 3.0, -p[2] * 5.0)
        uvl.data[lp.index].uv = lp_uv
    me.materials.clear(); me.materials.append(mat_cap)
    for p_ in me.polygons: p_.use_smooth = True
    objs = [cap]
    if st in ('long', 'bob', 'ponytail'):
        objs += long_hair(body, name, L, J, cfg, tex)
    elif cfg.get('cards', 0) > 0:
        objs.append(_hair_cards(body, cap, name, L, J, cfg, tex))
    # çəkilər
    for o in objs:
        o.vertex_groups.clear()
        gh = o.vertex_groups.new(name='head'); gs = o.vertex_groups.new(name='spine')
        oc = coords(o)
        t = smoothstep(L['neck'].z - 0.10, L['neck'].z + 0.02, oc[:, 2])
        for i, tv in enumerate(t):
            if tv > 0.001: gh.add([i], float(tv), 'REPLACE')
            if tv < 0.999: gs.add([i], float(1 - tv), 'REPLACE')
        if rig:
            am = o.modifiers.new('Armature', 'ARMATURE'); am.object = rig; o.parent = rig
    return objs

def _hair_cards(body, cap, name, L, J, cfg, tex):
    rs = np.random.RandomState(_seed(name) % 10000)
    bvh = _bvh([body] + list(cfg.get('_coll', [])))
    st = cfg.get('hair_style', 'short')
    length = cfg.get('hair_len', 0.06); n = cfg.get('cards', 300); K = cfg.get('segs', 8)
    width = cfg.get('card_w', 0.022); lift = cfg.get('lift', 0.006); grav = cfg.get('grav', 0.5)
    curl = cfg.get('curl', 0.0); wave = cfg.get('wave', 0.0)
    # köklər: örtüyün üzlərindən sahəyə görə təsadüfi
    me = cap.data; me.calc_loop_triangles()
    tris = np.array([[t.vertices[0], t.vertices[1], t.vertices[2]] for t in me.loop_triangles])
    cc = coords(cap)
    A = np.linalg.norm(np.cross(cc[tris[:, 1]] - cc[tris[:, 0]], cc[tris[:, 2]] - cc[tris[:, 0]]), axis=1) / 2
    pick = rs.choice(len(tris), n, p=A / A.sum())
    r1 = np.sqrt(rs.rand(n)); r2 = rs.rand(n)
    roots = (cc[tris[pick, 0]] * (1 - r1)[:, None] + cc[tris[pick, 1]] * (r1 * (1 - r2))[:, None] + cc[tris[pick, 2]] * (r1 * r2)[:, None])
    hc = np.array(J['head']) + np.array([0, 0.0, 0.03])
    tie = np.array([0, J['head'].y + 0.10, L['eye_z'] + 0.05])
    verts = []; faces = []; uvs = []
    for i in range(n):
        p = Vector(roots[i])
        if cfg.get('hat') and p.z > hat_rim_z(L, cfg, p.y) - 0.002:
            continue   # papaq altındakı örtükdən kart çıxmır (papağı deşməsin)
        loc, nr, idx, dist = bvh.find_nearest(p)
        nr = Vector(nr) if nr else (p - Vector(hc)).normalized()
        rel = np.array(p) - hc
        # ilk istiqamət (stil axarı)
        if st in ('long', 'bob'):
            d0 = Vector((np.sign(rel[0]) * 0.6 if abs(rel[0]) > 0.005 else rs.uniform(-0.3, 0.3), 0.25, -0.3))
            if rel[2] < 0.02: d0 = Vector((rel[0] * 3, 0.3, -1.0))
        elif st == 'ponytail':
            d0 = Vector(tie) - p
        elif st == 'curly':
            d0 = nr + Vector(rs.normal(0, 0.6, 3))
        elif st == 'swept':
            d0 = Vector((rel[0] * 1.5, 1.0, 0.35 if rel[1] < 0 else -0.5))
        else:
            d0 = Vector((rel[0] * 1.2, 0.8, -0.6 if rel[2] < 0.05 else 0.1))
        d = (d0 - nr * d0.dot(nr)).normalized() + nr * cfg.get('rise', 0.1)
        d.normalize()
        Lc = length * rs.uniform(0.75, 1.1)
        if cfg.get('taper', 0):
            Lc *= 1 - cfg['taper'] * smoothstep(L['eye_z'] + 0.08, L['eye_z'] - 0.01, p.z)
        if st == 'ponytail': Lc = min(Lc, (Vector(tie) - p).length * 1.05)
        step = Lc / K
        pts = [p + nr * lift * 0.3]
        layer = lift * rs.uniform(0.5, 1.6)
        cur = d.copy()
        ph = rs.rand() * 6.28
        for k in range(K):
            g = Vector((0, 0, -1)) * grav * (k + 1) / K
            cur = (cur + g * 0.6).normalized()
            if curl > 0:
                ax = cur.cross(nr).normalized()
                cur = (Matrix.Rotation(curl * rs.uniform(0.6, 1.4), 3, ax) @ cur).normalized()
            q = pts[-1] + cur * step
            if wave > 0:
                q += cur.cross(Vector((0, 0, 1))).normalized() * wave * math.sin(ph + k * 1.3) * step
            loc, nn, idx, dist = bvh.find_nearest(q)
            if loc is not None and (loc - q).length > step * 3: loc = None
            if loc is not None:
                off = (q - loc).dot(nn)
                need = layer * (0.4 + 0.6 * k / K) + 0.002
                if off < need: q = q + nn * (need - off)
                elif cfg.get('hug', 0) and off > need + cfg['hug']: q = q - nn * (off - need - cfg['hug'])
            pts.append(q)
        if st == 'ponytail':
            # quyruq: bağlama nöqtəsindən aşağı
            tl = cfg.get('tail_len', 0.30); spread = rs.normal(0, 0.012, 2)
            base = Vector(tie) + Vector((spread[0], 0.012, spread[1]))
            pts = pts[:-1] + [base]
            cur = Vector((spread[0] * 3, 0.35, -1)).normalized()
            for k in range(6):
                cur = (cur + Vector((0, 0, -0.35))).normalized()
                q = pts[-1] + cur * tl / 6
                loc, nn, idx, dist = bvh.find_nearest(q)
                if loc is not None and (q - loc).dot(nn) < 0.01: q = q + nn * (0.01 - (q - loc).dot(nn))
                pts.append(q)
        # lent (kart): eni səthə paralel
        base_i = len(verts); m = len(pts)
        wv = width * rs.uniform(0.7, 1.3)
        u0 = rs.randint(0, 4) * 0.25
        for k, q in enumerate(pts):
            t_ = (pts[min(k + 1, m - 1)] - pts[max(k - 1, 0)]).normalized()
            loc, nn, idx, dist = bvh.find_nearest(q)
            nn = Vector(nn) if nn else nr
            side = t_.cross(nn).normalized() * wv * 0.5 * (1 - 0.6 * k / (m - 1))
            verts += [q - side, q + side]
            vcoord = k / (m - 1)
            uvs += [(u0, vcoord), (u0 + 0.25, vcoord)]
        for k in range(m - 1):
            a = base_i + 2 * k
            faces.append((a, a + 1, a + 3, a + 2))
    me2 = bpy.data.meshes.new('HAIR_' + name)
    me2.from_pydata([tuple(v) for v in verts], [], faces); me2.update()
    uvl = me2.uv_layers.new(name='UVMap')
    for poly in me2.polygons:
        for li in poly.loop_indices:
            uvl.data[li].uv = uvs[me2.loops[li].vertex_index]
    ob = bpy.data.objects.new('HAIR_' + name, me2); link(ob)
    me2.materials.append(hair_mat('M_%s_hair' % name, tex))
    for p_ in me2.polygons: p_.use_smooth = True
    return ob

def _guide(p, d, length, K, grav, bvh, layer, wave=0.0, ph=0.0, target=None, inward=0.0, hc=None):
    pts = [Vector(p)]; cur = Vector(d).normalized(); step = length / K
    for k in range(K):
        if target is not None:
            cur = (cur * 0.4 + (Vector(target) - pts[-1]).normalized() * 0.6).normalized()
        else:
            cur = (cur + Vector((0, 0, -1)) * grav * 0.5).normalized()
        q = pts[-1] + cur * step
        if wave > 0:
            side = cur.cross(Vector((0, 0, 1)))
            if side.length > 1e-4: q += side.normalized() * wave * math.sin(ph + k * 0.9) * step
        if inward > 0 and hc is not None and k > K * 0.7:
            q += (Vector(hc) - q) * Vector((1, 1, 0)) * inward * (k - K * 0.7) / K
        loc, nn, _, _ = bvh.find_nearest(q)
        if loc is not None:
            off = (q - loc).dot(nn)
            if off < layer: q = q + nn * (layer - off)
            elif off > layer + 0.003 and k < K * 0.75: q = q - nn * (off - layer - 0.003)
        cur = (q - pts[-1]).normalized()
        pts.append(q)
    return pts

def _sheet(guides, name, width_scale=1.0, closed=False, v_tiles=1.0):
    """Qövs boyunca düzülmüş bələdçilərdən davamlı saç pərdəsi."""
    n = len(guides); K = min(len(g) for g in guides)
    verts = []; faces = []; uvs = {}
    for i, g in enumerate(guides):
        for k in range(K): verts.append(tuple(g[k]))
    rng = n if closed else n - 1
    for i in range(rng):
        j = (i + 1) % n
        for k in range(K - 1):
            faces.append((i * K + k, j * K + k, j * K + k + 1, i * K + k + 1))
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    uvl = me.uv_layers.new(name='UVMap')
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index; i, k = divmod(vi, K)
            u = i * 0.25 * width_scale
            if closed and i == 0 and any(divmod(me.loops[l2].vertex_index, K)[0] == n - 1 for l2 in poly.loop_indices): u = n * 0.25 * width_scale
            uvl.data[li].uv = (u, k / (K - 1) * v_tiles)
    ob = bpy.data.objects.new(name, me); link(ob)
    for p_ in me.polygons: p_.use_smooth = True
    return ob

def long_hair(body, name, L, J, cfg, tex):
    """Uzun/bob/at quyruğu saç: ayrıcı xətdan başlayan bələdçilər + 2 qat pərdə + qırıq kartlar."""
    st = cfg['hair_style']; rs = np.random.RandomState(_seed(name) % 9999)
    bvh = _bvh([body] + list(cfg.get('_coll', [])))
    hc = Vector(J['head']); top = L['top']
    length = cfg.get('hair_len', 0.35); K = cfg.get('segs', 14); grav = cfg.get('grav', 0.9); wave = cfg.get('wave', 0.0)
    objs = []
    if st in ('long', 'bob'):
        for layer_i, (lay, lf, amax) in enumerate(((0.007, 1.0, 128), (0.011, 0.94, 124))):
            guides = []
            angs = np.linspace(-amax, amax, 44)
            for a in angs:
                ar = math.radians(a)          # 0 = arxa
                sgn = 1 if a >= 0 else -1
                root = Vector((sgn * 0.006, hc.y + 0.01 - 0.03 * math.cos(ar) * 0.0, top - 0.004))
                root = root + Vector((0, -0.03 * (1 - abs(a) / 180.0) * 0, 0))
                d = Vector((math.sin(ar), math.cos(ar) * 0.8 + 0.2, -0.1))
                frontness = max(0.0, math.cos(math.radians(180 - abs(a))))
                Lg = length * lf * (1 - 0.25 * frontness) * rs.uniform(0.92, 1.05)
                g = _guide(root, d, Lg, K, grav, bvh, lay + cfg.get('lift', 0.006), wave, rs.rand() * 6,
                           inward=0.25 if st == 'bob' else 0.0, hc=hc)
                guides.append(g)
            objs.append(_sheet(guides, 'HAIR_sheet%d_%s' % (layer_i, name)))
    elif st == 'ponytail':
        tie = Vector((0, hc.y + 0.105, L['eye_z'] + 0.05))
        guides = []
        for a in np.linspace(0, 360, 40, endpoint=False):
            ar = math.radians(a)
            t = abs(((a + 180) % 360) - 180) / 180.0          # 0 ön, 1 arxa
            zr = np.interp(t, [0, 0.5, 1], [L['eye_z'] + 0.075, L['eye_z'] + 0.035, L['neck'].z + 0.07])
            far = Vector((hc.x + math.sin(ar) * 0.2, hc.y - math.cos(ar) * 0.2, zr))
            loc, nn, _, _ = bvh.find_nearest(far); root = loc + nn * 0.004 if loc else far
            g = _guide(root, (tie - root).normalized(), (tie - root).length * 1.1, 8, 0.0, bvh, 0.005, target=tie)
            g[-1] = tie + (g[-2] - tie).normalized() * 0.012
            guides.append(g)
        objs.append(_sheet(guides, 'HAIR_sheet0_' + name, closed=True))
        tl = cfg.get('tail_len', 0.3); tg = []
        for a in np.linspace(0, 360, 14, endpoint=False):
            ar = math.radians(a); r0 = Vector((math.cos(ar) * 0.016, 0.01 + math.sin(ar) * 0.012, 0))
            g = _guide(tie + r0, Vector((r0.x * 2, 0.5, -0.3)), tl, 10, 1.0, bvh, 0.01)
            for k in range(len(g)):
                t_ = k / (len(g) - 1); g[k] = g[k] + r0 * (1.6 * math.sin(t_ * 2.6))
            tg.append(g)
        objs.append(_sheet(tg, 'HAIR_tail_' + name, closed=True))
    mat = hair_mat('M_%s_hair' % name, tex)
    for o in objs:
        o.data.materials.append(mat)
    return objs

def multi_shot(center, dirs, dist, path, lens=85, res=450, samples=24):
    sc = bpy.context.scene
    cam = bpy.data.objects.get('LOOKCAM')
    if not cam:
        cam = bpy.data.objects.new('LOOKCAM', bpy.data.cameras.new('LOOKCAM')); sc.collection.objects.link(cam)
    sc.camera = cam; cam.data.lens = lens
    sc.render.resolution_x = res; sc.render.resolution_y = res; sc.render.resolution_percentage = 100
    sc.cycles.samples = samples; sc.cycles.use_denoising = True
    tiles = []
    for d in dirs:
        d = Vector(d).normalized(); c = Vector(center)
        cam.location = c + d * dist
        cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = '/tmp/mpfb_tex/_shot.png'; sc.render.image_settings.file_format = 'PNG'
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load('/tmp/mpfb_tex/_shot.png'); im.reload()
        a = np.array(im.pixels[:], np.float32).reshape(res, res, 4); bpy.data.images.remove(im)
        tiles.append(a)
    out = np.concatenate(tiles, axis=1)
    img = bpy.data.images.new('_multi', out.shape[1], out.shape[0]); img.pixels.foreach_set(out.ravel())
    img.filepath_raw = path; img.file_format = 'PNG'; img.save(); bpy.data.images.remove(img)
    return path

# ---------------------------------------------------------------- geyim
def bone_weights(ob):
    nv = len(ob.data.vertices); W = {vg.name: np.zeros(nv) for vg in ob.vertex_groups}
    names = {vg.index: vg.name for vg in ob.vertex_groups}
    for v in ob.data.vertices:
        for g in v.groups: W[names[g.group]][v.index] = g.weight
    for b in BONES11: W.setdefault(b, np.zeros(nv))
    W['arm'] = W['upper_arm_L'] + W['upper_arm_R'] + W['forearm_L'] + W['forearm_R']
    W['leg'] = W['thigh_L'] + W['thigh_R'] + W['shin_L'] + W['shin_R']
    W['core'] = W['hips'] + W['spine']
    return W

def vnormals(ob):
    ob.data.update(); n = np.zeros(len(ob.data.vertices) * 3); ob.data.vertices.foreach_get('normal', n); return n.reshape(-1, 3)

def smooth_shell(ob, iters, fac=0.5, keep_boundary=False):
    if iters <= 0: return
    b = bmesh.new(); b.from_mesh(ob.data)
    vs = [v for v in b.verts if not (keep_boundary and v.is_boundary)]
    for _ in range(iters):
        bmesh.ops.smooth_vert(b, verts=vs, factor=fac, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    b.to_mesh(ob.data); b.free(); ob.data.update()

def top_region(c, W, J, L, g):
    """Üst geyim bölgəsi çəkisi: g = dict(hem, cuff, neck('crew'|'v'|'high'|'hood'), vdepth)."""
    x, y, z = c[:, 0], c[:, 1], c[:, 2]
    nk = np.array(J['neck'])
    rxy = np.sqrt((x - nk[0]) ** 2 + ((y - nk[1]) * 1.2) ** 2)
    w = (W['core'] + W['arm'] + W['head'] + W['leg']) > 0.5
    w &= z > g['hem']
    # qol: qısa qısa / uzun
    w &= ~((W['arm'] > 0.5) & (z < g['cuff']))
    # boyun xətti
    front = smoothstep(0.0, -0.06, y - nk[1])
    nz = nk[2] - 0.02 - 0.035 * front
    rr = 0.095
    if g.get('neck') == 'high': nz = nk[2] + 0.005 - 0.015 * front; rr = 0.11
    cut = (z > nz) & (rxy < rr)
    w &= ~cut & (W['head'] < 0.5)
    if g.get('neck') == 'v':
        bz = g.get('vdepth', nk[2] - 0.25)
        vw = 0.012 + 0.09 * np.clip((z - bz) / (nk[2] - bz), 0, 1)
        w &= ~((z > bz) & (np.abs(x) < vw) & (y < nk[1] - 0.02))
    return w

def bottom_region(c, W, J, L, g):
    x, y, z = c[:, 0], c[:, 1], c[:, 2]
    w = ((W['leg'] + W['hips']) > 0.5) & (W['arm'] < 0.3)
    w &= (z < g['waist']) & (z > g['hem'])
    return w

def relax_boundary(ob, iters=12):
    b = bmesh.new(); b.from_mesh(ob.data)
    bv = [v for v in b.verts if v.is_boundary]
    nb = {v: [e.other_vert(v) for e in v.link_edges if e.is_boundary] for v in bv}
    for _ in range(iters):
        new = {}
        for v, ns in nb.items():
            if len(ns) == 2: new[v] = v.co * 0.5 + (ns[0].co + ns[1].co) * 0.25
        for v, co in new.items(): v.co = co
    b.to_mesh(ob.data); b.free(); ob.data.update()

def make_shell(body, keep, name, off, smooth=2, solid=0.0035, mat=None, extra_off=None, off_arr=None, clear=0.6):
    """Bədən hissəsindən paltar qı. əvvəl normal boyunca çıxar, sonra hamarla, sonra bədəndən minimum məsafəni təmin et."""
    keep = np.nonzero(keep)[0]
    ob = copy_subset(body, keep, name)
    for m in list(ob.modifiers): ob.modifiers.remove(m)
    relax_boundary(ob, 10)
    c = coords(ob); n = vnormals(ob)
    o = np.full(len(c), off) if off_arr is None else off_arr[keep]
    if extra_off is not None: o = o + extra_off(c)
    set_coords(ob, c + n * o[:, None])
    smooth_shell(ob, smooth)
    bvh = _bvh(body); c = coords(ob)
    for i in range(len(c)):
        p = Vector(c[i]); loc, nn, _, _ = bvh.find_nearest(p)
        if loc is None: continue
        d = (p - loc).dot(nn); need = o[i] * clear
        if d < need: c[i] = np.array(p + nn * (need - d))
    set_coords(ob, c)
    if solid > 0:
        md = ob.modifiers.new('Sol', 'SOLIDIFY'); md.thickness = solid; md.offset = -1; md.use_rim = True; md.use_even_offset = False; md.thickness_clamp = 1.0
        activate(ob); bpy.ops.object.modifier_apply(modifier='Sol')
    for p_ in ob.data.polygons: p_.use_smooth = True
    if mat: ob.data.materials.clear(); ob.data.materials.append(mat)
    return ob

def extrude_boundary(ob, sel_fn, vec_fn, steps=1):
    """Sərhəd kənarlarını (sel_fn(co)=True) vec_fn(co) istiqamətində çıxarır (yaxalıq, manşet)."""
    b = bmesh.new(); b.from_mesh(ob.data)
    for s in range(steps):
        edges = [e for e in b.edges if e.is_boundary and all(sel_fn(np.array(v.co)) for v in e.verts)]
        if not edges: break
        r = bmesh.ops.extrude_edge_only(b, edges=edges)
        nv = [g for g in r['geom'] if isinstance(g, bmesh.types.BMVert)]
        for v in nv: v.co = v.co + Vector(vec_fn(np.array(v.co), s))
    b.to_mesh(ob.data); b.free(); ob.data.update()

def transfer_weights(src, dst):
    """src (bədən) çəkilərini ən yaxın səthdən dst-yə köçürür."""
    dst.vertex_groups.clear()
    for b in BONES11: dst.vertex_groups.new(name=b)
    md = dst.modifiers.new('DT', 'DATA_TRANSFER'); md.object = src
    md.use_vert_data = True; md.data_types_verts = {'VGROUP_WEIGHTS'}; md.vert_mapping = 'POLYINTERP_NEAREST'
    md.layers_vgroup_select_src = 'ALL'; md.layers_vgroup_select_dst = 'NAME'
    activate(dst); bpy.ops.object.modifier_apply(modifier='DT')

def attach(ob, rig):
    for m in list(ob.modifiers):
        if m.type == 'ARMATURE': ob.modifiers.remove(m)
    am = ob.modifiers.new('Armature', 'ARMATURE'); am.object = rig; ob.parent = rig

def sanitize(ob, body, maxd=0.12):
    """Bədəndən hədsiz uzaq düşən (xəta) təpələri qonşularının ortasına çəkir."""
    bvh = _bvh(body); bm_ = bmesh.new(); bm_.from_mesh(ob.data); bm_.verts.ensure_lookup_table()
    bad = set()
    for v in bm_.verts:
        loc, nn, _, d = bvh.find_nearest(v.co)
        if loc is None or d > maxd: bad.add(v.index)
    for _ in range(6):
        if not bad: break
        fixed = []
        for i in bad:
            v = bm_.verts[i]; ns = [e.other_vert(v) for e in v.link_edges if e.other_vert(v).index not in bad]
            if ns:
                v.co = sum((n.co for n in ns), Vector()) / len(ns); fixed.append(i)
        for i in fixed: bad.discard(i)
    bm_.to_mesh(ob.data); bm_.free(); ob.data.update()
    return len(bad)

def boundary_dist(ob, cap=0.3):
    """Hər təpənin açıq sərhədə qraf məsafəsi -> 'bd' atributu (ölçü: metr)."""
    import heapq
    b = bmesh.new(); b.from_mesh(ob.data); b.verts.ensure_lookup_table()
    d = np.full(len(b.verts), cap); hq = []
    for v in b.verts:
        if v.is_boundary: d[v.index] = 0; hq.append((0.0, v.index))
    heapq.heapify(hq)
    while hq:
        dv, i = heapq.heappop(hq)
        if dv > d[i]: continue
        for e in b.verts[i].link_edges:
            j = e.other_vert(b.verts[i]).index; nd = dv + e.calc_length()
            if nd < d[j]: d[j] = nd; heapq.heappush(hq, (nd, j))
    b.free()
    at = ob.data.attributes.get('bd') or ob.data.attributes.new('bd', 'FLOAT', 'POINT')
    at.data.foreach_set('value', d.astype(np.float32))
    return d

def bake_bd(ob, size):
    sc = bpy.context.scene
    m = bpy.data.materials.get('_BAKE_BD') or bpy.data.materials.new('_BAKE_BD'); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); em = nt.nodes.new('ShaderNodeEmission'); at = nt.nodes.new('ShaderNodeAttribute')
    at.attribute_name = 'bd'; nt.links.new(at.outputs['Fac'], em.inputs['Color']); nt.links.new(em.outputs[0], out.inputs[0])
    tn = nt.nodes.new('ShaderNodeTexImage'); img = bpy.data.images.new('_bk_bd', size, size, float_buffer=True); tn.image = img; nt.nodes.active = tn
    old = list(ob.data.materials); ob.data.materials.clear(); ob.data.materials.append(m)
    activate(ob); sc.cycles.samples = 1; sc.render.bake.margin = 6
    bpy.ops.object.bake(type='EMIT')
    a = np.array(img.pixels[:], np.float32).reshape(size, size, 4)[:, :, 0]; bpy.data.images.remove(img)
    ob.data.materials.clear()
    for mm in old: ob.data.materials.append(mm)
    return a

FAB = {  # parça: (kəlılıq, nümunə)
    'knit': 0.85, 'denim': 0.8, 'wool': 0.88, 'leather': 0.42, 'nylon': 0.72, 'quilt': 0.5, 'suit': 0.7,
    'cotton': 0.8, 'canvas': 0.82, 'fleece': 0.9, 'shoe_leather': 0.32, 'shoe_sneaker': 0.6, 'spandex': 0.45,
}

def paint_cloth(R, bd, spec, J):
    m = R['MASK'] > 0.01
    P = R['POS'][m].astype(np.float64); ao = R['AO'][m]; N = R['NRM'][m]
    x, y, z = P[:, 0], P[:, 1], P[:, 2]; ax = np.abs(x)
    B = bd[m]
    base = srgb2lin(hexc(spec['color']))
    col = np.tile(base, (len(P), 1))
    fab = spec.get('fabric', 'cotton')
    low = fbm(P, 6.0, 3, 3) - 0.5
    fine = vnoise(P * 700.0, 9) - 0.5
    col *= (1 + 0.08 * low + 0.06 * fine)[:, None]
    if fab == 'denim':
        tw = 0.5 + 0.5 * np.sin((x * 0.7 + z + y * 0.7) * 2 * math.pi * 550)
        col *= (0.93 + 0.12 * tw)[:, None]
        wear = smoothstep(0.45, 0.75, fbm(P, 14.0, 3, 21)) * (y < 0)
        for k in ('l-knee', 'r-knee'):
            wear = wear + 0.6 * np.clip(1 - np.linalg.norm(P - np.array(J[k]), axis=1) / 0.09, 0, 1)
        thighf = (z > J['l-knee'].z) & (z < J['pelvis'].z - 0.05) & (y < -0.0)
        wear = wear + 0.35 * thighf * smoothstep(0.3, 0.7, fbm(P, 20.0, 2, 4))
        col = col * (1 + 0.35 * np.clip(wear, 0, 1))[:, None] * np.array([1.0, 1.02, 1.06]) ** np.clip(wear, 0, 1)[:, None]
        stitch = smoothstep(0.004, 0.002, np.abs(B - 0.018)) * (0.5 + 0.5 * np.sign(np.sin(z * 2 * math.pi * 260)))
        col = col * (1 - 0.6 * stitch[:, None]) + srgb2lin(hexc('#b88a4a'))[None, :] * 0.6 * stitch[:, None]
    elif fab in ('wool', 'fleece'):
        sp = smoothstep(0.82, 0.95, vnoise(P * 1500.0, 13))
        col *= (1 + 0.18 * sp - 0.05 * smoothstep(0.7, 0.9, vnoise(P * 900.0, 17)))[:, None]
    elif fab == 'leather':
        cr = np.abs(fbm(P, 30.0, 4, 33) - 0.5)
        col *= (0.78 + 0.5 * smoothstep(0.0, 0.12, cr))[:, None]
        col *= (1 + 0.15 * (fbm(P, 4.0, 2, 7) - 0.5))[:, None]
    elif fab == 'quilt':
        ph = (z / spec.get('quilt', 0.075)) % 1.0
        seam = smoothstep(0.08, 0.0, np.minimum(ph, 1 - ph))
        col *= (1 - 0.45 * seam)[:, None]
    elif fab == 'suit':
        col *= (1 + 0.04 * np.sin((x + z) * 2 * math.pi * 900))[:, None]
    elif fab == 'knit':
        col *= (1 + 0.05 * np.sin(z * 2 * math.pi * 700) * np.sin(x * 2 * math.pi * 350))[:, None]
    # haf/manjet ələmi (rezin)
    rib = spec.get('rib', 0.0)
    if rib > 0:
        r = smoothstep(rib + 0.004, rib, B)
        st = 0.5 + 0.5 * np.sin(np.arctan2(x, y + 0.02) * 220 + x * 2000 * (ax > 0.15))
        col *= (1 - r * (0.06 + 0.12 * st))[:, None]
    # tikis xətti kənar boyunca
    if spec.get('hemline', True) and fab != 'denim':
        s_ = smoothstep(0.0022, 0.0008, np.abs(B - 0.012))
        col *= (1 - 0.25 * s_)[:, None]
    # zamok
    if spec.get('zip'):
        zp = (ax < 0.0045) & (y < J['pelvis'].y) & (z > spec.get('zip_lo', 0)) & (z < spec.get('zip_hi', 9))
        teeth = 0.5 + 0.5 * np.sign(np.sin(z * 2 * math.pi * 300))
        zc = srgb2lin(hexc(spec.get('zip_col', '#2a2a2a')))
        col[zp] = zc * (0.8 + 0.4 * teeth[zp])[:, None]
    if spec.get('zip_edge'):
        ze = (B < 0.006) & (y < J['pelvis'].y - 0.02) & (ax < 0.12) & (z > spec.get('zip_lo', 0)) & (z < spec.get('zip_hi', 9))
        col[ze] = srgb2lin(hexc('#2a2a2a')) * (0.8 + 0.4 * (np.sin(z[ze] * 2 * math.pi * 300) > 0))[:, None]
    for bt in spec.get('buttons', []):
        d = np.linalg.norm(P - np.array(bt), axis=1)
        b_ = smoothstep(0.011, 0.009, d)
        col = col * (1 - b_[:, None]) + srgb2lin(hexc(spec.get('btn_col', '#1a1410')))[None, :] * b_[:, None] * (0.7 + 0.6 * smoothstep(0.003, 0.0, np.abs(d - 0.006)))[:, None]
    for (ctr, hw, hh) in spec.get('pockets', []):
        dx = np.abs(x - ctr[0]) - hw; dz = np.abs(z - ctr[2]) - hh
        edge = smoothstep(0.003, 0.0, np.abs(np.maximum(dx, dz))) * (np.sign(y) == np.sign(ctr[1]))
        col *= (1 - 0.35 * edge)[:, None]
    if spec.get('belt'):
        top = z.max() if len(z) else 0
        bm_ = (B < 0.032) & (z > top - 0.07)
        bc = srgb2lin(hexc(spec['belt'])) * (1 + 0.1 * low)[:, None]
        col[bm_] = bc[bm_]
        bk = bm_ & (ax < 0.022) & (y < 0)
        col[bk] = srgb2lin(hexc('#8a8478'))
    if spec.get('sole'):
        s0, sc_ = spec['sole']
        sm = smoothstep(s0 + 0.002, s0 - 0.002, z)
        col = col * (1 - sm[:, None]) + srgb2lin(hexc(sc_))[None, :] * sm[:, None] * (1 + 0.05 * fine)[:, None]
        ln = smoothstep(0.0015, 0.0, np.abs(z - s0)); col *= (1 - 0.4 * ln)[:, None]
    col *= (0.25 + 0.75 * ao)[:, None] ** 0.9
    out = np.zeros(R['POS'].shape, np.float32); out[m] = lin2srgb(col)
    return out

def texture_shell(ob, spec, J, rig, size=2048, occluders=()):
    isolate_render([ob] + list(occluders))
    R = bake_maps(ob, size, rig, ao_samples=16)
    bd = bake_bd(ob, size) if 'bd' in ob.data.attributes else np.full(R['MASK'].shape, 0.3)
    A = paint_cloth(R, bd, spec, J)
    A = dilate(A, R['MASK'] > 0.01, 12)
    img = save_png(A, '%s/%s.png' % (TEX_DIR, ob.name))
    mat = make_mat('M_' + ob.name, img, rough=spec.get('rough', FAB.get(spec.get('fabric', 'cotton'), 0.8)))
    ob.data.materials.clear(); ob.data.materials.append(mat)
    return mat

def finalize_shell(ob, solid=0.003):
    if solid > 0:
        md = ob.modifiers.new('Sol', 'SOLIDIFY'); md.thickness = solid; md.offset = -1; md.use_rim = True; md.use_even_offset = False; md.thickness_clamp = 1.0
        md.material_offset_rim = 0
        activate(ob); bpy.ops.object.modifier_apply(modifier='Sol')

TOPS = {  # kind/style: off, smooth, hem(pelvis-), cuff('short'|'long'), neck, collar, fabric, rib, solid
    'tee':        dict(off=0.005, sm=4, hem=0.10, cuff='short', neck='crew', collar=None, fabric='knit', rib=0.0),
    'longsleeve': dict(off=0.005, sm=4, hem=0.08, cuff='long', neck='crew', collar=None, fabric='knit', rib=0.0),
    'shirt':      dict(off=0.007, sm=5, hem=0.10, cuff='long', neck='high', collar='shirt', fabric='cotton', buttons=True),
    'hoodie':     dict(off=0.016, sm=10, hem=0.10, cuff='long', neck='crew', collar='hood', fabric='fleece', rib=0.045),
    'bomber':     dict(off=0.022, sm=10, hem=0.04, cuff='long', neck='crew', collar='stand', fabric='nylon', rib=0.045, zip=True),
    'puffer':     dict(off=0.030, sm=12, hem=0.07, cuff='long', neck='high', collar='stand', fabric='quilt', rib=0.0, zip=True, quilt=0.075),
    'leather':    dict(off=0.020, sm=8, hem=0.06, cuff='long', neck='crew', collar='shirt', fabric='leather', zip=True),
    'shirtjk':    dict(off=0.018, sm=8, hem=0.08, cuff='long', neck='crew', collar='shirt', fabric='canvas', buttons=True),
    'track':      dict(off=0.012, sm=7, hem=0.06, cuff='long', neck='high', collar='stand', fabric='nylon', rib=0.03, zip=True),
    'suit':       dict(off=0.017, sm=10, hem=0.13, cuff='long', neck='v', collar='lapel', fabric='suit', buttons=True),
    'coat':       dict(off=0.026, sm=12, hem=0.06, cuff='long', neck='v', collar='lapel', fabric='wool', buttons=True),
}
BOTTOMS = {
    'jeans':    dict(off=0.008, sm=4, hem=0.0, fabric='denim', belt='#2a1c14', flare=0.014),
    'trousers': dict(off=0.011, sm=6, hem=-0.015, fabric='suit', belt='#141414', flare=0.008),
    'cargo':    dict(off=0.014, sm=4, hem=0.01, fabric='canvas', belt='#1a1a1a', flare=0.004, cargo=True),
    'chinos':   dict(off=0.009, sm=3, hem=0.0, fabric='cotton', belt='#3a2a1c', flare=0.005),
    'leggings': dict(off=0.0025, sm=0, hem=0.03, fabric='spandex', belt=None, flare=0.0),
}
SHOES = {
    'sneaker': dict(h=0.055, off=0.011, sole=0.026, fabric='shoe_sneaker'),
    'leather': dict(h=0.045, off=0.008, sole=0.013, fabric='shoe_leather'),
    'boot':    dict(h=0.13, off=0.009, sole=0.02, fabric='shoe_leather'),
    'loafer':  dict(h=0.035, off=0.007, sole=0.01, fabric='shoe_leather'),
}

def _neck_sel(J, r=0.14, dz=0.10):
    nk = np.array(J['neck'])
    return lambda p: (p[2] > nk[2] - dz) and math.hypot(p[0] - nk[0], p[1] - nk[1]) < r

def _radial(J, p):
    nk = np.array(J['neck']); v = np.array([p[0] - nk[0], p[1] - nk[1], 0.0]); n = np.linalg.norm(v)
    return v / n if n > 1e-6 else v

def build_top(ctx, name, spec, layer, c, W):
    J, L, body = ctx['J'], ctx['L'], ctx['body']
    kind = spec['kind']; st = spec.get('style')
    key = st if kind == 'jacket' else kind
    if key == 'shirt' and kind == 'jacket': key = 'shirtjk'
    T = dict(TOPS[key])
    pel = J['pelvis'].z; nk = J['neck']
    cuff = (J['l-elbow'].z - 0.07) if T['cuff'] == 'short' else (J['l-hand'].z + 0.035)
    g = dict(hem=pel - T['hem'], cuff=cuff, neck=T['neck'])
    if T['neck'] == 'v':
        g['vdepth'] = nk.z - (0.28 if key == 'suit' else 0.17)
    if spec.get('open') and T['neck'] == 'v': g['vdepth'] = pel + 0.05
    reg = top_region(c, W, J, L, g)
    if spec.get('open'):
        x, y, z = c[:, 0], c[:, 1], c[:, 2]
        gap = 0.035 + 0.035 * np.clip((nk.z - z) / (nk.z - pel), 0, 1)
        reg &= ~((np.abs(x) < gap) & (y < nk.y - 0.01) & (W['arm'] < 0.3))
    off = T['off'] + 0.0045 * layer
    extra = None
    if T.get('quilt'):
        q = T['quilt']
        extra = lambda cc: 0.012 * (0.5 + 0.5 * np.cos(2 * math.pi * cc[:, 2] / q))
    offa = off * (1 - 0.45 * np.clip(W['arm'], 0, 1))
    ob = make_shell(body, reg, 'CL_%s%d_%s' % (key, layer, name), off, smooth=T['sm'], solid=0, extra_off=extra, off_arr=offa)
    # yaxalıq
    col = T['collar']
    if col == 'stand':
        extrude_boundary(ob, _neck_sel(J), lambda p, s: np.array([0, 0, 0.02]) - _radial(J, p) * 0.004, steps=2)
    elif col == 'shirt':
        extrude_boundary(ob, _neck_sel(J), lambda p, s: (np.array([0, 0, 0.016]) - _radial(J, p) * 0.003) if s == 0 else (_radial(J, p) * 0.014 + np.array([0, 0, -0.018])), steps=2)
    elif col == 'lapel':
        vsel = lambda p: (p[2] > g.get('vdepth', 0) - 0.01) and abs(p[0]) < 0.13 and p[1] < nk.y - 0.005 and p[2] < nk.z - 0.04
        extrude_boundary(ob, vsel, lambda p, s: np.array([math.copysign(0.045, p[0]), -0.006, 0.0]), steps=1)
        extrude_boundary(ob, _neck_sel(J, 0.13, 0.06), lambda p, s: (np.array([0, 0, 0.025]) - _radial(J, p) * 0.004) if s == 0 else (_radial(J, p) * 0.03 + np.array([0, 0, -0.03])), steps=2)
    sanitize(ob, body, 0.12 if key != 'coat' else 0.2)
    boundary_dist(ob)
    paint = dict(color=spec['color'], fabric=T['fabric'], rib=T.get('rib', 0), quilt=T.get('quilt', 0.075))
    if T.get('zip') and not spec.get('open'): paint.update(zip=True, zip_lo=pel - T['hem'], zip_hi=nk.z + 0.05)
    if T.get('zip') and spec.get('open'): paint.update(zip_edge=True, zip_lo=pel - T['hem'], zip_hi=nk.z)
    if T.get('buttons') and not spec.get('open'):
        ys = coords(ob); fr = ys[(np.abs(ys[:, 0]) < 0.01) & (ys[:, 1] < nk.y)]
        zs = np.linspace(g.get('vdepth', nk.z - 0.05) - 0.01, pel - T['hem'] + 0.06, 4 if key != 'shirt' else 6)
        bts = []
        for zz in zs:
            cand = fr[np.abs(fr[:, 2] - zz) < 0.02]
            if len(cand): p = cand[cand[:, 1].argmin()]; bts.append((0.0 if key in ('shirt', 'shirtjk', 'suit') else 0.035, p[1], zz))
        paint['buttons'] = bts
        if key in ('shirt',): paint['btn_col'] = '#d8d8d8'
    if key == 'hoodie':
        paint['pockets'] = [((0.0, -1, pel + 0.02), 0.11, 0.06)]
    ctx.setdefault('cloth', []).append((ob, paint, reg))
    if col == 'hood': ctx['cloth'].append((make_hood(ctx, name, spec['color'], off), dict(color=spec['color'], fabric=T['fabric']), None))
    if key == 'coat':
        coat_skirt(ctx, ob, spec, pel - T['hem'])
        cov = (c[:, 2] > J['l-knee'].z + 0.02) & (c[:, 2] < pel) & ((W['leg'] + W['hips']) > 0.5)
        ctx['cloth'][-1] = (ob, paint, reg)
    return ob

def coat_skirt(ctx, ob, spec, hem):
    """Palto ətəyi: gövdə qınının alt sərhədini dizə qədər aşağı uzatır (genişlənərək)."""
    J = ctx['J']; knee = J['l-knee'].z - 0.04
    steps = max(2, int((hem - knee) / 0.045)); dz = (hem - knee) / steps
    cx = 0.0; cy = J['pelvis'].y
    nv0 = len(ob.data.vertices)
    bvh = _bvh(ctx['body'])
    bb = bmesh.new(); bb.from_mesh(ob.data)
    bzs = [v.co.z for v in bb.verts if v.is_boundary and abs(v.co.x) < 0.22]; bb.free()
    hem = min(bzs) if bzs else hem
    steps = max(2, int((hem - knee) / 0.045)); dz = (hem - knee) / steps
    def sel(p): return p[2] < hem + 0.03 and abs(p[0]) < 0.30
    def vec(p, s):
        r = np.array([p[0] - cx, (p[1] - cy) * 1.0, 0.0]); n = np.linalg.norm(r); r = r / n if n > 1e-6 else r
        return r * 0.007 + np.array([0, 0, -dz])
    extrude_boundary(ob, sel, vec, steps=steps)
    # ayaqlardan kənar saxıla, açıq palto: ön yarıq qalsın (extrude onsuz da yarığı izləyir)
    c = coords(ob)
    for i in range(nv0, len(c)):
        loc, nn, _, _ = bvh.find_nearest(Vector(c[i]))
        if loc is not None:
            d = (Vector(c[i]) - loc).dot(nn)
            if d < 0.025: c[i] = np.array(Vector(c[i]) + nn * (0.025 - d))
    set_coords(ob, c)
    # çəkilər: ətək əsasən çanaq + az bud
    W = {vg.name: vg for vg in ob.vertex_groups}
    for i in range(nv0, len(c)):
        t = np.clip((hem - c[i, 2]) / max(0.05, hem - knee), 0, 1)
        side = 'L' if c[i, 0] >= 0 else 'R'
        for b in BONES11:
            try: W[b].remove([i])
            except Exception: pass
        a = 0.45 * t
        W['hips'].add([i], 1 - a, 'REPLACE'); W['thigh_' + side].add([i], a, 'REPLACE')

def make_hood(ctx, name, color, off):
    """Kapüon: kürəyin üstündə qəhvəyə yatırılmış qalın qat (bədəndən törədilir)."""
    J = ctx['J']; nk = np.array(J['neck']); body = ctx['body']
    c = coords(body); W = bone_weights(body)
    x, y, z = c[:, 0], c[:, 1], c[:, 2]
    zt = nk[2] - 0.01; zb = nk[2] - 0.22
    half = 0.07 + 0.09 * np.clip((z - zb) / (zt - zb), 0, 1)
    reg = (y > nk[1] - 0.005) & (z < zt) & (z > zb) & (np.abs(x) < half) & (W['arm'] < 0.3)
    cz = (zt + zb) / 2
    bulge = lambda cc: 0.03 * np.clip(1 - ((cc[:, 2] - cz) / ((zt - zb) / 2)) ** 2, 0, 1) * np.clip(1 - (cc[:, 0] / 0.16) ** 2, 0, 1)
    ob = make_shell(body, reg, 'CL_hood_' + name, off + 0.012, smooth=8, solid=0, extra_off=bulge)
    return ob

def _uv_box(me, scale=2.0):
    if not me.uv_layers: me.uv_layers.new(name='UVMap')
    activate_mesh = None
    ob = bpy.data.objects.new('_tmpuv', me); bpy.context.scene.collection.objects.link(ob)
    activate(ob); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.01)
    bpy.ops.object.mode_set(mode='OBJECT'); bpy.data.objects.remove(ob, do_unlink=True)

def make_coat_skirt(ctx, name, spec, off):
    J = ctx['J']; ref = ctx['refs']['skirt']
    pel = J['pelvis'].z; knee = J['l-knee'].z
    c = coords(ref)
    keep = (c[:, 2] < pel - 0.03) & (c[:, 2] > knee - 0.06)
    if spec.get('open'):
        keep &= ~((np.abs(c[:, 0]) < 0.03 + 0.02 * np.clip((pel - c[:, 2]) / 0.4, 0, 1)) & (c[:, 1] < 0))
    ob = copy_subset(ref, np.nonzero(keep)[0], 'CL_coatsk_' + name)
    ob.hide_set(False)
    for m in list(ob.modifiers): ob.modifiers.remove(m)
    smooth_shell(ob, 3)
    cc = coords(ob); n = vnormals(ob)
    # belə yaxın daralma, aşağı doğru genişləmə
    t = np.clip((pel - cc[:, 2]) / max(0.05, pel - knee), 0, 1)
    set_coords(ob, cc + n * (off * 0.4 + 0.012 * t)[:, None])
    for p_ in ob.data.polygons: p_.use_smooth = True
    return ob

def build_bottom(ctx, name, spec, c, W):
    J = ctx['J']; B = BOTTOMS[spec['kind']]
    pel = J['pelvis'].z; ank = J['l-ankle'].z; kn = J['l-knee'].z
    reg = bottom_region(c, W, J, ctx['L'], dict(waist=pel + 0.05, hem=ank + B['hem']))
    fl = B['flare']
    extra = (lambda cc: fl * smoothstep(kn, ank, cc[:, 2])) if fl else None
    ob = make_shell(ctx['body'], reg, 'CL_%s_%s' % (spec['kind'], name), B['off'], smooth=B['sm'], solid=0, extra_off=extra)
    sanitize(ob, ctx['body'], 0.1)
    boundary_dist(ob)
    paint = dict(color=spec['color'], fabric=B['fabric'])
    if B.get('cargo'):
        paint['pockets'] = [((s * 0.15, -1, kn + 0.17), 0.05, 0.07) for s in (-1, 1)]
    ctx.setdefault('cloth', []).append((ob, paint, reg))
    ctx['belt'] = (ob, B.get('belt'), pel + 0.05)
    return ob

def build_shoes(ctx, name, spec, c, W):
    """Ayaqqabı: ayağın qabarıq örtüyü (convex hull) + hamarlama + dəri/alt taban teksturu."""
    J = ctx['J']; S = SHOES[spec['kind']]
    ank = J['l-ankle'].z
    reg = (W['leg'] > 0.5) & (c[:, 2] < ank + S['h'])
    me = bpy.data.meshes.new('CL_shoes_' + name); bb = bmesh.new()
    for sgn in (1, -1):
        pts = c[reg & (np.sign(c[:, 0]) == sgn)]
        vs = [bb.verts.new(tuple(p)) for p in pts]
        r = bmesh.ops.convex_hull(bb, input=vs)
        dv = {g for g in list(r['geom_interior']) + list(r['geom_unused']) if isinstance(g, bmesh.types.BMVert)}
        bmesh.ops.delete(bb, geom=list(dv), context='VERTS')
    bmesh.ops.remove_doubles(bb, verts=bb.verts[:], dist=0.004)
    bmesh.ops.triangulate(bb, faces=bb.faces[:])
    bmesh.ops.subdivide_edges(bb, edges=bb.edges[:], cuts=1, use_grid_fill=True)
    for _ in range(6): bmesh.ops.smooth_vert(bb, verts=bb.verts[:], factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bmesh.ops.recalc_face_normals(bb, faces=bb.faces[:])
    for v in bb.verts: v.co = v.co + v.normal * S['off']
    # üst ağzı: topuğun üstündəki üzləri sil (açıq ağız)
    top = ank + S['h'] - 0.004
    bmesh.ops.delete(bb, geom=[f for f in bb.faces if all(v.co.z > top for v in f.verts)], context='FACES')
    for v in bb.verts: v.co.z = max(v.co.z, 0.0)
    bb.to_mesh(me); bb.free()
    ob = bpy.data.objects.new('CL_shoes_' + name, me); link(ob)
    for p_ in me.polygons: p_.use_smooth = True
    _uv_box(me)
    transfer_weights(ctx['body'], ob)
    boundary_dist(ob)
    paint = dict(color=spec['color'], fabric=S['fabric'], sole=(S['sole'], spec.get('sole', '#151515')), hemline=True)
    ctx.setdefault('cloth', []).append((ob, paint, reg))
    return ob

def build_clothes(ctx, name, cfg):
    body = ctx['body']; c = coords(body); W = bone_weights(body)
    ctx['cloth'] = []
    if cfg.get('bottom'): build_bottom(ctx, name, cfg['bottom'], c, W)
    for i, t in enumerate(cfg.get('top', [])): build_top(ctx, name, t, i, c, W)
    if cfg.get('shoes'): build_shoes(ctx, name, cfg['shoes'], c, W)
    return ctx['cloth']

def texture_clothes(ctx, name, size=2048):
    rig = ctx['rig']; J = ctx['J']
    allc = [o for o, _, _ in ctx['cloth']]
    for ob, paint, reg in ctx['cloth']:
        if 'bd' not in ob.data.attributes: boundary_dist(ob)
        _uv_box(ob.data)
        if ctx.get('belt') and ob is ctx['belt'][0] and ctx['belt'][1]:
            paint['belt'] = ctx['belt'][1]
        texture_shell(ob, paint, J, None, size, occluders=[o for o in allc if o is not ob] + [ctx['body']])

def hide_covered_body(ctx, erode=2):
    body = ctx['body']; nv = len(body.data.vertices)
    cov = np.zeros(nv, bool)
    for ob, paint, reg in ctx['cloth']:
        if reg is not None: cov |= reg
    # sinir halqalarını saxla (eroziya)
    b = bmesh.new(); b.from_mesh(body.data); b.verts.ensure_lookup_table()
    for _ in range(erode):
        bad = cov.copy()
        for v in b.verts:
            if cov[v.index] and any(not cov[e.other_vert(v).index] for e in v.link_edges): bad[v.index] = False
        cov = bad
    b.free()
    delete_verts(body, cov)
    return int(cov.sum())

# ---------------------------------------------------------------- aksesuarlar
def _finish_acc(ob, bone, mat, rig=None):
    for p_ in ob.data.polygons: p_.use_smooth = True
    ob.data.materials.clear(); ob.data.materials.append(mat)
    ob.vertex_groups.clear()
    for b in BONES11: ob.vertex_groups.new(name=b)
    ob.vertex_groups[bone].add(list(range(len(ob.data.vertices))), 1.0, 'REPLACE')
    if rig: attach(ob, rig)
    return ob

def tube(points, radius, name, segs=8, closed=False):
    pts = [Vector(p) for p in points]; verts = []; faces = []
    n = len(pts)
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized() if not closed else (pts[(i + 1) % n] - pts[(i - 1) % n]).normalized()
        a = t.orthogonal().normalized(); b = t.cross(a).normalized()
        r = radius[i] if isinstance(radius, (list, tuple)) else radius
        for k in range(segs):
            ang = 2 * math.pi * k / segs
            verts.append(p + (a * math.cos(ang) + b * math.sin(ang)) * r)
    rng = n if closed else n - 1
    for i in range(rng):
        j = (i + 1) % n
        for k in range(segs):
            faces.append((i * segs + k, i * segs + (k + 1) % segs, j * segs + (k + 1) % segs, j * segs + k))
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    ob = bpy.data.objects.new(name, me); link(ob); return ob

def rbox(name, size, center, bevel=0.02, rot=None):
    me = bpy.data.meshes.new(name); b = bmesh.new()
    bmesh.ops.create_cube(b, size=1.0)
    for v in b.verts: v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    bmesh.ops.bevel(b, geom=b.edges[:] + b.verts[:], offset=bevel, segments=3, affect='EDGES')
    if rot: bmesh.ops.rotate(b, verts=b.verts[:], cent=(0, 0, 0), matrix=rot)
    bmesh.ops.translate(b, verts=b.verts[:], vec=Vector(center))
    b.to_mesh(me); b.free()
    ob = bpy.data.objects.new(name, me); link(ob); return ob

def join(objs, name):
    activate(objs[0])
    for o in objs: o.select_set(True)
    bpy.ops.object.join(); ob = bpy.context.object; ob.name = name; ob.data.name = name; return ob

def body_surface(ctx, p, out=0.0):
    loc, nn, _, _ = ctx.setdefault('_bvh', _bvh(ctx['body'])).find_nearest(Vector(p))
    return loc + nn * out, nn

HAT_OVERLAP = 0.045   # saç örtüyünün papaq altına girməsi (m); kartlar isə papaq kənarından yuxarıda çıxmır (_hair_cards)

def _fill_weights(ob):
    """Vertex group-u olmayan təpələrə ən yaxın çəkili təpənin çəkilərini köçürür."""
    me = ob.data; co = coords(ob)
    has = np.array([len(v.groups) > 0 for v in me.vertices])
    if has.all() or not has.any():
        return
    src = np.nonzero(has)[0]
    for i in np.nonzero(~has)[0]:
        j = src[np.argmin(((co[src] - co[i]) ** 2).sum(1))]
        for g in me.vertices[j].groups:
            ob.vertex_groups[g.group].add([int(i)], g.weight, 'REPLACE')

def hat_rim_z(L, cfg, y):
    """Papağın aşağı kənarının z-i (y-ə görə: öndən arxaya xətti), make_hat-dakı ilə eyni."""
    zf, zb = hat_rim(L, None, cfg['hat']['kind'])
    t = np.clip((y - (L['head_c'].y - 0.10)) / 0.2, 0, 1)
    return zf + (zb - zf) * t - 0.004

def hat_rim(L, J, kind):
    return (L['eye_z'] + (0.040 if kind == 'cap' else 0.045), L['eye_z'] - 0.005)   # ön, arxa

def make_hat(ctx, name, spec):
    J, L, body = ctx['J'], ctx['L'], ctx['body']
    kind = spec['kind']; hc = np.array(J['head'])
    zf, zb = hat_rim(L, J, kind)
    c = coords(body)
    t = np.clip((c[:, 1] - (hc[1] - 0.10)) / 0.2, 0, 1)
    rim = zf + (zb - zf) * t
    # 2026-12-17: arxada başın aşağısı (ənsə) çəkidə boyuna aiddir, papaq orada rim-dən ~6 sm yuxarıda bitirdi və saçla
    # papaq arasında dəri xətti görünürdü. Arxa tərəf (qulaqlardan arxada) çəkidən asılı olmayaraq rim-ə qədər örtülür.
    back = (c[:, 1] > hc[1] + 0.03) & (c[:, 2] > L['neck'].z + 0.04)
    reg = (c[:, 2] > rim) & ((bone_weights(body)['head'] > 0.5) | back)
    ob = make_shell(body, reg, 'ACC_hat_' + name, 0.016 if kind == 'cap' else 0.02, smooth=6, solid=0)
    cc = coords(ob)
    if kind == 'flatcap':
        top = cc[:, 2].max(); zr = cc[:, 2].min()
        k = (cc[:, 2] - zr) / max(1e-4, top - zr)
        cc[:, 2] = zr + (cc[:, 2] - zr) * (1 - 0.06 * k)
        cc[:, 1] -= 0.03 * k * (cc[:, 1] < hc[1])
        cc[:, 0] *= 1.0 + 0.10 * k
        set_coords(ob, cc)
    finalize_shell(ob, 0.004)
    # günəşlik (brim)
    front = cc[(cc[:, 1] < hc[1] - 0.03)]
    rimpts = front[np.abs(front[:, 2] - (front[:, 2].min())) < 0.015]
    ang = np.linspace(-1.15, 1.15, 13)
    R = 0.085 if kind == 'cap' else 0.075
    # 2026-12-17: günəşlik papağın real ön kənarına bərkidilir (qabıq hamarlananda kənar zf-dən ~1.5 sm qalxırdı,
    # günəşliklə papaq arasında alın dərisi görünürdü)
    cf = coords(ob); fr = cf[(cf[:, 1] < hc[1] - 0.06) & (np.abs(cf[:, 0]) < 0.04)]
    z_edge = fr[:, 2].min() + 0.004 if len(fr) else zf - 0.004
    ctr = np.array([0, hc[1] - 0.02, z_edge])
    L_ = 0.075 if kind == 'cap' else 0.05
    verts = []; faces = []
    for a in ang:
        d = np.array([math.sin(a), -math.cos(a), 0])
        p0 = ctr + d * R; p1 = ctr + d * (R + L_ * math.cos(a * 0.9)) + np.array([0, 0, -0.012 if kind == 'cap' else -0.006])
        verts += [p0, p1]
    for i in range(len(ang) - 1):
        faces.append((2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1))
    me = bpy.data.meshes.new('ACC_brim_' + name); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    br = bpy.data.objects.new('ACC_brim_' + name, me); link(br)
    md = br.modifiers.new('S', 'SOLIDIFY'); md.thickness = 0.005; activate(br); bpy.ops.object.modifier_apply(modifier='S')
    for o in (ob, br): _uv_box(o.data)
    hat = join([ob, br], 'ACC_hat_' + name)
    # 2026-12-17: günəşlik (from_pydata) çəkisiz idi -> glTF onu "neutral_bone"a bağlayırdı, ragdoll-da başla getmir,
    # göyərtədə havada qara ləkə kimi qalırdı. Çəkisiz təpələr ən yaxın çəkili təpənin çəkilərini alır.
    _fill_weights(hat)
    boundary_dist(hat)
    ctx.setdefault('cloth', []).append((hat, dict(color=spec['color'], fabric='wool' if kind == 'flatcap' else 'canvas'), None))
    return hat

def make_glasses(ctx, name, spec):
    J, L = ctx['J'], ctx['L']; objs = []
    yf = L['eye_y'] - 0.032
    for k in ('l-eye', 'r-eye'):
        e = J[k]; pts = []
        for i in range(24):
            a = 2 * math.pi * i / 24
            pts.append((e.x + 0.026 * math.cos(a) * (1 + 0.1 * math.copysign(1, e.x) * math.cos(a)), yf, e.z - 0.002 + 0.019 * math.sin(a)))
        objs.append(tube(pts, 0.0016, 'g_' + k, 6, closed=True))
        ex = e.x + math.copysign(0.028, e.x)
        tp = [(ex, yf, e.z + 0.008), (ex + math.copysign(0.01, e.x), yf + 0.02, e.z + 0.008)]
        hb = body_surface(ctx, (math.copysign(0.07, e.x), J['head'].y + 0.02, e.z - 0.005), 0.003)[0]
        tp += [(hb.x, hb.y - 0.06, hb.z + 0.006), (hb.x, hb.y, hb.z), (hb.x - math.copysign(0.004, e.x), hb.y + 0.02, hb.z - 0.02)]
        objs.append(tube(tp, 0.0014, 'gt_' + k, 6))
    objs.append(tube([(J['r-eye'].x + 0.026, yf, J['l-eye'].z + 0.006), (0, yf - 0.004, J['l-eye'].z + 0.009), (J['l-eye'].x - 0.026, yf, J['l-eye'].z + 0.006)], 0.0015, 'gb', 6))
    g = join(objs, 'ACC_glasses_' + name)
    return _finish_acc(g, 'head', make_mat('M_metal', color=spec.get('color', '#9a9a9a'), rough=0.3, metal=1.0), ctx['rig'])

def _torso_back(ctx, z):
    c = coords(ctx['body']); sel = (np.abs(c[:, 2] - z) < 0.02) & (np.abs(c[:, 0]) < 0.05)
    return c[sel, 1].max() if sel.any() else 0.1

def _torso_halfwidth(ctx, z):
    c = coords(ctx['body']); W = ctx.setdefault('_W', bone_weights(ctx['body']))
    sel = (np.abs(c[:, 2] - z) < 0.02) & (W['core'] > 0.6)
    return np.abs(c[sel, 0]).max() if sel.any() else 0.17

def make_backpack(ctx, name, spec, extra_off):
    J = ctx['J']; sh = J['l-shoulder'].z
    zc = sh - 0.24; yb = _torso_back(ctx, zc) + extra_off + 0.075
    bag = rbox('bp', (0.30, 0.15, 0.42), (0, yb, zc), 0.045)
    pk = rbox('bpk', (0.22, 0.05, 0.18), (0, yb + 0.085, zc - 0.08), 0.02)
    straps = []
    for s in (1, -1):
        x0 = s * 0.075
        top = (x0, yb - 0.05, zc + 0.20)
        ps = body_surface(ctx, (s * 0.10, J['l-shoulder'].y, sh + 0.03), extra_off + 0.01)[0]
        fr = body_surface(ctx, (s * 0.12, J['l-shoulder'].y - 0.12, sh - 0.12), extra_off + 0.01)[0]
        ar = body_surface(ctx, (s * 0.15, J['l-shoulder'].y - 0.02, sh - 0.25), extra_off + 0.01)[0]
        bot = (s * 0.12, yb - 0.05, zc - 0.17)
        straps.append(tube([top, tuple(ps + Vector((0, 0.02, 0.01))), tuple(fr), tuple(ar), bot], 0.012, 'st', 6))
    for o in [bag, pk]: _uv_box(o.data)
    ob = join([bag, pk] + straps, 'ACC_backpack_' + name)
    _uv_box(ob.data)
    ob.vertex_groups.clear(); [ob.vertex_groups.new(name=b) for b in BONES11]
    ob.vertex_groups['spine'].add(list(range(len(ob.data.vertices))), 1.0, 'REPLACE')
    boundary_dist(ob)
    ctx.setdefault('cloth', []).append((ob, dict(color=spec['color'], fabric='nylon', hemline=False), None))
    return ob

def make_shoulderbag(ctx, name, spec, extra_off, cross=False):
    J = ctx['J']; pel = J['pelvis'].z; side = -1 if spec.get('side', 'R') == 'R' else 1
    if cross:
        zc = pel + 0.02; hw = _torso_halfwidth(ctx, zc)
        ctr = body_surface(ctx, (side * hw * 0.55, -0.2, zc), extra_off + 0.045)[0]
        bag = rbox('sb', (0.20, 0.07, 0.13), tuple(ctr), 0.02)
        sh = body_surface(ctx, (-side * 0.12, J['l-shoulder'].y, J['l-shoulder'].z + 0.03), extra_off + 0.008)[0]
        mid = body_surface(ctx, (0.0, -0.2, J['l-shoulder'].z - 0.2), extra_off + 0.01)[0]
        bk = body_surface(ctx, (0.0, 0.2, J['l-shoulder'].z - 0.22), extra_off + 0.01)[0]
        st1 = tube([tuple(ctr + Vector((-side * 0.09, 0, 0.06))), tuple(mid), tuple(sh)], 0.006, 's1', 6)
        st2 = tube([tuple(sh), tuple(bk), tuple(ctr + Vector((side * 0.09, 0.03, 0.06)))], 0.006, 's2', 6)
        objs = [bag, st1, st2]
    else:
        zc = pel + 0.05; hw = _torso_halfwidth(ctx, zc)
        ctr = Vector((side * (hw + extra_off + 0.045), 0.06, zc))
        bag = rbox('sb', (0.08, 0.28, 0.21), tuple(ctr), 0.035)
        sh = body_surface(ctx, (side * 0.11, J['l-shoulder'].y, J['l-shoulder'].z + 0.03), extra_off + 0.008)[0]
        st = tube([tuple(ctr + Vector((0, -0.11, 0.10))), tuple(sh + Vector((0, -0.05, -0.02))), tuple(sh), tuple(sh + Vector((0, 0.05, -0.02))), tuple(ctr + Vector((0, 0.11, 0.10)))], 0.008, 's1', 6)
        objs = [bag, st]
    for o in objs: _uv_box(o.data)
    ob = join(objs, 'ACC_bag_' + name)
    ob.vertex_groups.clear(); [ob.vertex_groups.new(name=b) for b in BONES11]
    ob.vertex_groups['spine'].add(list(range(len(ob.data.vertices))), 1.0, 'REPLACE')
    boundary_dist(ob)
    ctx.setdefault('cloth', []).append((ob, dict(color=spec['color'], fabric='leather', hemline=False, rough=0.45), None))
    return ob

def build_acc(ctx, name, cfg):
    outer = 0.0
    for t in cfg.get('top', []):
        key = t.get('style') if t['kind'] == 'jacket' else t['kind']
        key = 'shirtjk' if (t['kind'] == 'jacket' and key == 'shirt') else key
        outer = max(outer, TOPS[key]['off'])
    if cfg.get('hat'): make_hat(ctx, name, cfg['hat'])
    for a in cfg.get('acc', []):
        if a['kind'] == 'backpack': make_backpack(ctx, name, a, outer)
        elif a['kind'] == 'shoulderbag': make_shoulderbag(ctx, name, a, outer)
        elif a['kind'] == 'crossbody': make_shoulderbag(ctx, name, a, outer, cross=True)
        elif a['kind'] == 'glasses': make_glasses(ctx, name, a)

# ---------------------------------------------------------------- yiğma
def load_people():
    g = {}; exec(open(os.path.dirname(ROOT) + '/blender_scripts/mpfb_people.py').read(), g); return g['PEOPLE']

def cleanup(name):
    for o in list(bpy.data.objects):
        if o.name.endswith('_' + name) and (o.name.split('_')[0] in ('MB', 'SKIN', 'EYES', 'LASH', 'REF', 'RIG', 'HAIR', 'HAIRCAP', 'CL', 'ACC')):
            bpy.data.objects.remove(o, do_unlink=True)
    for me in list(bpy.data.meshes):
        if me.users == 0: bpy.data.meshes.remove(me)
    for a in list(bpy.data.armatures):
        if a.users == 0: bpy.data.armatures.remove(a)
    for im in list(bpy.data.images):
        if im.users == 0: bpy.data.images.remove(im)

def build_head(name, cfg=None):
    cfg = cfg or load_people()[name]
    cleanup(name)
    bm = make_base(name, cfg['macro'], cfg.get('face'))
    c = coords(bm); body = group_members(bm, ['body'])
    s = cfg['height'] / c[body, 2].max(); set_coords(bm, c * s)
    J = joints(bm)
    P = split_parts(bm, name)
    rig = fit_rig(J, name)
    body = P['body']; body.name = 'SKIN_' + name
    for o in (body,):
        am = o.modifiers.new('Armature', 'ARMATURE'); am.object = rig; o.parent = rig
    for p_ in body.data.polygons: p_.use_smooth = True
    L = face_landmarks(coords(body), J)
    P['eyes'].name = 'REF_eyes_' + name; P['eyes'].hide_set(True)
    bpy.data.objects.remove(P['lashes'], do_unlink=True)
    eyes = make_eyes(P['eyes'], name, cfg.get('iris', '#3a2516'), rig)
    bm.hide_set(True)
    return dict(bm=bm, J=J, L=L, rig=rig, body=body, eyes=eyes, hair=[], refs=P)

def build_person(name, cfg=None, skin_size=4096, cloth_size=2048, export=True, out=None):
    import time
    t0 = time.time()
    cfg = dict(cfg or load_people()[name])
    ctx = build_head(name, cfg)
    build_clothes(ctx, name, cfg)
    build_acc(ctx, name, cfg)
    cfg['_coll'] = [o for o, _, _ in ctx['cloth'] if o.name.startswith('CL_') and not o.name.startswith(('CL_shoes', 'CL_hood'))]
    ctx['hair'] = make_hair(ctx['body'], name, ctx['L'], ctx['J'], cfg, ctx['rig']) or []
    texture_clothes(ctx, name, cloth_size)
    hide_covered_body(ctx, 2)
    skin_texture(ctx, name, cfg, skin_size)
    for ob, _, _ in ctx['cloth']:
        if ob.name.startswith('CL_'): finalize_shell(ob, 0.003)
        attach(ob, ctx['rig'])
    bpy.app.driver_namespace['ctx_' + name] = ctx
    info = dict(sec=round(time.time() - t0))
    if export: info.update(export_person(ctx, name, out))
    return ctx, info

def skin_texture(ctx, name, cfg, size=4096):
    body = ctx['body']; rig = ctx['rig']
    occ = [body] + [o for o in bpy.data.objects if o.name.endswith('_' + name) and o.type == 'MESH' and o.name.split('_')[0] in ('CL', 'HAIRCAP', 'EYES')]
    isolate_render(occ)
    R = bake_maps(body, size, rig, ao_samples=24)
    A = paint_skin(R, ctx['J'], ctx['L'], cfg)
    A = dilate(A, R['MASK'] > 0.01, 16)
    img = save_png(A, '%s/%s_skin.png' % (TEX_DIR, name))
    mat = make_mat('M_%s_skin' % name, img, rough=0.5)
    body.data.materials.clear(); body.data.materials.append(mat)
    return img

def show_only(name):
    for o in bpy.data.objects:
        mine = o.name.endswith('_' + name) and o.type == 'MESH' and o.name.split('_')[0] in ('SKIN', 'EYES', 'HAIR', 'HAIRCAP', 'CL', 'ACC')
        o.hide_render = not (mine or o.name in ('KEY', 'FILL', 'RIM'))
        if o.type == 'MESH' and o.name.split('_')[0] in ('SKIN', 'EYES', 'HAIR', 'HAIRCAP', 'CL', 'ACC', 'MB', 'REF'):
            o.hide_set(not mine)

def preview(name, path=None):
    ctx = bpy.app.driver_namespace['ctx_' + name]; J = ctx['J']
    ensure_lights(); show_only(name); ctx['rig'].data.pose_position = 'REST'
    a = multi_shot((0, 0, J['head-2'].z * 0.5), [(0.3, -1, 0.1), (-0.3, 1, 0.1)], J['head-2'].z * 1.65, '/tmp/mpfb_tex/_a.png', lens=50, res=500)
    b = multi_shot((0, J['head'].y - 0.02, J['head'].z + 0.02), [(0.35, -1, 0.1)], 0.9, '/tmp/mpfb_tex/_b.png', lens=85, res=500)
    arrs = []
    for f in (a, b):
        im = bpy.data.images.load(f); im.reload(); arrs.append(np.array(im.pixels[:], np.float32).reshape(im.size[1], im.size[0], 4)); bpy.data.images.remove(im)
    out = np.concatenate(arrs, axis=1)
    path = path or '/tmp/mpfb_tex/prev_%s.png' % name
    img = bpy.data.images.new('_pv', out.shape[1], out.shape[0]); img.pixels.foreach_set(out.ravel())
    img.filepath_raw = path; img.file_format = 'PNG'; img.save(); bpy.data.images.remove(img)
    return path

def person_objects(name):
    return [o for o in bpy.data.objects if o.type == 'MESH' and o.name.endswith('_' + name) and o.name.split('_')[0] in ('SKIN', 'EYES', 'HAIR', 'HAIRCAP', 'CL', 'ACC')]

def export_person(ctx, name, path=None):
    rig = ctx['rig']; rig.data.pose_position = 'POSE'
    if rig.animation_data:
        rig.animation_data.action = None
        for t_ in rig.animation_data.nla_tracks: t_.mute = False
    objs = person_objects(name)
    for o in objs:
        o.hide_set(False)
        if o.parent != rig: attach(o, rig)
    activate(rig)
    for o in objs: o.select_set(True)
    path = path or '%s/%s.glb' % (OUT_DIR, name)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=False,
        export_skins=True, export_morph=False, export_animations=True, export_animation_mode='NLA_TRACKS',
        export_image_format='JPEG', export_jpeg_quality=90)
    tri = 0
    for o in objs:
        o.data.calc_loop_triangles(); tri += len(o.data.loop_triangles)
    return dict(kb=os.path.getsize(path) // 1024, tri=tri, objs=len(objs))

def unmapped_report(bm):
    return sorted({vg.name for vg in bm.vertex_groups if not map_bone(vg.name) and not vg.name.startswith(('joint-', 'helper', 'body', 'Left', 'Right', 'Mid', 'Helper', 'Joint'))})
