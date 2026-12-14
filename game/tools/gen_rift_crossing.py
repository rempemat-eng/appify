#!/usr/bin/env python3
"""The Rift crossing, act 3's first zone, from its plan: the rail's end where the desert line's train stops, the
broken viaduct, the rim path, Drover's bridge, the water-seller's handcart on the east bank and the far pier on the
west bank (docs/vision/regions/rift-crossing.md).

    python3 game/tools/gen_rift_crossing.py           # writes game/zones/rift_crossing/rift_crossing.tscn
    python3 game/tools/gen_rift_crossing.py --check   # exit 1 when the scene is not what the plan writes

Reads game/data/plans/rift_crossing.json (world px) and writes the zone in texels (3 to the px) with the blockout
generator's pieces (tools/gen_blockout.py: its Scene, polygons, solids and Conditionals), the ice caves' blocks
(tools/gen_ice_caves.py) and the Foothill Road's floor and solids (tools/gen_foothill_road.py), as the Towpath's
generator does: stand-in polygons for the scrub on both banks, the Rift's gorge with its banded walls, its green
strip and its stream (all past the zone's north and south edges), the floors, the Drover's Road on west beyond its
gate, the boulders the path bends round, Drover's bridge's pier and abutments under its deck, the viaduct's two
stumps on their piers with the span fallen across the stream, the line's sleepers and rails, the buffer of sleepers
and the desert line's train as it stands at Cogsworth's platform, with its carriage door open; solids for every
cell that is no floor (the banks and the line's bed a full wall, the gorge low, so shots fly over it:
tools/gen_physics.py); the blocks (the parapets, the rim's rails, the gate and the waymark, each low) and the
handcart's foot, each a solid, the gate's leaf only while it is shut (it stands open, with the door to the Drover's
Road in it, once The broken span is done in a build with that zone); the gorge's wind over the deck (world/draught.gd) with a dust look; every picture
that stands up (the blocks and the handcart) y-sorted with the people by its foot; the things to look at
(world/interactable.gd); the water-seller as a stand-in figure with her name (as the Towpath's Clack), gone with her
handcart (its solid and its picture) once she has crossed to Palm Spring (world/gone_if.gd); the bridge's
creatures in the woodland looks (enemies/creature_dresser.gd); a CampNews; spawns and the door. No art: the test
build tags the zone "unfinished art" (core/test_build.gd).
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_blockout as B  # noqa: E402
import gen_foothill_road as F  # noqa: E402
import gen_ice_caves as I  # noqa: E402

GAME = B.GAME
PLAN = os.path.join(GAME, 'data', 'plans', 'rift_crossing.json')
OUT = os.path.join(GAME, 'zones', 'rift_crossing', 'rift_crossing.tscn')
PAST = 64   # px past the box's edges that the ground, the gorge and the line are drawn

EXT = B.EXT + [
    ('slice', 'Script', 'res://enemies/slice_enemy.gd'),
    ('dresser', 'Script', 'res://enemies/creature_dresser.gd'),
    ('news', 'Script', 'res://world/camp_news.gd'),
    ('draught', 'Script', 'res://world/draught.gd'),
    ('gone', 'Script', 'res://world/gone_if.gd'),
]


def solids(plan):
    """(low, walls): every box cell that is no floor, merged into rectangles (world px) by the Foothill Road's
    rule, the cells inside `low` low (the gorge) and the rest full walls."""
    return F.solid_rects({'box': plan['box'], 'rooms': plan['rooms'], 'water': plan['low']})


def tufts(plan):
    """Where a tuft of thorn scrub is drawn: on a fixed 32 px lattice (every other row shifted by 16), wherever
    the cell is neither floor nor gorge nor under the line, the train, the road west or the boulders."""
    bx, by, bw, bh = plan['box']
    keep_off = [r['rect'] for r in plan['rooms']] + plan['low']['rects'] + plan['outcrop']['rects'] + [
        plan['train']['band'], plan['road_west']['rect'], [bx, min(plan['rails']['ys']) - 8, bw, 32]]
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
    s.node('RiftCrossing', 'Node2D', None, {
        'y_sort_enabled': 'true', 'script': 'ExtResource("zone")', 'zone_id': '"%s"' % plan['id'],
        'bounds': 'Rect2(0, 0, %g, %g)' % (B.t(bw), B.t(bh))})

    # the ground, all flat: the scrub everywhere (past the box's edges too) with its tufts and the boulders the
    # path bends round; the Rift's gorge down the whole zone and past it, its banded walls, its dark floor, the
    # green strip and the stream; the road on west beyond the gate; the bridge's pier and abutments and the
    # viaduct's piers and fallen span in the gorge; the floors; the deck's joints; the viaduct's two stumps; the
    # line's sleepers and rails; the buffer; the train
    s.node('Ground', 'Node2D', '.', {'z_index': -10})
    s.polygon('Scrub', 'Ground', B.rect_points([bx - PAST, by - PAST, bw + 2 * PAST, bh + 2 * PAST]), B.colour(col['scrub']))
    for i, (x, y) in enumerate(tufts(plan)):
        s.polygon('Tuft%d' % i, 'Ground', [[x, y], [x + 3, y - 4], [x + 6, y]], B.colour(col['tuft']))
    for i, r in enumerate(plan['outcrop']['rects']):
        x, y, w, h = r
        s.polygon('Boulder%d' % i, 'Ground', [[x + 3, y], [x + w - 3, y], [x + w, y + 4], [x + w, y + h - 3], [x + w - 4, y + h],
                                              [x + 4, y + h], [x, y + h - 4], [x, y + 3]], B.colour(col['boulder']))
    gx, gy, gw, gh = plan['low']['rects'][0]
    top, tall = by - PAST, bh + 2 * PAST
    g = plan['gorge']
    s.polygon('Gorge', 'Ground', B.rect_points([gx, top, gw, tall]), B.colour(col['gorge']))
    for k in range(3):
        band = B.colour(col['band_%d' % (k + 1)])
        s.polygon('GorgeBandEast%d' % k, 'Ground', B.rect_points([gx + gw - (k + 1) * g['band'], top, g['band'], tall]), band)
        s.polygon('GorgeBandWest%d' % k, 'Ground', B.rect_points([gx + k * g['band'], top, g['band'], tall]), band)
    wx, ww = g['stream']
    s.polygon('GorgeGreen', 'Ground', B.rect_points([wx - g['green'], top, ww + 2 * g['green'], tall]), B.colour(col['green']))
    s.polygon('Stream', 'Ground', B.rect_points([wx, top, ww, tall]), B.colour(col['water']))
    for i, y in enumerate(range(by + 8, by + bh, 36)):
        s.polygon('StreamRipple%d' % i, 'Ground', B.rect_points([wx + 4 + (i % 2) * 10, y, 1, 10]), B.colour(col['water_light']))
    s.polygon('RoadWest', 'Ground', B.rect_points([plan['road_west']['rect'][0] - PAST, plan['road_west']['rect'][1],
                                                   plan['road_west']['rect'][2] + PAST, plan['road_west']['rect'][3]]), B.colour(col['road']))
    br = plan['bridge']
    s.polygon('BridgePier', 'Ground', B.rect_points(br['pier']), B.colour(col['stone_dark']))
    for k, r in enumerate(br['abutments']):
        s.polygon('BridgeAbutment%d' % k, 'Ground', B.rect_points(r), B.colour(col['stone_dark']))
    v = plan['viaduct']
    dy0, dy1 = v['deck_y']
    for k, r in enumerate(v['piers']):
        s.polygon('ViaductPier%d' % k, 'Ground', B.rect_points(r), B.colour(col['stone_dark']))
    s.polygon('ViaductFallenPier', 'Ground', B.rect_points(v['fallen_pier']), B.colour(col['band_3']))
    s.polygon('ViaductFallenSpan', 'Ground', v['fallen'], B.colour(col['stone_dark']))
    (ax, ay), (bx_, by_), (cx, cy), (dx, dy) = v['fallen']
    for k, f in enumerate((0.3, 0.7)):
        # the two rails still on the fallen span, along it
        s.polygon('ViaductFallenRail%d' % k, 'Ground', [[ax + (dx - ax) * f, ay + (dy - ay) * f], [bx_ + (cx - bx_) * f, by_ + (cy - by_) * f],
                                                        [bx_ + (cx - bx_) * f, by_ + (cy - by_) * f + 1.5], [ax + (dx - ax) * f, ay + (dy - ay) * f + 1.5]],
                  B.colour(col['rail']))
    for item in plan['rooms']:
        s.polygon('Floor_' + item['id'], 'Ground', B.rect_points(item['rect']), B.colour(col[item['tone']]))
    x, y, w, h = next(r['rect'] for r in plan['rooms'] if r['id'] == 'deck')
    for i in range(1, w // 12):
        s.polygon('DeckJoint%d' % i, 'Ground', B.rect_points([x + i * 12, y, 1, h]), B.colour(col['deck_joint']))
    # the stumps: stone decks out from each rim, ragged at their broken ends
    (e0, e1), (w0, w1) = v['east_stump'], v['west_stump']
    s.polygon('ViaductEastStump', 'Ground', [[e0 + 3, dy0], [e1, dy0], [e1, dy1], [e0, dy1], [e0 + 4, dy0 + 17], [e0 + 1, dy0 + 9]], B.colour(col['stone']))
    s.polygon('ViaductWestStump', 'Ground', [[w0, dy0], [w1 - 3, dy0], [w1, dy0 + 8], [w1 - 4, dy0 + 15], [w1 - 1, dy1], [w0, dy1]], B.colour(col['stone']))
    rails = plan['rails']
    rail_top, rail_bottom = min(rails['ys']) - 3, max(rails['ys']) + 5
    n = 0
    for x0, x1 in rails['spans']:
        a = x0 - PAST if x0 <= bx else x0
        b = x1 + PAST if x1 >= bx + bw else x1
        for x in range(a + 4, b - 3, rails['sleeper_every']):
            s.polygon('Sleeper%d' % n, 'Ground', B.rect_points([x, rail_top, 3, rail_bottom - rail_top]), B.colour(col['sleeper']))
            n += 1
    for k, (x0, x1) in enumerate(rails['spans']):
        a = x0 - PAST if x0 <= bx else x0
        b = x1 + PAST if x1 >= bx + bw else x1
        for i, y in enumerate(rails['ys']):
            s.polygon('Rail%d_%d' % (k, i), 'Ground', B.rect_points([a, y, b - a, 2]), B.colour(col['rail']))
    fx, fy, fw, fh = plan['buffer']['rect']
    s.polygon('Buffer', 'Ground', I.block_points(plan['buffer']['rect'], 6 * B.DENSITY), B.colour(col['sleeper']))
    s.polygon('BufferBoard', 'Ground', B.rect_points([fx, fy - 4, fw, 4]), B.colour(col['board']))
    # the desert line's train at the rail's end, the shapes it has at Cogsworth's platform (tools/gen_cogsworth.py):
    # headed west, the engine with its chimney at the front and its cab at the back, the tender, then the carriage
    # with its windows and the board that says WEST, each with its wheels along its foot; here the carriage's door
    # stands open over a step down to the trackside
    tr = plan['train']
    ex, ey, ew, eh = tr['engine']
    etall = tr['engine_height']
    s.polygon('TrainEngine', 'Ground', I.block_points(tr['engine'], etall * B.DENSITY), B.colour(col['engine']))
    s.polygon('TrainBoiler', 'Ground', B.rect_points([ex, ey + eh - 22, ew - 22, 14]), B.colour(col['iron']))
    s.polygon('TrainChimney', 'Ground', B.rect_points([ex + 8, ey - etall - 10, 8, 10]), B.colour(col['iron']))
    s.polygon('TrainCab', 'Ground', B.rect_points([ex + ew - 20, ey + eh - etall + 4, 16, 14]), B.colour(col['window_dark']))
    s.polygon('TrainLamp', 'Ground', B.rect_points([ex + 2, ey + eh - 16, 4, 4]), B.colour(col['window_lit']))
    tx, ty, tw, th = tr['tender']
    tall = tr['height']
    s.polygon('TrainTender', 'Ground', I.block_points(tr['tender'], (tall - 2) * B.DENSITY), B.colour(col['engine']))
    s.polygon('TrainCoal', 'Ground', B.rect_points([tx + 2, ty - tall + 2, tw - 4, 6]), B.colour(col['heap']))
    for k, c in enumerate(tr['carriages']):
        cx_, cy_, cw_, ch_ = c
        s.polygon('TrainCarriage%d' % k, 'Ground', I.block_points(c, tall * B.DENSITY), B.colour(col['carriage']))
        # a carriage with a door (12 wide and as tall as a person: world-rules 12.2) has its board over the door and
        # its windows either side of it, so the door covers neither; one without keeps its board and its row of windows
        door = tr.get('door')
        if door is not None and not (cx_ <= door[0] and door[0] + door[2] <= cx_ + cw_):
            door = None
        board_y = cy_ + ch_ - tall + 2 if door is None else door[1] - 6
        board_x = cx_ + cw_ / 2 - 12 if door is None else door[0] + door[2] / 2 - 12
        s.polygon('TrainBoard%d' % k, 'Ground', B.rect_points([board_x, board_y, 24, 4]), B.colour(col['edge']))
        if door is None:
            window_xs = list(range(cx_ + 6, cx_ + cw_ - 6, 14))
        else:
            window_xs = (list(range(cx_ + 6, door[0] - 4 - 8 + 1, 12))
                         + list(range(door[0] + door[2] + 4, cx_ + cw_ - 4 - 8 + 1, 12)))
        for j_, wx_ in enumerate(window_xs):
            s.polygon('TrainWindow%d_%d' % (k, j_), 'Ground', B.rect_points([wx_, cy_ + ch_ - tall + 9, 8, 6]), B.colour(col['window_dark']))
    for k, (wx0, wx1) in enumerate([(ex, ex + ew), (tx, tx + tw)] + [(c[0], c[0] + c[2]) for c in tr['carriages']]):
        for m, wx_ in enumerate(range(wx0 + 4, wx1 - 6, 12)):
            s.polygon('TrainWheel%d_%d' % (k, m), 'Ground', B.rect_points([wx_, ey + eh - 4, 6, 4]), B.colour(col['iron']))
    s.polygon('TrainDoor', 'Ground', B.rect_points(tr['door']), B.colour(col['window_lit']))
    s.polygon('TrainStep', 'Ground', B.rect_points(tr['step']), B.colour(col['plank']))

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
        s.solid('Gorge%d' % i, 'Walls', r, low=True)

    # the solids of everything that stands: the blocks (low) and the handcart's foot (a full solid: with its
    # parasol it is taller than a person)
    s.node('Props', 'Node2D', '.', {'z_index': -5})
    tones = {'stone': (col['stone'], 'stone'), 'timber': (col['timber'], 'timber'), 'board': (col['board'], 'timber'),
             'gate': (col['plank'], 'timber')}
    for b in plan['blocks']:
        face = (b['height'] * B.DENSITY, tones[b['kind']][1])
        if 'shut_ifs' in b:
            # the gate's leaf: a solid only while it is shut (each case of "not open" is a Conditional of its own)
            for k, cond in enumerate(b['shut_ifs']):
                s.solid(B.pascal(b['id']) + 'Body', s.wrap('Props', {'if': cond}, 'If_%s_shut%d' % (b['id'], k)), b['rect'], low=True, face=face)
            continue
        s.solid(B.pascal(b['id']) + 'Body', 'Props', b['rect'], low=True, face=face)
    cart = plan['cart']
    s.solid('CartBody', 'Props', cart['foot'], face=(cart['parasol'] * B.DENSITY, 'timber'))
    gone = json.dumps(json.dumps(cart['gone_if'], separators=(',', ':'))) if 'gone_if' in cart else None
    if gone:
        # the cart goes with her (world/gone_if.gd): its solid off and, below, its picture hidden, each node keeping its path
        s.node('Gone', 'Node', 'Props/CartBody', {'script': 'ExtResource("gone")', 'gone_if': gone})

    # the gorge's wind over the deck: the ice caves' draught (world/draught.gd) with a dust look. Nothing on the
    # deck gives a lee (`lee_mask` 0), so its streaks are drawn exactly where it shoves; they draw over the deck
    # and, as the ice caves' do (the draught sets z_index 2), over everyone
    s.node('Draughts', 'Node2D', '.')
    for d in plan['draughts']:
        x, y, w, h = d['rect']
        s.node(B.pascal(d['id']), 'Node2D', 'Draughts', {
            'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("draught")',
            'lane': B.vec(B.t(w), B.t(h)), 'wind': B.vec(*d['wind']), 'calm': d['calm'], 'tell': d['tell'],
            'gust': d['gust'], 'phase': d.get('phase', 0.0), 'push': d.get('push', 450), 'lee': d.get('lee', 96),
            'lee_mask': d.get('lee_mask', 1), 'streak_colour': B.colour(col['dust']), 'tell_colour': B.colour(col['dust_tell'])})

    # actors: y-sorted with the player. Every picture that stands up out of the ground (the blocks, the handcart)
    # is one of them, a Pic_<Name> at its foot, so it sorts with the people by its foot line
    # (game/test/test_rift_crossing.gd holds this)
    s.node('Actors', 'Node2D', '.', {'y_sort_enabled': 'true'})

    def pic(name, foot):
        """A picture's own node in Actors at its foot line; its polygons are drawn relative to it."""
        s.node('Pic_' + name, 'Node2D', 'Actors', {'position': B.vec(0, B.t(foot))})
        return 'Actors/Pic_' + name, (lambda pts: [[qx, qy - foot] for qx, qy in pts])

    for b in plan['blocks']:
        name = B.pascal(b['id'])
        x, y, w, h = b['rect']
        at, up = pic(name, y + h)
        if b['kind'] == 'gate':
            # a field gate: two heavier posts, which stand either way, and its leaf: three bars seen end on while it
            # is shut, so it reads shut across the road, or swung back west along the road's north side once it is
            # open (docs/vision/regions/drovers-road.md), each in a Conditional inside the picture's own node
            for k, cond in enumerate(b['shut_ifs']):
                shut = s.wrap(at, {'if': cond}, 'Shut%d' % k)
                s.polygon(name, shut, up(I.block_points(b['rect'], b['height'] * B.DENSITY)), B.colour(tones[b['kind']][0]))
                for m in range(1, h // 12):
                    s.polygon('%sBrace%d' % (name, m), shut, up(B.rect_points([x, y + m * 12 - b['height'], w, 1])), B.colour(col['timber']))
            opened = s.wrap(at, {'if': b['open_if']}, 'Open')
            leaf = [x - b['leaf'], y, b['leaf'], 4]
            s.polygon(name + 'Leaf', opened, up(I.block_points(leaf, b['height'] * B.DENSITY)), B.colour(tones[b['kind']][0]))
            for m in range(1, 3):
                s.polygon('%sLeafBar%d' % (name, m), opened, up(B.rect_points([leaf[0], y + 4 - m * 5, leaf[2], 1])), B.colour(col['timber']))
            for k, py in enumerate((y, y + h - 4)):
                s.polygon('%sPost%d' % (name, k), at, up(I.block_points([x - 1, py, w + 2, 4], (b['height'] + 4) * B.DENSITY)), B.colour(col['timber']))
            continue
        s.polygon(name, at, up(I.block_points(b['rect'], b['height'] * B.DENSITY)), B.colour(tones[b['kind']][0]))
    # the water-seller's handcart: its two wheels, its bed, two barrels standing on it with their hoops, the
    # parasol's pole and cloth over them, and its shafts down on the road
    x, y, w, h = cart['foot']
    foot = y + h
    at, up = pic('Cart', foot)
    sx, sy, sw, sh = cart['shafts']
    for k, yy in enumerate((sy, sy + sh - 2)):
        s.polygon('CartShaft%d' % k, at, up(B.rect_points([sx, yy, sw, 2])), B.colour(col['timber']))
    bed_top = foot - cart['bed']
    s.polygon('CartBed', at, up(B.rect_points([x, bed_top, w, cart['bed'] - 4])), B.colour(col['plank']))
    for k, wx_ in enumerate((x + 4, x + w - 14)):
        s.polygon('CartWheel%d' % k, at, up([[wx_ + 3, foot - 10], [wx_ + 7, foot - 10], [wx_ + 10, foot - 7], [wx_ + 10, foot - 3],
                                           [wx_ + 7, foot], [wx_ + 3, foot], [wx_, foot - 3], [wx_, foot - 7]]), B.colour(col['iron']))
    for k, bx0 in enumerate((x + 5, x + 21)):
        s.polygon('CartBarrel%d' % k, at, up(B.rect_points([bx0, bed_top - cart['barrel'], 12, cart['barrel']])), B.colour(col['barrel']))
        for m, hy in enumerate((bed_top - cart['barrel'] + 3, bed_top - 4)):
            s.polygon('CartBarrel%dHoop%d' % (k, m), at, up(B.rect_points([bx0, hy, 12, 1])), B.colour(col['hoop']))
    s.polygon('CartPole', at, up(B.rect_points([x + w / 2 - 1, foot - cart['parasol'] + 4, 2, cart['parasol'] - cart['bed'] - 4])), B.colour(col['timber']))
    s.polygon('CartParasol', at, up([[x - 4, foot - cart['parasol'] + 8], [x + w / 2 - 8, foot - cart['parasol']], [x + w / 2 + 8, foot - cart['parasol']],
                                     [x + w + 4, foot - cart['parasol'] + 8]]), B.colour(col['canvas']))
    if gone:
        s.node('Gone', 'Node', at, {'script': 'ExtResource("gone")', 'gone_if': gone})

    for p in plan.get('things', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        px, py = p['at']
        name = B.pascal(p['id'])
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(px), B.t(py)), 'script': 'ExtResource("talk")',
                                         'speaker_id': '"%s"' % p['speaker'], 'verb': '"%s"' % p.get('verb', 'Look')})
        s.node('Shape', 'CollisionShape2D', parent + '/' + name, {'shape': 'SubResource("%s")' % s.circle_shape(30)})
    for p in plan.get('people', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        px, py = p['at']
        name = B.pascal(p['id'])
        path = parent + '/' + name
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(px), B.t(py)), 'script': 'ExtResource("talk")',
                                         'speaker_id': '"%s"' % p['speaker'], 'marker_height': 82.0})
        s.node('Shape', 'CollisionShape2D', path, {'shape': 'SubResource("%s")' % s.circle_shape(40)})
        # a stand-in figure with its name over it, until the cast draws it (as the Towpath's Clack)
        s.polygon('Body', path, [[-4, -20], [4, -20], [4, 0], [-4, 0]], B.colour(p.get('colour', '#a0a0a0')))
        s.polygon('Head', path, [[-3, -26], [3, -26], [3, -21], [-3, -21]], B.colour('#d9b99a'))
        s.node('Name', 'Label', path, {'offset_left': -60, 'offset_top': -104, 'offset_right': 60, 'offset_bottom': -82,
                                        'text': '"%s"' % p.get('name', p['id']), 'horizontal_alignment': 1})
        s.node('Post', 'StaticBody2D', path, {'collision_mask': 0})
        s.node('Shape', 'CollisionShape2D', path + '/Post', {'shape': 'SubResource("%s")' % s.circle_shape(5)})
        if 'gone_if' in p:
            # gone from here while the condition holds, her own node keeping its path (world/gone_if.gd)
            s.node('Gone', 'Node', path, {'script': 'ExtResource("gone")',
                                           'gone_if': json.dumps(json.dumps(p['gone_if'], separators=(',', ':')))})
    for camp in plan['camps']:
        parent = s.wrap('Actors', camp, 'If_' + camp['id'])
        camp_name = B.pascal(camp['id']) + 'Camp'
        path = parent + '/' + camp_name
        s.node(camp_name, 'Node2D', parent, {'y_sort_enabled': 'true', 'script': 'ExtResource("camp")', 'camp_id': '"%s"' % camp['id']})
        s.node('Dresser', 'Node', path, {'script': 'ExtResource("dresser")', 'with_den': 'false'})
        for name, e in F.creatures(camp):
            s.node(name, 'CharacterBody2D', path, {'position': B.vec(B.t(e['at'][0]), B.t(e['at'][1])),
                                                    'script': 'ExtResource("slice")', 'role': '"%s"' % e['role']})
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
        print('rift_crossing: up to date' if same else 'rift_crossing: stale (python3 game/tools/gen_rift_crossing.py)')
        return 0 if same else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w') as f:
        f.write(text)
    print('wrote', os.path.relpath(OUT, GAME))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
