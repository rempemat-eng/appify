#!/usr/bin/env python3
"""The Drover's Road, act 3's second zone, from its plan: the road in from the drovers' gate at the Rift, the wind
pump's yard, the dust runner's stretch of road, the wagon wreck under the mesa and the east edge of Palm Spring with
its dry pool, its palms and the water-seller's awning (docs/vision/regions/drovers-road.md).

    python3 game/tools/gen_drovers_road.py           # writes game/zones/drovers_road/drovers_road.tscn
    python3 game/tools/gen_drovers_road.py --check   # exit 1 when the scene is not what the plan writes

Reads game/data/plans/drovers_road.json (world px) and writes the zone in texels (3 to the px) with the blockout
generator's pieces (tools/gen_blockout.py: its Scene, polygons, solids and Conditionals), the ice caves' blocks
(tools/gen_ice_caves.py) and the Foothill Road's floor and solids (tools/gen_foothill_road.py), as the Rift
crossing's generator does: stand-in polygons for the sand and its tufts, the road drawn on past both ends, the
mesa with its banded face, the dry pool's cracked mud, the floors, and everything tall that stands north of a
floor's edge on ground nobody walks (the thorn tree, the wind pump with its wheel and vane, the rock stack, the
palms, the awning), drawn flat with the ground, and with them, in a Conditional of her own condition, what the
water-seller brings once she has come (her barrels under the awning and her handcart beside it); solids for every cell that is no floor (the scrub
a full wall, the pool low, so shots fly over it: tools/gen_physics.py); the blocks (the trough and the hurdle,
each low) and the wagon wreck's foot, each a solid; every picture that stands on a floor (the blocks and the
wreck) y-sorted with the people by its foot; the shade (world/shade_pool.gd), which draws itself, and the glare
(world/glare.gd); the things to look at (world/interactable.gd); the water-seller as a stand-in figure with her
name; the camps in the woodland looks (enemies/creature_dresser.gd), the dust runner with its run
(enemies/road_runner.gd); a CampNews; spawns and the door. No art: the test build tags the zone "unfinished art"
(core/test_build.gd).
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_blockout as B  # noqa: E402
import gen_foothill_road as F  # noqa: E402
import gen_ice_caves as I  # noqa: E402

GAME = B.GAME
PLAN = os.path.join(GAME, 'data', 'plans', 'drovers_road.json')
OUT = os.path.join(GAME, 'zones', 'drovers_road', 'drovers_road.tscn')
PAST = 64   # px past the box's edges that the ground, the road and the mesa are drawn

EXT = B.EXT + [
    ('slice', 'Script', 'res://enemies/slice_enemy.gd'),
    ('runner', 'Script', 'res://enemies/road_runner.gd'),
    ('dresser', 'Script', 'res://enemies/creature_dresser.gd'),
    ('news', 'Script', 'res://world/camp_news.gd'),
    ('glare', 'Script', 'res://world/glare.gd'),
    ('shade', 'Script', 'res://world/shade_pool.gd'),
]


def solids(plan):
    """(low, walls): every box cell that is no floor, merged into rectangles (world px) by the Foothill Road's
    rule, the cells inside `low` low (the dry pool) and the rest full walls."""
    return F.solid_rects({'box': plan['box'], 'rooms': plan['rooms'], 'water': plan['low']})


def drawn_boxes(plan):
    """The boxes (world px) of everything tall that is drawn flat on ground nobody walks."""
    out = [plan['mesa']['top'], plan['mesa']['face'], plan['awning']['rect']] + plan['rock_stack']['rects']
    px, py, pw, ph = plan['pump']['foot']
    wheel = plan['pump']['wheel']
    out.append([px - wheel, py + ph - plan['pump']['height'] - wheel, pw + 2 * wheel + plan['pump']['vane'], plan['pump']['height'] + wheel])
    tx, ty = plan['thorn_tree']['foot']
    out.append(plan['thorn_tree']['crown'])
    out.append([tx - 2, ty - plan['thorn_tree']['trunk'], 4, plan['thorn_tree']['trunk']])
    for palm in plan['palms']:
        fx, fy = palm['foot']
        out.append([fx - 22, fy - palm['height'], 44, palm['height']])
    cart = plan['sellers_cart']
    cx, cy, cw, ch = cart['foot']
    sx = cart['shafts'][0]
    out.append([sx, cy + ch - cart['parasol'], cx + cw + 4 - sx, cart['parasol']])
    return out


def tufts(plan):
    """Where a tuft of dry scrub is drawn: on a fixed 32 px lattice (every other row shifted by 16), wherever the
    cell is neither floor nor pool nor under the road's drawn ends or anything tall."""
    bx, by, bw, bh = plan['box']
    keep_off = [r['rect'] for r in plan['rooms']] + plan['low']['rects'] + drawn_boxes(plan) + [plan['road_on']['west']]
    out = []
    for j, y in enumerate(range(by + 12, by + bh - 4, 32)):
        for x in range(bx + 12 + (j % 2) * 16, bx + bw - 4, 32):
            if not any(rx - 6 <= x < rx + rw + 2 and ry - 4 <= y < ry + rh + 2 for rx, ry, rw, rh in keep_off):
                out.append([x, y])
    return out


def build(plan):
    s = B.Scene()
    col = plan['colours']
    bx, by, bw, bh = plan['box']
    s.node('DroversRoad', 'Node2D', None, {
        'y_sort_enabled': 'true', 'script': 'ExtResource("zone")', 'zone_id': '"%s"' % plan['id'],
        'bounds': 'Rect2(0, 0, %g, %g)' % (B.t(bw), B.t(bh))})

    # the ground, all flat: the sand everywhere (past the box's edges too) with its tufts; the road drawn on past
    # both ends; the mesa; the dry pool; the floors; then everything tall that stands north of a floor's edge
    s.node('Ground', 'Node2D', '.', {'z_index': -10})
    s.polygon('Sand', 'Ground', B.rect_points([bx - PAST, by - PAST, bw + 2 * PAST, bh + 2 * PAST]), B.colour(col['sand']))
    for i, (x, y) in enumerate(tufts(plan)):
        s.polygon('Tuft%d' % i, 'Ground', [[x, y], [x + 3, y - 4], [x + 6, y]], B.colour(col['tuft']))
    ex, ey, ew, eh = plan['road_on']['east']
    s.polygon('RoadEast', 'Ground', B.rect_points([ex, ey, ew + PAST, eh]), B.colour(col['road']))
    wx, wy, ww, wh = plan['road_on']['west']
    s.polygon('RoadWest', 'Ground', B.rect_points([wx - PAST, wy, ww + PAST, wh]), B.colour(col['road']))
    # the mesa: its top off the north edge, its face with two darker bands and a dark foot line
    mesa = plan['mesa']
    tx, ty, tw, th = mesa['top']
    fx, fy, fw, fh = mesa['face']
    s.polygon('MesaTop', 'Ground', B.rect_points([tx, ty - PAST, tw, th + PAST]), B.colour(col['mesa_top']))
    s.polygon('MesaFace', 'Ground', B.rect_points(mesa['face']), B.colour(col['mesa_face']))
    for k, y in enumerate(mesa['bands']):
        s.polygon('MesaBand%d' % k, 'Ground', B.rect_points([fx, y, fw, 4]), B.colour(col['mesa_band']))
    s.polygon('MesaFoot', 'Ground', B.rect_points([fx, fy + fh - 2, fw, 2]), B.colour(col['mesa_foot']))
    for k, x in enumerate(range(fx + 20, fx + fw - 8, 44)):
        # clefts down the face, so it reads as rock and not a wall
        s.polygon('MesaCleft%d' % k, 'Ground', B.rect_points([x, fy + 2, 2, fh - 6]), B.colour(col['mesa_band']))
    # the dry pool: cracked mud, a darker damp patch in its middle, cracks across it
    px, py, pw, ph = plan['low']['rects'][0]
    s.polygon('Pool', 'Ground', [[px + 6, py], [px + pw - 6, py], [px + pw, py + 6], [px + pw, py + ph], [px, py + ph], [px, py + 6]], B.colour(col['mud']))
    s.polygon('PoolDamp', 'Ground', [[px + 30, py + 16], [px + pw - 34, py + 14], [px + pw - 26, py + 30], [px + 38, py + 34]], B.colour(col['mud_dark']))
    for k, (cx, cy, cw, ch) in enumerate([(14, 10, 22, 1), (20, 24, 1, 14), (62, 8, 1, 12), (70, 36, 24, 1), (88, 20, 1, 16), (8, 40, 18, 1), (48, 40, 1, 8)]):
        s.polygon('PoolCrack%d' % k, 'Ground', B.rect_points([px + cx, py + cy, cw, ch]), B.colour(col['crack']))
    for item in plan['rooms']:
        s.polygon('Floor_' + item['id'], 'Ground', B.rect_points(item['rect']), B.colour(col[item['tone']]))
    # wheel ruts along the road's line, the whole way
    for k, y in enumerate((ey + 14, ey + eh - 16)):
        s.polygon('Rut%d' % k, 'Ground', B.rect_points([bx - PAST, y, bw + 2 * PAST, 2]), B.colour(col['yard']))
    # the thorn tree: a trunk and a flat crown in two tones
    tree = plan['thorn_tree']
    gx, gy = tree['foot']
    cx, cy, cw, ch = tree['crown']
    s.polygon('ThornTrunk', 'Ground', B.rect_points([gx - 2, gy - tree['trunk'], 4, tree['trunk']]), B.colour(col['timber']))
    s.polygon('ThornCrown', 'Ground', [[cx + 6, cy], [cx + cw - 6, cy], [cx + cw, cy + 8], [cx + cw - 4, cy + ch], [cx + 4, cy + ch], [cx, cy + 8]], B.colour(col['thorn']))
    s.polygon('ThornCrownLight', 'Ground', B.rect_points([cx + 6, cy + 3, cw - 20, 5]), B.colour(col['frond']))
    # the wind pump: two legs, three cross braces, a platform, the wheel (an octagon with a hub and four spokes)
    # and its tail vane
    pump = plan['pump']
    ux, uy, uw, uh = pump['foot']
    foot = uy + uh
    head = foot - pump['height']
    s.polygon('PumpLegWest', 'Ground', [[ux, foot], [ux + 3, foot], [ux + uw / 2 - 1, head], [ux + uw / 2 - 3, head]], B.colour(col['timber']))
    s.polygon('PumpLegEast', 'Ground', [[ux + uw - 3, foot], [ux + uw, foot], [ux + uw / 2 + 3, head], [ux + uw / 2 + 1, head]], B.colour(col['timber']))
    for k, f in enumerate((0.25, 0.5, 0.75)):
        y = foot - pump['height'] * f
        half = (uw / 2) * (1 - f) + 2
        s.polygon('PumpBrace%d' % k, 'Ground', B.rect_points([ux + uw / 2 - half, y, 2 * half, 2]), B.colour(col['plank']))
    s.polygon('PumpRod', 'Ground', B.rect_points([ux + uw / 2 - 0.5, head, 1, pump['height']]), B.colour(col['iron']))
    hx, hy, r = ux + uw / 2, head, pump['wheel']
    s.polygon('PumpVane', 'Ground', [[hx + r - 2, hy - 1], [hx + r + pump['vane'], hy - 5], [hx + r + pump['vane'], hy + 5], [hx + r - 2, hy + 1]], B.colour(col['vane']))
    q = r * 0.4
    s.polygon('PumpWheel', 'Ground', [[hx - q, hy - r], [hx + q, hy - r], [hx + r, hy - q], [hx + r, hy + q], [hx + q, hy + r], [hx - q, hy + r], [hx - r, hy + q], [hx - r, hy - q]], B.colour(col['iron']))
    s.polygon('PumpWheelFace', 'Ground', [[hx - q + 2, hy - r + 3], [hx + q - 2, hy - r + 3], [hx + r - 3, hy - q + 2], [hx + r - 3, hy + q - 2], [hx + q - 2, hy + r - 3], [hx - q + 2, hy + r - 3], [hx - r + 3, hy + q - 2], [hx - r + 3, hy - q + 2]], B.colour(col['canvas_dark']))
    s.polygon('PumpSpokeH', 'Ground', B.rect_points([hx - r + 2, hy - 1, 2 * r - 4, 2]), B.colour(col['iron']))
    s.polygon('PumpSpokeV', 'Ground', B.rect_points([hx - 1, hy - r + 2, 2, 2 * r - 4]), B.colour(col['iron']))
    s.polygon('PumpHub', 'Ground', B.rect_points([hx - 3, hy - 3, 6, 6]), B.colour(col['iron']))
    # the rock stack
    for i, rock in enumerate(plan['rock_stack']['rects']):
        x, y, w, h = rock
        s.polygon('Rock%d' % i, 'Ground', [[x + 3, y], [x + w - 3, y], [x + w, y + 4], [x + w, y + h], [x, y + h], [x, y + 3]], B.colour(col['rock']))
        s.polygon('RockLight%d' % i, 'Ground', B.rect_points([x + 3, y + 2, w * 0.4, 3]), B.colour(col['rock_light']))
    # the palms: a ringed trunk and five fronds
    for i, palm in enumerate(plan['palms']):
        x, y = palm['foot']
        top = y - palm['height']
        s.polygon('Palm%dTrunk' % i, 'Ground', [[x - 2, y], [x + 2, y], [x + 3, top + 12], [x - 1, top + 12]], B.colour(col['trunk']))
        for k, ry in enumerate(range(int(top) + 20, y - 4, 10)):
            s.polygon('Palm%dRing%d' % (i, k), 'Ground', B.rect_points([x - 2, ry, 5, 1]), B.colour(col['timber']))
        for k, (dx, dy, tone) in enumerate([(-22, 14, 'frond_dark'), (22, 14, 'frond_dark'), (-18, 2, 'frond'), (18, 2, 'frond'), (0, -2, 'frond')]):
            tipx, tipy = x + 1 + dx, top + 10 + dy
            s.polygon('Palm%dFrond%d' % (i, k), 'Ground', [[x + 1, top + 8], [x + 1 + dx * 0.5, top + 2 + dy * 0.2], [tipx, tipy], [x + 1 + dx * 0.4, top + 12 + dy * 0.3]]
                      if dx else [[x - 3, top + 10], [x + 1, top], [x + 5, top + 10]], B.colour(col[tone]))
    # the awning: two poles and the canvas over them with its darker valance. Between the poles and the canvas, so
    # under it, what the water-seller brings, in a Conditional on her own condition (drawn only once she is here):
    # two barrels under the awning and, east of it by the road's north edge, her handcart as it stood on the Rift's
    # east bank (tools/gen_rift_crossing.py), its barrels off: shafts, bed, wheels, the parasol's pole and cloth
    aw = plan['awning']
    ax, ay, aww, ah = aw['rect']
    for k, x in enumerate((ax + 2, ax + aww - 4)):
        s.polygon('AwningPole%d' % k, 'Ground', B.rect_points([x, ay + 6, 2, ah - 6]), B.colour(col['timber']))
    cart = plan['sellers_cart']
    hers = s.wrap('Ground', cart, 'If_sellers_cart')
    for k, (x, y) in enumerate(cart['barrels']):
        s.polygon('SellersBarrel%d' % k, hers, B.rect_points([x, y, 12, cart['barrel']]), B.colour(col['barrel']))
        for m, hy_ in enumerate((y + 3, y + cart['barrel'] - 4)):
            s.polygon('SellersBarrel%dHoop%d' % (k, m), hers, B.rect_points([x, hy_, 12, 1]), B.colour(col['hoop']))
    x, y, w, h = cart['foot']
    foot = y + h
    sx, sy, sw, sh = cart['shafts']
    for k, yy in enumerate((sy, sy + sh - 2)):
        s.polygon('SellersCartShaft%d' % k, hers, B.rect_points([sx, yy, sw, 2]), B.colour(col['timber']))
    s.polygon('SellersCartBed', hers, B.rect_points([x, foot - cart['bed'], w, cart['bed'] - 4]), B.colour(col['plank']))
    for k, wx_ in enumerate((x + 4, x + w - 14)):
        s.polygon('SellersCartWheel%d' % k, hers, [[wx_ + 3, foot - 10], [wx_ + 7, foot - 10], [wx_ + 10, foot - 7], [wx_ + 10, foot - 3],
                                                  [wx_ + 7, foot], [wx_ + 3, foot], [wx_, foot - 3], [wx_, foot - 7]], B.colour(col['iron']))
    s.polygon('SellersCartPole', hers, B.rect_points([x + w / 2 - 1, foot - cart['parasol'] + 4, 2, cart['parasol'] - cart['bed'] - 4]), B.colour(col['timber']))
    s.polygon('SellersCartParasol', hers, [[x - 4, foot - cart['parasol'] + 8], [x + w / 2 - 8, foot - cart['parasol']], [x + w / 2 + 8, foot - cart['parasol']],
                                           [x + w + 4, foot - cart['parasol'] + 8]], B.colour(col['canvas']))
    s.polygon('AwningCanvas', 'Ground', [[ax - 2, ay + 8], [ax + 6, ay], [ax + aww - 6, ay], [ax + aww + 2, ay + 8]], B.colour(col['canvas']))
    s.polygon('AwningValance', 'Ground', B.rect_points([ax - 2, ay + 8, aww + 4, 3]), B.colour(col['canvas_dark']))

    s.node('Walls', 'Node2D', '.')
    edge = 8
    for name, r in (('EdgeN', [bx, by - edge, bw, edge]), ('EdgeS', [bx, by + bh, bw, edge]),
                    ('EdgeW', [bx - edge, by, edge, bh]), ('EdgeE', [bx + bw, by, edge, bh])):
        s.solid(name, 'Walls', r)
    low, walls = solids(plan)
    for i, r in enumerate(walls):
        s.solid('Bank%d' % i, 'Walls', r)
    for i, r in enumerate(low):
        # low: it stops feet, and a shot flies over it (tools/gen_physics.py LOW_LAYER)
        s.solid('Pool%d' % i, 'Walls', r, low=True)

    # the solids of everything that stands on a floor: the blocks (low) and the wagon wreck's foot (a full solid)
    s.node('Props', 'Node2D', '.', {'z_index': -5})
    tones = {'timber': (col['plank'], 'timber'), 'hurdle': (col['hurdle'], 'timber')}
    for b in plan['blocks']:
        s.solid(B.pascal(b['id']) + 'Body', 'Props', b['rect'], low=True, face=(b['height'] * B.DENSITY, tones[b['kind']][1]))
    wreck = plan['wreck']
    s.solid('WreckBody', 'Props', wreck['foot'], face=(wreck['height'] * B.DENSITY, 'timber'))

    # the shade (world/shade_pool.gd): each pool draws its own shape on the ground, and that shape is the shade
    s.node('Shades', 'Node2D', '.')
    for sh in plan['shade']:
        if 'rect' in sh:
            x, y, w, h = sh['rect']
            s.node(B.pascal(sh['id']), 'Node2D', 'Shades', {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("shade")',
                                                           'extent': B.vec(B.t(w), B.t(h))})
        else:
            x, y = sh['at']
            s.node(B.pascal(sh['id']), 'Node2D', 'Shades', {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("shade")',
                                                           'radius': float(B.t(sh['radius']))})
    # the glare (world/glare.gd): one node, the zone is under the sun
    gl = plan['glare']
    s.node('Glare', 'Node2D', '.', {'script': 'ExtResource("glare")', 'limit': float(gl['limit']), 'clear': float(gl['clear']),
                                     'lee': float(B.t(gl['lee']))})

    # actors: y-sorted with the player. Every picture that stands on a floor (the blocks, the wreck) is one of
    # them, a Pic_<Name> at its foot, so it sorts with the people by its foot line
    s.node('Actors', 'Node2D', '.', {'y_sort_enabled': 'true'})

    def pic(name, foot):
        """A picture's own node in Actors at its foot line; its polygons are drawn relative to it."""
        s.node('Pic_' + name, 'Node2D', 'Actors', {'position': B.vec(0, B.t(foot))})
        return 'Actors/Pic_' + name, (lambda pts: [[qx, qy - foot] for qx, qy in pts])

    for b in plan['blocks']:
        name = B.pascal(b['id'])
        x, y, w, h = b['rect']
        at, up = pic(name, y + h)
        s.polygon(name, at, up(I.block_points(b['rect'], b['height'] * B.DENSITY)), B.colour(tones[b['kind']][0]))
        if b['kind'] == 'hurdle':
            # a hurdle seen end on: two posts and woven bars, so it reads shut across the road
            for k, py_ in enumerate((y, y + h - 4)):
                s.polygon('%sPost%d' % (name, k), at, up(I.block_points([x - 1, py_, w + 2, 4], (b['height'] + 4) * B.DENSITY)), B.colour(col['timber']))
            for k in range(1, h // 8):
                s.polygon('%sBar%d' % (name, k), at, up(B.rect_points([x, y + k * 8 - b['height'], w, 1])), B.colour(col['timber']))
        else:
            # a trough: its dry inside seen from above
            s.polygon(name + 'Inside', at, up(B.rect_points([x + 2, y - b['height'] + 1, w - 4, 3])), B.colour(col['crack']))
    # the wagon wreck: on its side, its bed a wall of planks, one wheel in the air, two bare hoops, a shaft down
    x, y, w, h = wreck['foot']
    foot = y + h
    at, up = pic('Wreck', foot)
    s.polygon('WreckBed', at, up(B.rect_points([x, foot - 16, w, 16])), B.colour(col['plank']))
    for k in range(1, 4):
        s.polygon('WreckPlank%d' % k, at, up(B.rect_points([x, foot - 16 + k * 4, w, 1])), B.colour(col['timber']))
    for k, hx_ in enumerate((x + 10, x + 30)):
        s.polygon('WreckHoop%d' % k, at, up([[hx_, foot - 16], [hx_ + 2, foot - 26], [hx_ + 12, foot - 26], [hx_ + 14, foot - 16],
                                           [hx_ + 12, foot - 16], [hx_ + 11, foot - 24], [hx_ + 3, foot - 24], [hx_ + 2, foot - 16]]), B.colour(col['canvas_dark']))
    wx_ = x + w - 18
    top = foot - wreck['height']
    s.polygon('WreckWheel', at, up([[wx_ + 4, top], [wx_ + 10, top], [wx_ + 14, top + 4], [wx_ + 14, top + 10], [wx_ + 10, top + 14],
                                    [wx_ + 4, top + 14], [wx_, top + 10], [wx_, top + 4]]), B.colour(col['iron']))
    s.polygon('WreckWheelHub', at, up(B.rect_points([wx_ + 5, top + 5, 4, 4])), B.colour(col['plank']))
    s.polygon('WreckShaft', at, up(B.rect_points([x - 8, foot - 3, 10, 2])), B.colour(col['timber']))

    for p in plan.get('things', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        px_, py_ = p['at']
        name = B.pascal(p['id'])
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(px_), B.t(py_)), 'script': 'ExtResource("talk")',
                                         'speaker_id': '"%s"' % p['speaker'], 'verb': '"%s"' % p.get('verb', 'Look')})
        s.node('Shape', 'CollisionShape2D', parent + '/' + name, {'shape': 'SubResource("%s")' % s.circle_shape(30)})
    for p in plan.get('people', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        px_, py_ = p['at']
        name = B.pascal(p['id'])
        path = parent + '/' + name
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(px_), B.t(py_)), 'script': 'ExtResource("talk")',
                                         'speaker_id': '"%s"' % p['speaker'], 'marker_height': 82.0})
        s.node('Shape', 'CollisionShape2D', path, {'shape': 'SubResource("%s")' % s.circle_shape(40)})
        # a stand-in figure with its name over it, until the cast draws it (as on the Rift's east bank)
        s.polygon('Body', path, [[-4, -20], [4, -20], [4, 0], [-4, 0]], B.colour(p.get('colour', '#a0a0a0')))
        s.polygon('Head', path, [[-3, -26], [3, -26], [3, -21], [-3, -21]], B.colour('#d9b99a'))
        s.node('Name', 'Label', path, {'offset_left': -60, 'offset_top': -104, 'offset_right': 60, 'offset_bottom': -82,
                                        'text': '"%s"' % p.get('name', p['id']), 'horizontal_alignment': 1})
        s.node('Post', 'StaticBody2D', path, {'collision_mask': 0})
        s.node('Shape', 'CollisionShape2D', path + '/Post', {'shape': 'SubResource("%s")' % s.circle_shape(5)})
    for camp in plan['camps']:
        parent = s.wrap('Actors', camp, 'If_' + camp['id'])
        camp_name = B.pascal(camp['id']) + 'Camp'
        path = parent + '/' + camp_name
        s.node(camp_name, 'Node2D', parent, {'y_sort_enabled': 'true', 'script': 'ExtResource("camp")', 'camp_id': '"%s"' % camp['id']})
        s.node('Dresser', 'Node', path, {'script': 'ExtResource("dresser")', 'with_den': 'false'})
        for name, e in F.creatures(camp):
            props = {'position': B.vec(B.t(e['at'][0]), B.t(e['at'][1])), 'script': 'ExtResource("slice")', 'role': '"%s"' % e['role']}
            if 'run' in e:
                # it runs the road to and fro (enemies/road_runner.gd): the run's points, in texels
                props['script'] = 'ExtResource("runner")'
                props['road'] = 'PackedVector2Array(%s)' % ', '.join('%g, %g' % (B.t(qx), B.t(qy)) for qx, qy in e['run'])
            s.node(name, 'CharacterBody2D', path, props)
    # a camp cleared is told to the zone, so the game saves at once
    s.node('CampNews', 'Node', '.', {'script': 'ExtResource("news")'})

    s.node('Spawns', 'Node2D', '.')
    for sp_ in plan.get('spawns', []):
        s.node(sp_['id'], 'Marker2D', 'Spawns', {'position': B.vec(B.t(sp_['at'][0]), B.t(sp_['at'][1]))})
    s.node('Doors', 'Node2D', '.')
    for d in plan.get('doors', []):
        dx, dy, dw, dh = d['rect']
        name = d['id']
        props = {'position': B.vec(B.t(dx + dw / 2), B.t(dy + dh / 2)), 'script': 'ExtResource("door")',
                 'target_zone': '"%s"' % d['to'], 'target_spawn': '"%s"' % d.get('spawn', 'start')}
        if 'if' in d:
            props['only_if'] = json.dumps(json.dumps(d['if'], separators=(',', ':')))
        s.node(name, 'Area2D', 'Doors', props)
        s.node('Shape', 'CollisionShape2D', 'Doors/' + name, {'shape': 'SubResource("%s")' % s.rect_shape(B.t(dw), B.t(dh))})
    ext = ''.join('[ext_resource type="%s" path="%s" id="%s"]\n' % (typ, path, i) for i, typ, path in EXT)
    return '[gd_scene format=3]\n\n' + ext + '\n' + '\n'.join(s.subs) + '\n' + '\n'.join(s.nodes)


def main(argv):
    plan = json.load(open(PLAN))
    text = build(plan)
    if '--check' in argv:
        same = os.path.exists(OUT) and open(OUT).read() == text
        print('drovers_road: up to date' if same else 'drovers_road: stale (python3 game/tools/gen_drovers_road.py)')
        return 0 if same else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w') as f:
        f.write(text)
    print('wrote', os.path.relpath(OUT, GAME))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
