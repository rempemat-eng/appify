#!/usr/bin/env python3
"""Cogsworth's foundry, cut down, from its plan: the yard inside the gate, the pattern shop, the casting floor with
its two steam vents and the crane bay (docs/vision/regions/foundry.md).

    python3 game/tools/gen_foundry.py           # writes game/zones/foundry/foundry.tscn
    python3 game/tools/gen_foundry.py --check   # exit 1 when the scene is not what the plan writes

Reads game/data/plans/foundry.json (world px) and writes the zone in texels (3 to the px) with the blockout
generator's pieces (tools/gen_blockout.py: its Scene, polygons, solids and Conditionals) and the ice caves' wall
merge and blocks (tools/gen_ice_caves.py), as Cogsworth's generator does: stand-in polygons for the brick, the
yard, the pattern shop, the casting floor's sand and the crane bay's plates, the vents' grates, the crane's rails
and the gate, all flat on the ground; solids for every cell that is no floor (the brick, a full wall); the vents as
the ice caves' draughts (world/draught.gd) with a steam look; the moulds and the pig iron as low blocks, each a
solid, and the crane bay's door, a solid while it is shut (a Conditional); every picture that stands up (the
blocks, the bay door's frame and the door itself) y-sorted with the people by its foot; Clack as a stand-in figure
with his name (as Cogsworth's people); the one camp of two rooms in the woodland looks (enemies/creature_dresser.gd),
each room dug in until its waking by the Millrace cutting's rule (world/millrace_slip.gd, data/camps.json); a
CampNews; spawns and the door. No art: the test build tags the zone "unfinished art" (core/test_build.gd).
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_blockout as B  # noqa: E402
import gen_ice_caves as I  # noqa: E402

GAME = B.GAME
PLAN = os.path.join(GAME, 'data', 'plans', 'foundry.json')
OUT = os.path.join(GAME, 'zones', 'foundry', 'foundry.tscn')

EXT = B.EXT + [
    ('slice', 'Script', 'res://enemies/slice_enemy.gd'),
    ('dresser', 'Script', 'res://enemies/creature_dresser.gd'),
    ('news', 'Script', 'res://world/camp_news.gd'),
    ('slip', 'Script', 'res://world/millrace_slip.gd'),
    ('draught', 'Script', 'res://world/draught.gd'),
]


def creatures(plan):
    """The camp's creatures in order, a room after another: (node name, enemy, room id). <Role><n>, numbered
    through the camp as the plan lists them; data/camps.json foundry_rooms lists the same names for each room
    (game/test/test_foundry.gd holds the two together)."""
    out = []
    for room in plan['camp']['rooms']:
        for e in room['enemies']:
            out.append(('%s%d' % (e['role'].capitalize(), len(out) + 1), e, room['id']))
    return out


def build(plan):
    s = B.Scene()
    col = plan['colours']
    bx, by, bw, bh = plan['box']
    s.node('Foundry', 'Node2D', None, {
        'y_sort_enabled': 'true', 'script': 'ExtResource("zone")', 'zone_id': '"%s"' % plan['id'],
        'bounds': 'Rect2(0, 0, %g, %g)' % (B.t(bw), B.t(bh))})

    # the ground: the brick everywhere (past the box's edges too), the floors over it, a paler brick face along
    # each room's north wall, the pattern shop's plank joints, the vents' grates in the casting floor's north
    # wall, the crane's rails along the bay and the gate in the yard's north wall, all flat
    s.node('Ground', 'Node2D', '.', {'z_index': -10})
    s.polygon('Brick', 'Ground', B.rect_points([bx - 64, by - 64, bw + 128, bh + 128]), B.colour(col['brick']))
    for item in plan['rooms']:
        tone = (col['setts'] if item.get('setts') else col['plank'] if item.get('plank') else col['sand'] if item.get('sand')
                else col['plate'])
        s.polygon('Floor_' + item['id'], 'Ground', B.rect_points(item['rect']), B.colour(tone))
    for room in plan['rooms']:
        if room['id'] in ('yard', 'casting_floor'):
            # only where the whole north side is wall: a face drawn over a doorway would lie on walked floor
            x, y, w, h = room['rect']
            s.polygon('Face_' + room['id'], 'Ground', B.rect_points([x, y - 4, w, 4]), B.colour(col['brick_top']))
    px_, py_, pw_, ph_ = next(r['rect'] for r in plan['rooms'] if r['id'] == 'pattern_shop')
    for i in range(1, ph_ // 8):
        s.polygon('PlankJoint%d' % i, 'Ground', B.rect_points([px_, py_ + i * 8, pw_, 1]), B.colour(col['plank_dark']))
    for v in plan['vents']:
        x, y, w, h = v['rect']
        name = B.pascal(v['id'])
        s.polygon(name + 'Grate', 'Ground', B.rect_points([x, y - 8, w, 8]), B.colour(col['grate']))
        for k in range(1, w // 4):
            s.polygon('%sGrateBar%d' % (name, k), 'Ground', B.rect_points([x + k * 4, y - 8, 1, 8]), B.colour(col['iron_dark']))
    cr = plan['crane_rails']
    for i, y in enumerate(cr['ys']):
        s.polygon('CraneRail%d' % i, 'Ground', B.rect_points([cr['from'], y, cr['to'] - cr['from'], 2]), B.colour(col['rail']))
    gx, gy, gw, gh = plan['gate']['rect']
    s.polygon('Gate', 'Ground', B.rect_points([gx, gy, gw, gh]), B.colour(col['gate_dark']))
    for k, x in enumerate((gx - 4, gx + gw)):
        s.polygon('GatePost%d' % k, 'Ground', B.rect_points([x, gy, 4, gh]), B.colour(col['iron']))

    s.node('Walls', 'Node2D', '.')
    edge = 8
    for name, r in (('EdgeN', [bx, by - edge, bw, edge]), ('EdgeS', [bx, by + bh, bw, edge]),
                    ('EdgeW', [bx - edge, by, edge, bh]), ('EdgeE', [bx + bw, by, edge, bh])):
        s.solid(name, 'Walls', r)
    for i, r in enumerate(I.wall_rects(plan)):
        s.solid('Brick%d' % i, 'Walls', r)

    # the solids of everything that stands: the blocks (low: they stop feet and let shots over), and the bay door
    # while it is shut
    s.node('Props', 'Node2D', '.', {'z_index': -5})
    tones = {'mould': (col['mould'], 'stone'), 'ingot': (col['ingot'], 'stone')}
    for b in plan['blocks']:
        s.solid(B.pascal(b['id']) + 'Body', 'Props', b['rect'], low=True, face=(b.get('height', 12) * B.DENSITY, tones[b['kind']][1]))
    door = plan['bay_door']
    shut = s.wrap('Props', {'if': door['if_shut']}, 'If_bay_door')
    s.solid('BayDoorBody', shut, door['rect'], face=(door['height'] * B.DENSITY, 'stone'))

    # the vents: the ice caves' draughts with a steam look, over the floor and under everyone
    s.node('Draughts', 'Node2D', '.')
    for v in plan['vents']:
        x, y, w, h = v['rect']
        s.node(B.pascal(v['id']), 'Node2D', 'Draughts', {
            'position': B.vec(B.t(x), B.t(y)), 'script': 'ExtResource("draught")',
            'lane': B.vec(B.t(w), B.t(h)), 'wind': B.vec(*v['wind']), 'calm': v['calm'], 'tell': v['tell'],
            'gust': v['gust'], 'phase': v.get('phase', 0.0), 'push': v.get('push', 450), 'lee': v.get('lee', 96),
            'streak_colour': B.colour(col['steam']), 'tell_colour': B.colour(col['steam_tell'])})

    # actors: y-sorted with the player. Every picture that stands up out of the ground (the blocks, the bay door) is
    # one of them, a Pic_<Name> at its foot, so it sorts with the people by its foot line (game/test/test_foundry.gd)
    s.node('Actors', 'Node2D', '.', {'y_sort_enabled': 'true'})

    def pic(name, foot):
        """A picture's own node in Actors at its foot line; its polygons are drawn relative to it."""
        s.node('Pic_' + name, 'Node2D', 'Actors', {'position': B.vec(0, B.t(foot))})
        return 'Actors/Pic_' + name, (lambda pts: [[qx, qy - foot] for qx, qy in pts])

    for b in plan['blocks']:
        name = B.pascal(b['id'])
        x, y, w, h = b['rect']
        at, up = pic(name, y + h)
        s.polygon(name, at, up(I.block_points(b['rect'], b.get('height', 12) * B.DENSITY)), B.colour(tones[b['kind']][0]))
        s.polygon(name + 'Top', at, up(B.rect_points([x + 2, y - b.get('height', 12) + 2, w - 4, 3])), B.colour(col['iron_dark']))
    # the bay door: its frame always (two posts and a lintel on the wall either side), the door while it is shut
    x, y, w, h = door['rect']
    tall = door['height']
    at, up = pic('BayDoor', y + h)
    for k, qx in enumerate((x - 4, x + w)):
        s.polygon('BayDoorPost%d' % k, at, up(B.rect_points([qx, y - tall, 4, tall + h])), B.colour(col['iron_dark']))
    s.polygon('BayDoorLintel', at, up(B.rect_points([x - 4, y - tall - 4, w + 8, 4])), B.colour(col['iron_dark']))
    shut_pic = s.wrap(at, {'if': door['if_shut']}, 'If_bay_door_shut')
    s.polygon('BayDoor', shut_pic, up(I.block_points(door['rect'], tall * B.DENSITY)), B.colour(col['iron']))
    for k in range(1, w // 8):
        s.polygon('BayDoorSeam%d' % k, shut_pic, up(B.rect_points([x + k * 8, y - tall, 1, tall + h])), B.colour(col['iron_dark']))

    for p in plan.get('people', []):
        parent = s.wrap('Actors', p, 'If_' + p['id'])
        px, py = p['at']
        name = B.pascal(p['id'])
        path = parent + '/' + name
        s.node(name, 'Area2D', parent, {'position': B.vec(B.t(px), B.t(py)), 'script': 'ExtResource("talk")',
                                         'speaker_id': '"%s"' % p['speaker'], 'marker_height': 82.0})
        s.node('Shape', 'CollisionShape2D', path, {'shape': 'SubResource("%s")' % s.circle_shape(40)})
        # a stand-in figure with its name over it, until the cast draws it (as Cogsworth's people)
        s.polygon('Body', path, [[-4, -20], [4, -20], [4, 0], [-4, 0]], B.colour(p.get('colour', '#a0a0a0')))
        s.polygon('Head', path, [[-3, -26], [3, -26], [3, -21], [-3, -21]], B.colour('#d9b99a'))
        s.node('Name', 'Label', path, {'offset_left': -60, 'offset_top': -104, 'offset_right': 60, 'offset_bottom': -82,
                                        'text': '"%s"' % p.get('name', p['id']), 'horizontal_alignment': 1})
        s.node('Post', 'StaticBody2D', path, {'collision_mask': 0})
        s.node('Shape', 'CollisionShape2D', path + '/Post', {'shape': 'SubResource("%s")' % s.circle_shape(5)})
    camp = plan['camp']
    camp_name = B.pascal(camp['id']) + 'Camp'
    s.node(camp_name, 'Node2D', 'Actors', {'y_sort_enabled': 'true', 'script': 'ExtResource("camp")', 'camp_id': '"%s"' % camp['id']})
    s.node('Dresser', 'Node', 'Actors/' + camp_name, {'script': 'ExtResource("dresser")', 'with_den': 'false'})
    for name, e, _room in creatures(plan):
        s.node(name, 'CharacterBody2D', 'Actors/' + camp_name, {'position': B.vec(B.t(e['at'][0]), B.t(e['at'][1])),
                                                                 'script': 'ExtResource("slice")', 'role': '"%s"' % e['role']})
    # the cutting's rule (world/millrace_slip.gd): each room dug in until its waking, a room cleared told to the zone
    # (the bay door's Conditional reads its flag); no find
    s.node('Rooms', 'Node2D', '.', {'script': 'ExtResource("slip")', 'camp_path': 'NodePath("../Actors/%s")' % camp_name})
    # a camp cleared is told to the zone, so the game saves at once (world/camp_news.gd)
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
        print('foundry: up to date' if same else 'foundry: stale (python3 game/tools/gen_foundry.py)')
        return 0 if same else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w') as f:
        f.write(text)
    print('wrote', os.path.relpath(OUT, GAME))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
