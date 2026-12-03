"""Tests for the world editor's kit (docs/world-editor.md).

    python3 -m unittest scripts.art.kit.test_kit

The piece schema (valid pieces pass, each invalid fixture fails for its reason, the subset
validator agrees with `jsonschema` where installed), the kit's pictures are up to date with the
library, every fill tiles seamlessly, and every transition tile is canonical at its borders (so any
two tiles that share a border meet without a seam).
"""
from __future__ import annotations

import json
import os
import re
import unittest

import numpy as np

from scripts.art.kit import build as B
from scripts.art.kit import edges as E
from scripts.art.kit import schema as S

FIX = os.path.join(S.ROOT, 'game', 'kit', 'schema', 'invalid')


class Schema(unittest.TestCase):
    def test_library_valid(self):
        bad = {p: e for p, e in S.check().items() if e}
        self.assertEqual(bad, {})

    def test_invalid_fixtures_fail(self):
        schema = S.load_schema()
        files = sorted(f for f in os.listdir(FIX) if f.endswith('.json'))
        self.assertGreaterEqual(len(files), 5)
        for f in files:
            case = json.load(open(os.path.join(FIX, f)))
            errs = S.errors(case['piece'], schema) + S.semantic(case['piece'])
            self.assertTrue(any(case['expect'] in e for e in errs), '%s: %s not in %s' % (f, case['expect'], errs))

    def test_agrees_with_jsonschema(self):
        try:
            import jsonschema
        except ImportError:
            self.skipTest('jsonschema not installed')
        schema = S.load_schema()
        v = jsonschema.Draft202012Validator(schema)
        for p in S.piece_files():
            piece = json.load(open(p))
            self.assertEqual(bool(S.errors(piece, schema)), bool(list(v.iter_errors(piece))), p)
        for f in os.listdir(FIX):
            piece = json.load(open(os.path.join(FIX, f)))['piece']
            if json.load(open(os.path.join(FIX, f))).get('semantic'):
                continue
            self.assertEqual(bool(S.errors(piece, schema)), bool(list(v.iter_errors(piece))), f)


class Kit(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.kit = B.Kit()

    def test_built_and_current(self):
        self.assertEqual(B.build(check=True), 0)

    def test_fills_seamless(self):
        # across the wrap the fill changes no more than between neighbouring rows inside it
        for mid, f in self.kit.fills.items():
            self.assertEqual(f.shape, (self.kit.period, self.kit.period))
            across = np.mean(f[0] != f[-1]) + np.mean(f[:, 0] != f[:, -1])
            inside = np.mean(f[1] != f[0]) + np.mean(f[:, 1] != f[:, 0])
            self.assertLess(across, inside * 1.3, self.kit.names[mid])

    def test_tiles_canonical_at_borders(self):
        # within CALM texels of a border the coverage (upper or not) and the deltas depend only on
        # the border's side, which cells lie either side of it and the crossing's profile
        for tid, tiles in self.kit.over.items():
            seen = {}
            for idx, k, prof, v in E.layout(self.kit.variants):
                t = tiles[idx]
                q = [(k >> b) & 1 for b in range(4)]          # nw, ne, sw, se
                strips = {'n': (t[:E.CALM], (q[0], q[1])), 's': (t[-E.CALM:], (q[2], q[3])),
                          'w': (t[:, :E.CALM], (q[0], q[2])), 'e': (t[:, -E.CALM:], (q[1], q[3]))}
                for i, side in enumerate(E.SIDES):
                    strip, cells = strips[side]
                    key = (side, cells, prof[i])
                    sig = strip[..., 0] * 100000 + strip[..., 1]
                    if key in seen:
                        np.testing.assert_array_equal(sig, seen[key][0], '%s: tile %d (%s) differs from tile %d at its %s border' % (tid, idx, key, seen[key][1], side))
                    else:
                        seen[key] = (sig, idx)

    def test_layout_matches_shader(self):
        # the shader computes each mask's base by the same rule
        base = E.mask_base(self.kit.variants)
        n = E.NPROF
        b = 0
        for k in range(1, 15):
            self.assertEqual(base[k], b)
            b += n ** sum(E.crossings(k)) * self.kit.variants
        self.assertEqual(b, len(E.layout(self.kit.variants)))
        src = open(os.path.join(S.ROOT, 'game', 'world', 'terrain', 'terrain.gdshader')).read()
        for c in ('0x1B873593', '0xCC9E2D51', '0x38B34AE5', '0xA1C9B2F7',):
            self.assertIn(c, open(os.path.join(S.ROOT, 'game', 'world', 'terrain', 'terrain_dressing.gd')).read())
        for c in ('0x9E3779B1u', '0x85EBCA77u', '0xC2B2AE3Du', '0x27D4EB2Fu', '0x7FEB352Du',
                  '0x8DA6B343u', '0xD8163841u', '0xCB1AB31Fu', '0x2C1B3C6Du'):
            self.assertIn(c, src)



class FrostGround(unittest.TestCase):
    """The Frostline's lying snow is lit from the upper left (#541 audit round 1, detail F1: its
    drifts were lit on their south faces): the lit tone lies on faces turned north or west (height
    rising to the south and east), the cool shade on faces turned south or east."""

    def test_snow_drifts_lit_from_the_upper_left(self):
        from scipy import ndimage as ndi
        from scripts.art.kit import fills as F
        from scripts.art.native.palette import C
        kit = B.Kit()
        f = kit.fills[kit.ids['snow']]
        h, _rng = F.snow_drifts()
        gy, gx = F._wrap_grad(ndi.gaussian_filter(h, 1.2, mode='wrap'))
        face = gx + 1.3 * gy                # > 0 on a face turned to the upper left
        lit, shade = f == C('snow', 5), f == C('snow_cool', 3)
        self.assertGreater(lit.mean(), 0.05)
        self.assertGreater(shade.mean(), 0.01)
        self.assertGreater(float(face[lit].mean()), 0.0)
        self.assertGreater(float(gy[lit].mean()), 0.0)
        self.assertLess(float(face[shade].mean()), 0.0)
        self.assertLess(float(gy[shade].mean()), 0.0)
        # the plane's broad swells under the drifts too (#541 round 2, logic P6), measured where the
        # drifts are flat so their term cannot hide a sign flip in the swells' own
        sw = F.snow_swells()
        by, bx = F._wrap_grad(sw)
        bface = bx + 1.3 * by
        flat = np.abs(face) < 0.005
        lit_f, shade_f = lit & flat, shade & flat
        self.assertGreater(lit_f.sum(), 1000)
        self.assertGreater(shade_f.sum(), 500)
        self.assertGreater(float(bface[lit_f].mean()), 0.0)
        self.assertGreater(float(by[lit_f].mean()), 0.0)
        self.assertLess(float(bface[shade_f].mean()), 0.0)
        self.assertLess(float(by[shade_f].mean()), 0.0)


class Rules(unittest.TestCase):
    """The validator on kit zones (scripts/review/kit_rules.py): each rule trips on a plan that
    breaks it and stays quiet on one that keeps it."""

    def plan(self, rows, pieces=()):
        return {'zone': 't', 'legend': {'.': 'lawn', '#': 'path', '~': 'water'}, 'rows': rows, 'pieces': list(pieces)}

    def faults(self, plan, check):
        from scripts.review import kit_rules as KR
        return [f for f in KR.check_zone(plan) if f['check'] == check]

    def test_lab_and_woodland_pass(self):
        from scripts.review import kit_rules as KR
        for z in ('kitlab', 'woodland_kit'):
            plan = json.load(open(os.path.join(KR.ZONES, z + '.json')))
            self.assertEqual([f for f in KR.check_zone(plan) if f['severity'] == 'fault'], [], z)

    def test_bench(self):
        rows = ['......', '......', '######', '......']
        on = {'id': 'b', 'piece': 'woodland_forest_bench', 'at': [72, 72]}        # its foot in the path's row
        beside = {'id': 'b', 'piece': 'woodland_forest_bench', 'at': [72, 48]}    # on the turf, the path south of it
        far = {'id': 'b', 'piece': 'woodland_forest_bench', 'at': [72, 24]}
        self.assertTrue(self.faults(self.plan(rows, [on]), 'rules.route_clear'))
        self.assertFalse(self.faults(self.plan(rows, [beside]), 'rules.route_clear'))
        self.assertFalse(self.faults(self.plan(rows, [beside]), 'rules.seating'))
        self.assertTrue(self.faults(self.plan(['......', '......', '......', '######'], [far]), 'rules.seating'))

    def test_route_into_water(self):
        self.assertTrue(self.faults(self.plan(['..#...', '..#...', '~~~~~~', '......']), 'rules.route_water'))
        self.assertFalse(self.faults(self.plan(['..#...', '......', '~~~~~~', '......']), 'rules.route_water'))

    def test_water_ends(self):
        self.assertTrue(self.faults(self.plan(['......', '.~~~..', '......', '......']), 'rules.water_end'))
        self.assertFalse(self.faults(self.plan(['......', '.~~~..', '.~~~..', '......']), 'rules.water_end'))   # a pool
        self.assertFalse(self.faults(self.plan(['~~~~~~', '......', '......', '......']), 'rules.water_end'))   # to the edge

    def test_tiers(self):
        rows = ['..##..', '..##..', '..##..', '..##..', '..##..', '..##..']
        tiers = ['111111', '111111', '000000', '000000', '000000', '000000']    # faces fall on rows 2 and 3
        plan = dict(self.plan(rows), tiers=tiers)
        self.assertTrue(self.faults(plan, 'rules.tier_route'))
        steps = {'id': 's', 'piece': 'log_steps', 'at': [72, 96], 'variant': 'w2'}   # the flight over the face, foot on row 4
        plan2 = dict(self.plan(rows, [steps]), tiers=tiers)
        self.assertFalse(self.faults(plan2, 'rules.tier_route'))
        self.assertFalse(self.faults(plan2, 'rules.stair'))
        wrong = dict(self.plan(rows, [dict(steps, at=[72, 144])]), tiers=tiers)    # a cell too low: half on the lawn
        self.assertTrue(self.faults(wrong, 'rules.stair'))

    def test_water_fall(self):
        rows = ['..~~..'] * 6
        tiers = ['111111', '111111', '000000', '000000', '000000', '000000']   # the faces on rows 2 and 3
        self.assertTrue(self.faults(dict(self.plan(rows), tiers=tiers), 'rules.water_fall'))
        fall = {'id': 'f', 'piece': 'waterfall_2', 'at': [72, 96], 'variant': 'w2'}
        self.assertFalse(self.faults(dict(self.plan(rows, [fall]), tiers=tiers), 'rules.water_fall'))
        aside = dict(fall, at=[24, 96])                                         # off the channel
        self.assertTrue(self.faults(dict(self.plan(rows, [aside]), tiers=tiers), 'rules.water_fall'))
        # Matt, 2 Nov: the fall continues its channel: a three-cell channel over a two-cell fall,
        # or a fall with no pool under its face, is a fault
        wide = ['.~~~..', '.~~~..', '..~~..', '..~~..', '..~~..', '..~~..']
        self.assertTrue(self.faults(dict(self.plan(wide, [fall]), tiers=tiers), 'rules.water_fall'))
        dry = ['..~~..', '..~~..', '..~~..', '..~~..', '......', '......']
        self.assertTrue(self.faults(dict(self.plan(dry, [fall]), tiers=tiers), 'rules.water_fall'))

    def test_waterfall_pictures_start_at_the_rim(self):
        """Each waterfall picture draws nothing above the rim and, above the pool, nothing outside
        its sheet: the sheet is the channel's width (sheet_px) and starts on the face's top edge."""
        from PIL import Image
        from scripts.art.kit.schema import ROOT
        for c in (1, 2, 3, 4):
            for tall in ('', '_tall'):
                pc = json.load(open(os.path.join(ROOT, 'game', 'kit', 'pieces', 'structure', 'waterfall_%d%s.json' % (c, tall))))
                x0, x1, y0, y1 = pc['geometry']['sheet_px']
                self.assertEqual(x1 - x0, 24 * c)
                self.assertEqual((pc['geometry']['foot'][0] - x0) * 2, x1 - x0)
                self.assertEqual(pc['geometry']['foot'][1], y1)
                a = np.asarray(Image.open(os.path.join(ROOT, 'game', pc['variants'][0]['png'][len('res://'):])))[..., 3] > 0
                self.assertFalse(a[:y0].any(), pc['id'])
                # above the pool the picture is the sheet and nothing else: the woodland's sheet
                # (rocks.sheet_mask), the lip the channel's width, widening as it falls (round 7)
                from scripts.art.kit import structures as ST
                m = ST.sheet_mask(a.shape, x0, x1 - x0, y0, y1)
                self.assertFalse((a[:y1 - 5] & ~m[:y1 - 5]).any(), pc['id'])
                self.assertEqual(int(a[y0].sum()), x1 - x0, pc['id'])
                self.assertTrue(a[y0, x0:x1].all(), pc['id'])


class Crossings(unittest.TestCase):
    def test_stepping_stones_carry_a_footpath(self):
        from scripts.review import kit_rules as KR
        rows = ['..#...', '..#...', '~~~~~~', '~~~~~~', '..#...', '..#...']
        plan = {'zone': 't', 'legend': {'.': 'lawn', '#': 'path', '~': 'water'}, 'rows': rows, 'pieces': []}
        self.assertTrue([f for f in KR.check_zone(plan) if f['check'] == 'rules.route_water'])
        plan['pieces'] = [{'id': 's', 'piece': 'stepping_stones_2', 'at': [60, 120], 'variant': 'w2'}]
        self.assertFalse([f for f in KR.check_zone(plan) if f['check'] in ('rules.route_water', 'rules.deck')])


class Surface(unittest.TestCase):
    """Width classes and surface variants (scripts/art/kit/surface.py) and the baked grounds."""

    def test_widths(self):
        from scripts.art.kit import surface as SF
        c = np.zeros((10, 12), bool)
        c[4:6, :] = True            # a lane across
        c[:, 3:5] = True            # a lane down: their junction stays a lane
        c[0:3, 8:11] = True         # a road three cells across
        w = SF.widths(c)
        self.assertEqual(int(w[4, 0]), 2)
        self.assertEqual(int(w[4, 3]), 2)
        self.assertEqual(int(w[1, 9]), 3)
        self.assertEqual(list(SF.water_class(np.array([1, 2, 3, 5, 6, 8]))), [1, 2, 3, 3, 6, 6])

    def test_variants_never_repeat_a_neighbour(self):
        from scripts.art.kit import surface as SF
        c = np.ones((12, 16), bool)
        ctx = {k: np.zeros((12, 16), bool) for k in ('tree', 'water', 'door', 'route', 'shore')}
        for kind in ('dirt', 'lawn', 'water'):
            v = SF.assign(kind, c, None, dict(ctx, cls=np.full((12, 16), 2)), 5)
            self.assertFalse(((v[:, 1:] == v[:, :-1]) & (v[:, 1:] != 'b')).any(), kind)
            self.assertFalse(((v[1:] == v[:-1]) & (v[1:] != 'b')).any(), kind)
            given = np.full((12, 16), '.', '<U1')
            given[3, 4] = 's' if kind == 'dirt' else 'b'
            self.assertEqual(SF.assign(kind, c, given, dict(ctx, cls=np.full((12, 16), 2)), 5)[3, 4], given[3, 4])

    def test_baked_grounds_current(self):
        from scripts.art.kit import bake as BK
        self.assertEqual(BK.check(), 0)

    def test_woodland_reaches_the_painted_bar(self):
        from scripts.art.kit import detail_bar as DB
        res = DB.compare('woodland_kit', os.path.join(S.ROOT, 'game', 'zones', 'woodland', 'art', 'ground.png'))
        for name in ('water', 'path', 'shadow', 'lawn'):
            self.assertTrue(res[name]['pass'], (name, res[name]))




class WaterBanks(unittest.TestCase):
    """Matt, 4 Nov ("some stone borders of the water are not entirely clean", "the waterfall still
    has weird overlap with the water on the top"): the water's banks follow the projection (only a
    bank with land to its north shows a face), carry one rim round every other shore, a stone in the
    water has a wet contact, and a fall's channel runs into its lip at the sheet's exact width."""

    @staticmethod
    def _paint(m, seed=402, **kw):
        from scripts.art.native import softground as GD
        cv = GD.lawn(m.shape[0], m.shape[1], 977)
        GD.water(cv, m, seed, bank_h=10, flow='auto', stones=0.0, **kw)
        return cv

    @staticmethod
    def _fam(cv, names):
        from scripts.art.native.palette import FI
        return np.isin(cv // 8, [FI[n] for n in names if n in FI]) & (cv >= 0)

    EARTH = ('earth', 'earth_cool', 'earth_warm')
    WATER = ('water', 'water_warm', 'water_cool')

    def test_only_a_north_bank_shows_a_face(self):
        # a channel running north-south: its west and east shores carry no face (at most the
        # one-texel rim of wet earth in any row); one running east-west: the north shore a face
        # several texels deep, the south shore only the rim
        H, W = 160, 120
        m = np.zeros((H, W), bool)
        m[:, 40:80] = True
        face = self._face(self._paint(m), m)
        self.assertEqual(int(face[10:H - 10].sum()), 0, 'a face on a west or east shore')
        m = np.zeros((H, W), bool)
        m[40:100, :] = True
        face = self._face(self._paint(m), m)
        self.assertGreaterEqual(int(np.median(face[40:70].sum(0)[10:-10])), 3, 'the north bank keeps its face')
        self.assertEqual(int(face[70:100, 10:-10].sum()), 0, 'a face on a south shore')

    def _face(self, cv, m):
        """Earth in the water's outline deeper than the rim: texels not beside the land (turf
        tongues count as land)."""
        from scipy import ndimage as ndi
        earth = self._fam(cv, self.EARTH) & m
        land = ~self._fam(cv, self.EARTH + self.WATER) | ~m
        return earth & ~ndi.binary_dilation(land, structure=np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]], bool))

    def test_the_dual_grid_bank_follows_the_projection(self):
        # the editor's live tiles (edges.bank): a west or east shore and a south shore have at most
        # the one-texel rim of absolute (earth) texels per row or column; a north shore its face
        from scripts.art.native.palette import C
        fu = np.full((E.N, E.N), C('grass', 3))
        fl = np.full((E.N, E.N), C('water', 2))
        for k, side in ((5, 'west'), (10, 'east'), (12, 'south'), (3, 'north')):
            t = E.bank(k, fu, fl)
            ab = t[..., 0] == E.OP_ABS
            earth = ab & (t[..., 1] // 8 != C('water', 0) // 8)
            from scipy import ndimage as ndi
            land = t[..., 0] == E.OP_UPPER
            face = earth & ~ndi.binary_dilation(land, structure=np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]], bool))
            if side == 'north':
                self.assertGreaterEqual(int(np.median(face.sum(0))), 4, side)
            else:
                self.assertEqual(int(face.sum()), 0, side)

    def test_a_quay_and_a_beach_are_their_own_shores(self):
        # review round 9 of the Act 1 props (F9-1): the quay's and the shingle's edges over water were
        # one picture, a turf bank. The quay ends in a dressed stone wall under its north edge, the
        # beach shows no face anywhere and swashes at its rim; neither carries grass or earth codes
        from scripts.art.native.palette import C, FI
        fu = np.full((E.N, E.N), C('stone', 3))
        fl = np.full((E.N, E.N), C('water', 2))
        fams = lambda codes, names: np.isin(codes // 8, [FI[n] for n in names])  # noqa: E731
        for k in (3, 5, 10, 12, 1, 14):
            for fn in (E.quay_wall, E.beach):
                t = fn(k, fu, fl)
                ab = t[..., 1][t[..., 0] == E.OP_ABS]
                self.assertFalse(fams(ab, ('grass', 'grass_cool', 'grass_warm', 'earth', 'earth_cool', 'earth_warm')).any(),
                                 (fn.__name__, k))
                if fn is E.beach:
                    self.assertTrue(fams(ab, ('water',)).all(), ('a face on a beach', k))
        t = E.quay_wall(3, fu, fl)
        wall = (t[..., 0] == E.OP_ABS) & fams(t[..., 1], ('stone', 'stone_warm', 'stone_cool'))
        self.assertGreaterEqual(int(np.median(wall.sum(0))), 7, 'the quay wall under a north edge')
        a = B.load_ops(os.path.join(B.OUT, 'over_quay_over_water.png'))
        b = B.load_ops(os.path.join(B.OUT, 'over_shingle_over_water.png'))
        self.assertFalse(np.array_equal(a, b), 'the quay and the beach are one picture')
        # the bake's painter: a quay to the north is a wall of stone, a beach no face, no turf on either
        from scripts.art.native import softground as GD
        H, W = 120, 192
        m = np.zeros((H, W), bool)
        m[48:, :] = True
        cv = np.full((H, W), C('stone', 3))
        cv[m] = C('water', 2)
        quay = np.zeros((H, W), bool)
        quay[:48, :96] = True
        beach = np.zeros((H, W), bool)
        beach[:48, 96:] = True
        GD.water(cv, m, 402, bank_h=10, flow='auto', stones=0.0, quay=quay, beach=beach)
        weed = np.zeros((H, W), bool)
        weed[48 + GD.QUAY_H - 2:48 + GD.QUAY_H, :96] = True          # the wall's foot, its weed in clusters
        self.assertFalse((fams(cv, ('grass', 'grass_cool', 'grass_warm', 'earth', 'earth_cool', 'earth_warm')) & ~weed).any(),
                         'a turf bank on a quay or a beach')
        face_q = fams(cv[48:48 + GD.QUAY_H, 8:88], ('stone', 'stone_warm', 'stone_cool', 'leaf_cool', 'grass_cool'))
        self.assertTrue(face_q.all(), 'the quay wall')
        self.assertTrue((cv[48, 104:184] == C('water', 5)).mean() > 0.9, 'the swash at the beach')
        self.assertFalse(fams(cv[49:60, 104:184], ('stone', 'stone_warm', 'stone_cool')).any(), 'a face on the beach')

    def test_spits_grow_only_off_a_beach(self):
        # review round 9 (F9-2): a bend's spit of shingle grew off every corner, lawn and quay too,
        # its outline stair-stepped; now only off a beach's corner, smooth on the soft grid
        from scripts.art.kit import surface as SF
        from scripts.art.native.palette import C, FI
        cells = np.ones((8, 8), bool)
        cells[0:4, 0:4] = False                     # land in the north-west quarter: a bend round its corner
        wm = SF.texels(cells)
        cls = np.where(cells, 6, 0)
        sand = lambda cv: np.isin(cv // 8, [FI['sand'], FI['sand_cool']])  # noqa: E731
        for ok in (None, np.zeros_like(cells)):
            cv = np.where(wm, C('water', 2), C('grass', 3))
            SF.water_widths(cv, wm, cells, cls, 7, spit_ok=ok)
            self.assertFalse(sand(cv).any(), 'a spit off a corner that is not a beach')
        ok = np.zeros_like(cells)
        ok[3, 3] = True
        cv = np.where(wm, C('water', 2), C('grass', 3))
        SF.water_widths(cv, wm, cells, cls, 7, spit_ok=ok)
        bar = sand(cv) | (np.isin(cv // 8, [FI['stone'], FI['stone_cool'], FI['stone_warm']]) & wm)
        self.assertGreater(int(bar.sum()), 100, 'the beach grows its spit')
        # its outline: no one-texel spur or bite (softedge.soft's opening and closing leave it as it is)
        CROSS = np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]], bool)
        from scipy import ndimage as ndi
        off = ndi.distance_transform_edt(wm) > 2                    # away from where the land cuts it
        self.assertEqual(int((bar & ~ndi.binary_opening(bar, structure=CROSS) & off).sum()), 0)
        self.assertEqual(int((ndi.binary_closing(bar, structure=CROSS) & ~bar & off).sum()), 0)

    def test_current_marks_run_with_the_flow(self):
        # the woodland review (4 Nov): on a wide east-flowing stream the moving water drew vertical
        # marks drifting south, and the ground a four-armed cross sparkle. Marks lie along the flow
        # and move downstream; glints are pairs
        from scripts.art.native import animate as AN
        from scripts.art.native import softground as GD
        from scripts.art.native.palette import C
        from scipy import ndimage as ndi
        H_, W_ = 220, 640
        m = np.zeros((H_, W_), bool)
        m[50:170] = True                                   # 120 texels wide, running east-west
        codes = np.where(m, C('water', 2), C('grass', 3)).astype(np.int32)
        frames = AN.water(codes, m, np.zeros_like(m), 3.0, thin=True)
        inner = np.zeros_like(m)
        inner[60:160, 40:600] = True
        for f in frames:
            on = (f[..., 3] > 0) & inner
            horiz = int((on[:, 1:] & on[:, :-1]).sum())
            vert = int((on[1:] & on[:-1]).sum())
            self.assertGreater(horiz, 5 * max(1, vert), 'marks lie east-west on an east-west stream')
            allon = f[..., 3] > 0
            lone = allon.copy()
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                lone &= ~np.roll(np.roll(allon, dy, 0), dx, 1)
            self.assertEqual(int((lone & inner).sum()), 0, 'no lone lifted texel (review round 2, R2-5)')
        a = (frames[0][..., 3] > 0) & inner
        b = (frames[1][..., 3] > 0) & inner
        shift = int(round(4 * 3.0))
        self.assertGreater(int((a[:, :-shift] & b[:, shift:]).sum()), 0.8 * a[:, :-shift].sum(), 'they drift east')
        bend = np.zeros((H_, W_), bool)
        yy_, xx_ = np.mgrid[0:H_, 0:W_]
        bend |= (np.abs(yy_ - (110 + 40 * np.sin(xx_ / 90.0))) < 45)       # a meandering stream
        cb = np.where(bend, C('water', 2), C('grass', 3)).astype(np.int32)
        fb = AN.water(cb, bend, np.zeros_like(bend), 3.0, thin=True)
        for f in fb:
            allon = f[..., 3] > 0
            lone = allon.copy()
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                lone &= ~np.roll(np.roll(allon, dy, 0), dx, 1)
            self.assertLessEqual(int((lone & ndi.binary_erosion(bend, iterations=6)).sum()), 2,
                                 'specks where the current turns')
        cv = self._paint(m)
        w5 = cv == C('water', 5)
        light = (cv == C('water', 5)) | (cv == C('water', 4))
        cross = w5.copy()
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            cross &= np.roll(np.roll(light, dy, 0), dx, 1)
        self.assertEqual(int(cross[60:160].sum()), 0, 'no four-armed glint')

    def test_the_plunge_churns_every_frame(self):
        # the woodland review (4 Nov): the foam stood still in 5 of 8 frames. rocks.fall's foot
        # (the woodland) and fall_sheet's (the kit's pieces) both churn in every frame but the still
        from scripts.art.native import rocks as RK
        from scripts.art.kit import structures as ST
        from scripts.art.native.palette import C
        cv = np.full((190, 220), C('grass', 3), np.int32)
        cv[60:130, 40:180] = C('stone', 2)
        cv[0:64, 87:133] = C('water', 2)
        cv[128:, 10:210] = C('water', 2)
        under = cv.copy()
        info = RK.fall(cv, 32.0, 16.0, 64 / 3.0 + 1.5, 128 / 3.0, seed=65)
        self.assertEqual((info['xl'] - 87 <= 0, info['xr'] - 133 >= 0), (True, True))
        ov = RK.plunge_frames(cv, info)
        self.assertEqual(len(ov), RK.PLUNGE_FRAMES)
        self.assertEqual(int((ov[0] >= 0).sum()), 0, 'frame 0 is the still')
        for t in range(1, RK.PLUNGE_FRAMES):
            self.assertGreater(int((ov[t] >= 0).sum()), 20, 'frame %d churns' % t)
        # the lip is the channel's width: nothing above the bend outside the channel's columns
        top = int(round((64 / 3.0 + 1.5 - 1.5) * 3))
        self.assertTrue((cv[top:top + 3, :87] == under[top:top + 3, :87]).all())
        self.assertTrue((cv[top:top + 3, 133:] == under[top:top + 3, 133:]).all())
        strip, (x0, y0, w, h) = ST.fall_frames(2, 1)
        f0 = strip[:, :w]
        for t in range(1, ST.FALL_FRAMES):
            ft = strip[:, t * w:(t + 1) * w]
            self.assertGreater(int((ft[-14:] != f0[-14:]).sum()), 20, 'kit fall frame %d churns' % t)

    def test_one_rim_round_every_shore(self):
        # an irregular pool and channel: every water texel beside land is the rim's wet earth (or
        # the north face, or a turf tongue), never bare water; and inside the rim the waterline
        from scripts.art.native import softgrid as SG
        from scripts.art.native.palette import C
        cells = np.zeros((10, 12), bool)
        cells[0:6, 7:9] = True
        cells[5:9, 2:10] = True
        m = SG.shape(cells, 240, 288, 41)
        cv = self._paint(m)
        CROSS = np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]], bool)
        from scipy import ndimage as ndi
        edge = m & ndi.binary_dilation(~m, structure=CROSS)
        water = self._fam(cv, self.WATER)
        self.assertEqual(int((edge & water).sum()), 0, 'bare water beside the land')
        from scripts.art.native import softground as GD
        rim = edge & (cv == GD.rim_earth())
        self.assertGreater(int(rim.sum()), 200)
        inner = m & ~edge & ndi.binary_dilation(rim, structure=CROSS) & water
        self.assertTrue((cv[inner] == C('water', GD.RIM_LINE)).all(), 'the mid tone inside the rim')

    def test_a_stone_in_the_water_has_a_wet_contact(self):
        from scripts.art.native import ctx
        from scripts.art.native import props as P4
        from scripts.art.native import screen as SN
        from scripts.art.native import softground as GD
        from scripts.art.native.palette import C
        img, anc, _a = P4.boulder4(ctx.D, 7.0, 4.5, seed=5)
        dec = SN.to_codes(img)
        hh, ww = dec.shape
        H, W = 80, 80
        m = np.zeros((H, W), bool)
        m[40:, :] = True
        cv = self._paint(m)
        X, Y = 40 - ww // 2, 62 - hh
        lay = lambda c, d, x, y: SN.DC.paste(c, d, x, y)    # noqa: E731
        before = cv.copy()
        self.assertTrue(GD.seat_stone(cv, m, dec, X, Y, lay))
        st = np.zeros((H, W), bool)
        st[Y:Y + hh, X:X + ww] = dec >= 0
        foot = st & ~GD.down(st, -1)
        below = GD.down(foot, 1) & m & ~st
        self.assertGreaterEqual(int((cv[below] == C('water', 5)).sum()), 3, 'a ripple line at its foot')
        bottom = st & ~GD.down(st, -2) & m
        plain = before.copy()
        SN.DC.paste(plain, dec, X, Y)
        self.assertTrue((cv[bottom] <= plain[bottom]).all() and (cv[bottom] < plain[bottom]).any(), 'its wet foot darker')
        # one on land is laid as it is
        cv2 = self._paint(m)
        ref = cv2.copy()
        self.assertFalse(GD.seat_stone(cv2, m, dec, X, 4, lay))
        SN.DC.paste(ref, dec, X, 4)
        np.testing.assert_array_equal(cv2, ref)

    def test_a_bank_stone_decal_stands_on_the_face(self):
        # the editor's bank stones sit on a north bank's face (rows 1 to 6 under the outline, the
        # waterline at 7), never across the waterline, and only a north bank carries them
        from scripts.art.kit import dressing as DR
        for i, w_ in enumerate((5.0, 6.5, 8.0)):
            dc, (_ax, ay) = DR.bank_stone(1100 + i, w_)
            rows = np.nonzero((dc >= 0).any(1))[0]
            self.assertLessEqual(int(rows.max()) - ay, 6, 'bankstone_%d' % i)
        for name in ('lawn_over_water', 'path_over_water'):
            pc = json.load(open(os.path.join(S.ROOT, 'game', 'kit', 'pieces', 'transition', name + '.json')))
            dr = pc['transition'].get('dressing') or {}
            for side in ('south', 'side'):
                self.assertFalse([d for d in dr.get(side, []) if d.startswith('bankstone')], (name, side))

    @staticmethod
    def _codes(png):
        from PIL import Image
        from scripts.art.native.palette import LUT
        a = np.asarray(Image.open(png).convert('RGB')).astype(np.int64)
        key = (a[..., 0] << 16) | (a[..., 1] << 8) | a[..., 2]
        lut = {(int(c[0]) << 16) | (int(c[1]) << 8) | int(c[2]): i for i, c in enumerate(LUT)}
        out = np.full(key.shape, -1, np.int64)
        for k in np.unique(key):
            out[key == k] = lut.get(int(k), -1)
        return out

    def _baked(self):
        from scripts.art.kit import bake as BK
        for f in sorted(os.listdir(BK.ZONES)):
            plan = json.load(open(os.path.join(BK.ZONES, f)))
            if plan.get('bake') and os.path.exists(BK.out_path(f[:-5])):
                yield f[:-5], plan, self._codes(BK.out_path(f[:-5]))

    def test_baked_stones_in_the_water_have_a_wet_contact(self):
        # in every baked ground: a stone whose foot stands on water has the light ripple under it
        # (a footbridge's abutments are the bridge's own painter and are left out)
        from scipy import ndimage as ndi
        from scripts.art.kit import bake as BK
        from scripts.art.native.palette import C
        lib = BK._pieces_lib()
        for zone, plan, cv in self._baked():
            crossing = np.zeros(cv.shape, bool)
            for pc in plan.get('pieces', []):
                rp = (lib.get(pc['piece'], {}).get('rendering') or {}).get('paint') or {}
                if rp.get('fn') == 'footbridge':
                    pw, ph = lib[pc['piece']]['geometry']['size_px']
                    x, y = pc['at']
                    crossing[max(0, int(y - ph)):int(y) + 4, max(0, int(x - pw / 2)):int(x + pw / 2)] = True
            stone = self._fam(cv, ('stone', 'stone_warm', 'stone_cool')) & ~crossing
            water = self._fam(cv, self.WATER)
            lab, n = ndi.label(stone)
            for i in range(1, n + 1):
                st = lab == i
                if st.sum() < 12:
                    continue
                ys, xs = np.nonzero(st)
                foot = st & ~np.roll(st, -1, 0)
                under = np.roll(foot, 1, 0) & ~st
                wet = under & water
                if wet.sum() < max(3, 0.5 * under.sum()):
                    continue                                 # it stands on land
                rip = ndi.binary_dilation(foot, iterations=2) & (cv == C('water', 5))
                self.assertGreaterEqual(int(rip.sum()), 1, '%s: a stone at %d,%d stands in the water with no wet contact' % (zone, xs.mean(), ys.max()))

    def test_rocks_placed_as_props_stand_on_land(self):
        # a rock the plan places (a Godot sprite over the baked ground) never sits across the water
        from PIL import Image
        idx = json.load(open(os.path.join(S.ROOT, 'game', 'kit', 'props', 'index.json')))
        for zone, plan, cv in self._baked():
            water = self._fam(cv, self.WATER)
            for pc in plan.get('pieces', []):
                e = idx.get(pc['piece']) or {}
                if e.get('role') != 'rock' or e.get('painted'):
                    continue
                v = e['variants'].get(pc.get('variant')) or next(iter(e['variants'].values()))
                a = np.asarray(Image.open(os.path.join(S.ROOT, 'game', v['png'][len('res://'):])))[..., 3] > 0
                x0, y0 = int(pc['at'][0] - v['foot'][0]), int(pc['at'][1] - v['foot'][1])
                ys, xs = np.nonzero(a)
                over = 0
                for y, x in zip(ys + y0, xs + x0):
                    if 0 <= y < cv.shape[0] and 0 <= x < cv.shape[1] and water[y, x]:
                        over += 1
                self.assertEqual(over, 0, '%s: %s stands %d texels over the water' % (zone, pc['id'], over))

    def test_a_falls_channel_runs_into_its_lip_at_its_width(self):
        # above every fall's rim, the channel's open water is exactly the sheet's columns and its
        # banks (the rim's wet earth) stand straight either side of it
        from scripts.art.kit import bake as BK
        from scripts.art.kit import surface as SF
        from scripts.art.native.palette import C
        from scripts.art.native import softground as GD
        lib = BK._pieces_lib()
        seen = 0
        for zone, plan, cv in self._baked():
            fh = int((lib['earth_face']['terrain'].get('paint') or {}).get('args', {}).get('face_px', 48))
            for pc in plan.get('pieces', []):
                rp = (lib.get(pc['piece'], {}).get('rendering') or {}).get('paint') or {}
                if rp.get('fn') != 'fall':
                    continue
                g = lib[pc['piece']]['geometry']
                sw = g['size_cells'][0] * 24
                x0 = int(round(pc['at'][0] - sw / 2))
                rim = int(round(pc['at'][1] - rp.get('args', {}).get('face_px', fh)))
                x1 = x0 + sw
                # the piece's sheet is the same span
                self.assertEqual(g['sheet_px'][1] - g['sheet_px'][0], sw)
                water = self._fam(cv, self.WATER)
                for y in range(rim - SF.RUN_IN, rim):
                    cols = np.nonzero(water[y, x0 - SF.RUN_MARGIN:x1 + SF.RUN_MARGIN])[0] + x0 - SF.RUN_MARGIN
                    self.assertEqual((int(cols.min()), int(cols.max()) + 1), (x0, x1), '%s row %d' % (zone, y))
                    self.assertEqual(int(cv[y, x0 - 1]), GD.rim_earth(), '%s row %d west bank' % (zone, y))
                    self.assertEqual(int(cv[y, x1]), GD.rim_earth(), '%s row %d east bank' % (zone, y))
                seen += 1
        self.assertGreater(seen, 0)

    def test_a_fall_lands_in_its_pool(self):
        # (review round 3, K3-1) under every baked fall the rows from the sheet's foot down are the
        # pool's water or its foam, never the pool's grass lip or earth, and the inlet's top
        # corners are rounded, not square
        from scripts.art.kit import bake as BK
        from scripts.art.native import rocks as RK
        lib = BK._pieces_lib()
        seen = 0
        for zone, plan, cv in self._baked():
            fh = int((lib['earth_face']['terrain'].get('paint') or {}).get('args', {}).get('face_px', 48))
            for pc in plan.get('pieces', []):
                rp = (lib.get(pc['piece'], {}).get('rendering') or {}).get('paint') or {}
                if rp.get('fn') != 'fall':
                    continue
                sw = lib[pc['piece']]['geometry']['size_cells'][0] * 24
                x0 = int(round(pc['at'][0] - sw / 2))
                foot = int(round(pc['at'][1]))
                wet = self._fam(cv, self.WATER + ('snow',))
                for y in range(foot, foot + 4):
                    dry = np.nonzero(~wet[y, x0:x0 + sw])[0]
                    self.assertEqual(len(dry), 0, '%s row %d under the fall: %s' % (zone, y, (dry + x0)[:8]))
                self.assertFalse(wet[foot, x0 - RK.PLUNGE_PAD], '%s: a square inlet corner west' % zone)
                self.assertFalse(wet[foot, x0 + sw + RK.PLUNGE_PAD - 1], '%s: a square inlet corner east' % zone)
                seen += 1
        self.assertGreater(seen, 0)

    def test_nothing_stands_over_the_woodlands_channel_above_its_lip(self):
        # (review round 3, R3-1) no stone or rock prop over the open water of the channel in the 24
        # rows above the fall's rim: the channel runs clear to the lip
        import json
        from PIL import Image
        from scripts.art.native.palette import LUT, FI
        root = os.path.join(os.path.dirname(__file__), '..', '..', '..')
        plan = json.load(open(os.path.join(root, 'art', 'scenes', 'woodland.json')))
        f = plan['water']['fall']
        g = np.asarray(Image.open(os.path.join(root, 'game', 'zones', 'woodland', 'art', 'ground.png')).convert('RGB'))
        stone_rgb = {tuple(LUT[FI[n] * 8 + t]) for n in ('stone', 'stone_warm', 'stone_cool') for t in range(6)}
        water_rgb = {tuple(LUT[FI[n] * 8 + t]) for n in self.WATER for t in range(6)}
        rim = int(round((f['y0'] - 1.5) * 3))
        row = [tuple(p) in water_rgb for p in g[rim - 30]]
        xs = [x for x in range(int(f['x0'] * 3) - 30, int((f['x0'] + f['w']) * 3) + 30) if row[x]]
        self.assertGreater(len(xs), 30)
        # (the banks wobble up to 3 texels either way; the round-3 stone covered x 243 to 266 of 216 to 266)
        bad = [(x, y) for y in range(rim - 24, rim) for x in range(min(xs) + 3, max(xs) - 2) if tuple(g[y, x]) in stone_rgb]
        self.assertEqual(bad[:6], [], 'stone over the channel above the lip')

    def test_flow_strips_keep_to_the_phone_budget(self):
        # (review round 3, R3-6; docs/godot.md "Moving water's budget") every moving-water strip
        # decodes to at most 6 MB and a zone's strips to at most 9 MB together
        import glob
        from PIL import Image
        root = os.path.join(os.path.dirname(__file__), '..', '..', '..')
        zones = {}
        for p in glob.glob(os.path.join(root, 'game', 'zones', '*', 'art', 'flow*.png')):
            w_, h_ = Image.open(p).size
            mb = w_ * h_ * 4 / 1e6
            self.assertLessEqual(mb, 6.0, '%s decodes to %.1f MB' % (os.path.relpath(p, root), mb))
            z = p.split(os.sep)[-3]
            zones[z] = zones.get(z, 0.0) + mb
        for z, mb in zones.items():
            self.assertLessEqual(mb, 9.0, '%s: its flow strips decode to %.1f MB' % (z, mb))
        self.assertIn('woodland', zones)

    def test_a_falls_lip_is_not_stamped(self):
        # one bend line across the sheet, the foam under it broken irregularly: gaps, several
        # depths, and no repeat with a short period
        from scripts.art.kit import structures as ST
        from scripts.art.native.rocks import CREST_RUN_MAX as ST_RUN_MAX
        for c in (1, 2, 3, 4):
            for seed in (9 + c, 11, 65 + c):
                f = ST.crest_foam(24 * c, seed)
                self.assertLessEqual(int(f.max()), ST.CREST_MAX)
                self.assertGreaterEqual(len(set(f.tolist())), 3, (c, seed))
                if c >= 2:
                    self.assertIn(0, f.tolist(), (c, seed))
                for p in range(2, 13):
                    self.assertFalse((f[p:] == f[:-p]).all(), 'period %d (%d, %d)' % (p, c, seed))
                # (review round 4, K4-2) the white row itself: two or three runs of white, never one
                # straight row (at most 70 % of the sheet's width white in any one row under the
                # bend), gaps of 3 to 5 texels between the runs (two of them from two cells up), the
                # edges glassy, every run rounded off at its ends (no icicle drips)
                bow = ST.crest_bow(24 * c, seed)
                rows = np.zeros((ST.CREST_MAX + int(bow.max()) + 1, 24 * c), bool)
                for x in range(24 * c):
                    rows[bow[x]:bow[x] + f[x], x] = True
                self.assertLessEqual(float(rows.mean(1).max()), 0.70, 'a straight white row (%d, %d)' % (c, seed))
                d = np.diff(np.concatenate([[0], (f > 0).astype(np.int8), [0]]))
                starts, stops = np.nonzero(d == 1)[0], np.nonzero(d == -1)[0]
                # two or three runs on a lip up to two cells, a few more on a wider one (no run over a cell)
                self.assertTrue(2 <= len(starts) <= 2 + c, (c, seed, len(starts)))
                inner = [int(a - b) for a, b in zip(starts[1:], stops[:-1])]
                self.assertTrue(all(3 <= g <= 5 for g in inner), (c, seed, inner))
                if c >= 2:
                    self.assertGreaterEqual(len(inner), 2, (c, seed))
                # (review round 8, K8-1) no white run longer than a cell: a longer one is the lid
                self.assertLessEqual(int(max(b - a for a, b in zip(starts, stops))), ST_RUN_MAX, (c, seed))
                self.assertEqual(int(f[0]), 0, (c, seed))
                self.assertEqual(int(f[-1]), 0, (c, seed))
                for a, b in zip(starts, stops):
                    # rounded at its ends (the woodland's crest_breaks: 1 or 2 deep there, never its deepest)
                    self.assertLessEqual(max(int(f[a]), int(f[b - 1])), 2, 'a run ends in a drip (%d, %d)' % (c, seed))

    def test_a_kit_sheet_is_not_flat_slabs(self):
        # (review round 4, K4-1; round 8, P8-2) the kit's sheet falls in broken streaks across its
        # whole width, in every frame of its loop: the share of its ribbon's columns that hold one
        # tone over 40 rows is no more than the woodland sibling's worst window of the same height
        # (measured here on the sibling's ribbon, rows 772-884 of its ground, columns 216-258: 0 to
        # 0.17 over 44 rows, 0.26 to 0.36 over 92 when this was written). Its outline is not a
        # rectangle. This guards against slabs only: a streak on these short sheets runs at most 39
        # texels (13 world px), one under the 40-row window, so a streaked column never counts as
        # flat here; test_a_kit_sheet_falls_in_streaks guards the streaks' character (round 9, T9-1)
        from PIL import Image
        from scripts.art.kit import structures as ST
        from scripts.art.native.palette import C

        def flat_share(body):
            n = 0
            for x in range(body.shape[1]):
                col = body[:, x]
                ch = np.nonzero(np.diff(col) != 0)[0]
                runs = np.diff(np.concatenate([[-1], ch, [len(col) - 1]]))
                n += int(runs.max() >= 40)
            return n / body.shape[1]

        root = os.path.join(os.path.dirname(__file__), '..', '..', '..')
        g = np.asarray(Image.open(os.path.join(root, 'game', 'zones', 'woodland', 'art', 'ground.png')).convert('RGB')).astype(np.int64)
        sib = ((g[..., 0] << 16) | (g[..., 1] << 8) | g[..., 2])[772:884, 216:258]
        limit = {}
        for drop in (1, 2):
            h = 48 * drop - 4
            limit[h] = max(flat_share(sib[y:y + h]) for y in range(0, sib.shape[0] - h + 1))
        for c in (1, 2, 3, 4):
            for drop in (1, 2):
                wpx, face = 24 * c, 48 * drop
                for t in range(ST.FALL_FRAMES):
                    cv = np.full((12 + face + 34, wpx + 48), C('water', 2), np.int32)
                    ST.fall_sheet(cv, 24, wpx, 12, 12 + face, seed=9 + c, t=t, rings=False)
                    # the ribbon west of the navy east band (s < 0.85 of the lip), as the sibling's
                    # columns were counted (round 4)
                    rib = int(round(0.85 * wpx))
                    body = cv[16:12 + face, 24:24 + rib]
                    share = flat_share(body)
                    self.assertLessEqual(share, limit[face - 4] + 1e-9, 'waterfall_%d drop %d frame %d: %.2f of its columns flat, the sibling at %d rows %.2f' % (c, drop, t, share, face - 4, limit[face - 4]))
                    tones = set(np.unique(body).tolist())
                    self.assertGreaterEqual(len(tones), 5, (c, drop))
        # (round 8, K8-2; round 9, T9-1) no navy slab over the whole sheet, lip to foot: in its upper
        # three quarters the east band of water 1 is in every row at most the painter's own cap,
        # ceil(min(0.15 of the row's width, 9)) + 1 texels (9 is the sibling's widest; the 1 is the
        # edge texel the wobble can add), so at one and two cells it cannot drift back toward a
        # share-of-width slab while staying under 9; and
        # no one patch of water 1 holds more than 9 texels a row of the sheet's height (the sibling:
        # 988 texels over 124 rows, 7.97 a row; 9 a row is the band's own cap, so a patch can only be
        # the band, never a slab across the ribbon)
        import math
        from scipy import ndimage as ndi
        from scripts.art.native import rocks as RK
        w1 = C('water', 1)
        for c in (1, 2, 3, 4):
            for drop in (1, 2):
                wpx, face = 24 * c, 48 * drop
                for t in range(ST.FALL_FRAMES):
                    cv = np.full((12 + face + 34, wpx + 48), C('water', 2), np.int32)
                    ST.fall_sheet(cv, 24, wpx, 12, 12 + face, seed=9 + c, t=t, rings=False)
                    m = ST.sheet_mask(cv.shape, 24, wpx, 12, 12 + face, 9 + c)
                    edges = {Y: (xl, xr) for (Y, xl, xr) in RK.sheet_rows(24, 24 + wpx, 12, 12 + face, phase_y=12)}
                    for Y in range(12, 12 + int(0.75 * face)):
                        xs = np.nonzero(m[Y])[0]
                        band = 0
                        for X in xs[::-1]:
                            if cv[Y, X] != w1:
                                break
                            band += 1
                        xl, xr = edges[Y]
                        cap = math.ceil(min(0.15 * (xr - xl), 9.0)) + 1
                        self.assertLessEqual(band, cap, 'waterfall_%d drop %d frame %d row %d: a navy band of %d, cap %d' % (c, drop, t, Y, band, cap))
                    lab, k = ndi.label((cv == w1) & m)
                    big = int(np.bincount(lab.ravel())[1:].max()) if k else 0
                    self.assertLessEqual(big / face, 9.0, 'waterfall_%d drop %d frame %d: a navy patch of %d texels' % (c, drop, t, big))

    def test_a_kit_sheet_falls_in_streaks(self):
        # (review round 5, K5-1; round 9, T9-1: the guard of the streaks' character, which the flat
        # test above cannot fail on) the sheet falls in streaks, not a mosaic of chips: across its
        # body the lightness changes at least 4 times as often across as down (the woodland's sheet:
        # 10), and the median vertical run of one colour is at least 6 texels (the woodland's: 15),
        # for every piece and every frame of the loop
        from scripts.art.kit import structures as ST
        from scripts.art.native.palette import C
        from scripts.review import bands as B
        from scripts.art.native.palette import LUT
        for c in (1, 2, 3, 4):
            for drop in (1, 2):
                wpx, face = 24 * c, 48 * drop
                for t in range(ST.FALL_FRAMES):
                    cv = np.full((12 + face + 34, wpx + 48), C('water', 2), np.int32)
                    ST.fall_sheet(cv, 24, wpx, 12, 12 + face, seed=9 + c, t=t, rings=False)
                    body = LUT[cv[20:12 + face - 4, 25:24 + wpx - 1]][..., :3].astype(np.uint8)
                    g = B.fall_grain(body, np.ones(body.shape[:2], bool))
                    self.assertGreaterEqual(g['ratio'], B.GRAIN_RATIO, 'waterfall_%d drop %d frame %d: %s' % (c, drop, t, g))
                    self.assertGreaterEqual(g['median_run'], B.GRAIN_RUN, 'waterfall_%d drop %d frame %d: %s' % (c, drop, t, g))
                    # (rounds 6 and 7, K6-1 and K7-1) the sibling's value: mean lightness at least 160,
                    # the east half 140, at most 10 % under 90 L, a spread of at least 48, the east
                    # third at least 15 % under 100 L, at least 28 % over 230 L, no snow 0 to 3
                    m = ST.sheet_mask(cv.shape, 24, wpx, 12, 12 + face, 9 + c)
                    m[:20] = False
                    m[12 + face - 4:] = False
                    m[:, 24 + int(round(0.85 * wpx)):] = False       # the ribbon, as the sibling is measured
                    val = B.fall_value(LUT[cv][..., :3].astype(np.uint8), m)
                    self.assertTrue(val['passed'], 'waterfall_%d drop %d frame %d: %s' % (c, drop, t, val))

    def test_a_falls_picture_is_its_baked_frame_0(self):
        # (round 6, L6-1) the catalogued picture is painted with the bake's seed: its sheet is
        # sheet_mask(9 + c) texel for texel, and over it in an unbaked preview no texel of the loop
        # lies over the face beside the sheet
        from PIL import Image
        from scripts.art.kit import structures as ST
        from scripts.art.kit.schema import ROOT
        for c in (1, 2, 3, 4):
            for tall in ('', '_tall'):
                pc = json.load(open(os.path.join(ROOT, 'game', 'kit', 'pieces', 'structure', 'waterfall_%d%s.json' % (c, tall))))
                face = 48 * (2 if tall else 1)
                self.assertEqual(pc['rendering']['paint']['args']['seed'], 9 + c)
                img = np.asarray(Image.open(os.path.join(ROOT, 'game', pc['variants'][0]['png'][len('res://'):])).convert('RGBA'))
                a = img[..., 3] > 0
                m = ST.sheet_mask(a.shape, 24, 24 * c, 12, 12 + face, 9 + c)
                np.testing.assert_array_equal(a[:12 + face], m[:12 + face], pc['id'])
                an = pc['rendering']['animations'][0]
                x0, y0, w_, h_ = an['region_px']
                st = np.asarray(Image.open(os.path.join(ROOT, 'game', an['strip'][len('res://'):])).convert('RGBA'))
                for k in range(an['frames']):
                    on = st[:, k * w_:(k + 1) * w_, 3] > 0
                    ys, xs = np.nonzero(on)
                    above = ys + y0 < 12 + face
                    over_face = ~a[ys[above] + y0, xs[above] + x0]
                    self.assertEqual(int(over_face.sum()), 0, '%s frame %d: loop texels over the face' % (pc['id'], k))
                # its outline is not a rectangle, and the lip is the channel's width
                outl = ST.sheet_outline(24, 24 * c, 12, 12 + face, 9 + c)
                self.assertGreater(len({tuple(r) for r in outl.tolist()}), 2, 'a rectangle (%d, %s)' % (c, tall))
                self.assertEqual(tuple(outl[0]), (24, 24 + 24 * c))

    def test_the_kits_sheet_is_the_woodlands(self):
        # (review round 7) one painter for every falling sheet: the woodland's sheet in its ground
        # is exactly what rocks.sheet paints for the woodland's fall, so the kit's pieces, which call
        # rocks.sheet too, are the approved design by construction. Re-painted over the committed
        # ground (the channel above the lip is read from it), the sheet's rows from the lip to above
        # the foam come out byte for byte the same
        from PIL import Image
        from scripts.art.native import ctx, load_biome
        from scripts.art.native import rocks as RK
        from scripts.art.native.screen import to_codes
        root = os.path.join(os.path.dirname(__file__), '..', '..', '..')
        plan = json.load(open(os.path.join(root, 'art', 'scenes', 'woodland.json')))
        D0 = ctx.D
        ctx.configure(3.0, load_biome(plan['biome']), plan)
        try:
            g = Image.open(os.path.join(root, 'game', 'zones', 'woodland', 'art', 'ground.png')).convert('RGBA')
            f = plan['water']['fall']
            Y0, Y1 = int(round((f['y0'] - 1.5) * 3)), int(round(f['y1'] * 3))
            box = (150, Y0 - 30, 330, Y1 + 2)
            cv = to_codes(g.crop(box)).astype(np.int32)
            before = cv.copy()
            # rocks.fall's channel search, on the crop (its x shifted by box[0], its y by box[1])
            water = np.isin(cv // 8, [RK.FI[n] for n in RK.WATERS]) & (cv >= 0)
            cx = (f['x0'] + f['w'] / 2.0) * 3 - box[0]
            y0c = Y0 - box[1]
            cl = cr = None
            for yy_ in range(y0c - 1, max(0, y0c - 6), -1):
                runs = [(a, b) for a, b in RK._runs(water[yy_]) if b - a >= 3]
                if runs:
                    a, b = min(runs, key=lambda r: abs((r[0] + r[1]) / 2.0 - cx))
                    cl, cr = int(a), int(b)
                    break
            self.assertIsNotNone(cl)
            rng = np.random.default_rng(f.get('seed', 11))
            # the wobble's phase is the ground's own rows (phase_y 0, shifted by the crop)
            RK.sheet(cv, cl, cr, y0c, Y1 - box[1], f['y0'] - box[1] / 3.0, rng, f.get('seed', 11), water, phase_y=-box[1])
            m = RK.sheet_mask(cv.shape, cl, cr, y0c, Y1 - box[1] - 6, phase_y=-box[1])
            diff = (cv != before) & m
            self.assertGreater(int(m.sum()), 2000)
            self.assertEqual(int(diff.sum()), 0, 'the woodland sheet differs from rocks.sheet at %d texels' % int(diff.sum()))
        finally:
            ctx.D = D0

    def test_a_falls_foot_lands_in_its_foam(self):
        # (review round 7, P7-2) in every frame of every piece, the foam reaches every stretch of 4
        # or more of the sheet's foot columns in the foot's first three rows: no ruler line on the water
        from scripts.art.kit import structures as ST
        from scripts.art.native.palette import C, FI
        for c in (1, 2, 3, 4):
            for drop in (1, 2):
                wpx, face = 24 * c, 48 * drop
                for t in range(ST.FALL_FRAMES):
                    cv = np.full((12 + face + 34, wpx + 48), C('water', 2), np.int32)
                    ST.fall_sheet(cv, 24, wpx, 12, 12 + face, seed=9 + c, t=t, rings=False)
                    xs = np.nonzero(ST.sheet_mask(cv.shape, 24, wpx, 12, 12 + face)[12 + face - 1])[0]
                    cover = np.isin(cv[12 + face:12 + face + 3, xs.min():xs.max() + 1] // 8, [FI['snow']]).any(0)
                    run = best = 0
                    for b in ~cover:
                        run = run + 1 if b else 0
                        best = max(best, run)
                    self.assertLess(best, 4, 'waterfall_%d drop %d frame %d: %d foot columns bare' % (c, drop, t, best))

    def test_no_spray_on_the_face_beside_a_baked_fall(self):
        # (review round 7; Matt, 2 Nov: spray only over the water, never on the face) beside every
        # baked fall, from its rim to its foot and 14 texels either side of its sheet, no texel of
        # the face is water-blue or white
        from scripts.art.kit import bake as BK
        from scripts.art.kit import structures as ST
        from scripts.art.native import animate as AN
        lib = BK._pieces_lib()
        seen = 0
        for zone, plan, cv in self._baked():
            fh = int((lib['earth_face']['terrain'].get('paint') or {}).get('args', {}).get('face_px', 48))
            for pc in plan.get('pieces', []):
                rp = (lib.get(pc['piece'], {}).get('rendering') or {}).get('paint') or {}
                if rp.get('fn') != 'fall':
                    continue
                sw = lib[pc['piece']]['geometry']['size_cells'][0] * 24
                x0 = int(round(pc['at'][0] - sw / 2))
                r1 = int(round(pc['at'][1]))
                r0 = r1 - int(rp.get('args', {}).get('face_px', fh))
                side = np.zeros(cv.shape, bool)
                side[r0 + 2:r1 - 2, max(0, x0 - 42):x0 + sw + 42] = True
                side &= ~ST.sheet_mask(cv.shape, x0, sw, r0, r1)
                wet = AN.wet_codes(cv) & side
                ys, xs = np.nonzero(wet)
                self.assertEqual(int(wet.sum()), 0, '%s: water-blue or white on the face beside the fall at %s' % (
                    zone, list(zip(xs[:4].tolist(), ys[:4].tolist()))))
                seen += 1
        self.assertGreater(seen, 0)

    def test_moving_water_lies_only_on_water(self):
        # (review round 4, F4-1) no texel of a moving-water strip, in any frame (frame 0, the still
        # reduced motion shows, included), lies over a ground texel that is not open water, a
        # fall's sheet or its foam: not a bridge's deck, timber, the wet rock foot, reeds, stones or
        # faces. The woodland's strips over its ground, and every kit fall's loop over each bake
        import glob
        from PIL import Image
        from scripts.art.kit import bake as BK
        from scripts.art.native import animate as AN
        from scripts.art.native.palette import LUT
        root = os.path.join(os.path.dirname(__file__), '..', '..', '..')
        wet_rgb = {tuple(int(v) for v in LUT[i][:3]) for i in range(len(LUT)) if AN.wet_codes(np.array([i]))[0]}
        zdir = os.path.join(root, 'game', 'zones', 'woodland')
        g = np.asarray(Image.open(os.path.join(zdir, 'art', 'ground.png')).convert('RGB'))
        kit = json.load(open(os.path.join(zdir, 'kit.json')))
        strips = [('flow', kit['flow'])] + [('flow_' + k, v) for k, v in sorted(kit.get('flows', {}).items())]
        D = 3
        checked = 0
        for name, meta in strips:
            fl = np.asarray(Image.open(os.path.join(zdir, 'art', name + '.png')).convert('RGBA'))
            bx, by, bw, bh = [int(round(v * D)) for v in meta['rect']]
            cols = meta['cols']
            for i in range(8):
                r, c_ = divmod(i, cols)
                fr = fl[r * bh:(r + 1) * bh, c_ * bw:(c_ + 1) * bw]
                ys, xs = np.nonzero(fr[..., 3] > 0)
                under = g[ys + by, xs + bx]
                bad = [(int(x + bx), int(y + by)) for (x, y, u) in zip(xs, ys, under) if tuple(int(v) for v in u) not in wet_rgb]
                self.assertEqual(bad[:6], [], 'woodland %s frame %d: %d moving texels over dry ground' % (name, i, len(bad)))
                checked += len(ys)
        self.assertGreater(checked, 1000)
        idx = json.load(open(os.path.join(root, 'game', 'kit', 'props', 'index.json')))
        seen = 0
        for zone, plan, cv in self._baked():
            wet = AN.wet_codes(cv)
            for pc in plan.get('pieces', []):
                an = (idx.get(pc['piece']) or {}).get('anim')
                if not an or not pc['piece'].startswith('waterfall'):
                    continue
                st = np.asarray(Image.open(os.path.join(root, 'game', an['strip'][len('res://'):])).convert('RGBA'))
                fw = st.shape[1] // an['frames']
                ox, oy = int(round(pc['at'][0] + an['offset'][0])), int(round(pc['at'][1] + an['offset'][1]))
                foot = int(round(pc['at'][1]))
                for i in range(an['frames']):
                    ys, xs = np.nonzero(st[:, i * fw:(i + 1) * fw, 3] > 0)
                    if i == 0:
                        # frame 0 is the still the bake draws: over the sheet they agree texel for texel
                        sh_ = ys + oy < foot - 4
                        rgb = st[ys[sh_], xs[sh_], :3].astype(int)
                        self.assertTrue((LUT[cv[ys[sh_] + oy, xs[sh_] + ox]][:, :3].astype(int) == rgb).all(),
                                        '%s %s: frame 0 is not the baked sheet' % (zone, pc['piece']))
                    dry = ~wet[ys + oy, xs + ox]
                    self.assertEqual(int(dry.sum()), 0, '%s %s frame %d over dry ground at %s' % (
                        zone, pc['piece'], i, list(zip((xs + ox)[dry][:4].tolist(), (ys + oy)[dry][:4].tolist()))))
                seen += 1
        self.assertGreater(seen, 0)

    def test_the_woodlands_landing_is_a_cell_of_open_path(self):
        # (review round 4, L4-1; eastward-edges 5.3b, 6.1) measured on the rendered ground, art px
        # at density 3 (1 world px = 3 art px): the stair rises 5 to 6 world px a step (15 to 18
        # art px), each a lit tread (timber) over a riser in shade (timber_cool, Matt 16 Nov), and
        # between the stair's last riser and the bridge's north abutment lies at least one cell
        # (8 world px = 24 art px) of open ground, no timber, stone or water; the abutment starts
        # within 4 world px of the water's edge
        from PIL import Image
        from scripts.art.native.palette import LUT, FAMS
        root = os.path.join(os.path.dirname(__file__), '..', '..', '..')
        plan = json.load(open(os.path.join(root, 'art', 'scenes', 'woodland.json')))
        g = np.asarray(Image.open(os.path.join(root, 'game', 'zones', 'woodland', 'art', 'ground.png')).convert('RGB'))
        fam = {}
        for i in range(len(LUT)):
            fam.setdefault(tuple(int(v) for v in LUT[i][:3]), FAMS[i // 8])
        D = 3
        br = plan['places']['bridge']
        tr = plan['terrace']
        rim, foot = tr['y'] * D, (tr['y'] + tr['face']) * D
        x0, x1 = br['x0'] * D, (br['x0'] + br['w']) * D
        for x in range(x0 + 4, x1 - 4, 6):
            col = [fam.get(tuple(int(v) for v in g[y, x]), '?') for y in range(rim - 4, foot + 30)]
            ys = list(range(rim - 4, foot + 30))
            ab = next(y for y, f in zip(ys, col) if y > rim + 30 and f.split('_')[0] in ('ashlar', 'stone'))   # (ashlar and stone share colours)
            # the treads' top rows: where a lit tread starts below a riser or the rim
            lit = [f in ('timber', 'timber_warm') for f in col]
            treads = [y for k, y in enumerate(ys) if k and lit[k] and not lit[k - 1] and y < ab]
            self.assertEqual(len(treads), tr['steps']['n'], (x, treads))
            pitch = np.diff(treads)
            self.assertTrue(((pitch >= 15) & (pitch <= 18)).all(), (x, pitch.tolist()))
            # every tread has its riser in shade under it, at least a third of the pitch
            for t_ in treads:
                k = ys.index(t_)
                while lit[k]:
                    k += 1
                r_ = k
                while col[k] == 'timber_cool':
                    k += 1
                self.assertGreaterEqual(k - r_, 5, (x, t_, col[r_]))
            # the stair's foot: down through the last tread, then its riser
            last = ys[k] - 1
            open_ = [f for y, f in zip(ys, col) if last < y < ab]
            self.assertGreaterEqual(len(open_), 24, 'column %d: %d art px of landing' % (x, len(open_)))
            self.assertFalse([f for f in open_ if f.split('_')[0] in ('timber', 'ashlar', 'stone', 'water')], x)
            wl = next(y for y in range(ab, foot + 60) if fam.get(tuple(int(v) for v in g[y, x1 + 12]), '').startswith('water'))
            self.assertLessEqual(wl - ab, 12, 'the abutment starts %d art px north of the water' % (wl - ab))


class SchemaMigrationTooling(unittest.TestCase):
    """Migrations follow declared schema ids and never guess from piece revision numbers."""

    def piece(self, ident='fixture'):
        return {'schema': S.load_schema()['$id'], 'id': ident, 'name': 'Fixture', 'kind': 'decal',
                'version': 17, 'approval': {'state': 'candidate'}}

    def steps(self):
        target = S.load_schema()['$id']
        return {'test.piece/old': (target, lambda p: dict(p, schema=target))}

    def write_piece(self, directory, piece):
        path = os.path.join(directory, piece['id'] + '.json')
        with open(path, 'w') as handle:
            json.dump(piece, handle)
        return path

    def test_concept_is_valid_but_not_approval(self):
        piece = self.piece()
        piece['approval']['state'] = 'concept'
        self.assertEqual(S.errors(piece, S.load_schema()) + S.semantic(piece), [])
        try:
            import jsonschema
        except ImportError:
            jsonschema = None
        if jsonschema is not None:
            self.assertEqual(list(jsonschema.Draft202012Validator(S.load_schema()).iter_errors(piece)), [])
        piece['approval']['state'] = 'approved'
        self.assertTrue(S.semantic(piece))  # adding concept did not weaken the approved gate

    def test_current_is_a_deep_copy_and_preserves_piece_revision(self):
        original = self.piece()
        result = S.migrate_piece(original)
        self.assertEqual(result, original)
        self.assertIsNot(result['approval'], original['approval'])
        self.assertEqual(result['version'], 17)

    def test_unknown_schema_is_refused_without_guessing(self):
        piece = dict(self.piece(), schema='test.piece/unknown', version=1)
        with self.assertRaisesRegex(ValueError, 'no migration'):
            S.migrate_piece(piece)

    def test_registered_chain_preserves_fields_and_input(self):
        import copy
        target = S.load_schema()['$id']
        piece = dict(self.piece(), schema='test.piece/first', story={'owner': 'Hale'})
        original = copy.deepcopy(piece)
        steps = {'test.piece/first': ('test.piece/second', lambda p: dict(p, schema='test.piece/second')),
                 'test.piece/second': (target, lambda p: dict(p, schema=target))}
        result = S.migrate_piece(piece, migrations=steps)
        self.assertEqual(piece, original)
        self.assertEqual(result, dict(piece, schema=target))
        self.assertEqual(result['version'], 17)

    def test_broken_and_cyclic_migrations_are_refused(self):
        piece = dict(self.piece(), schema='test.piece/old')
        with self.assertRaisesRegex(ValueError, 'must produce schema'):
            S.migrate_piece(piece, migrations={'test.piece/old': ('test.piece/next', lambda p: p)})
        cycle = {'test.piece/old': ('test.piece/other', lambda p: dict(p, schema='test.piece/other')),
                 'test.piece/other': ('test.piece/old', lambda p: dict(p, schema='test.piece/old'))}
        with self.assertRaisesRegex(ValueError, 'cycle'):
            S.migrate_piece(piece, migrations=cycle)
        with self.assertRaisesRegex(ValueError, 'invalid'):
            S.migrate_piece(piece, migrations={'test.piece/old': (S.load_schema()['$id'],
                            lambda p: dict(p, schema=S.load_schema()['$id'], version=0))})

    def test_current_file_is_byte_and_mtime_identical(self):
        import pathlib
        import tempfile
        with tempfile.TemporaryDirectory() as directory:
            path = self.write_piece(directory, self.piece())
            before = pathlib.Path(path).read_bytes(), os.stat(path).st_mtime_ns
            self.assertEqual(S.migrate_files([path]), {path: False})
            self.assertEqual((pathlib.Path(path).read_bytes(), os.stat(path).st_mtime_ns), before)

    def test_batch_refusal_leaves_all_originals(self):
        import pathlib
        import tempfile
        with tempfile.TemporaryDirectory() as directory:
            first = self.write_piece(directory, dict(self.piece('first'), schema='test.piece/old'))
            second = self.write_piece(directory, dict(self.piece('second'), schema='test.piece/unknown'))
            before = [pathlib.Path(p).read_bytes() for p in (first, second)]
            with self.assertRaisesRegex(ValueError, 'no migration'):
                S.migrate_files([first, second], migrations=self.steps())
            self.assertEqual([pathlib.Path(p).read_bytes() for p in (first, second)], before)
            self.assertFalse(any(f.startswith('.piece-migrate-') for f in os.listdir(directory)))

    def test_conversion_dry_run_and_permissions(self):
        import pathlib
        import stat
        import tempfile
        with tempfile.TemporaryDirectory() as directory:
            old = dict(self.piece(), schema='test.piece/old', story={'owner': 'Hale'})
            path = self.write_piece(directory, old)
            os.chmod(path, 0o640)
            before = pathlib.Path(path).read_bytes()
            self.assertEqual(S.migrate_files([path], migrations=self.steps(), dry_run=True), {path: True})
            self.assertEqual(pathlib.Path(path).read_bytes(), before)
            self.assertEqual(S.migrate_files([path], migrations=self.steps()), {path: True})
            self.assertEqual(json.loads(pathlib.Path(path).read_text()), dict(old, schema=S.load_schema()['$id']))
            self.assertEqual(stat.S_IMODE(os.stat(path).st_mode), 0o640)
            self.assertFalse(any(f.startswith('.piece-migrate-') for f in os.listdir(directory)))

    def test_later_replace_failure_rolls_back_the_batch(self):
        import pathlib
        import tempfile
        from unittest import mock
        with tempfile.TemporaryDirectory() as directory:
            paths = [self.write_piece(directory, dict(self.piece(name), schema='test.piece/old'))
                     for name in ('first', 'second')]
            before = [pathlib.Path(p).read_bytes() for p in paths]
            replace = os.replace
            calls = []

            def fail_second(source, target):
                calls.append(target)
                if len(calls) == 2:
                    raise OSError('fixture replacement failure')
                return replace(source, target)

            with mock.patch.object(S.os, 'replace', side_effect=fail_second):
                with self.assertRaisesRegex(OSError, 'fixture replacement failure'):
                    S.migrate_files(paths, migrations=self.steps())
            self.assertEqual([pathlib.Path(p).read_bytes() for p in paths], before)
            self.assertFalse(any(f.startswith('.piece-migrate-') for f in os.listdir(directory)))

    def test_filename_and_duplicate_identity_are_checked_before_writes(self):
        import pathlib
        import tempfile
        with tempfile.TemporaryDirectory() as directory:
            path = self.write_piece(directory, dict(self.piece(), schema='test.piece/old'))
            before = pathlib.Path(path).read_bytes()
            with self.assertRaisesRegex(ValueError, 'also in'):
                S.migrate_files([path, path], migrations=self.steps())
            self.assertEqual(pathlib.Path(path).read_bytes(), before)
            renamed = os.path.join(directory, 'other.json')
            os.rename(path, renamed)
            with self.assertRaisesRegex(ValueError, 'differs from its file name'):
                S.migrate_files([renamed], migrations=self.steps())
            self.assertEqual(pathlib.Path(renamed).read_bytes(), before)

    def test_concurrent_edit_is_preserved(self):
        import pathlib
        import tempfile
        from unittest import mock
        with tempfile.TemporaryDirectory() as directory:
            path = self.write_piece(directory, dict(self.piece(), schema='test.piece/old'))
            stage = S._stage_bytes
            concurrent = b'{"authored": "concurrent change"}\n'

            def edit_while_staging(*args):
                tmp = stage(*args)
                pathlib.Path(path).write_bytes(concurrent)
                return tmp

            with mock.patch.object(S, '_stage_bytes', side_effect=edit_while_staging):
                with self.assertRaisesRegex(ValueError, 'changed while migration'):
                    S.migrate_files([path], migrations=self.steps())
            self.assertEqual(pathlib.Path(path).read_bytes(), concurrent)
            self.assertFalse(any(f.startswith('.piece-migrate-') for f in os.listdir(directory)))

    def test_failed_rollback_retains_original_for_recovery(self):
        import pathlib
        import tempfile
        from unittest import mock
        with tempfile.TemporaryDirectory() as directory:
            paths = [self.write_piece(directory, dict(self.piece(name), schema='test.piece/old'))
                     for name in ('first', 'second')]
            original = pathlib.Path(paths[0]).read_bytes()
            replace = os.replace
            calls = []

            def fail_after_first(source, target):
                calls.append(target)
                if len(calls) > 1:
                    raise OSError('fixture disk failure')
                return replace(source, target)

            with mock.patch.object(S.os, 'replace', side_effect=fail_after_first):
                with self.assertRaisesRegex(OSError, 'original retained at'):
                    S.migrate_files(paths, migrations=self.steps())
            retained = [os.path.join(directory, f) for f in os.listdir(directory)
                        if f.startswith('.piece-migrate-')]
            self.assertEqual(len(retained), 1)
            self.assertEqual(pathlib.Path(retained[0]).read_bytes(), original)

    def test_source_bindings_are_closed_and_match_jsonschema(self):
        import copy
        try:
            import jsonschema
        except ImportError:
            self.skipTest('jsonschema not installed')
        piece = self.piece()
        piece['audit'] = {'sources': [{'zone': 'woodland', 'object': 'tree01', 'part': 'body',
                                      'condition': {'flag': 'woodland_restored'}}]}
        validator = jsonschema.Draft202012Validator(S.load_schema())
        self.assertEqual(S.errors(piece, S.load_schema()), [])
        self.assertEqual(list(validator.iter_errors(piece)), [])
        for bad in ({'zone': 'woodland', 'object': 'tree01'},
                    {'zone': 'woodland', 'object': 'tree01', 'part': 'unknown'},
                    {'zone': 'woodland', 'object': 'tree01', 'part': 'body', 'typo': True}):
            invalid = copy.deepcopy(piece)
            invalid['audit']['sources'] = [bad]
            self.assertTrue(S.errors(invalid, S.load_schema()))
            self.assertTrue(list(validator.iter_errors(invalid)))


class SeedCompleteness(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        from scripts.art.kit import seed_props as seed
        cls.seed = seed
        cls.pieces = seed.seed()
        cls.index = seed.source_index(cls.pieces)
        cls.by_id = {p['id']: p for p in cls.pieces}

    def test_every_source_id_including_attachments_is_mapped_once(self):
        expected = set()
        for zone in ('woodland', 'crossroads'):
            kit = self.seed._read('game/zones/' + zone + '/kit.json')
            expected.update((zone, o[0] if isinstance(o, list) else o['id']) for o in kit['objects'])
        self.assertEqual(set(self.index), expected | {('woodland', 'StoneSign')})
        self.assertEqual(len(expected), 195)       # + Morel's garden: its gate and the shadow, three fences, the herb bed (1 Dec) + the bell tower: cupola_empty, cupola_hung, cupola_shadow, fallen_bell, fallen_bell_shadow
        self.assertEqual(len(self.by_id), len(self.pieces))

    def test_attachment_ids_are_on_their_owners_with_exact_conditions(self):
        kit = self.seed._read('game/zones/crossroads/kit.json')
        objects = {o['id']: o for o in kit['objects']}
        for oid, owner in [('smithy_damage', 'smithy'), ('smithy_boards', 'smithy'),
                           ('forge_fire', 'smithy'), ('fern_boards', 'fern_cottage'),
                           ('well_shadow', 'well')]:
            with self.subTest(object=oid):
                pid = self.index['crossroads', oid]
                self.assertEqual(pid, self.index['crossroads', owner])
                p = self.by_id[pid]
                source = next(s for s in p['audit']['sources'] if s['object'] == oid)
                self.assertEqual(source['condition'], objects[oid]['cond'])
                self.assertNotIn(oid, [v['id'] for v in p['variants']])

    def test_blocking_and_nonblocking_bushes_cannot_share_collision(self):
        solid = self.by_id[self.index['crossroads', 'bush_7']]
        clear = self.by_id[self.index['crossroads', 'bush_14']]
        self.assertNotEqual(solid['id'], clear['id'])
        self.assertTrue(solid['gameplay']['blocks_move'])
        self.assertFalse(clear['gameplay']['blocks_move'])
        self.assertEqual(clear['geometry']['collision'], {'shape': 'none'})

    def test_all_authored_boxes_recover_from_reusable_local_geometry(self):
        kit = self.seed._read('game/zones/crossroads/kit.json')
        for obj in kit['objects']:
            if not obj.get('solid'):
                continue
            p = self.by_id[self.index['crossroads', obj['id']]]
            if 'collision' in p['audit'].get('overrides', []):
                continue                    # reviewed against the art and the size guide (farm.REVIEWED_BOXES)
            r = p['geometry']['collision']['rect']
            actual = [r[0] + obj['foot'][0] / 3, r[1] + obj['foot'][1] / 3, *r[2:]]
            np.testing.assert_allclose(actual, obj['solid'], atol=0.00001, err_msg=obj['id'])

    def test_per_variant_anchors_match_source_offsets(self):
        kit = self.seed._read('game/zones/crossroads/kit.json')
        for obj in kit['objects']:
            if not obj.get('png') or obj['kind'] in ('shadow', 'damage', 'cupola', 'glow', 'smoke'):
                continue
            p = self.by_id[self.index['crossroads', obj['id']]]
            if 'variants' in p['audit'].get('overrides', []):
                continue                    # redrawn in the kit (farm.REDRAWN); the source keeps its own picture
            v = next(v for v in p['variants'] if v['id'] == os.path.splitext(obj['png'])[0])
            self.assertEqual(v['foot'], [-n for n in obj['offset']], obj['id'])

    def test_unknown_woodland_collision_is_not_fabricated(self):
        # the seeder never guesses a woodland box: a piece has none (and says so) unless Claude
        # authored one, which a refresh keeps (2 Nov, from the shipped prop scenes)
        for p in self.pieces:
            if p['id'].startswith('woodland_') and p['id'] != 'woodland_stone_sign':
                if p['geometry']['collision'] is None:
                    self.assertNotIn('blocks_move', p['gameplay'])
                    self.assertTrue(any('unknown' in t for t in p['audit']['todo']))
                else:
                    self.assertTrue(any('authored by Claude A' in t for t in p['audit']['todo']), p['id'])

    def test_thin_and_negative_local_collisions_keep_coverage(self):
        self.assertEqual(self.seed.footprint([-1, -1, 2, 2]), [[-1, -1], [0, -1], [-1, 0], [0, 0]])
        self.assertEqual(self.seed.footprint([-8, -8, 8, 8]), [[-1, -1]])
        self.assertEqual(self.seed.footprint([0, 0, 0, 1]), [])

    def test_restore_links_use_explicit_building_mapping(self):
        smithy = self.by_id['crossroads_smithy']
        self.assertEqual(smithy['story']['milestone'], 'forge')
        self.assertIn('village.restored.forge', smithy['function']['saves'])
        self.assertIn('res://data/quests/cold_forge.json', smithy['story']['quests'])
        triggers = smithy['function']['interact']['triggers']
        self.assertTrue(any(t['type'] == 'restore' and '#/restores/0' in t['ref'] for t in triggers))
        self.assertNotIn('milestone', self.by_id['crossroads_library']['story'])
        self.assertNotIn('interact', self.by_id['crossroads_library']['function'])

    def test_authored_interactions_preserve_actual_speakers(self):
        board = self.by_id['crossroads_notice_board']
        self.assertEqual(board['function']['interact']['verb'], 'read')
        self.assertEqual(board['geometry']['collision']['shape'], 'circle')
        self.assertEqual(board['function']['interact']['triggers'],
                         [{'type': 'dialogue', 'ref': 'res://data/dialogue/crossroads.json#/notice_board'}])
        stone = self.by_id['crossroads_waystone']
        self.assertEqual(stone['function']['interact']['verb'], 'use')
        self.assertEqual(stone['geometry']['interaction_points'][0]['verb'], 'Touch')
        self.assertNotIn('dialogue', self.by_id['crossroads_well']['story'])

    def test_generated_batch_is_valid_and_deterministic(self):
        self.assertEqual(self.seed.seed(), self.pieces)
        for p in self.pieces:
            self.assertEqual(S.errors(p, S.load_schema()) + S.semantic(p), [], p['id'])
            with open(os.path.join(S.PIECES, p['kind'], p['id'] + '.json')) as f:
                saved = json.load(f)
            self.assertEqual(saved, p, p['id'])

    def test_restore_interactions_keep_source_predicates_on_points(self):
        smithy = self.by_id['crossroads_smithy']
        fern = self.by_id['crossroads_fern_cottage']
        self.assertEqual(smithy['geometry']['interaction_points'][0]['if'], {'not_restored': ['forge']})
        self.assertEqual(fern['geometry']['interaction_points'][0]['if'],
                         {'flags': ['shard_home:woodland'], 'not_restored': ['fern_cottage']})
        self.assertNotIn('gating', smithy['story'])
        self.assertNotIn('gating', fern['story'])

    def test_source_order_cannot_change_piece_ids_or_provenance(self):
        from unittest.mock import patch
        read = self.seed._read
        def reversed_kit(path):
            data = read(path)
            if path.endswith('/kit.json'):
                data['objects'].reverse()
            return data
        with patch.object(self.seed, '_read', side_effect=reversed_kit):
            self.assertEqual(self.seed.seed(), self.pieces)

    def test_scene_only_quest_sign_is_seeded_with_real_source_behavior(self):
        sign = self.by_id['woodland_stone_sign']
        self.assertEqual(sign['audit']['seeded_from'], 'game/zones/woodland/woodland.tscn')
        self.assertEqual(sign['geometry']['foot'], [16.0, 40.0])
        self.assertEqual(sign['geometry']['collision'], {'shape': 'circle', 'radius': 5 / 3})
        self.assertEqual(sign['function']['interact']['triggers'],
                         [{'type': 'dialogue', 'ref': 'res://data/dialogue/woodland.json#/stone_sign'}])
        self.assertIn('res://data/quests/woodland_stones.json', sign['story']['quests'])
        self.assertTrue(any('placeholder' in t for t in sign['audit']['todo']))

    def test_force_cannot_resurrect_or_overwrite_reviewed_pieces(self):
        import copy
        import tempfile
        from pathlib import Path
        from unittest.mock import patch
        import contextlib
        import io
        for state in ('approved', 'gated', 'rejected', 'retired'):
            with self.subTest(state=state), tempfile.TemporaryDirectory() as tmp:
                p = copy.deepcopy(self.pieces[0])
                old = copy.deepcopy(p)
                old['approval'].update(state=state, by='reviewer', at='2026-10-27')
                target = Path(tmp) / old['kind'] / (old['id'] + '.json')
                target.parent.mkdir()
                target.write_text(json.dumps(old))
                before = target.read_bytes()
                with patch.object(self.seed, 'PIECES', tmp), patch.object(self.seed, 'seed', return_value=[p]), contextlib.redirect_stdout(io.StringIO()):
                    self.assertEqual(self.seed.main(['--force']), 1)
                self.assertEqual(target.read_bytes(), before)

    def test_refresh_preserves_authored_variants_and_nested_metadata(self):
        import copy
        from unittest.mock import patch
        lookup = self.seed._existing
        authored = copy.deepcopy(self.by_id['crossroads_notice_board'])
        authored['variants'].append(dict(authored['variants'][0], id='curated_board', note='reviewed alternate'))
        authored['function']['interact']['triggers'].append({'type': 'menu', 'ref': 'journal'})
        authored['story'].update(lore='Authored lore', quests=['res://data/quests/home_again.json'])
        authored['geometry']['overhang'] = [[0, -1]]
        def existing(pid):
            return copy.deepcopy(authored) if pid == authored['id'] else lookup(pid)
        with patch.object(self.seed, '_existing', side_effect=existing):
            refreshed = next(p for p in self.seed.seed() if p['id'] == authored['id'])
        self.assertIn('curated_board', [v['id'] for v in refreshed['variants']])
        self.assertIn({'type': 'menu', 'ref': 'journal'}, refreshed['function']['interact']['triggers'])
        self.assertEqual(refreshed['story']['lore'], 'Authored lore')
        self.assertIn('res://data/quests/home_again.json', refreshed['story']['quests'])
        self.assertEqual(refreshed['geometry']['overhang'], [[0, -1]])

    def test_concurrent_seed_edit_is_refused_before_writes(self):
        import copy
        import tempfile
        from pathlib import Path
        from unittest.mock import patch
        import contextlib
        import io
        with tempfile.TemporaryDirectory() as tmp:
            p = copy.deepcopy(self.pieces[0])
            target = Path(tmp) / p['kind'] / (p['id'] + '.json')
            target.parent.mkdir()
            target.write_text(json.dumps(p))
            authored = dict(p, name='Concurrent authored change')
            edited = json.dumps(authored)
            def prepare():
                target.write_text(edited)
                return [p]
            with patch.object(self.seed, 'PIECES', tmp), patch.object(self.seed, 'seed', side_effect=prepare), contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(self.seed.main(['--force']), 1)
            self.assertEqual(target.read_text(), edited)


class ConceptIntake(unittest.TestCase):
    def concept(self, kind):
        return {'schema': 'napattack.piece/1', 'id': 'concept_fixture', 'name': 'Concept',
                'kind': kind, 'version': 1, 'approval': {'state': 'concept'}}

    def test_pre_art_concepts_can_defer_runtime_blocks(self):
        for kind in ('terrain', 'transition', 'prop', 'structure'):
            with self.subTest(kind=kind):
                p = self.concept(kind)
                self.assertEqual(S.errors(p, S.load_schema()) + S.semantic(p), [])
                p['approval']['state'] = 'candidate'
                self.assertTrue(S.semantic(p))

    def test_supplied_concept_blocks_are_still_strict(self):
        p = self.concept('terrain')
        p['terrain'] = {'typo': True}
        self.assertTrue(S.errors(p, S.load_schema()))

    def test_concepts_are_valid_outside_and_refused_in_live_library(self):
        from pathlib import Path
        from unittest.mock import patch
        import tempfile
        with tempfile.TemporaryDirectory() as tmp:
            live = Path(tmp) / 'live'
            live.mkdir()
            outside = Path(tmp) / 'concept_fixture.json'
            inside = live / 'concept_fixture.json'
            data = json.dumps(self.concept('terrain'))
            outside.write_text(data)
            inside.write_text(data)
            with patch.object(S, 'PIECES', str(live)):
                self.assertEqual(S.check([str(outside)])[str(outside)], [])
                self.assertEqual(S.migrate_files([str(outside)]), {str(outside): False})
                with self.assertRaisesRegex(ValueError, 'non-buildable/non-placeable'):
                    S.migrate_files([str(inside)])
                self.assertTrue(any('non-buildable/non-placeable' in e for e in S.check([str(inside)])[str(inside)]))


class BakeMaterialOrder(unittest.TestCase):
    def test_real_plan_order_is_stable_across_process_hash_seeds(self):
        import subprocess
        import sys
        code = """import json,numpy as np
from scripts.art.kit import bake as B
plan=json.load(open('game/kit/zones/woodland_kit.json'))
mat=np.array([[plan['legend'][c] for c in row] for row in plan['rows']])
paint=B.material_paints(mat.ravel(),B._pieces_lib())
print(json.dumps([m for m,p in sorted(paint.items(),key=lambda item:item[1].get('order',0)) if p.get('fn')=='dirt']))
"""
        results = []
        for seed in ('0', '2', '7', '42'):
            env = dict(os.environ, PYTHONHASHSEED=seed)
            results.append(json.loads(subprocess.check_output([sys.executable, '-c', code], cwd=S.ROOT, env=env)))
        self.assertEqual(results, [['worn', 'path']] * len(results))

    def test_authored_paint_order_overrides_the_canonical_tie(self):
        from scripts.art.kit import bake as B
        lib = {'path': {'terrain': {'paint': {'fn': 'dirt', 'order': 0}}},
               'worn': {'terrain': {'paint': {'fn': 'dirt', 'order': 2}}}}
        paint = B.material_paints(['worn', 'path', 'worn'], lib)
        self.assertEqual(list(paint), ['worn', 'path'])
        self.assertEqual([m for m,p in sorted(paint.items(),key=lambda item:item[1].get('order',0))], ['path', 'worn'])


class OneShadowPerBuilding(unittest.TestCase):
    """No structure draws two shadows (Claude A, 8 Nov, on #435 and #436): every piece the house
    builder draws (a zone plan's building or a set's, the Act 1 mill) casts its volume's shadow and
    nothing else, in the index (no ellipse beside the mask), in the piece (cast_shadow baked or
    none, never a sprite silhouette) and in the bake (VOL.bake_cast takes it, so no other cast is
    laid)."""

    @classmethod
    def setUpClass(cls):
        from scripts.art.kit import props as PR
        cls.PR = PR
        cls.idx = json.load(open(os.path.join(S.ROOT, 'game', 'kit', 'props', 'index.json')))
        cls.lib = {}
        for kind in ('prop', 'structure'):
            d = os.path.join(S.ROOT, 'game', 'kit', 'pieces', kind)
            for f in sorted(os.listdir(d)):
                if f.endswith('.json'):
                    p = json.load(open(os.path.join(d, f)))
                    cls.lib[p['id']] = p
        cls.buildings = sorted(k for k, p in cls.lib.items() if p.get('variants') and cls.PR.volume_look(p) is not None)

    def test_the_mill_and_the_houses_are_buildings(self):
        self.assertIn('mill_wheel', self.buildings)
        self.assertIn('crossroads_bakery', self.buildings)

    def test_each_building_has_its_volume_shadow_and_no_other(self):
        from scripts.art.native import volume as VOL
        for k in self.buildings:
            sh = self.idx[k].get('shadow') or {}
            self.assertEqual(sh.get('kind'), 'volume', k)
            self.assertIn('mask', sh, k)
            self.assertNotIn('size', sh, k)                 # no ellipse beside it
            cs = (self.lib[k].get('rendering') or {}).get('cast_shadow') or {}
            self.assertIn(cs.get('shape'), ('baked', 'none', None), k)
            self.assertTrue(VOL.bake_cast(np.zeros((8, 8), np.uint8), self.idx[k], (4, 4), 8, 8), k)

    def test_no_piece_asks_for_a_sprite_silhouette(self):
        # the silhouette shadow was the mill's alone and the mill is a building now: a piece that
        # asked for one would get no shadow at all
        for k, p in self.lib.items():
            cs = (p.get('rendering') or {}).get('cast_shadow') or {}
            self.assertNotEqual(cs.get('shape'), 'sprite', k)

    def test_only_buildings_carry_volume_shadows(self):
        vol = sorted(k for k, e in self.idx.items() if (e.get('shadow') or {}).get('kind') == 'volume')
        self.assertEqual(vol, [k for k in self.buildings if k in self.idx])


class CrownMaskConsumers(unittest.TestCase):
    """Only a tree's crown mask reaches the crown consumers: the bake's variant context, its
    drawing pass and the detail bar's crown-shadow region. A non-tree mask (a house's volume, the
    Act 1 mill's among them) reaches none of them."""

    TREE = 'woodland_oak'

    @classmethod
    def setUpClass(cls):
        cls.idx = json.load(open(os.path.join(S.ROOT, 'game', 'kit', 'props', 'index.json')))
        # every masked prop that is not a tree: the houses' volumes (house shadows, the Act 1 mill's
        # among them); the mill when it is there, else the first of them
        cls.others = sorted(k for k, e in cls.idx.items()
                            if 'mask' in (e.get('shadow') or {}) and e.get('role') != 'tree')
        cls.OTHER = 'mill_wheel' if 'mill_wheel' in cls.others else (cls.others or [None])[0]

    def _plan(self, *pieces):
        at = {self.TREE: [456, 264]}
        return {'legend': {'.': 'lawn'}, 'rows': ['.' * 24] * 16,
                'pieces': [{'id': p, 'piece': p, 'at': at.get(p, [192, 300])} for p in pieces]}

    def test_the_role_names_trees_not_masks(self):
        from scripts.art.kit import bake as BK
        self.assertTrue(self.others)
        for k in self.others:
            self.assertFalse(BK.is_crown_mask(self.idx[k]), k)
        trees = [k for k, e in self.idx.items() if e.get('role') == 'tree']
        self.assertIn(self.TREE, trees)
        for k in trees:
            self.assertTrue(BK.is_crown_mask(self.idx[k]), k)
        # a house's volume mask is not a crown wherever it appears, nor a tree without a mask
        house = {'role': 'house', 'shadow': {'kind': 'volume', 'mask': {'png': 'res://x.png', 'offset': [0, 0]}}}
        self.assertFalse(BK.is_crown_mask(house))
        self.assertFalse(BK.is_crown_mask({'role': 'tree', 'shadow': {}}))
        self.assertFalse(BK.is_crown_mask(None))

    def test_a_non_tree_mask_gives_no_tree_variant_context_and_a_tree_still_does(self):
        from scripts.art.kit import bake as BK
        for k in self.others:
            self.assertFalse(BK.crown_cells(self._plan(k)['pieces'], self.idx, 16, 24).any(), k)
        c = BK.crown_cells(self._plan(self.OTHER, self.TREE)['pieces'], self.idx, 16, 24)
        self.assertEqual([tuple(int(v) for v in p) for p in zip(*np.nonzero(c))], [(263 // 24, 456 // 24)])
        # and bake itself takes its tree context from that test (spied through a real bake)
        seen, orig = [], BK.crown_cells
        try:
            BK.crown_cells = lambda *a: seen.append(orig(*a)) or seen[-1]
            BK.bake(self._plan(self.OTHER, self.TREE))
        finally:
            BK.crown_cells = orig
        self.assertEqual(len(seen), 1)
        self.assertTrue((seen[0] == c).all())

    def test_a_non_tree_mask_gives_no_crown_shadow_review_and_a_tree_still_does(self):
        from scripts.art.kit import detail_bar as DB
        H, W = 16 * 24, 24 * 24
        for k in self.others:
            self.assertFalse(DB.regions(self._plan(k), H, W)['shadow'].any(), k)
        tree = DB.regions(self._plan(self.TREE), H, W)['shadow']
        self.assertTrue(tree.any())
        self.assertTrue((DB.regions(self._plan(self.OTHER, self.TREE), H, W)['shadow'] == tree).all())

    def test_the_bake_and_the_bar_lay_the_crown_mask_the_runtime_lays(self):
        # SUN2 (Matt, 28 Nov: "Yes, switch it"): the bake lays a tree's crown mask with its steps,
        # exactly the runtime's (kit compose.shadows), the placed variant's own mask where it has one,
        # and the detail bar's shadow region is that mask
        from scripts.art.kit import bake as BK, compose as CK, detail_bar as DB
        H, W = 16 * 24, 24 * 24
        # a tree whose placed variant carries its own mask, different from the piece's, so ignoring
        # the variant would lay the wrong one
        def cast(pid, vid):
            out = np.zeros((H, W), np.uint8)
            BK.crown_cast(out, self.idx[pid], vid, [288, 200], W, H)
            return out
        pid, vid = next((k, vk) for k, e in sorted(self.idx.items()) if BK.is_crown_mask(e)
                        for vk, vv in sorted((e.get('variants') or {}).items())
                        if ((vv or {}).get('shadow') or {}).get('png') not in (None, e['shadow']['mask']['png'])
                        and not (cast(k, vk) == cast(k, None)).all())
        for plan in (self._plan(self.TREE),
                     {'legend': {'.': 'lawn'}, 'rows': ['.' * 24] * 16,
                      'pieces': [{'id': pid, 'piece': pid, 'at': [288, 200], 'variant': vid}]}):
            pc = plan['pieces'][0]
            lv = np.zeros((H, W), np.uint8)
            BK.crown_cast(lv, self.idx[pc['piece']], pc.get('variant'), pc['at'], W, H)
            live = CK.shadows(plan['pieces'], H, W)
            self.assertTrue((lv > 0).any())
            self.assertTrue((lv == live).all(), (pc['piece'], int((lv != live).sum())))
            self.assertTrue((DB.regions(plan, H, W)['shadow'] == (live > 0)).all())
        # the piece's own mask is a different shadow: the variant was read
        self.assertFalse((cast(pid, None) == lv).all(), (pid, vid))

    @staticmethod
    def _soft_want(fam, before, lvl, y, x):
        """The tone a crown's shade (lay_levels soft=True) leaves (the audits of #548): water from 3 up
        one tone, the thread (1) and tone 0 kept, the body (2) a checker of 1 and 2 on the river's own
        parity; earth and path one tone, never below 1 (Matt, 29 Nov); anything else the full steps."""
        if before >= 6:
            return before
        if fam.startswith('water'):
            if before >= 3:
                return before - 1
            return 1 if before == 2 and (y + x) % 2 == 0 else before
        if fam.startswith(('earth', 'path')):
            return max(before - 1, min(before, 1))
        return max(before - lvl, 0)

    def test_a_shadow_on_water_darkens_within_the_water_s_ramp(self):
        # SUN2: a shadow over a river never reaches the near-black navy (tone 0); a texel already at
        # 0 keeps it. A house's volume (lay_levels) stops water at tone 1; a crown's shade
        # (soft=True) keeps each material's marks (_soft_want), on every sibling family
        from scripts.art.native import compose as CO, volume as VO
        from scripts.art.native.palette import FI
        fams = ('water', 'water_warm', 'water_cool', 'earth', 'earth_warm', 'earth_cool', 'path', 'path_warm',
                'path_cool', 'grass', 'grass_warm')
        # each family on two rows, so the water body's checker meets both parities
        rows = [f for f in fams for _ in (0, 1)]
        codes = np.array([[FI[f] * 8 + t for t in (1, 2, 3, 4, 5, 0)] for f in rows])
        self.assertEqual(set(VO.SOFT_FAMS), set(fams[:9]))
        for soft, lvl in ((False, 3), (False, 1), (True, 2), (True, 1)):
            G = CO.ground_from_codes(codes, 3)
            before = G.tone.copy()
            VO.lay_levels(G, before, np.full(codes.shape, lvl, np.uint8), soft=soft)
            for y, f in enumerate(rows):
                for x in range(codes.shape[1]):
                    b = int(before[y, x])
                    if soft:
                        want = self._soft_want(f, b, lvl, y, x)
                    elif f.startswith('water'):
                        want = max(b - lvl, min(b, 1))
                    else:
                        want = max(b - lvl, 0)
                    self.assertEqual(int(G.tone[y, x]), want, (soft, lvl, f, b, y, x))

    def test_a_crown_s_shade_keeps_the_river_s_bands_and_streaks(self):
        # the detail audit of #548, F1, on a painted river: under a crown's core the deep thread stays
        # the darkest band, the body is a checker half a step down and the lit streaks a tone down
        from scripts.art.native import compose as CO, softground as GD, volume as VO
        from scripts.art.native.palette import FI
        H, W = 160, 120
        m = np.zeros((H, W), bool)
        m[:, 30:90] = True
        cv = GD.lawn(H, W, 977)
        GD.water(cv, m, 402, bank_h=10, flow='auto', stones=0.0)
        G = CO.ground_from_codes(cv, 3)
        before = G.tone.copy()
        lv = np.zeros((H, W), np.uint8)
        lv[40:120, :] = 2
        VO.lay_levels(G, before, lv, soft=True)
        wat = np.isin(G.fam, [FI[f] for f in VO.WATER_FAMS]) & (lv == 2) & (before < 6)
        self.assertGreater(int(wat.sum()), 1000)
        share = np.bincount(G.tone[wat], minlength=8) / wat.sum()
        self.assertLessEqual(share.max(), 0.7, share)
        lit = wat & (before >= 3)
        self.assertGreater(int(lit.sum()), 0)
        self.assertTrue((G.tone[lit] == before[lit] - 1).all())
        self.assertTrue((G.tone[wat & (before == 1)] == 1).all())
        # the body's checker on the parity of the river's own depth fade (softground.water)
        body = wat & (before == 2)
        even = (np.indices((H, W)).sum(0) % 2) == 0
        self.assertTrue((G.tone[body & even] == 1).all())
        self.assertTrue((G.tone[body & ~even] == 2).all())
        self.assertGreater(int((body & even).sum()), 200)
        self.assertTrue((G.tone[wat & (before > 0)] > 0).all())

    def test_the_woodland_s_shaded_river_is_never_one_slab(self):
        # the detail audit of #548, F1, on the real woodland bake: in every crown-shaded stretch of
        # water over 500 texels no one tone holds more than 70 %, and the thread stays apart
        from scipy import ndimage as ndi
        from scripts.art.kit import bake as BK
        from scripts.art.native.palette import LUT, FI
        from PIL import Image
        plan = json.load(open(os.path.join(BK.ZONES, 'woodland_kit.json')))
        rgb = np.asarray(Image.open(BK.out_path('woodland_kit')).convert('RGB')).astype(np.int64)
        H, W = rgb.shape[:2]
        lv = np.zeros((H, W), np.uint8)
        for p in plan['pieces']:
            e = self.idx.get(p['piece']) or {}
            if BK.is_crown_mask(e):
                BK.crown_cast(lv, e, p.get('variant'), p['at'], W, H)
        key = rgb[..., 0] * 65536 + rgb[..., 1] * 256 + rgb[..., 2]
        tone = np.full((H, W), -1, np.int64)
        for f in ('water', 'water_warm', 'water_cool'):
            for t in range(6):
                r, g, b = (int(v) for v in LUT[FI[f] * 8 + t][:3])
                tone[key == r * 65536 + g * 256 + b] = t
        lab, n = ndi.label((tone >= 0) & (lv > 0))
        big = 0
        for k in range(1, n + 1):
            blob = lab == k
            if blob.sum() < 500:
                continue
            big += 1
            share = np.bincount(tone[blob], minlength=6) / blob.sum()
            self.assertLessEqual(share.max(), 0.7, (k, int(blob.sum()), share.round(2).tolist()))
            self.assertGreater(share[2], 0.2, share.round(2).tolist())
        self.assertGreaterEqual(big, 3)

    def test_the_bake_lays_a_crown_soft_on_path_and_water(self):
        # the logic audit of #548 (M6): a tree over a river and a path, baked: under its shade no
        # water texel steps more than one tone and no path texel reaches tone 0, as lay_levels(soft)
        # gives; a bake that lays the crowns with the full steps fails
        from scripts.art.kit import bake as BK
        from scripts.art.native import compose as CO, volume as VO
        from scripts.art.native.palette import FI
        plan = {'legend': {'.': 'lawn', '~': 'water', '#': 'path'},
                'rows': ['......~~~.###...'] * 10,
                'pieces': [{'id': 'oak', 'piece': self.TREE, 'at': [96, 120]}]}
        seen, g0 = {}, CO.ground_from_codes

        def ground(*a, **k):
            G = g0(*a, **k)
            seen['G'], seen['before'] = G, G.tone.copy()
            return G
        try:
            CO.ground_from_codes = ground
            BK.bake(plan)
        finally:
            CO.ground_from_codes = g0
        G, before = seen['G'], seen['before']
        H, W = G.tone.shape
        lv = np.zeros((H, W), np.uint8)
        BK.crown_cast(lv, self.idx[self.TREE], None, [96, 120], W, H)
        names = np.array(G.fams, dtype=object)[G.fam]
        far = np.ones((H, W), bool)
        far[100:132, 40:160] = False                      # leave the trunk's foot and its contact out
        wat = np.isin(names, VO.WATER_FAMS) & (lv == 2) & far & (before < 6)
        path = np.isin(names, ('path', 'path_warm', 'path_cool')) & (lv == 2) & far & (before < 6)
        self.assertGreater(int(wat.sum()), 200)
        self.assertGreater(int((path & (before == 1)).sum()) + int((wat & (before >= 3)).sum()), 0)
        self.assertTrue((before[wat] - G.tone[wat] <= 1).all())
        self.assertTrue((before[path] - G.tone[path] <= 1).all())
        self.assertTrue((G.tone[path & (before > 0)] > 0).all())
        self.assertTrue((G.tone[wat & (before > 0)] > 0).all())

    def test_under_a_crown_alone_the_path_keeps_its_lit_clods(self):
        # the audits of #548: screen.ground_detail_hd's close clods (step 2b) follow the other casts
        # only (path_shade): a path under nothing but a crown is the same ground, before its shade,
        # as with no tree at all; and its core keeps the clods a tone apart (no one-tone slab)
        from scipy import ndimage as ndi
        from scripts.art.kit import bake as BK
        from scripts.art.native import compose as CO
        g0 = CO.ground_from_codes

        def ground_of(plan):
            seen = {}

            def ground(*a, **k):
                G = g0(*a, **k)
                seen['G'], seen['before'] = G, G.tone.copy()
                return G
            try:
                CO.ground_from_codes = ground
                BK.bake(plan)
            finally:
                CO.ground_from_codes = g0
            return seen['G'], seen['before']
        rows = ['....#####.......'] * 10
        G, before = ground_of({'legend': {'.': 'lawn', '#': 'path'}, 'rows': rows,
                               'pieces': [{'id': 'oak', 'piece': self.TREE, 'at': [48, 120]}]})
        _G0, before0 = ground_of({'legend': {'.': 'lawn', '#': 'path'}, 'rows': rows, 'pieces': []})
        H, W = before.shape
        lv = np.zeros((H, W), np.uint8)
        BK.crown_cast(lv, self.idx[self.TREE], None, [48, 120], W, H)
        names = np.array(G.fams, dtype=object)[G.fam]
        far = np.ones((H, W), bool)
        far[96:132, :] = False                            # the trunk's foot, its contact and its sprite
        path = np.isin(names, ('path', 'path_warm', 'path_cool')) & (lv > 0) & far
        path &= ndi.binary_erosion(path, iterations=3)
        self.assertGreater(int(path.sum()), 300)
        self.assertTrue((before[path] == before0[path]).all(), int((before[path] != before0[path]).sum()))
        core = path & (lv == 2) & (before < 6)
        share = np.bincount(G.tone[core], minlength=8) / max(1, core.sum())
        self.assertLessEqual(share.max(), 0.7, share.round(2).tolist())


class FootprintShadows(unittest.TestCase):
    """The footprint shadow rule (Frostline audit Z4, 12 Nov; the audit of #479, round 2;
    props.footprint_shadow). Measured on what the ground shows: every variant of every prop that
    casts a plain shadow is laid alone by the reference renderer (compose.shadows, which the Godot
    ground is pinned to match) with its picture over it, and the picture is measured here on its
    own (its columns' lowest opaque rows, its height above the foot), not with the generator's code:

    - the shadow shows below the picture's base: in one of the two rows under each standing column's
      lowest opaque texel across at least 80 % of the standing columns, and 3 texels of core tone
      under some standing column (house-style 6, eastward-edges 7.1);
    - nothing lies west of the picture, nor west of where it stands (a standing prop);
    - the cast reaches east at least the sun's throw of the picture's height, less 3 texels (a lower
      bound, B6: the closing used to blunt the tips) and a north-south run's band at least the throw of
      its east-west section's height;
    - every part of a shadow at least 3 texels thick keeps a core two steps down (B7).

    On main (59c5a033) the centred ellipses fail on geometry (they reach west and fall short east);
    on round 1 (4929abf0) the contact hid under the pictures and b1 to b5, the cairn's toppled stones
    and the gates' open leaves lay on the first variant's mask."""

    AT = (400, 400)
    SIZE = (800, 800)
    STAND = 6                # a column stands when its lowest opaque row lies within 6 texels of the foot

    @classmethod
    def setUpClass(cls):
        from PIL import Image
        from scripts.art.kit import compose as CO
        from scripts.art.sun import CAST
        cls.CO, cls.CAST, cls.Image = CO, CAST, Image
        cls.idx = json.load(open(os.path.join(S.ROOT, 'game', 'kit', 'props', 'index.json')))
        CO._INDEX = cls.idx
        CO._MASKS.clear()
        cls.lib, cls.pieces = {}, {}
        for f in S.piece_files():
            p = json.load(open(f))
            cls.lib[p['id']] = p
            cs = (p.get('rendering') or {}).get('cast_shadow') or {}
            e = cls.idx.get(p['id'])
            # a tree casts its crown (crown_shadow) and a house its volume (volume_shadow): not this rule
            if cs.get('shape') == 'ellipse' and p.get('variants') and e and e.get('role') != 'tree' \
                    and (e.get('shadow') or {}).get('kind') != 'volume':
                cls.pieces[p['id']] = p
        cls._cache = {}

    def _alpha(self, res):
        return np.asarray(self.Image.open(os.path.join(S.ROOT, 'game', res[len('res://'):])).convert('RGBA'))[..., 3] > 0

    def lay(self, pid, vid):
        """(shadow steps, picture mask, picture top-left) for one variant laid alone at AT."""
        if (pid, vid) not in self._cache:
            v = self.idx[pid]['variants'][vid]
            sh = self.CO.shadows([{'id': 'x', 'piece': pid, 'at': list(self.AT), 'variant': vid}], *self.SIZE)
            a = self._alpha(v['png'])
            x0, y0 = int(self.AT[0] - v['foot'][0]), int(self.AT[1] - v['foot'][1])   # as render_zone lays it
            pic = np.zeros(self.SIZE, bool)
            pic[y0:y0 + a.shape[0], x0:x0 + a.shape[1]] = a
            self._cache[(pid, vid)] = (sh, pic, (x0, y0), a)
        return self._cache[(pid, vid)]

    def standing(self, pid, vid):
        """The picture's standing columns (zone x) and each one's lowest opaque row + 1 (zone y)."""
        sh, pic, (x0, y0), a = self.lay(pid, vid)
        fy = self.AT[1]
        out = []
        for c in range(a.shape[1]):
            rows = np.nonzero(a[:, c])[0]
            if len(rows) and y0 + rows.max() + 1 >= fy - self.STAND:
                out.append((x0 + c, y0 + rows.max() + 1))
        return out

    def variants(self):
        for pid, p in sorted(self.pieces.items()):
            for v in p['variants']:
                yield pid, v['id']

    def test_no_plain_ellipse_shadow_is_left(self):
        self.assertGreater(len(self.pieces), 100)
        for k, e in self.idx.items():
            sh = e.get('shadow') or {}
            self.assertNotIn('size', sh, '%s still casts a centred ellipse' % k)

    def test_every_variant_has_its_own_mask(self):
        for pid, vid in self.variants():
            self.assertIn('shadow', self.idx[pid]['variants'][vid], '%s %s lies on another variant\'s mask' % (pid, vid))

    def test_the_contact_shows_under_every_standing_picture(self):
        thin, short = [], []
        for pid, vid in self.variants():
            sh, pic, _, _ = self.lay(pid, vid)
            st = self.standing(pid, vid)
            m = re.match(r'^(?:fence_\w+?|wall_drystone)_(?:stile_)?([nesw]+)$', pid)
            if m and 's' in m.group(1):
                # a cell whose run goes on south: its picture's base is the next cell's, which carries it
                st = [(x, b) for x, b in st if b < self.AT[1] + 12]
            if not st:
                continue                       # a floating section (a rail between posts) touches nothing
            seen = sum(1 for x, b in st if (sh[b:b + 2, x] > 0).any() and not pic[b:b + 2, x].all())
            if seen < 0.8 * len(st):
                short.append('%s %s %d/%d' % (pid, vid, seen, len(st)))
            if not any((sh[b:b + 3, x] == 2).all() for x, b in st):
                thin.append('%s %s' % (pid, vid))
        self.assertEqual(short, [], 'shadow not visible under the base')
        self.assertEqual(thin, [], 'no 3 texels of core under any standing column')

    def test_nothing_lies_west(self):
        bad = []
        for pid, vid in self.variants():
            sh, pic, _, _ = self.lay(pid, vid)
            cols = np.nonzero((sh > 0).any(0))[0]
            west = np.nonzero(pic.any(0))[0].min()
            st = self.standing(pid, vid)
            # a standing prop casts nothing west of where it stands; a depth piece (a run, a gate's leaf,
            # the fold) nothing west of its picture
            depth = pid.startswith(('fence_', 'wall_drystone_')) or pid == 'brackens_fold_ruin'
            if st and not depth:
                # where it stands: its standing columns, or its solid box where that reaches further west
                rect = self.idx[pid].get('collision')
                stand = min(x for x, _ in st)
                west = max(west, min(stand, self.AT[0] + rect[0]) if rect else stand)
            if len(cols) and cols.min() < west:
                bad.append('%s %s %d' % (pid, vid, west - cols.min()))
        self.assertEqual(bad, [], 'reaches west')

    def _height(self, pid, vid):
        """The picture's height above its foot (texels)."""
        v = self.idx[pid]['variants'][vid]
        a = self._alpha(v['png'])
        return np.ceil(v['foot'][1]) - np.nonzero(a.any(1))[0].min()

    def test_the_cast_reaches_its_full_throw_east(self):
        kx, ky = self.CAST
        bad = []
        for pid, vid in self.variants():
            sh, pic, (x0, y0), a = self.lay(pid, vid)
            if not (sh > 0).any():
                bad.append('%s %s casts nothing' % (pid, vid))
                continue
            reach = np.nonzero((sh > 0).any(0))[0].max() + 1
            m = re.match(r'^(fence_(?:picket|rail|wattle)|wall_drystone)_ns$', pid)
            if m:
                # a north-south run: its band reaches the throw of its east-west section's height
                tw = self.idx[m.group(1) + '_ew']
                tv = vid if vid in tw['variants'] else next(iter(tw['variants']))
                need = self.AT[0] + 4.5 + kx * self._height(m.group(1) + '_ew', tv) * 0.8
            elif pid.startswith(('fence_', 'wall_drystone_')) or pid == 'brackens_fold_ruin':
                continue                   # corners, gates and the fold: their own regressions below
            elif (self.lib[pid].get('placement') or {}).get('role') in ('house', 'coop', 'shelter', 'sty', 'stall'):
                # its ground box swept up its height, cut at its front: the throw of the height (less the
                # box's depth the picture shows) or of the height whose shadow still lies behind the front
                rect = self.idx[pid]['collision']
                h = min(self._height(pid, vid) - rect[3], -rect[1] / ky)
                need = self.AT[0] + rect[0] + rect[2] + kx * h - 3
            else:
                # every opaque texel's throw from the foot line, the least a column's base can give
                ys, xs = np.nonzero(a)
                h = np.ceil(self.idx[pid]['variants'][vid]['foot'][1]) - 1 - ys
                need = (x0 + xs + 0.5 + kx * np.maximum(0, h)).max() - 3
            if reach < need:
                bad.append('%s %s %.0f short' % (pid, vid, need - reach))
        self.assertEqual(bad, [], 'the cast falls short east')

    def test_every_thick_shadow_keeps_a_core(self):
        from scipy import ndimage as ndi
        bad = []
        for pid, vid in self.variants():
            sh, _, _, _ = self.lay(pid, vid)
            lab, n = ndi.label(sh > 0)
            d = ndi.distance_transform_edt(sh > 0)
            for i in range(1, n + 1):
                part = lab == i
                if d[part].max() >= 2 and not (sh[part] == 2).any():
                    bad.append('%s %s' % (pid, vid))
        self.assertEqual(bad, [], 'a shadow 3 texels thick without a core')

    def test_regression_boulder_b5_casts_its_own_width(self):
        # round 1: b5 (84 wide) lay on b0's 41-wide mask
        st = self.standing('woodland_boulder', 'b5')
        sh, _, _, _ = self.lay('woodland_boulder', 'b5')
        xs = [x for x, b in st if (sh[b:b + 2, x] > 0).any()]
        self.assertGreaterEqual(max(xs) - min(xs) + 1, 0.8 * (max(x for x, _ in st) - min(x for x, _ in st) + 1))
        self.assertGreater(len(st), 60)
        b0, _, _, _ = self.lay('woodland_boulder', 'b0')
        self.assertGreater((sh > 0).sum(), 1.5 * (b0 > 0).sum())

    def test_regression_gate_open_w_casts_its_west_leaf(self):
        # round 1: open_w lay on open_e's mask, its leaf's shadow on the wrong side
        for pid in ('wall_drystone_gate_ns', 'fence_picket_gate_ns', 'fence_rail_gate_ns', 'fence_wattle_gate_ns'):
            w, _, _, _ = self.lay(pid, 'open_w')
            e, _, _, _ = self.lay(pid, 'open_e')
            cw = np.nonzero((w > 0).any(0))[0]
            ce = np.nonzero((e > 0).any(0))[0]
            self.assertLess(cw.min(), self.AT[0] - 30, pid)          # the leaf's shadow lies west of the run
            self.assertGreaterEqual(ce.min(), self.AT[0] - 14, pid)  # and open_e's none there (the run is 25 wide)
            self.assertGreater(ce.max(), self.AT[0] + 40, pid)       # open_e's leaf casts east

    def test_regression_hen_stands_on_its_shadow(self):
        # round 1: the hen's contact lay wholly under its picture
        for pid in ('farm_hen_white', 'farm_hen_brown', 'farm_hen_speckled'):
            sh, pic, _, _ = self.lay(pid, pid)
            st = self.standing(pid, pid)
            self.assertTrue(st, pid)
            self.assertTrue(all((sh[b:b + 2, x] > 0).any() for x, b in st), pid)
            self.assertGreater(((sh > 0) & ~pic).sum(), 60, pid)

    def test_no_stray_fragment(self):
        # R2-2: every visible piece of a standing prop's shadow touches its picture (the broken cart's
        # crates threw a detached 46-texel streak, the muck heap a 16-texel one)
        from scipy import ndimage as ndi
        bad = []
        for pid, vid in self.variants():
            if pid.startswith(('fence_', 'wall_drystone_')) or pid == 'brackens_fold_ruin':
                continue                   # a floating rail's shadow lies apart from it by right
            sh, pic, _, _ = self.lay(pid, vid)
            vis = (sh > 0) & ~pic
            lab, n = ndi.label(vis, structure=np.ones((3, 3)))
            near = ndi.binary_dilation(pic, iterations=1)
            for i in range(1, n + 1):
                if not (near & (lab == i)).any():
                    bad.append('%s %s %d texels' % (pid, vid, (lab == i).sum()))
        self.assertEqual(bad, [], 'a shadow fragment lies apart from its picture')

    def test_regression_cart_and_muck_heap_throw_no_streak(self):
        # round 2: a 46-texel streak off the cart's crates (south-west) and a 16-texel one off the heap
        from scipy import ndimage as ndi
        for pid, vid in (('brackens_cart_broken', 'still'), ('farm_muck_heap', 'farm_muck_heap')):
            sh, pic, _, _ = self.lay(pid, vid)
            vis = (sh > 0) & ~pic
            lab, n = ndi.label(vis, structure=np.ones((3, 3)))
            near = ndi.binary_dilation(pic, iterations=1)
            self.assertTrue(all((near & (lab == i)).any() for i in range(1, n + 1)), pid)
            # nothing south-west of the picture's lowest standing texel
            cols = np.nonzero(pic.any(0))[0]
            low = np.nonzero(pic[:, cols.min():cols.min() + 12].any(1))[0].max()
            self.assertFalse(vis[low + 8:, :cols.min() + 12].any(), pid)

    def test_regression_the_drove_well_casts_its_mass(self):
        # R2-2: the well's house stands on the box's back row, behind its trough; its shadow is a column
        # east of the block, not a thin wedge thrown from the trough's foot
        from scipy import ndimage as ndi
        kx, ky = self.CAST
        sh, pic, (x0, y0), a = self.lay('brackens_drove_well', 'still')
        rect = self.idx['brackens_drove_well']['collision']
        vis = (sh > 0) & ~pic
        east = np.nonzero(pic.any(0))[0].max() + 1
        back = self.AT[1] + int(rect[1])
        house = back - (y0 + np.nonzero(a.any(1))[0].min())        # how high the house stands over the back row
        self.assertGreater(vis[:, east:].sum(), 0.25 * kx * house * (rect[3] + ky * house))
        # beside the house (above the trough's front), not only south of the trough
        self.assertGreater(vis[back:self.AT[1] + int(rect[1] + rect[3]), east:].sum(), 100)
        self.assertGreaterEqual(ndi.distance_transform_edt(vis[:, east:]).max(), 4)   # a mass, not a sliver


    def test_a_building_casts_nothing_before_its_front(self):
        # eastward-edges 11.6 (Matt, 28 Nov: "Wedge, softer"): before the lit front, nothing but the
        # contact under the picture. South of the foot line only the wedge the front-east foot corner
        # throws: east of the sun's ray through that corner (the solid box's east wall on the foot
        # line), its west edge on the ray within 2 texels, reaching south of its box's front the sun's
        # throw of the building's height (less 3 texels), and ramped like every other edge (no core texel touches the lit ground)
        from scipy import ndimage as ndi
        from scripts.art.kit import props as PR
        kx, ky = self.CAST
        self.assertGreater(ky, 0)
        Y, X = np.mgrid[0:self.SIZE[0], 0:self.SIZE[1]] + 0.5
        fy = self.AT[1]
        n = 0
        for pid, vid in self.variants():
            if (self.lib[pid].get('placement') or {}).get('role') not in ('house', 'coop', 'shelter', 'sty', 'stall'):
                continue
            sh, pic, _, a = self.lay(pid, vid)
            col = self.idx[pid]['collision']
            xe = self.AT[0] + col[0] + col[2]
            before = (Y > fy) & (X < xe + kx / ky * (Y - fy))
            base = max(b for _, b in self.standing(pid, vid))
            self.assertFalse(((sh > 0) & before & (Y > base + 3)).any(), '%s casts before its front' % pid)
            east = np.nonzero(pic.any(0))[0].max() + 1
            self.assertFalse(((sh > 0) & before)[:, east:].any(), '%s casts before its front east of it' % pid)
            wedge = (sh > 0) & (Y > fy) & ~pic
            wedge[:, :east] = False
            rows = np.nonzero(wedge.any(1))[0]
            self.assertTrue(len(rows), '%s: no wedge south of its foot line' % pid)
            for r in rows:
                ray = xe + kx / ky * (r + 0.5 - fy)
                if ray > east + 1:
                    west = np.nonzero(wedge[r])[0].min() + 0.5
                    self.assertLess(west - ray, 2.0, '%s: the wedge leaves the ray at row %d' % (pid, r - fy))
            top = int(np.nonzero(a.any(1))[0].min())
            height = self.idx[pid]['variants'][vid]['foot'][1] - top - col[3]
            front = col[1] + col[3]                       # the box's front (a shelter's stands back of the foot)
            self.assertGreaterEqual(rows.max() + 1 - fy, front + ky * height - 3, '%s: the wedge falls short' % pid)
            # softer, as the houses (Matt, 28 Nov; detail audit of #545, round 2): along the wedge's far
            # tip the rim, never the core, meets the lit ground; at the foot corner the core stands on
            # the ground; the core lies only within props.CORE_W (6 world px) of the box's walls and is at most 40 %
            # of the column east of the picture
            un = np.hypot(kx, ky)
            along = ((X - xe) * kx + (Y - fy) * ky) / un
            tip = ndi.binary_dilation(before & ~pic, iterations=1) & (along >= 2 * PR.CORE_W)
            self.assertFalse(((sh >= 2) & tip)[:, east:].any(), '%s: its core meets the lit ground' % pid)
            r = fy + 1
            west = np.nonzero((sh[r] > 0) & ~before[r])[0]
            self.assertTrue(len(west) and sh[r, west.min()] == 2, '%s: no contact at the foot corner' % pid)
            box = np.zeros(self.SIZE, bool)
            box[int(fy + col[1]):int(fy + col[1] + col[3]), int(self.AT[0] + col[0]):int(xe)] = True
            far = ndi.distance_transform_edt(~box) > PR.CORE_W + 1
            self.assertFalse(((sh == 2) & far & ~pic).any(), '%s: core far from its walls' % pid)
            column = (sh > 0) & ~pic
            column[:, :east] = False
            share = (sh[column] == 2).mean()
            self.assertLessEqual(share, 0.40, '%s: a core slab (%.2f)' % (pid, share))
            self.assertTrue((sh[column] == 2).any(), '%s: no core in its column' % pid)
            n += 1
        self.assertGreaterEqual(n, 7)


class FenceRuns(unittest.TestCase):
    """R2-1 (the audit of #479, round 2): a fence or wall laid cell by cell is one band. Each cell's
    mask is cut from its run's (its arms run on past the cell before the ramp), so a five-cell run
    each way, for every fence, wall and stile kind, has a core unbroken along its middle three cells
    and no rim inside the band (every rim texel lies within the 6-texel rim of the band's edge), in what
    shows between the run's pictures."""

    AT = (400, 400)
    SIZE = (800, 800)

    @classmethod
    def setUpClass(cls):
        from scripts.art.kit import compose as CO
        cls.CO = CO
        cls.idx = json.load(open(os.path.join(S.ROOT, 'game', 'kit', 'props', 'index.json')))
        CO._INDEX = cls.idx
        CO._MASKS.clear()
        cls.cell = 24

    def runs(self):
        for fam in ('fence_picket', 'fence_rail', 'fence_wattle', 'wall_drystone'):
            yield fam + ' ns', [fam + '_s', fam + '_ns', fam + '_ns', fam + '_ns', fam + '_n'], 'ns'
            yield fam + ' ew', [fam + '_e', fam + '_ew', fam + '_ew', fam + '_ew', fam + '_w'], 'ew'
            if fam != 'wall_drystone':
                yield fam + ' ns posts', [fam + '_s', fam + '_ns', fam + '_ns', fam + '_ns', fam + '_n'], 'ns+post'
                yield fam + ' ew posts', [fam + '_e', fam + '_ew', fam + '_ew', fam + '_ew', fam + '_w'], 'ew+post'
        yield 'rail stile ns', ['fence_rail_s', 'fence_rail_ns', 'fence_rail_stile_ns', 'fence_rail_ns', 'fence_rail_n'], 'ns'
        yield 'rail stile ew', ['fence_rail_e', 'fence_rail_ew', 'fence_rail_stile_ew', 'fence_rail_ew', 'fence_rail_w'], 'ew'
        yield 'drystone stile ew', ['wall_drystone_e', 'wall_drystone_ew', 'wall_drystone_stile_ew', 'wall_drystone_ew', 'wall_drystone_w'], 'ew'

    def lay(self, ids, way):
        pcs = []
        for k, pid in enumerate(ids):
            vs = self.idx[pid]['variants']
            v = 'post' if way.endswith('+post') and 'post' in vs and k % 2 else ('plain' if 'plain' in vs else next(iter(vs)))
            d = (k - 2) * self.cell
            at = [self.AT[0], self.AT[1] + d] if way.startswith('ns') else [self.AT[0] + d, self.AT[1]]
            pcs.append({'id': 'r%d' % k, 'piece': pid, 'at': at, 'variant': v})
        pic = np.zeros(self.SIZE, bool)                    # what the run's pictures cover
        from PIL import Image
        for pc in pcs:
            ve = self.idx[pc['piece']]['variants'][pc['variant']]
            a = np.asarray(Image.open(os.path.join(S.ROOT, 'game', ve['png'][len('res://'):])).convert('RGBA'))[..., 3] > 0
            x0, y0 = int(pc['at'][0] - ve['foot'][0]), int(pc['at'][1] - ve['foot'][1])
            pic[y0:y0 + a.shape[0], x0:x0 + a.shape[1]] |= a
        return self.CO.shadows(pcs, *self.SIZE), pic

    def test_runs_join_into_one_band(self):
        from scipy import ndimage as ndi
        bad = []
        for name, ids, way in self.runs():
            for pid in ids:
                self.assertIn(pid, self.idx, pid)
            sh, pic = self.lay(ids, way)
            lo, hi = self.AT[1 if way.startswith('ns') else 0] - 24, self.AT[1 if way.startswith('ns') else 0] + 24
            win = np.zeros(sh.shape, bool)
            if way.startswith('ns'):
                win[lo:hi, :] = True
            else:
                win[:, lo:hi] = True
            if way.startswith('ns'):
                win[:, :self.AT[0] + 8] = False     # the band east of the run, not the posts' contacts under it
            win &= ~pic                             # what shows
            core = (sh == 2) & win
            along = core.any(1)[lo:hi] if way.startswith('ns') else core.any(0)[lo:hi]
            if not along.all():
                bad.append('%s: the core breaks at %d of 48' % (name, (~along).sum()))
            lab, n = ndi.label(core)
            near = ndi.binary_dilation(pic, iterations=1)
            for i in range(1, n + 1):
                if (lab == i).sum() <= 24 and (near & (lab == i)).any():
                    continue                   # a pocket of the shadow under a stile, seen between its legs
                ix = np.nonzero(lab == i)[0 if way.startswith('ns') else 1]
                if ix.min() > lo or ix.max() < hi - 1:
                    bad.append('%s: a core piece stops inside the run (%d to %d)' % (name, ix.min() - lo, ix.max() - lo))
                    break
            d = ndi.distance_transform_edt(sh > 0)
            inner = (sh == 1) & win & (d > 6)
            if inner.any():
                bad.append('%s: %d rim texels inside the band' % (name, inner.sum()))
        self.assertEqual(bad, [], 'a run laid cell by cell is not one band')


class Sun(unittest.TestCase):
    """One sun (game/data/sun.json, scripts/art/sun.py): the bake's projection, the kit's prop masks
    and the live ground read the same file, and its default is the painted zones' 0.46 east, 0.22 south."""

    def test_one_source(self):
        from scripts.art.sun import CAST, PATH
        from scripts.art.native import compose as NC
        self.assertEqual(tuple(json.load(open(PATH))['cast']), (0.46, 0.22))
        self.assertEqual(tuple(NC.SHADOW), CAST)
        idx = json.load(open(os.path.join(S.ROOT, 'game', 'kit', 'props', 'index.json')))
        for k, e in idx.items():
            sh = e.get('shadow') or {}
            if sh.get('kind') == 'footprint' or 'mask' in sh:
                # footprint, crown and volume masks alike (one fixed sun: shadows fall south-east)
                self.assertEqual(tuple(sh['sun']), CAST, '%s: masks made for another sun (run props)' % k)
        from scripts.art.native import volume as VO
        self.assertEqual((VO.KX, VO.KY), CAST)

    def test_crown_masks_fall_with_the_sun(self):
        # the geometry, not the label (logic audit of #545, F6): every tree variant's mask lies with
        # the sun from its foot (nothing more than 2 texels north of the foot row, its centroid within
        # 15 to 60 degrees of east towards south, and the sun's own angle is inside that band), and its
        # core touches the foot (within 3 texels, as the footprint rule's contact): no loose crown blob
        from PIL import Image
        from scripts.art.sun import CAST
        idx = json.load(open(os.path.join(S.ROOT, 'game', 'kit', 'props', 'index.json')))
        sun = np.degrees(np.arctan2(CAST[1], CAST[0]))
        self.assertTrue(15 <= sun <= 60)
        n = 0
        for k, e in idx.items():
            sh = e.get('shadow') or {}
            if e.get('role') != 'tree' or 'mask' not in sh:
                continue
            for vid, v in e['variants'].items():
                m = v.get('shadow') or sh['mask']
                mk = np.asarray(Image.open(os.path.join(S.ROOT, 'game', m['png'][len('res://'):])))
                ox, oy = m['offset']
                ys, xs = np.nonzero(mk)
                self.assertGreaterEqual(int((ys + oy).min()), -2, '%s %s: north of its foot' % (k, vid))
                ang = np.degrees(np.arctan2((ys + oy + 0.5).mean(), (xs + ox + 0.5).mean()))
                self.assertTrue(15 <= ang <= 60, '%s %s: centroid at %.1f degrees' % (k, vid, ang))
                cy, cx = np.nonzero(mk >= 2)
                self.assertTrue(len(cx), '%s %s: no core' % (k, vid))
                self.assertLessEqual(float(np.hypot(cx + ox + 0.5, cy + oy + 0.5).min()), 3.0,
                                     '%s %s: the core does not reach the foot' % (k, vid))
                n += 1
        self.assertGreaterEqual(n, 30)
        gd = open(os.path.join(S.ROOT, 'game', 'world', 'terrain', 'terrain_ground.gd')).read()
        self.assertIn('"res://data/sun.json"', gd)
        # the biomes' old copies are no longer read; they must not drift from the sun meanwhile
        for b in ('woodland', 'meadow'):
            proj = json.load(open(os.path.join(S.ROOT, 'scripts', 'art', 'biomes', b + '.json')))['shadow']['project']
            self.assertEqual(tuple(proj), CAST, b)
        for f in ('scripts/art/kit/props.py', 'scripts/art/native/compose.py'):
            src = open(os.path.join(S.ROOT, f)).read()
            self.assertNotIn("['project']", src, f)
            self.assertIn('from scripts.art.sun import CAST', src, f)


class FencesAndFarm(unittest.TestCase):
    """The fence cells close loops, the farmyard pieces carry what the enclosure rules read, the
    farm study built from kit pieces passes every check, and the pictures are what the painters
    draw (scripts/art/kit/fences.py, farm.py, enclosures.py, farm_study.py; 3 Nov)."""

    @classmethod
    def setUpClass(cls):
        from scripts.art.kit import enclosures as EN
        from scripts.art.kit import farm_study as FS
        cls.EN, cls.FS = EN, FS
        cls.lib = EN.library()
        cls.plan = FS.plan()

    def test_pictures_are_what_the_painters_draw(self):
        from scripts.art.kit import farm, fences
        self.assertEqual(fences.check(), 0)
        self.assertEqual(farm.check(), 0)

    def test_every_fence_cell_and_gate_exists_in_both_styles(self):
        for style in ('wattle', 'picket', 'rail'):
            for mask in range(1, 16):
                jn = ''.join(c for i, c in enumerate('nesw') if mask & (1 << i))
                b = self.lib['fence_%s_%s' % (style, jn)]['placement']['boundary']
                self.assertEqual(''.join(b['joins']), jn)
                self.assertFalse(b['gate'])
            for ax in ('ew', 'ns'):
                g = self.lib['fence_%s_gate_%s' % (style, ax)]
                self.assertTrue(g['placement']['boundary']['gate'])
                self.assertIn({'rel': 'on', 'what': 'route', 'note': g['placement']['requires'][0]['note']}, g['placement']['requires'])
                self.assertFalse(g['gameplay']['blocks_move'])

    def test_farm_pieces_carry_purpose_collision_and_enclosure(self):
        for pid in ('farm_hen_white', 'farm_hen_brown', 'farm_hen_speckled', 'farm_sheep', 'farm_sheep_graze', 'farm_sheep_lie',
                    'farm_coop', 'farm_shelter', 'garden_flower_border', 'crossroads_trough', 'crossroads_beds_dug',
                    'farm_cow', 'farm_calf', 'farm_horse', 'farm_pig', 'farm_goat', 'farm_goat_b', 'farm_sty', 'farm_wallow'):
            p = self.lib[pid]
            self.assertIn('purpose', p['placement'], pid)
            self.assertIn('enclosure', p['placement'], pid)
            self.assertIn('collision', p['geometry'], pid)
            self.assertIn('size_px', p['geometry'], pid)

    def test_the_farm_study_passes_every_check(self):
        from scripts.art.kit import relations as RL
        from scripts.review import kit_rules as KR
        self.assertEqual([f for f in KR.check_zone(self.plan) if f['severity'] == 'fault'], [])
        self.assertEqual(RL.check_zone(self.plan), [])
        self.assertEqual(self.EN.check_zone(self.plan, self.lib), [])
        from scripts.art.kit import placement_audit as PA
        self.assertEqual(PA.check_plan(self.plan), [])

    def test_the_farm_study_is_staged_clear(self):
        # every animal a cell inside its fence and off the gateway; nothing drawn over a fence
        # behind it or over another piece (Claude A's review of #430)
        self.assertEqual(self.FS.layout_faults(self.plan), [])

    def test_open_runs_empty_pens_and_missing_needs_are_caught(self):
        import copy

        def without(*ids):
            q = copy.deepcopy(self.plan)
            q['pieces'] = [x for x in q['pieces'] if x['id'] not in ids and not any(x['id'].startswith(i + '*') for i in ids)]
            return [f['message'] for f in self.EN.check_zone(q, self.lib)]
        self.assertTrue(any('meets no run' in m for m in without('run_9_12')))
        self.assertTrue(any('no coop' in m for m in without('coop')))
        self.assertTrue(any('holds nothing' in m for m in without('sheep_1', 'sheep_2', 'sheep_3', 'trough', 'hay', 'shelter')))
        self.assertTrue(any('meets no run' in m for m in without('fold_gate')))

    def test_paddocks_sties_and_goat_pens_need_what_their_stock_needs(self):
        # round 3: a paddock needs water and a field shelter, a sty's run a wallow and a trough
        # (the sty's own, in its wall), a goat pen a shelter and water
        import copy

        def without(*ids):
            q = copy.deepcopy(self.plan)
            q['pieces'] = [x for x in q['pieces'] if x['id'] not in ids]
            return [f['message'] for f in self.EN.check_zone(q, self.lib)]
        self.assertTrue(any('holds cattle but has no shelter' in m for m in without('pd_shelter')))
        self.assertTrue(any('holds horses but has no trough' in m for m in without('pd_trough')))
        self.assertTrue(any('holds pigs but has no wallow' in m for m in without('wallow')))
        # the sty is the run's north side: without it the run's end posts stand free
        self.assertTrue(any('sty_66_8' in m and 'standing free' in m for m in without('sty')))
        self.assertTrue(any('holds goats but has no shelter' in m for m in without('gt_shelter')))

    def test_a_stile_keeps_stock_in_and_stands_on_its_footpath(self):
        import copy
        from scripts.art.kit import relations as RL
        for sid in ('fence_rail_stile_ns', 'fence_rail_stile_ew'):
            st = self.lib[sid]
            self.assertTrue(st['placement']['boundary']['stile'])
            self.assertFalse(st['placement']['boundary']['gate'])
            self.assertFalse(st['gameplay']['blocks_move'])
        # the study's stile is in the paddock's north rails, on the footpath down column 44
        q = copy.deepcopy(self.plan)
        q['pieces'] = [x for x in q['pieces'] if x['id'] != 'paddock_44_2']
        self.assertTrue(any('meets no run' in f['message'] for f in self.EN.check_zone(q, self.lib)))
        q = copy.deepcopy(self.plan)
        q['rows'][2] = q['rows'][2][:44] + '.' + q['rows'][2][45:]
        self.assertTrue(any(f['message'].startswith('paddock_44_2: requires on route') for f in RL.check_zone(q)))

    def test_rail_fences_keep_cattle_and_hurdles_do_not(self):
        import copy
        q = copy.deepcopy(self.plan)
        for pc in q['pieces']:
            if pc['id'].startswith('paddock_') and pc['piece'].startswith('fence_rail_') and 'stile' not in pc['piece']:
                pc['piece'] = pc['piece'].replace('fence_rail_', 'fence_wattle_')
                pc.pop('variant', None)
        msgs = [f['message'] for f in self.EN.check_zone(q, self.lib)]
        self.assertTrue(any('holds cattle' in m and 'wattle fence' in m for m in msgs), msgs)

    def test_a_mixed_run_is_judged_stretch_by_stretch(self):
        # the Codex lead's review of #430: a sheep fold of wattle with one side in picket must
        # fault, though wattle alone would keep the sheep
        import copy
        q = copy.deepcopy(self.plan)
        swapped = 0
        for pc in q['pieces']:
            if pc['id'].startswith('fold_20_') and pc['piece'].startswith('fence_wattle_'):
                pc['piece'] = pc['piece'].replace('fence_wattle_', 'fence_picket_')
                swapped += 1
        self.assertGreater(swapped, 3)
        msgs = [f['message'] for f in self.EN.check_zone(q, self.lib)]
        self.assertTrue(any('holds sheep' in m and 'picket fence' in m for m in msgs), msgs)
        self.assertFalse(any('holds sheep' in m and 'picket fence' in m for m in
                             (f['message'] for f in self.EN.check_zone(self.plan, self.lib))))

    def test_kit_zones_have_no_enclosure_faults(self):
        zdir = os.path.join(S.ROOT, 'game', 'kit', 'zones')
        for f in sorted(os.listdir(zdir)):
            plan = json.load(open(os.path.join(zdir, f)))
            self.assertEqual(self.EN.check_zone(plan, self.lib), [], f)

    def test_the_loops_scenes_play_the_strip_over_or_instead_of_the_still(self):
        idx = json.load(open(os.path.join(S.ROOT, 'game', 'kit', 'props', 'index.json')))
        for pid, node in (('farm_hen_white', 'Idle'), ('farm_sheep_graze', 'Idle'), ('farm_cow', 'Idle'), ('farm_pig', 'Idle'),
                          ('waterfall_3_tall', 'Flow'), ('waterfall_1', 'Flow')):
            self.assertIn('anim', idx[pid], pid)
            with open(os.path.join(S.ROOT, 'game', 'kit', 'props', pid + '.tscn')) as f:
                text = f.read()
            self.assertIn('[node name="%s" type="Sprite2D" parent="."]' % node, text)
            self.assertIn('res://world/loop_fx.gd', text)
            self.assertIn('hframes = 8', text)
            self.assertEqual(idx[pid]['anim']['reduced_motion'], 'hold:0')

    def test_a_falls_first_frame_is_the_still_the_bake_draws(self):
        from scripts.art.kit import structures as ST
        from scripts.art.native.palette import C
        for c, drop in ((3, 2), (1, 1)):
            strip, (x0, y0, w, h) = ST.fall_frames(c, drop)
            wpx, face = c * 24, 48 * drop
            base = np.full((12 + face + 34, wpx + 48), C('water', 2), np.int32)
            ST.fall_sheet(base, 24, wpx, 12, 12 + face, seed=9 + c, rings=False)
            f0 = strip[:, :w]
            m = f0 >= 0
            np.testing.assert_array_equal(f0[m], base[y0:y0 + h, x0:x0 + w][m])
            self.assertEqual(strip.shape[1], w * ST.FALL_FRAMES)
            # every frame covers the same pixels (the loop never uncovers the baked pool)
            for k in range(1, ST.FALL_FRAMES):
                np.testing.assert_array_equal(strip[:, k * w:(k + 1) * w] >= 0, m)



class VillageCommons(unittest.TestCase):
    """The commons carry where they belong (needs, faces, avoid, points), the audit catches each
    one put in the wrong place, and the village-green study built from kit pieces passes every
    check (scripts/art/kit/commons.py, placement_audit.check_plan, village_study.py; 3 Nov)."""

    @classmethod
    def setUpClass(cls):
        from scripts.art.kit import placement_audit as PA
        from scripts.art.kit import village_study as VS
        cls.PA, cls.VS = PA, VS
        cls.plan = VS.plan()

    def _msgs(self, plan):
        return [f['message'] for f in self.PA.check_plan(plan)]

    def _moved(self, pid, at, **kw):
        import copy
        q = copy.deepcopy(self.plan)
        for pc in q['pieces']:
            if pc['id'] == pid:
                pc['at'] = list(at)
                pc.update(kw)
        return q

    def test_pictures_are_what_the_painter_draws(self):
        from scripts.art.kit import commons
        self.assertEqual(commons.check(), 0)

    def test_the_village_study_passes_every_check(self):
        from scripts.art.kit import enclosures as EN
        from scripts.art.kit import relations as RL
        from scripts.review import kit_rules as KR
        self.assertEqual([f for f in KR.check_zone(self.plan) if f['severity'] == 'fault'], [])
        self.assertEqual(RL.check_zone(self.plan), [])
        self.assertEqual(EN.check_zone(self.plan), [])
        self.assertEqual(self.PA.check_plan(self.plan), [])
        self.assertEqual(self.VS.layout_faults(self.plan), [])

    def test_washing_hangs_in_a_back_yard_not_before_the_door(self):
        # south of the cottage (before its door) it is within reach of the home but not its yard
        self.assertTrue(any(m.startswith('washing: needs a home') and 'yard' in m for m in self._msgs(self._moved('washing', (396, 312)))))
        self.assertTrue(any(m.startswith('washing: needs a home') for m in self._msgs(self._moved('washing', (396, 672)))))

    def test_firewood_needs_a_hearth(self):
        self.assertTrue(any(m.startswith('woodpile: needs a hearth') for m in self._msgs(self._moved('woodpile', (300, 672)))))
        self.assertTrue(any(m.startswith('block: needs a hearth') for m in self._msgs(self._moved('block', (300, 672)))))

    def test_a_bench_faces_something(self):
        self.assertTrue(any(m.startswith('bench: faces n') for m in self._msgs(self._moved('bench', (708, 432), facing='n'))))

    def test_a_fingerpost_points_along_its_junction(self):
        import copy
        q = copy.deepcopy(self.plan)
        for pc in q['pieces']:
            if pc['id'] == 'fingerpost':
                pc['piece'] = 'commons_fingerpost_esw'
        self.assertTrue(any('its arms point esw but the routes leave the junction nesw' in m for m in self._msgs(q)))
        self.assertTrue(any(m.startswith('fingerpost: a signpost stands at no junction') for m in self._msgs(self._moved('fingerpost', (204, 720)))))

    def test_lamps_and_lines_stay_out_of_wild_woods(self):
        import copy
        q = copy.deepcopy(self.plan)
        q['pieces'] = [pc for pc in q['pieces'] if pc['id'] not in ('cottage', 'herbalist', 'hut')]
        for k, (x, y) in enumerate(((300, 600), (372, 600), (300, 672), (372, 672))):
            q['pieces'].append({'id': 'tree_%d' % k, 'piece': 'woodland_oak', 'at': [x, y]})
        for pc in q['pieces']:
            if pc['id'] == 'lantern':
                pc['at'] = [348, 648]
        self.assertTrue(any(m.startswith('lantern: stands in wild woods') for m in self._msgs(q)))

    def test_existing_pieces_provide_what_the_logic_reads(self):
        lib = self.PA._files()
        for pid, tags in (('crossroads_fern_cottage', {'home', 'hearth'}), ('crossroads_smithy', {'hearth'}),
                          ('crossroads_well', {'feature', 'water'}), ('commons_pump', {'feature', 'water'})):
            self.assertTrue(tags <= set(json.load(open(lib[pid]))['placement'].get('provides', [])), pid)



class Thresholds(unittest.TestCase):
    """Doors, door paths, gates on paths and where fences meet buildings (thresholds.py; Matt's
    review of the farm study, 4 Nov): each rule catches its fault, and the fixed layout (the farm
    and village studies) passes."""

    @classmethod
    def setUpClass(cls):
        from scripts.art.kit import build as _B  # noqa: F401
        from scripts.art.kit import farm_study as FS
        from scripts.art.kit import thresholds as TH
        from scripts.art.kit import village_study as VS
        cls.FS, cls.TH, cls.VS = FS, TH, VS
        cls.plan = FS.plan()

    def _q(self, cells=(), pieces=None, drop=()):
        """The farm study with ground cells set ((col, row, letter), ...), pieces replaced by id and
        some removed."""
        import copy
        q = copy.deepcopy(self.plan)
        rows = [list(r) for r in q['rows']]
        for c, r, ch in cells:
            rows[r][c] = ch
        q['rows'] = [''.join(r) for r in rows]
        by = {pc['id']: pc for pc in (pieces or [])}
        q['pieces'] = [by.pop(pc['id'], pc) for pc in q['pieces'] if pc['id'] not in drop] + list(by.values())
        return q

    def _faults(self, q, check):
        return [f['message'] for f in self.TH.check_plan(q) if f['check'] == check]

    def test_the_studies_pass(self):
        self.assertEqual(self.TH.check_plan(self.plan), [])
        self.assertEqual(self.TH.check_plan(self.VS.plan()), [])

    def test_houses_carry_their_doors(self):
        from scripts.art.kit import enclosures as EN
        lib = EN.library()
        for pid in ('crossroads_hut', 'crossroads_bakery', 'crossroads_herbalist', 'crossroads_library', 'crossroads_north_cottages',
                    'crossroads_smithy', 'crossroads_fern_cottage'):
            ds = lib[pid]['geometry']['doors']
            self.assertTrue(ds and all(d['x'][0] < d['x'][1] for d in ds), pid)
            # a foot on the 4 world px grid (12 texels): every door's centre on the half-cell grid
            for d in ds:
                self.assertTrue(self.TH.on_half_grid(708 + (d['x'][0] + d['x'][1]) / 2.0), pid)

    def test_every_house_door_is_drawn_on_the_half_cell_grid(self):
        # the rule is in the drawing (houses.doors_on_grid in houses.building; Matt, 4 Nov: redesign the
        # doors, keep the houses): every look in every zone plan, its doors and a forge's mouth a whole
        # number of half cells (4 world px) from the front's middle, each moved at most 2 world px
        import glob
        from scripts.art.native import houses as HS
        seen = 0
        for f in sorted(glob.glob(os.path.join(S.ROOT, 'game', 'data', 'plans', '*.json'))):
            with open(f) as fh:
                p = json.load(fh)
            looks = (p.get('art') or {}).get('looks') or {}
            for b in p.get('buildings', []):
                if b['id'] not in looks:
                    continue
                look = dict(looks[b['id']], w=b['rect'][2], depth=b['rect'][3])
                s = HS.doors_on_grid(look)
                was = [look['door']] if isinstance(look.get('door'), (int, float)) else [d[0] for d in look.get('doors', [])]
                now = [s['door']] if isinstance(s.get('door'), (int, float)) else [d[0] for d in s.get('doors', [])]
                for a, b_ in zip(was, now):
                    seen += 1
                    self.assertEqual((b_ - look['w'] / 2.0) % 4, 0, b['id'])
                    self.assertLessEqual(abs(b_ - a), 2, b['id'])
        self.assertGreaterEqual(seen, 8)
        # and the drawing puts them there: the two that moved, built (centres in texels from the foot)
        from scripts.art.native import village as V
        with open(os.path.join(S.ROOT, 'game', 'data', 'plans', 'crossroads.json')) as fh:
            p = json.load(fh)
        rects = {b['id']: b['rect'] for b in p['buildings']}
        for bid in ('fern_cottage', 'smithy'):
            look = dict(p['art']['looks'][bid], w=rects[bid][2], depth=rects[bid][3])
            built = V.building(look, seed=look.get('seed', sum(map(ord, bid))), hd=True)
            self.assertTrue(built.info['doors'] and all(c % 12 == 0 for c in built.info['doors']), (bid, built.info['doors']))

    def test_a_door_path_is_centred_and_runs_straight_out(self):
        # one cell east of the door's centre line (the farm study's cottage path is columns 26 and 27)
        shifted = [(26, r, '.') for r in range(12, 19)] + [(28, r, '#') for r in range(12, 19)]
        self.assertTrue(any('the path from its door is centred at x=672' in m for m in self._faults(self._q(shifted), 'rules.door_path')))
        # centred at the door, but bending east in the first cell out
        bent = [(c, 13, '.') for c in (26, 27)] + [(28, 13, '#'), (29, 13, '#')]
        self.assertTrue(any('bends before it is a cell out' in m for m in self._faults(self._q(bent), 'rules.door_path')))
        # a door drawn off the half-cell grid (the fern cottage's before 4 Nov, 6 texels west) is told so
        import copy
        from scripts.art.kit import relations as RL
        lib = copy.deepcopy(RL.default_library())
        lib['crossroads_fern_cottage']['geometry']['doors'][0]['x'] = [v - 6 for v in lib['crossroads_fern_cottage']['geometry']['doors'][0]['x']]
        self.assertTrue(any('off the half-cell grid' in f['message'] for f in self.TH.check_plan(self.plan, lib)))

    def test_a_door_stays_clear(self):
        tub = {'id': 'tub', 'piece': 'crossroads_flower_tub', 'at': [648, 312]}
        self.assertTrue(any(m.startswith('tub stands in the doorway of cottage') for m in self._faults(self._q(pieces=[tub]), 'rules.door_clear')))
        bed = {'id': 'border_1', 'piece': 'garden_flower_border', 'at': [648, 312]}
        self.assertTrue(any(m.startswith('border_1 stands in the doorway') for m in self._faults(self._q(pieces=[bed]), 'rules.door_clear')))
        # beside the door (the study's borders) is clear
        self.assertEqual(self._faults(self.plan, 'rules.door_clear'), [])

    def test_a_gate_is_centred_on_its_path_and_paths_cross_only_at_gates(self):
        # the way to the chicken run one cell wide (column 5): its centre is half a cell off the gate's
        one = [(4, r, '.') for r in range(12, 19)]
        self.assertTrue(any(m.startswith('run_gate: the gate is centred at x=120, the path through it at x=132')
                            for m in self._faults(self._q(one), 'rules.gate_path')))
        # four cells wide: it runs through the fence beside the gate
        four = [(c, r, '#') for c in (6, 7) for r in range(12, 19)]
        self.assertTrue(any(m.startswith('run_7_12: a path runs through the fence') for m in self._faults(self._q(four), 'rules.path_through_fence')))
        # a path across the fold's west hurdles with no gate
        across = [(c, 6, '#') for c in range(6, 13)]
        self.assertTrue(any(m.startswith('fold_10_5: a path runs through the fence') or m.startswith('fold_10_6: a path runs through the fence')
                            for m in self._faults(self._q(across), 'rules.path_through_fence')))
        # a stile in a north-south run with a one-cell path across it: the run's cells centre on row lines
        stile = {'id': 'paddock_50_7', 'piece': 'fence_rail_stile_ns', 'at': [1212, 192], 'variant': 'plain'}
        path = [(c, 7, '#') for c in range(49, 53)]
        self.assertTrue(any('an even number of cells wide' in m for m in self._faults(self._q(path, [stile]), 'rules.gate_path')))

    def test_a_fence_meets_a_building_at_its_corners(self):
        # the v6 garden: its east side run three cells inside the cottage's east corner, before the façade
        inner = [dict(pc, id=pc['id'].replace('garden_34', 'garden_31'), at=[31 * 24, pc['at'][1]])
                 for pc in self.plan['pieces'] if pc['id'].startswith('garden_34_')]
        q = self._q(pieces=inner, drop=[pc['id'] for pc in self.plan['pieces'] if pc['id'].startswith('garden_34_')])
        self.assertTrue(any(m.startswith('garden_31_11: drawn in front of the façade of cottage') for m in self._faults(q, 'rules.fence_wall')))
        # its west side run a cell short of the west wall: a gap
        short = [dict(pc, id=pc['id'].replace('garden_25', 'garden_24'), at=[24 * 24, pc['at'][1]])
                 for pc in self.plan['pieces'] if pc['id'].startswith('garden_25_')]
        q = self._q(pieces=short, drop=[pc['id'] for pc in self.plan['pieces'] if pc['id'].startswith('garden_25_')])
        self.assertTrue(any(m.startswith('garden_24_11: its end post stands 24 texels off the wall') for m in self._faults(q, 'rules.fence_wall')))
        # at the corners (the study) they pass
        self.assertEqual(self._faults(self.plan, 'rules.fence_wall'), [])


class ToneAndNoise(unittest.TestCase):
    """No tone target met with speckle (Claude A's review of the v4 images): every farm and commons
    picture keeps isolated pixels at 4 % or less, and the animals and the commons keep their runs of
    3 pixels or fewer at 15 % or less (scripts/art/kit/tone_audit.py). Hens, 10 world px long,
    are drawn in 1 to 3 pixel features (an eye, a comb, a beak) and are not held to the speck share."""

    def test_no_picture_is_speckled(self):
        from scripts.art.kit import tone_audit as TA
        for p in TA.pictures():
            r = TA.measure(p)
            name = os.path.basename(p)
            self.assertLessEqual(r['isolated'], TA.ISOLATED_MAX, name)
            if ('commons' in p or name.startswith(('farm_cow', 'farm_calf', 'farm_horse', 'farm_pig', 'farm_goat', 'farm_sheep'))):
                self.assertLessEqual(r['specks'], TA.SPECKS_MAX, name)


class HouseVolume(unittest.TestCase):
    """Houses read as volumes (Matt, 4 Nov 11:45; eastward-edges 11, scripts/art/native/volume.py),
    at the measured depth: every crossroads house's eave band is 28 to 65 % darker than its wall
    (deep under thatch), its openings are set in (a dark head and west reveal, a lit east sliver),
    its east corner and foot are darker than its body, its cast shadow lies east, follows a gable's
    verges, never falls before the front, carries a three-step core, stays on the palette in the
    zone, the kit bake lays it with the same three steps as the zone painter and the runtime, and
    no picture is speckled."""

    @classmethod
    def setUpClass(cls):
        from scripts.art.native import houses as HS
        with open(os.path.join(S.ROOT, 'game', 'data', 'plans', 'crossroads.json')) as f:
            cls.plan = json.load(f)
        cls.looks, cls.built = {}, {}
        for b in cls.plan['buildings']:
            look = dict(cls.plan['art']['looks'].get(b['id'], {}))
            look.setdefault('w', b['rect'][2])
            look.setdefault('depth', b['rect'][3])
            look.pop('lawn_as', None)
            look.setdefault('seed', sum(map(ord, b['id'])))      # town.py's seed, so the cast sees the stack drawn
            cls.looks[b['id']] = look
            cls.built[b['id']] = HS.building(look, seed=look['seed'])

    def _lum(self, bl, y0, y1, x0=None, x1=None):
        """Mean luminance of the wall's own surface in rows y0..y1 (what stands off it, the openings
        and timber left out, unless a front is all timber)."""
        from scripts.art.native import village as V, volume as VO
        a, info = bl.base.a, bl.info
        L, R = info['L'], info['R']
        x0 = L + V.q(3) if x0 is None else x0
        x1 = R - V.q(3) if x1 is None else x1
        away = info['stood'].copy()
        for (ox0, oy0, ox1, oy1) in info['openings']:
            away[oy0 - V.q(2):oy1 + V.q(3), ox0 - V.q(2):ox1 + V.q(2)] = True
        if 'mouth' in info:
            cx, B, w, h = info['mouth']
            away[B - h - V.q(3):B, cx - w // 2 - V.q(2):cx + w // 2 + V.q(2)] = True
        t = a[y0:y1, x0:x1]
        ok = (t >= 0) & ~away[y0:y1, x0:x1]
        wall = ok & ~VO._form(t)
        ok = wall if wall.sum() > ok.sum() * 0.3 else ok
        return float(VO.lum()[t[ok]].mean())

    def test_every_house_has_its_eave_band_at_the_measured_depth(self):
        from scripts.art.native import village as V, volume as VO
        for hid, bl in self.built.items():
            info = bl.info
            roof = self.looks[hid].get('roof', 'slate')
            if 'gable' in info:
                # a front gable has no eave over its front: the band is the one its bargeboards throw
                # on the gable wall (B5's 3 to 4 px under a verge, eastward-edges 11.1), its line 28 to
                # 68 % darker than the wall a few texels further down, its fade still darker
                g = info['gable']
                a, Lm = bl.base.a, VO.lum()
                wall = g['wall'] & ~VO._form(a) & (a >= 0)
                wall = wall if wall.sum() > 0.3 * g['wall'].sum() else g['wall'] & (a >= 0)    # (a boarded gable)
                yb = info['y_eave'] - g['off'] + g['board']             # each column's first row under its board
                Y = np.arange(a.shape[0])[:, None]
                line = wall & (Y >= yb) & (Y < yb + VO.GABLE_BAND[0][0])
                fade = wall & (Y >= yb + VO.GABLE_BAND[0][0]) & (Y < yb + sum(n for n, _ in VO.GABLE_BAND))
                body = wall & (Y >= yb + V.q(3)) & (Y < yb + V.q(6))
                drop = 1 - Lm[a[line]].mean() / Lm[a[body]].mean()
                # B5's continuous line, about 72 % on boards; stone stops at its ramp's floor (54 to 60 %);
                # no texel of the line above 0.55 of the wall's median (round 2 of the audit, GR4)
                self.assertGreaterEqual(drop, 0.50, (hid, round(drop, 2)))
                self.assertLessEqual(drop, 0.90, (hid, round(drop, 2)))
                lt = line & ~g['finial'] & (a % 8 <= 5)
                self.assertLessEqual(float(Lm[a[lt]].max()), 0.55 * float(np.median(Lm[a[body & (a % 8 <= 5)]])), hid)
                self.assertLess(Lm[a[fade]].mean(), Lm[a[body]].mean() * 0.95, hid)
                continue
            e = VO.EAVE[roof]
            y = info['eave_top'] + VO.SOFFIT
            core = self._lum(bl, y, y + V.q(e['core']))
            ref = self._lum(bl, y + V.q(e['core'] + e['fade'] + 2), y + V.q(e['core'] + e['fade'] + 7))
            drop = 1 - core / ref
            self.assertGreaterEqual(drop, 0.28, (hid, round(drop, 2)))
            self.assertLessEqual(drop, 0.68, (hid, round(drop, 2)))
            if roof == 'thatch':
                # deep under the fringe: E 10 to 15 px, still darker at 4.6 world px down
                fade = self._lum(bl, y + V.q(e['core']), y + V.q(4.6))
                self.assertLess(fade, ref * 0.95, hid)

    def test_openings_are_recesses(self):
        from scripts.art.native import village as V, volume as VO
        Lm = VO.lum()
        n = 0
        for hid, bl in self.built.items():
            a = bl.base.a
            for m in bl.info['opening_shapes']:
                # the head follows the opening's top (round under an arch), the west reveal its side
                head = m & ~VO._shift(m, V.q(VO.RECESS[0]), 0)
                west = m & ~VO._shift(m, 0, V.q(VO.RECESS[1])) & ~head
                east = m & ~VO._shift(m, 0, -1) & ~head
                ys = np.nonzero(m.any(1))[0]
                low = m & (np.arange(m.shape[0])[:, None] >= (ys.min() + ys.max()) // 2)
                self.assertLess(Lm[a[head]].mean(), 0.8 * Lm[a[low]].mean(), hid)
                self.assertLess(Lm[a[west]].mean(), Lm[a[east]].mean(), hid)
                n += 1
        self.assertGreaterEqual(n, 12)

    def test_corners_and_foot_are_darker_than_the_body(self):
        from scripts.art.native import village as V, volume as VO
        for hid, bl in self.built.items():
            L, R, y_e, y_p = bl.info['wall']
            y0, y1 = bl.info['eave_top'] + V.q(9), y_p - V.q(VO.FOOT_AO)
            body = self._lum(bl, y0, y1, L + V.q(6), R - V.q(6))
            east = self._lum(bl, y0, y1, R - V.q(VO.CORNER_E), R)
            west = self._lum(bl, y0, y1, L, L + VO.ARRIS)
            footb = self._lum(bl, y_p - V.q(VO.FOOT_AO), y_p, L + V.q(6), R - V.q(6))
            self.assertLess(east, 0.9 * body, hid)
            self.assertGreater(west, east, hid)
            self.assertLess(footb, 0.92 * body, hid)

    def _wedge_and_bands(self, hid, look, lv, ox, oy, d=3.0):
        """Matt, 28 Nov ("Wedge, softer"), eastward-edges 11.6: nothing before the lit front (south of
        the foot line and west of the sun's ray through the front-east foot corner); south of the foot
        line the wedge that corner throws, its west edge on the ray (within 1.5 texels on every row)
        and reaching at least the sun's throw of the wall's eave; along it the rim (one tone) and the
        mid band (two) as along every edge; three tones only within CORE_W of the walls, touching the
        east wall, and no more than 40 % of the column that shows (B3: a 6 px core, 10 px of fade)."""
        from scipy import ndimage as ndi
        from scripts.art.native import volume as VO
        kx, ky = VO.KX, VO.KY
        self.assertGreater(ky, 0)
        h, w = lv.shape
        Xc = np.broadcast_to(np.arange(w)[None, :] + ox + 0.5, lv.shape)
        Yc = np.broadcast_to(np.arange(h)[:, None] + oy + 0.5, lv.shape)
        xe = look['w'] * d / 2
        m = lv > 0
        before = (Yc > 0) & (Xc < xe + kx / ky * Yc)
        self.assertFalse((m & before).any(), '%s: a shadow before the lit front' % hid)
        south = m & (Yc > 0)
        rows = np.nonzero(south.any(1))[0]
        self.assertTrue(len(rows), '%s: no wedge' % hid)
        self.assertEqual(list(rows), list(range(rows.min(), rows.max() + 1)), hid)
        self.assertLessEqual(float(Yc[rows.min(), 0]), 1.0, hid)
        for r in rows:
            west = float(Xc[r, np.nonzero(south[r])[0].min()])
            self.assertLess(abs(west - (xe + kx / ky * Yc[r, 0])), 1.5, '%s: the wedge leaves the ray' % hid)
        h_eave = look.get('wall_h', 40) - (4 if look.get('roof') == 'thatch' else 0.5)
        self.assertGreaterEqual(float(Yc[rows.max(), 0]) + 0.5, ky * h_eave * d - 1, '%s: the wedge falls short' % hid)
        # the bands: the house's own ground and the ground before the front count as inside; along the
        # wedge's diagonal the rim lies on its far tip (from twice CORE_W along the ray), never at the
        # corner, where the core stands on the ground (detail audit of #545, round 2: the contact)
        fp = (np.abs(Xc) < xe) & (Yc > -look['depth'] * d) & (Yc < 0)
        de = ndi.distance_transform_edt(np.pad(m | fp | before, 1))[1:-1, 1:-1]
        self.assertTrue((lv[m & (de <= VO.RIM * d)] == 1).all(), '%s: no rim along an edge' % hid)
        self.assertTrue((lv[m & (de <= (VO.RIM + VO.MID) * d)] <= 2).all(), '%s: the core meets an edge' % hid)
        un = np.hypot(kx, ky)
        along = ((Xc - xe) * kx + Yc * ky) / un
        tip = ndi.binary_dilation(before, iterations=2) & (along >= 2 * VO.CORE_W * d)
        self.assertTrue((m & tip).any() and (lv[m & tip] == 1).all(), '%s: no rim along the wedge\'s tip' % hid)
        r0 = rows.min()
        self.assertEqual(int(lv[r0, np.nonzero(south[r0])[0].min()]), 3, '%s: no contact at the foot corner' % hid)
        foot = m & (Yc < 0) & (Yc > -3 * d) & (Xc > xe) & (Xc < xe + 1)
        self.assertTrue(foot.any() and (lv[foot] == 3).all(), '%s: the wall\'s foot has no contact' % hid)
        core = lv == 3
        dw = ndi.distance_transform_edt(~fp)
        self.assertTrue((dw[core] <= VO.CORE_W * d).all(), '%s: three tones far from the wall' % hid)
        self.assertTrue((core & (Xc > xe) & (Xc < xe + 1.5)).any(), '%s: the core does not meet the east wall' % hid)
        shows = m & ~fp
        share = (core & shows).sum() / shows.sum()
        self.assertLessEqual(share, 0.40, '%s: a core slab (%.2f)' % (hid, share))
        self.assertGreaterEqual(share, 0.08, '%s: no core (%.2f)' % (hid, share))
        self.assertTrue(((lv == 2) & shows & (dw > VO.CORE_W * d)).any(), '%s: no two-tone band' % hid)
        self.assertTrue(((lv == 1) & shows & (dw > VO.MID_W * d)).any(), '%s: no one-tone band' % hid)

    def test_cast_shadow_lies_east_follows_the_roof_and_never_before_the_front(self):
        from scripts.art.native import volume as VO
        for hid, look in self.looks.items():
            lv, ox, oy = VO.house_cast(look, 3.0)
            h, w = lv.shape
            X = np.arange(w)[None, :] + ox
            Y = np.arange(h)[:, None] + oy
            self.assertEqual(set(np.unique(lv)), {0, 1, 2, 3}, hid)
            half = look['w'] * 3.0 / 2
            self._wedge_and_bands(hid, look, lv, ox, oy)
            self.assertFalse(((lv > 0) & (X < -half - 3 * 6)).any(), hid)
            east = (lv > 0) & (X > half)
            cols = np.nonzero(east.any(0))[0]
            self.assertGreaterEqual(int(X[0, cols.max()] - half), int(0.25 * 25 * 3), hid)
            if look.get('gable') == 'front' and VO.KY >= 0:
                # the sun leaning south (game/data/sun.json: shadows fall south-east): the column is
                # thrown by the roof, not by a box. Its east reach past the wall is the furthest throw
                # of the volume's solids (the eave's overhang plus kx times its height), and the
                # roofed cast covers more ground than the walls alone would throw
                vol = VO.volume_of(look)
                w = vol['w']
                reach = max((x - w / 2 + VO.KX * hh) * 3.0 for part in vol['parts'] for (x, g, hh) in part) - half
                self.assertLessEqual(abs(int(X[0, cols.max()] + 1 - half) - reach), 2, hid)
                walls = VO._hull(np.array([((x - w / 2 + VO.KX * hh) * 3.0, (g + VO.KY * hh) * 3.0)
                                           for (x, g, hh) in vol['parts'][0]]))
                Xc = np.broadcast_to(X + 0.5, lv.shape)
                Yc = np.broadcast_to(Y + 0.5, lv.shape)
                wall_only = VO._inside(walls, Xc, Yc) & (Yc < 0)
                self.assertGreater(int((lv > 0).sum()), int(wall_only.sum()) + 200, hid)
                self.assertGreater(int(((lv > 0) & ~wall_only).sum()), 200, hid)
            elif look.get('gable') == 'front':
                # a front gable's ridge runs back over the middle at the gable's height: its shadow
                # reaches furthest north there, more than over either eave
                north = [int(Y[np.nonzero(c)[0].min(), 0]) if c.any() else None for c in (lv > 0).T]
                cols = [i for i, v in enumerate(north) if v is not None]
                mid = int(np.argmin([north[i] for i in cols]))
                self.assertTrue(0 < mid < len(cols) - 1, hid)
                self.assertGreaterEqual(north[cols[0]] - min(north[i] for i in cols), 6, hid)
            elif not look.get('hip'):
                # a gable's verges: the outline reaches furthest east at the ridge's line
                reach = [int(X[0, np.nonzero(r)[0].max()]) if r.any() else None for r in east]
                rows = [r for r in reach if r is not None]
                self.assertGreaterEqual(max(rows) - rows[len(rows) // 8], 6, hid)
        # a stack beyond the roof's shadow shows as its own notch
        look = dict(self.looks['fern_cottage'], chimney=[70], chimney_h=30)
        look.pop('gable', None)        # (a stack standing off a side-gabled roof: a front gable's stays in its slope)
        lv, ox, oy = VO.house_cast(look, 3.0)
        base, _x, _y = VO.house_cast(dict(look, chimney=[]), 3.0)
        self.assertGreater(int((lv > 0).sum()), int((base > 0).sum()), 'notch')

    def test_cast_shadow_is_on_the_palette_in_the_zone(self):
        from PIL import Image
        from scripts.art.native import volume as VO
        from scripts.art.native.palette import to_rgba
        from scripts.art.native.palette import FAMS
        codes = np.array([[f * 8 + t for t in range(7)] for f in range(len(FAMS))]).reshape(1, -1)
        pal = {tuple(c) for c in to_rgba(codes)[0, :, :3]}
        with open(os.path.join(S.ROOT, 'game', 'zones', 'crossroads', 'kit.json')) as f:
            kit = json.load(f)
        g = np.asarray(Image.open(os.path.join(S.ROOT, 'game', 'zones', 'crossroads', 'art', 'ground.png')).convert('RGB'))
        for o in kit['objects']:
            if o['kind'] != 'building':
                continue
            lv, ox, oy = VO.house_cast(self.looks[o['id']], 3.0)
            m = VO.cast_at(lv, ox, oy, o['foot'], g.shape[1], g.shape[0]) > 0
            px = {tuple(c) for c in g[m]}
            self.assertTrue(px <= pal, (o['id'], sorted(px - pal)[:3]))

    def test_kit_index_lays_the_volume_shadow(self):
        from PIL import Image
        with open(os.path.join(S.ROOT, 'game', 'kit', 'props', 'index.json')) as f:
            idx = json.load(f)
        houses = ['crossroads_' + b['id'] for b in self.plan['buildings']]
        self.assertEqual(len(houses), 7)
        for k in houses:
            sh = idx[k]['shadow']
            self.assertEqual(sh.get('kind'), 'volume', k)
            m = np.asarray(Image.open(os.path.join(S.ROOT, 'game', sh['mask']['png'][len('res://'):])))
            self.assertTrue(set(np.unique(m)) <= {0, 1, 2, 3} and (m == 3).any(), k)
            # nothing before the lit front, the wedge east of the ray, the soft bands: as house_cast
            self._wedge_and_bands(k, self.looks[k[len('crossroads_'):]], m, *sh['mask']['offset'])

    def test_kit_bake_lays_the_volume_shadow_with_its_levels(self):
        """A house placed in a small kit plan and baked: its ground shadow per texel is the ground
        stepped down by the cast's level (1, 2, 3), as town.py paints it (one step per band,
        town.py's shade_masks and its third step) and as the kit's runtime path (compose.shadows,
        terrain_ground.gd) lays the index mask, on the same ground. Not a rim and a core."""
        import copy
        from scripts.art.kit import bake as BK
        from scripts.art.kit import compose as CK
        from scripts.art.native import compose as CO
        from scripts.art.native import volume as VO
        from scripts.art.native.palette import step
        at = [200, 240]
        plan = {'legend': {'.': 'lawn'}, 'rows': ['.' * 24] * 12,
                'pieces': [{'id': 'hut', 'piece': 'crossroads_hut', 'at': at}]}
        H, W = 12 * 24, 24 * 24
        seen = {}
        g0, c0 = CO.ground_from_codes, CO.cast_shadows

        def ground(codes, d):
            seen['G'] = g0(codes, d)
            return seen['G']

        def casts(G, cs, ts, things, d):
            seen['before'] = G.tone.copy()
            # the contact lines alone (under the foot, where the sprite stands), on a copy
            Gc = copy.copy(G)
            Gc.tone = G.tone.copy()
            c0(Gc, [], [], things, d)
            seen['contact'] = Gc.tone != G.tone
            c0(G, cs, ts, things, d)
        try:
            CO.ground_from_codes, CO.cast_shadows = ground, casts
            BK.bake(plan)
        finally:
            CO.ground_from_codes, CO.cast_shadows = g0, c0
        G, before, contact = seen['G'], seen['before'], seen['contact']
        fam = G.fam.astype(np.int64)
        codes0 = fam * 8 + before
        baked = fam * 8 + G.tone
        # town.py: the house's cast from its look (houses.building, the zone painter's own call)
        lv = VO.cast_at(*self.built['hut'].info['cast'], at, W, H).astype(np.int64)
        town = codes0.copy()
        for k in (0, 1, 2):
            town[lv > k] = step(town[lv > k], -1)
        # the runtime: the kit index's mask through compose.shadows, on the same ground
        sh = CK.shadows(plan['pieces'], H, W)
        self.assertTrue((sh == lv).all())
        runtime = np.where(sh > 0, step(codes0, -sh), codes0)
        # every cast texel but the contact line under the foot (which the sprite stands on)
        cmp_ = (lv > 0) & ~contact
        self.assertGreater(cmp_.sum(), 0.95 * (lv > 0).sum())
        self.assertEqual(set(np.unique(lv[cmp_])), {1, 2, 3})
        self.assertTrue((baked[cmp_] == town[cmp_]).all(), int((baked[cmp_] != town[cmp_]).sum()))
        self.assertTrue((baked[cmp_] == runtime[cmp_]).all(), int((baked[cmp_] != runtime[cmp_]).sum()))
        # the bands read: each level a further tone down, and nothing spills outside the cast
        drop = [float((before - G.tone)[cmp_ & (lv == k)].mean()) for k in (1, 2, 3)]
        self.assertLess(drop[0], drop[1])
        self.assertLess(drop[1], drop[2])
        out_ = (lv == 0) & ~contact
        self.assertTrue((G.tone[out_] == before[out_]).all())

    def test_no_new_speckle(self):
        from scripts.art.kit import tone_audit as TA
        for hid, bl in self.built.items():
            iso, _cl, specks = TA.noise(np.asarray(bl.base.rgba()))
            self.assertLessEqual(iso, TA.ISOLATED_MAX, hid)
            self.assertLessEqual(specks, TA.SPECKS_MAX, hid)


# the prop sets' own tests (scripts/art/kit/sets/), run with the kit's
from scripts.art.kit.sets.test_brackens import BrackensSet  # noqa: E402,F401
from scripts.art.kit.sets.test_act1 import Act1Set  # noqa: E402,F401



class RaidHurdles(unittest.TestCase):
    """Hale's hurdle barricade (scripts/art/kit/hurdles.py; Matt, 13 Nov: "what are those brown things on
    the track?"): the pictures are what the painter draws, on the house palette, one frame and foot for
    the three states, the run from wall to wall with a post at each end, chest high."""

    @classmethod
    def setUpClass(cls):
        from scripts.art.kit import hurdles
        cls.HU = hurdles
        cls.sheet = hurdles.sheet()

    def pic(self, state):
        import numpy as np
        from PIL import Image
        return np.asarray(Image.open(os.path.join(self.HU.ART, self.sheet['states'][state]['png'])).convert('RGBA'))

    def test_pictures_are_what_the_painter_draws(self):
        self.assertEqual(self.HU.check(), 0)

    def test_one_frame_and_foot_for_the_three_states(self):
        self.assertEqual(sorted(self.sheet['states']), ['battered', 'broken', 'standing'])
        for state in self.sheet['states']:
            a = self.pic(state)
            self.assertEqual([a.shape[1], a.shape[0]], self.sheet['frame'], state)
        self.assertEqual(self.sheet['span'], 48)

    def test_on_the_house_palette_with_hard_alpha(self):
        import numpy as np
        house = {tuple(int(v) for v in c) for c in __import__('scripts.art.native.palette', fromlist=['LUT']).LUT[:, :3]}
        for state in self.sheet['states']:
            a = self.pic(state)
            self.assertTrue(set(np.unique(a[..., 3]).tolist()) <= {0, 255}, state)
            cols = {tuple(int(v) for v in c) for c in np.unique(a[a[..., 3] > 0][:, :3], axis=0)}
            self.assertTrue(cols <= house, '%s: %d colours off the house palette' % (state, len(cols - house)))

    def test_the_run_spans_the_road_wall_to_wall_and_stands_chest_high(self):
        ax, ay = self.sheet['foot']
        ground = self.sheet['states']['standing']['ground']
        self.assertEqual((ground[0][1], ground[-1][1]), (-72, 72))          # 48 world px, the pad's span
        self.assertEqual(len(ground), self.HU.PANELS + 1)
        # the zigzag keeps within 6 world px of the pad's line either side
        self.assertTrue(all(abs(x) <= 18 for x, _y in ground))
        # the panels are the fence class's height (sizes.json: 41 to 67 texels) and the posts a hand over them
        self.assertTrue(41 <= self.HU.PANEL <= 67 and self.HU.PANEL < self.HU.POST <= 54)
        a = self.pic('standing')[..., 3] > 0
        # a post stands at each end of the run: drawn from its foot up to its cut top
        for x, y in (ground[0], ground[-1]):
            col = a[ay + y - self.HU.POST + 2:ay + y, ax + x]
            self.assertTrue(col.all(), 'no post at the end (%d, %d)' % (x, y))
        # and the run is one piece from end to end: every ground row between the walls is drawn
        rows = a[ay - 72:ay + 72].any(1)
        self.assertTrue(rows.all())

    def test_the_wreckage_lies_flat_and_low(self):
        st = self.sheet['states']['broken']
        self.assertTrue(st['flat'])
        self.assertEqual(st['ground'], [])
        ax, ay = self.sheet['foot']
        a = self.pic('broken')[..., 3] > 0
        ys = a.any(1).nonzero()[0]
        # nothing of it stands higher than a stump over the run's north end
        self.assertGreaterEqual(int(ys.min()), ay - 72 - 16)       # a stump (11), its splinters (3), the outline


if __name__ == '__main__':
    unittest.main()
