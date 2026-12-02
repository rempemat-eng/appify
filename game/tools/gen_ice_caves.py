#!/usr/bin/env python3
"""The ice caves' scene from its plan (docs/vision/regions/ice-caves.md).

    python3 game/tools/gen_ice_caves.py           # writes game/zones/ice_caves/ice_caves.tscn
    python3 game/tools/gen_ice_caves.py --check   # exit 1 when the scene is not what the plan writes

Reads game/data/plans/ice_caves.json (world px) and writes the zone in texels (3 to the px) with the blockout
generator's pieces (tools/gen_blockout.py: its Scene, polygons, solids and Conditionals): stand-in polygons for
the floor and the cave walls, solids for every wall cell, low solids for the rocks, the seals (the chamber's
ice wall, the mouth's shutter) in Conditionals, the draughts (world/draught.gd), the icicles
(world/icicle.gd), the shutter's lever (world/seal_lever.gd), Tam (world/villager.gd), the things to look
at and take, the hall's camp of Codex's creatures in the woodland looks (enemies/creature_dresser.gd), the
Rime Wyrm's camp (bosses/rime_wyrm.gd), spawns and the door to the Frostline. No art: the test build tags
the zone "unfinished art" (core/test_build.gd).
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_blockout as B  # noqa: E402

GAME = B.GAME
PLAN = os.path.join(GAME, 'data', 'plans', 'ice_caves.json')
OUT = os.path.join(GAME, 'zones', 'ice_caves', 'ice_caves.tscn')
CELL = 8

EXT = B.EXT + [
    ('draught', 'Script', 'res://world/draught.gd'),
    ('icicle', 'Script', 'res://world/icicle.gd'),
    ('lever', 'Script', 'res://world/seal_lever.gd'),
    ('villager', 'Script', 'res://world/villager.gd'),
    ('slice', 'Script', 'res://enemies/slice_enemy.gd'),
    ('dresser', 'Script', 'res://enemies/creature_dresser.gd'),
    ('wyrm', 'Script', 'res://bosses/rime_wyrm.gd'),
]


def wall_rects(plan):
    """Every box cell that is no floor, merged into rectangles (world px): runs along each row, then runs
    of equal spans down the rows."""
    bx, by, bw, bh = plan['box']
    cols, rows = bw // CELL, bh // CELL
    floor = [[False] * cols for _ in range(rows)]
    for item in plan['rooms'] + plan.get('floor_extra', []):
        x, y, w, h = item['rect']
        for r in range(y // CELL, (y + h) // CELL):
            for c in range(x // CELL, (x + w) // CELL):
                floor[r][c] = True
    open_spans = {}
    out = []
    for r in range(rows + 1):
        spans = set()
        if r < rows:
            c = 0
            while c < cols:
                if floor[r][c]:
                    c += 1
                    continue
                c0 = c
                while c < cols and not floor[r][c]:
                    c += 1
                spans.add((c0, c))
        for span, r0 in list(open_spans.items()):
            if span not in spans:
                out.append([span[0] * CELL, r0 * CELL, (span[1] - span[0]) * CELL, (r - r0) * CELL])
                del open_spans[span]
        for span in sorted(spans):
            open_spans.setdefault(span, r)
    return sorted(out, key=lambda q: (q[1], q[0]))


def block_points(rect, height):
    """A solid drawn as a block: its footprint and its south face rising `height` texels (in world px here)."""
    x, y, w, h = rect
    return [[x, y - height / B.DENSITY], [x + w, y - height / B.DENSITY], [x + w, y + h], [x, y + h]]


def build(plan):
    s = B.Scene()
    col = plan['colours']
    bx, by, bw, bh = plan['box']
    s.node('IceCaves', 'Node2D', None, {
        'y_sort_enabled': 'true', 'script': 'ExtResource("zone")', 'zone_id': '"%s"' % plan['id'],
        'bounds': 'Rect2(0, 0, %g, %g)' % (B.t(bw), B.t(bh))})

    # the ground: the cave's rock everywhere, the floor over it, a darker face along each room's north wall
    s.node('Ground', 'Node2D', '.', {'z_index': -10})
    s.polygon('Void', 'Ground', B.rect_points([bx - 16, by - 16, bw + 32, bh + 32]), B.colour(col['void']))
    s.polygon('Rock', 'Ground', B.rect_points(plan['box']), B.colour(col['wall']))
    for item in plan['rooms'] + plan.get('floor_extra', []):
        tone = col['lake'] if item.get('lake') else col['floor']
        s.polygon('Floor_' + item['id'], 'Ground', B.rect_points(item['rect']), B.colour(tone))
    for room in plan['rooms']:
        x, y, w, h = room['rect']
        s.polygon('Face_' + room['id'], 'Ground', B.rect_points([x, y, w, 6]), B.colour(col['wall_top']))

    s.node('Walls', 'Node2D', '.')
    edge = 8
    for name, r in (('EdgeN', [bx, by - edge, bw, edge]), ('EdgeS', [bx, by + bh, bw, edge]),
                    ('EdgeW', [bx - edge, by, edge, bh]), ('EdgeE', [bx + bw, by, edge, bh])):
        s.solid(name, 'Walls', r)
    for i, r in enumerate(wall_rects(plan)):
        s.solid('Rock%d' % i, 'Walls', r)

    # rocks and seals: pictures above the ground, solids that switch with their condition
    s.node('Props', 'Node2D', '.', {'z_index': -5})
    for rock in plan.get('rocks', []):
        name = B.pascal(rock['id'])
        s.polygon(name, 'Props', block_points(rock['rect'], 18), B.colour('#dceaf6'))
        s.polygon(name + 'Shade', 'Props', B.rect_points(rock['rect']), B.colour('#8eaecb'))
        s.solid(name + 'Body', 'Props', rock['rect'], low=True)
    for seal in plan.get('seals', []):
        parent = s.wrap('Props', seal, 'If_' + seal['id'])
        name = B.pascal(seal['id'])
        tone = '#7a5a3c' if seal.get('timber') else '#e4f2fc'
        s.polygon(name, parent, block_points(seal['rect'], seal.get('height', 40)), B.colour(tone))
        s.solid(name + 'Body', parent, seal['rect'], face=(seal.get('height', 40), 'timber' if seal.get('timber') else 'stone'))
    shard = plan.get('shard')
    if shard:
        parent = s.wrap('Props', shard, 'If_shard')
        x, y = shard['at']
        s.polygon('Shard', parent, [[x - 4, y], [x, y - 10], [x + 4, y], [x, y + 3]], B.colour('#b49cdc'))

    freed = plan.get('freed_wyrm')
    if freed:
        # the bosses/rime_wyrm.gd calm drawing (texels from its feet), as polygons in world px
        parent = s.wrap('Props', freed, 'If_freed_wyrm')
        fx, fy = freed['at']
        coils = [(x, -12, 21, '#56789a') for x in (-60, -20, 20, 60)] + [(x, -15, 18, '#9fc4e0') for x in (-60, -20, 20, 60)]
        coils.append((84, -18, 24, '#9fc4e0'))
        for i, (cx, cy, r, tone) in enumerate(coils):
            pts = [[fx + (cx + r * math.cos(2 * math.pi * k / 12)) / B.DENSITY, fy + (cy + r * math.sin(2 * math.pi * k / 12)) / B.DENSITY]
                   for k in range(12)]
            s.polygon('FreedWyrm%d' % i, parent, pts, B.colour(tone))
        s.polygon('FreedWyrmEye', parent, B.rect_points([fx + 26, fy - 8.5, 4, 1]), B.colour('#1d2a3a'))

    # the draughts, over the floor and under everyone
    s.node('Draughts', 'Node2D', '.')
    for d in plan.get('draughts', []):
        x, y, w, h = d['rect']
        s.node(B.pascal(d['id']), 'Node2D', 'Draughts', {
            'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("draught")',
            'lane': B.vec(B.t(w), B.t(h)), 'wind': B.vec(*d['wind']), 'calm': d['calm'], 'tell': d['tell'],
            'gust': d['gust'], 'phase': d.get('phase', 0.0), 'push': d.get('push', 450), 'lee': d.get('lee', 96)})

    # actors: y-sorted with the player
    s.node('Actors', 'Node2D', '.', {'y_sort_enabled': 'true'})
    for p in plan.get('things', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        x, y = p['at']
        name = B.pascal(p['id'])
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("talk")',
                                         'speaker_id': '"%s"' % p['speaker'], 'verb': '"%s"' % p.get('verb', 'Look')})
        s.node('Shape', 'CollisionShape2D', parent + '/' + name, {'shape': 'SubResource("%s")' % s.circle_shape(30)})
    for p in plan.get('people', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        x, y = p['at']
        path = parent + '/' + p['id']
        s.node(p['id'], 'Area2D', parent, {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("talk")',
                                            'speaker_id': '"%s"' % p['speaker'], 'marker_height': 82.0})
        s.node('Shape', 'CollisionShape2D', path, {'shape': 'SubResource("%s")' % s.circle_shape(40)})
        s.node('Body', 'AnimatedSprite2D', path, {'script': 'ExtResource("villager")', 'character': '"%s"' % p['character'],
                                                   'facing_at_rest': '"%s"' % p.get('facing', 'S'), 'work': 'false',
                                                   'centered': 'false', 'offset': 'Vector2(-80, -136)'})
        s.node('Post', 'StaticBody2D', path, {'collision_mask': 0})
        s.node('Shape', 'CollisionShape2D', path + '/Post', {'shape': 'SubResource("%s")' % s.circle_shape(5)})
    for ic in plan.get('icicles', []):
        x, y = ic['at']
        bw_, bh_ = ic['block']
        s.node(B.pascal(ic['id']), 'Node2D', 'Actors', {
            'position': B.vec(B.t(x), B.t(y + bh_ / 2)), 'script': 'ExtResource("icicle")', 'flag': '"%s"' % ic['flag'],
            'block': B.vec(B.t(bw_), B.t(bh_))})
    lever = plan.get('lever')
    if lever:
        x, y = lever['at']
        name = B.pascal(lever['id'])
        s.node(name, 'Area2D', 'Actors', {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("lever")',
                                           'speaker_id': '"%s"' % lever['speaker'], 'verb': '"%s"' % lever['verb'],
                                           'needs_flag': '"%s"' % lever['needs_flag'], 'flag': '"%s"' % lever['flag']})
        s.node('Shape', 'CollisionShape2D', 'Actors/' + name, {'shape': 'SubResource("%s")' % s.circle_shape(30)})
        s.polygon('Post', 'Actors/' + name, [[-1, -12], [1, -12], [1, 0], [-1, 0]], B.colour('#6b4a2e'))
    for camp in plan.get('camps', []):
        name = B.pascal(camp['id']) + 'Camp'
        if camp.get('boss'):
            x, y = camp['at']
            s.node(name, 'Node2D', 'Actors', {'script': 'ExtResource("camp")', 'camp_id': '"%s"' % camp['id']})
            ax, ay, aw, ah = camp['arena']
            s.node('Wyrm', 'CharacterBody2D', 'Actors/' + name, {
                'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("wyrm")',
                'arena': 'Rect2(%g, %g, %g, %g)' % (B.t(ax), B.t(ay), B.t(aw), B.t(ah))})
            continue
        s.node(name, 'Node2D', 'Actors', {'y_sort_enabled': 'true', 'script': 'ExtResource("camp")', 'camp_id': '"%s"' % camp['id']})
        s.node('Dresser', 'Node', 'Actors/' + name, {'script': 'ExtResource("dresser")', 'with_den': 'false'})
        for i, (x, y, role) in enumerate(camp['enemies']):
            s.node('%s%d' % (role.capitalize(), i + 1), 'CharacterBody2D', 'Actors/' + name, {
                'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("slice")', 'role': '"%s"' % role})

    s.node('Spawns', 'Node2D', '.')
    for sp in plan.get('spawns', []):
        s.node(sp['id'], 'Marker2D', 'Spawns', {'position': B.vec(B.t(sp['at'][0]), B.t(sp['at'][1]))})
    s.node('Doors', 'Node2D', '.')
    for d in plan.get('doors', []):
        x, y, w, h = d['rect']
        name = d['id']
        s.node(name, 'Area2D', 'Doors', {'position': B.vec(B.t(x + w / 2), B.t(y + h / 2)), 'script': 'ExtResource("door")',
                                          'target_zone': '"%s"' % d['to'], 'target_spawn': '"%s"' % d.get('spawn', 'start')})
        s.node('Shape', 'CollisionShape2D', 'Doors/' + name, {'shape': 'SubResource("%s")' % s.rect_shape(B.t(w), B.t(h))})
    ext = ''.join('[ext_resource type="%s" path="%s" id="%s"]\n' % (typ, path, i) for i, typ, path in EXT)
    return '[gd_scene format=3]\n\n' + ext + '\n' + '\n'.join(s.subs) + '\n' + '\n'.join(s.nodes)


def main(argv):
    plan = json.load(open(PLAN))
    text = build(plan)
    if '--check' in argv:
        same = os.path.exists(OUT) and open(OUT).read() == text
        print('ice_caves: up to date' if same else 'ice_caves: stale (python3 game/tools/gen_ice_caves.py)')
        return 0 if same else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w') as f:
        f.write(text)
    print('wrote', os.path.relpath(OUT, GAME))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
