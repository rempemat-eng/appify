#!/usr/bin/env python3
"""The Deep Seam's scene from its plan (docs/vision/regions/deep-seam.md).

    python3 game/tools/gen_deep_seam.py           # writes game/zones/deep_seam/deep_seam.tscn
    python3 game/tools/gen_deep_seam.py --check   # exit 1 when the scene is not what the plan writes

Reads game/data/plans/deep_seam.json (world px) and writes the zone in texels (3 to the px) with the blockout
generator's pieces (tools/gen_blockout.py: its Scene, polygons, solids and Conditionals) and the ice caves' walls
and blocks (tools/gen_ice_caves.py): stand-in polygons for the floor and the seam's coal, solids for every coal
cell, the seals (the Company's gate, the sump) in Conditionals, the blocks (the pump's engine, the crates) as
solids with their pictures at their foot lines, the coal tubs on their rails (world/coal_tub.gd), the banksman's
lever (world/seal_lever.gd) and the cage, the things to look at and take, the pump chamber's camp of Codex's
creatures in the woodland looks (enemies/creature_dresser.gd), the Foreman Engine's camp (bosses/foreman_engine.gd)
with its lanes and cross tubs, the engine standing cold on later visits (world/camp_remains.gd), a CampNews, spawns
and the doors (out through the mouth, and up the cage once the lever is pulled). Props holds only solids: every
picture that stands up is in Actors at its foot line, so it y-sorts with the people. No art: the test build tags
the zone "unfinished art" (core/test_build.gd).
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_blockout as B  # noqa: E402
import gen_ice_caves as I  # noqa: E402

GAME = B.GAME
PLAN = os.path.join(GAME, 'data', 'plans', 'deep_seam.json')
OUT = os.path.join(GAME, 'zones', 'deep_seam', 'deep_seam.tscn')

EXT = B.EXT + [
    ('lever', 'Script', 'res://world/seal_lever.gd'),
    ('slice', 'Script', 'res://enemies/slice_enemy.gd'),
    ('dresser', 'Script', 'res://enemies/creature_dresser.gd'),
    ('engine', 'Script', 'res://bosses/foreman_engine.gd'),
    ('tub', 'Script', 'res://world/coal_tub.gd'),
    ('remains', 'Script', 'res://world/camp_remains.gd'),
    ('news', 'Script', 'res://world/camp_news.gd'),
]


def creatures(camp):
    """A camp's creatures in order: (node name, x, y, role). <Role><n>, numbered as the plan lists them
    (game/test/test_deep_seam.gd reads the names back)."""
    return [('%s%d' % (role.capitalize(), i + 1), x, y, role) for i, (x, y, role) in enumerate(camp['enemies'])]


def pts(points):
    """World px points as a PackedVector2Array in texels."""
    return 'PackedVector2Array(%s)' % ', '.join('%g, %g' % (B.t(x), B.t(y)) for x, y in points)


def build(plan):
    s = B.Scene()
    col = plan['colours']
    bx, by, bw, bh = plan['box']
    s.node('DeepSeam', 'Node2D', None, {
        'y_sort_enabled': 'true', 'script': 'ExtResource("zone")', 'zone_id': '"%s"' % plan['id'],
        'bounds': 'Rect2(0, 0, %g, %g)' % (B.t(bw), B.t(bh))})

    # the ground: the seam's coal everywhere, the floor over it, a darker face along each room's north wall, and
    # the sump's water (flat: a seal of the floor, in a Conditional)
    s.node('Ground', 'Node2D', '.', {'z_index': -10})
    s.polygon('Void', 'Ground', B.rect_points([bx - 16, by - 16, bw + 32, bh + 32]), B.colour(col['void']))
    s.polygon('Coal', 'Ground', B.rect_points(plan['box']), B.colour(col['coal']))
    for item in plan['rooms'] + plan.get('floor_extra', []):
        tone = col['arena'] if item.get('worn') else col['floor']
        s.polygon('Floor_' + item['id'], 'Ground', B.rect_points(item['rect']), B.colour(tone))
    for room in plan['rooms']:
        x, y, w, h = room['rect']
        s.polygon('Face_' + room['id'], 'Ground', B.rect_points([x, y, w, 6]), B.colour(col['coal_top']))
    if plan.get('cage'):
        s.polygon('Shaft', 'Ground', B.rect_points(plan['cage']['rect']), B.colour(col['void']))
    for seal in plan.get('seals', []):
        if seal.get('kind') == 'water':
            parent = s.wrap('Ground', seal, 'If_' + seal['id'])
            s.polygon(B.pascal(seal['id']), parent, B.rect_points(seal['rect']), B.colour(col['water']))

    s.node('Walls', 'Node2D', '.')
    edge = 8
    for name, r in (('EdgeN', [bx, by - edge, bw, edge]), ('EdgeS', [bx, by + bh, bw, edge]),
                    ('EdgeW', [bx - edge, by, edge, bh]), ('EdgeE', [bx + bw, by, edge, bh])):
        s.solid(name, 'Walls', r)
    for i, r in enumerate(I.wall_rects(plan)):
        s.solid('Coal%d' % i, 'Walls', r)

    # props: only solids (the blocks, and the seals in Conditionals); their pictures are in Actors
    s.node('Props', 'Node2D', '.', {'z_index': -5})
    for b in plan.get('blocks', []):
        s.solid(B.pascal(b['id']) + 'Body', 'Props', b['rect'],
                face=(b.get('height', 12) * B.DENSITY, 'timber' if b['kind'] == 'timber' else 'stone'))
    for seal in plan.get('seals', []):
        parent = s.wrap('Props', seal, 'If_' + seal['id'])
        if seal.get('low'):
            s.solid(B.pascal(seal['id']) + 'Body', parent, seal['rect'], low=True)
        else:
            s.solid(B.pascal(seal['id']) + 'Body', parent, seal['rect'], face=(seal.get('height', 16) * B.DENSITY, 'stone'))

    # actors: y-sorted with the player. Every picture that stands up is a Pic_<Name> at its foot line
    s.node('Actors', 'Node2D', '.', {'y_sort_enabled': 'true'})

    def pic(parent, name, foot):
        """A picture's own node at its foot line; its polygons are drawn relative to it."""
        s.node('Pic_' + name, 'Node2D', parent, {'position': B.vec(0, B.t(foot))})
        return parent + '/Pic_' + name, (lambda p: [[qx, qy - foot] for qx, qy in p])

    tones = {'iron': col['iron'], 'timber': col['timber']}
    for b in plan.get('blocks', []):
        name = B.pascal(b['id'])
        x, y, w, h = b['rect']
        at, up = pic('Actors', name, y + h)
        tall = b.get('height', 12)
        s.polygon(name, at, up(I.block_points(b['rect'], tall * B.DENSITY)), B.colour(tones[b['kind']]))
        if b['id'] == 'pump_engine':
            # the beam over the pump, stood still
            s.polygon(name + 'Beam', at, up(B.rect_points([x - 4, y - tall - 3, w + 8, 3])), B.colour(col['iron_lit']))
        elif b['kind'] == 'timber':
            # two crates' lids, prised up
            for k in range(2):
                s.polygon('%sLid%d' % (name, k), at, up(B.rect_points([x + 2 + k * 16, y - tall - 2, 12, 2])), B.colour(col['plank']))
    for seal in plan.get('seals', []):
        if seal.get('kind') == 'water':
            continue
        parent = s.wrap('Actors', seal, 'If_' + seal['id'])
        name = B.pascal(seal['id'])
        x, y, w, h = seal['rect']
        tall = seal.get('height', 16)
        at, up = pic(parent, name, y + h)
        s.polygon(name, at, up(I.block_points(seal['rect'], tall * B.DENSITY)), B.colour(col['iron']))
        for k in range(1, 4):
            s.polygon('%sBar%d' % (name, k), at, up(B.rect_points([x + k * w / 4 - 1, y - tall, 2, h + tall])), B.colour(col['iron_lit']))
    shard = plan.get('shard')
    if shard:
        parent = s.wrap('Actors', shard, 'If_shard')
        x, y = shard['at']
        at, up = pic(parent, 'Shard', y + 3)
        # the great shard in the coal, its east face cut flat
        s.polygon('Shard', at, up([[x - 6, y + 3], [x - 3, y - 12], [x + 2, y - 14], [x + 2, y + 3]]), B.colour(col['shard']))
        s.polygon('ShardCut', at, up(B.rect_points([x + 2, y - 14, 1, 17])), B.colour(col['shard_cut']))
    cage = plan.get('cage')
    lever = plan.get('lever')
    if cage:
        # one cage, drawn at the end where it rests: here, gate shut, until the lever sends it up to the pit head
        # (zones/foothill_road If_cage_up); the shaft under it is drawn on the ground
        x, y, w, h = cage['rect']
        down = s.wrap('Actors', {'if': {'not_flags': [lever['flag']]}} if lever else {}, 'If_cage_down')
        at, up = pic(down, 'Cage', y + h)
        tall = cage.get('height', 12)
        s.polygon('Cage', at, up(I.block_points(cage['rect'], tall * B.DENSITY)), B.colour(col['iron']))
        s.polygon('CageRoof', at, up(B.rect_points([x - 1, y - tall - 2, w + 2, 3])), B.colour(col['iron_lit']))
        s.polygon('CageGate', at, up(B.rect_points([x - 1, y - tall, 2, h + tall])), B.colour(col['iron_lit']))
    freed = plan.get('freed_engine')
    if freed:
        # the bosses/foreman_engine.gd calm drawing (texels from its feet), as polygons in world px
        fx, fy = freed['at']
        engine_camp = next(c for c in plan['camps'] if c.get('boss'))
        s.node('If_freed_engine', 'Node2D', 'Actors', {
            'script': 'ExtResource("remains")',
            'only_if': json.dumps(json.dumps({'flags': ['camp_cleared:' + engine_camp['id']]}, separators=(',', ':'))),
            'camp_path': 'NodePath("../%sCamp")' % B.pascal(engine_camp['id'])})
        at, up = pic('Actors/If_freed_engine', 'FreedEngine', fy)
        t = 1.0 / B.DENSITY
        # it faces as it slept: from its home, the lane's end, towards the lane's other end (ForemanEngine._ready)
        home_lane = next(lane for lane in engine_camp['lanes'] if [fx, fy] in lane)
        other = home_lane[1] if home_lane[0] == [fx, fy] else home_lane[0]
        ahead = 1 if other[0] > fx else -1

        def ahead_rect(cx, cy, w, h):
            """A rect of the drawing by its centre (texels from the feet), turned the way the engine faces."""
            return B.rect_points([fx + (ahead * cx - w / 2) * t, fy + (cy - h / 2) * t, w * t, h * t])

        s.polygon('FreedEngineFrame', at, up(ahead_rect(0, -33, 96, 42)), B.colour(col['iron']))
        s.polygon('FreedEngineBoiler', at, up(ahead_rect(-21, -75, 48, 48)), B.colour(col['iron']))
        s.polygon('FreedEngineDoor', at, up(ahead_rect(-21, -72, 18, 18)), B.colour(col['ink']))
        s.polygon('FreedEngineDrum', at, up(ahead_rect(57, -30, 42, 42)), B.colour(col['ink']))
        for k, wx in enumerate((-30, 0, 30)):
            s.polygon('FreedEngineWheel%d' % k, at, up(B.rect_points([fx + (wx - 12) * t, fy - 21 * t, 24 * t, 21 * t])), B.colour(col['ink']))

    for p in plan.get('things', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        x, y = p['at']
        name = B.pascal(p['id'])
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("talk")',
                                         'speaker_id': '"%s"' % p['speaker'], 'verb': '"%s"' % p.get('verb', 'Look')})
        s.node('Shape', 'CollisionShape2D', parent + '/' + name, {'shape': 'SubResource("%s")' % s.circle_shape(30)})
        if p['id'] in ('company_notice', 'tub_tally'):
            # a board on a prop, drawn on its talk node at its foot so it sorts with the people
            s.polygon('Post', parent + '/' + name, [[-1, -14], [1, -14], [1, 0], [-1, 0]], B.colour(col['timber_dark']))
            s.polygon('Board', parent + '/' + name, B.rect_points([-5, -16, 10, 6]), B.colour(col['paper']))
    if lever:
        x, y = lever['at']
        name = B.pascal(lever['id'])
        s.node(name, 'Area2D', 'Actors', {'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("lever")',
                                           'speaker_id': '"%s"' % lever['speaker'], 'verb': '"%s"' % lever['verb'],
                                           'needs_flag': '"%s"' % lever['needs_flag'], 'flag': '"%s"' % lever['flag']})
        s.node('Shape', 'CollisionShape2D', 'Actors/' + name, {'shape': 'SubResource("%s")' % s.circle_shape(30)})
        s.polygon('Post', 'Actors/' + name, [[-1, -12], [1, -12], [1, 0], [-1, 0]], B.colour(col['timber_dark']))

    # the coal tubs on their rails: children of Actors (at the zone's origin), so a rail's points are zone texels
    for tub in plan.get('tubs', []):
        rail = tub['rail']
        props = {'position': B.vec(B.t(rail[0][0]), B.t(rail[0][1])), 'script': 'ExtResource("tub")', 'rail': pts(rail)}
        if not tub.get('running', True):
            props['running'] = 'false'
        if tub.get('start_along'):
            props['start_along'] = '%g' % B.t(tub['start_along'])
        s.node(B.pascal(tub['id']), 'AnimatableBody2D', 'Actors', props)

    for camp in plan.get('camps', []):
        name = B.pascal(camp['id']) + 'Camp'
        if camp.get('boss'):
            x, y = camp['at']
            s.node(name, 'Node2D', 'Actors', {'y_sort_enabled': 'true', 'script': 'ExtResource("camp")', 'camp_id': '"%s"' % camp['id']})
            ax, ay, aw, ah = camp['arena']
            lanes = ', '.join(pts(lane) for lane in camp['lanes'])
            tubs = ', '.join('NodePath("../../%s")' % B.pascal(t) for t in camp['cross_tubs'])
            s.node('Engine', 'CharacterBody2D', 'Actors/' + name, {
                'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("engine")',
                'arena': 'Rect2(%g, %g, %g, %g)' % (B.t(ax), B.t(ay), B.t(aw), B.t(ah)),
                'lanes': 'Array[PackedVector2Array]([%s])' % lanes,
                'cross_tubs': 'Array[NodePath]([%s])' % tubs})
            continue
        s.node(name, 'Node2D', 'Actors', {'y_sort_enabled': 'true', 'script': 'ExtResource("camp")', 'camp_id': '"%s"' % camp['id']})
        s.node('Dresser', 'Node', 'Actors/' + name, {'script': 'ExtResource("dresser")', 'with_den': 'false'})
        for cname, x, y, role in creatures(camp):
            s.node(cname, 'CharacterBody2D', 'Actors/' + name, {
                'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("slice")', 'role': '"%s"' % role})
    # a camp cleared is told to the zone, so the game saves and the seals that wait on it open at once
    s.node('CampNews', 'Node', '.', {'script': 'ExtResource("news")'})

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
        print('deep_seam: up to date' if same else 'deep_seam: stale (python3 game/tools/gen_deep_seam.py)')
        return 0 if same else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w') as f:
        f.write(text)
    print('wrote', os.path.relpath(OUT, GAME))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
