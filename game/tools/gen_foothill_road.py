#!/usr/bin/env python3
"""The Foothill Road from its plan: Fernhollow's siding, the pit head and the coal forest
(docs/vision/regions/foothill-road.md).

    python3 game/tools/gen_foothill_road.py           # writes game/zones/foothill_road/foothill_road.tscn
    python3 game/tools/gen_foothill_road.py --check   # exit 1 when the scene is not what the plan writes

Reads game/data/plans/foothill_road.json (world px) and writes the zone in texels (3 to the px) with the blockout
generator's pieces (tools/gen_blockout.py: its Scene, polygons, solids and Conditionals) and the ice caves' blocks
(tools/gen_ice_caves.py), as Driftwood's generator does: stand-in polygons for the coal forest, the road, the
crossing, the line and its rails, the siding's platform, the yard, the clearing, the green and the pond (every picture
that stands up is drawn in Actors at its foot line and y-sorts with the people); solids for
every cell that is no floor (the forest a full wall, the pond low, so shots fly over it: tools/gen_physics.py); the
train, the stop board, the cottages, the headframe, the burner's hut and the cover as blocks, each a solid; the
Deep Seam's door in the knoll's face, drawn shut until The fenced seam opens it, and its cage at the headframe once
sent up (zones/deep_seam, tools/gen_deep_seam.py); the things to look at (world/interactable.gd); the strand's
people as stand-in figures with their names (world/interactable.gd, as the Brackens' shepherd); the three camps
of Codex's creatures in the woodland looks (enemies/creature_dresser.gd), a creature with a run as a road runner
(enemies/road_runner.gd), a camp with `dug_in` kept dug in until its waking by the cutting's rule
(world/millrace_slip.gd, data/camps.json); a CampNews; spawns and the doors (the train back to the halt; the road
on past the fallen pine to Cogsworth, once The last stop is done in a build with the town; the Deep Seam's door and
its cage, in a build with the seam, as The fenced seam and the cage's lever open them). No art: the test
build tags the zone "unfinished art" (core/test_build.gd).
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_blockout as B  # noqa: E402
import gen_ice_caves as I  # noqa: E402

GAME = B.GAME
PLAN = os.path.join(GAME, 'data', 'plans', 'foothill_road.json')
OUT = os.path.join(GAME, 'zones', 'foothill_road', 'foothill_road.tscn')

EXT = B.EXT + [
    ('slice', 'Script', 'res://enemies/slice_enemy.gd'),
    ('runner', 'Script', 'res://enemies/road_runner.gd'),
    ('dresser', 'Script', 'res://enemies/creature_dresser.gd'),
    ('news', 'Script', 'res://world/camp_news.gd'),
    ('villager', 'Script', 'res://world/villager.gd'),
    ('slip', 'Script', 'res://world/millrace_slip.gd'),
]


def floor_grid(plan):
    """{(row, col): True} for every 8 px cell of the box that a room covers."""
    cell = I.CELL
    out = {}
    for item in plan['rooms']:
        x, y, w, h = item['rect']
        for r in range(y // cell, (y + h) // cell):
            for c in range(x // cell, (x + w) // cell):
                out[(r, c)] = True
    return out


def solid_rects(plan):
    """Every box cell that is no floor, merged into rectangles (world px) as tools/gen_ice_caves.py wall_rects
    merges them, in two sets: (water, walls). A cell is water when it lies in one of the plan's `water` rects."""
    bx, by, bw, bh = plan['box']
    cell = I.CELL
    cols, rows = bw // cell, bh // cell
    floor = floor_grid(plan)

    def wet(r, c):
        x, y = c * cell, r * cell
        return any(sx <= x < sx + sw and sy <= y < sy + sh for sx, sy, sw, sh in plan['water']['rects'])

    def merge(keep):
        open_spans = {}
        out = []
        for r in range(rows + 1):
            spans = set()
            if r < rows:
                c = 0
                while c < cols:
                    if not keep(r, c):
                        c += 1
                        continue
                    c0 = c
                    while c < cols and keep(r, c):
                        c += 1
                    spans.add((c0, c))
            for span, r0 in list(open_spans.items()):
                if span not in spans:
                    out.append([span[0] * cell, r0 * cell, (span[1] - span[0]) * cell, (r - r0) * cell])
                    del open_spans[span]
            for span in sorted(spans):
                open_spans.setdefault(span, r)
        return sorted(out, key=lambda q: (q[1], q[0]))

    return (merge(lambda r, c: (r, c) not in floor and wet(r, c)),
            merge(lambda r, c: (r, c) not in floor and not wet(r, c)))


def tree_spots(plan):
    """Where a stand-in conifer is drawn: on a fixed 24 px lattice (every other row shifted by 12), wherever the
    tree's 16 px square lies wholly on forest cells, so no tree stands on a floor, in the pond or on a building."""
    bx, by, bw, bh = plan['box']
    cell = I.CELL
    floor = floor_grid(plan)
    rails = plan['rails']
    rail_strip = [min(rails['xs']) - 3, rails['from'], max(rails['xs']) + 5 - (min(rails['xs']) - 3), rails['to'] - rails['from']]
    taken = [b['rect'] for b in plan['buildings']] + [plan['train']['rect']] + [w for w in plan['water']['rects']] + [rail_strip]
    spots = []
    for j, y in enumerate(range(by + 8, by + bh, 24)):
        for x in range(bx + (12 if j % 2 else 0), bx + bw, 24):
            if x + 16 > bx + bw or y + 16 > by + bh:
                continue
            cells = [(r, c) for r in range(y // cell, (y + 16 + cell - 1) // cell) for c in range(x // cell, (x + 16 + cell - 1) // cell)]
            if any(rc in floor for rc in cells):
                continue
            if any(tx - 4 < x + 16 and x < tx + tw + 4 and ty - 4 < y + 16 and y < ty + th + 4 for tx, ty, tw, th in taken):
                continue
            spots.append((x, y))
    return spots


def creatures(camp):
    """A camp's creatures in order: (node name, enemy). <Role><n>, numbered as the plan lists them
    (game/test/test_foothill_road.gd reads the names back)."""
    return [('%s%d' % (e['role'].capitalize(), i + 1), e) for i, e in enumerate(camp['enemies'])]


def build(plan):
    s = B.Scene()
    col = plan['colours']
    bx, by, bw, bh = plan['box']
    s.node('FoothillRoad', 'Node2D', None, {
        'y_sort_enabled': 'true', 'script': 'ExtResource("zone")', 'zone_id': '"%s"' % plan['id'],
        'bounds': 'Rect2(0, 0, %g, %g)' % (B.t(bw), B.t(bh))})

    # the ground: the coal forest everywhere (past the box's edges too), the pond, the floors over it, then the
    # line's sleepers and rails the zone's whole height, and conifers on the forest
    s.node('Ground', 'Node2D', '.', {'z_index': -10})
    s.polygon('Forest', 'Ground', B.rect_points([bx - 64, by - 64, bw + 128, bh + 128]), B.colour(col['forest']))
    for i, w in enumerate(plan['water']['rects']):
        s.polygon('Pond%d' % i, 'Ground', B.rect_points(w), B.colour(col['water']))
    for item in plan['rooms']:
        tone = (col['road'] if item.get('road') else col['ballast'] if item.get('ballast') else col['plank'] if item.get('plank')
                else col['grass'] if item.get('grass') else col['floor'])
        s.polygon('Floor_' + item['id'], 'Ground', B.rect_points(item['rect']), B.colour(tone))
    px_, py_, pw_, ph_ = next(r['rect'] for r in plan['rooms'] if r['id'] == 'platform')
    for i in range(1, ph_ // 8):
        s.polygon('PlankJoint%d' % i, 'Ground', B.rect_points([px_, py_ + i * 8, pw_, 1]), B.colour(col['plank_dark']))
    s.polygon('PlatformEdge', 'Ground', B.rect_points([px_ + pw_ - 3, py_, 3, ph_]), B.colour(col['edge']))
    for i, (x, y) in enumerate([(32, 386), (56, 387), (100, 386), (128, 389)]):
        s.polygon('Reed%d' % i, 'Ground', [[x, y + 6], [x + 1, y - 2], [x + 2, y + 6]], B.colour(col['reed']))
    rails = plan['rails']
    left, right = min(rails['xs']) - 3, max(rails['xs']) + 5
    for i, y in enumerate(range(rails['from'] + 4, rails['to'], rails['sleeper_every'])):
        s.polygon('Sleeper%d' % i, 'Ground', B.rect_points([left, y, right - left, 3]), B.colour(col['sleeper']))
    for i, x in enumerate(rails['xs']):
        s.polygon('Rail%d' % i, 'Ground', B.rect_points([x, rails['from'], 2, rails['to'] - rails['from']]), B.colour(col['rail']))
    for i, (x, y) in enumerate(tree_spots(plan)):
        tone = col['tree'] if (i * 7) % 3 else col['tree_dark']
        s.polygon('Tree%d' % i, 'Ground', [[x, y + 14], [x + 8, y], [x + 16, y + 14]], B.colour(tone))
        s.polygon('Trunk%d' % i, 'Ground', B.rect_points([x + 7, y + 14, 2, 2]), B.colour(col['sleeper']))

    s.node('Walls', 'Node2D', '.')
    edge = 8
    for name, r in (('EdgeN', [bx, by - edge, bw, edge]), ('EdgeS', [bx, by + bh, bw, edge]),
                    ('EdgeW', [bx - edge, by, edge, bh]), ('EdgeE', [bx + bw, by, edge, bh])):
        s.solid(name, 'Walls', r)
    water, walls = solid_rects(plan)
    for i, r in enumerate(walls):
        s.solid('Forest%d' % i, 'Walls', r)
    for i, r in enumerate(water):
        # low: it stops feet, and a shot flies over it (tools/gen_physics.py LOW_LAYER)
        s.solid('Water%d' % i, 'Walls', r, low=True)

    # props: the solids of everything that stands (the cottages, the blocks, the train, the stop board, the siding
    # board's foot), and the two pictures that lie flat on the forest's edge: the seam's door and the fallen pine
    s.node('Props', 'Node2D', '.', {'z_index': -5})
    tones = {'iron': (col['iron'], 'stone'), 'hut': (col['plank_dark'], 'timber'), 'coal': (col['coal'], 'earth'),
             'log': (col['plank'], 'timber')}
    for b in plan['buildings']:
        s.solid(B.pascal(b['id']) + 'Body', 'Props', b['rect'], face=(b.get('height', 24) * B.DENSITY, 'timber'))
    for b in plan['blocks']:
        s.solid(B.pascal(b['id']) + 'Body', 'Props', b['rect'], face=(b.get('height', 12) * B.DENSITY, tones[b['kind']][1]))
    tr = plan['train']
    s.solid('TrainBody', 'Props', tr['rect'], face=(26 * B.DENSITY, 'stone'))
    s.solid('StopBoardBody', 'Props', plan['stop_board']['rect'], face=(18 * B.DENSITY, 'timber'))
    bd = plan['siding_board']
    bx_, by_, bw_, bh_ = bd['board']
    s.solid('SidingBoardBody', 'Props', bd['foot'], face=((bh_ + bd['posts']) * B.DENSITY, 'timber'))
    seam = plan['seam_door']
    dx, dy, dw, dh = seam['rect']
    s.polygon('SeamFace', 'Props', B.rect_points([dx - 8, dy - 4, dw + 16, dh + 4]), B.colour(col['stone']))
    # the planks and the Company's chain, while the door is shut (The fenced seam opens it: `shut_if`)
    shut = s.wrap('Props', {'if': seam['shut_if']} if 'shut_if' in seam else {}, 'If_seam_shut')
    s.polygon('SeamDoor', shut, B.rect_points([dx, dy, dw, dh]), B.colour(col['plank_dark']))
    s.polygon('SeamChain', shut, B.rect_points([dx, dy + dh / 2 - 1, dw, 2]), B.colour(col['iron']))
    fx, fy, fw, fh = plan['fallen_pine']['rect']
    # the Deep Seam's cage at the headframe once sent up: its side posts are solids, so only a step in between rides
    cage_posts = plan.get('cage_up', {}).get('posts', [])
    if cage_posts:
        posts_at = s.wrap('Props', plan['cage_up'], 'If_cage_up')
        for i, r in enumerate(cage_posts):
            s.solid('CagePost%d' % i, posts_at, r, face=(16 * B.DENSITY, 'stone'))
    s.polygon('FallenPine', 'Props', [[fx, fy + 2], [fx + fw, fy], [fx + fw, fy + fh - 2], [fx, fy + fh]], B.colour(col['plank_dark']))
    s.polygon('FallenPineCrown', 'Props', [[fx + fw - 16, fy - 6], [fx + fw + 8, fy + fh / 2], [fx + fw - 16, fy + fh + 6]], B.colour(col['tree']))

    # actors: y-sorted with the player. Every picture that stands up out of the ground (the cottages, the blocks, the
    # engine and the carriage, the stop board, the siding board) is one of them, a Pic_<Name> at its foot line, so
    # it sorts with the people and a walker behind it is drawn behind it (game/test/test_foothill_road.gd holds it)
    s.node('Actors', 'Node2D', '.', {'y_sort_enabled': 'true'})

    def pic(name, foot):
        """A picture's own node in Actors at its foot line; its polygons are drawn relative to it."""
        s.node('Pic_' + name, 'Node2D', 'Actors', {'position': B.vec(0, B.t(foot))})
        return 'Actors/Pic_' + name, (lambda pts: [[qx, qy - foot] for qx, qy in pts])

    for b in plan['buildings']:
        name = B.pascal(b['id'])
        x, y, w, h = b['rect']
        tall = b.get('height', 24)
        at, up = pic(name, y + h)
        s.polygon(name, at, up(I.block_points(b['rect'], tall * B.DENSITY)), B.colour(col['wall']))
        s.polygon(name + 'Roof', at, up([[x - 2, y - tall], [x + w + 2, y - tall], [x + w - 6, y - tall - 12], [x + 6, y - tall - 12]]),
                  B.colour(col['roof']))
        dx, dy = b['door']
        s.polygon(name + 'Door', at, up(B.rect_points([dx - 5, dy - 12, 10, 12])), B.colour(col['plank_dark']))
        for k, wx in enumerate((x + 6, x + w - 14)):
            s.polygon('%sWindow%d' % (name, k), at, up(B.rect_points([wx, y + h - 18, 8, 7])), B.colour(col['window_dark']))
    for b in plan['blocks']:
        name = B.pascal(b['id'])
        x, y, w, h = b['rect']
        tall = b.get('height', 12)
        at, up = pic(name, y + h)
        s.polygon(name, at, up(I.block_points(b['rect'], tall * B.DENSITY)), B.colour(tones[b['kind']][0]))
        if b['kind'] == 'iron':
            # the headframe: two legs and the wheel at the top, over the shaft
            s.polygon(name + 'Wheel', at, up(B.rect_points([x + w / 2 - 6, y - tall - 6, 12, 12])), B.colour(col['stone_top']))
        elif b['kind'] == 'hut':
            s.polygon(name + 'Roof', at, up([[x - 2, y - tall], [x + w + 2, y - tall], [x + w / 2, y - tall - 10]]), B.colour(col['roof']))
            if 'door' in b:
                s.polygon(name + 'Door', at, up(B.rect_points(b['door'])), B.colour(col['coal']))
    x, y, w, h = tr['rect']
    ex, ey, ew, eh = tr['engine']
    at, up = pic('Engine', ey + eh)
    s.polygon('Engine', at, up(I.block_points(tr['engine'], 22 * B.DENSITY)), B.colour(col['engine']))
    s.polygon('Chimney', at, up(B.rect_points([ex + ew / 2 - 3, ey - 30, 6, 10])), B.colour(col['iron']))
    at, up = pic('Carriage', y + h)
    s.polygon('Carriage', at, up(I.block_points([x, ey + eh, w, h - eh], 26 * B.DENSITY)), B.colour(col['carriage']))
    for k in range(3):
        s.polygon('CarriageWindow%d' % k, at, up(B.rect_points([x + 2, ey + eh - 20 + k * 16, 3, 8])), B.colour(col['window_dark']))
    # the carriage door on the carriage's platform side, where the door back is
    s.polygon('CarriageDoor', at, up(B.rect_points(tr['door'])), B.colour(col['plank_dark']))
    sx, sy, sw, sh = plan['stop_board']['rect']
    at, up = pic('StopBoard', sy + sh)
    for k, px in enumerate((sx + 3, sx + sw - 5)):
        s.polygon('StopBoardPost%d' % k, at, up(B.rect_points([px, sy - 10, 2, 10 + sh])), B.colour(col['iron']))
    s.polygon('StopBoard', at, up(B.rect_points([sx + 4, sy - 18, sw - 8, 8])), B.colour('#c84a3a'))
    # the siding's name board on its two posts, a small solid at their foot
    at, up = pic('SidingBoard', by_ + bh_ + bd['posts'])
    for k, px in enumerate((bx_ + 2, bx_ + bw_ - 4)):
        s.polygon('SidingBoardPost%d' % k, at, up(B.rect_points([px, by_ + bh_, 2, bd['posts']])), B.colour(col['plank_dark']))
    s.polygon('SidingBoard', at, up(B.rect_points(bd['board'])), B.colour(col['edge']))
    s.polygon('SidingBoardLetters', at, up(B.rect_points([bx_ + 3, by_ + 2, bw_ - 6, 2])), B.colour(col['iron']))
    # the seam's door open: a dark mouth over the planks' place, drawn in Actors (at the zone's top, so behind the
    # people) to keep Props as it was; and the cage at the headframe's foot once it has been sent up
    if 'open_if' in seam:
        mx, my, mw, mh = seam['rect']
        mouth = s.wrap('Actors', {'if': seam['open_if']}, 'If_seam_open')
        s.polygon('SeamMouth', mouth, B.rect_points([mx + 2, my + 2, mw - 4, mh - 2]), B.colour(col['coal']))
    cage = plan.get('cage_up')
    if cage:
        cx, cy, cw, ch = cage['rect']
        up_ = s.wrap('Actors', cage, 'If_cage_up')
        s.node('Cage', 'Node2D', up_, {'position': B.vec(0, B.t(cy + ch))})
        s.polygon('CageBody', up_ + '/Cage', [[qx, qy - cy - ch] for qx, qy in B.rect_points(cage['rect'])], B.colour(col['iron']))
        s.polygon('CageRoof', up_ + '/Cage', [[qx, qy - cy - ch] for qx, qy in B.rect_points([cx - 1, cy - 2, cw + 2, 3])],
                  B.colour(col['stone_top']))
    for p in plan.get('things', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        px, py = p['at']
        name = B.pascal(p['id'])
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(px), B.t(py)), 'script': 'ExtResource("talk")',
                                         'speaker_id': '"%s"' % p['speaker'], 'verb': '"%s"' % p.get('verb', 'Look')})
        s.node('Shape', 'CollisionShape2D', parent + '/' + name, {'shape': 'SubResource("%s")' % s.circle_shape(30)})
        if p['id'] == 'eel_trap':
            # the trap at the water's edge: a withy pot on its side
            s.polygon('Pot', parent + '/' + name, [[-4, 0], [-3, -3], [3, -3], [4, 0]], B.colour(col['plank']))
        elif p['id'] == 'bell_forest':
            # Cogsworth's clock bell on its side in the moss, drawn on its talk node at its foot so it sorts with the people
            # (The buried bell, zones/cogsworth Pic_ClockTower/If_bell_hung)
            s.polygon('Bell', parent + '/' + name, [[-6, 0], [-4, -8], [4, -8], [6, 0]], B.colour('#b0803a'))
    for p in plan.get('people', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        px, py = p['at']
        name = B.pascal(p['id'])
        path = parent + '/' + name
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(px), B.t(py)), 'script': 'ExtResource("talk")',
                                         'speaker_id': '"%s"' % p['speaker'], 'marker_height': 82.0})
        s.node('Shape', 'CollisionShape2D', path, {'shape': 'SubResource("%s")' % s.circle_shape(40)})
        if 'character' in p:
            s.node('Body', 'AnimatedSprite2D', path, {'script': 'ExtResource("villager")', 'character': '"%s"' % p['character'],
                                                       'facing_at_rest': '"%s"' % p.get('facing', 'S'), 'work': 'false',
                                                       'centered': 'false', 'offset': 'Vector2(-80, -136)'})
        else:
            # a stand-in figure with its name over it, until the cast draws it (as the Brackens' shepherd)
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
        for name, e in creatures(camp):
            props = {'position': B.vec(B.t(e['at'][0]), B.t(e['at'][1])), 'script': 'ExtResource("slice")', 'role': '"%s"' % e['role']}
            if 'run' in e:
                # it runs the line to and fro (enemies/road_runner.gd): the run's points, in texels
                props['script'] = 'ExtResource("runner")'
                props['road'] = 'PackedVector2Array(%s)' % ', '.join('%g, %g' % (B.t(qx), B.t(qy)) for qx, qy in e['run'])
            s.node(name, 'CharacterBody2D', path, props)
    # a camp of one room dug in until its waking (data/camps.json wake_if): the cutting's rule (world/millrace_slip.gd),
    # with no find; a marker where its room is, for the settling dust
    for camp in plan['camps']:
        dug = camp.get('dug_in')
        if not dug:
            continue
        s.node(dug['node'], 'Node2D', '.', {'script': 'ExtResource("slip")',
                                             'camp_path': 'NodePath("../Actors/%sCamp")' % B.pascal(camp['id'])})
        s.node(dug['room'], 'Marker2D', dug['node'], {'position': B.vec(B.t(dug['at'][0]), B.t(dug['at'][1]))})
    # a camp cleared is told to the zone, so the game saves and the pictures that wait on it show at once
    s.node('CampNews', 'Node', '.', {'script': 'ExtResource("news")'})

    s.node('Spawns', 'Node2D', '.')
    for sp in plan.get('spawns', []):
        s.node(sp['id'], 'Marker2D', 'Spawns', {'position': B.vec(B.t(sp['at'][0]), B.t(sp['at'][1]))})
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
        print('foothill_road: up to date' if same else 'foothill_road: stale (python3 game/tools/gen_foothill_road.py)')
        return 0 if same else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w') as f:
        f.write(text)
    print('wrote', os.path.relpath(OUT, GAME))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
