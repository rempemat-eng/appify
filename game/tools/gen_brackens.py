#!/usr/bin/env python3
"""The Brackens moor's scene from its plan (docs/vision/regions/brackens.md).

    python3 game/tools/gen_brackens.py           # writes game/zones/brackens/brackens.tscn
    python3 game/tools/gen_brackens.py --check   # exit 1 when the scene is not what the plan writes

Reads game/data/plans/brackens.json (world px) and writes the zone in texels (3 to the px) with the blockout
generator's pieces (tools/gen_blockout.py: its Scene, polygons, solids and Conditionals) and the ice caves'
wall merger (tools/gen_ice_caves.py wall_rects): stand-in polygons for the heather bank, the moor, the road and
the two bluffs; solids for every cell that is no ground, for the gorse (tall gorse: it stops arrows), the
standing stones, the hut, the well and the barrow's mound; low solids for the fold's walls; the hurdle over
the barrow's mouth in Conditionals; the drover, the shepherd and the hermit as stand-in figures and Iona from
the cast (world/villager.gd); the things to look at; the shepherd's hearth (world/rest_spot.gd); the three
camps of Codex's creatures in the woodland looks (enemies/creature_dresser.gd), the dog's (a road runner,
enemies/road_runner.gd) and the ram's in Conditionals; a CampNews (world/camp_news.gd); spawns and the doors
to Crossroads and the barrow. No art: the test build tags the zone
"unfinished art" (core/test_build.gd).
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_blockout as B  # noqa: E402
from gen_ice_caves import block_points, wall_rects  # noqa: E402

GAME = B.GAME
PLAN = os.path.join(GAME, 'data', 'plans', 'brackens.json')
OUT = os.path.join(GAME, 'zones', 'brackens', 'brackens.tscn')

EXT = B.EXT + [
    ('rest', 'Script', 'res://world/rest_spot.gd'),
    ('villager', 'Script', 'res://world/villager.gd'),
    ('slice', 'Script', 'res://enemies/slice_enemy.gd'),
    ('dresser', 'Script', 'res://enemies/creature_dresser.gd'),
    ('runner', 'Script', 'res://enemies/road_runner.gd'),
    ('news', 'Script', 'res://world/camp_news.gd'),
]


def blob(cx, cy, rx, ry):
    """An eight-sided blob (world px): a sheep's back, a flame, a gorse flower."""
    k = 0.7
    return [[cx - rx, cy], [cx - rx * k, cy - ry * k], [cx, cy - ry], [cx + rx * k, cy - ry * k],
            [cx + rx, cy], [cx + rx * k, cy + ry * k], [cx, cy + ry], [cx - rx * k, cy + ry * k]]


def picture(s, parent, pic, col):
    """One stand-in drawing of the plan's `pictures` (world px)."""
    name = B.pascal(pic['id'])
    kind = pic['kind']
    if kind == 'fire':
        x, y = pic['at']
        s.polygon(name + 'Ring', parent, blob(x, y, 7, 3.5), B.colour(col['stone_shade']))
        s.polygon(name + 'Flame', parent, [[x - 3, y], [x, y - 9], [x + 3, y]], B.colour('#f09a3c'))
        s.polygon(name + 'Heart', parent, [[x - 1.5, y], [x, y - 5], [x + 1.5, y]], B.colour('#f8dc8c'))
    elif kind == 'mouth':
        s.polygon(name, parent, B.rect_points(pic['rect']), B.colour(col['void']))
    elif kind == 'dots':
        z = pic.get('size', 2)
        for i, (x, y) in enumerate(pic['points']):
            s.polygon('%s%d' % (name, i), parent, B.rect_points([x - z / 2, y - z / 2, z, z]), B.colour(col[pic['colour']]))
    elif kind == 'sheep':
        r = 7 if pic.get('big') else 5
        for i, (x, y) in enumerate(pic['points']):
            s.polygon('%s%dWool' % (name, i), parent, blob(x, y - r * 0.6, r, r * 0.6), B.colour('#e6e1d8'))
            s.polygon('%s%dHead' % (name, i), parent, B.rect_points([x + r - 1, y - r * 0.9, 3, 3]), B.colour('#3a3338'))
    elif kind == 'dog':
        x, y = pic['at']
        s.polygon(name + 'Body', parent, blob(x, y - 2, 6, 2.5), B.colour('#3a3338'))
        s.polygon(name + 'Chest', parent, blob(x - 2, y - 2, 2, 1.5), B.colour('#e6e1d8'))
        for i, dx in enumerate((-4, -1, 2, 5)):
            s.polygon('%sPaw%d' % (name, i), parent, B.rect_points([x + dx, y - 7, 1, 4]), B.colour('#3a3338'))


def build(plan):
    s = B.Scene()
    col = plan['colours']
    bx, by, bw, bh = plan['box']
    s.node('Brackens', 'Node2D', None, {
        'y_sort_enabled': 'true', 'script': 'ExtResource("zone")', 'zone_id': '"%s"' % plan['id'],
        'bounds': 'Rect2(0, 0, %g, %g)' % (B.t(bw), B.t(bh))})

    # the ground: heather bank everywhere, the walkable moor over it, the road, then the bluffs on the bank
    s.node('Ground', 'Node2D', '.', {'z_index': -10})
    s.polygon('Void', 'Ground', B.rect_points([bx - 16, by - 16, bw + 32, bh + 32]), B.colour(col['void']))
    s.polygon('Bank', 'Ground', B.rect_points(plan['box']), B.colour(col['bank']))
    for g in plan['ground']:
        s.polygon('Moor_' + g['id'], 'Ground', B.rect_points(g['rect']), B.colour(col['moor']))
    for g in plan['ground']:
        # a lighter lip along each piece's north edge where it meets the bank: the ground reads as lying below it
        x, y, w, h = g['rect']
        if not any(o is not g and o['rect'][0] <= x and x + w <= o['rect'][0] + o['rect'][2]
                   and o['rect'][1] + o['rect'][3] == y for o in plan['ground']):
            s.polygon('Lip_' + g['id'], 'Ground', B.rect_points([x, y, w, 4]), B.colour(col['bank_lip']))
    # tufts: a fixed scatter over the ground (no random source: the same picture from the same plan)
    n = 0
    for g in plan['ground']:
        x, y, w, h = g['rect']
        for j in range(y + 20, y + h - 8, 36):
            for i in range(x + 12 + (j // 36 % 2) * 22, x + w - 8, 44):
                s.polygon('Tuft%d' % n, 'Ground', B.rect_points([i, j, 6, 2]), B.colour(col['moor_tuft']))
                n += 1
                # a clump of heather in bloom by about one tuft in three
                if (i // 44 + j // 36) % 3 == 0 and i + 30 < x + w and j + 16 < y + h:
                    s.polygon('Heather%d' % n, 'Ground', blob(i + 22, j + 12, 7, 3), B.colour(col['heather']))
    road = plan['road']
    for i, q in enumerate(B.segment_quads(road['points'], road['width'])):
        s.polygon('Road_%d' % i, 'Ground', q, B.colour(col['road']))
    for i, (x, y) in enumerate(road['points'][1:-1]):
        # a round patch at each bend, so the road's lengths meet without a notch
        s.polygon('RoadBend_%d' % i, 'Ground', blob(x, y, road['width'] / 2, road['width'] / 2), B.colour(col['road']))
    for b in plan.get('bluffs', []):
        x, y, w, h = b['rect']
        s.polygon('Bluff_' + b['id'], 'Ground', B.rect_points(b['rect']), B.colour(col['bluff_top']))
        if b.get('face'):
            s.polygon('BluffFace_' + b['id'], 'Ground', B.rect_points([x, y + h - b['face'], w, b['face']]), B.colour(col['bluff']))

    s.node('Walls', 'Node2D', '.')
    edge = 8
    for name, r in (('EdgeN', [bx, by - edge, bw, edge]), ('EdgeS', [bx, by + bh, bw, edge]),
                    ('EdgeW', [bx - edge, by, edge, bh]), ('EdgeE', [bx + bw, by, edge, bh])):
        s.solid(name, 'Walls', r)
    for i, r in enumerate(wall_rects({'box': plan['box'], 'rooms': plan['ground']})):
        s.solid('Bank%d' % i, 'Walls', r)
    for b in plan.get('bluffs', []):
        if b.get('solid'):
            s.solid('Bluff_' + b['id'], 'Walls', b['rect'], face=(B.t(b.get('face', 0)), 'stone'))

    # props: pictures above the ground, solids that switch with their condition
    s.node('Props', 'Node2D', '.', {'z_index': -5})
    for g in plan.get('gorse', []):
        name = B.pascal(g['id'])
        x, y, w, h = g['rect']
        tall = plan['gorse_height']      # texels: tall gorse, over LOW_RISE, so its solid is full and stops arrows
        s.polygon(name, 'Props', block_points(g['rect'], tall), B.colour(col['gorse']))
        for k in range(max(1, w // 8)):
            for row in range(3):
                s.polygon('%sFlower%d_%d' % (name, k, row), 'Props',
                          blob(x + 4 + k * 8, y - tall / B.DENSITY + 4 + row * 9 + (k % 2) * 3, 1.5, 1.5), B.colour(col['gorse_flower']))
        s.solid(name + 'Body', 'Props', g['rect'], face=(tall, 'earth'))
    for st in plan.get('stones', []):
        name = B.pascal(st['id'])
        if st.get('building'):
            x, y, w, h = st['rect']
            s.polygon(name, 'Props', block_points(st['rect'], 42), B.colour(col['timber']))
            s.polygon(name + 'Roof', 'Props', B.rect_points([x - 2, y - 14, w + 4, 22]), B.colour('#5c5046'))
            dw, dh = st.get('door', [16, 26])
            s.polygon(name + 'Door', 'Props', B.rect_points([x + w / 2 - dw / 2, y + h - dh, dw, dh]), B.colour(col['void']))
            s.solid(name + 'Body', 'Props', st['rect'], face=(42, 'timber'))
        elif st.get('mound'):
            s.polygon(name, 'Props', B.rect_points(st['rect']), B.colour('#5e6a4a'))
            s.solid(name + 'Body', 'Props', st['rect'], face=(0, 'earth'))
        else:
            s.polygon(name, 'Props', block_points(st['rect'], 42), B.colour(col['stone']))
            s.polygon(name + 'Shade', 'Props', B.rect_points(st['rect']), B.colour(col['stone_shade']))
            if st.get('shaft'):
                x, y, w, h = st['rect']
                s.polygon(name + 'Shaft', 'Props', blob(x + w / 2, y - 14 + h / 2, w / 2 - 3, h / 2 - 2), B.colour(col['void']))
            s.solid(name + 'Body', 'Props', st['rect'], face=(42, 'stone'))
    for lw in plan.get('low', []):
        name = B.pascal(lw['id'])
        s.polygon(name, 'Props', block_points(lw['rect'], 15), B.colour(col['stone']))
        s.polygon(name + 'Shade', 'Props', B.rect_points(lw['rect']), B.colour(col['stone_shade']))
        s.solid(name + 'Body', 'Props', lw['rect'], low=True)
    for pic in plan.get('pictures', []):
        picture(s, s.wrap('Props', pic, 'If_' + pic['id']), pic, col)
    for seal in plan.get('seals', []):
        parent = s.wrap('Props', seal, 'If_' + seal['id'])
        name = B.pascal(seal['id'])
        s.polygon(name, parent, block_points(seal['rect'], seal.get('height', 30)), B.colour(col['timber']))
        s.solid(name + 'Body', parent, seal['rect'], face=(seal.get('height', 30), 'timber'))

    # actors: y-sorted with the player
    s.node('Actors', 'Node2D', '.', {'y_sort_enabled': 'true'})
    for p in plan.get('things', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        x, y = p['at']
        name = B.pascal(p['id'])
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("talk")',
                                         'speaker_id': '"%s"' % p['speaker'], 'verb': '"%s"' % p.get('verb', 'Look')})
        s.node('Shape', 'CollisionShape2D', parent + '/' + name, {'shape': 'SubResource("%s")' % s.circle_shape(30)})
    for p in plan.get('rests', []):
        x, y = p['at']
        path = 'Actors/' + p['id']
        s.node(p['id'], 'Area2D', 'Actors', {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("rest")',
                                              'speaker_id': '"%s"' % p['speaker'], 'verb': '"Rest"', 'marker_height': 48.0})
        s.node('Shape', 'CollisionShape2D', path, {'shape': 'SubResource("%s")' % s.circle_shape(30)})
        s.polygon('Stones', path, blob(0, 0, 7, 3.5), B.colour(col['stone_shade']))
        s.polygon('Flame', path, [[-3, 0], [0, -10], [3, 0]], B.colour('#f09a3c'))
        s.polygon('Heart', path, [[-1.5, 0], [0, -6], [1.5, 0]], B.colour('#f8dc8c'))
    for p in plan.get('people', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        x, y = p['at']
        path = parent + '/' + p['id']
        s.node(p['id'], 'Area2D', parent, {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("talk")',
                                            'speaker_id': '"%s"' % p['speaker'], 'marker_height': 82.0})
        s.node('Shape', 'CollisionShape2D', path, {'shape': 'SubResource("%s")' % s.circle_shape(40)})
        if 'character' in p:
            s.node('Body', 'AnimatedSprite2D', path, {'script': 'ExtResource("villager")', 'character': '"%s"' % p['character'],
                                                       'facing_at_rest': '"%s"' % p.get('facing', 'S'), 'work': 'false',
                                                       'centered': 'false', 'offset': 'Vector2(-80, -136)'})
        else:
            # a stand-in figure with its name over it, until the cast is drawn
            s.polygon('Body', path, [[-4, -20], [4, -20], [4, 0], [-4, 0]], B.colour(p.get('colour', '#a0a0a0')))
            s.polygon('Head', path, blob(0, -23, 3.5, 3.5), B.colour('#d9b99a'))
            s.node('Name', 'Label', path, {'offset_left': -60, 'offset_top': -104, 'offset_right': 60, 'offset_bottom': -82,
                                            'text': '"%s"' % p.get('name', p['id']), 'horizontal_alignment': 1})
        s.node('Post', 'StaticBody2D', path, {'collision_mask': 0})
        s.node('Shape', 'CollisionShape2D', path + '/Post', {'shape': 'SubResource("%s")' % s.circle_shape(5)})
    for camp in plan.get('camps', []):
        parent = s.wrap('Actors', camp, 'If_' + camp['id'])
        name = B.pascal(camp['id']) + 'Camp'
        path = parent + '/' + name
        s.node(name, 'Node2D', parent, {'y_sort_enabled': 'true', 'script': 'ExtResource("camp")', 'camp_id': '"%s"' % camp['id']})
        s.node('Dresser', 'Node', path, {'script': 'ExtResource("dresser")', 'with_den': 'false'})
        for i, (x, y, role) in enumerate(camp['enemies']):
            props = {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("slice")', 'role': '"%s"' % role}
            if 'run' in camp:
                # it runs a road to and fro (enemies/road_runner.gd): the road's points, in texels
                props['script'] = 'ExtResource("runner")'
                props['road'] = 'PackedVector2Array(%s)' % ', '.join('%g, %g' % (B.t(px), B.t(py)) for px, py in camp['run'])
            s.node('%s%d' % (role.capitalize(), i + 1), 'CharacterBody2D', path, props)

    # a camp cleared is told to the zone, so the pictures that wait on it show at once (world/camp_news.gd)
    s.node('CampNews', 'Node', '.', {'script': 'ExtResource("news")'})
    s.node('Spawns', 'Node2D', '.')
    for sp in plan.get('spawns', []):
        s.node(sp['id'], 'Marker2D', 'Spawns', {'position': B.vec(B.t(sp['at'][0]), B.t(sp['at'][1]))})
    s.node('Doors', 'Node2D', '.')
    for d in plan.get('doors', []):
        x, y, w, h = d['rect']
        props = {'position': B.vec(B.t(x + w / 2), B.t(y + h / 2)), 'script': 'ExtResource("door")',
                 'target_zone': '"%s"' % d['to'], 'target_spawn': '"%s"' % d.get('spawn', 'start')}
        if 'if' in d:
            props['only_if'] = json.dumps(json.dumps(d['if'], separators=(',', ':')))
        s.node(d['id'], 'Area2D', 'Doors', props)
        s.node('Shape', 'CollisionShape2D', 'Doors/' + d['id'], {'shape': 'SubResource("%s")' % s.rect_shape(B.t(w), B.t(h))})
    ext = ''.join('[ext_resource type="%s" path="%s" id="%s"]\n' % (typ, path, i) for i, typ, path in EXT)
    return '[gd_scene format=3]\n\n' + ext + '\n' + '\n'.join(s.subs) + '\n' + '\n'.join(s.nodes)


def main(argv):
    plan = json.load(open(PLAN))
    text = build(plan)
    if '--check' in argv:
        same = os.path.exists(OUT) and open(OUT).read() == text
        print('brackens: up to date' if same else 'brackens: stale (python3 game/tools/gen_brackens.py)')
        return 0 if same else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w') as f:
        f.write(text)
    print('wrote', os.path.relpath(OUT, GAME))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
