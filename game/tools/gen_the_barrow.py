#!/usr/bin/env python3
"""The barrow's scene from its plan (docs/vision/regions/the-barrow.md).

    python3 game/tools/gen_the_barrow.py           # writes game/zones/the_barrow/the_barrow.tscn
    python3 game/tools/gen_the_barrow.py --check   # exit 1 when the scene is not what the plan writes

Reads game/data/plans/the_barrow.json (world px) and writes the zone in texels (3 to the px) with the blockout
generator's pieces (tools/gen_blockout.py: its Scene, polygons, solids and Conditionals) and the ice caves'
wall merge (tools/gen_ice_caves.py): stand-in polygons for the floor and the mound's stone, solids for every
wall cell, the seals (the hall's gate, the dig's slab) in Conditionals, the dark (world/dark.gd), the daylight
at the mouth (world/light_pool.gd), the braziers (world/brazier.gd), the slab's bar (world/seal_lever.gd), the
things to look at and take, the camps of Codex's creatures as dark creatures (world/dark_creature.gd) in the
woodland looks (enemies/creature_dresser.gd), Old Fang's camp (bosses/old_fang.gd), spawns and the door to the
moor. No art: the test build tags the zone "unfinished art" (core/test_build.gd).
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_blockout as B  # noqa: E402
import gen_ice_caves as I  # noqa: E402

GAME = B.GAME
PLAN = os.path.join(GAME, 'data', 'plans', 'the_barrow.json')
OUT = os.path.join(GAME, 'zones', 'the_barrow', 'the_barrow.tscn')

EXT = B.EXT + [
    ('dark', 'Script', 'res://world/dark.gd'),
    ('pool', 'Script', 'res://world/light_pool.gd'),
    ('brazier', 'Script', 'res://world/brazier.gd'),
    ('lever', 'Script', 'res://world/seal_lever.gd'),
    ('creature', 'Script', 'res://world/dark_creature.gd'),
    ('dresser', 'Script', 'res://enemies/creature_dresser.gd'),
    ('fang', 'Script', 'res://bosses/old_fang.gd'),
]


def oval(cx, cy, rx, ry, n=12):
    return [[cx + rx * math.cos(2 * math.pi * k / n), cy + ry * math.sin(2 * math.pi * k / n)] for k in range(n)]


def build(plan):
    s = B.Scene()
    col = plan['colours']
    bx, by, bw, bh = plan['box']
    s.node('TheBarrow', 'Node2D', None, {
        'y_sort_enabled': 'true', 'script': 'ExtResource("zone")', 'zone_id': '"%s"' % plan['id'],
        'bounds': 'Rect2(0, 0, %g, %g)' % (B.t(bw), B.t(bh))})

    # the ground: the mound's stone everywhere, the floor over it, a paler face along each room's north wall
    s.node('Ground', 'Node2D', '.', {'z_index': -10})
    s.polygon('Void', 'Ground', B.rect_points([bx - 16, by - 16, bw + 32, bh + 32]), B.colour(col['void']))
    s.polygon('Stone', 'Ground', B.rect_points(plan['box']), B.colour(col['wall']))
    for item in plan['rooms'] + plan.get('floor_extra', []):
        tone = col['hall'] if item.get('hall') else col['floor']
        s.polygon('Floor_' + item['id'], 'Ground', B.rect_points(item['rect']), B.colour(tone))
    for room in plan['rooms']:
        x, y, w, h = room['rect']
        s.polygon('Face_' + room['id'], 'Ground', B.rect_points([x, y, w, 6]), B.colour(col['wall_top']))
    hearth = plan.get('hearth')
    if hearth:
        s.polygon('Hearth', 'Ground', B.rect_points(hearth['rect']), B.colour('#2a2420'))
        x, y, w, h = hearth['rect']
        s.polygon('HearthStones', 'Ground', [[x - 3, y + h], [x - 3, y - 2], [x + w + 3, y - 2], [x + w + 3, y + h],
                                             [x + w, y + h], [x + w, y + 1], [x, y + 1], [x, y + h]], B.colour('#6b6252'))

    s.node('Walls', 'Node2D', '.')
    edge = 8
    for name, r in (('EdgeN', [bx, by - edge, bw, edge]), ('EdgeS', [bx, by + bh, bw, edge]),
                    ('EdgeW', [bx - edge, by, edge, bh]), ('EdgeE', [bx + bw, by, edge, bh])):
        s.solid(name, 'Walls', r)
    for i, r in enumerate(I.wall_rects(plan)):
        s.solid('Stone%d' % i, 'Walls', r)

    # the seals, the shard and the freed wolf: pictures above the ground, solids that switch with their condition
    s.node('Props', 'Node2D', '.', {'z_index': -5})
    for seal in plan.get('seals', []):
        parent = s.wrap('Props', seal, 'If_' + seal['id'])
        name = B.pascal(seal['id'])
        s.polygon(name, parent, I.block_points(seal['rect'], seal.get('height', 40)), B.colour('#5c5243'))
        s.solid(name + 'Body', parent, seal['rect'], face=(seal.get('height', 40), 'stone'))
    shard = plan.get('shard')
    if shard:
        parent = s.wrap('Props', shard, 'If_shard')
        x, y = shard['at']
        # like a coal: it shows in the dark (an unshaded picture, world/dark.gd), and lights nothing
        s.subs.append('[sub_resource type="CanvasItemMaterial" id="unshaded"]\nlight_mode = 1\n')
        s.node('Shard', 'Polygon2D', parent, {'material': 'SubResource("unshaded")', 'color': B.colour('#b49cdc'),
                                               'polygon': B.poly([[x - 4, y], [x, y - 9], [x + 4, y], [x, y + 3]])})
        s.node('ShardCore', 'Polygon2D', parent, {'material': 'SubResource("unshaded")', 'color': B.colour('#f2e9ff'),
                                                   'polygon': B.poly([[x - 1, y - 1], [x, y - 5], [x + 1, y - 1], [x, y + 1]])})
    freed = plan.get('freed_fang')
    if freed:
        # bosses/old_fang.gd's lying drawing (texels from his feet), as polygons in world px
        parent = s.wrap('Props', freed, 'If_freed_fang')
        fx, fy = freed['at']
        for name, pts, tone in (
                ('Body', [(-39, 0), (-33, -21), (15, -24), (27, 0)], '#5b5766'),
                ('Head', [(18, 0), (21, -21), (36, -24), (48, -9), (48, 0)], '#8b8796'),
                ('Ear', [(21, -21), (24, -33), (30, -24)], '#3a3744'),
                ('Tail', [(-39, 0), (-51, -6), (-51, -3), (-39, 3)], '#3a3744'),
                ('Eye', [(33, -16), (42, -16), (42, -14), (33, -14)], '#17141c')):
            s.polygon('FreedFang' + name, parent, [[fx + px / B.DENSITY, fy + py / B.DENSITY] for px, py in pts], B.colour(tone))

    # the steady lights
    s.node('Lights', 'Node2D', '.')
    for light in plan.get('lights', []):
        x, y = light['at']
        s.node(B.pascal(light['id']), 'Node2D', 'Lights', {
            'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("pool")', 'radius': float(B.t(light['radius'])),
            'colour': B.colour(light.get('colour', '#fff4dc'))})

    # actors: y-sorted with the player
    s.node('Actors', 'Node2D', '.', {'y_sort_enabled': 'true'})
    for b in plan.get('braziers', []):
        x, y = b['at']
        props = {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("brazier")',
                 'radius': float(B.t(b['radius'])), 'burn': float(b['burn'])}
        if b.get('steady_if'):
            props['steady_flag'] = '"%s"' % b['steady_if']
        s.node(B.pascal(b['id']), 'Area2D', 'Actors', props)
    for p in plan.get('things', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        x, y = p['at']
        name = B.pascal(p['id'])
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("talk")',
                                         'speaker_id': '"%s"' % p['speaker'], 'verb': '"%s"' % p.get('verb', 'Look')})
        s.node('Shape', 'CollisionShape2D', parent + '/' + name, {'shape': 'SubResource("%s")' % s.circle_shape(30)})
    lever = plan.get('lever')
    if lever:
        x, y = lever['at']
        name = B.pascal(lever['id'])
        s.node(name, 'Area2D', 'Actors', {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("lever")',
                                           'speaker_id': '"%s"' % lever['speaker'], 'verb': '"%s"' % lever['verb'],
                                           'needs_flag': '"%s"' % lever['needs_flag'], 'flag': '"%s"' % lever['flag']})
        s.node('Shape', 'CollisionShape2D', 'Actors/' + name, {'shape': 'SubResource("%s")' % s.circle_shape(30)})
        s.polygon('Bar', 'Actors/' + name, [[-6, -5], [6, -9], [6, -7], [-6, -3]], B.colour('#7a5a3c'))
    for camp in plan.get('camps', []):
        name = B.pascal(camp['id']) + 'Camp'
        if camp.get('boss'):
            x, y = camp['at']
            s.node(name, 'Node2D', 'Actors', {'script': 'ExtResource("camp")', 'camp_id': '"%s"' % camp['id']})
            ax, ay, aw, ah = camp['arena']
            props = {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("fang")',
                     'arena': 'Rect2(%g, %g, %g, %g)' % (B.t(ax), B.t(ay), B.t(aw), B.t(ah))}
            if freed:
                props['rest_at'] = B.vec(B.t(freed['at'][0]), B.t(freed['at'][1]))
            s.node('OldFang', 'CharacterBody2D', 'Actors/' + name, props)
            continue
        s.node(name, 'Node2D', 'Actors', {'y_sort_enabled': 'true', 'script': 'ExtResource("camp")', 'camp_id': '"%s"' % camp['id']})
        s.node('Dresser', 'Node', 'Actors/' + name, {'script': 'ExtResource("dresser")', 'with_den': 'false'})
        for i, (x, y, role) in enumerate(camp['enemies']):
            s.node('%s%d' % (role.capitalize(), i + 1), 'CharacterBody2D', 'Actors/' + name, {
                'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("creature")', 'role': '"%s"' % role})

    # the dark: one canvas colour for the whole barrow, and the little light Bramble carries
    glow = plan.get('glow', {})
    s.node('Dark', 'CanvasModulate', '.', {'color': B.colour(plan['dark']), 'script': 'ExtResource("dark")',
                                             'glow_radius': float(B.t(glow.get('radius', 22))),
                                             'glow_energy': glow.get('energy', 0.42)})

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


def main(argv):
    plan = json.load(open(PLAN))
    text = build(plan)
    if '--check' in argv:
        same = os.path.exists(OUT) and open(OUT).read() == text
        print('the_barrow: up to date' if same else 'the_barrow: stale (python3 game/tools/gen_the_barrow.py)')
        return 0 if same else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w') as f:
        f.write(text)
    print('wrote', os.path.relpath(OUT, GAME))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
