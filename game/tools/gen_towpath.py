#!/usr/bin/env python3
"""The Towpath out of Cogsworth's east gate, cut down, from its plan: the riverside quay, the towpath along the Cog,
the stair up to the tipple yard above the Narrows, the lookout with Clack's signal post and the Cog foot bridge
(docs/vision/regions/towpath.md).

    python3 game/tools/gen_towpath.py           # writes game/zones/towpath/towpath.tscn
    python3 game/tools/gen_towpath.py --check   # exit 1 when the scene is not what the plan writes

Reads game/data/plans/towpath.json (world px) and writes the zone in texels (3 to the px) with the blockout
generator's pieces (tools/gen_blockout.py: its Scene, polygons, solids and Conditionals), the ice caves' blocks
(tools/gen_ice_caves.py) and the Foothill Road's floor and solids (tools/gen_foothill_road.py), as Cogsworth's
generator does: stand-in polygons for the hills, the Cog, the Narrows with its white water, the town wall and the
gate's arch, the quay, the towpath, the stair, the yard, the lookout and the bridge; solids for every cell that is no
floor (the hills a full wall, the Cog and the Narrows low, so shots fly over them: tools/gen_physics.py); the tipple,
the blocks and the signal post's foot, each a solid; every picture that stands up (the tipple, the blocks and the
signal post with its rocket, in a Conditional until it is fired) y-sorted with the people by its foot; the things to
look at (world/interactable.gd); Clack as a stand-in figure with his name, on the quay and then at his post, each in
its Conditional (as Cogsworth's people); the tipple yard's creatures in the woodland looks
(enemies/creature_dresser.gd); a CampNews; spawns and the door. No art: the test build tags the zone "unfinished art"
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
PLAN = os.path.join(GAME, 'data', 'plans', 'towpath.json')
OUT = os.path.join(GAME, 'zones', 'towpath', 'towpath.tscn')

EXT = B.EXT + [
    ('slice', 'Script', 'res://enemies/slice_enemy.gd'),
    ('dresser', 'Script', 'res://enemies/creature_dresser.gd'),
    ('news', 'Script', 'res://world/camp_news.gd'),
]


def solids(plan):
    """(low, walls): every box cell that is no floor, merged into rectangles (world px) by the Foothill Road's
    rule, the cells inside `low` low (the Cog and the Narrows) and the rest full walls."""
    return F.solid_rects({'box': plan['box'], 'rooms': plan['rooms'], 'water': plan['low']})


def build(plan):
    s = B.Scene()
    col = plan['colours']
    bx, by, bw, bh = plan['box']
    s.node('Towpath', 'Node2D', None, {
        'y_sort_enabled': 'true', 'script': 'ExtResource("zone")', 'zone_id': '"%s"' % plan['id'],
        'bounds': 'Rect2(0, 0, %g, %g)' % (B.t(bw), B.t(bh))})

    # the ground: the hills everywhere (past the box's edges too), the Cog and the Narrows, the white water, the
    # floors over them, the stair's steps and the planks' joints, then the town wall and the gate's arch, all flat
    s.node('Ground', 'Node2D', '.', {'z_index': -10})
    s.polygon('Hills', 'Ground', B.rect_points([bx - 64, by - 64, bw + 128, bh + 128]), B.colour(col['hill']))
    cog, gorge = plan['low']['rects']
    s.polygon('Cog', 'Ground', B.rect_points([cog[0] - 64, cog[1], cog[2] + 64, cog[3] + 64]), B.colour(col['water']))
    for i, x in enumerate(range(cog[0] + 12, cog[0] + cog[2] - 8, 40)):
        s.polygon('CogRipple%d' % i, 'Ground', B.rect_points([x, cog[1] + 12 + (i % 2) * 16, 12, 1]), B.colour(col['water_light']))
    s.polygon('Narrows', 'Ground', B.rect_points([gorge[0], by - 64, gorge[2] + 64, bh + 128]), B.colour(col['gorge']))
    s.polygon('Rapids', 'Ground', B.rect_points([plan['rapids']['rect'][0], by - 64, plan['rapids']['rect'][2], bh + 128]),
              B.colour(col['rapids']))
    for item in plan['rooms']:
        tone = (col['road'] if item['id'] == 'towpath' else col['plank'] if item['id'] in ('lookout', 'bridge')
                else col['setts'] if item['id'] == 'quay' else col['spoil'])
        s.polygon('Floor_' + item['id'], 'Ground', B.rect_points(item['rect']), B.colour(tone))
    sx, sy, sw, sh = next(r['rect'] for r in plan['rooms'] if r.get('stair'))
    for i in range(1, sh // 6 + 1):
        s.polygon('Step%d' % i, 'Ground', B.rect_points([sx, sy + i * 6 - 1, sw, 1]), B.colour(col['step']))
    for room_id in ('lookout', 'bridge'):
        x, y, w, h = next(r['rect'] for r in plan['rooms'] if r['id'] == room_id)
        for i in range(1, h // 8):
            s.polygon('%sJoint%d' % (B.pascal(room_id), i), 'Ground', B.rect_points([x, y + i * 8, w, 1]), B.colour(col['plank_dark']))
    tw = plan['town_wall']
    s.polygon('TownWall', 'Ground', B.rect_points([tw['rect'][0] - 64, tw['rect'][1] - 64, tw['rect'][2] + 64, tw['rect'][3] + 64]),
              B.colour(col['brick']))
    s.polygon('GateArch', 'Ground', B.rect_points(tw['arch']), B.colour(col['iron_light']))

    s.node('Walls', 'Node2D', '.')
    edge = 8
    for name, r in (('EdgeN', [bx, by - edge, bw, edge]), ('EdgeS', [bx, by + bh, bw, edge]),
                    ('EdgeW', [bx - edge, by, edge, bh]), ('EdgeE', [bx + bw, by, edge, bh])):
        s.solid(name, 'Walls', r)
    low, walls = solids(plan)
    for i, r in enumerate(walls):
        s.solid('Hill%d' % i, 'Walls', r)
    for i, r in enumerate(low):
        # low: it stops feet, and a shot flies over it (tools/gen_physics.py LOW_LAYER)
        s.solid('Water%d' % i, 'Walls', r, low=True)

    # the solids of everything that stands: the tipple, the blocks (low) and the signal post's foot
    s.node('Props', 'Node2D', '.', {'z_index': -5})
    for b in plan['buildings']:
        s.solid(B.pascal(b['id']) + 'Body', 'Props', b['rect'], face=(b.get('height', 16) * B.DENSITY, 'timber'))
    tones = {'stone': (col['stone'], 'stone'), 'spoil': (col['spoil'], 'stone'), 'timber': (col['timber'], 'timber')}
    for b in plan['blocks']:
        s.solid(B.pascal(b['id']) + 'Body', 'Props', b['rect'], low=True, face=(b.get('height', 12) * B.DENSITY, tones[b['kind']][1]))
    sp = plan['signal_post']
    s.solid('SignalPostBody', 'Props', sp['foot'], face=(sp['height'] * B.DENSITY, 'stone'))

    # actors: y-sorted with the player. Every picture that stands up out of the ground (the tipple, the blocks, the
    # signal post) is one of them, a Pic_<Name> at its foot, so it sorts with the people by its foot line
    # (game/test/test_towpath.gd holds this)
    s.node('Actors', 'Node2D', '.', {'y_sort_enabled': 'true'})

    def pic(name, foot):
        """A picture's own node in Actors at its foot line; its polygons are drawn relative to it."""
        s.node('Pic_' + name, 'Node2D', 'Actors', {'position': B.vec(0, B.t(foot))})
        return 'Actors/Pic_' + name, (lambda pts: [[qx, qy - foot] for qx, qy in pts])

    for b in plan['buildings']:
        # the tram tipple: a timber trestle, its roof, and the chute down its front
        name = B.pascal(b['id'])
        x, y, w, h = b['rect']
        tall = b.get('height', 16)
        at, up = pic(name, y + h)
        s.polygon(name, at, up(I.block_points(b['rect'], tall * B.DENSITY)), B.colour(col['timber']))
        s.polygon(name + 'Roof', at, up([[x - 2, y - tall], [x + w + 2, y - tall], [x + w - 6, y - tall - 8], [x + 6, y - tall - 8]]),
                  B.colour(col['roof']))
        for k, lx in enumerate((x + 4, x + w - 6)):
            s.polygon('%sLeg%d' % (name, k), at, up(B.rect_points([lx, y - tall + 4, 2, tall + h - 4])), B.colour(col['plank_dark']))
        s.polygon(name + 'Chute', at, up([[x + w / 2 - 4, y - tall + 6], [x + w / 2 + 4, y - tall + 6], [x + w / 2 + 6, y + h],
                                           [x + w / 2 - 6, y + h]]), B.colour(col['iron']))
    for b in plan['blocks']:
        name = B.pascal(b['id'])
        x, y, w, h = b['rect']
        at, up = pic(name, y + h)
        s.polygon(name, at, up(I.block_points(b['rect'], b.get('height', 12) * B.DENSITY)), B.colour(tones[b['kind']][0]))
    # the signal post: an iron post, its launching rail on top pointing up the Narrows, and the rocket on the rail
    # until Clack has fired it (a Conditional)
    fx, fy, fw, fh = sp['foot']
    tall = sp['height']
    at, up = pic('SignalPost', fy + fh)
    cx = fx + fw / 2
    s.polygon('SignalPost', at, up(B.rect_points([cx - 1, fy + fh - tall, 2, tall])), B.colour(col['iron']))
    s.polygon('SignalPostFoot', at, up(B.rect_points([fx, fy, fw, fh])), B.colour(col['iron']))
    s.polygon('SignalRail', at, up([[cx - 1, fy + fh - tall], [cx + 1, fy + fh - tall], [cx + 3, fy + fh - tall - 10],
                                     [cx + 1, fy + fh - tall - 10]]), B.colour(col['iron_light']))
    rocket = s.wrap(at, {'if': sp['rocket_if']}, 'If_rocket')
    s.polygon('Rocket', rocket, up([[cx + 1, fy + fh - tall - 1], [cx + 3, fy + fh - tall - 1], [cx + 5, fy + fh - tall - 9],
                                    [cx + 3, fy + fh - tall - 9]]), B.colour(col['rocket']))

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
        # a stand-in figure with its name over it, until the cast draws it (as Cogsworth's people)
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
            s.node(name, 'CharacterBody2D', path, {'position': B.vec(B.t(e['at'][0]), B.t(e['at'][1])),
                                                    'script': 'ExtResource("slice")', 'role': '"%s"' % e['role']})
    # a camp cleared is told to the zone, so the game saves and Clack, who waits on it, shows at his post at once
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
        print('towpath: up to date' if same else 'towpath: stale (python3 game/tools/gen_towpath.py)')
        return 0 if same else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w') as f:
        f.write(text)
    print('wrote', os.path.relpath(OUT, GAME))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
