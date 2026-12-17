# 7.D.5: realistik insan bədəni (loft en kəsikləri). Skelet/animasiya person.glb-dən (PERSON_Rig). Baş, aksesuarlar, çəkilər (island bölgüsü) və 'heavy' blend shape bu sessiyada Blender-də ayrıca skriptlərlə edildi; bax CLAUDE.md jurnalı.

import bpy, bmesh, math
from mathutils import Vector

def sexp(c, n):  # superellipse: işarəni saxlayan qüvvət
    return math.copysign(abs(c)**(2.0/n), c)

def loft(bm, secs, seg=28, n=2.0, axis='Z', cap0=True, cap1=True, mat=0):
    """secs: [(mərkəz Vector, rx, ry)] — axis Z: kəsik XY müstəvisində; axis Y: kəsik XZ müstəvisində (ayaq)."""
    rings = []
    for (c, rx, ry) in secs:
        ring = []
        for j in range(seg):
            a = 2*math.pi*j/seg
            u, v = sexp(math.cos(a), n)*rx, sexp(math.sin(a), n)*ry
            p = c + (Vector((u, v, 0)) if axis == 'Z' else Vector((u, 0, v)))
            ring.append(bm.verts.new(p))
        rings.append(ring)
    faces = []
    for i in range(len(rings)-1):
        for j in range(seg):
            j2 = (j+1) % seg
            f = bm.faces.new((rings[i][j], rings[i][j2], rings[i+1][j2], rings[i+1][j]))
            faces.append(f)
    if cap0: faces.append(bm.faces.new(list(reversed(rings[0]))))
    if cap1: faces.append(bm.faces.new(rings[-1]))
    for f in faces: f.material_index = mat; f.smooth = True
    return faces

def build_body(name='NEW_Body', col_name='PERSON_WORK'):
    col = bpy.data.collections[col_name]
    o = bpy.data.objects.get(name)
    if o: bpy.data.objects.remove(o, do_unlink=True)
    bm = bmesh.new()
    T = [  # z, rx, ry, y-sürüşmə (ön = -Y)
        (0.835,0.135,0.090,0.018),(0.88,0.165,0.112,0.022),(0.94,0.168,0.112,0.018),(1.00,0.155,0.102,0.008),
        (1.06,0.145,0.098,0.000),(1.13,0.150,0.102,-0.008),(1.20,0.160,0.110,-0.014),(1.27,0.170,0.116,-0.018),
        (1.34,0.178,0.112,-0.012),(1.40,0.184,0.098,-0.002),(1.44,0.160,0.082,0.006),(1.475,0.085,0.064,0.012),
        (1.51,0.058,0.056,0.014),(1.585,0.055,0.054,0.018)]
    loft(bm, [(Vector((0, yo, z)), rx, ry) for z,rx,ry,yo in T], seg=32, n=2.25)
    for s in (1,-1):
        A = [((s*0.170,0.004,1.425),0.052,0.050),((s*0.212,0.008,1.40),0.055,0.052),((s*0.232,0.012,1.33),0.048,0.050),
             ((s*0.235,0.014,1.24),0.043,0.046),((s*0.236,0.014,1.155),0.036,0.040),((s*0.236,0.010,1.07),0.040,0.040),
             ((s*0.236,0.004,0.98),0.034,0.032),((s*0.236,-0.002,0.875),0.026,0.022)]
        loft(bm, [(Vector(p), rx, ry) for p,rx,ry in A], seg=20)
        H = [((s*0.236,-0.004,0.885),0.024,0.020),((s*0.238,-0.006,0.85),0.036,0.018),((s*0.24,-0.008,0.79),0.043,0.016),
             ((s*0.241,-0.010,0.745),0.040,0.013),((s*0.241,-0.012,0.71),0.030,0.010)]
        loft(bm, [(Vector(p), rx, ry) for p,rx,ry in H], seg=16, n=2.6)
        TH = [((s*0.218,-0.022,0.83),0.012,0.011),((s*0.212,-0.034,0.80),0.011,0.010),((s*0.208,-0.044,0.772),0.008,0.008)]
        loft(bm, [(Vector(p), rx, ry) for p,rx,ry in TH], seg=10)
        L = [((s*0.092,0.012,0.93),0.096,0.096),((s*0.094,0.006,0.82),0.092,0.092),((s*0.094,0.002,0.70),0.080,0.083),
             ((s*0.093,-0.004,0.58),0.060,0.064),((s*0.093,-0.006,0.50),0.052,0.056),((s*0.093,0.004,0.43),0.054,0.062),
             ((s*0.093,0.014,0.34),0.056,0.064),((s*0.093,0.010,0.24),0.044,0.048),((s*0.093,0.008,0.13),0.034,0.038),
             ((s*0.093,0.008,0.075),0.036,0.040)]
        loft(bm, [(Vector(p), rx, ry) for p,rx,ry in L], seg=24)
        F = [((s*0.093,0.055,0.045),0.038,0.035),((s*0.093,0.035,0.05),0.046,0.048),((s*0.094,-0.03,0.045),0.050,0.042),
             ((s*0.096,-0.10,0.038),0.050,0.034),((s*0.097,-0.15,0.033),0.042,0.028),((s*0.097,-0.175,0.03),0.025,0.02)]
        loft(bm, [(Vector(p), rx, ry) for p,rx,ry in F], seg=20, n=2.4, axis='Y')
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); col.objects.link(ob)
    zmin = min(v.co.z for v in me.vertices)
    for v in me.vertices: v.co.z -= zmin
    sub = ob.modifiers.new('Sub','SUBSURF'); sub.levels = 1
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier='Sub')
    me.calc_loop_triangles()
    print(name, 'tri', len(me.loop_triangles))
    return ob
