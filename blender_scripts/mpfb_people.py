# 15 adam: pafta_insan/*.png əsasında parametrlər (MPFB makro + üz hədəfləri + saç + geyim).
def age_v(y):
    return 0.1875 + (y - 11) / 14 * 0.3125 if y < 25 else 0.5 + (y - 25) / 65 * 0.5

FACE_BASE = {
    'nose/nose-hump-incr': 0.30, 'nose/nose-scale-vert-incr': 0.25, 'nose/nose-point-width-incr': 0.15,
    'nose/nose-volume-incr': 0.15, 'eyebrows/eyebrows-trans-down': 0.35,
    'eyes/l-eye-height2-decr': 0.20, 'eyes/r-eye-height2-decr': 0.20,
    'mouth/mouth-upperlip-volume-decr': 0.55, 'mouth/mouth-lowerlip-volume-decr': 0.45, 'mouth/mouth-scale-depth-decr': 0.2,
    'mouth/mouth-scale-horiz-decr': 0.10,
    'cheek/l-cheek-bones-incr': 0.20, 'cheek/r-cheek-bones-incr': 0.20,
    'forehead/forehead-trans-backward': 0.15,
}
def face(**kw):
    d = dict(FACE_BASE)
    for k, v in kw.items():
        cat, t = k.split('__', 1); d[cat + '/' + t.replace('_', '-')] = d.get(cat + '/' + t.replace('_', '-'), 0) + v
    return d

M, F = 1.0, 0.0
PEOPLE = {
 'V0': dict(height=1.80, macro=dict(gender=M, age=age_v(30), muscle=0.58, weight=0.5, proportions=0.6),
     face=face(chin__chin_prominent_incr=0.3, head__head_square=0.3),
     skin='#d4b096', hair='#1b1714', brow='#16120f', iris='#3a2516',
     beard=0.35, scalp=0.6,
     hair_style='swept', hair_len=0.07, cards=1800, segs=6, card_w=0.012, lift=0.012, grav=0.12, hairline=0.06, nape=0.06,
     cap_off=0.003, rise=0.15, hug=0.008, taper=0.85, cap_thr=0.8,
     top=[dict(kind='tee', color='#4b4a4c'), dict(kind='jacket', style='bomber', color='#2a2d36', open=True, length='hip', collar='stand')],
     bottom=dict(kind='jeans', color='#2c3a55'), shoes=dict(kind='leather', color='#141414')),
 'V1': dict(height=1.65, macro=dict(gender=F, age=age_v(32), muscle=0.45, weight=0.45, proportions=0.6, cupsize=0.5),
     face=face(nose__nose_hump_incr=-0.1), skin='#dab79f', hair='#3a2a20', brow='#2a1d16', iris='#3d2618',
     scalp=0.5, hair_style='long', hair_len=0.60, cards=0, segs=16, card_w=0.03, lift=0.004, grav=0.9, hairline=0.06, cap_off=0.003, rise=0.05,
     top=[dict(kind='tee', color='#1c1c1c'), dict(kind='coat', color='#b38c66', open=False, length='knee', collar='lapel')],
     bottom=dict(kind='trousers', color='#151515'), shoes=dict(kind='boot', color='#141414'),
     acc=[dict(kind='shoulderbag', color='#121212', side='R')]),
 'V2': dict(height=1.78, macro=dict(gender=M, age=age_v(23), muscle=0.55, weight=0.45, proportions=0.6),
     face=face(), skin='#cda68a', hair='#141110', brow='#120f0d', iris='#2e1d12', beard=0.75, scalp=0.6,
     hair_style='short', hair_len=0.05, cards=1620, segs=5, card_w=0.012, lift=0.012, grav=0.15, hairline=0.055, cap_off=0.003, rise=0.2, hug=0.008, taper=0.7, cap_thr=0.8,
     top=[dict(kind='hoodie', color='#6c6c6e')], bottom=dict(kind='jeans', color='#252e45'),
     shoes=dict(kind='sneaker', color='#8a8a8c', sole='#e8e8e8'), acc=[dict(kind='backpack', color='#161616')]),
 'V3': dict(height=1.63, macro=dict(gender=F, age=age_v(45), muscle=0.45, weight=0.55, proportions=0.55, cupsize=0.55),
     face=face(), skin='#dbbca5', hair='#121010', brow='#121010', iris='#2b1a10', scalp=0.5,
     hair_style='long', hair_len=0.52, cards=0, segs=15, card_w=0.03, lift=0.004, grav=0.9, hairline=0.06, cap_off=0.003, rise=0.05,
     top=[dict(kind='longsleeve', color='#2c2a2c')], bottom=dict(kind='trousers', color='#1d2236'),
     shoes=dict(kind='loafer', color='#121212'), acc=[dict(kind='shoulderbag', color='#121212', side='R')]),
 'V4': dict(height=1.82, macro=dict(gender=M, age=age_v(50), muscle=0.5, weight=0.55, proportions=0.55),
     face=face(head__head_square=0.4, chin__chin_width_incr=0.3), skin='#d0aa8e', hair='#4a4642', brow='#2c2826', iris='#3a2618',
     beard=1.0, beard_col='#3a3633', scalp=0.6,
     hair_style='swept', hair_len=0.06, cards=1620, segs=5, card_w=0.012, lift=0.012, grav=0.12, hairline=0.065, cap_off=0.003, rise=0.12, hug=0.007, taper=0.7, cap_thr=0.8,
     top=[dict(kind='shirt', color='#e9e9eb'), dict(kind='suit', color='#1f263a', open=False, length='hip', collar='lapel')],
     bottom=dict(kind='trousers', color='#1f263a'), shoes=dict(kind='leather', color='#4a2c1c')),
 'V5': dict(height=1.77, macro=dict(gender=M, age=age_v(19), muscle=0.5, weight=0.4, proportions=0.6),
     face=face(), skin='#c39a7c', hair='#141110', brow='#120f0d', iris='#2a1a10', beard=0.2, scalp=0.6,
     hair_style='short', hair_len=0.03, cards=900, segs=4, card_w=0.012, lift=0.008, grav=0.2, hairline=0.055, cap_off=0.003, rise=0.1, hug=0.005, taper=0.6, cap_thr=0.8,
     top=[dict(kind='jacket', style='bomber', color='#4a5442', open=False, length='hip', collar='stand')],
     bottom=dict(kind='cargo', color='#38393a'), shoes=dict(kind='sneaker', color='#151515', sole='#1c1c1c'),
     hat=dict(kind='cap', color='#161616'), acc=[dict(kind='backpack', color='#151515')]),
 'V6': dict(height=1.74, macro=dict(gender=M, age=age_v(72), muscle=0.4, weight=0.55, proportions=0.5),
     face=face(nose__nose_scale_vert_incr=0.2), skin='#d6b19a', hair='#8c8b88', brow='#6a6764', iris='#3a2a1c',
     mustache_only=1.0, beard_col='#7a7874', beard=0.15, scalp=0.85,
     hair_style='none', hair_len=0.03, cards=900, segs=4, card_w=0.012, lift=0.008, grav=0.2, hairline=0.07, cap_off=0.003, rise=0.1, hug=0.005, taper=0.5, cap_thr=0.8,
     top=[dict(kind='shirt', color='#c9c6bd'), dict(kind='coat', color='#5a4334', open=False, length='knee', collar='lapel')],
     bottom=dict(kind='trousers', color='#2f3032'), shoes=dict(kind='leather', color='#121212'),
     hat=dict(kind='flatcap', color='#5c5e60')),
 'V7': dict(height=1.68, macro=dict(gender=F, age=age_v(24), muscle=0.45, weight=0.42, proportions=0.65, cupsize=0.5),
     face=face(nose__nose_hump_incr=-0.15), skin='#dcbba3', hair='#4a3020', brow='#2e1e14', iris='#4a3020', scalp=0.5,
     hair_style='long', hair_len=0.58, cards=0, segs=16, card_w=0.03, lift=0.008, grav=0.85, hairline=0.06, cap_off=0.003, rise=0.06, wave=0.35,
     top=[dict(kind='tee', color='#e8e2d8'), dict(kind='coat', color='#d6c6b0', open=True, length='knee', collar='lapel')],
     bottom=dict(kind='jeans', color='#4a6488'), shoes=dict(kind='sneaker', color='#ededed', sole='#f2f2f2')),
 'V8': dict(height=1.60, macro=dict(gender=F, age=age_v(60), muscle=0.4, weight=0.7, proportions=0.45, cupsize=0.6),
     face=face(), skin='#d5ae96', hair='#3a2a22', brow='#2a1e18', iris='#3a2618', scalp=0.5,
     hair_style='bob', hair_len=0.30, cards=0, segs=10, card_w=0.028, lift=0.01, grav=0.8, hairline=0.06, cap_off=0.003, rise=0.1,
     top=[dict(kind='jacket', style='puffer', color='#5c1d26', open=False, length='hip', collar='stand')],
     bottom=dict(kind='trousers', color='#2e2e30'), shoes=dict(kind='leather', color='#121212'),
     acc=[dict(kind='shoulderbag', color='#4a2e1e', side='R')]),
 'V9': dict(height=1.72, macro=dict(gender=M, age=age_v(17), muscle=0.45, weight=0.4, proportions=0.6),
     face=face(), skin='#d6b094', hair='#141110', brow='#120f0d', iris='#2a1a10', scalp=0.6,
     hair_style='curly', hair_len=0.07, cards=1300, segs=6, card_w=0.02, lift=0.03, grav=0.05, hairline=0.055, cap_off=0.004, rise=0.5, curl=0.9, cap_thr=0.7,
     top=[dict(kind='jacket', style='puffer', color='#141414', open=False, length='hip', collar='stand')],
     bottom=dict(kind='chinos', color='#9a8668'), shoes=dict(kind='sneaker', color='#ececec', sole='#f4f4f4'),
     acc=[dict(kind='backpack', color='#1d2740')]),
 'V10': dict(height=1.74, macro=dict(gender=M, age=age_v(62), muscle=0.45, weight=0.6, proportions=0.5),
     face=face(nose__nose_scale_horiz_incr=0.2), skin='#d3ad92', hair='#8a857f', brow='#4a4642', iris='#3a2a1c',
     beard=0.85, beard_col='#8a8680', scalp=0.85, bald=1.0,
     hair_style='none', hair_len=0.025, cards=0, segs=4, card_w=0.012, lift=0.006, grav=0.3, hairline=0.06, cap_off=0.003, rise=0.05, hug=0.004, cap_thr=0.8,
     top=[dict(kind='shirt', color='#3a3a3a'), dict(kind='jacket', style='leather', color='#3a2418', open=True, length='hip', collar='shirt')],
     bottom=dict(kind='chinos', color='#c2ad88'), shoes=dict(kind='leather', color='#4a2c1c'),
     acc=[dict(kind='glasses', color='#9a9a9a')]),
 'V11': dict(height=1.80, macro=dict(gender=M, age=age_v(32), muscle=0.7, weight=0.55, proportions=0.6),
     face=face(head__head_square=0.3, chin__chin_width_incr=0.2), skin='#caa286', hair='#121010', brow='#100e0c', iris='#2a1a10',
     beard=0.5, scalp=0.85, hair_style='buzz', cards=0, hairline=0.055, cap_off=0.0015, cap_thr=0.85,
     top=[dict(kind='tee', color='#141414'), dict(kind='jacket', style='shirt', color='#3c4034', open=True, length='hip', collar='shirt')],
     bottom=dict(kind='cargo', color='#323335'), shoes=dict(kind='boot', color='#5a3a24')),
 'V12': dict(height=1.66, macro=dict(gender=F, age=age_v(22), muscle=0.55, weight=0.4, proportions=0.65, cupsize=0.45),
     face=face(nose__nose_hump_incr=-0.15), skin='#d8b59c', hair='#2a1e18', brow='#1e1612', iris='#3a2618', scalp=0.5,
     hair_style='ponytail', hair_len=0.2, tail_len=0.32, cards=900, segs=7, card_w=0.024, lift=0.005, grav=0.1, hairline=0.055, cap_off=0.003, rise=0.02, hug=0.004,
     top=[dict(kind='jacket', style='track', color='#a9abae', open=False, length='hip', collar='stand')],
     bottom=dict(kind='leggings', color='#111111'), shoes=dict(kind='sneaker', color='#d8d8da', sole='#f2f2f2'),
     acc=[dict(kind='crossbody', color='#121212')]),
 'HEAVY': dict(height=1.78, macro=dict(gender=M, age=age_v(40), muscle=0.35, weight=1.0, proportions=0.4),
     face=face(stomach__stomach_pregnant_incr=0.9, torso__measure_waist_circ_incr=1.0, torso__measure_hips_circ_incr=0.6, torso__measure_bust_circ_incr=0.5, buttocks__buttocks_volume_incr=0.5, legs__measure_thigh_circ_incr=0.6, arms__measure_upperarm_circ_incr=0.6, neck__measure_neck_circ_incr=0.7, head__head_fat_incr=0.6, neck__neck_double_incr=0.6), skin='#d6ae90', hair='#141110', brow='#120f0d', iris='#2e1d12',
     beard=0.15, scalp=0.6, hair_style='short', hair_len=0.04, cards=1440, segs=5, card_w=0.012, lift=0.01, grav=0.2, hairline=0.06, cap_off=0.003, rise=0.15, hug=0.006, taper=0.6, cap_thr=0.8,
     top=[dict(kind='jacket', style='track', color='#2a4c9a', open=False, length='hip', collar='stand')],
     bottom=dict(kind='trousers', color='#2a2b2e'), shoes=dict(kind='leather', color='#121212')),
 'HEAVY_GUILTY': dict(height=1.80, macro=dict(gender=M, age=age_v(38), muscle=0.4, weight=1.0, proportions=0.4),
     face=face(stomach__stomach_pregnant_incr=0.9, torso__measure_waist_circ_incr=1.0, torso__measure_hips_circ_incr=0.6, torso__measure_bust_circ_incr=0.5, buttocks__buttocks_volume_incr=0.5, legs__measure_thigh_circ_incr=0.6, arms__measure_upperarm_circ_incr=0.6, neck__measure_neck_circ_incr=0.7, head__head_fat_incr=0.6, neck__neck_double_incr=0.5), skin='#cca084', hair='#121010', brow='#100e0c', iris='#2a1a10',
     beard=0.55, scalp=0.6, hair_style='short', hair_len=0.03, cards=900, segs=4, card_w=0.012, lift=0.008, grav=0.2, hairline=0.06, cap_off=0.003, rise=0.1, hug=0.005, taper=0.6, cap_thr=0.8,
     top=[dict(kind='hoodie', color='#18181a')], bottom=dict(kind='trousers', color='#141414'),
     shoes=dict(kind='sneaker', color='#141414', sole='#181818'), hat=dict(kind='cap', color='#121212')),
}


# ---- 2026-12-16 cilalama: hər adama özünəməxsus üz cizgiləri (adına görə sabit təsadüfi; simmetrik cütlər)
VAR_AXES = [  # (kateqoriya, artım, azalma, maks)
    ('nose', 'nose-scale-horiz-decr', 'nose-scale-horiz-incr', 0.4), ('nose', 'nose-point-up', 'nose-point-down', 0.5),
    ('nose', 'nose-width2-incr', 'nose-width2-decr', 0.5), ('nose', 'nose-flaring-incr', 'nose-flaring-decr', 0.4),
    ('nose', 'nose-scale-depth-incr', 'nose-scale-depth-decr', 0.4), ('nose', 'nose-hump-incr', 'nose-hump-decr', 0.4),
    ('mouth', 'mouth-scale-horiz-incr', 'mouth-scale-horiz-decr', 0.4), ('mouth', 'mouth-angles-up', 'mouth-angles-down', 0.35),
    ('mouth', 'mouth-upperlip-height-incr', 'mouth-upperlip-height-decr', 0.4), ('mouth', 'mouth-trans-up', 'mouth-trans-down', 0.3),
    ('chin', 'chin-width-incr', 'chin-width-decr', 0.6), ('chin', 'chin-height-incr', 'chin-height-decr', 0.5),
    ('chin', 'chin-prominent-incr', 'chin-prominent-decr', 0.5), ('chin', 'chin-jaw-drop-incr', 'chin-jaw-drop-decr', 0.3),
    ('head', 'head-scale-horiz-incr', 'head-scale-horiz-decr', 0.35), ('head', 'head-scale-vert-incr', 'head-scale-vert-decr', 0.3),
    ('head', 'head-square', None, 0.5), ('head', 'head-oval', None, 0.5), ('head', 'head-round', None, 0.4),
    ('forehead', 'forehead-scale-vert-incr', 'forehead-scale-vert-decr', 0.5), ('forehead', 'forehead-temple-incr', 'forehead-temple-decr', 0.4),
    ('eyebrows', 'eyebrows-angle-up', 'eyebrows-angle-down', 0.5), ('eyebrows', 'eyebrows-trans-up', 'eyebrows-trans-down', 0.3),
    ('eyes', 'L-eye-scale-incr', 'L-eye-scale-decr', 0.35), ('eyes', 'L-eye-trans-out', 'L-eye-trans-in', 0.35),
    ('eyes', 'L-eye-height1-incr', 'L-eye-height1-decr', 0.4), ('eyes', 'L-eye-corner1-up', 'L-eye-corner1-down', 0.4),
    ('eyes', 'L-eye-eyefold-down', 'L-eye-eyefold-up', 0.4),
    ('cheek', 'L-cheek-volume-incr', 'L-cheek-volume-decr', 0.5), ('cheek', 'L-cheek-bones-incr', 'L-cheek-bones-decr', 0.4),
    ('ears', 'L-ear-scale-incr', 'L-ear-scale-decr', 0.4), ('ears', 'L-ear-wing-incr', 'L-ear-wing-decr', 0.5),
    ('ears', 'L-ear-lobe-incr', 'L-ear-lobe-decr', 0.4),
]
def _variation(name, age):
    import random
    rnd = random.Random(sum((i + 7) * ord(c) for i, c in enumerate(name)) * 7919)
    out = {}
    for cat, up, dn, mx in VAR_AXES:
        v = rnd.uniform(-mx, mx)
        t = up if (v >= 0 or dn is None) else dn
        w = abs(v)
        for side in (('l', 'r') if t.startswith('L-') else (None,)):
            key = cat + '/' + (side + t[1:] if side else t)
            out[key] = out.get(key, 0) + w
    if age > 0.68:   # yaşlılar: göz altları və qocalıq
        for s in ('l', 'r'): out['eyes/%s-eye-bag-incr' % s] = out.get('eyes/%s-eye-bag-incr' % s, 0) + 0.5
        out['head/head-age-incr'] = 0.5
    return out

for _n, _c in PEOPLE.items():
    for k, v in _variation(_n, _c['macro'].get('age', 0.5)).items():
        _c['face'][k] = _c['face'].get(k, 0) + v
