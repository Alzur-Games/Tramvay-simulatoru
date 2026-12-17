# 7.D.5 (f): realistik ağac generatoru (Blender, bpy). Tekstur obrazları (tree_leaves_a/b/c, tree_bark_a) Blender-də əvvəlcədən yaradılmalıdır.
# İstifadə: exec, sonra build_tree(TREE_A|TREE_B|TREE_C), sonra GLB ixrac (use_selection, export_apply, export_yup).

import bpy, bmesh, random, math
from mathutils import Vector, Matrix

def srgb(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return tuple((x/12.92) if x<=0.04045 else ((x+0.055)/1.055)**2.4 for x in c)
def _reset(m):
    m.use_nodes = True; nt = m.node_tree
    for n in list(nt.nodes):
        if n.type not in ('BSDF_PRINCIPLED','OUTPUT_MATERIAL'): nt.nodes.remove(n)
    return nt, nt.nodes.get('Principled BSDF')
def barkmat(name, img):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    nt, b = _reset(m)
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images[img]
    nt.links.new(t.outputs['Color'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = 0.92
    m.use_backface_culling = True
    return m
def leafmat(name, img, tint=None):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    nt, b = _reset(m)
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images[img]
    col = t.outputs['Color']
    if tint:
        mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'
        mx.inputs['Factor'].default_value = 1.0; mx.inputs[7].default_value = (*tint, 1.0)
        nt.links.new(col, mx.inputs[6]); col = mx.outputs[2]
    r = nt.nodes.new('ShaderNodeMath'); r.operation = 'ROUND'
    nt.links.new(col, b.inputs['Base Color']); nt.links.new(t.outputs['Alpha'], r.inputs[0]); nt.links.new(r.outputs[0], b.inputs['Alpha'])
    b.inputs['Roughness'].default_value = 0.78
    m.use_backface_culling = False
    try: m.surface_render_method = 'DITHERED'
    except Exception: pass
    return m

def perp(d):
    a = Vector((0,0,1)) if abs(d.z) < 0.9 else Vector((1,0,0))
    return d.cross(a).normalized()

def build_tree(P):
    rnd = random.Random(P['seed']); name = P['name']
    for o in list(bpy.data.objects):
        if o.name.startswith(name): bpy.data.objects.remove(o, do_unlink=True)
    mats = [barkmat(P['bark_mat'], P['bark_img']), leafmat(P['leaf_mat'], P['leaf_img']), leafmat(P['leaf_mat']+'_in', P['leaf_img'], P['in_tint'])]
    bm = bmesh.new(); uvl = bm.loops.layers.uv.new('UVMap')
    tips = []
    def tube(pts, radii, sides):
        rings = []; n = None; s = 0.0; vs_ = []
        for i,p in enumerate(pts):
            t = (pts[min(i+1,len(pts)-1)] - pts[max(i-1,0)]).normalized()
            n = perp(t) if n is None else (n - t*n.dot(t)).normalized()
            b = t.cross(n)
            ring = [bm.verts.new(p + (n*math.cos(2*math.pi*j/sides) + b*math.sin(2*math.pi*j/sides))*radii[i]) for j in range(sides)]
            if i: s += (pts[i]-pts[i-1]).length
            rings.append((ring, s))
        for i in range(len(rings)-1):
            (r0,s0),(r1,s1) = rings[i], rings[i+1]
            for j in range(sides):
                j2 = (j+1)%sides
                f = bm.faces.new((r0[j], r0[j2], r1[j2], r1[j])); f.material_index = 0; f.smooth = True
                u0, u1 = j/sides, (j+1)/sides
                for l,(u,v) in zip(f.loops, ((u0,s0),(u1,s0),(u1,s1),(u0,s1))): l[uvl].uv = (u*P['bark_u'], v/1.6)
    def branch(p, d, L, r0, r1, lvl):
        nseg = P['segs'][lvl]; pts=[p]; dirs=[]
        for i in range(nseg):
            jit = P['bend'][lvl]
            d = (d + Vector((rnd.uniform(-jit,jit), rnd.uniform(-jit,jit), rnd.uniform(-jit,jit))) + Vector((0,0,P['grav'][lvl]))).normalized()
            p = p + d*(L/nseg); pts.append(p); dirs.append(d)
        tube(pts, [r0+(r1-r0)*i/nseg for i in range(nseg+1)], P['sides'][lvl])
        if lvl >= len(P['kids']):
            tips.append((pts[-1], dirs[-1])); return
        k = P['kids'][lvl]; base_az = rnd.uniform(0, 2*math.pi)
        for c in range(k):
            t = rnd.uniform(*P['kid_t'][lvl]) if c else 1.0
            idx = min(int(t*nseg), nseg-1); f = t*nseg - idx
            cp = pts[idx].lerp(pts[idx+1], f); pd = dirs[idx]
            az = base_az + c*2*math.pi/k + rnd.uniform(-0.4,0.4)
            q = Matrix.Rotation(az, 3, pd) @ perp(pd)
            th = math.radians(rnd.uniform(*P['kid_ang'][lvl]))
            cd = (pd*math.cos(th) + q*math.sin(th)).normalized()
            cd = (cd + Vector((0,0,P['up'][lvl]))).normalized()
            cr = r0+(r1-r0)*t
            branch(cp, cd, rnd.uniform(*P['kid_len'][lvl]), cr*P['kid_r'][lvl], cr*P['kid_r'][lvl]*0.45, lvl+1)
        if P['tip_mid'][lvl]: tips.append((pts[-1], dirs[-1]))
    branch(Vector((0,0,-0.1)), Vector((0,0,1)), P['trunk_h'], P['trunk_r'], P['trunk_r']*0.62, 0)
    # kök ətəyi
    tube([Vector((0,0,-0.1)), Vector((0,0,0.25)), Vector((0,0,0.6))], [P['trunk_r']*1.45, P['trunk_r']*1.12, P['trunk_r']], P['sides'][0])
    cc = sum((t for t,_ in tips), Vector())/len(tips)
    ext = Vector((max(abs(t.x-cc.x) for t,_ in tips), max(abs(t.y-cc.y) for t,_ in tips), max(abs(t.z-cc.z) for t,_ in tips))) + Vector((0.6,0.6,0.6))
    cards = []
    for (tp, td) in tips:
        for k in range(P['per_tip']):
            off = Vector((rnd.uniform(-1,1), rnd.uniform(-1,1), rnd.uniform(-1,1)))
            if off.length > 1: off.normalize()
            pos = tp + td*rnd.uniform(-0.35,0.35) + off*P['spray_r']
            g = pos - cc; g = Vector((g.x/ext.x, g.y/ext.y, g.z/ext.z))
            nrm = (g.normalized()*0.75 + off*0.5 + Vector((rnd.uniform(-.3,.3), rnd.uniform(-.3,.3), rnd.uniform(0,.4)))).normalized()
            yv = (pos - tp); yv = yv - nrm*yv.dot(nrm)
            yv = yv.normalized() if yv.length > 1e-3 else perp(nrm)
            xv = yv.cross(nrm)
            sz = rnd.uniform(*P['card_sz'])
            corners = [pos + xv*(x*sz/2) + yv*(y*sz/2 + sz*0.25) for x,y in ((-1,-1),(1,-1),(1,1),(-1,1))]
            vs = [bm.verts.new(c) for c in corners]
            f = bm.faces.new(vs); f.smooth = True
            inner = g.length < P['inner_r']
            f.material_index = 2 if inner else 1
            fl = rnd.random() < 0.5
            for l,uv in zip(f.loops, ((0,0),(1,0),(1,1),(0,1))): l[uvl].uv = ((1-uv[0]) if fl else uv[0], uv[1])
            cards.append(f)
    bm.faces.index_update(); card_idx = {f.index for f in cards}
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    zmin = min(v.co.z for v in me.vertices)
    for v in me.vertices: v.co.z -= zmin
    me.update(); c2 = cc - Vector((0,0,zmin))
    ln = []
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            if poly.index in card_idx:
                d = me.vertices[vi].co - c2; ln.append(Vector((d.x/ext.x, d.y/ext.y, d.z/ext.z)).normalized())
            else: ln.append(me.vertices[vi].normal.copy())
    me.normals_split_custom_set(ln)
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob); ob.location = P['loc']
    me.calc_loop_triangles()
    xs=[v.co.x for v in me.vertices]; ys=[v.co.y for v in me.vertices]; zs=[v.co.z for v in me.vertices]
    print(name, 'tri', len(me.loop_triangles), 'cards', len(cards), 'tips', len(tips), 'size', round(max(xs)-min(xs),2), round(max(ys)-min(ys),2), round(max(zs),2))
    return ob

# Çinar: düz gövdə, 3 m-də 4-5 qalxan qol, enli dairəvi çətir
TREE_A = dict(name='tree_real_a', seed=12, loc=(40,0,0), bark_mat='tree_bark', bark_img='tree_bark_a', bark_u=2.0,
    leaf_mat='tree_leaf_a', leaf_img='tree_leaves_a', in_tint=(0.58,0.64,0.52),
    trunk_h=3.2, trunk_r=0.28,
    segs=[5,4,3,2], sides=[12,9,6,4], bend=[0.05,0.12,0.2,0.3], grav=[0.0,0.03,-0.02,-0.05],
    kids=[5,3,3], kid_t=[(0.82,0.98),(0.4,0.9),(0.35,0.9)], kid_ang=[(28,48),(30,55),(35,65)],
    kid_len=[(2.2,2.8),(1.5,2.0),(0.8,1.2)], kid_r=[0.55,0.55,0.55], up=[0.15,0.08,0.0],
    tip_mid=[False,True,False],
    per_tip=16, spray_r=0.65, card_sz=(1.0,1.5), inner_r=0.55)

TREE_A.update(seed=21, per_tip=22, card_sz=(0.9,1.35), spray_r=0.75, kid_len=[(2.0,2.5),(1.4,1.9),(0.8,1.1)])

TREE_B = {'name': 'tree_real_b', 'seed': 31, 'loc': (48, 0, 0), 'bark_mat': 'tree_bark_b', 'bark_img': 'tree_bark_a', 'bark_u': 2.0, 'leaf_mat': 'tree_leaf_b', 'leaf_img': 'tree_leaves_b', 'in_tint': (0.55, 0.6, 0.52), 'trunk_h': 7.6, 'trunk_r': 0.17, 'segs': [7, 3, 2, 2], 'sides': [8, 5, 4, 4], 'bend': [0.03, 0.12, 0.2, 0.3], 'grav': [0.0, 0.12, 0.05, 0.0], 'kids': [26, 2], 'kid_t': [(0.06, 0.97), (0.3, 0.9)], 'kid_ang': [(10, 24), (12, 30)], 'kid_len': [(0.6, 1.25), (0.35, 0.6)], 'kid_r': [0.35, 0.5], 'up': [0.55, 0.4], 'tip_mid': [True, True], 'per_tip': 7, 'spray_r': 0.38, 'card_sz': (0.75, 1.15), 'inner_r': 0.5}
TREE_C = {'name': 'tree_real_c', 'seed': 44, 'loc': (56, 0, 0), 'bark_mat': 'tree_bark', 'bark_img': 'tree_bark_a', 'bark_u': 2.0, 'leaf_mat': 'tree_leaf_c', 'leaf_img': 'tree_leaves_c', 'in_tint': (0.6, 0.66, 0.54), 'trunk_h': 1.9, 'trunk_r': 0.17, 'segs': [5, 4, 3, 2], 'sides': [12, 9, 6, 4], 'bend': [0.05, 0.12, 0.2, 0.3], 'grav': [0.0, 0.03, -0.02, -0.05], 'kids': [4, 3, 3], 'kid_t': [(0.85, 0.98), (0.4, 0.9), (0.35, 0.9)], 'kid_ang': [(30, 50), (30, 55), (35, 65)], 'kid_len': [(1.2, 1.6), (0.9, 1.2), (0.5, 0.8)], 'kid_r': [0.55, 0.55, 0.55], 'up': [0.2, 0.1, 0.0], 'tip_mid': [False, True, False], 'per_tip': 14, 'spray_r': 0.55, 'card_sz': (0.7, 1.05), 'inner_r': 0.55}
