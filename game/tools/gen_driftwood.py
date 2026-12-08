#!/usr/bin/env python3
"""Driftwood's quay and its lighthouse from their plan (docs/vision/regions/driftwood.md).

    python3 game/tools/gen_driftwood.py           # writes game/zones/driftwood/driftwood.tscn
    python3 game/tools/gen_driftwood.py --check   # exit 1 when the scene is not what the plan writes

Reads game/data/plans/driftwood.json (world px) and writes the zone in texels (3 to the px) with the blockout
generator's pieces (tools/gen_blockout.py: its Scene, polygons, solids and Conditionals) and the ice caves' wall
merge and blocks (tools/gen_ice_caves.py), as the halt's generator does: stand-in polygons for the sea, the
hamlet's grass, the harbour road and its paths, the quay face and its steps, the quay, the jetty, the rock and
the boat; solids for every cell that is no floor (low over the water, so shots fly over it: tools/gen_physics.py),
for the two cottages and for the tower; the two cottages and the
lighthouse drawn in Actors, each at its foot line, so they y-sort with the people; the lamp room dark until
`lighthouse_lit` and lit after it, with a still beam lying across the bay (Conditionals); the things to look
at (world/interactable.gd); Velvet (world/villager.gd, from the cast) in her Conditional; the one camp of the
quay (Codex's SliceEnemy in the woodland looks, enemies/creature_dresser.gd); a CampNews; spawns and the door.
No art: the test build tags the zone "unfinished art" (core/test_build.gd).
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_blockout as B  # noqa: E402
import gen_ice_caves as I  # noqa: E402

GAME = B.GAME
PLAN = os.path.join(GAME, 'data', 'plans', 'driftwood.json')
OUT = os.path.join(GAME, 'zones', 'driftwood', 'driftwood.tscn')

EXT = B.EXT + [
    ('slice', 'Script', 'res://enemies/slice_enemy.gd'),
    ('dresser', 'Script', 'res://enemies/creature_dresser.gd'),
    ('news', 'Script', 'res://world/camp_news.gd'),
    ('villager', 'Script', 'res://world/villager.gd'),
]

LIT = {'flags': ['lighthouse_lit']}
DARK = {'not_flags': ['lighthouse_lit']}


def solid_rects(plan):
    """Every box cell that is no floor, merged into rectangles (world px) as tools/gen_ice_caves.py wall_rects
    merges them, in two sets: (water, walls). A cell is water when it lies in one of the plan's `sea` rects."""
    bx, by, bw, bh = plan['box']
    cell = I.CELL
    cols, rows = bw // cell, bh // cell
    floor = [[False] * cols for _ in range(rows)]
    for item in plan['rooms']:
        x, y, w, h = item['rect']
        for r in range(y // cell, (y + h) // cell):
            for c in range(x // cell, (x + w) // cell):
                floor[r][c] = True

    def wet(r, c):
        x, y = c * cell, r * cell
        return any(sx <= x < sx + sw and sy <= y < sy + sh for sx, sy, sw, sh in plan['sea']['rects'])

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

    return (merge(lambda r, c: not floor[r][c] and wet(r, c)), merge(lambda r, c: not floor[r][c] and not wet(r, c)))


def creatures(plan):
    """The camp's creatures in order: (node name, enemy). <Role><n>, numbered along the quay as the plan lists
    them (game/test/test_driftwood.gd reads the names back)."""
    return [('%s%d' % (e['role'].capitalize(), i + 1), e) for i, e in enumerate(plan['camp']['enemies'])]


def build(plan):
    s = B.Scene()
    col = plan['colours']
    bx, by, bw, bh = plan['box']
    s.node('Driftwood', 'Node2D', None, {
        'y_sort_enabled': 'true', 'script': 'ExtResource("zone")', 'zone_id': '"%s"' % plan['id'],
        'bounds': 'Rect2(0, 0, %g, %g)' % (B.t(bw), B.t(bh))})
    rooms = {r['id']: r['rect'] for r in plan['rooms']}

    # the ground: the sea everywhere (past the box's edges too, so the water never stops at a line), the
    # headland and the cliff under the hamlet, then the floors over them
    s.node('Ground', 'Node2D', '.', {'z_index': -10})
    s.polygon('Sea', 'Ground', B.rect_points([bx - 64, by - 64, bw + 128, bh + 128]), B.colour(col['sea']))
    for i, y in enumerate(range(by + 256, by + bh + 64, 24)):
        # deeper water further out, in bands along the grid
        s.polygon('Deep%d' % i, 'Ground', B.rect_points([bx - 64, y, bw + 128, 24]), B.colour(col['sea_deep']))
    s.polygon('Headland', 'Ground', B.rect_points([352, by - 64, bw - 352 + 64, 152 + 64]), B.colour(col['grass']))
    s.polygon('HeadlandCliff', 'Ground', B.rect_points([352, 128, bw - 352 + 64, 24]), B.colour(col['cliff']))
    s.polygon('Hamlet', 'Ground', B.rect_points([bx - 64, by - 64, 352 + 64, 144 + 64]), B.colour(col['grass']))
    s.polygon('CoveRock', 'Ground', B.rect_points([bx - 64, 144, 64 + 16, 104]), B.colour(col['cliff']))
    x, y, w, h = plan['road']['rect']
    s.polygon('Road', 'Ground', B.rect_points([x, by - 64, w, h + 64]), B.colour(col['road']))
    for p in plan['paths']:
        s.polygon('Path_' + p['id'], 'Ground', B.rect_points(p['rect']), B.colour(col['path']))
    # the quay face: a wall 32 px high across the zone, the steps cut through it on the road's line
    s.polygon('Face', 'Ground', B.rect_points([bx - 64, 144, 352 + 64, 32]), B.colour(col['cliff']))
    s.polygon('FaceTop', 'Ground', B.rect_points([bx - 64, 140, 352 + 64, 4]), B.colour(col['cliff_top']))
    sx, sy, sw, sh = rooms['steps']
    s.polygon('Steps', 'Ground', B.rect_points(rooms['steps']), B.colour(col['steps']))
    for i in range(1, sh // 4):
        s.polygon('StepEdge%d' % i, 'Ground', B.rect_points([sx, sy + i * 4, sw, 1]), B.colour(col['cliff']))
    qx, qy, qw, qh = rooms['quay']
    s.polygon('Quay', 'Ground', B.rect_points(rooms['quay']), B.colour(col['quay']))
    s.polygon('QuayEdge', 'Ground', B.rect_points([qx, qy + qh - 3, qw, 3]), B.colour(col['quay_edge']))
    s.polygon('QuayFoam', 'Ground', B.rect_points([qx, qy + qh, qw, 2]), B.colour(col['foam']))
    rx, ry, rw, rh = rooms['rock']
    # the rock: a knoll on the shore, its foot in the sea on the south and east, a few boulders in the surf
    s.polygon('RockFoot', 'Ground', [[rx - 8, ry + 8], [rx + rw + 8, ry], [rx + rw + 16, ry + rh + 8], [rx + 8, ry + rh + 12]],
              B.colour(col['rock']))
    s.polygon('Rock', 'Ground', B.rect_points(rooms['rock']), B.colour(col['rock_top']))
    # where the quay's dressed stone ends and the rock begins
    s.polygon('QuayEnd', 'Ground', B.rect_points([rx, qy, 2, qh]), B.colour(col['quay_edge']))
    for i, (ox, oy, r) in enumerate([(rw + 12, 24, 5), (rw + 4, rh + 10, 4), (24, rh + 14, 3)]):
        s.polygon('Boulder%d' % i, 'Ground', [[rx + ox - r, ry + oy], [rx + ox, ry + oy - r], [rx + ox + r, ry + oy], [rx + ox, ry + oy + r - 1]],
                  B.colour(col['rock']))
    jx, jy, jw, jh = rooms['jetty']
    s.polygon('Jetty', 'Ground', B.rect_points(rooms['jetty']), B.colour(col['plank']))
    for i in range(1, jh // 6):
        s.polygon('JettyBoard%d' % i, 'Ground', B.rect_points([jx, jy + i * 6, jw, 1]), B.colour(col['plank_dark']))
    for i, py in enumerate((jy + 10, jy + jh - 4)):
        for j, px in enumerate((jx - 2, jx + jw)):
            s.polygon('Pile%d%d' % (i, j), 'Ground', B.rect_points([px, py, 2, 4]), B.colour(col['plank_dark']))
    # the ladder at the jetty's end, down to the boat
    s.polygon('Ladder', 'Ground', B.rect_points([jx + jw - 6, jy + jh - 1, 4, 8]), B.colour(col['plank_dark']))
    for i in range(3):
        s.polygon('LadderRung%d' % i, 'Ground', B.rect_points([jx + jw - 6, jy + jh + 1 + i * 2, 4, 1]), B.colour(col['plank']))
    bx_, by_, bw_, bh_ = plan['boat']['rect']
    s.polygon('Boat', 'Ground', [[bx_, by_ + 2], [bx_ + bw_ - 4, by_], [bx_ + bw_, by_ + bh_ / 2], [bx_ + bw_ - 4, by_ + bh_], [bx_, by_ + bh_ - 2]],
              B.colour(col['plank_dark']))
    s.polygon('BoatInside', 'Ground', B.rect_points([bx_ + 3, by_ + 3, bw_ - 9, bh_ - 6]), B.colour(col['plank']))
    s.polygon('BoatLine', 'Ground', B.rect_points([jx + jw, by_ + 4, bx_ - jx - jw, 1]), B.colour(col['quay_edge']))

    s.node('Walls', 'Node2D', '.')
    edge = 8
    for name, r in (('EdgeN', [bx, by - edge, bw, edge]), ('EdgeS', [bx, by + bh, bw, edge]),
                    ('EdgeW', [bx - edge, by, edge, bh]), ('EdgeE', [bx + bw, by, edge, bh])):
        s.solid(name, 'Walls', r)
    water, walls = solid_rects(plan)
    for i, r in enumerate(walls):
        s.solid('Cliff%d' % i, 'Walls', r)
    for i, r in enumerate(water):
        # low: it stops feet, and a shot flies over it (tools/gen_physics.py LOW_LAYER)
        s.solid('Water%d' % i, 'Walls', r, low=True)

    # Props: the solids of the two cottages and the tower, and the light that lies on the bay. Props draws under
    # the people, so nothing that stands up out of the ground is drawn here (game/test/test_driftwood.gd)
    s.node('Props', 'Node2D', '.', {'z_index': -5})
    for b in plan['buildings']:
        s.solid(B.pascal(b['id']) + 'Body', 'Props', b['rect'], face=(b.get('height', 26) * B.DENSITY, 'timber'))
    lh = plan['lighthouse']
    x, y, w, h = lh['rect']
    tall = lh['height']
    # the lamp's two states at the zone, as routes/driftwood.txt reads them (`expect shown Props/If_lamp_...`),
    # with the same conditions as the lamp room's own in Actors/Pic_Lighthouse. Lit, it holds the beam: still (a
    # light that turns would loop), lying across the bay to the south-west, on the water and the quay, so it is
    # drawn under the people who walk through it. Dark, there is no light on the bay and it holds nothing
    s.wrap('Props', {'if': DARK}, 'If_lamp_dark')
    lit = s.wrap('Props', {'if': LIT}, 'If_lamp_lit')
    cx, cy = x + w / 2, y - tall - 7
    s.polygon('Beam', lit, [[cx, cy - 2], [cx - 200, cy + 110], [cx - 150, cy + 150], [cx, cy + 2]], B.colour(col['beam']))
    s.solid('TowerBody', 'Props', lh['rect'], face=(tall * B.DENSITY, 'stone'))

    # actors: y-sorted with the player. Every picture that stands up out of the ground (the keeper's cottage, the
    # net loft, the lighthouse) is one of them, a Pic_<Name> at its foot, so it sorts with the people by its foot
    # line and a walker behind it is drawn behind it (as Cogsworth's, tools/gen_cogsworth.py)
    s.node('Actors', 'Node2D', '.', {'y_sort_enabled': 'true'})

    def pic(name, foot):
        """A picture's own node in Actors at its foot line; its polygons are drawn relative to it."""
        s.node('Pic_' + name, 'Node2D', 'Actors', {'position': B.vec(0, B.t(foot))})
        return 'Actors/Pic_' + name, (lambda pts: [[px, py - foot] for px, py in pts])

    for b in plan['buildings']:
        name = B.pascal(b['id'])
        x, y, w, h = b['rect']
        tall = b.get('height', 26)
        at, up = pic(name, y + h)
        s.polygon(name, at, up(I.block_points(b['rect'], tall * B.DENSITY)), B.colour(col['wall']))
        s.polygon(name + 'Roof', at, up([[x - 2, y - tall], [x + w + 2, y - tall], [x + w - 6, y - tall - 12], [x + 6, y - tall - 12]]),
                  B.colour(col['roof']))
        dx, dy = b['door']
        s.polygon(name + 'Door', at, up(B.rect_points([dx - 5, dy - 12, 10, 12])), B.colour(col['plank_dark']))
        for k, wx in enumerate((x + 10, x + w - 18)):
            s.polygon('%sWindow%d' % (name, k), at, up(B.rect_points([wx, y + h - 18, 8, 7])), B.colour(col['window_dark']))
    x, y, w, h = lh['rect']
    tall = lh['height']
    at, up = pic('Lighthouse', y + h)
    s.polygon('Tower', at, up(I.block_points(lh['rect'], tall * B.DENSITY)), B.colour(col['tower']))
    for k in range(2):
        s.polygon('TowerBand%d' % k, at, up(B.rect_points([x, y - 10 - k * 16, w, 5])), B.colour(col['tower_band']))
    dx, dy = lh['door']
    s.polygon('TowerDoor', at, up(B.rect_points([dx - 5, dy - 12, 10, 12])), B.colour(col['plank_dark']))
    s.polygon('Gallery', at, up(B.rect_points([x - 3, y - tall - 2, w + 6, 3])), B.colour(col['cliff']))
    # the lamp room dark until `lighthouse_lit`, and lit after it
    dark = s.wrap(at, {'if': DARK}, 'If_lamp_dark')
    s.polygon('LampRoom', dark, up(B.rect_points([x + 6, y - tall - 12, w - 12, 10])), B.colour(col['lamp_dark']))
    lit = s.wrap(at, {'if': LIT}, 'If_lamp_lit')
    s.polygon('LampRoom', lit, up(B.rect_points([x + 6, y - tall - 12, w - 12, 10])), B.colour(col['lamp_lit']))
    s.polygon('Cap', at, up([[x + 4, y - tall - 12], [x + w - 4, y - tall - 12], [x + w / 2, y - tall - 20]]), B.colour(col['tower_band']))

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
        s.node('Body', 'AnimatedSprite2D', path, {'script': 'ExtResource("villager")', 'character': '"%s"' % p['character'],
                                                   'facing_at_rest': '"%s"' % p.get('facing', 'S'), 'work': 'false',
                                                   'centered': 'false', 'offset': 'Vector2(-80, -136)'})
        s.node('Post', 'StaticBody2D', path, {'collision_mask': 0})
        s.node('Shape', 'CollisionShape2D', path + '/Post', {'shape': 'SubResource("%s")' % s.circle_shape(5)})
    camp = plan['camp']
    camp_name = B.pascal(camp['id']) + 'Camp'
    s.node(camp_name, 'Node2D', 'Actors', {'y_sort_enabled': 'true', 'script': 'ExtResource("camp")', 'camp_id': '"%s"' % camp['id']})
    s.node('Dresser', 'Node', 'Actors/' + camp_name, {'script': 'ExtResource("dresser")', 'with_den': 'false'})
    for name, e in creatures(plan):
        s.node(name, 'CharacterBody2D', 'Actors/' + camp_name, {
            'position': B.vec(B.t(e['at'][0]), B.t(e['at'][1])), 'script': 'ExtResource("slice")', 'role': '"%s"' % e['role']})
    # a camp cleared is told to the zone, so the game saves and the lamp's prompt shows its "!" at once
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
        print('driftwood: up to date' if same else 'driftwood: stale (python3 game/tools/gen_driftwood.py)')
        return 0 if same else 1
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, 'w') as f:
        f.write(text)
    print('wrote', os.path.relpath(OUT, GAME))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
