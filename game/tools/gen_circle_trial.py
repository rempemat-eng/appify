#!/usr/bin/env python3
"""The circle's trial from its plan (docs/vision/regions/circle-trial.md).

    python3 game/tools/gen_circle_trial.py           # writes game/zones/circle_trial/circle_trial.tscn
    python3 game/tools/gen_circle_trial.py --check   # exit 1 when the scene is not what the plan writes

Reads game/data/plans/circle_trial.json (world px) and writes the zone in texels (3 to the px) with the
blockout generator's pieces (tools/gen_blockout.py: its Scene, polygons, solids and Conditionals) and the ice
caves' wall merge and blocks (tools/gen_ice_caves.py), as the barrow's generator does: stand-in polygons for the
glade and the thicket round it, solids for every wall cell, the great stones with their marks in Conditionals,
the stone in the middle, the stone at the edge and its talk, the cup stones (world/circle_stone.gd), the
draught (world/draught.gd), the dark (world/dark.gd, off until the dark round), the trial's one camp with a
round's creatures after another (Codex's SliceEnemy, and world/dark_creature.gd for a dark round) in the
woodland looks (enemies/creature_dresser.gd), Cairn (world/villager.gd), the trial itself
(world/circle_trial.gd), spawns and the door to the woodland. No art: the test build tags the zone
"unfinished art" (core/test_build.gd).
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_blockout as B  # noqa: E402
import gen_ice_caves as I  # noqa: E402

GAME = B.GAME
PLAN = os.path.join(GAME, 'data', 'plans', 'circle_trial.json')
OUT = os.path.join(GAME, 'zones', 'circle_trial', 'circle_trial.tscn')

EXT = B.EXT + [
    ('dark', 'Script', 'res://world/dark.gd'),
    ('stone', 'Script', 'res://world/circle_stone.gd'),
    ('draught', 'Script', 'res://world/draught.gd'),
    ('slice', 'Script', 'res://enemies/slice_enemy.gd'),
    ('creature', 'Script', 'res://world/dark_creature.gd'),
    ('dresser', 'Script', 'res://enemies/creature_dresser.gd'),
    ('villager', 'Script', 'res://world/villager.gd'),
    ('trial', 'Script', 'res://world/circle_trial.gd'),
]


def standing_stone(s, name, parent, rect, height, col):
    """A standing stone as a block (its footprint and its south face) with a darker foot, and its solid."""
    s.polygon(name, parent, I.block_points(rect, height), B.colour(col['stone']))
    s.polygon(name + 'Foot', parent, B.rect_points(rect), B.colour(col['stone_dark']))
    s.solid(name + 'Body', parent, rect, face=(height, 'stone'))


def build(plan):
    s = B.Scene()
    col = plan['colours']
    bx, by, bw, bh = plan['box']
    ring = plan['ring']
    cx, cy = ring['at']
    s.node('CircleTrial', 'Node2D', None, {
        'y_sort_enabled': 'true', 'script': 'ExtResource("zone")', 'zone_id': '"%s"' % plan['id'],
        'bounds': 'Rect2(0, 0, %g, %g)' % (B.t(bw), B.t(bh))})

    # the ground: the thicket everywhere, the glade over it, the ring's worn ground, a bank along each north edge
    s.node('Ground', 'Node2D', '.', {'z_index': -10})
    s.polygon('Void', 'Ground', B.rect_points([bx - 16, by - 16, bw + 32, bh + 32]), B.colour(col['void']))
    s.polygon('Thicket', 'Ground', B.rect_points(plan['box']), B.colour(col['wall']))
    for item in plan['rooms']:
        s.polygon('Floor_' + item['id'], 'Ground', B.rect_points(item['rect']), B.colour(col['floor']))
    s.polygon('Ring', 'Ground', oval(cx, cy, ring['radius'], ring['radius']), B.colour(col['ring']))
    for room in plan['rooms']:
        x, y, w, h = room['rect']
        s.polygon('Face_' + room['id'], 'Ground', B.rect_points([x, y, w, 6]), B.colour(col['wall_top']))

    s.node('Walls', 'Node2D', '.')
    edge = 8
    for name, r in (('EdgeN', [bx, by - edge, bw, edge]), ('EdgeS', [bx, by + bh, bw, edge]),
                    ('EdgeW', [bx - edge, by, edge, bh]), ('EdgeE', [bx + bw, by, edge, bh])):
        s.solid(name, 'Walls', r)
    for i, r in enumerate(I.wall_rects(plan)):
        s.solid('Thicket%d' % i, 'Walls', r)

    # the standing stones: pictures above the ground and their solids; a great stone's mark in a Conditional
    s.subs.append('[sub_resource type="CanvasItemMaterial" id="unshaded"]\nlight_mode = 1\n')
    s.node('Props', 'Node2D', '.', {'z_index': -5})
    for g in plan.get('great_stones', []):
        name = B.pascal(g['id'])
        standing_stone(s, name, 'Props', g['rect'], g['height'], col)
        x, y, w, h = g['rect']
        top = y - g['height'] / B.DENSITY
        lit = {'if': {'flags': ['camp_cleared:' + g['round']]}}
        parent = s.wrap('Props', lit, 'If_' + g['id'] + '_lit')
        # like the barrow's shard: it shows in the dark (an unshaded picture, world/dark.gd) and lights nothing
        s.node(name + 'Mark', 'Polygon2D', parent, {
            'material': 'SubResource("unshaded")', 'color': B.colour(g['mark']),
            'polygon': B.poly([[x + 3, top + 4], [x + w - 3, top + 4], [x + w - 3, y + h - 6], [x + 3, y + h - 6]])})
        s.node(name + 'MarkCore', 'Polygon2D', parent, {
            'material': 'SubResource("unshaded")', 'color': B.colour('#fffbe8'),
            'polygon': B.poly([[x + 5, top + 7], [x + w - 5, top + 7], [x + w - 5, y + h - 9], [x + 5, y + h - 9]])})
    centre = plan.get('centre_stone')
    if centre:
        parent = s.wrap('Props', centre, 'If_centre_stone')
        standing_stone(s, 'CentreStone', parent, centre['rect'], centre['height'], col)
        # moss on its shoulder (docs/vision/cast.md: Cairn, "moss and a fern behind one ear")
        x, y, w, h = centre['rect']
        top = y - centre['height'] / B.DENSITY
        s.polygon('CentreStoneMoss', parent, B.rect_points([x, top, w, 3]), B.colour('#5f8a4a'))
    edge_stone = plan.get('edge_stone')
    if edge_stone:
        standing_stone(s, 'EdgeStone', 'Props', edge_stone['rect'], edge_stone['height'], col)

    # the draughts, over the ground and under everyone; off until their round (world/circle_trial.gd)
    s.node('Draughts', 'Node2D', '.')
    for d in plan.get('draughts', []):
        x, y, w, h = d['rect']
        s.node(B.pascal(d['id']), 'Node2D', 'Draughts', {
            'visible': 'false', 'process_mode': 4,
            'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("draught")',
            'lane': B.vec(B.t(w), B.t(h)), 'wind': B.vec(*d['wind']), 'calm': d['calm'], 'tell': d['tell'],
            'gust': d['gust'], 'phase': d.get('phase', 0.0), 'push': d.get('push', 450), 'lee': d.get('lee', 96)})

    # actors: y-sorted with the player
    s.node('Actors', 'Node2D', '.', {'y_sort_enabled': 'true'})
    for b in plan.get('stones', []):
        x, y = b['at']
        props = {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("stone")',
                 'radius': float(B.t(b['radius'])), 'burn': float(b['burn'])}
        if b.get('steady_if'):
            props['steady_flag'] = '"%s"' % b['steady_if']
        s.node(B.pascal(b['id']), 'Area2D', 'Actors', props)
    for p in plan.get('things', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        x, y = p['at']
        name = B.pascal(p['id'])
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("talk")',
                                         'speaker_id': '"%s"' % p['speaker'], 'verb': '"%s"' % p.get('verb', 'Look'),
                                         'marker_height': 60.0})
        s.node('Shape', 'CollisionShape2D', parent + '/' + name, {'shape': 'SubResource("%s")' % s.circle_shape(30)})
    for p in plan.get('people', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        x, y = p['at']
        path = parent + '/' + p['id']
        s.node(p['id'], 'Area2D', parent, {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("talk")',
                                            'speaker_id': '"%s"' % p['speaker'], 'marker_height': 96.0})
        s.node('Shape', 'CollisionShape2D', path, {'shape': 'SubResource("%s")' % s.circle_shape(40)})
        s.node('Body', 'AnimatedSprite2D', path, {'script': 'ExtResource("villager")', 'character': '"%s"' % p['character'],
                                                   'facing_at_rest': '"%s"' % p.get('facing', 'S'), 'work': 'false',
                                                   'centered': 'false', 'offset': 'Vector2(-80, -136)'})
        s.node('Post', 'StaticBody2D', path, {'collision_mask': 0})
        s.node('Shape', 'CollisionShape2D', path + '/Post', {'shape': 'SubResource("%s")' % s.circle_shape(5)})
    camp = plan['camp']
    camp_name = B.pascal(camp['id']) + 'Camp'
    s.node(camp_name, 'Node2D', 'Actors', {'y_sort_enabled': 'true', 'script': 'ExtResource("camp")', 'camp_id': '"%s"' % camp['id']})
    s.node('Dresser', 'Node', 'Actors/' + camp_name, {'script': 'ExtResource("dresser")', 'with_den': 'false'})
    for name, x, y, role, dark in creatures(plan):
        s.node(name, 'CharacterBody2D', 'Actors/' + camp_name, {
            'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("%s")' % ('creature' if dark else 'slice'),
            'role': '"%s"' % role})

    # the dark: the barrow's, off until the dark round
    glow = plan.get('glow', {})
    s.node('Dark', 'CanvasModulate', '.', {'visible': 'false', 'color': B.colour(plan['dark']), 'script': 'ExtResource("dark")',
                                             'glow_radius': float(B.t(glow.get('radius', 22))),
                                             'glow_energy': glow.get('energy', 0.42), 'on': 'false'})

    # the trial: it stands at the ring's middle and runs the rounds
    s.node('Trial', 'Node2D', '.', {'position': B.vec(B.t(cx), B.t(cy)), 'script': 'ExtResource("trial")',
                                     'camp_path': 'NodePath("../Actors/%s")' % camp_name, 'dark_path': 'NodePath("../Dark")',
                                     'ring': float(B.t(ring['radius']))})

    s.node('Spawns', 'Node2D', '.')
    for sp in plan.get('spawns', []):
        s.node(sp['id'], 'Marker2D', 'Spawns', {'position': B.vec(B.t(sp['at'][0]), B.t(sp['at'][1]))})
    s.node('Doors', 'Node2D', '.')
    for d in plan.get('doors', []):
        x, y, w, h = d['rect']
        name = d['id']
        props = {'position': B.vec(B.t(x + w / 2), B.t(y + h / 2)), 'script': 'ExtResource("door")',
                 'target_zone': '"%s"' % d['to'], 'target_spawn': '"%s"' % d.get('spawn', 'start')}
        if 'if' in d:
            props['only_if'] = json.dumps(json.dumps(d['if'], separators=(',', ':')))
        s.node(name, 'Area2D', 'Doors', props)
        s.node('Shape', 'CollisionShape2D', 'Doors/' + name, {'shape': 'SubResource("%s")' % s.rect_shape(B.t(w), B.t(h))})
    ext = ''.join('[ext_resource type="%s" path="%s" id="%s"]\n' % (typ, path, i) for i, typ, path in EXT)
    return '[gd_scene format=3]\n\n' + ext + '\n' + '\n'.join(s.subs) + '\n' + '\n'.join(s.nodes)


def oval(cx, cy, rx, ry, n=24):
    return [[round(cx + rx * math.cos(2 * math.pi * k / n), 2), round(cy + ry * math.sin(2 * math.pi * k / n), 2)] for k in range(n)]


def creatures(plan):
    """The camp's creatures in order, a round after another: (node name, x, y, role, dark). The node names are the
    ones data/camps.json lists for each round (game/test/test_circle_trial.gd holds the two together)."""
    out = []
    for rnd in plan['camp']['rounds']:
        for x, y, role in rnd['enemies']:
            out.append(('%s%d' % (role.capitalize(), len(out) + 1), x, y, role, bool(rnd.get('dark'))))
    return out


def main(argv):
    plan = json.load(open(PLAN))
    text = build(plan)
    if '--check' in argv:
        same = os.path.exists(OUT) and open(OUT).read() == text
        print('circle_trial: up to date' if same else 'circle_trial: stale (python3 game/tools/gen_circle_trial.py)')
        return 0 if same else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w') as f:
        f.write(text)
    print('wrote', os.path.relpath(OUT, GAME))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
