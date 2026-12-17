# 7.D.5: paftadan insan modeli: siluet (ön+yan) -> loft kəsikləri, 3 görünüş + 2 baş insetindən proyeksiya teksturu (Cycles EMIT bake), PERSON_Rig-ə bağlama, GLB.
# Tələb: Blender mətn bloku 'person_gen.py' (blender_scripts/person_gen.py, loft funksiyası). İstifadə: exec, sonra process('V0').

import bpy, bmesh, math, numpy as np
from mathutils import Vector, Matrix

def load_rgb(path):
    im = bpy.data.images.load(path, check_existing=False)
    w, h = im.size
    a = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, im.channels)[::-1, :, :3]  # yuxarıdan aşağı
    bpy.data.images.remove(im)
    return a

def fg_mask(a):
    # fon: açıq boz; kənarlardan medianla təxmin
    h, w, _ = a.shape
    border = np.concatenate([a[:8].reshape(-1,3), a[:, -8:].reshape(-1,3)])
    bg = np.median(border, axis=0)
    d = np.sqrt(((a - bg)**2).sum(-1))
    sat = a.max(-1) - a.min(-1)
    m = (d > 0.06) | (sat > 0.06)
    return m, bg

def find_views(m):
    h, w = m.shape
    r0, r1 = int(h*0.03), int(h*0.70)
    xmax = int(w*0.79)
    col = m[r0:r1, :xmax].sum(0)
    occ = col > 6
    groups = []; x = 0
    while x < xmax:
        if occ[x]:
            s = x
            while x < xmax and occ[x]: x += 1
            if x - s > 40: groups.append([s, x])
        else: x += 1
    # yaxın qrupları birləşdir (qol ilə gövdə arasında boşluq)
    merged = []
    for g in groups:
        if merged and g[0] - merged[-1][1] < 25: merged[-1][1] = g[1]
        else: merged.append(list(g))
    views = []
    for s, e in merged:
        sub = m[:, s:e]
        rows = sub.sum(1) > 0
        top = int(np.argmax(rows))
        # yer: yuxarıdan başlayan ilk bitişik blokun sonu (yazılar aşağıda boşluqla ayrılır)
        y = top
        gap = 0; last = top
        while y < h:
            if rows[y]: last = y; gap = 0
            else:
                gap += 1
                if gap > 6: break
            y += 1
        # yer xətti (görünüşün enini tutan nazik üfüqi xətt) siluetə daxil deyil
        while last > top and sub[last].mean() > 0.6: last -= 1
        views.append({'x0': s, 'x1': e, 'top': top, 'ground': last})
    return views


def runs(rowmask, x0):
    r = []; x = 0; n = len(rowmask)
    while x < n:
        if rowmask[x]:
            s = x
            while x < n and rowmask[x]: x += 1
            if x - s >= 2: r.append((s + x0, x + x0))
        else: x += 1
    return r

def analyze(m, views, H_M=1.78):
    F, S = views[0], views[1]
    top, gnd = F['top'], F['ground']; Hpx = gnd - top; s = Hpx / H_M
    fm = m[:, F['x0']:F['x1']]; sm = m[:, S['x0']:S['x1']]
    # mərkəzlər: ön — başın ortası; yan — gövdənin (sinə-bel) ortası
    hr = range(top + int(Hpx*0.02), top + int(Hpx*0.08))
    cxF = np.mean([np.mean(np.nonzero(fm[y])[0]) for y in hr]) + F['x0']
    tr = range(top + int(Hpx*0.30), top + int(Hpx*0.50))
    cyS = np.mean([(lambda r: (r[0]+r[-1])/2)(np.nonzero(sm[y])[0]) for y in tr]) + S['x0']
    # aralıq (crotch): yerdən yuxarı, mərkəz sütunu ilk dəfə dolu olan sətir
    c = int(round(cxF)); crotch = gnd
    for y in range(gnd - int(0.15*s), top, -1):
        if m[y, c-1:c+2].all(): crotch = y; break
    return dict(s=s, top=top, gnd=gnd, cxF=cxF, cyS=cyS, crotch=crotch, F=F, S=S)

def sections(m, A, step=5):
    s, gnd, cxF, cyS = A['s'], A['gnd'], A['cxF'], A['cyS']; F, S = A['F'], A['S']
    Z = lambda y: (gnd - y) / s
    parts = {'torso': [], 'armL': [], 'armR': [], 'legL': [], 'legR': []}
    leg_lim = 0.15 * s
    for y in range(A['top'] + 1, gnd + 1, step):
        fr = runs(m[y, F['x0']:F['x1']], F['x0'])
        sr = runs(m[y, S['x0']:S['x1']], S['x0'])
        if not fr: continue
        # yan: əsas run (gövdə mərkəzinə ən yaxın / ən enli)
        smain = None
        if sr:
            inside = [r for r in sr if r[0] <= cyS <= r[1]]
            smain = inside[0] if inside else max(sr, key=lambda r: r[1]-r[0])
        if smain:
            yf = -(smain[1] - cyS) / s; yb = -(smain[0] - cyS) / s   # ön = -Y (yan şəkildə burun sağda)
            yc, ry = (yf + yb) / 2, (yb - yf) / 2
        else:
            yc, ry = 0.0, None
        z = Z(y)
        if y < A['crotch']:
            tor = [r for r in fr if r[0] <= cxF <= r[1]]
            for r in fr:
                cx = (r[0] + r[1]) / 2; w = (r[1] - r[0])
                X = (cx - cxF) / s; rx = w / 2 / s
                if tor and r == tor[0]:
                    parts['torso'].append((z, X, yc, rx, ry if ry else rx*0.7))
                else:
                    side = 'armL' if X < 0 else 'armR'   # ön görünüşdə ekranın solu = adamın sağı
                    parts[side].append((z, X, yc, rx, rx*0.95))
        else:
            for r in fr:
                cx = (r[0] + r[1]) / 2; w = (r[1] - r[0]); X = (cx - cxF) / s; rx = w / 2 / s
                if abs(cx - cxF) < leg_lim * 1.0 or w > 0.22*s or Z(y) < 0.55:
                    if w > 0.22*s:   # ayaqlar bitişik: ortadan böl
                        for sgn in (-1, 1):
                            parts['legL' if sgn < 0 else 'legR'].append((z, (X + sgn*rx/2), yc, rx/2, ry if ry else rx*0.5))
                    else:
                        parts['legL' if X < 0 else 'legR'].append((z, X, yc, rx, ry if ry else rx))
                else:
                    parts['armL' if X < 0 else 'armR'].append((z, X, yc, rx, rx*0.95))
    for k in parts: parts[k].sort(key=lambda t: t[0])
    return parts


def clean_parts(P, H_M=1.78):
    k = H_M / 1.78
    # qollar: yalnız 0.62..1.5 m (ayaqqabı, saç kənarı çıxır); hər tərəfdə ən böyük z-ardıcıllığı
    for side in ('armL','armR'):
        P[side] = [t for t in P[side] if 0.62*k < t[0] < 1.50*k and abs(t[1]) > 0.12*k]
    # gövdə: qolların ayrı göründüyü sətirlərdən sinə eni
    tor = P['torso']
    ref = [t[3] for t in tor if 1.0*k < t[0] < 1.28*k]
    ref = float(np.median(ref)) if ref else 0.18
    sh_top = None
    out = []
    addL, addR = [], []
    for t in tor:
        z, X, yc, rx, ry = t
        if 1.0*k < z < 1.52*k and rx > ref*1.12:
            sh_top = z
            core = ref*1.04
            for sg, dst in ((-1, addL), (1, addR)):
                edge = X + sg*rx
                wa = abs(edge - (X + sg*core))
                if wa > 0.025*k:
                    arx = max(wa/2 + 0.02*k, 0.045*k)
                    dst.append((z, edge - sg*arx, yc, arx, max(arx*0.95, 0.05*k)))
            out.append((z, X, yc, core, ry))
        else:
            out.append(t)
    P['torso'] = out
    # boyun (ən dar yer 1.40..1.66) və baş: qulaqlar kəsiyi enləşdirməsin
    neck = [t_ for t_ in P['torso'] if 1.40*k < t_[0] < 1.66*k]
    zN = min(neck, key=lambda t_: t_[3])[0] if neck else 1.55*k
    cran = [t_[3] for t_ in P['torso'] if t_[0] > zN + 0.10*k]
    if cran:
        crx = max(cran)
        P['torso'] = [(z, X, yc, min(rx, crx*1.02) if z > zN else rx, ry) for (z, X, yc, rx, ry) in P['torso']]
    P['zN'] = zN
    # qol hissələri: çiyin bölgəsindən gələn kəsiklər əlavə olunur (yalnız mövcud qolun üstündən)
    for side, add in (('armL', addL), ('armR', addR)):
        if P[side]:
            ztop = max(t[0] for t in P[side])
            P[side] = sorted(P[side] + [a for a in add if a[0] > ztop], key=lambda t: t[0])
    # qolun yuxarı ucu: son 6 sm daralır və gövdəyə doğru içəri əyilir (çiyin başlığı)
    for side in ('armL','armR'):
        L = P[side]
        if len(L) < 4: continue
        ztop = L[-1][0]
        out = []
        for (z, X, yc, rx, ry) in L:
            d = ztop - z
            if d < 0.06*k:
                f = 1.0 - d/(0.06*k)              # 0 -> 1 yuxarıya doğru
                sg = 1 if X > 0 else -1
                rx2 = rx*(1 - 0.45*f*f); ry2 = ry*(1 - 0.35*f*f)
                X = X - sg*rx*0.6*f
                rx, ry = rx2, ry2
            out.append((z, X, yc, rx, ry))
        P[side] = out
    # əl hissəsi (qolun aşağı 16 sm): bir az enli və qalın
    for side in ('armL','armR'):
        L = P[side]
        if not L: continue
        zb = L[0][0]
        P[side] = [(z, X, yc, rx*(1.15 if z-zb < 0.16*k else 1.0), ry*(1.45 if z-zb < 0.16*k else 1.0)) for (z,X,yc,rx,ry) in L]
    # ayaqları aralığa doğru (gövdənin içinə) 6 sm uzat
    for side in ('legL','legR'):
        L = P[side]
        if not L: continue
        z, X, yc, rx, ry = L[-1]
        for i in range(1, 5):
            L.append((z + 0.015*k*i, X, yc, rx, ry))
    return P, ref, sh_top


def build_mesh(P, name, col_name='PERSON_WORK'):
    pg = {}; exec(compile(bpy.data.texts['person_gen.py'].as_string(),'person_gen.py','exec'), pg)
    loft = pg['loft']
    col = bpy.data.collections[col_name]
    o = bpy.data.objects.get(name)
    if o: bpy.data.objects.remove(o, do_unlink=True)
    bm = bmesh.new(); part_of = {}
    P = {k_: v_ for k_, v_ in P.items() if k_ != 'zN'}
    for pi, (k, n, seg) in enumerate((('torso',2.1,40),('armL',2.0,18),('armR',2.0,18),('legL',2.1,22),('legR',2.1,22))):
        L = P[k]
        if len(L) < 2: continue
        # hamarlama: qonşu kəsiklərin ortalaması (siluet pilləsi itsin)
        Ls = []
        for i in range(len(L)):
            j0, j1 = max(0,i-3), min(len(L), i+4)
            Ls.append(tuple(sum(L[j][c] for j in range(j0,j1))/(j1-j0) for c in range(5)))
        before = len(bm.faces); vb = len(bm.verts)
        loft(bm, [(Vector((X, yc, z)), max(rx,0.004), max(ry,0.004)) for z,X,yc,rx,ry in Ls], seg=seg, n=n)
        bm.faces.ensure_lookup_table()
        for f in bm.faces[before:]: f.material_index = 0
        part_of[k] = (vb, len(bm.verts))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); col.objects.link(ob)
    ob['parts'] = str(part_of)
    me.calc_loop_triangles()
    return ob, len(me.loop_triangles)


def view_center(m, V, frac=(0.02, 0.08)):
    top, gnd = V['top'], V['ground']; H = gnd - top
    sub = m[:, V['x0']:V['x1']]
    xs = [np.mean(np.nonzero(sub[y])[0]) for y in range(top+int(H*frac[0]), top+int(H*frac[1])) if sub[y].any()]
    return float(np.mean(xs)) + V['x0']

def bake_projection(ob, sheet_path, A, cxB, size=2048, name=None, head=None):
    name = name or ob.name
    img_sheet = bpy.data.images.load(sheet_path, check_existing=True)
    W, Hh = img_sheet.size
    s, gnd, cxF, cyS = A['s'], A['gnd'], A['cxF'], A['cyS']
    # UV
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.view_layer.objects: o.select_set(False)
    ob.select_set(True); ob.hide_set(False)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.004)
    bpy.ops.object.mode_set(mode='OBJECT')
    if head:
        me_ = ob.data; uvd = me_.uv_layers.active.data
        hl = [li for p_ in me_.polygons if min(me_.vertices[vi].co.z for vi in p_.vertices) > head['zN'] - 0.03 for li in p_.loop_indices]
        if hl:
            cu = sum(uvd[li].uv.x for li in hl)/len(hl); cv = sum(uvd[li].uv.y for li in hl)/len(hl)
            for li in hl:
                uvd[li].uv.x = cu + (uvd[li].uv.x - cu)*3.0; uvd[li].uv.y = cv + (uvd[li].uv.y - cv)*3.0
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT')
        bpy.ops.uv.pack_islands(margin=0.004, rotate=True)
        bpy.ops.object.mode_set(mode='OBJECT')
    # proyeksiya materialı
    mat = bpy.data.materials.get('PROJ_'+name) or bpy.data.materials.new('PROJ_'+name)
    mat.use_nodes = True; nt = mat.node_tree; nt.nodes.clear()
    N = nt.nodes; Lk = nt.links.new
    out = N.new('ShaderNodeOutputMaterial'); em = N.new('ShaderNodeEmission')
    geo = N.new('ShaderNodeNewGeometry'); sep = N.new('ShaderNodeSeparateXYZ'); Lk(geo.outputs['Position'], sep.inputs[0])
    nsep = N.new('ShaderNodeSeparateXYZ'); Lk(geo.outputs['Normal'], nsep.inputs[0])
    def lin(inp, a, b):   # a*inp + b
        m1 = N.new('ShaderNodeMath'); m1.operation = 'MULTIPLY_ADD'; Lk(inp, m1.inputs[0]); m1.inputs[1].default_value = a; m1.inputs[2].default_value = b; return m1.outputs[0]
    v = lin(sep.outputs['Z'], s/Hh, (Hh - gnd)/Hh)
    def tex(u, vv=None):
        c = N.new('ShaderNodeCombineXYZ'); Lk(u, c.inputs[0]); Lk(vv if vv is not None else v, c.inputs[1])
        t = N.new('ShaderNodeTexImage'); t.image = img_sheet; t.extension = 'EXTEND'; t.interpolation = 'Linear'
        Lk(c.outputs[0], t.inputs['Vector']); return t.outputs['Color']
    cF = tex(lin(sep.outputs['X'], s/W, cxF/W))
    cB = tex(lin(sep.outputs['X'], -s/W, cxB/W))
    cS = tex(lin(sep.outputs['Y'], -s/W, cyS/W))
    if head:
        # baş yaxın planları: px_i = ci + (px_main - cm)*k ; y_i = ti + (y_main - tm)*k
        def hv(kk, ti, tm):
            return lin(sep.outputs['Z'], s*kk/Hh, (Hh - ti - (gnd - tm)*kk)/Hh)
        kF, ciF, tiF, cmF, tmF = head['F']; kS, ciS, tiS, cmS, tmS = head['S']
        def texA(u, vv):
            c = N.new('ShaderNodeCombineXYZ'); Lk(u, c.inputs[0]); Lk(vv, c.inputs[1])
            t_ = N.new('ShaderNodeTexImage'); t_.image = head['img']; t_.extension = 'CLIP'; t_.interpolation = 'Linear'
            Lk(c.outputs[0], t_.inputs['Vector']); return t_.outputs['Color'], t_.outputs['Alpha']
        hF, aF = texA(lin(sep.outputs['X'], s*kF/W, (ciF + (cxF - cmF)*kF)/W), hv(kF, tiF, tmF))
        hS, aS = texA(lin(sep.outputs['Y'], -s*kS/W, (ciS + (cyS - cmS)*kS)/W), hv(kS, tiS, tmS))
        mr = N.new('ShaderNodeMapRange'); mr.interpolation_type = 'SMOOTHSTEP'
        Lk(sep.outputs['Z'], mr.inputs['Value']); mr.inputs['From Min'].default_value = head['zN']; mr.inputs['From Max'].default_value = head['zN'] + 0.03
        def mixc(c1, c2, f):
            mm = N.new('ShaderNodeMix'); mm.data_type = 'RGBA'; Lk(f, mm.inputs['Factor']); Lk(c1, mm.inputs[6]); Lk(c2, mm.inputs[7]); return mm.outputs[2]
        def mulf(f1, f2):
            mm = N.new('ShaderNodeMath'); mm.operation = 'MULTIPLY'; Lk(f1, mm.inputs[0]); Lk(f2, mm.inputs[1]); return mm.outputs[0]
        cF = mixc(cF, hF, mulf(mr.outputs['Result'], aF)); cS = mixc(cS, hS, mulf(mr.outputs['Result'], aS))
    def w(inp, sign):
        m1 = N.new('ShaderNodeMath'); m1.operation = 'MULTIPLY'; Lk(inp, m1.inputs[0]); m1.inputs[1].default_value = sign
        m2 = N.new('ShaderNodeMath'); m2.operation = 'MAXIMUM'; Lk(m1.outputs[0], m2.inputs[0]); m2.inputs[1].default_value = 0.0
        m3 = N.new('ShaderNodeMath'); m3.operation = 'POWER'; Lk(m2.outputs[0], m3.inputs[0]); m3.inputs[1].default_value = 3.0
        return m3.outputs[0]
    ax = N.new('ShaderNodeMath'); ax.operation = 'ABSOLUTE'; Lk(nsep.outputs['X'], ax.inputs[0])
    wF, wB, wS0 = w(nsep.outputs['Y'], -1.0), w(nsep.outputs['Y'], 1.0), w(ax.outputs[0], 1.0)
    at = N.new('ShaderNodeAttribute'); at.attribute_name = 'sidew'
    msw = N.new('ShaderNodeMath'); msw.operation = 'MULTIPLY'; Lk(wS0, msw.inputs[0]); Lk(at.outputs['Fac'], msw.inputs[1]); wS = msw.outputs[0]
    # rəngləri çəkilərlə qarışdır: (cF*wF + cB*wB + cS*wS) / (wF+wB+wS)
    def mulc(c, wv):
        mm = N.new('ShaderNodeMix'); mm.data_type = 'RGBA'; mm.blend_type = 'MULTIPLY'; mm.inputs['Factor'].default_value = 1.0
        Lk(c, mm.inputs[6]); cw = N.new('ShaderNodeCombineColor'); Lk(wv, cw.inputs[0]); Lk(wv, cw.inputs[1]); Lk(wv, cw.inputs[2]); Lk(cw.outputs[0], mm.inputs[7]); return mm.outputs[2]
    def addc(a, b):
        mm = N.new('ShaderNodeMix'); mm.data_type = 'RGBA'; mm.blend_type = 'ADD'; mm.inputs['Factor'].default_value = 1.0
        Lk(a, mm.inputs[6]); Lk(b, mm.inputs[7]); return mm.outputs[2]
    tot = N.new('ShaderNodeMath'); tot.operation = 'ADD'; Lk(wF, tot.inputs[0]); Lk(wB, tot.inputs[1])
    tot2 = N.new('ShaderNodeMath'); tot2.operation = 'ADD'; Lk(tot.outputs[0], tot2.inputs[0]); Lk(wS, tot2.inputs[1])
    tot3 = N.new('ShaderNodeMath'); tot3.operation = 'MAXIMUM'; Lk(tot2.outputs[0], tot3.inputs[0]); tot3.inputs[1].default_value = 1e-4
    inv = N.new('ShaderNodeMath'); inv.operation = 'DIVIDE'; inv.inputs[0].default_value = 1.0; Lk(tot3.outputs[0], inv.inputs[1])
    col = mulc(addc(addc(mulc(cF, wF), mulc(cB, wB)), mulc(cS, wS)), inv.outputs[0])
    Lk(col, em.inputs['Color']); Lk(em.outputs[0], out.inputs['Surface'])
    # bişirmə hədəfi
    tgt = bpy.data.images.get('TEX_'+name)
    if tgt: bpy.data.images.remove(tgt)
    tgt = bpy.data.images.new('TEX_'+name, size, size, alpha=False)
    tn = N.new('ShaderNodeTexImage'); tn.image = tgt; N.active = tn; tn.select = True
    ob.data.materials.clear(); ob.data.materials.append(mat)
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 1; sc.cycles.device = 'CPU'
    sc.render.bake.margin = 6
    bpy.ops.object.bake(type='EMIT')
    return tgt


def set_side_weights(ob, head_w=0.12):
    me = ob.data; parts = eval(ob['parts'])
    attr = me.attributes.get('sidew') or me.attributes.new('sidew', 'FLOAT', 'POINT')
    vals = [1.0]*len(me.vertices)
    for k, (a, b) in parts.items():
        if k in ('torso', 'legL', 'legR'):
            for i in range(a, b):
                z = me.vertices[i].co.z
                if 0.62 < z < 1.0: vals[i] = 0.08 if k != 'torso' or z < 0.97 else 0.3
                if k == 'torso' and z > 1.52: vals[i] = head_w   # baş: yan profil üzü yanaqlara köçməsin
    attr.data.foreach_set('value', vals)

RIG_SRC = '/home/dragon/Tranvay simulatoru/trolley-simulator/assets/models/person.glb'
def get_rig():
    rig = bpy.data.objects.get('PERSON_Rig')
    if rig: return rig
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=RIG_SRC)
    col = bpy.data.collections['PERSON_WORK']
    for o in [o for o in bpy.data.objects if o not in before]:
        if o.type == 'ARMATURE':
            for c in list(o.users_collection): c.objects.unlink(o)
            col.objects.link(o)
        else:
            bpy.data.objects.remove(o, do_unlink=True)
    return bpy.data.objects['PERSON_Rig']

def bind(ob, rig):
    from mathutils import Vector
    B = {b.name:(b.head_local.copy(), b.tail_local.copy()) for b in rig.data.bones}
    def dseg(p, a, b):
        t_ = max(0.0, min(1.0, (p-a).dot(b-a)/max(1e-9,(b-a).length_squared))); return (p-(a+(b-a)*t_)).length
    me = ob.data; parts = eval(ob['parts'])
    ob.vertex_groups.clear(); vg = {b: ob.vertex_groups.new(name=b) for b in B}
    for k, (a, b) in parts.items():
        for i in range(a, b):
            p = me.vertices[i].co
            side = 'L' if p.x >= 0 else 'R'
            if k.startswith('arm'):
                side = 'L' if k == 'armR' else 'R'   # ekranın sağı = adamın solu (+X)
                cs = ['upper_arm_'+side, 'forearm_'+side]
                if p.z > 1.36: cs.append('spine')
            elif k.startswith('leg'): cs = ['thigh_'+side, 'shin_'+side, 'hips']
            else:
                cs = ['head','spine'] if p.z > 1.52 else (['hips','spine'] if p.z < 1.02 else ['spine','hips'])
            w = {}
            for c in cs:
                d = dseg(p, *B[c])
                if c == 'hips': d = abs(p.z - 0.93)*1.2 + 0.02
                if c == 'spine' and k.startswith('arm'): d = d + 0.04
                if c == 'head': d = max(0.0, 1.55 - p.z)*2 + 0.01
                if c == 'spine' and p.z > 1.45: d = max(0.0, p.z - 1.50)*2 + 0.01
                w[c] = 1.0/(d**4 + 1e-7)
            top = sorted(w.items(), key=lambda kv: -kv[1])[:2]; sm = sum(v for _,v in top)
            for c, v in top:
                if v/sm > 0.01: vg[c].add([i], v/sm, 'REPLACE')
    for mm in list(ob.modifiers): ob.modifiers.remove(mm)
    am = ob.modifiers.new('Armature','ARMATURE'); am.object = rig
    ob.parent = rig


OUT_DIR = '/home/dragon/Tranvay simulatoru/trolley-simulator/assets/models/people'
PAFTA = '/home/dragon/Tranvay simulatoru/pafta_insan'
def process(name, export=True):
    import os
    os.makedirs(OUT_DIR, exist_ok=True)
    p = f'{PAFTA}/{name}.png'
    a = load_rgb(p); m, _ = fg_mask(a)
    V = find_views(m)
    if len(V) < 3: raise RuntimeError(f'{name}: görünüş tapılmadı ({len(V)})')
    A = analyze(m, V); P = sections(m, A); P, ref, sh = clean_parts(P)
    cxB = view_center(m, V[2])
    zN = P.get('zN', 1.55)
    ob, tri = build_mesh(P, 'BODY_'+name)
    head = None
    try:
        ins = find_insets(a, m)
        if len(ins) == 2:
            hf, hs = head_ref(m, V[0]), head_ref(m, V[1])
            kF, kS = ins[0]['width']/hf['width'], ins[1]['width']/hs['width']
            if 1.6 < kF < 4.2:
                if not (1.6 < kS < 4.2 and abs(kF - kS)/max(kF, kS) < 0.18): kS = kF   # kepka/keçəl: eyni yaxınlaşdırma
                head = dict(img=inset_alpha_image(a, 'INSA_'+name), zN=zN, F=(kF, ins[0]['center'], ins[0]['top'], hf['center'], hf['top']),
                            S=(kS, ins[1]['back'], ins[1]['top'], hs['back'], hs['top']))
    except Exception as e:
        head = None
    set_side_weights(ob, 0.5 if head else 0.12)
    tex = bake_projection(ob, p, A, cxB, 2048, name, head)
    tex.pack()
    mat = bpy.data.materials.get('P_'+name) or bpy.data.materials.new('P_'+name); mat.use_nodes = True
    nt = mat.node_tree; b = nt.nodes.get('Principled BSDF')
    for n_ in [n_ for n_ in nt.nodes if n_.type == 'TEX_IMAGE']: nt.nodes.remove(n_)
    ti = nt.nodes.new('ShaderNodeTexImage'); ti.image = tex
    nt.links.new(ti.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = 0.82
    ob.data.materials.clear(); ob.data.materials.append(mat)
    for pl in ob.data.polygons: pl.use_smooth = True
    rig = get_rig(); bind(ob, rig)
    info = dict(tri=tri, views=len(V), ref=round(ref,3), H=A['gnd']-A['top'], head=bool(head))
    if export:
        rig.animation_data.action = None
        for t_ in rig.animation_data.nla_tracks: t_.mute = False
        for o in bpy.context.view_layer.objects: o.select_set(False)
        ob.select_set(True); rig.hide_set(False); rig.select_set(True); bpy.context.view_layer.objects.active = rig
        path = f'{OUT_DIR}/{name}.glb'
        bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=False,
            export_skins=True, export_morph=False, export_animations=True, export_animation_mode='NLA_TRACKS',
            export_image_format='JPEG', export_jpeg_quality=88)
        info['kb'] = os.path.getsize(path)//1024
    return ob, info


def find_insets(a, m):
    h, w, _ = a.shape; x0 = int(w*0.79)
    reg = m[:, x0:]; rows = reg.sum(1) > 20
    blocks = []; y = 0
    while y < h:
        if rows[y]:
            s0 = y
            while y < h and rows[y]: y += 1
            if y - s0 > 60: blocks.append((s0, y))
        else: y += 1
    # bitişik iki inset bir blok kimi tapılıbsa: ortadakı ən boş sətirdən böl
    fixed = []
    for (s0, e0) in blocks:
        xs = np.nonzero(reg[s0:e0].sum(0) > 20)[0]
        bw = xs.max() - xs.min() if len(xs) else 1
        if e0 - s0 > bw * 1.6:
            lo, hi = s0 + int((e0-s0)*0.35), s0 + int((e0-s0)*0.65)
            cut = lo + int(np.argmin(reg[lo:hi].sum(1)))
            fixed += [(s0, cut - 2), (cut + 2, e0)]
        else:
            fixed.append((s0, e0))
    blocks = fixed
    out = []
    for (s0, e0) in blocks[:2]:
        xs = np.nonzero(reg[s0:e0].sum(0) > 20)[0]
        bx0, bx1 = xs.min() + x0 + 5, xs.max() + x0 - 5; by0, by1 = s0 + 5, e0 - 5
        sub = a[by0:by1, bx0:bx1]
        ibg = np.median(np.concatenate([sub[:6, :6].reshape(-1,3), sub[:6, -6:].reshape(-1,3)]), axis=0)
        mm = np.sqrt(((sub - ibg)**2).sum(-1)) > 0.08
        rows_ = np.nonzero(mm.sum(1) > 3)[0]
        if len(rows_) == 0: continue
        top = rows_[0]; H = by1 - by0
        best = None
        for yy in range(top, min(top + int(H*0.32), mm.shape[0])):
            xs_ = np.nonzero(mm[yy])[0]
            if len(xs_) == 0: continue
            wv = xs_[-1] - xs_[0]
            if best is None or wv > best[0]: best = (wv, (xs_[0] + xs_[-1]) / 2)
        backs = [np.nonzero(mm[yy])[0][0] for yy in range(top, min(top + int(H*0.32), mm.shape[0])) if mm[yy].any()]
        out.append(dict(top=top + by0, width=best[0], center=best[1] + bx0, back=min(backs) + bx0))
    return out

def head_ref(m, V, frac=0.075):
    top = V['top']; Hpx = V['ground'] - top; sub = m[:, V['x0']:V['x1']]
    best = None
    for yy in range(top, top + int(Hpx*frac)):
        xs_ = np.nonzero(sub[yy])[0]
        if len(xs_) == 0: continue
        wv = xs_[-1] - xs_[0]
        if best is None or wv > best[0]: best = (wv, (xs_[0] + xs_[-1]) / 2 + V['x0'])
    backs = [np.nonzero(sub[yy])[0][0] for yy in range(top, top + int(Hpx*frac)) if sub[yy].any()]
    return dict(top=top, width=best[0], center=best[1], back=min(backs) + V['x0'])


def inset_alpha_image(a, name):
    h, w, _ = a.shape; x0 = int(w*0.79)
    alpha = np.zeros((h, w), np.float32)
    reg = a[:, x0:]
    # hər inset qutusunun içində öz fonundan fərqlənən piksellər; kənarlar 2 px aşınır
    m_, _ = fg_mask(a)
    rows = m_[:, x0:].sum(1) > 20
    ys = np.nonzero(rows)[0]
    for (s0, e0) in _inset_boxes(m_, x0, h):
        xs = np.nonzero(m_[s0:e0, x0:].sum(0) > 20)[0]
        bx0, bx1 = xs.min() + x0 + 5, xs.max() + x0 - 5; by0, by1 = s0 + 5, e0 - 5
        sub = a[by0:by1, bx0:bx1]
        ibg = np.median(np.concatenate([sub[:6, :6].reshape(-1,3), sub[:6, -6:].reshape(-1,3)]), axis=0)
        mm = (np.sqrt(((sub - ibg)**2).sum(-1)) > 0.08).astype(np.float32)
        for _ in range(2):   # aşındırma
            mm = np.minimum.reduce([mm, np.roll(mm,1,0), np.roll(mm,-1,0), np.roll(mm,1,1), np.roll(mm,-1,1)])
        alpha[by0:by1, bx0:bx1] = mm
    rgba = np.concatenate([a, alpha[..., None]], -1)
    im = bpy.data.images.get(name)
    if im: bpy.data.images.remove(im)
    im = bpy.data.images.new(name, w, h, alpha=True)
    im.pixels[:] = rgba[::-1].ravel()
    return im

def _inset_boxes(m_, x0, h):
    reg = m_[:, x0:]; rows = reg.sum(1) > 20
    blocks = []; y = 0
    while y < h:
        if rows[y]:
            s0 = y
            while y < h and rows[y]: y += 1
            if y - s0 > 60: blocks.append((s0, y))
        else: y += 1
    fixed = []
    for (s0, e0) in blocks:
        xs = np.nonzero(reg[s0:e0].sum(0) > 20)[0]
        bw = xs.max() - xs.min() if len(xs) else 1
        if e0 - s0 > bw * 1.6:
            lo, hi = s0 + int((e0-s0)*0.35), s0 + int((e0-s0)*0.65)
            cut = lo + int(np.argmin(reg[lo:hi].sum(1)))
            fixed += [(s0, cut - 2), (cut + 2, e0)]
        else: fixed.append((s0, e0))
    return fixed[:2]
