#!/usr/bin/env python3
"""Cogsworth, cut down, from its plan: the platform, the station square under the clock tower and Workshop
Street with its stair up to the spoil loop (docs/vision/regions/cogsworth-town.md).

    python3 game/tools/gen_cogsworth.py           # writes game/zones/cogsworth/cogsworth.tscn
    python3 game/tools/gen_cogsworth.py --check   # exit 1 when the scene is not what the plan writes

Reads game/data/plans/cogsworth.json (world px) and writes the zone in texels (3 to the px) with the blockout
generator's pieces (tools/gen_blockout.py: its Scene, polygons, solids and Conditionals), the ice caves' blocks
(tools/gen_ice_caves.py) and the Foothill Road's floor and solids (tools/gen_foothill_road.py), as that zone's
generator does: stand-in polygons for the town, the hill, the platform, the square, the street, the stair and the
loop; solids for every cell that is no floor (the town a full wall, the spoil heap low, so shots fly over it:
tools/gen_physics.py); the rails, the buffers and the desert line's train drawn on the wall; the workshop, the clock tower, the blocks and the
station board's foot, each a solid; the foundry's gate drawn flat on the street's south wall, shut, then open
(a Conditional); every picture that stands up (the workshop, the clock tower with its clock's
hands, stopped and going, and the bell in the belfry, each in its Conditional, the blocks and the station board)
y-sorted with the people by its foot; the things to look at (world/interactable.gd); the strands' people as
stand-in figures with their names (as the Foothill Road's), Moss drawn from the cast; the spoil loop's creatures in the woodland looks (enemies/creature_dresser.gd); the
east gate past the stair, its leaf a solid and drawn flat while it is shut (a Conditional); a CampNews; spawns and the doors. No
art: the test build tags the zone "unfinished art" (core/test_build.gd).
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_blockout as B  # noqa: E402
import gen_foothill_road as F  # noqa: E402
import gen_ice_caves as I  # noqa: E402

GAME = B.GAME
PLAN = os.path.join(GAME, 'data', 'plans', 'cogsworth.json')
OUT = os.path.join(GAME, 'zones', 'cogsworth', 'cogsworth.tscn')
QUEST = 'a2_the_stopped_clock'
SIDE = 'a2_the_buried_bell'

EXT = B.EXT + [
    ('slice', 'Script', 'res://enemies/slice_enemy.gd'),
    ('dresser', 'Script', 'res://enemies/creature_dresser.gd'),
    ('news', 'Script', 'res://world/camp_news.gd'),
    ('villager', 'Script', 'res://world/villager.gd'),
]


def solids(plan):
    """(low, walls): every box cell that is no floor, merged into rectangles (world px) by the Foothill Road's
    rule, the cells inside `low` low (the spoil heap) and the rest full walls."""
    return F.solid_rects({'box': plan['box'], 'rooms': plan['rooms'], 'water': plan['low']})


def hands(cx, cy, r, minute_deg, hour_deg):
    """The clock's two hands as thin quads from its centre (degrees clockwise from twelve)."""
    out = []
    for deg, length, width in ((minute_deg, r - 2, 1.0), (hour_deg, r - 4, 1.4)):
        a = math.radians(deg)
        dx, dy = math.sin(a), -math.cos(a)
        nx, ny = -dy * width / 2, dx * width / 2
        ex, ey = cx + dx * length, cy + dy * length
        out.append([[round(cx + nx, 2), round(cy + ny, 2)], [round(ex + nx, 2), round(ey + ny, 2)],
                    [round(ex - nx, 2), round(ey - ny, 2)], [round(cx - nx, 2), round(cy - ny, 2)]])
    return out


def build(plan):
    s = B.Scene()
    col = plan['colours']
    bx, by, bw, bh = plan['box']
    # the view runs `north_margin` px north of the box, over the town's wall, so the train is seen whole
    north = plan.get('north_margin', 0)
    s.node('Cogsworth', 'Node2D', None, {
        'y_sort_enabled': 'true', 'script': 'ExtResource("zone")', 'zone_id': '"%s"' % plan['id'],
        'bounds': 'Rect2(0, %g, %g, %g)' % (B.t(by - north), B.t(bw), B.t(bh + north))})

    # the ground: the town everywhere (past the box's edges too), the hill under the loop, the heap, the floors
    # over them, the stair's steps, the platform's planks and edge, then the line's sleepers and rails on the wall
    s.node('Ground', 'Node2D', '.', {'z_index': -10})
    s.polygon('Town', 'Ground', B.rect_points([bx - 64, by - north - 64, bw + 128, bh + north + 128]), B.colour(col['town']))
    s.polygon('Hill', 'Ground', B.rect_points([304, by - north - 64, bw - 304 + 64, 200 + north]), B.colour(col['hill']))
    for i, w in enumerate(plan['low']['rects']):
        s.polygon('Heap%d' % i, 'Ground', B.rect_points(w), B.colour(col['heap']))
    for item in plan['rooms']:
        tone = (col['road'] if item.get('road') else col['plank'] if item.get('plank') else col['setts'] if item.get('setts')
                else col['spoil'] if item.get('spoil') else col['floor'])
        s.polygon('Floor_' + item['id'], 'Ground', B.rect_points(item['rect']), B.colour(tone))
    sx, sy, sw, sh = next(r['rect'] for r in plan['rooms'] if r.get('stair'))
    for i in range(1, sh // 6 + 1):
        s.polygon('Step%d' % i, 'Ground', B.rect_points([sx, sy + i * 6 - 1, sw, 1]), B.colour(col['step']))
    px_, py_, pw_, ph_ = next(r['rect'] for r in plan['rooms'] if r['id'] == 'platform')
    for i in range(1, pw_ // 16):
        s.polygon('PlankJoint%d' % i, 'Ground', B.rect_points([px_ + i * 16, py_, 1, ph_]), B.colour(col['plank_dark']))
    s.polygon('PlatformEdge', 'Ground', B.rect_points([px_, py_, pw_, 2]), B.colour(col['edge']))
    rails = plan['rails']
    top, bottom = min(rails['ys']) - 3, max(rails['ys']) + 5
    for i, x in enumerate(range(rails['from'] + 4, rails['to'], rails['sleeper_every'])):
        s.polygon('Sleeper%d' % i, 'Ground', B.rect_points([x, top, 3, bottom - top]), B.colour(col['sleeper']))
    for i, y in enumerate(rails['ys']):
        s.polygon('Rail%d' % i, 'Ground', B.rect_points([rails['from'], y, rails['to'] - rails['from'], 2]), B.colour(col['rail']))
    fx, fy, fw, fh = plan['buffers']['rect']
    s.polygon('Buffers', 'Ground', B.rect_points([fx, fy, fw, fh]), B.colour('#c84a3a'))
    # the desert line's train on the rails, where it stopped on the Starfall night: drawn on the wall north of the
    # platform, under everything that stands on it, as the rails are (nobody walks behind it); headed west, the
    # engine with its chimney at the front and its cab at the back, the tender, then the carriage with its windows
    # and the board that says WEST, each with its wheels along its foot
    tr = plan['desert_train']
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
        door = tr.get('boarding', {}).get('door')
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
        for j_, wx in enumerate(window_xs):
            s.polygon('TrainWindow%d_%d' % (k, j_), 'Ground', B.rect_points([wx, cy_ + ch_ - tall + 9, 8, 6]), B.colour(col['window_dark']))
    for k, (wx0, wx1) in enumerate([(ex, ex + ew), (tx, tx + tw)] + [(c[0], c[0] + c[2]) for c in tr['carriages']]):
        for m, wx in enumerate(range(wx0 + 4, wx1 - 6, 12)):
            s.polygon('TrainWheel%d_%d' % (k, m), 'Ground', B.rect_points([wx, ey + eh - 4, 6, 4]), B.colour(col['iron']))
    # act 3's way west (docs/vision/regions/rift-crossing.md): once the stationmaster runs the train to the rail's end
    # the carriage's door stands open over a step board down to the platform (a Conditional on the door's condition)
    if 'boarding' in tr:
        boarding = s.wrap('Ground', tr['boarding'], 'If_train_boarding')
        s.polygon('CarriageDoorOpen', boarding, B.rect_points(tr['boarding']['door']), B.colour(col['window_lit']))
        s.polygon('BoardingStep', boarding, B.rect_points(tr['boarding']['step']), B.colour(col['plank']))
    # the foundry's gate in the street's south wall, flat on the wall (docs/vision/regions/foundry.md): a shut iron
    # leaf with bars, then, once its door opens, the setts of the foundry's yard seen through it; light iron posts
    # and a lintel either way, so the gate reads against the wall shut or open
    gate = plan['foundry_gate']
    gx, gy, gw, gh = gate['rect']
    s.polygon('FoundryGate', 'Ground', B.rect_points(gate['rect']), B.colour(col['gate_leaf']))
    for k in range(1, gw // 4):
        s.polygon('FoundryGateBar%d' % k, 'Ground', B.rect_points([gx + k * 4, gy, 1, gh]), B.colour(col['iron']))
    opened = s.wrap('Ground', {'if': gate['if_open']}, 'If_foundry_gate_open')
    s.polygon('FoundryGateOpen', opened, B.rect_points(gate['rect']), B.colour(col['setts']))
    for k, qx in enumerate((gx - 2, gx + gw)):
        s.polygon('FoundryGatePost%d' % k, 'Ground', B.rect_points([qx, gy, 2, gh]), B.colour(col['gate_iron']))
    s.polygon('FoundryGateLintel', 'Ground', B.rect_points([gx - 2, gy + gh - 2, gw + 4, 2]), B.colour(col['gate_iron']))
    # the east gate at the end of the street past the stair (docs/vision/regions/towpath.md): its two posts on the
    # walls either side, and its iron leaf with bars, drawn flat across the gate's room while it is shut
    eg = plan['east_gate']
    for k, r in enumerate(eg['posts']):
        s.polygon('EastGatePost%d' % k, 'Ground', B.rect_points(r), B.colour(col['stone']))
    shut_pic = s.wrap('Ground', {'if': eg['if_shut']}, 'If_east_gate_shut')
    lx, ly, lw, lh = eg['leaf']
    s.polygon('EastGateLeaf', shut_pic, B.rect_points(eg['leaf']), B.colour(col['iron']))
    for k in range(1, lh // 8):
        s.polygon('EastGateBar%d' % k, shut_pic, B.rect_points([lx, ly + k * 8, lw, 1]), B.colour(col['stone']))

    s.node('Walls', 'Node2D', '.')
    edge = 8
    for name, r in (('EdgeN', [bx, by - north - edge, bw, edge]), ('EdgeS', [bx, by + bh, bw, edge]),
                    ('EdgeW', [bx - edge, by - north, edge, bh + north]), ('EdgeE', [bx + bw, by - north, edge, bh + north])):
        s.solid(name, 'Walls', r)
    if north:
        # the margin north of the box is the town's wall, as every cell of the box that is no floor is
        s.solid('TownNorth', 'Walls', [bx, by - north, bw, north])
    low, walls = solids(plan)
    for i, r in enumerate(walls):
        s.solid('Town%d' % i, 'Walls', r)
    for i, r in enumerate(low):
        # low: it stops feet, and a shot flies over it (tools/gen_physics.py LOW_LAYER)
        s.solid('Heap%d' % i, 'Walls', r, low=True)

    # the solids of everything that stands: the workshop, the clock tower, the blocks and the board's foot
    s.node('Props', 'Node2D', '.', {'z_index': -5})
    for b in plan['buildings']:
        s.solid(B.pascal(b['id']) + 'Body', 'Props', b['rect'], face=(b.get('height', 24) * B.DENSITY, 'stone'))
    tw = plan['tower']
    s.solid('ClockTowerBody', 'Props', tw['rect'], face=(tw['height'] * B.DENSITY, 'stone'))
    tones = {'iron': (col['iron'], 'stone'), 'stone': (col['stone'], 'stone'), 'timber': (col['plank_dark'], 'timber')}
    for b in plan['blocks']:
        s.solid(B.pascal(b['id']) + 'Body', 'Props', b['rect'], face=(b.get('height', 12) * B.DENSITY, tones[b['kind']][1]))
    bd = plan['station_board']
    s.solid('StationBoardBody', 'Props', bd['foot'], face=((bd['board'][3] + bd['posts']) * B.DENSITY, 'timber'))
    # the east gate's leaf while it is shut
    shut = s.wrap('Props', {'if': eg['if_shut']}, 'If_east_gate')
    s.solid('EastGateBody', shut, eg['leaf'])

    # actors: y-sorted with the player. Every picture that stands up out of the ground (the workshop, the clock
    # tower, the blocks, the station board) is one of them, a Pic_<Name> at its foot, so it sorts with the people
    # by its foot line and a walker behind it is drawn behind it (game/test/test_cogsworth.gd holds this)
    s.node('Actors', 'Node2D', '.', {'y_sort_enabled': 'true'})

    def pic(name, foot):
        """A picture's own node in Actors at its foot line; its polygons are drawn relative to it."""
        s.node('Pic_' + name, 'Node2D', 'Actors', {'position': B.vec(0, B.t(foot))})
        return 'Actors/Pic_' + name, (lambda pts: [[px, py - foot] for px, py in pts])

    for b in plan['buildings']:
        name = B.pascal(b['id'])
        x, y, w, h = b['rect']
        tall = b.get('height', 24)
        at, up = pic(name, y + h)
        s.polygon(name, at, up(I.block_points(b['rect'], tall * B.DENSITY)), B.colour(col['brick']))
        s.polygon(name + 'Roof', at, up([[x - 2, y - tall], [x + w + 2, y - tall], [x + w - 6, y - tall - 12], [x + 6, y - tall - 12]]),
                  B.colour(col['roof']))
        dx, dy = b['door']
        s.polygon(name + 'Door', at, up(B.rect_points([dx - 6, dy - 16, 12, 16])), B.colour(col['plank_dark']))
        for k, wx in enumerate((x + 8, x + w - 20)):
            s.polygon('%sWindow%d' % (name, k), at, up(B.rect_points([wx, y + h - 22, 12, 10])), B.colour(col['window_lit']))
    x, y, w, h = tw['rect']
    tall = tw['height']
    at, up = pic('ClockTower', y + h)
    s.polygon('ClockTower', at, up(I.block_points(tw['rect'], tall * B.DENSITY)), B.colour(col['brick_dark']))
    s.polygon('ClockTowerRoof', at, up([[x - 2, y - tall], [x + w + 2, y - tall], [x + w / 2, y - tall - 14]]), B.colour(col['roof']))
    s.polygon('Belfry', at, up(B.rect_points([x + 8, y - tall + 2, w - 16, 10])), B.colour(col['window_dark']))
    dx, dy = tw['door']
    s.polygon('ClockTowerDoor', at, up(B.rect_points([dx - 5, dy - 14, 10, 14])), B.colour(col['plank_dark']))
    ck = plan['clock']
    cx, cy = ck['at']
    r = ck['r']
    s.polygon('ClockFace', at, up([[cx - r * 0.4, cy - r], [cx + r * 0.4, cy - r], [cx + r, cy - r * 0.4], [cx + r, cy + r * 0.4],
                                   [cx + r * 0.4, cy + r], [cx - r * 0.4, cy + r], [cx - r, cy + r * 0.4], [cx - r, cy - r * 0.4]]),
              B.colour(col['clock_face']))
    # the hands: stopped at ten to four until the porter winds the clock, then going (drawn still at five past twelve)
    for key, cond, minute, hour in (('stopped', {'not_past': [QUEST, 'wind']}, 300, 115),
                                    ('running', {'past': [QUEST, 'wind']}, 30, 2)):
        parent = s.wrap(at, {'if': cond}, 'If_clock_' + key)
        for k, quad in enumerate(hands(cx, cy, r, minute, hour)):
            s.polygon('Hand%d' % k, parent, up(quad), B.colour(col['iron']))
    # the bell back in the belfry once The buried bell is done
    parent = s.wrap(at, {'if': {'done': [SIDE]}}, 'If_bell_hung')
    s.polygon('Bell', parent, up([[x + w / 2 - 3, y - tall + 10], [x + w / 2 + 3, y - tall + 10], [x + w / 2 + 2, y - tall + 4],
                                  [x + w / 2 - 2, y - tall + 4]]), B.colour(col['bronze']))
    for b in plan['blocks']:
        name = B.pascal(b['id'])
        x, y, w, h = b['rect']
        at, up = pic(name, y + h)
        s.polygon(name, at, up(I.block_points(b['rect'], b.get('height', 12) * B.DENSITY)), B.colour(tones[b['kind']][0]))
    # the station's name board on its two posts (as the Foothill Road's siding board), a small solid at their foot
    bx_, by_, bw_, bh_ = bd['board']
    at, up = pic('StationBoard', by_ + bh_ + bd['posts'])
    for k, px in enumerate((bx_ + 2, bx_ + bw_ - 4)):
        s.polygon('StationBoardPost%d' % k, at, up(B.rect_points([px, by_ + bh_, 2, bd['posts']])), B.colour(col['plank_dark']))
    s.polygon('StationBoard', at, up(B.rect_points(bd['board'])), B.colour(col['edge']))
    s.polygon('StationBoardLetters', at, up(B.rect_points([bx_ + 3, by_ + 2, bw_ - 6, 2])), B.colour(col['iron']))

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
        if 'character' in p:
            # drawn from the cast (world/villager.gd), as the Foothill Road's people with a character are (Moss)
            s.node('Body', 'AnimatedSprite2D', path, {'script': 'ExtResource("villager")', 'character': '"%s"' % p['character'],
                                                       'facing_at_rest': '"%s"' % p.get('facing', 'S'), 'work': 'false',
                                                       'centered': 'false', 'offset': 'Vector2(-80, -136)'})
        else:
            # a stand-in figure with its name over it, until the cast draws it (as the Foothill Road's people)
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
    # a camp cleared is told to the zone, so the game saves and the porter who waits on it shows at once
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
        print('cogsworth: up to date' if same else 'cogsworth: stale (python3 game/tools/gen_cogsworth.py)')
        return 0 if same else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w') as f:
        f.write(text)
    print('wrote', os.path.relpath(OUT, GAME))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
