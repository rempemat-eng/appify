#!/usr/bin/env python3
"""Build Dust Gulch and the wash camp from data/plans/dust_gulch.json.

    python3 game/tools/gen_dust_gulch.py
    python3 game/tools/gen_dust_gulch.py --check

The Drover's Road rules for floors, walls, shadows and figures. Everything north of
a floor is drawn flat. The three blocks standing on floors sort by their feet.
The marshal stays on the platform. The mule returns to its cart on the report.
"""
import json
import os
import sys
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_blockout as B  # noqa: E402
import gen_drovers_road as D  # noqa: E402
import gen_foothill_road as F  # noqa: E402
import gen_physics as P  # noqa: E402

PLAN = os.path.join(B.GAME, 'data', 'plans', 'dust_gulch.json')
OUT = os.path.join(B.GAME, 'zones', 'dust_gulch')
EXT = D.EXT + [
    ('villager', 'Script', 'res://world/villager.gd'),
    ('gulch', 'Script', 'res://zones/dust_gulch/dust_gulch.gd'),
]
STEAM = ['a3_steam_for_the_marshal', 'pump_hand']
REPORT = ['a3_the_lost_mule', 'mule_driver']


def scene_text(scene):
    used = ''.join(scene.nodes)
    ext = ''.join('[ext_resource type="%s" path="%s" id="%s"]\n' % (typ, path, key)
                  for key, typ, path in EXT if 'ExtResource("%s")' % key in used)
    return '[gd_scene format=3]\n\n' + ext + '\n' + '\n'.join(scene.subs) + '\n' + '\n'.join(scene.nodes)


def room(plan, name):
    return next(r['rect'] for r in plan['rooms'] if r['id'] == name)


class Picture:
    """Stand-in scenery. Each part has a named parent, with coordinates in world px."""
    def __init__(self, scene, colours, path):
        self.s = scene
        self.colours = colours
        self.path = path

    def part(self, name, x=0, y=0, condition=None):
        if condition:
            path = self.s.wrap(self.path, {'if': condition}, name)
        else:
            self.s.node(name, 'Node2D', self.path, {'position': B.vec(B.t(x), B.t(y))})
            path = self.path + '/' + name
        return Picture(self.s, self.colours, path)

    def patch(self, name, tone, points):
        self.s.polygon(name, self.path, points, B.colour(self.colours[tone]))

    def rect(self, name, tone, x, y, w, h):
        self.patch(name, tone, B.rect_points([x, y, w, h]))

    def wheel(self, name, tone, x, y, r):
        self.patch(name, tone, [(x + r * a, y + r * b) for a, b in
                                [(-.4, -1), (.4, -1), (1, -.4), (1, .4),
                                 (.4, 1), (-.4, 1), (-1, .4), (-1, -.4)]])

    def sign(self, text, x, y, width, size=14):
        self.rect('Board', 'red', x, y, width, 8)
        self.rect('Lintel', 'pine', x, y, width, 1)
        self.s.node('Lettering', 'Label', self.path, {
            'offset_left': B.t(x), 'offset_top': B.t(y), 'offset_right': B.t(x + width),
            'offset_bottom': B.t(y + 8), 'theme_override_font_sizes/font_size': size,
            'theme_override_colors/font_color': B.colour(self.colours['steam']),
            'text': json.dumps(text), 'horizontal_alignment': 1, 'vertical_alignment': 1})


def ground(plan, g):
    x, y, w, h = plan['box']
    g.rect('Sand', 'sand', x - D.PAST, y - D.PAST, w + 2 * D.PAST, h + 2 * D.PAST)
    floors = [r['rect'] for r in plan['rooms']]
    # Dry clumps left between the paths. Keep the walking surface distinct even at the north edge.
    for i, yy in enumerate(range(8, h, 28)):
        for j, xx in enumerate(range(8, w, 32)):
            u, v = xx + (i * 13 + j * 3) % 19, yy + (i * 3 + j * 7) % 15
            if any(a - 6 < u < a + c + 6 and b - 3 < v < b + d + 6 for a, b, c, d in floors):
                continue
            if (i + j) % 3:
                g.patch('Tuft%d_%d' % (i, j), 'tuft', [(u - 4, v - 3), (u, v - 1), (u + 1, v - 5),
                                                       (u + 2, v - 1), (u + 5, v - 3), (u + 3, v), (u - 2, v)])
            else:
                g.rect('Pebble%d_%d' % (i, j), 'yard', u, v, 5, 2)
    sx, sy, sw, sh = room(plan, 'street')
    fx, fy, fw, fh = room(plan, 'fan_road')
    tx, ty, tw, _ = room(plan, 'lode_track')
    g.rect('RoadEast', 'road', sx + sw, sy, D.PAST + w - sx - sw, sh)
    g.rect('TrackNorth', 'yard', tx, -D.PAST, tw, ty + D.PAST)
    # A lip of darker clay on the scrub side of each exposed edge. Painting the floors
    # afterwards keeps the joins open. The shade pools draw above both.
    for key in ('windpump_row', 'tank_yard', 'wash', 'fan_road', 'street'):
        a, b, c, d = room(plan, key)
        g.rect('Lip_' + key, 'plank', a - 2, b - 2, c + 4, d + 4)
    g.rect('FanSouth', 'road', fx, fy + fh, fw, D.PAST)
    for item in plan['rooms']:
        g.rect('Floor_' + item['id'], item['tone'], *item['rect'])
    for i, inset in enumerate((14, 32)):
        g.rect('StreetRut%d' % i, 'yard', sx, sy + inset, w + D.PAST - sx, 2)
        g.rect('FanRut%d' % i, 'yard', fx + inset, fy, 2, fh + D.PAST)
        g.rect('TrackRut%d' % i, 'mud', tx - 4 + inset, -D.PAST, 1, ty + D.PAST)
    # The road continues on the far side of a barrier set into the first solid column.
    east = g.part('EastBarrier', sx + sw, sy)
    east.rect('Beam', 'timber', 0, 0, 6, sh)
    east.rect('Rail', 'board', 1, 0, 3, sh)
    for i, dy in enumerate((0, sh // 2 - 2, sh - 4)):
        east.rect('Post%d' % i, 'wood', 0, dy - 8, 8, 12)
        east.rect('Cap%d' % i, 'hoop', 0, dy - 8, 8, 3)
        east.rect('Band%d' % i, 'vane', 0, dy - 4, 8, 3)
    for name in ('platform', 'porch'):
        px, py, pw, ph = room(plan, name)
        for i in range(1, ph // 6):
            g.rect(name + 'Joint%d' % i, 'timber', px, py + i * 6, pw, .67)
        g.rect(name + 'Rim', 'pine', px, py, pw, 1)
        g.rect(name + 'Foot', 'wood', px, py + ph - 2, pw, 2)
    rails = plan['rails']
    west = rails['from']
    y0, y1 = rails['ys']
    for i, u in enumerate(range(west, w + D.PAST, 8)):
        g.rect('Sleeper%d' % i, 'timber', u, y0 - 3, 4, y1 - y0 + 8)
    for i, line in enumerate(rails['ys']):
        g.rect('Rail%d' % i, 'hoop', west, line, w + D.PAST - west, 2)
        g.rect('RailTop%d' % i, 'iron_light', west, line, w + D.PAST - west, 1)
    bx, by, bw, bh = rails['buffer']
    g.rect('Buffer', 'wood', bx, by, bw, bh)
    for k in range(3):
        g.rect('Stack%d' % k, 'timber', bx + k * 5, by, 3, bh)
    for i, line in enumerate(rails['ys']):
        g.rect('Stop%d' % i, 'vane', bx + bw - 3, line - 2, 4, 5)
    wash = g.part('WashBank')
    bx, by, bw, bh = plan['wash_bank']
    wash.rect('Face', 'cliff', bx, by, bw, bh)
    wash.rect('Crest', 'clay', bx, by, 5, bh)
    wash.rect('Base', 'cleft', bx + bw - 3, by, 3, bh)
    for i, off in enumerate((6, 24, 50, 69, 98, 105)):
        wash.patch('Ledge%d' % i, 'clay', [(bx, by + off), (bx + bw - 3, by + off + 5),
                                           (bx + bw - 6, by + off + 10), (bx, by + off + 8)])
        u, v = bx + bw + 21 + i * 9 % 18, by + off
        wash.patch('Crack%d' % i, 'mud', [(u - 6, v + 3), (u, v), (u, v - 4), (u + 1, v),
                                          (u + 7, v + 2), (u, v + 1)])
    # The last eight px below the mouth are an impassable bank between the wash and the street.
    mx, my, mw, mh = room(plan, 'wash_mouth')
    wash.rect('Lip', 'clay', mx, my + mh, mw, sy - my - mh)
    wash.rect('Foot', 'cleft', mx, sy - 2, mw, 2)


def windpump(g, pump):
    # The same tower dimensions and red tail as on the Drover's Road.
    x, y, w, h = pump['foot']
    height = pump['height']
    r = pump['wheel']
    p = g.part(B.pascal(pump['id']), x + w / 2, y + h - height)
    for k, side in enumerate((-1, 1)):
        edge = side * w / 2
        p.patch('Leg%d' % k, 'timber', [(side, 0), (3 * side, 0), (edge, height), (edge - 3 * side, height)])
    for i, f in enumerate((.25, .5, .75)):
        a, b = w * f / 2 + 1, w * (f + .25) / 2
        py = height * f
        p.patch('Strut%d' % i, 'wood', [(-a, py), (-a + 2, py), (b, py + height / 4), (b - 2, py + height / 4)])
        p.rect('Brace%d' % i, 'plank', -a - 1, py, 2 * a + 2, 2)
    p.rect('Rod', 'iron', -0.5, 0, 1, height)
    p.rect('Crank', 'hoop', -3, height - 5, 6, 5)
    p.patch('Tail', 'vane', [(r - 2, -1), (r + pump['vane'], -5), (r + pump['vane'], 5), (r - 2, 1)])
    p.wheel('Wheel', 'hoop', 0, 0, r)
    p.wheel('Face', 'canvas_dark', 0, 0, r - 1)
    for i, (c, s) in enumerate([(1, 0), (.7, .7), (0, 1), (-.7, .7),
                                (-1, 0), (-.7, -.7), (0, -1), (.7, -.7)]):
        p.patch('Blade%d' % i, 'iron', [(a * c - b * s, a * s + b * c)
                                        for a, b in [(1, 0), (r - 1, -3), (r - 1, 1), (1, 1)]])
    p.wheel('Hub', 'brass', 0, 0, 3)


def tower(g, tank):
    x, y, w, h = tank['foot']
    height = tank['height']
    t = g.part('Tank', x, y + h - height)
    for i, u in enumerate((4, w - 8)):
        t.rect('Leg%d' % i, 'timber', u, 32, 4, height - 32)
        t.rect('Foot%d' % i, 'rock', u - 2, height - 4, 8, 4)
    t.patch('BraceUp', 'wood', [(6, height - 4), (6, height - 9), (w - 6, 38), (w - 6, 43)])
    t.patch('BraceDown', 'wood', [(6, 38), (6, 43), (w - 6, height - 4), (w - 6, height - 9)])
    t.rect('Pipe', 'iron', w - 14, 34, 4, height - 34)
    t.wheel('Valve', 'red', w - 12, height - 10, 5)
    t.wheel('Joint', 'iron_light', w - 12, height - 10, 2)
    t.rect('Staves', 'plank', 2, 8, w - 4, 30)
    t.rect('ShadeSide', 'wood', w - 14, 8, 12, 30)
    t.rect('SunSide', 'board', 4, 8, 8, 30)
    for i in range(6, w - 3, 5):
        t.rect('Joint%d' % i, 'timber', i, 8, .67, 30)
    for i in (10, 22, 36):
        t.rect('Hoop%d' % i, 'hoop', 2, i, w - 4, 2)
    t.patch('Cap', 'red', [(0, 8), (w / 2 - 5, 0), (w / 2 + 5, 0), (w, 8)])
    t.rect('Eave', 'timber', 0, 8, w, 2)
    t.rect('Tube', 'hoop', 15, 12, 13, 24)
    t.rect('Gauge', 'glass', 17, 14, 9, 20)
    for i in range(4):
        t.rect('Tick%d' % i, 'canvas', 26, 16 + i * 5, 2, 1)
    mark = g.part('WaterMark', condition={'past': STEAM})
    mark.rect('Water', 'water', x + 17, y + h - height + 20, 9, 14)
    mark.rect('Line', 'steam', x + 17, y + h - height + 19, 9, 1)


def frontage(g, face, porch=None):
    x, y, w, h = face['rect']
    saloon = 'porch_roof' in face
    f = g.part('Saloon' if saloon else B.pascal(face['id']), x, y)
    paint = 'trim' if saloon else ('wood' if face['id'] == 'front_a' else 'clay')
    f.rect('Wall', 'plank', 0, 6, w, h - 6)
    for i in range(12, h, 4):
        f.rect('Boards%d' % i, 'wood', 0, i, w, .67)
    for i, edge in enumerate((0, w - 4)):
        f.rect('Post%d' % i, 'timber', edge, 6, 4, h - 6)
        f.rect('Edge%d' % i, 'board', edge, 6, 1, h - 6)
    f.rect('Front', paint, 0, 3, w, 10)
    f.rect('Crown', paint, 7, 0, w - 14, 4)
    f.rect('Cap', 'pine', 6, 0, w - 12, 2)
    f.rect('Trim', 'timber', 0, 12, w, 2)
    f.rect('Door', 'hoop', w / 2 - 8, h - 30, 16, 30)
    f.rect('LintelDoor', 'timber', w / 2 - 9, h - 32, 18, 2)
    for i, left in enumerate((w / 2 - 6, w / 2 + 1)):
        f.rect('Door%d' % i, paint, left, h - 28, 5, 25 if saloon else 28)
        f.rect('Handle%d' % i, 'brass', left + (3 if i == 0 else 1), h - 13, 1, 2)
    for i, left in enumerate((5, w - 15)):
        top = h - 30
        f.rect('Frame%d' % i, 'timber', left, top, 10, 17)
        f.rect('Pane%d' % i, 'glass', left + 1, top + 1, 8, 15)
        f.patch('Reflection%d' % i, 'trim', [(left + 1, top + 1), (left + 7, top + 1), (left + 1, top + 8)])
        f.rect('Sill%d' % i, 'pine', left - 1, top + 16, 12, 2)
    if saloon:
        # Keep the sign clear of the keeper's quest marker.
        f.sign('SALOON', w - 41, 3, 32)
        ax, ay, aw, ah = face['porch_roof']
        for i, u in enumerate((ax + 1, ax + aw - 4)):
            f.rect('Pillar%d' % i, 'timber', u - x, ay - y, 3, y + h - ay)
        f.patch('Roof', 'trim', [(ax - x, ay - y + ah), (ax - x + 4, ay - y),
                                 (ax - x + aw - 4, ay - y), (ax - x + aw, ay - y + ah)])
        f.rect('RoofRim', 'pine', ax - x, ay - y + ah - 2, aw, 2)
        # Timber wings on the two solid strips beside the walkable porch.
        px, py, pw, ph = porch
        for side, left, width in [('West', 0, px - x), ('East', px + pw - x, x + w - px - pw)]:
            f.rect('Wing' + side, 'timber', left, py - y, width, ph)
            f.rect('Rail' + side, 'board', left + 2, py - y, width - 4, ph - 2)
            f.rect('Cap' + side, 'pine', left, py - y + ph - 6, width, 3)


def carts(g, plan):
    x, y, w, h = plan['wagon']['foot']
    top = plan['wagon']['height']
    wagon = g.part('Wagon', x, y + h)
    wagon.rect('Bed', 'timber', 0, -13, w, 7)
    wagon.rect('Tank', 'trim', 4, -top + 4, w - 12, top - 17)
    wagon.rect('Highlight', 'water', 5, -top + 6, w - 14, 2)
    for i, dx in enumerate((6, w - 13)):
        wagon.rect('Strap%d' % i, 'hoop', dx, -top + 4, 3, top - 17)
    wagon.rect('Pipe', 'brass', w - 8, -20, 7, 3)
    wagon.rect('Tap', 'brass', w - 4, -20, 3, 6)
    wagon.rect('Padlock', 'hoop', w - 5, -16, 5, 5)
    wagon.rect('Latch', 'brass', w - 4, -15, 3, 3)
    wagon.rect('Cap', 'hoop', w / 2 - 6, -top, 12, 4)
    wagon.sign('WATER BY THE BARREL', 4, -23, 52, 12)
    for k, dx in enumerate((10, w - 12)):
        wagon.wheel('Tyre%d' % k, 'hoop', dx, -7, 7)
        wagon.wheel('Wheel%d' % k, 'board', dx, -7, 5)
        wagon.wheel('Hub%d' % k, 'iron', dx, -7, 2)
    x, y, w, h = plan['cart']
    cart = g.part('MuleCart', x, y + h)
    cart.rect('Shaft', 'timber', w - 4, -8, 16, 2)
    cart.rect('Bed', 'wood', 0, -h, w, h - 6)
    cart.rect('Rim', 'pine', 0, -h, w, 2)
    cart.rect('Base', 'timber', 0, -8, w, 2)
    cart.wheel('Wheel', 'hoop', w / 2, -5, 5)
    cart.wheel('Hub', 'iron_light', w / 2, -5, 2)
    # At the bush the mule turns towards us. The whole figure, from its ears
    # down to the hooves, fits the narrow strip of shade cast by the bank.
    u, v = plan['mule']['wash']
    g.patch('Thorn', 'thorn', [(u + 8, v), (u + 6, v - 8), (u + 11, v - 6), (u + 13, v - 11),
                               (u + 15, v - 6), (u + 21, v - 7), (u + 18, v)])
    for name, key, when in [('WashMule', 'wash', 'not_past'), ('CartMule', 'cart', 'past')]:
        parent = g.part(name, condition={when: REPORT})
        mule = parent.part('Mule', *plan['mule'][key])
        grazing = key == 'wash'
        for i, dx in enumerate((-7, -4, 1, 4) if grazing else (-8, -4, 4, 7)):
            mule.rect('Leg%d' % i, 'mane' if i % 2 else 'mule', dx, -9, 2, 9)
            mule.rect('Hoof%d' % i, 'hoop', dx, -2, 2, 2)
        if grazing:
            mule.patch('Tail', 'mane', [(-6, -14), (-9, -12), (-9, -4), (-7, -7)])
            mule.patch('Body', 'mule', [(-8, -12), (-5, -15), (3, -15), (6, -10), (4, -6), (-7, -7)])
            mule.patch('EarLeft', 'mane', [(1, -15), (-2, -22), (1, -21), (3, -15)])
            mule.patch('EarRight', 'mule', [(4, -15), (6, -22), (8, -21), (7, -15)])
            mule.rect('Collar', 'red', 0, -13, 7, 3)
            mule.patch('Head', 'mule', [(0, -16), (6, -17), (9, -10), (5, -8), (1, -12)])
            mule.rect('Muzzle', 'muzzle', 5, -11, 4, 3)
            mule.rect('Eye', 'hoop', 3, -15, 1, 1)
            continue
        mule.patch('Tail', 'mane', [(-7, -14), (-11, -12), (-13, -4), (-10, -6), (-8, -11)])
        mule.patch('Body', 'mule', [(-9, -13), (-6, -15), (5, -15), (10, -13), (8, -7), (-6, -7), (-9, -9)])
        mule.patch('EarLeft', 'mane', [(9, -15), (5, -22), (8, -21), (11, -15)])
        mule.patch('EarRight', 'mule', [(10, -16), (10, -22), (12, -21), (12, -15)])
        mule.patch('Head', 'mule', [(7, -12), (8, -17), (13, -17), (17, -9), (13, -8), (9, -11)])
        mule.rect('Muzzle', 'muzzle', 13, -11, 4, 3)
        mule.rect('Eye', 'hoop', 11, -15, 1, 1)
        mule.rect('Collar', 'red', 6, -15, 2, 6)


def contact_shadows(plan):
    # Narrow strips tucked against the feet. A player who can stand on one
    # gets the same shade the picture shows. The mule takes hers with her.
    feet = [('cart', plan['cart']), ('buffer', plan['rails']['buffer'])]
    feet.extend((item['id'], item['rect']) for item in plan['blocks'])
    for name, (x, y, w, h) in feet:
        yield {'id': name + '_contact', 'rect': [x + 2, y + h, w, 5]}
    x, y = plan['mule']['wash']
    yield {'id': 'mule_contact', 'rect': [x - 5, y, 14, 4]}


def draw_blocks(s, plan):
    actors = Picture(s, plan['colours'], 'Actors')
    s.solid('MuleCartBody', 'Props', plan['cart'], low=True, face=(B.t(plan['cart'][3]), 'timber'))
    for item in plan['blocks']:
        name = B.pascal(item['id'])
        x, y, w, h = item['rect']
        height = item['height']
        rise = B.t(height)
        s.solid(name + 'Body', 'Props', item['rect'], low=rise < P.LOW_RISE, face=(rise, item['kind']))
        pic = actors.part('Pic_' + name, x, y + h)
        if item['id'] == 'waystone':
            pic.patch('Stone', 'rock', [(0, 0), (0, 3 - height), (3, -height), (w, -height + 1), (w, 0)])
            pic.rect('Edge', 'rock_light', 0, -height + 3, 2, height - 3)
            pic.wheel('Circle', 'hoop', 4, -9, 3)
            pic.wheel('Centre', 'rock', 4, -9, 2)
        elif item['id'] == 'lode_gate':
            for i, dx in enumerate((0, w - 4)):
                pic.rect('Post%d' % i, 'timber', dx, -height, 4, height)
                pic.rect('Cap%d' % i, 'iron', dx, -height, 4, 3)
            for i in range(2):
                u = i * w / 2
                pic.patch('Brace%d' % i, 'timber', [(u, -3), (u, -7), (u + w / 2, -16), (u + w / 2, -12)])
                pic.rect('Upright%d' % i, 'wood', w / 2 + i * 4 - 4, -17, 3, 17)
            for i in (4, 16):
                pic.rect('Rail%d' % i, 'plank', 2, -i, w - 4, 3)
            pic.sign('LODE CO.', 6, -height, 28)
            pic.rect('Chain', 'hoop', 3, -10, w - 6, 2)
            pic.rect('Lock', 'brass', w / 2 - 3, -9, 6, 5)
            pic.rect('Keyhole', 'hoop', w / 2 - 1, -8, 2, 2)
        elif item['id'] == 'water_crane':
            # Centre the swung spout over the marshal and mirror the same arm at rest.
            marshal_x = next(p['at'][0] for p in plan['people'] if p['id'] == 'pendle')
            length = x + w / 2 - marshal_x + 2
            pic.rect('Base', 'hoop', 0, -5, w, 5)
            pic.rect('Pipe', 'iron', 1, -height, w - 2, height - 4)
            pic.rect('Light', 'iron_light', 2, -height, 1, height - 4)
            pic.rect('Collar', 'brass', 0, 6 - height, w, 3)
            for label, when, side in [('RestArm', 'not_past', 1), ('SwungArm', 'past', -1)]:
                arm = pic.part(label, condition={when: STEAM})
                u = w / 2 + min(0, side * length)
                arm.rect('Boom', 'hoop', u, -height, length, 4)
                arm.rect('Rim', 'iron_light', u, -height, length, 1)
                arm.rect('Spout', 'iron', u + (length - 4 if side > 0 else 0), -height, 4, 9)
                arm.rect('Chain', 'timber', w / 2 + side * 15, 4 - height, 1, 13)
                arm.rect('Pull', 'brass', w / 2 + side * 15 - 1, 16 - height, 3, 3)


def add_speakers(s, plan):
    for item in plan['things'] + plan['people']:
        person = 'name' in item
        name = B.pascal(item['id'])
        x, y = item['at']
        parent = s.wrap('Actors', item, 'If_' + item['id'])
        path = parent + '/' + name
        # The exclamation mark clears the swung arm, nameplates and mule's ears.
        marker = 120 if name == 'Pendle' else (110 if person else (84 if name == 'LostMule' else 40))
        s.node(name, 'Area2D', parent, {
            'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("talk")',
            'speaker_id': json.dumps(item['speaker']), 'verb': json.dumps(item.get('verb', 'Talk')),
            'marker_height': float(marker)})
        radius = 40 if person else 30
        s.node('Shape', 'CollisionShape2D', path, {'shape': 'SubResource("%s")' % s.circle_shape(radius)})
        if 'character' in item:
            s.node('Body', 'AnimatedSprite2D', path, {'script': 'ExtResource("villager")',
                                                      'character': json.dumps(item['character'])})
            s.node('Post', 'StaticBody2D', path, {'collision_mask': 0})
            s.node('Shape', 'CollisionShape2D', path + '/Post', {'shape': 'SubResource("%s")' % s.circle_shape(5)})
            plume = Picture(s, plan['colours'], 'Actors').part('Steam', condition={'past': STEAM})
            for i, (dx, dy, r) in enumerate(((6, -23, 2), (8, -27, 3), (12, -31, 4), (11, -35, 3), (15, -39, 2))):
                plume.wheel('Puff%d' % i, 'steam', x + dx, y + dy, r)
        elif person:
            pic = Picture(s, plan['colours'], path)
            pic.rect('Nameplate', 'hoop', -20, -35, 40, 8)
            D.draw_person(s, path, item)
            pic.rect('Scarf', 'brass', -4, -20, 8, 2)
            pic.rect('Brim', 'timber', -5, -26, 10, 1)


def camp(s, item, parent):
    name = B.pascal(item['id']) + 'Camp'
    s.node(name, 'Node2D', parent, {'y_sort_enabled': 'true', 'script': 'ExtResource("camp")',
                                    'camp_id': json.dumps(item['id'])})
    path = parent + '/' + name if parent else '.'
    s.node('Dresser', 'Node', path, {'script': 'ExtResource("dresser")', 'with_den': 'false'})
    for label, enemy in F.creatures(item):
        x, y = enemy['at']
        s.node(label, 'CharacterBody2D', path, {'position': B.vec(B.t(x), B.t(y)),
                                                'script': 'ExtResource("slice")', 'role': json.dumps(enemy['role'])})


def build(plan):
    s = B.Scene()
    bx, by, bw, bh = plan['box']
    s.node('DustGulch', 'Node2D', None, {
        'y_sort_enabled': 'true', 'script': 'ExtResource("zone")', 'zone_id': json.dumps(plan['id']),
        'bounds': 'Rect2(0, 0, %g, %g)' % (B.t(bw), B.t(bh))})
    s.node('Ground', 'Node2D', '.', {'z_index': -10})
    g = Picture(s, plan['colours'], 'Ground')
    ground(plan, g)
    for pump in plan['pumps']:
        windpump(g, pump)
    tower(g, plan['tank'])
    frontage(g, plan['saloon'], room(plan, 'porch'))
    for face in plan['fronts']:
        frontage(g, face)
    carts(g, plan)

    s.node('Walls', 'Node2D', '.')
    for side, edge in [('N', [bx, by - 8, bw, 8]), ('S', [bx, by + bh, bw, 8]),
                       ('W', [bx - 8, by, 8, bh]), ('E', [bx + bw, by, 8, bh])]:
        s.solid('Edge' + side, 'Walls', edge)
    _, walls = F.solid_rects({'box': plan['box'], 'rooms': plan['rooms'], 'water': {'rects': []}})
    for i, rect in enumerate(walls):
        s.solid('Bank%d' % i, 'Walls', rect)

    D.add_shade(s, {'shade': plan['shade'] + list(contact_shadows(plan)), 'palms': []})
    glare = plan['glare']
    s.node('Glare', 'Node2D', '.', {'script': 'ExtResource("glare")', 'limit': float(glare['limit']),
                                     'clear': float(glare['clear']), 'lee': float(B.t(glare['lee']))})
    s.node('Props', 'Node2D', '.', {'z_index': -5})
    s.node('Actors', 'Node2D', '.', {'y_sort_enabled': 'true'})
    draw_blocks(s, plan)
    add_speakers(s, plan)
    encounters = {c['id']: c for c in plan['camps']}
    camp(s, encounters['windpump_row'], 'Actors')
    # A hidden creature still joins the enemy group. Load the wash only when needed.
    wash = B.Scene()
    camp(wash, encounters['mule_wash'], None)
    s.node('CampNews', 'Node', '.', {'script': 'ExtResource("news")'})
    s.node('Gulch', 'Node', '.', {'script': 'ExtResource("gulch")'})

    s.node('Spawns', 'Node2D', '.')
    for spawn in plan['spawns']:
        x, y = spawn['at']
        s.node(spawn['id'], 'Marker2D', 'Spawns', {'position': B.vec(B.t(x), B.t(y))})
    s.node('Doors', 'Node2D', '.')
    for door in plan['doors']:
        x, y, w, h = door['rect']
        s.node(door['id'], 'Area2D', 'Doors', {
            'position': B.vec(B.t(x + w / 2), B.t(y + h / 2)), 'script': 'ExtResource("door")',
            'target_zone': json.dumps(door['to']), 'target_spawn': json.dumps(door['spawn'])})
        s.node('Shape', 'CollisionShape2D', 'Doors/' + door['id'],
               {'shape': 'SubResource("%s")' % s.rect_shape(B.t(w), B.t(h))})
    return {'dust_gulch.tscn': scene_text(s), 'mule_wash.tscn': scene_text(wash)}


def main(argv):
    with open(PLAN) as source:
        outputs = build(json.load(source))
    if '--check' not in argv:
        os.makedirs(OUT, exist_ok=True)
    for name, text in outputs.items():
        path = Path(OUT, name)
        if '--check' in argv:
            if not path.is_file() or path.read_text() != text:
                print('dust_gulch: stale %s (python3 game/tools/gen_dust_gulch.py)' % name)
                return 1
        else:
            path.write_text(text)
            print('wrote', os.path.relpath(path, B.GAME))
    if '--check' in argv:
        print('dust_gulch: up to date')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
