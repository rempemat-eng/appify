#!/usr/bin/env python3
"""Valley Halt and the Millrace cutting from their plan (docs/vision/regions/millrace-slip.md).

    python3 game/tools/gen_millrace_slip.py           # writes game/zones/millrace_slip/millrace_slip.tscn
    python3 game/tools/gen_millrace_slip.py --check   # exit 1 when the scene is not what the plan writes

Reads game/data/plans/millrace_slip.json (world px) and writes the zone in texels (3 to the px) with the
blockout generator's pieces (tools/gen_blockout.py: its Scene, polygons, solids and Conditionals) and the ice
caves' wall merge and blocks (tools/gen_ice_caves.py), as the barrow's and the circle's generators do: stand-in
polygons for the bank, the road, the yard and the trackbed, the rails and their sleepers, solids for every bank
cell, the platform as matchwood (a solid) until its restore and as planks with a lamp and a name board after,
the heaps of the slip in Conditionals, the things to look at, the platform's restore mark
(world/restore_site.gd), the one camp of the cutting with a room's creatures after another (Codex's SliceEnemy,
and enemies/road_runner.gd for one that runs a rail) in the woodland looks (enemies/creature_dresser.gd), the
slip itself (world/millrace_slip.gd) with a marker at each heap, the plan's people (drawn from the cast,
world/villager.gd: Moss on the platform after act 1), a CampNews, spawns and the doors. No art:
the test build tags the zone "unfinished art" (core/test_build.gd).
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_blockout as B  # noqa: E402
import gen_ice_caves as I  # noqa: E402

GAME = B.GAME
PLAN = os.path.join(GAME, 'data', 'plans', 'millrace_slip.json')
OUT = os.path.join(GAME, 'zones', 'millrace_slip', 'millrace_slip.tscn')

EXT = B.EXT + [
    ('slice', 'Script', 'res://enemies/slice_enemy.gd'),
    ('runner', 'Script', 'res://enemies/road_runner.gd'),
    ('dresser', 'Script', 'res://enemies/creature_dresser.gd'),
    ('news', 'Script', 'res://world/camp_news.gd'),
    ('slip', 'Script', 'res://world/millrace_slip.gd'),
    ('villager', 'Script', 'res://world/villager.gd'),
]


def creatures(plan):
    """The camp's creatures in order, a room after another: (node name, enemy, room id). A creature with a run
    is Runner<n>, one that stands is <Role><n>; the names are the ones data/camps.json lists for each room
    (game/test/test_millrace_slip.gd holds the two together)."""
    out = []
    for room in plan['camp']['rooms']:
        for e in room['enemies']:
            kind = 'Runner' if 'run' in e else e['role'].capitalize()
            out.append(('%s%d' % (kind, len(out) + 1), e, room['id']))
    return out


def build(plan):
    s = B.Scene()
    col = plan['colours']
    bx, by, bw, bh = plan['box']
    s.node('MillraceSlip', 'Node2D', None, {
        'y_sort_enabled': 'true', 'script': 'ExtResource("zone")', 'zone_id': '"%s"' % plan['id'],
        'bounds': 'Rect2(0, 0, %g, %g)' % (B.t(bw), B.t(bh))})

    # the ground: the bank everywhere, the floor over it (road, yard, trackbed), a paler lip along each north edge,
    # then the line: sleepers under two rails, and the buffer at its west end
    s.node('Ground', 'Node2D', '.', {'z_index': -10})
    s.polygon('Void', 'Ground', B.rect_points([bx - 16, by - 16, bw + 32, bh + 32]), B.colour(col['void']))
    s.polygon('Bank', 'Ground', B.rect_points(plan['box']), B.colour(col['wall']))
    for item in plan['rooms'] + plan.get('floor_extra', []):
        tone = col['road'] if item.get('road') else col['ballast'] if item.get('ballast') else col['floor']
        s.polygon('Floor_' + item['id'], 'Ground', B.rect_points(item['rect']), B.colour(tone))
    for room in plan['rooms']:
        if room['id'] in ('road', 'mouth', 'cut', 'head'):
            x, y, w, h = room['rect']
            s.polygon('Face_' + room['id'], 'Ground', B.rect_points([x, y, w, 4]), B.colour(col['wall_top']))
    rails = plan['rails']
    top, bottom = min(rails['ys']) - 3, max(rails['ys']) + 5
    for i, x in enumerate(range(rails['from'] + 4, rails['to'], rails['sleeper_every'])):
        s.polygon('Sleeper%d' % i, 'Ground', B.rect_points([x, top, 3, bottom - top]), B.colour(col['sleeper']))
    for i, y in enumerate(rails['ys']):
        s.polygon('Rail%d' % i, 'Ground', B.rect_points([rails['from'], y, rails['to'] - rails['from'], 2]), B.colour(col['rail']))
    s.polygon('Buffer', 'Ground', B.rect_points([rails['from'] - 4, top - 2, 4, bottom - top + 4]), B.colour(col['plank_dark']))

    s.node('Walls', 'Node2D', '.')
    edge = 8
    for name, r in (('EdgeN', [bx, by - edge, bw, edge]), ('EdgeS', [bx, by + bh, bw, edge]),
                    ('EdgeW', [bx - edge, by, edge, bh]), ('EdgeE', [bx + bw, by, edge, bh])):
        s.solid(name, 'Walls', r)
    for i, r in enumerate(I.wall_rects(plan)):
        s.solid('Bank%d' % i, 'Walls', r)

    # props: the platform before and after its restore, and the heaps of the slip, each in its Conditional
    s.node('Props', 'Node2D', '.', {'z_index': -5})
    plat = plan['platform']
    x, y, w, h = plat['rect']
    broken = s.wrap('Props', {'if': {'not_restored': [plat['restore']]}}, 'If_platform_wreck')
    wx, wy, ww, wh = plat['wreck']
    s.polygon('Wreck', broken, I.block_points(plat['wreck'], 18), B.colour(col['wreck']))
    for i in range(ww // 12):
        # splintered planks, a fixed scatter: the same picture from the same plan
        px = x + 2 + i * 12
        py = y + 2 + (i * 7) % (h - 8)
        s.polygon('WreckPlank%d' % i, broken, [[px, py], [px + 9, py - 3 + (i % 3) * 3], [px + 10, py + (i % 3) * 3], [px + 1, py + 3]],
                  B.colour(col['plank'] if i % 2 else col['plank_dark']))
    s.solid('WreckBody', broken, plat['wreck'], face=(18, 'timber'))
    # the name board lying in the grass of the yard until the restore (flat: walked over)
    fx, fy, fw, fh = plat['board_fallen']
    s.polygon('BoardFallen', broken, [[fx, fy + 2], [fx + fw, fy], [fx + fw + 1, fy + fh - 2], [fx + 1, fy + fh]], B.colour('#e8e2c8'))
    s.polygon('BoardFallenPost', broken, B.rect_points([fx - 6, fy + 3, 6, 2]), B.colour(col['plank_dark']))
    mended = s.wrap('Props', {'if': {'restored': [plat['restore']]}}, 'If_platform_mended')
    s.polygon('Planks', mended, B.rect_points(plat['rect']), B.colour(col['plank']))
    for i in range(1, w // 8):
        s.polygon('PlankJoint%d' % i, mended, B.rect_points([x + i * 8, y, 1, h]), B.colour(col['plank_dark']))
    s.polygon('PlatformEdge', mended, B.rect_points([x, y + h - 3, w, 3]), B.colour('#e8e2c8'))
    lx, ly = plat['lamp']
    s.polygon('LampPost', mended, B.rect_points([lx - 1, ly - 22, 2, 22]), B.colour(col['rail']))
    s.polygon('LampHead', mended, B.rect_points([lx - 3, ly - 28, 6, 6]), B.colour('#f8dc8c'))
    nx, ny = plat['board']
    s.polygon('BoardPosts', mended, [[nx, ny], [nx, ny - 12], [nx + 2, ny - 12], [nx + 2, ny - 4], [nx + 26, ny - 4],
                                     [nx + 26, ny - 12], [nx + 28, ny - 12], [nx + 28, ny]], B.colour(col['plank_dark']))
    s.polygon('Board', mended, B.rect_points([nx - 2, ny - 22, 32, 10]), B.colour('#e8e2c8'))
    for seal in plan.get('seals', []):
        parent = s.wrap('Props', seal, 'If_' + seal['id'])
        name = B.pascal(seal['id'])
        sx, sy, sw, sh = seal['rect']
        tall = seal.get('height', 36)
        s.polygon(name, parent, I.block_points(seal['rect'], tall), B.colour(col['rubble']))
        for i in range(sh // 14):
            # lumps of earth and stone on the heap's face, a fixed scatter
            cy = sy + 6 + i * 14
            cx = sx + 1 + (i * 5) % max(sw - 6, 1)
            s.polygon('%sLump%d' % (name, i), parent, [[cx, cy], [cx + 3, cy - 3], [cx + 6, cy], [cx + 3, cy + 2]], B.colour(col['rubble_dark']))
        s.solid(name + 'Body', parent, seal['rect'], face=(tall, 'earth'))

    # actors: y-sorted with the player
    s.node('Actors', 'Node2D', '.', {'y_sort_enabled': 'true'})
    for p in plan.get('things', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        px, py = p['at']
        name = B.pascal(p['id'])
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(px), B.t(py)), 'script': 'ExtResource("talk")',
                                         'speaker_id': '"%s"' % p['speaker'], 'verb': '"%s"' % p.get('verb', 'Look')})
        s.node('Shape', 'CollisionShape2D', parent + '/' + name, {'shape': 'SubResource("%s")' % s.circle_shape(30)})
    for site in plan.get('restore_sites', []):
        parent = s.wrap('Actors', site, 'If_' + site['id'])
        px, py = site['at']
        name = B.pascal(site['id'])
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(px), B.t(py)), 'script': 'ExtResource("site")',
                                         'restore_id': '"%s"' % site['restore'], 'verb': '"Restore"'})
        s.node('Shape', 'CollisionShape2D', parent + '/' + name, {'shape': 'SubResource("%s")' % s.circle_shape(30)})
        s.polygon('Mark', parent + '/' + name, [[-4, -1], [4, -1], [4, 1], [-4, 1]], B.colour('#f0d060'))
    for p in plan.get('people', []):
        # drawn from the cast (world/villager.gd), in its Conditional, as Driftwood's Velvet is
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        px, py = p['at']
        name = B.pascal(p['id'])
        path = parent + '/' + name
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(px), B.t(py)), 'script': 'ExtResource("talk")',
                                         'speaker_id': '"%s"' % p['speaker'], 'marker_height': 82.0})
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
    for name, e, _room in creatures(plan):
        props = {'position': B.vec(B.t(e['at'][0]), B.t(e['at'][1])), 'script': 'ExtResource("slice")', 'role': '"%s"' % e['role']}
        if 'run' in e:
            # it runs a rail to and fro (enemies/road_runner.gd): the run's points, in texels
            props['script'] = 'ExtResource("runner")'
            props['road'] = 'PackedVector2Array(%s)' % ', '.join('%g, %g' % (B.t(px), B.t(py)) for px, py in e['run'])
        s.node(name, 'CharacterBody2D', 'Actors/' + camp_name, props)

    # the slip: it keeps each room dug in until what wakes it, and tells a room cleared; a marker where each
    # room's heap stands, named by the room (the heap that goes when the room is cleared, in the plan's order)
    find = plan['find']
    s.node('Slip', 'Node2D', '.', {'script': 'ExtResource("slip")', 'camp_path': 'NodePath("../Actors/%s")' % camp_name,
                                    'find_glint': int(find['glint']), 'find_flag': '"%s"' % find['flag'],
                                    'find_at': B.vec(B.t(find['at'][0]), B.t(find['at'][1]))})
    for room, seal in zip(camp['rooms'], plan.get('seals', [])):
        sx, sy, sw, sh = seal['rect']
        s.node(room['id'], 'Marker2D', 'Slip', {'position': B.vec(B.t(sx + sw / 2), B.t(sy + sh / 2))})
    # a camp cleared is told to the zone, so the pictures that wait on it show at once (world/camp_news.gd)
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
        print('millrace_slip: up to date' if same else 'millrace_slip: stale (python3 game/tools/gen_millrace_slip.py)')
        return 0 if same else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w') as f:
        f.write(text)
    print('wrote', os.path.relpath(OUT, GAME))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
