"""A village zone for the game from its zone plan (game/data/plans/<id>.json), drawn with the
kit: the ground in palette codes (lawn, the paved square, worn roads and paths, dry-stone
retaining walls with their lips and feet, the gate stair, burnt lots, the crater, the green's
ring, the static cast shadows) and one picture per object (buildings, their damage overlays,
props, things and dressing), with every object's foot, its condition and its collision box.

    python3 -m scripts.art.native.town --plan game/data/plans/crossroads.json --density 3 \\
        --out game/zones/crossroads/art --preview DIR

writes <out>/ground.png, <out>/<picture>.png and <out>/../kit.json; with --preview, the whole zone
composed for each of the plan's stages (DIR/<zone>_<stage>.png). game/tools/gen_village.py reads
kit.json and writes the Godot scene. Units: plan positions are world px; pictures and kit.json
positions are texels (world px x density).
"""
from __future__ import annotations

import argparse
import json
import math
import os
import shutil
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
if ROOT not in sys.path:
    sys.path.insert(0, ROOT)

from scripts.art.native import ctx, load_biome, load_plan  # noqa: E402

# the kit's own sprites placed as dressing (foliage, the garden lantern, boulders): measured by the kit's
# golden scene, not by the village gate
KIT_SPRITES = ('oak', 'bush', 'kit_lantern', 'boulder')


# ------------------------------------------------------------------------------------------------
# conditions (the game's Quests.check subset the plans use)
# ------------------------------------------------------------------------------------------------
def holds(cond, state) -> bool:
    if not cond:
        return True
    rs, fl = set(state.get('restored', [])), set(state.get('flags', []))
    if any(r not in rs for r in cond.get('restored', [])):
        return False
    if any(r in rs for r in cond.get('not_restored', [])):
        return False
    if any(f not in fl for f in cond.get('flags', [])):
        return False
    if any(f in fl for f in cond.get('not_flags', [])):
        return False
    return True


def stage_states(plan) -> dict:
    """Each stage of the plan as the world state that reaches it (restores and flags)."""
    out = {}
    for st in plan.get('stages', []):
        c = st.get('if', {})
        out[st['id']] = dict(restored=list(c.get('restored', [])), flags=list(c.get('flags', [])))
    return out


def raids_on(zone: str) -> list:
    """[(path, raid)] for each raid in game/data/raids/ on this zone that has drawn repairs (a repair with
    a `picture`): the brief repairs after a lost night are drawn with the zone (build(), `repairs`)."""
    import glob
    out = []
    for f in sorted(glob.glob(os.path.join(ROOT, 'game', 'data', 'raids', '*.json'))):
        r = json.load(open(f))
        if r.get('zone') == zone and any(x.get('picture') for x in r.get('repairs', [])):
            out.append((f, r))
    return out


# ------------------------------------------------------------------------------------------------
# what a drawn zone is made from (check.py compares it with kit.json's `inputs`)
INPUTS = ('village.py', 'houses.py', 'volume.py', 'town.py', 'palette.py', 'raster.py', 'props.py', 'foliage.py', 'compose.py', 'ctx.py',
          'belfry.py',
          'terrain/sheets.py', 'masters/zones_props_oak.png', 'masters/zones_props_bush.png', 'screen.py')

# Approved pictures of another zone that a plan's dressing may place as they are (`sprite`:
# '<zone>/<name>'): the woodland's trees and shrubs that passed the 9 Nov detail audit (round 9 of
# docs/reviews/2026-11-09-woodland-assets.md, PR #446). The picture is copied byte for byte, so its
# copy is the approved picture (same sha256); its foot is the middle of its bottom edge, where the
# woodland's generator puts it (screen.foot_at_bottom_centre). A tree's shade is thrown by the one sun
# from its own picture as the kit's trees' are (kit/props.crown_levels; SUN2), a shrub's the woodland's
# (screen.shrub_cast).
APPROVED = {'woodland/oak': 'zones_props_oak.png', 'woodland/beech': 'zones_props_beech.png',
            'woodland/birch': 'zones_props_birch.png', 'woodland/hollow_tree': 'zones_props_hollow_tree.png',
            'woodland/bush': None, 'woodland/bush_b': None, 'woodland/bush_c': None}


def approved_path(ref: str) -> str:
    zone, name = ref.split('/', 1)
    return os.path.join(ROOT, 'game', 'zones', zone, 'art', name + '.png')


def input_hash(plan_path: str, density: float) -> str:
    import hashlib
    h = hashlib.sha256(('density %g\n' % density).encode())
    files = [os.path.join(HERE, f) for f in INPUTS] + [plan_path, os.path.join(ROOT, 'art', 'house-palette.json'),
                                                       os.path.join(ROOT, 'scripts', 'art', 'house_palette.py')]
    # the one sun and the kit's tree shade the oaks are thrown by (SUN2 round 2)
    files += [os.path.join(ROOT, 'game', 'data', 'sun.json'), os.path.join(ROOT, 'scripts', 'art', 'sun.py'),
              os.path.join(ROOT, 'scripts', 'art', 'kit', 'props.py')]
    plan = json.load(open(plan_path))
    files.append(os.path.join(ROOT, 'scripts', 'art', 'biomes', plan.get('art', {}).get('biome', 'meadow') + '.json'))
    files += [approved_path(r) for r in sorted({d['sprite'] for d in plan.get('art', {}).get('dressing', []) if d.get('sprite')})]
    for f in files:
        h.update(os.path.relpath(f, ROOT).encode() + b'\0')
        h.update(open(f, 'rb').read())
    for f, r in raids_on(plan['id']):
        # only what the drawing reads from a raid: its repairs (its waves and words are not the zone's art)
        h.update(os.path.relpath(f, ROOT).encode() + b'#repairs\0')
        h.update(json.dumps(r.get('repairs', []), sort_keys=True).encode())
    return h.hexdigest()


# ------------------------------------------------------------------------------------------------
def soil_texture_hd(cv, mask, rng, drawn=None, spacing=1.0, p=0.7):
    """Bare ground drawn as ground: softedge.soil_marks."""
    from scripts.art.native import softedge as SE
    SE.soil_marks(cv, mask, rng, drawn, spacing, p)


def crater_hd(cv, WX, WY, cx, cy, rx, ry, rng, noise, drawn=None):
    """The blast crater at density 3 and up as a landform lit from the upper left (26 Oct, fix queue:
    it read as flat bands of brown): a raised lip whose outer slope faces out (lit to the north-west,
    in shade to the south-east), a bowl whose inner walls face in (the south-east wall lit, the
    north-west wall in its own shade), a dark floor of loose earth, thrown clods and stones outside
    it thinning into the lawn, scorch broken into the grass."""
    from scripts.art.native import village as V
    from scripts.art.native.palette import C, step
    H, W = cv.shape
    e = np.sqrt(((WX - cx) / rx) ** 2 + ((WY - cy) / ry) ** 2) + noise(1.4, 41, 0.05)
    ang = np.arctan2((WY - cy) / ry, (WX - cx) / rx)
    ux, uy = np.cos(ang), np.sin(ang)                           # outward
    L = (-0.55, -0.30, 0.78)
    # the bowl: slope steepest near the lip, flat floor in the middle
    bowl = e < 0.8
    sl = np.clip((e - 0.25) / 0.55, 0, 1) * 0.85
    nx, ny, nz = -ux * sl, -uy * sl, np.sqrt(1 - sl * sl)
    I = nx * L[0] + ny * L[1] + nz * L[2]
    tb = np.clip(np.round(1.0 + 2.6 * I), 0, 4).astype(int)
    fam = np.where(tb >= 3, 'earth_warm', np.where(tb <= 1, 'earth_cool', 'earth'))
    for f in ('earth_warm', 'earth', 'earth_cool'):
        sel = bowl & (fam == f)
        cv[sel] = C(f, 0) + tb[sel]
    # the lip: outer slope faces out
    lip = (e >= 0.8) & (e < 1.12)
    so = np.clip((e - 0.8) / 0.32, 0, 1)
    sl2 = 0.55 * np.sin(np.pi * so)                              # up then down over the lip
    out = np.where(so > 0.35, 1.0, -0.6)
    nx, ny, nz = ux * sl2 * out, uy * sl2 * out, np.sqrt(1 - sl2 * sl2)
    I = nx * L[0] + ny * L[1] + nz * L[2]
    tl = np.clip(np.round(1.6 + 2.6 * I), 1, 5).astype(int)
    fam = np.where(tl >= 4, 'path_warm', np.where(tl <= 1, 'earth_cool', 'earth'))
    for f in ('path_warm', 'earth', 'earth_cool'):
        sel = lip & (fam == f)
        cv[sel] = C(f, 0) + np.minimum(tl[sel], 4)
    # the thrown earth and scorch outside, broken into the lawn
    from scripts.art.native import softedge as SE
    thrown = SE.soft((e >= 1.12) & (e < 1.6) & (noise(1.3, 42) > -0.2 + 0.9 * (e - 1.12) / 0.48 * 2))
    cv[thrown] = C('earth', 2)
    cv[thrown & (noise(0.6, 43) > 0.5)] = C('earth', 3)
    scorch = SE.soft((e >= 1.05) & (e < 1.9) & (noise(1.2, 44) > 0.6 + (e - 1.05))) & ~thrown
    cv[scorch] = step(cv[scorch], -2)
    # stones and clods thrown out, lit at their upper left
    for _ in range(26):
        a_ = rng.uniform(0, 2 * math.pi)
        rr = rng.uniform(0.9, 1.9) if rng.random() < 0.8 else rng.uniform(0.3, 0.75)
        sx, sy = cx + math.cos(a_) * rx * rr, cy + math.sin(a_) * ry * rr
        sw, sh = rng.uniform(1.4, 3.6), rng.uniform(1.2, 2.4)
        V.blk(cv, V.q(sx), V.q(sy), V.q(sx) + V.q(sw), V.q(sy) + V.q(sh),
              ('crag', 'crag_warm', 'stone', 'earth')[int(rng.integers(0, 4))], int(rng.choice([2, 3, 4])), cut=1)
    soil_texture_hd(cv, e < 1.6, rng, drawn)


def lawn_detail_hd(cv, keep_out, shade, foots, rng, noise, soft=False):
    """The village lawn at density 3 and up (26 Oct, fix queue: the sheet's tufts repeated as one
    stamp, the shade fell as one-tone rugs on a calm field). Drawn in codes before the shadows,
    which keep it: Eastward's blade texture (small V marks a tone down, staggered about 2.5 world
    px, gathered by a slow field and twice as close in shade), soft hue patches where the field is
    calm, tufts from the kit's tuft painter in clumps of varied size, tone and kind (never one
    stamp), denser at the feet of walls, fences and things and thin where people walk, and small
    flowers and clover in a few drifts."""
    from scripts.art.native import ctx as CX
    from scripts.art.native.palette import FI, step, sib, is_fam
    D = CX.D
    H, W = cv.shape
    drawn = np.zeros((H, W), bool)
    grass = (is_fam(cv, 'grass') | is_fam(cv, 'leaf')) & (cv % 8 < 6) & ~keep_out
    lawn = ndi.binary_erosion(grass, iterations=2)
    slow = noise(30.0, 301)
    if soft:
        # the soft grid's lawn already carries its field, mottle and tufts: only the clumps at the
        # feet of things and along the edges below
        slow = noise(30.0, 301)
        return _clumps(cv, keep_out, foots, rng, slow, grass, lawn, drawn, D)
    # soft hue patches where the field is calm
    win = int(round(5 * D))
    calm = lawn & (ndi.maximum_filter(cv, size=win) == ndi.minimum_filter(cv, size=win))
    calm = ndi.binary_dilation(calm, iterations=int(round(2 * D))) & lawn
    va = noise(7.0, 303) + 0.25 * noise(2.0, 305)
    dn = calm & (va > 1.05 - 0.4 * np.clip(slow, 0, 1.2))
    upm = calm & (va < -1.15 + 0.25 * np.clip(slow, 0, 1.2))
    warm = dn & np.isin(cv // 8, [FI['grass_warm'], FI['leaf_warm']])
    cv[warm] = sib(cv[warm], 'body')
    cv[dn & ~warm] = sib(cv[dn & ~warm], 'cool')
    cv[upm] = sib(cv[upm], 'warm')
    # the blade texture
    sp_x, sp_y = max(6, int(round(2.6 * D))), max(5, int(round(1.9 * D)))
    dens = np.clip(0.6 + 0.35 * slow, 0.4, 0.95)
    grid = [(gy, gx) for gy in range(0, H, sp_y) for gx in range((gy // sp_y) % 2 * (sp_x // 2), W, sp_x)]
    grid += [(gy, gx) for gy in range(sp_y // 2, H, sp_y) for gx in range((gy // sp_y) % 2 * (sp_x // 2) + sp_x // 4, W, sp_x)
             if shade[gy, min(W - 1, gx)]]
    # (4-connected, so no mark is a lone texel)
    shapes = (((0, 0), (1, 0), (1, 1), (0, 2), (1, 2)), ((0, 0), (0, 1)), ((0, 1), (1, 0), (1, 1)), ((0, 0), (1, 0), (1, 1)))
    for (gy, gx) in grid:
        y0, x0 = gy + int(rng.integers(-1, 2)), gx + int(rng.integers(-2, 3))
        if not (1 <= y0 < H - 2 and 1 <= x0 < W - 3) or not lawn[y0, x0]:
            continue
        if rng.random() > (0.95 if (shade[y0, x0] or cv[y0, x0] % 8 >= 4) else dens[y0, x0]):
            continue
        for (dy, dx) in shapes[int(rng.integers(0, 4))]:
            yy, xx = y0 + dy, x0 + dx
            if lawn[yy, xx] and cv[yy, xx] % 8 > 0:
                cv[yy, xx] = step(cv[yy, xx], -1)
                drawn[yy, xx] = True
    return _clumps(cv, keep_out, foots, rng, slow, grass, lawn, drawn, D, drifts=True)


def _clumps(cv, keep_out, foots, rng, slow, grass, lawn, drawn, D, drifts=False):
    """Tufts in clumps round the feet of things and along the edges of paths and walls (and with
    `drifts` a few drifts in the open lawn)."""
    from scripts.art.native import ground as GR
    from scripts.art.native import props as P4
    from scripts.art.native.screen import to_codes
    H, W = cv.shape
    edge = ndi.binary_dilation(keep_out, iterations=int(round(3 * D))) & ~ndi.binary_dilation(keep_out, iterations=int(round(1 * D)))
    centres = []
    for (fx, fy, kind) in foots:
        if kind in ('building', 'shadow'):
            continue
        if rng.random() < 0.6:
            centres.append((fx + rng.uniform(-6, 6), fy + rng.uniform(0, 3), int(rng.integers(1, 4))))
    ys, xs = np.nonzero(edge & lawn)
    for k in rng.choice(len(ys), size=min(len(ys), int(len(ys) / (180 * D * D))), replace=False) if len(ys) else []:
        centres.append((xs[k] / D, ys[k] / D, int(rng.integers(1, 4))))
    for cy in (np.arange(0, H / D, 34.0) if drifts else []):
        for cx in np.arange(0, W / D, 34.0):
            if rng.random() < 0.4 + 0.25 * float(np.clip(slow[min(H - 1, int(cy * D)), min(W - 1, int(cx * D))], -1, 1)):
                centres.append((cx + rng.uniform(0, 34), cy + rng.uniform(0, 34), int(rng.integers(2, 5))))
    placed = []
    for (cx, cy, n) in centres:
        for _ in range(n):
            tx, ty = cx + rng.normal(0, 3.2), cy + rng.normal(0, 2.6)
            X0, Y0 = int(tx * D), int(ty * D)
            if not (0 <= Y0 < H and 0 <= X0 < W) or not lawn[Y0, X0]:
                continue
            # tufts of a clump stand apart and at different depths (no row of tips reading as a line)
            if any(abs(tx - px_) < 4.0 and abs(ty - py_) < 2.0 for (px_, py_) in placed):
                continue
            placed.append((tx, ty))
            r = rng.random()
            if r < 0.78:
                fam = ('grass', 'leaf', 'grass', 'grass')[int(rng.integers(0, 4))]
                img = GR.tuft(D, int(rng.integers(0, 10 ** 6)), float(rng.uniform(0.5, 1.5)), fam=fam)
            else:
                kind = ('white', 'yellow', 'violet', 'white')[int(rng.integers(0, 4))]
                img = P4.flowers4(D, int(rng.integers(0, 10 ** 6)), kind=kind, n=int(rng.integers(2, 4)))
            dec = to_codes(img)
            hh, ww = dec.shape
            al = dec >= 0
            if not al.any():
                continue
            bys, bxs = np.nonzero(al)
            ox, oy = X0 - int((bxs.min() + bxs.max()) / 2), Y0 - int(bys.max())
            for yy_, xx_ in zip(bys, bxs):
                Y_, X_ = oy + yy_, ox + xx_
                if 0 <= Y_ < H and 0 <= X_ < W and grass[Y_, X_]:
                    cv[Y_, X_] = dec[yy_, xx_]
                    drawn[Y_, X_] = True
    return drawn


# props whose redraw keeps the lawn's scatter as it was (town.build, XR3-G1)
LAWN_AS_BEFORE = ('cart',)

# Props drawn as solids for their cast shadow (world px from the foot: x east, g south on the ground,
# h up). ('cyl', cx, cg, rx, ry, h0, h1) is an upright drum on an ellipse; ('box', x0, x1, g0, g1, h0,
# h1) a block. Measured from the pictures (density 3, texels / 3): the well's drum 20 wide on a ground
# ellipse 5 deep, its posts to 44 and its roof slab 44 to 50; the anvil's stump 14 wide and 9 tall, its
# waist, and its face 20 long with the horn to the west at 16 to 21.
PROP_SOLIDS = {
    # the wrecked handcart (village.p_cart_wreck_hd): its bed tipped back on its tail at 34 degrees (the
    # tail on the setts at x +9.5, rising to the west), the shafts raised beyond it, the wheel flat in front
    'cart_wreck': [('box', 3.0, 12.0, -8.0, 0.0, 0.0, 9.0), ('box', -5.0, 3.0, -8.0, 0.0, 5.0, 15.0),
                   ('box', -12.0, -5.0, -8.0, 0.0, 10.0, 20.0), ('box', -19.0, -12.0, -3.0, 0.0, 15.0, 22.0),
                   ('cyl', -5.4, -1.1, 6.2, 2.8, 0.0, 1.4)],
    'well': [('cyl', 0.0, -4.6, 10.0, 4.6, 0.0, 9.0), ('box', -9.0, -7.0, -5.5, -3.5, 9.0, 44.0),
             ('box', 7.0, 9.0, -5.5, -3.5, 9.0, 44.0), ('box', -12.5, 12.5, -8.0, -1.0, 44.0, 50.0)],
    'well_choked': [('cyl', 0.0, -4.6, 10.0, 4.6, 0.0, 8.0), ('cyl', 0.5, -4.6, 7.5, 3.4, 8.0, 12.0)],
    'anvil': [('cyl', 0.5, -2.8, 7.2, 2.8, 0.0, 9.0), ('box', -3.0, 3.0, -4.0, -1.5, 9.0, 16.0),
              ('box', -13.0, 7.0, -5.0, -0.5, 16.0, 21.0)],
}


def prop_shadow(solids, foot, d, W, H, kx, ky):
    """A prop's cast shadow from its solids (PROP_SOLIDS): each solid's corners (a drum: its foot and
    top ellipses) thrown (x + kx h, g + ky h) and filled as its hull, the union in texels."""
    from scripts.art.native import volume as VO
    fx, fy = foot[0] / d, foot[1] / d
    Y, X = np.mgrid[0:H, 0:W] + 0.5
    m = np.zeros((H, W), bool)
    for s_ in solids:
        if s_[0] == 'cyl':
            _, cx, cg, rx, ry, h0, h1 = s_
            th = np.linspace(0, 2 * math.pi, 48, endpoint=False)
            pts = [(cx + rx * math.cos(t) + kx * h, cg + ry * math.sin(t) + ky * h) for h in (h0, h1) for t in th]
        else:
            _, x0, x1, g0, g1, h0, h1 = s_
            pts = [(x + kx * h, g + ky * h) for x in (x0, x1) for g in (g0, g1) for h in (h0, h1)]
        poly = VO._hull(np.array([((fx + x) * d, (fy + g) * d) for (x, g) in pts]))
        ys = [p[1] for p in poly]
        xs = [p[0] for p in poly]
        y0, y1 = max(0, int(min(ys)) - 1), min(H, int(max(ys)) + 2)
        x0_, x1_ = max(0, int(min(xs)) - 1), min(W, int(max(xs)) + 2)
        if y1 <= y0 or x1_ <= x0_:
            continue
        m[y0:y1, x0_:x1_] |= VO._inside(poly, X[y0:y1, x0_:x1_], Y[y0:y1, x0_:x1_])
    return m


def shade_by_colour(cv, pre, mask):
    """(SUN2 round 2, detail audit of #547 F2) a shadow's stepped edge shades by the colour a texel
    shows: where the steps left a texel of `mask` unlike all four neighbours although, before the
    shadow, it was like one of them (a sett's edge cut by the wedge's diagonal, a joint's end), it
    takes the shade that like neighbour took, so no lone speck is left on the stones."""
    H, W = cv.shape
    inner = np.zeros((H, W), bool)
    inner[1:-1, 1:-1] = True
    nbrs = [(np.roll(cv, s_, a_), np.roll(pre, s_, a_)) for s_, a_ in ((1, 0), (-1, 0), (1, 1), (-1, 1))]
    lone = inner & mask & np.logical_and.reduce([cv != c_ for c_, _p in nbrs])
    done = np.zeros((H, W), bool)
    for c_, p_ in nbrs:
        sel = lone & ~done & (pre == p_)
        cv[sel] = c_[sel]
        done |= sel


def setts_puddle(cv, cx, cy, rx, ry, seed=0):
    """A puddle left by the storm on the square's setts (texels; the fix queue and the art director's
    notes on #458: water lying on setts, never a lens or a hole):

    - its outline follows the setts: a sett mostly inside the hollow is under water whole, so the edge
      runs straight along a sett's side and steps where it meets the next; the water runs on into the
      joints round them in short lobes;
    - one or two setts near the middle stand proud of it as islands (damp, a tone down);
    - the water is flat: the sky's grey-blue in one body tone, a short streak of the sky's light, its
      north rim a tone darker where the setts' lip shades it; no gradient;
    - the setts' lip on its south and east edge catches the light in a one-texel lit rim, and a damp
      ring one to two texels wide darkens the setts round it.
    Returns the mask of texels it changed."""
    from scripts.art.native import softground as GD
    from scripts.art.native.palette import C, step
    H, W = cv.shape
    yy, xx = np.mgrid[0:H, 0:W] + 0.5
    e = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 + (GD.nz(H, W, 12.0, seed) - 0.5) * 0.35
    near = e < 2.2
    from scripts.art.native.palette import FI
    stone = np.isin(cv // 8, [FI['stone'], FI['stone_warm'], FI['stone_cool']])
    joint = ~stone | (cv % 8 <= 3)
    lab, n = ndi.label(near & ~joint)
    water = np.zeros((H, W), bool)
    setts = []
    if n:
        idx = np.arange(1, n + 1)
        area = ndi.sum(np.ones((H, W)), lab, idx)
        inn = ndi.sum((e < 1.0).astype(float), lab, idx)
        for i, (ar, k) in enumerate(zip(area, inn)):
            if 6 <= ar <= 260 and k / ar >= 0.45:
                water |= lab == i + 1
                setts.append(i + 1)
    # into the joints between and round the drowned setts (short lobes), never past the hollow
    water |= joint & (e < 1.25) & ndi.binary_dilation(water, iterations=2)
    water = ndi.binary_opening(water, structure=np.ones((2, 2), bool)) | (water & ~joint)
    lab2, n2 = ndi.label(water)
    if n2 > 1:
        sizes = ndi.sum(np.ones((H, W)), lab2, np.arange(1, n2 + 1))
        water = lab2 == (1 + int(np.argmax(sizes)))
    if not water.any():
        return np.zeros((H, W), bool)
    before = cv.copy()
    # islands: one or two setts near the middle stand out of the water
    island = np.zeros((H, W), bool)
    rng = np.random.default_rng(seed)
    cands = [i for i in setts if (water & (lab == i)).any()]
    cands.sort(key=lambda i: float(e[lab == i].mean()))
    want = int(rng.integers(1, 3))
    for i in cands:
        m = lab == i
        ringm = ndi.binary_dilation(m, iterations=2) & ~m
        if 6 <= m.sum() <= 90 and (ringm & water).sum() >= 0.8 * ringm.sum():
            island |= m
            want -= 1
            if not want:
                break
    water &= ~island
    # the damp ring on the setts round it, and the islands damp
    ring = ndi.binary_dilation(water, iterations=2) & ~water
    sel = (ring | island) & (cv >= 0) & (cv % 8 < 6)
    cv[sel] = step(cv[sel], -1)
    # the water, flat: one body tone, the north rim darker, a short streak of sky
    cv[water] = C('slate', 3)
    north = water & ~GD.down(water, 1)
    north |= water & ~GD.down(water, 2) & (np.abs(xx - cx) < rx * 0.7)
    cv[north] = C('slate_cool', 2)
    sy = int(round(cy + ry * 0.05))
    wy, wx = np.nonzero(water)
    wcx = float(wx.mean())
    sy = int(np.median(wy))
    streak = water & (np.floor(yy) >= sy) & (np.floor(yy) < sy + 2) & (xx > wcx - rx * 0.5) & (xx < wcx + rx * 0.1) & ~north
    streak &= ndi.binary_erosion(water, iterations=2)
    cv[streak] = C('sky', 4)
    # the lit lip on the south and east: the sett edge just outside the water catching the light
    lip = (GD.down(water, 1) | GD.right(water, 1)) & ~water & ~island & (cv >= 0)
    cv[lip] = C('stone_warm', 5)
    # an island's own lip lit on its south, shaded on its north
    cv[island & ~GD.down(island, -1)] = C('stone_warm', 4)
    return cv != before


def build(plan: dict, out_dir: str, preview: str | None = None) -> dict:
    from scripts.art.native import compose as CO
    from scripts.art.native import village as V
    from scripts.art.native import volume as VO
    from scripts.art.native.palette import C, FI, step, to_rgba
    from scripts.art.native.terrain import sheets

    D = ctx.D
    q = V.q
    # fix queue 2: the props get their density-3 forms, passed explicitly (never a module switch);
    # the buildings too (houses.py, the building lead's redraw); the ground painters default to hd=False
    PROP_HD = D >= 2.5
    bx, by, bw, bh = plan['box']
    W, H = q(bw), q(bh)
    rng = np.random.default_rng(plan.get('seed', 7))
    YY, XX = np.mgrid[0:H, 0:W]
    WX, WY = (XX + 0.5) / D, (YY + 0.5) / D           # world px at each texel

    def rect_m(r, grow=0.0):
        x, y, w, h = r
        return (WX >= x - grow) & (WX < x + w + grow) & (WY >= y - grow) & (WY < y + h + grow)

    def noise(sig, seed, amp=1.0):
        a = ndi.gaussian_filter(np.random.default_rng(seed).random((H // 3 + 2, W // 3 + 2)), sig * D / 3)
        a = (a - a.mean()) / (a.std() + 1e-9)
        return ndi.zoom(a, 3, order=1)[:H, :W] * amp

    # --- the lawn and the uplands ---------------------------------------------------------------
    hd = D >= 2.5
    from scripts.art.native import softedge as SE

    def is_turf(c):
        return np.isin(c // 8, [FI['grass'], FI['grass_warm'], FI['grass_cool'], FI['leaf'], FI['leaf_warm']]) & (c % 8 < 6)
    is_turf_codes = is_turf
    keep_marks = np.zeros((H, W), bool)             # density 3: drawn marks the lone-pixel tidy keeps
    if hd:
        # the soft grid's lawn (softground.lawn, Matt 26 Oct 23:09: "the grass ... doesn't look quite
        # right"): a calm field of two sibling hues, a low mottle, loose clumps of tufts; its fine
        # marks are kept by the lone-pixel tidy
        from scripts.art.native import softground as GD
        cv = GD.lawn(H, W, plan.get('lawn_seed', 3) + 900).astype(np.int32)
        keep_marks |= is_turf_codes(cv)
    else:
        cv = sheets.grass_field_d(bw, bh, seed=plan.get('lawn_seed', 3), tufts=not hd).astype(np.int32)
    up = sheets.grass_field_d(bw, bh, seed=plan.get('lawn_seed', 3) + 1, base_tone=2, density=1.3,
                              tufts=not hd).astype(np.int32)
    art = plan.get('art', {})
    upland = np.zeros((H, W), bool)
    for r in art.get('uplands', []):
        upland |= rect_m(r)
    cv[upland] = up[upland]
    dirt = sheets.path_sheet_d(bw, bh, seed=11).astype(np.int32)
    track = sheets.path_sheet_d(bw, bh, seed=12, body=3).astype(np.int32)

    def lone_fix(a, keep=None):
        V.tidy(a, passes=2, keep=keep)

    # --- the green's ring ------------------------------------------------------------------------
    for pl in plan.get('places', []):
        if pl['kind'] == 'green' and art.get('ring'):
            cx, cy, rx, ry, wd = art['ring']
            e = ((WX - cx) / rx) ** 2 + ((WY - cy) / ry) ** 2
            band = (e > (1 - wd / rx) ** 2) & (e < 1) & (noise(2.0, 51) > -0.7)
            if hd:
                # density 3: the trodden ring on the soft grid, grass growing back over it in a few
                # rounded patches, its north edge under the turf's lip, the turf south of it lit
                band = SE.soft(band)
                cv[band] = C('path', 4)
                regrow = band & SE.soft(noise(1.8, 52) > 0.55)
                cv[regrow] = C('grass_warm', 3)
                soil_texture_hd(cv, band & ~regrow, rng, keep_marks, spacing=0.7, p=0.8)
                SE.rim(cv, band & ~regrow, (cv // 8 == FI['grass']) | (cv // 8 == FI['grass_warm']) | (cv // 8 == FI['grass_cool']))
            else:
                cv[band] = np.where(noise(1.2, 52)[band] > 0.3, C('grass_warm', 3), C('path', 4))

    # --- roads and paths, worn at their edges ------------------------------------------------------
    def polyline_dist(pts):
        d = np.full((H, W), 1e9)
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            dx, dy = x1 - x0, y1 - y0
            L2 = dx * dx + dy * dy or 1e-9
            t = np.clip(((WX - x0) * dx + (WY - y0) * dy) / L2, 0, 1)
            d = np.minimum(d, np.hypot(WX - x0 - t * dx, WY - y0 - t * dy))
        return d

    pathm = np.zeros((H, W), bool)
    if hd:
        # the soft grid (Matt, 26 Oct 15:36 and 23:09: the road "not quite straight enough", "doesn't
        # fit the soft grid"): every route's plan in whole cells (a road three cells, a lane or path
        # two), long straight runs, one rounded and lumped outline for the whole network; packed
        # earth inside (softground.dirt: rounded clods, stones, dry blades), two worn wheel tracks
        # down each road following it, the crown between them grown over; the turf frays over the
        # edge (softground.sunken_edge). No dashed ruts, no dark blotches.
        from scripts.art.native import softgrid as SG
        cells_all = np.zeros(SG.grid_shape(H, W), bool)
        cells_road = np.zeros_like(cells_all)
        curves = []
        for r in plan.get('routes', []):
            n = max(1, int(round((r.get('width', 24) - 8) / 8.0)))
            if r.get('bend'):
                # a desire line: one long smooth bend of `bend` world px (Matt, 27 Oct), drawn as a
                # curve and joined to the network after its outline is made
                curves.append(r)
                continue
            c_ = SG.cells_route(r['points'], n, H, W)
            cells_all |= c_
            if r['kind'] == 'road':
                cells_road |= c_
        net = SG.shape(cells_all, H, W, plan.get('seed', 7) + 41, r_out=SG.R_TURN_OUT, r_in=SG.R_TURN_IN)
        for k_, r in enumerate(curves):
            n = max(1, int(round((r.get('width', 24) - 8) / 8.0)))
            net |= SG.curve_texels(r['points'], n, H, W, r['bend'], plan.get('seed', 7) + 61 + k_)
        road_zone = SG.texels(cells_road, H, W)
        turf0 = is_turf(cv) & ~net
        GD.dirt(cv, net, plan.get('seed', 7) + 43, fam='path', ruts=19, rut_mask=road_zone, crown=True)
        # Dry cart tracks are shallow. Keep the dirt painter's two wheel marks and tufts,
        # with a darker north/west bank and a glint on the opposite lip only in damp hollows.
        # Where a lane opens out, let the tracks fade instead of turning down the lane.
        tracks = road_zone & net & ((cv == C('path_cool', 1)) | (cv == C('path_cool', 2)))
        if tracks.any():
            lip = (GD.down(tracks) | GD.right(tracks)) & (cv == C('path_warm', 5))
            damp = noise(8, plan.get('seed', 7) + 46) + noise(1.7, plan.get('seed', 7) + 47, 0.4)
            worn = tracks & (damp > -0.45) & (ndi.distance_transform_edt(road_zone) > 10)
            shade = worn & (cv == C('path_cool', 1)) & (damp > 0.8)
            cv[tracks] = C('path', 4)
            cv[worn] = C('path', 3)
            cv[worn & (damp > 0.35)] = C('path_cool', 3)
            cv[shade] = C('path_cool', 2)
            cv[lip & (damp <= 1.2)] = C('path_warm', 4)
        GD.sunken_edge(cv, net, turf0, np.random.default_rng(plan.get('seed', 7) + 45))
        keep_marks |= net | ndi.binary_dilation(net, iterations=6)
        pathm |= net
    for k, r in enumerate(plan.get('routes', []) if not hd else []):
        hw = r.get('width', 24) / 2 - (3 if r['kind'] == 'road' else 4)
        d = polyline_dist(r['points'])
        wob = noise(3.0, 60 + k, 1.4) + noise(1.0, 80 + k, 0.5)
        m = d < hw + wob
        src = dirt if r['kind'] == 'road' else track
        if hd:
            # density 3 (Matt, 26 Oct 10:19: paths on the soft grid): the edge smooth, stepping a
            # texel at a time, no teeth; inside calm, one body tone with a few large trodden and dry
            # patches and clods (the sheets' speckle read as blotches)
            m = SE.soft(m, smooth=0.6)
            fam_ = 'path' if r['kind'] == 'road' else 'path_warm'
            pt = noise(9.0, 140 + k)
            calm = np.where(pt > 0.9, 4, np.where(pt < -1.4, 2, 3))     # (few dark patches: shade must still show the clods)
            cv[m] = (FI[fam_] * 8 + calm)[m]
            # clods in a few drifts (gathered by a slow field), calm earth between them
            soil_texture_hd(cv, m & (d < hw + wob - 1.2) & (noise(7.0, 150 + k) > 0.1), rng, keep_marks, spacing=1.1, p=0.6)
        else:
            cv[m] = src[m]
        # ruts down a road: two worn lines a tone down
        if r['kind'] == 'road':
            for off in (-hw * 0.45, hw * 0.45):
                rut = (np.abs(d - abs(off)) < (0.45 if hd else 0.9)) & m & (noise(1.5, 90 + k) > -0.4)
                cv[rut] = step(cv[rut], -1)
        pathm |= m

    # --- places ------------------------------------------------------------------------------------
    # the paved square: rounded on the soft grid (cell 8 world px, corner radius one cell)
    pave = np.zeros((H, W), bool)
    for r in art.get('paving', []):
        x, y, w, h = r
        rad = 8.0
        cx_ = np.clip(WX, x + rad, x + w - rad)
        cy_ = np.clip(WY, y + rad, y + h - rad)
        pave |= rect_m(r) & ((WX - cx_) ** 2 + (WY - cy_) ** 2 <= rad * rad)
    if pave.any():
        # setts: small, irregular, worn; calm (few dark joints) so people and props read on top
        flags = np.full((H, W), C('stone_warm', 3), np.int32)
        y = 0
        while y < H:
            rh = q(rng.uniform(2.4, 3.2))
            x = -int(rng.integers(0, q(4)))
            while x < W:
                sw = q(rng.uniform(3.0, 5.6))
                fam = ('stone_warm', 'stone_warm', 'stone_warm', 'stone_cool')[int(rng.integers(0, 4))]
                t = int(rng.choice([4, 4, 4, 4, 4, 3, 5]))
                jx = int(rng.integers(0, 2))         # irregular joints: some setts butt tight
                # density 3: some setts sit a texel lower
                # and some butt tight on the row below, so no joint runs ruler-straight across the square
                jy = int(rng.random() < 0.3) if hd else 0
                jb = int(rng.random() < 0.5) if hd and not jy else 0
                V.blk(flags, x, y + jy, x + sw - jx, y + rh - 1 + jb, fam, t, cut=1, top=1, left=0, bot=0, right=0)
                if rng.random() < 0.06:
                    V.fill(flags, x + 2, y + 2, x + 4, y + 4, C(fam, max(2, t - 1)))   # a worn dip
                x += sw
            y += rh
        # the joints a calm mid tone (not a dark grid), darker only in a few soft patches
        jm = flags == C('stone_warm', 3)
        flags[jm & (noise(2.5, 36) > 1.8)] = C('stone_warm', 2)
        cv[pave] = flags[pave]
        # worn smooth where feet go: paler soft patches
        wear = pave & (noise(5.0, 33) > 0.8) & (cv % 8 == 4)
        cv[wear] = cv[wear] + 1
        # a ring of setts round the well, the same size, laid in circles inside a kerb
        for sr in art.get('setts', []):
            cx, cy, r0, r1 = sr
            spokes = [cx, cy] in art.get('setts_spokes', [])      # the shard lantern's ring, told from the well's
            disc = (((WX - cx) / r1) ** 2 + ((WY - cy) / (r1 * 0.86)) ** 2) < 1.0
            cv[disc] = C('stone_warm', 3)
            rr = r0
            if hd:
                # density 3: setts laid in true rings (each its own tone, lit on its north-west
                # edges, shaded on its south-east, calm joints between), on in under the well's foot
                ex_, ey_ = (WX - cx), (WY - cy) / 0.86
                rad_ = np.hypot(ex_, ey_)
                th_ = np.arctan2(ey_, ex_)
                inside = disc & (rad_ < r1 - 2.0)
                ring_w = 3.6 if spokes else 2.8
                ri = np.floor(rad_ / ring_w).astype(int)
                nring = np.maximum(3, (2 * math.pi * (ri + 0.5) * ring_w / 4.2).astype(int))
                off = (ri * 0.37) % 1.0
                if spokes:
                    # (13 Nov) older, larger flags in three wide rings, twelve to the inner ring and
                    # twenty-four beyond it, each ring breaking bond with the next (the well's are small
                    # setts in close rings). The first pass ran their joints out from the plinth like
                    # spokes in a cooler stone: bare, it read as a cut pie, darker than the well's ring
                    # over its south-east (audit of 13 Nov, G1), so the joints are staggered and the
                    # stone is the well's own
                    nring = np.where(ri < 2, 12, 24)
                    off = (ri * 0.5) % 1.0
                si = np.floor((th_ / (2 * math.pi) + 0.5) * nring + off).astype(int)
                key = ri * 1000 + si
                fr = rad_ / ring_w - ri
                fa = (th_ / (2 * math.pi) + 0.5) * nring + off - si
                joint = (fr < 0.16) | (fa * (2 * math.pi * rad_ / nring) * D < 1.0)
                hsh = (key * 2654435761) % 997
                tone = np.where(hsh % 5 == 0, 3, np.where(hsh % 7 == 0, 5, 4))
                famk = np.where(hsh % 3 == 0, FI['stone'], FI['stone_warm'])
                # lit north-west edge of each sett, shaded south-east
                lit_e = (fr > 0.75) & (np.cos(th_ - 3.93) > 0.3) | (fa > 0.8) & (np.sin(th_) < 0)
                dark_e = (fr < (0.22 if spokes else 0.32)) & (np.cos(th_ - 0.785) > 0.3)   # (a wide ring's shade no wider)
                tone = np.clip(tone + lit_e.astype(int) - dark_e.astype(int), 2, 5)
                codes_ = famk * 8 + tone
                sel = inside & ~joint
                cv[sel] = codes_[sel]
                cv[inside & joint] = C('stone_warm', 2)
                rr = r1          # (the rings are laid)
            while rr < r1 - 2.5:
                n = max(8, int(2 * math.pi * rr / 4.4))
                ph = rng.uniform(0, 1)
                for k in range(n):
                    a0 = 2 * math.pi * (k + ph) / n
                    sx, sy = cx + math.cos(a0) * rr, cy + math.sin(a0) * rr * 0.86
                    V.blk(cv, q(sx - 1.9), q(sy - 1.2), q(sx + 1.9), q(sy + 1.2),
                          ('stone_warm', 'stone')[k % 2], int(rng.choice([3, 4, 4])), cut=1, top=1, left=0, bot=0, right=0)
                rr += 2.8
            kerb_r = disc & ~((((WX - cx) / (r1 - 2.0)) ** 2 + ((WY - cy) / ((r1 - 2.0) * 0.86)) ** 2) < 1.0)
            cv[kerb_r] = C('stone_warm', 4)
            cv[kerb_r & (WY > cy + 3)] = C('stone_warm', 3)
            if hd:
                # density 3: the kerb laid in curved blocks: a joint every 5 world px round it, each
                # block lit on its north-west and a tone down to its south-east end
                thk = np.arctan2((WY - cy) / 0.86, WX - cx)
                nb = max(8, int(2 * math.pi * r1 / 5.0))
                fa = (thk / (2 * math.pi) + 0.5) * nb
                fr_ = fa - np.floor(fa)
                cv[kerb_r & (fr_ * (2 * math.pi * r1 / nb) * D < 1.0)] = C('stone', 2)
                sel = kerb_r & (fr_ > 0.7) & (cv % 8 > 2)
                cv[sel] = cv[sel] - 1
                sel = kerb_r & (fr_ > 0.1) & (fr_ < 0.3) & (cv % 8 < 5) & (WY < cy)
                cv[sel] = cv[sel] + 1
            rim_in = kerb_r & ~ndi.binary_erosion(disc, iterations=q(2.0) + 1)
            outer_line = disc & ~ndi.binary_erosion(disc, iterations=1)
            cv[outer_line] = C('stone', 2)
        # the kerb: a course of long edging stones round the square, lit on top, a dark front on the
        # south side, broken where a road comes in; grass creeping over it, worn spots outside
        edge_d = ndi.distance_transform_edt(pave) / D
        out_d = ndi.distance_transform_edt(~pave) / D
        kerb = pave & (edge_d < 3.4) & ~ndi.binary_dilation(pathm, iterations=q(2))
        gy, gx = np.gradient(edge_d)
        vertical = np.abs(gx) > np.abs(gy)
        kh = np.full((H, W), C('stone', 2), np.int32)
        kv = np.full((H, W), C('stone', 2), np.int32)
        x = 0
        while x < W:
            L_ = q(rng.uniform(6, 10))
            V.blk(kh, x, 0, x + L_ - 1, H, 'stone_warm', int(rng.choice([4, 4, 3])), cut=0, top=0, left=1, bot=0, right=-1)
            x += L_
        y = 0
        while y < H:
            L_ = q(rng.uniform(6, 10))
            V.blk(kv, 0, y, W, y + L_ - 1, 'stone_warm', int(rng.choice([4, 4, 3])), cut=0, top=1, left=0, bot=-1, right=0)
            y += L_
        kcode = np.where(vertical, kv, kh)
        cv[kerb] = kcode[kerb]
        inner = kerb & (edge_d >= 3.4 - 1.0 / D)
        cv[inner] = C('stone', 2)                              # the joint between kerb and setts
        south = kerb & (gy < -0.2) & (edge_d < 1.0)
        cv[south] = C('stone', 2)                              # the kerb's dark front
        # outside: a contact line on the lawn, grass tufts over the kerb, worn earth here and there
        contact = (out_d > 0) & (out_d < 1.4) & ~pathm
        cv[contact] = step(cv[contact], -2)
        tuft = pave & (edge_d < 4.5) & (noise(1.1, 37) > 0.85) & ~ndi.binary_dilation(pathm, iterations=q(2))
        cv[tuft] = C('grass', 3)
        cv[tuft & (noise(0.7, 38) > 0.5)] = C('grass_cool', 2)
        cv[tuft & (noise(0.7, 40) > 1.0)] = C('grass', 4)
        worn = (out_d > 0) & (out_d < 3.5) & (noise(2.0, 39) > 1.3) & ~pathm
        if hd:
            worn = SE.soft(worn) & (out_d > 0) & ~pathm
        cv[worn] = C('path_warm', 4)
        cv[worn & (out_d > 2.5)] = C('grass_warm', 3)

    # puddles left by the storm: at density 3 they are drawn later, in the broken stage only, as
    # shallow water lying in sunken setts (Matt, 26 Oct 23:09: "random holes with water")
    for k_, (px, py, prx, pry) in enumerate(art.get('puddles', []) if not hd else []):
        e = ((WX - px) / prx) ** 2 + ((WY - py) / pry) ** 2 + noise(1.2, 120 + k_, 0.12)
        m = e < 1.0
        if hd:
            m = SE.soft(m, smooth=0.4, min_area=1.0)
        cv[m] = C('water', 2)
        cv[m & (WY > py)] = C('water', 3)
        cv[m & (e < 0.35) & (WX < px)] = C('sky', 4)
        north = m & ~np.roll(m, q(1.2), axis=0)
        cv[north] = C('water_cool', 1)
        wet = (e >= 1.0) & (e < 1.5) & ~m
        cv[wet] = step(cv[wet], -1)

    for pl in plan.get('places', []):
        x, y, w, h = pl['rect']
        if pl['kind'] == 'crater' and hd:
            cx, cy, rx, ry = x + w / 2, y + h / 2, w / 2, h / 2
            crater_hd(cv, WX, WY, cx, cy, rx, ry, rng, noise, keep_marks)
        elif pl['kind'] == 'crater':
            cx, cy, rx, ry = x + w / 2, y + h / 2, w / 2, h / 2
            e = np.sqrt(((WX - cx) / rx) ** 2 + ((WY - cy) / ry) ** 2)
            wob = noise(1.6, 41, 0.07)
            scorch = (e < 1.55 + wob * 3) & (e >= 1.0 + wob)
            cv[scorch & (noise(1.0, 42) > -0.2)] = C('earth', 2)
            cv[scorch & (noise(1.0, 43) > 0.6)] = C('earth_cool', 1)
            rim = (e < 1.0 + wob) & (e >= 0.72 + wob)
            north = WY < cy
            cv[rim & north] = C('earth', 4)
            cv[rim & ~north] = C('earth', 3)
            cv[rim & (WX > cx + rx * 0.3)] = C('earth', 2)
            pit = e < 0.72 + wob
            cv[pit] = C('earth_cool', 1)
            cv[pit & (WY < cy - ry * 0.2)] = C('earth_cool', 0)   # the north wall in shade
            cv[(e < 0.35) & pit] = C('earth', 1)
            for _ in range(14):
                a_ = rng.uniform(0, 2 * math.pi)
                rr = rng.uniform(1.15, 1.9)
                sx, sy = cx + math.cos(a_) * rx * rr, cy + math.sin(a_) * ry * rr
                V.blk(cv, q(sx), q(sy), q(sx) + q(rng.uniform(2, 4)), q(sy) + q(rng.uniform(1.6, 2.6)),
                      ('crag', 'crag_warm', 'stone')[int(rng.integers(0, 3))], int(rng.choice([2, 3])), cut=1)
        elif pl['kind'] == 'lot':
            pass

    for k_, lot in enumerate(plan.get('lots', [])):
        x, y, w, h = lot['rect']
        # the burnt ground: ash and soot in soft clusters, its edge frayed into the lawn
        e = np.maximum(np.abs(WX - (x + w / 2)) / (w / 2), np.abs(WY - (y + h / 2)) / (h / 2))
        m = e < 1.0 + noise(1.6, 70 + k_, 0.08)
        if hd:
            m = SE.soft(m, smooth=0.6)
        cv[m] = C('earth', 2)
        cv[m & (noise(1.8, 71 + k_) > 0.1)] = C('earth_cool', 2)
        cv[m & (noise(2.2, 72 + k_) > 0.7)] = C('earth_cool', 1)
        if hd:
            cv[m & (e > 0.82) & SE.soft(noise(1.4, 75 + k_) > 0.4)] = C('grass_cool', 2)
        else:
            cv[m & (e > 0.82) & (noise(1.0, 75 + k_) > 0.4)] = C('grass_cool', 2)
        if hd:
            soil_texture_hd(cv, m & (e <= 0.82), rng, keep_marks, spacing=0.8, p=0.85)
        # the old footings: a course of stones round where the walls stood, broken in places
        tmp = np.full((H, W), -1, np.int32)
        V.rubble(tmp, q(x + 4), q(y + 4), q(x + w - 4), q(y + h - 4), rng, base=3, course=(3, 3.6), length=(4, 7), moss=0.3)
        ring = rect_m([x + 4, y + 4, w - 8, h - 8]) & ~rect_m([x + 8, y + 8, w - 16, h - 16])
        keep = ring & (noise(2.6, 73 + k_) > -0.6) & (tmp >= 0)
        cv[keep] = tmp[keep]
        # a chimney's stump in one corner, charred beams fallen across the floor
        V.rubble(cv, q(x + w - 18), q(y + 6), q(x + w - 6), q(y + 16), rng, base=3, course=(2.6, 3), length=(3, 5), moss=0)
        for k in range(3):
            x0, y0 = q(x + rng.uniform(10, w - 26)), q(y + rng.uniform(14, h - 10))
            V.bar(cv, x0, y0, x0 + q(rng.uniform(14, 22)), y0 + q(rng.uniform(-6, 6)), q(1.4), 'timber_cool', 1)
        for k in range(5):
            sx, sy = q(x + rng.uniform(10, w - 10)), q(y + rng.uniform(10, h - 8))
            V.blk(cv, sx, sy, sx + q(rng.uniform(2.5, 4)), sy + q(rng.uniform(1.6, 2.6)), 'stone', int(rng.choice([2, 3])), cut=1)

    # --- retaining walls (faces) and the gate stair ---------------------------------------------------
    stairs = plan.get('stairs', [])
    for f in art.get('walls', []):
        x, y, w, h = f
        x0, y0, x1, y1 = q(x), q(y), q(x + w), q(y + h)
        tmp = np.full((H, W), -1, np.int32)
        V.rubble(tmp, x0, y0, x1, y1, rng, base=3, course=(3.0, 4.6), length=(5, 11), moss=0.3)
        # the shade under the lip
        tmp[y0:y0 + q(2.2), x0:x1] = step(tmp[y0:y0 + q(2.2), x0:x1], -1)
        cut = np.zeros((H, W), bool)
        for st in stairs:
            sx, sy = st['at']
            if not y - 12 <= sy <= y + h + 12:
                continue        # a stair cuts only the wall it climbs (the green wall's two, 1 Dec)
            sw = st.get('width', 40)
            cut |= rect_m([sx - sw / 2, y - 1, sw, h + 2])
        sel = (tmp >= 0) & ~cut
        cv[sel] = tmp[sel]
        # the lip: the lawn above ends in a darker row, tufts hang over the top course
        lip = rect_m([x, y - 1.0, w, 1.0]) & ~cut
        cv[lip] = step(cv[lip], -1)
        for k in range(int(w / 9)):
            tx = x + rng.uniform(0, w)
            if cut[min(H - 1, y0), min(W - 1, q(tx))]:
                continue
            tw, th = rng.uniform(3, 6), rng.uniform(1.6, 3.2)
            m = V.ellipse_mask((H, W), q(tx), y0, q(tw / 2), q(th))
            m &= (WY >= y - 1.5)
            cv[m] = C('grass', 3)
            cv[m & (WY >= y + th * 0.4)] = C('grass_cool', 2)
        # the foot: a damp dark band on the ground below, pebbles and weeds over it
        foot = rect_m([x, y + h, w, 2.6]) & ~cut
        cv[foot] = step(cv[foot], -1)
        foot2 = rect_m([x, y + h, w, 1.0]) & ~cut
        if hd:      # the damp line at the foot follows the stones: broken, a texel up or down
            foot2 = (rect_m([x, y + h - 0.34, w, 1.0]) | rect_m([x, y + h + 0.34, w, 1.0])) & ~cut & \
                np.where(noise(1.2, 93) > 0, rect_m([x, y + h, w, 1.0]), rect_m([x, y + h + 0.34, w, 0.67])) & \
                (noise(0.7, 91) > -0.8)
        cv[foot2] = step(cv[foot2], -1)
        for k in range(int(w / 14)):
            px = x + rng.uniform(0, w)
            if cut[min(H - 1, y1 + 2), min(W - 1, q(px))]:
                continue
            V.blk(cv, q(px), y1 + q(0.5), q(px) + q(rng.uniform(2, 3.5)), y1 + q(2.2), 'stone', 3, cut=1)
    for st in stairs:
        sx, sy = st['at']
        sw = st.get('width', 40)
        # the walls it climbs: those at its own height (a wall higher up the same column is another level)
        wall = [f for f in art.get('walls', []) if abs(f[1] - sy) < 12]
        y0w = min(f[1] for f in wall) if wall else sy - 6
        y1w = max(f[1] + f[3] for f in wall) if wall else sy + 6
        x0, x1 = q(sx - sw / 2), q(sx + sw / 2)
        n = st.get('steps', 3)
        top = q(y0w) - q(3)
        bot = q(y1w) + q(1)
        hstep = (bot - top) / n
        for k in range(n):
            ya = int(top + k * hstep)
            yb = int(top + (k + 1) * hstep)
            tread = max(3, int(hstep * 0.45))
            xx = x0 + q(3)
            while xx < x1 - q(3):
                L_ = q(rng.uniform(8, 13))
                xe = min(xx + L_, x1 - q(3))
                V.blk(cv, xx, ya, xe - 1, ya + tread, ('stone_warm', 'stone')[k % 2], 4, cut=1)
                V.blk(cv, xx, ya + tread, xe - 1, yb, 'stone', 2, cut=0, top=0)
                xx = xe
        for (cx0, cx1, t) in ((x0, x0 + q(3.5), 3), (x1 - q(3.5), x1, 2)):
            V.rubble(cv, cx0, top - q(2), cx1, bot, rng, base=t, course=(2.6, 3.2), length=(3, 4), moss=0.2)
            V.blk(cv, cx0 - 1, top - q(3.5), cx1 + 1, top - q(1.5), 'stone_warm', 4, cut=1)
        # the path meets the stair head and foot
        pathm |= rect_m([sx - sw / 2 + 3, y0w - 6, sw - 6, y1w - y0w + 12])

    # --- objects ---------------------------------------------------------------------------------------
    objects = []      # dicts: id, png, foot (texels), anchor, if, solid (world rect), sort, kind, layer
    pics = {}

    def add_pic(name, img):
        pics[name] = img
        return name

    def cond_of(item):
        return item.get('if')

    looks = art.get('looks', {})
    built_of = {}
    for b in plan.get('buildings', []):
        look = dict(looks.get(b['id'], {}))
        x, y, w, h = b['rect']
        look.setdefault('w', w)
        look.setdefault('depth', h)
        built = V.building(look, seed=look.get('seed', sum(map(ord, b['id']))), hd=PROP_HD)
        foot = (q(x + w / 2), q(y + h))
        built_of[b['id']] = (built, foot)
        objects.append(dict(id=b['id'], kind='building', png=add_pic(b['id'], built.base.rgba()),
                            foot=foot, anchor=(built.base.ax, built.base.ay), alpha=built.base.alpha(),
                            solid=[x, y, w, h], cond=None, static=True, cast=built.info.get('cast'),
                            pots=built.info.get('pots')))
        if built.damage is not None:
            dcond = {'not_restored': [b['restore']]} if b.get('restore') else None
            objects.append(dict(id=b['id'] + '_damage', kind='damage', png=add_pic(b['id'] + '_damage', built.damage.rgba()),
                                foot=(foot[0], foot[1] + 1), anchor=(built.damage.ax, built.damage.ay + 1),
                                alpha=built.damage.alpha(), solid=None, cond=dcond, static=False, of=b['id']))
        if look.get('cupola'):
            # a cupola on the ridge in two states, empty until its restore and with its bell after (Matt,
            # 13 Nov, decision (d): the bell tower's cupola drawn, so paying changes the square; belfry.py).
            # Drawn in the building's frame over its damage overlay, the pictures stand on the building's
            # foot three texels in front of it, so they sort with the building and over its overlay.
            # Its cast shadow on the roof is a third picture, the same for both, one texel under them.
            from scripts.art.native import belfry as BF
            cup = look['cupola']
            rid = cup['restore']

            def on_roof(pic, lift):
                ys_, xs_ = np.nonzero(pic.a >= 0)
                cx0, cy0, cx1, cy1 = xs_.min(), ys_.min(), xs_.max() + 1, ys_.max() + 1
                crop = V.Pic(cx1 - cx0, cy1 - cy0, built.base.ax - cx0, built.base.ay + BF.PAD - cy0 + lift)
                crop.a = pic.a[cy0:cy1, cx0:cx1].copy()
                return crop
            for hung, cid, ccond in ((False, cup.get('empty', 'cupola_empty'), {'not_restored': [rid]}),
                                     (True, cup.get('hung', 'cupola_hung'), {'restored': [rid]})):
                pic, shadow, _g = BF.cupola(built.base.a, built.damage.a if built.damage is not None else None, built.info,
                                            look['depth'], cup, hung, seed=sum(map(ord, b['id'])) + 7)
                crop = on_roof(pic, 3)
                objects.append(dict(id=cid, kind='cupola', png=add_pic(cid, crop.rgba()), foot=(foot[0], foot[1] + 3),
                                    anchor=(crop.ax, crop.ay), alpha=crop.alpha(), solid=None, cond=ccond, static=False,
                                    of=b['id']))
            # (the two states share their outline: the storm's marks lie inside it, so one shadow serves both)
            if not np.array_equal(pics[cup.get('empty', 'cupola_empty')].getchannel('A'), pics[cup.get('hung', 'cupola_hung')].getchannel('A')):
                raise ValueError('the two cupolas must share their outline (belfry.cupola)')
            sid = cup.get('shadow', 'cupola_shadow')
            crop = on_roof(shadow, 2)
            objects.append(dict(id=sid, kind='cupola', png=add_pic(sid, crop.rgba()), foot=(foot[0], foot[1] + 2),
                                anchor=(crop.ax, crop.ay), alpha=crop.alpha(), solid=None, cond=None, static=False,
                                of=b['id']))

    def inside_building(r):
        x, y, w, h = r
        for b in plan.get('buildings', []):
            bx_, by_, bw_, bh_ = b['rect']
            if bx_ <= x and x + w <= bx_ + bw_ and by_ <= y and y + h <= by_ + bh_ + 2:
                return b
        return None

    PROP_KIND = {'rubble': 'rubble', 'well': 'well', 'glow': 'glow', 'anvil': 'anvil', 'smoke': 'smoke', 'stall': 'stall'}
    for p in plan.get('props', []):
        x, y, w, h = p['rect']
        kind = p['kind']
        if p['id'] == 'well_choked':
            kind = 'well_choked'
        if kind == 'lantern':
            kind = 'lantern_lit' if 'lit' in p['id'] else 'lantern'
        if kind == 'beds':
            kind = 'beds_dug' if 'dug' in p['id'] else 'beds'
        host = inside_building(p['rect'])
        entry = dict(id=p['id'], kind=kind, cond=cond_of(p), solid=[x, y, w, h] if p.get('solid') else None,
                     static=not cond_of(p))
        if p.get('after_lawn'):
            # placed after the lawn was laid (the plan says why): the lawn's scatter is laid without it, so
            # adding it moves nothing on the ground; its own shadow is a picture of its own (a prop that
            # comes and goes) or, standing for good, is laid on the ground with the other static shadows
            entry['after_lawn'] = True
        if kind == 'boards' and host is not None:
            entry.update(png=None)          # drawn in the building's damage overlay
            objects.append(entry)
            continue
        pic = V.prop(kind, w, h, seed=sum(map(ord, p['id'])), hd=PROP_HD)
        foot = (q(x + w / 2), q(y + h))
        if host is not None and kind == 'glow':
            # the fire burns inside the forge's mouth: sort it just in front of the building
            hx, hy, hw_, hh_ = host['rect']
            foot = (q(x + w / 2), q(hy + hh_) + 2)
            entry['lift'] = q(hy + hh_) + 2 - q(y + h)
        entry.update(png=add_pic(p['id'], pic.rgba()), foot=foot, anchor=(pic.ax, pic.ay), alpha=pic.alpha())
        objects.append(entry)

    THING_KIND = {'notice_board': 'notice_board', 'waystone': 'waystone'}
    for t in plan.get('things', []):
        if t['speaker'] in THING_KIND:
            pic = V.prop(THING_KIND[t['speaker']], 10, 6, seed=5, hd=PROP_HD)
            x, y = t['at']
            objects.append(dict(id=t['id'], kind=t['speaker'], png=add_pic(t['id'], pic.rgba()), foot=(q(x), q(y)),
                                anchor=(pic.ax, pic.ay), alpha=pic.alpha(), cond=cond_of(t), solid=None, static=not cond_of(t)))

    tree_ex = dict(oak=dict(w=65, h=78, tw=11, ch=50), tree=dict(w=46, h=60, tw=8, ch=38))
    for k, dr in enumerate(art.get('dressing', [])):
        kind = dr['kind']
        x, y = dr['at']
        seed = dr.get('seed', 100 + k)
        extra = {}
        if kind in ('oak', 'bush'):
            master = 'zones_props_oak.png' if kind == 'oak' else 'zones_props_bush.png'
            img, anc, a = CO.sprite_for(kind, master, D, seed, tree_ex.get(kind, {}))
            solid = [x - 4, y - 3, 8, 4] if kind == 'oak' else ([x - 8, y - 5, 16, 6] if dr.get('solid', True) else None)
            if dr.get('sprite'):
                # (the fix queue, 10 Nov) the approved woodland picture in place of the kit's old
                # foliage, copied as it is; the old picture stays only as what the lawn was laid
                # with, so the lawn's scatter is re-laid round the swap alone (as for a redrawn house;
                # a tree that moved, `lawn_at`, round where it stood and where it stands)
                if dr['sprite'] not in APPROVED:
                    raise KeyError(f"{dr['sprite']}: not an approved picture (town.APPROVED)")
                src = approved_path(dr['sprite'])
                new = Image.open(src).convert('RGBA')
                na = np.asarray(new)[..., 3] > 0
                extra = dict(legacy=(img, anc, a), copy_from=src)
                if dr.get('lawn_at'):
                    # a tree moved with its swap (10 Nov): the lawn was laid with it where it stood
                    extra['legacy_foot'] = (q(dr['lawn_at'][0]), q(dr['lawn_at'][1]))
                if APPROVED[dr['sprite']]:
                    extra['tree_ex'] = dict(w=Image.open(os.path.join(ROOT, 'art', 'masters', APPROVED[dr['sprite']])).width)
                else:
                    extra['shrub'] = True
                img, anc, a = new, (new.width / 2.0, float(new.height)), na
        elif kind == 'kit_lantern':
            img, anc, a = CO.sprite_for('lantern', None, D, seed, {})
            solid = [x - 2, y - 2, 4, 3]
        elif kind == 'boulder':
            img, anc, a = CO.sprite_for('boulder', None, D, seed, {})
            solid = [x - 6, y - 4, 12, 5]
        else:
            w, h = dr.get('size', [12, 8])
            pic = V.prop(kind, w, h, seed=seed, hd=PROP_HD)
            img, anc, a = pic.rgba(), (pic.ax, pic.ay), pic.alpha()
            solid = [x - w / 2, y - h, w, h] if dr.get('solid', True) else None
        did = dr.get('id', f'{kind}_{k}')
        objects.append(dict(id=did, kind=kind, png=add_pic(did, img), foot=(q(x), q(y)), anchor=anc, alpha=a,
                            cond=dr.get('if'), solid=solid, static=not dr.get('if'), **extra))
        if hd and kind in LAWN_AS_BEFORE:
            # the lawn's scatter is laid with the prop as it stood before its redraw, so redrawing it
            # moves no ground away from it (XR3-G1): its own cast is laid from the new picture
            old = V.PROPS[kind](w, h, seed)
            objects[-1]['lawn_as'] = (old.rgba(), (old.ax, old.ay), old.alpha())

    # --- static cast shadows into the ground, then tidy ---------------------------------------------
    kx, ky = CO.SHADOW
    rim = max(2, q(2))
    def shade_masks(o, lawn=False):
        if hd and not lawn and o['kind'] in PROP_SOLIDS:
            # (the fix queue: their shadows follow the props' volumes and feet, eastward-edges 7) the
            # prop as solids standing on its foot, each thrown east and down by the one projection and
            # filled as its hull: a round drum's shadow starts at its round foot, never at a sprite's
            # lowest row; the rim one tone, the core two, a contact ellipse under the foot
            m = prop_shadow(PROP_SOLIDS[o['kind']], o['foot'], D, W, H, kx, ky)
            contact = CO.foot_shadow(pics[o['png']], o['anchor'], W, H, o['foot'], D)
            return m, ndi.binary_erosion(m, iterations=rim), contact
        if o.get('cast') is not None:
            # a house: its volume's shadow (volume.house_cast, eastward-edges 11.6), a column east
            # of it shaped by its roof and stacks, at the measured depth: its outer band one tone,
            # then two, its core three (the third step is laid by the loop below)
            lv = VO.cast_at(*o['cast'], o['foot'], W, H)
            return lv > 0, lv > 1, CO.foot_shadow(pics[o['png']], o['anchor'], W, H, o['foot'], D)
        if hd and o['kind'] == 'oak' and not o.get('oak_legacy'):
            # (SUN2 round 2; detail and logic audits of #547, F1 and 1) an oak's shade thrown by the one
            # sun from its own picture, as the kit's trees are (kit/props.crown_levels): a contact pad
            # under the trunk's base, the trunk's run along the ray, the crown's silhouette projected,
            # nothing west of the trunk; its length grows with the tree's height. The rim one step
            # down, the rest two; the pad is its contact
            from scripts.art.kit.props import crown_levels
            lv_, ox_, oy_ = crown_levels(np.asarray(pics[o['png']].convert('RGBA')), o['anchor'])
            lv = VO.cast_at(lv_, ox_, oy_, o['foot'], W, H)
            return lv > 0, lv > 1, np.zeros((H, W), bool)
        if hd and o['kind'] == 'oak':
            # the shade the lawn was laid with (`oak_legacy`, the lawn's first drawing only): under the
            # crown as the woodland's (scalloped, sun flecks), from the trunk's foot east
            from scripts.art.native import screen as SN
            m = SN.tree_shadow_hd(o['foot'][0] / D, o['foot'][1] / D, o.get('tree_ex', tree_ex['oak']), W, H)
        elif hd and o['kind'] == 'waystone':
            # (Matt, 26 Oct 23:09: the waystone's shadow a hard diagonal wedge) a short soft shade
            # thrown east and a little down from its foot, an ellipse as wide as the stone
            fx_, fy_ = o['foot']
            wd_ = max(8, int((np.asarray(o['alpha']).any(0)).sum()))
            m = ((XX - fx_ - wd_ * 0.45) / (wd_ * 0.9)) ** 2 + ((YY - fy_ + 2) / (wd_ * 0.32)) ** 2 <= 1.0
        elif hd and o['kind'] == 'bell':
            # the bell on its side (eastward-edges 7.2): its cast east and down by the one sun from every
            # texel at its height, the outer 2 texels one tone down and the core two, and a contact
            # ellipse under the lip where it rests
            # it lies on its side, so its footprint is its silhouette's lower half on the setts, and the
            # cast is that footprint carried east and down for 0.6 of its height
            al = np.asarray(o['alpha'])
            ys_, xs_ = np.nonzero(al)
            low = al & (np.arange(al.shape[0])[:, None] >= (ys_.min() + ys_.max()) / 2.0)
            X0, Y0 = int(o['foot'][0] - o['anchor'][0]), int(o['foot'][1] - o['anchor'][1])
            m = np.zeros((H, W), bool)
            ly, lx = np.nonzero(low)
            for h_ in range(0, int(0.6 * (ys_.max() - ys_.min())) + 1):     # reaching about 0.6 of its height
                gx_ = lx + X0 + int(round(kx * h_))
                gy_ = ly + Y0 + 2 + int(round(ky * h_))
                ok_ = (gx_ >= 0) & (gx_ < W) & (gy_ >= 0) & (gy_ < H)
                m[gy_[ok_], gx_[ok_]] = True
            m = ndi.binary_closing(m, iterations=2)
            contact = CO.foot_shadow(pics[o['png']], o['anchor'], W, H, o['foot'], D)
            return m, ndi.binary_erosion(m, iterations=2), contact
        else:
            m = CO.shadow_mask(o['alpha'], o['anchor'], D, W, H, o['foot'], kx, ky)
            if hd and o.get('shrub'):
                # a woodland shrub's cast as the woodland lays it: its body under the mass's base
                from scripts.art.native import screen as SN
                m = SN.shrub_cast(m, o['alpha'], o['anchor'], o['foot'], W, H)
        contact = CO.foot_shadow(pics[o['png']], o['anchor'], W, H, o['foot'], D)
        return m, ndi.binary_erosion(m, iterations=rim), contact

    NOSHADE = ('glow', 'smoke', 'damage', 'debris', 'window_boards', 'cupola')
    if hd:
        shade = np.zeros((H, W), bool)
        foots = []
        # The lawn's scatter (blade marks, tufts, flowers, clods) is drawn from one random sequence
        # that the shade steers, so redrawing a building would reshuffle the whole lawn, which is
        # the terrain lead's. So the scatter is drawn twice from the same state: once with the
        # buildings' shade as their density-2 drawing throws it (the lawn as it stands), once with
        # their shade as drawn now; the second is kept only round the buildings (their footprints,
        # sprites and shadows, either drawing), the first everywhere else.
        legacy = []
        for b in plan.get('buildings', []):
            look = dict(looks.get(b['id'], {}))
            x, y, w, h = b['rect']
            look.setdefault('w', w)
            look.setdefault('depth', h)
            # `lawn_as`: what the silhouette was when the lawn was laid (a taller wall, a moved stack)
            look.update(look.pop('lawn_as', {}))
            old = V.building(look, seed=look.get('seed', sum(map(ord, b['id']))), hd=False).base
            legacy.append((b['id'], old))
        olds = {bid: pic for bid, pic in legacy}

        def lawn_inputs(objs):
            sh = np.zeros((H, W), bool)
            ft = []
            near = np.zeros((H, W), bool)
            for o in objs:
                if o.get('png') is None or o['kind'] in NOSHADE or o.get('after_lawn'):
                    continue
                if o.get('lawn_as') is not None:
                    img_, anc_, al_ = o['lawn_as']
                    pics['__lawn_as'] = img_
                    o = dict(o, png='__lawn_as', anchor=anc_, alpha=al_)
                m, _core, contact = shade_masks(o, lawn=True)
                sh |= m | contact
                ft.append((o['foot'][0] / D, o['foot'][1] / D, o['kind']))
                if o['kind'] == 'building' or o.get('swap'):
                    near |= m | contact
                    ah, aw = o['alpha'].shape
                    X0, Y0 = int(o['foot'][0] - o['anchor'][0]), int(o['foot'][1] - o['anchor'][1])
                    near[max(0, Y0):max(0, Y0 + ah), max(0, X0):max(0, X0 + aw)] = True
            return sh, ft, near

        objs_old = []
        for o in objects:
            if o['kind'] == 'building' and o['id'] in olds:
                pic = olds[o['id']]
                key = '__legacy_' + o['id']
                pics[key] = pic.rgba()
                o = dict(o, png=key, alpha=pic.alpha(), anchor=(pic.ax, pic.ay), cast=None)
            elif o.get('legacy') is not None:
                # a dressing swapped for an approved picture: the lawn as its old foliage laid it
                img_, anc_, al_ = o['legacy']
                key = '__legacy_' + o['id']
                pics[key] = img_
                o = {k_: v_ for k_, v_ in o.items() if k_ not in ('tree_ex', 'shrub')}
                o.update(png=key, alpha=al_, anchor=anc_, swap=True, foot=o.get('legacy_foot') or o['foot'])
            if o['kind'] == 'oak':
                # the lawn as it stands was laid with the oaks' old pool shade; their shade by the sun
                # is the second drawing's, kept round them (`swap`, as for a redrawn house)
                o = dict(o, oak_legacy=True)
            objs_old.append(o)
        shade_old, foots_old, near_old = lawn_inputs(objs_old)
        shade, foots, near_new = lawn_inputs([dict(o, swap=True) if o.get('legacy') is not None else o for o in objects])
        for k in [k for k in pics if k.startswith('__legacy_') or k == '__lawn_as']:
            del pics[k]
        rng_new = np.random.default_rng()
        rng_new.bit_generator.state = rng.bit_generator.state
        cv_new = cv.copy()
        drawn = lawn_detail_hd(cv, pathm | pave, shade_old, foots_old, rng, noise, soft=True)
        # in shade the trodden earth shows its clods closer (the shade keeps them, two tones down)
        SE.soil_marks(cv, pathm & ndi.binary_erosion(shade_old, iterations=2), rng, drawn, spacing=0.7, p=0.9)
        drawn_new = lawn_detail_hd(cv_new, pathm | pave, shade, foots, rng_new, noise, soft=True)
        # (SUN2 round 2, detail audit of #547 F2) the clods only on earth that shows: the roads run on
        # under the square's setts, and clods drawn there stepped sett texels into lone dark specks
        # where a new shadow crosses the seam (the first drawing keeps its marks as they lie)
        SE.soil_marks(cv_new, pathm & ~pave & ndi.binary_erosion(shade, iterations=2), rng_new, drawn_new, spacing=0.7, p=0.9)
        local = ndi.binary_dilation(near_old | near_new, iterations=q(2))
        cv[local] = cv_new[local]
        drawn = np.where(local, drawn_new, drawn)
    else:
        drawn = np.zeros((H, W), bool)
    pre_shade, sun_m = cv.copy(), np.zeros((H, W), bool)
    for o in objects:
        if not o.get('static') or o.get('png') is None or o['kind'] in NOSHADE:
            continue
        m, core, contact = shade_masks(o)
        if hd and (o.get('cast') is not None or o['kind'] == 'oak'):
            sun_m |= m | contact
        cv[m] = step(cv[m], -1)
        cv[core] = step(cv[core], -1)
        cv[contact] = step(cv[contact], -1)
        if o.get('cast') is not None:
            deep = VO.cast_at(*o['cast'], o['foot'], W, H) > 2
            cv[deep] = step(cv[deep], -1)
    if hd:
        # the houses' and oaks' shadows by the one sun, where they overlap the props' too
        shade_by_colour(cv, pre_shade, sun_m)
    lone_fix(cv, keep=(cv % 8 >= 6) | drawn | keep_marks)        # (the blade marks are diagonal: they stay)
    # the brief repairs after a lost raid night (game/data/raids/<raid>.json `repairs` with a `picture`):
    # drawn here so they sit on this ground and on its buildings, after the lawn and the static shadows
    # (they move nothing that was laid before them), and written to kit.json's `repairs`, not `objects`:
    # world/raid_night.gd shows them (world/raid_repair.gd) while the save's raid keeps `repairs`
    repair_ids = set()
    for _f, raid in raids_on(plan['id']):
        for sp in raid.get('repairs', []):
            if not sp.get('picture'):
                continue
            name = os.path.splitext(os.path.basename(sp['picture']))[0]
            if sp['picture'] != f"res://zones/{plan['id']}/art/{name}.png":
                raise ValueError(f"{sp['id']}: its picture must be in this zone's art ({sp['picture']})")
            at = sp['at']
            foot = (q(at[0]), q(sp.get('foot', at[1])))
            seed = sum(map(ord, sp['id']))
            if sp['kind'] == 'boards':
                # nailed over a window of the building `over`: drawn in that building's own frame
                built, bfoot = built_of[sp['over']]
                bp = built.base
                bx0_, by0_ = bfoot[0] - bp.ax, bfoot[1] - bp.ay           # the building picture's top-left
                ax_, ay_ = q(at[0]) - bx0_, q(at[1]) - by0_
                box = [o_ for o_ in built.info['openings'] if o_[0] <= ax_ < o_[2] and o_[1] <= ay_ < o_[3]]
                if not box:
                    raise ValueError(f"{sp['id']}: {at} is on no opening of {sp['over']}")
                pic = V.p_window_boards_hd(bp.a, box[0], seed)
                ys_, xs_ = np.nonzero(pic.a >= 0)
                cx0, cy0, cx1, cy1 = xs_.min(), ys_.min(), xs_.max() + 1, ys_.max() + 1
                crop = V.Pic(cx1 - cx0, cy1 - cy0, foot[0] - (bx0_ + cx0), foot[1] - (by0_ + cy0))
                crop.a = pic.a[cy0:cy1, cx0:cx1].copy()
                pic, kind = crop, 'window_boards'
            elif sp['kind'] == 'cart':
                w_, h_ = sp['solid'][2], sp['solid'][3]
                pic, kind = V.prop('cart_wreck', w_, h_, seed=seed, hd=PROP_HD), 'cart_wreck'
            else:
                raise ValueError(f"{sp['id']}: no drawing for a repair of kind {sp['kind']!r}")
            # trimmed to what is drawn, its foot kept
            pic_full = pic
            ys_, xs_ = np.nonzero(pic.a >= 0)
            cx0, cy0, cx1, cy1 = xs_.min(), ys_.min(), xs_.max() + 1, ys_.max() + 1
            trim = V.Pic(cx1 - cx0, cy1 - cy0, pic.ax - cx0, pic.ay - cy0)
            trim.a = pic.a[cy0:cy1, cx0:cx1].copy()
            pic = trim
            # the contact shades the painter asks for under its loose things (rows in its own texels)
            contacts = [(x0_ - cx0, x1_ - cx0, y_ - cy0) for (x0_, x1_, y_) in getattr(pic_full, 'contacts', [])]
            objects.append(dict(id=name, kind=kind, png=add_pic(name, pic.rgba()), foot=foot, anchor=(pic.ax, pic.ay),
                                alpha=pic.alpha(), cond=None, solid=sp.get('solid'), static=False, repair=sp['id'],
                                contacts=contacts))
            repair_ids.add(name)

    # an object that comes and goes carries its cast and contact shadow in a picture of its own: the
    # ground under it stepped down, laid just above the ground in the same condition
    for o in list(objects):
        if o.get('static') or o.get('png') is None or o['kind'] in NOSHADE:
            continue
        m, core, contact = shade_masks(o)
        for (x0_, x1_, y_) in o.get('contacts', []):
            # a loose thing's own contact shade: two rows under it, on the ground
            X0_, Y0_ = int(o['foot'][0] - o['anchor'][0]), int(o['foot'][1] - o['anchor'][1])
            contact[max(0, Y0_ + y_):max(0, Y0_ + y_ + 2), max(0, X0_ + x0_):max(0, X0_ + x1_)] = True
        sm = m | contact
        if not sm.any():
            continue
        sc = cv.copy()
        sc[m] = step(sc[m], -1)
        sc[core] = step(sc[core], -1)
        sc[contact] = step(sc[contact], -1)
        ys, xs = np.nonzero(sm)
        bx0, by0, bx1, by1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
        crop = np.where(sm[by0:by1, bx0:bx1], sc[by0:by1, bx0:bx1], -1)
        name = o['id'] + '_shadow'
        pics[name] = Image.fromarray(to_rgba(crop), 'RGBA')
        objects.append(dict(id=name, kind='shadow', png=name, foot=(int(bx0), int(by0)), anchor=(0, 0), alpha=crop >= 0,
                            cond=o.get('cond'), solid=None, static=False, of=o['id']))
    if hd and art.get('puddles'):
        # puddles after the storm, the broken stage only (Matt, 26 Oct 23:09): at most two, shallow
        # water in a hollow of the setts, a picture laid on the ground until the forge is restored
        from scripts.art.native import softground as GD
        sc = cv.copy()
        changed = np.zeros((H, W), bool)
        for k_, (px, py, prx, pry) in enumerate(art['puddles'][:2]):
            changed |= setts_puddle(sc, q(px), q(py), q(prx * 1.5), q(pry * 1.9), seed=120 + k_)
        if changed.any():
            ys, xs = np.nonzero(changed)
            bx0, by0, bx1, by1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
            crop = np.where(changed[by0:by1, bx0:bx1], sc[by0:by1, bx0:bx1], -1)
            pics['square_puddles'] = Image.fromarray(to_rgba(crop), 'RGBA')
            objects.append(dict(id='square_puddles', kind='shadow', png='square_puddles', foot=(int(bx0), int(by0)),
                                anchor=(0, 0), alpha=crop >= 0, cond={'not_restored': ['forge']}, solid=None,
                                static=False))
    ground = Image.fromarray(to_rgba(cv), 'RGBA').convert('RGB')

    # --- write ---------------------------------------------------------------------------------------
    os.makedirs(out_dir, exist_ok=True)
    for f in os.listdir(out_dir):
        if f.endswith('.png') and f != 'ground.png' and f[:-4] not in pics:
            os.remove(os.path.join(out_dir, f))
    ground.save(os.path.join(out_dir, 'ground.png'), optimize=True)
    copies = {o['png']: o['copy_from'] for o in objects if o.get('copy_from')}
    for name, img in pics.items():
        if name in copies:
            shutil.copyfile(copies[name], os.path.join(out_dir, name + '.png'))
            continue
        img.save(os.path.join(out_dir, name + '.png'), optimize=True)
    doc = dict(zone=plan['id'], density=D, size=[W, H], inputs=plan.get('_inputs'),
               kit_drawn=sorted({o['png'] + '.png' for o in objects if o.get('png') and o['kind'] not in KIT_SPRITES + ('shadow',)}),
               objects=[])
    placed = [o for o in objects if o['id'] not in repair_ids and o.get('of') not in repair_ids]
    if repair_ids:
        # each repair's picture and its shadow's, placed from the repair's foot (texels): `offset` is the
        # picture's top-left from the foot, as for an object; `stands` how far it stands above its foot
        doc['repairs'] = []
        for o in objects:
            if o['id'] not in repair_ids:
                continue
            ys_ = np.nonzero(o['alpha'].any(1))[0]
            e = dict(id=o['repair'], kind=o['kind'], png=o['png'] + '.png', foot=[int(o['foot'][0]), int(o['foot'][1])],
                     offset=[-int(o['anchor'][0]), -int(o['anchor'][1])], stands=int(o['anchor'][1]) - int(ys_.min()),
                     solid=o.get('solid'))
            for s_ in objects:
                if s_['kind'] == 'shadow' and s_.get('of') == o['id']:
                    e['shadow'] = dict(png=s_['png'] + '.png', offset=[int(s_['foot'][0]) - e['foot'][0], int(s_['foot'][1]) - e['foot'][1]])
            doc['repairs'].append(e)
    for o in placed:
        e = dict(id=o['id'], kind=o['kind'], png=(o['png'] + '.png') if o.get('png') else None,
                 foot=[int(o['foot'][0]), int(o['foot'][1])] if o.get('png') else None,
                 offset=[-int(o['anchor'][0]), -int(o['anchor'][1]) - int(o.get('lift', 0))] if o.get('png') else None,
                 cond=o.get('cond'), solid=o.get('solid'))
        if o.get('of'):
            e['of'] = o['of']
        if o.get('pots'):
            # where a stack's smoke starts: the top middle of its pots, in the picture's texels
            e['pots'] = [[round(float(px), 1), int(py)] for (px, py) in o['pots']]
        doc['objects'].append(e)
    json.dump(doc, open(os.path.join(os.path.dirname(out_dir.rstrip('/')), 'kit.json'), 'w'), indent=1)

    if preview:
        os.makedirs(preview, exist_ok=True)
        for sid, state in stage_states(plan).items():
            img = ground.convert('RGBA')
            for o in sorted([o for o in placed if o.get('png')], key=lambda o: (o['kind'] != 'shadow', o['foot'][1], o['kind'] == 'damage')):
                if not holds(o.get('cond'), state):
                    continue
                pic = pics[o['png']]
                X = int(o['foot'][0] - o['anchor'][0])
                Y = int(o['foot'][1] - o['anchor'][1] - o.get('lift', 0))
                sx, sy = max(0, -X), max(0, -Y)
                img.alpha_composite(pic.crop((sx, sy, pic.width, pic.height)), (X + sx, Y + sy))
            img.convert('RGB').save(os.path.join(preview, f"{plan['id']}_{sid}.png"))
    return dict(zone=plan['id'], size=[W, H], objects=len(objects), pictures=len(pics))


def main(argv=None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--plan', required=True)
    ap.add_argument('--density', type=float, default=3.0)
    ap.add_argument('--out', required=True)
    ap.add_argument('--preview', default=None)
    a = ap.parse_args(argv)
    plan = json.load(open(a.plan))
    biome = load_biome(plan.get('art', {}).get('biome', 'meadow'))
    # the kit's painters size their sheets from a plan at import: the pilot's (the village paints
    # its own ground and only borrows the lawn and dirt fields, the foliage and the shadow rule)
    ctx.configure(a.density, biome, load_plan('pilot'))
    plan['_inputs'] = input_hash(os.path.abspath(a.plan), a.density)
    res = build(plan, a.out, a.preview)
    print(json.dumps(res))
    return 0


if __name__ == '__main__':
    sys.exit(main())
