"""The scene gate's data half: a Godot zone read from its .tscn (and the base scene it
instances), its pictures, walk mask, kit.json and plan, composed into one picture of the
whole zone, and the logic checks that need to know what each thing is.

  occlusion     a sprite's sort point (its origin, which y-sort compares with the player's
                feet) is not at its drawn feet, so it draws over or under people wrongly
  intersect     two solid things share ground: their footprints overlap (a log run into a trunk)
  crown_cut     a tree stands inside the zone with most of its crown outside it (a bare trunk
                at the edge of the screen)
  reach         a bench, well, door, board or workplace with no walkable stand in front of it,
                or a bench whose front is lawn with no path or worn ground to it
  shadow        a cast shadow painted on the ground with no sprite standing at its head
  rows          the same drawing placed three or more times on one line at even spacing
  wiring        doors to zones or spawns that do not exist, quest events nobody can send,
                speakers with no dialogue, restore sites the plan does not know (an event in a
                quest this build can never start is advice, not a blocker: dormant_quests)
"""
from __future__ import annotations

import glob
import base64
import hashlib
import json
import math
import os
import re
import struct
from dataclasses import dataclass, field

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

from .core import REPO, GAME_H, Finding, regions, slice_box, hsv, keys, lum
from . import construct as C
from . import detail as D

GAME = os.path.join(REPO, 'game')
SOLID = {'broadleaf', 'veteran_tree', 'conifer', 'birch', 'willow', 'log', 'standing_stone', 'boulder', 'stump',
         'bench', 'barrel', 'well', 'trough', 'small_machine', 'crate_stack', 'stall', 'handcart', 'smithy',
         'cottage', 'hut', 'woodpile', 'haystack', 'lamp', 'lantern_post', 'tall_sign', 'sapling', 'young_tree'}
TREES = {'broadleaf', 'veteran_tree', 'conifer', 'birch', 'willow', 'young_tree'}
NEEDS_FRONT = {'bench': 'path', 'well': 'stand', 'trough': 'stand', 'small_machine': 'stand', 'tall_sign': 'stand',
               'stall': 'stand', 'lantern_post': None}


# ------------------------------------------------------------------------------------------
# .tscn parsing (the subset the generators write)
_SEC = re.compile(r'^\[(\w+)(.*)\]\s*$')
_ATTR = re.compile(r'(\w+)=("[^"]*"|\S+)')


def _val(v: str):
    v = v.strip()
    m = re.fullmatch(r'Vector2i?\(([-+\d.eE]+),\s*([-+\d.eE]+)\)', v)
    if m:
        return (float(m.group(1)), float(m.group(2)))
    m = re.match(r'(ExtResource|SubResource)\("([^"]+)"\)', v)
    if m:
        return (m.group(1), m.group(2))
    if v in ('true', 'false'):
        return v == 'true'
    if v.startswith('"') and v.endswith('"'):
        return v[1:-1]
    try:
        return float(v) if '.' in v or 'e' in v else int(v)
    except ValueError:
        return v


def parse_tscn(path: str) -> dict:
    ext, sub, nodes = {}, {}, []
    cur = None
    with open(path) as f:
        lines = f.readlines()
    for line in lines:
        line = line.rstrip('\n')
        m = _SEC.match(line)
        if m:
            kind, rest = m.group(1), m.group(2)
            attrs = {k: _val(v) for k, v in _ATTR.findall(rest)}
            if kind == 'ext_resource':
                ext[str(attrs.get('id'))] = attrs
                cur = None
            elif kind == 'sub_resource':
                cur = dict(attrs)
                sub[str(attrs.get('id'))] = cur
            elif kind == 'node':
                cur = dict(attrs)
                cur['props'] = {}
                nodes.append(cur)
            else:
                cur = None
            continue
        if cur is not None and '=' in line and not line.startswith(' '):
            k, v = line.split('=', 1)
            if 'props' in cur:
                cur['props'][k.strip()] = _val(v)
            else:
                cur[k.strip()] = _val(v)
    return dict(ext=ext, sub=sub, nodes=nodes)


def _block_object_solids(z: 'Zone', zone_id: str) -> None:
    """walk.txt holds the terrain only since 10 Nov (docs/physics.md): a zone's objects get their solids
    from the kit library, written into <zone>_base.tscn as rectangles named s_<object id>. The walk
    mask the detectors read must block at least what the game blocks, so every cell such a rectangle
    touches is blocked here too. Nothing else about the mask or any detector changes."""
    base = os.path.join(GAME, 'zones', zone_id, zone_id + '_base.tscn')
    if z.walk is None or not os.path.exists(base):
        return
    t = parse_tscn(base)
    c = z.walk_cell
    for n in t['nodes']:
        shape = n['props'].get('shape')
        if n.get('type') != 'CollisionShape2D' or not n['name'].startswith('s_') or not isinstance(shape, tuple):
            continue
        size = t['sub'].get(shape[1], {}).get('size')
        if not size:
            continue
        cx, cy = n['props'].get('position', (0, 0))
        x0, y0, x1, y1 = cx - size[0] / 2, cy - size[1] / 2, cx + size[0] / 2, cy + size[1] / 2
        r0, r1 = max(int(math.floor(y0 / c)), 0), min(int(math.ceil(y1 / c)), z.walk.shape[0])
        c0, c1 = max(int(math.floor(x0 / c)), 0), min(int(math.ceil(x1 / c)), z.walk.shape[1])
        z.walk[r0:r1, c0:c1] = False


def res_path(p: str) -> str:
    return os.path.join(GAME, p.replace('res://', ''))


@dataclass
class Sprite:
    name: str
    path: str
    origin: tuple            # global position (the y-sort point) in zone texels
    box: tuple               # drawn box (x0, y0, x1, y1)
    z: int
    ysort: bool
    rgba: np.ndarray
    parent: str
    kind: str = ''
    visible: bool = True
    draw_order: int | None = None  # kit-only scene-order tie; legacy composites keep their X tie


@dataclass
class Zone:
    id: str
    size: tuple
    ground: np.ndarray | None
    sprites: list = field(default_factory=list)
    doors: list = field(default_factory=list)
    spawns: dict = field(default_factory=dict)
    talkers: list = field(default_factory=list)
    camps: list = field(default_factory=list)
    restores: list = field(default_factory=list)
    walk: np.ndarray | None = None
    walk_cell: int = 12
    plan: dict | None = None
    visual_error: str | None = None  # wiring-only intake; never a usable picture/composite


class SceneIntakeError(ValueError):
    """The source cannot supply a faithful scene picture; this is incomplete coverage."""

    def __init__(self, zone: str, reason: str):
        self.zone = zone
        self.reason = reason
        super().__init__(f'{zone}: incomplete scene intake: {reason}')


def _json(path: str):
    with open(path) as f:
        return json.load(f)


def _expanded(tscn: dict, prefix='', out=None, stack=()) -> dict:
    """Resolve scene instances and overrides without losing each resource's source table."""
    out = {} if out is None else out
    for n in tscn['nodes']:
        parent = n.get('parent')
        local = '' if parent is None else n['name'] if parent == '.' else parent + '/' + n['name']
        key = '/'.join(v for v in (prefix, local) if v) or '.'
        inst = n.get('instance')
        if inst:
            if inst[0] != 'ExtResource':
                raise ValueError('unsupported scene instance at ' + key)
            path = res_path(tscn['ext'][inst[1]]['path'])
            if path in stack:
                raise ValueError('cyclic scene instance at ' + key)
            _expanded(parse_tscn(path), '' if key == '.' else key, out, stack + (path,))
        old = out.get(key, {})
        props = dict(old.get('props', {}))
        for k, v in n['props'].items():
            if isinstance(v, tuple) and v[0] == 'ExtResource':
                v = ('ExtResource', tscn['ext'][v[1]]['path'])
            props[k] = v
        out[key] = dict(old, **{k: v for k, v in n.items() if k not in ('props', 'instance')}, props=props)
    return out


def _transform(props: dict) -> np.ndarray:
    if 'transform' in props or props.get('skew', 0) or props.get('top_level', False):
        raise ValueError('unsupported explicit transform, skew or top_level')
    x, y = props.get('position', (0, 0))
    sx, sy = props.get('scale', (1, 1))
    angle = props.get('rotation', math.radians(props.get('rotation_degrees', 0)))
    c, s = math.cos(angle), math.sin(angle)
    return np.array([[c * sx, -s * sy, x], [s * sx, c * sy, y], [0, 0, 1]], float)


def _hidden_logic_layer(n: dict, p: dict | None) -> bool:
    """A TerrainGround's logical Cells/Tiers TileMapLayer saved fully transparent, as the world editor
    writes it (addons/world_editor/operations.gd) and as terrain_ground.gd sets it again in _ready
    (show_cells off, which _kit_ground requires). That self_modulate draws nothing and reaches no
    child, so the composite is unchanged; any other value or node is still refused."""
    if n.get('type') != 'TileMapLayer' or n.get('name') not in ('Cells', 'Tiers') or p is None:
        return False
    if p['node']['props'].get('script') != ('ExtResource', 'res://world/terrain/terrain_ground.gd'):
        return False
    m = re.fullmatch(r'Color\(\s*([-+\d.eE]+)\s*,\s*([-+\d.eE]+)\s*,\s*([-+\d.eE]+)\s*,\s*([-+\d.eE]+)\s*\)',
                     str(n['props'].get('self_modulate', '')))
    return bool(m) and tuple(float(v) for v in m.groups()) == (1.0, 1.0, 1.0, 0.0)


def _kit_nodes(tscn: dict) -> list[dict]:
    flat, out, state = _expanded(tscn), [], {}
    for draw_order, (key, n) in enumerate(flat.items()):
        parent = key.rpartition('/')[0] or '.'
        if key != '.' and parent not in state:
            raise ValueError('missing scene parent at ' + key)
        p = state.get(parent) if key != '.' else None
        props = n['props']
        hidden_logic = _hidden_logic_layer(n, p)
        if any(k in props for k in ('material', 'modulate', 'self_modulate') if not (hidden_logic and k == 'self_modulate')):
            raise ValueError('unsupported inherited material or modulation at ' + key)
        mat = (p['matrix'] if p else np.eye(3)) @ _transform(props)
        pos = tuple(mat[:2, 2])
        visible = (p['visible'] if p else True) and props.get('visible', True) is not False
        parent_ysort = bool(p and p['ysort'])
        sort_origin = pos if parent_ysort else p.get('sort_origin') if p else None
        z = int(props.get('z_index', 0))
        if props.get('z_as_relative', True) and p:
            z += p['z']
        e = dict(node=n, key=key, pos=pos, matrix=mat, parent_ysort=sort_origin is not None,
                 sort_origin=sort_origin, visible=visible, z=z, draw_order=draw_order,
                 ysort=bool(props.get('y_sort_enabled', False)))
        state[key] = e
        out.append(e)
    return out


def _script(e: dict, path: str) -> bool:
    return e['node']['props'].get('script') == ('ExtResource', path)


def _tile_cells(node: dict | None, size: tuple) -> dict:
    """Godot 4 TileMapLayer format 0: uint16 header, then six 16-bit fields per cell."""
    if node is None:
        return {}
    props = node['node']['props']
    if not np.allclose(node['matrix'], np.eye(3)):
        raise ValueError('transformed logical cell layer')
    raw = props.get('tile_map_data', 'PackedByteArray()')
    if raw == 'PackedByteArray()':
        return {}
    m = re.fullmatch(r'PackedByteArray\("([A-Za-z0-9+/=]*)"\)', raw)
    if not m:
        raise ValueError('unsupported tile_map_data representation')
    data = base64.b64decode(m.group(1), validate=True)
    if len(data) < 2 or data[:2] != b'\0\0' or (len(data) - 2) % 12:
        raise ValueError('unsupported TileMapLayer packed format')
    out = {}
    for x, y, source, ax, ay, alt in struct.iter_unpack('<hhHHHH', data[2:]):
        if source != 0 or ay != 0 or alt != 0 or not (0 <= x < size[0] and 0 <= y < size[1]):
            raise ValueError('unsupported logical cell source, alternative or extent')
        if (x, y) in out:
            raise ValueError('duplicate logical cell')
        out[x, y] = ax
    return out


def _bake_hash(plan: dict, lib: dict) -> str:
    """The existing bake.input_hash contract, read-only and without importing painters."""
    root = os.path.dirname(GAME)
    h = hashlib.sha256()
    for source in ('scripts/art/kit/bake.py', 'scripts/art/kit/surface.py',
                   'scripts/art/kit/structures.py', 'scripts/art/native/softground.py',
                   'scripts/art/native/volume.py', 'scripts/art/native/screen.py',
                   'scripts/art/native/softedge.py'):
        with open(os.path.join(root, source), 'rb') as f:
            h.update(f.read())
    keep = {k: plan.get(k) for k in ('legend', 'rows', 'tiers', 'pieces', 'variants', 'spawns', 'decor')}
    h.update(json.dumps(keep, sort_keys=True).encode())
    used = sorted(set(plan['legend'].values()) | {p['piece'] for p in plan.get('pieces', [])} | {'lawn', 'earth_face'})
    for key in used:
        if key in lib:
            h.update(json.dumps(lib[key], sort_keys=True).encode())
    return h.hexdigest()[:16]


def _kit_ground(zone: str, nodes: list[dict]) -> tuple[np.ndarray, dict, dict]:
    grounds = [e for e in nodes if _script(e, 'res://world/terrain/terrain_ground.gd')]
    if len(grounds) != 1:
        raise ValueError('expected exactly one TerrainGround')
    ground = grounds[0]
    props = ground['node']['props']
    if any(k in props for k in ('material', 'modulate', 'self_modulate')):
        raise ValueError('unsupported TerrainGround material or modulation')
    if not ground['visible'] or not np.allclose(ground['matrix'], np.eye(3)) or props.get('show_cells', False):
        raise ValueError('hidden, transformed or debug-overlay TerrainGround is unsupported')
    if any(e['visible'] and e['node'].get('type') == 'Sprite2D' and e['z'] <= ground['z'] for e in nodes):
        raise ValueError('unsupported TerrainGround draw order: ground must be below every visible sprite')
    # Omitted scene properties use the script's defaults, as all three labs do.
    with open(res_path('res://world/terrain/terrain_ground.gd')) as f:
        match = re.search(r'@export var grid_size\s*:=\s*(Vector2i\([^\n]+?\))', f.read())
    if not match:
        raise ValueError('cannot establish TerrainGround grid_size default')
    size = props.get('grid_size', _val(match.group(1)))
    if not isinstance(size, tuple) or len(size) != 2 or any(v <= 0 or int(v) != v for v in size):
        raise ValueError('invalid TerrainGround grid_size')
    size = tuple(map(int, size))
    manifest = _json(os.path.join(GAME, 'kit', 'terrain', 'manifest.json'))
    if manifest.get('cell') != 24:
        raise ValueError('unsupported TerrainGround cell size (expected 24 texels)')
    plan = _json(os.path.join(GAME, 'kit', 'zones', zone + '.json'))
    rows = plan['rows']
    if not plan.get('bake') or plan.get('zone') != zone:
        raise ValueError('zone has no authored baked-ground plan')
    if len(rows) != size[1] or any(len(r) != size[0] for r in rows):
        raise ValueError('stale bake: scene/plan grid extent differs')
    lookup = {e['key']: e for e in nodes}
    cells = _tile_cells(lookup.get(ground['key'] + '/Cells'), size)
    materials = manifest['materials']
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            ax = cells.get((x, y))
            material = materials[ax]['id'] if ax is not None and ax < len(materials) else ''
            if material != plan['legend'].get(ch, ''):
                raise ValueError(f'stale bake: scene/plan material differs at {x},{y}')
    tiers = _tile_cells(lookup.get(ground['key'] + '/Tiers'), size)
    trows = plan.get('tiers') or ['0' * size[0]] * size[1]
    if len(trows) != size[1] or any(len(r) != size[0] for r in trows):
        raise ValueError('invalid plan tier extent')
    if any(tiers.get((x, y), 0) != int(trows[y][x]) for y in range(size[1]) for x in range(size[0])):
        raise ValueError('stale bake: scene/plan tiers differ')
    variants = props.get('variant_rows', 'PackedStringArray()')
    expected = plan.get('variants') or []
    actual = re.fullmatch(r'PackedStringArray\((.*)\)', variants)
    if not actual or json.loads('[' + actual.group(1) + ']') != expected:
        raise ValueError('stale bake: scene/plan surface variants differ')
    index = _json(os.path.join(GAME, 'kit', 'props', 'index.json'))
    placed = [e for e in nodes if _script(e, 'res://world/terrain/kit_piece.gd')]
    planned = {pc['id'].replace('/', '_'): pc for pc in plan.get('pieces', [])}
    if len(planned) != len(plan.get('pieces', [])) or len(placed) != len(planned):
        raise ValueError('stale bake: scene/plan piece inventory differs')
    seen = set()
    for e in placed:
        n, pp = e['node'], e['node']['props']
        pc = planned.get(n['name'])
        if n['name'] in seen or pc is None or pc['piece'] != pp.get('piece_id'):
            raise ValueError('stale bake: scene/plan piece identity differs at ' + e['key'])
        seen.add(n['name'])
        if not np.allclose(e['matrix'][:2, :2], np.eye(2)) or not np.allclose(e['pos'], pc['at']):
            raise ValueError('stale bake: scene/plan piece transform differs at ' + e['key'])
        if pp.get('variant', '') != pc.get('variant', ''):
            raise ValueError('stale bake: scene/plan piece variant differs at ' + e['key'])
        if pp['piece_id'] not in index:
            raise ValueError('piece missing from KitPiece index: ' + pp['piece_id'])
    spawns = {e['node']['name']: e['pos'] for e in nodes
              if e['node'].get('type') == 'Marker2D' and e['key'].startswith('Spawns/')}
    for name, at in (plan.get('spawns') or {}).items():
        if name not in spawns or not np.allclose(spawns[name], at):
            raise ValueError('stale bake: scene/plan spawn differs: ' + name)
    lib = {}
    for path in glob.glob(os.path.join(GAME, 'kit', 'pieces', '*', '*.json')):
        piece = _json(path)
        lib[piece['id']] = piece
    baked = props.get('baked')
    if not baked or baked[0] != 'ExtResource':
        raise ValueError('unbaked TerrainGround; live shader preview is not a source composite')
    path = res_path(baked[1])
    meta = _json(os.path.splitext(path)[0] + '.json')
    if meta.get('zone') != zone or meta.get('hash') != _bake_hash(plan, lib):
        raise ValueError('stale baked-ground input hash')
    with Image.open(path) as img:
        if img.mode != 'RGB':
            raise ValueError('unsupported baked texture mode: producer ground must be opaque RGB')
        rgba = np.asarray(img.convert('RGBA'))
    if rgba.shape[:2] != (size[1] * 24, size[0] * 24):
        raise ValueError('baked texture extent differs from TerrainGround grid_size × 24')
    return rgba, index, {e['key']: e for e in placed}


def _kit_sprite(e: dict, index: dict, pieces: dict) -> Sprite:
    props = e['node']['props']
    texture = props['texture']
    offset = props.get('offset', (0, 0))
    parent = e['key'].rpartition('/')[0]
    piece = pieces.get(parent)
    visible = e['visible']
    if piece and e['node']['name'] == 'Sprite':
        pp = piece['node']['props']
        data = index[pp['piece_id']]
        variant = pp.get('variant', '')
        if variant:
            if variant not in data.get('variants', {}):
                raise ValueError('unknown KitPiece variant at ' + parent + ': ' + variant)
            chosen = data['variants'][variant]
            texture = ('ExtResource', chosen['png'])
            offset = tuple(-v for v in chosen['foot'])
        if data.get('painted', False):
            # TerrainGround.set_ground_baked hides exactly this Sprite, not its siblings.
            visible = False
    if texture[0] != 'ExtResource':
        raise ValueError('unsupported Sprite2D texture at ' + e['key'])
    for k, default in (('region_enabled', False),
                       ('material', None), ('modulate', None), ('self_modulate', None)):
        if props.get(k, default) != default:
            raise ValueError('unsupported Sprite2D ' + k + ' at ' + e['key'])
    path = res_path(texture[1])
    with Image.open(path) as img:
        rgba = np.asarray(img.convert('RGBA'))
    hf, vf, frame = (int(props.get(k, v)) for k, v in (('hframes', 1), ('vframes', 1), ('frame', 0)))
    if hf < 1 or vf < 1 or not (0 <= frame < hf * vf) or rgba.shape[1] % hf or rgba.shape[0] % vf:
        raise ValueError('invalid Sprite2D frame extent at ' + e['key'])
    fw, fh = rgba.shape[1] // hf, rgba.shape[0] // vf
    fx, fy = props.get('frame_coords', (frame % hf, frame // hf))
    if int(fx) != fx or int(fy) != fy or not (0 <= fx < hf and 0 <= fy < vf):
        raise ValueError('invalid Sprite2D frame coordinates at ' + e['key'])
    rgba = rgba[int(fy) * fh:(int(fy) + 1) * fh, int(fx) * fw:(int(fx) + 1) * fw]
    if props.get('flip_h', False):
        rgba = rgba[:, ::-1]
    if props.get('flip_v', False):
        rgba = rgba[::-1]
    h, w = rgba.shape[:2]
    off = np.array(offset, float) - ((w / 2, h / 2) if props.get('centered', True) else (0, 0))
    mat = e['matrix']
    linear = np.rint(mat[:2, :2]).astype(int)
    if not np.allclose(linear, mat[:2, :2]) or any(np.count_nonzero(linear, axis=i).tolist() != [1, 1] for i in (0, 1)):
        raise ValueError('unsupported Sprite2D transform (needs integer axis-aligned scale/quarter-turn): ' + e['key'])
    corners = np.array([[off[0], off[1], 1], [off[0] + w, off[1], 1],
                        [off[0], off[1] + h, 1], [off[0] + w, off[1] + h, 1]]) @ mat.T
    # The project snaps 2D vertices to pixels; unlike Python round, ties round upwards.
    low = np.floor(corners[:, :2].min(0) + 0.5).astype(int)
    high = np.floor(corners[:, :2].max(0) + 0.5).astype(int)
    if linear[0, 0] == 0:
        rgba = rgba.transpose(1, 0, 2)
    if linear[0].sum() < 0:
        rgba = rgba[:, ::-1]
    if linear[1].sum() < 0:
        rgba = rgba[::-1]
    rgba = np.asarray(Image.fromarray(rgba).resize(tuple(high - low), Image.Resampling.NEAREST))
    origin = e['sort_origin'] or e['pos']
    return Sprite(e['node']['name'], os.path.relpath(path, REPO), origin, tuple(low) + tuple(high),
                  e['z'], e['parent_ysort'], rgba, e['key'], C.kind_of(os.path.splitext(os.path.basename(path))[0]),
                  visible, e['draw_order'])


def _walk_nodes(tscn: dict, prefix: str, offset=(0.0, 0.0), ysort_parent=False, hidden=False, out=None, stack=(),
                zbase=None):
    """Global positions for every node, following instanced scenes, with each node's effective
    z: its z_index plus its parents' while z_as_relative holds (Godot's default), as kit scenes
    are read (_kit_nodes). An instanced scene's root takes the instance node's z (zbase)."""
    out = [] if out is None else out
    pos = {'.': offset}
    ys = {'.': ysort_parent}
    vis = {'.': not hidden}
    zs = {'.': zbase or 0}
    for n in tscn['nodes']:
        parent = n.get('parent')
        name = n['name']
        key = '.' if parent is None else (name if parent == '.' else f'{parent}/{name}')
        pkey = '.' if parent in (None, '.') else parent
        p0 = pos.get(pkey, offset)
        lp = n['props'].get('position', (0.0, 0.0))
        g = (p0[0] + lp[0], p0[1] + lp[1]) if parent is not None else offset
        pos[key] = g
        ys[key] = bool(n['props'].get('y_sort_enabled', False))
        vis[key] = vis.get(pkey, True) and n['props'].get('visible', True) is not False
        full = prefix + ('' if key == '.' else key)
        inst = n.get('instance')
        sub = None
        if inst and inst[0] == 'ExtResource':
            path = res_path(tscn['ext'][inst[1]]['path'])
            if path in stack:
                raise ValueError('cyclic scene instance at ' + full)
            sub = parse_tscn(path)
        props = n['props']
        if sub is not None and sub['nodes']:
            props = {**sub['nodes'][0]['props'], **props}   # the instance's overrides over its root's
        if parent is None and zbase is not None:
            zs[key] = zbase
        else:
            zp = zs.get(pkey, 0) if parent is not None else 0
            zs[key] = int(props.get('z_index', 0)) + (zp if props.get('z_as_relative', True) is not False else 0)
        if sub is not None:
            _walk_nodes(sub, full + '/', g, ys.get(pkey, False), not vis[key], out, stack + (path,), zs[key])
        out.append(dict(node=n, key=full, pos=g, parent_ysort=ys.get(pkey, False), visible=vis[key], ext=tscn['ext'],
                        z=zs[key]))
    return out


def _condition(raw) -> dict | None:
    """A quest condition as a scene stores it (door.gd / conditional.gd `only_if`, a JSON text in a Godot
    string, its quotes escaped): the dict, or None when there is none or it cannot be read."""
    if not isinstance(raw, str) or not raw:
        return None
    try:
        cond = json.loads(raw.replace('\\"', '"').replace('\\\\', '\\'))
    except ValueError:
        return None
    return cond if isinstance(cond, dict) else None


def _gates(nodes: list[dict], e: dict) -> list[dict]:
    """Every condition that must hold for node `e` to act: its own `only_if` (door.gd is_open) and the
    `only_if` of each enclosing Conditional (conditional.gd: hidden means switched off)."""
    by_key = {n['key']: n['node']['props'] for n in nodes}
    out, key = [], e['key']
    while key:
        cond = _condition(by_key.get(key, {}).get('only_if'))
        if cond is not None:
            out.append(cond)
        key = key.rpartition('/')[0]
    return out


def _gated_on_built(door: dict, zone: str) -> bool:
    """True when the door can act only while "zone_built:<zone>" holds (core/quests.gd has_flag): one of
    its gates asks for that flag, so in a build without the zone it stays shut and is never refused."""
    return any(ZONE_BUILT + zone in (g.get('flags') or []) for g in door.get('gates', []))


def test_build_zones() -> dict:
    """data/test_build.json's zones, {id: scene path}: the zones a test build adds to the table
    (core/test_build.gd, core/zones.gd add_test_zones). Empty when the file is absent or unreadable."""
    doc = _json_or(os.path.join(GAME, 'data', 'test_build.json'), {})
    zones = doc.get('zones') if isinstance(doc, dict) else None
    return zones if isinstance(zones, dict) else {}


def scene_spawns(res: str) -> set:
    """The spawn names (Marker2D under Spawns) of the scene at `res`, without the rest of scene intake."""
    nodes = _walk_nodes(parse_tscn(res_path(res)), '')
    return {e['node']['name'] for e in nodes if e['node'].get('type') == 'Marker2D' and e['key'].startswith('Spawns/')}


def zone_scene_path(zone_id: str, zones: dict | None = None) -> str:
    """Resolve a review input, without adding kit candidates to the runtime zone table."""
    try:
        zones = _json(os.path.join(GAME, 'data', 'zones.json')) if zones is None else zones
        if not isinstance(zones, dict):
            raise ValueError('zone registry must be an object')
        if zone_id in zones:
            if not isinstance(zones[zone_id], str) or not zones[zone_id]:
                raise ValueError('registered scene path must be a nonempty string')
            return res_path(zones[zone_id])
        if not isinstance(zone_id, str) or not re.fullmatch(r'[A-Za-z0-9_-]+', zone_id):
            raise ValueError('kit zone id must be a single path component')
        plan = _json(os.path.join(GAME, 'kit', 'zones', zone_id + '.json'))
        if (not isinstance(plan, dict) or plan.get('zone') != zone_id or
                not isinstance(plan.get('rows'), list) or not plan['rows'] or
                not isinstance(plan.get('legend'), dict) or not plan['legend']):
            raise ValueError('kit plan must name its zone and contain rows and a legend')
        path = os.path.join(GAME, 'zones', zone_id, zone_id + '.tscn')
        if not os.path.isfile(path):
            raise ValueError('kit scene is missing: ' + path)
        return path
    except (ValueError, KeyError, TypeError, OSError) as err:
        raise SceneIntakeError(zone_id, str(err)) from err


def load_zone(zone_id: str, stage: str | None = None, *, zones: dict | None = None) -> Zone:
    path = zone_scene_path(zone_id, zones)
    try:
        tscn = parse_tscn(path)
        nodes = _walk_nodes(tscn, '')
    except (ValueError, KeyError, TypeError, OSError, IndexError, RecursionError) as err:
        raise SceneIntakeError(zone_id, str(err)) from err
    z = Zone(zone_id, (0, 0), None)
    kit = any(e['node']['props'].get('script', (None,))[0] == 'ExtResource' and
              e['ext'].get(e['node']['props']['script'][1], {}).get('path') ==
              'res://world/terrain/terrain_ground.gd' for e in nodes)
    index, pieces = {}, {}
    if kit:
        try:
            nodes = _kit_nodes(tscn)
            z.ground, index, pieces = _kit_ground(zone_id, nodes)
            z.size = (z.ground.shape[1], z.ground.shape[0])
        except (ValueError, KeyError, TypeError, OSError, IndexError) as err:
            raise SceneIntakeError(zone_id, str(err)) from err
    for e in nodes:
        n, props = e['node'], e['node']['props']
        t = n.get('type')
        if t == 'Sprite2D' and 'texture' in props:
            if kit:
                try:
                    z.sprites.append(_kit_sprite(e, index, pieces))
                except (ValueError, KeyError, TypeError, OSError, IndexError) as err:
                    raise SceneIntakeError(zone_id, str(err)) from err
                continue
            tex = props['texture']
            if tex[0] != 'ExtResource':
                continue
            p = res_path(e['ext'][tex[1]]['path'])
            if not os.path.exists(p):
                continue
            rgba = np.asarray(Image.open(p).convert('RGBA'))
            off = props.get('offset', (0.0, 0.0))
            centered = props.get('centered', True)
            x0 = e['pos'][0] + off[0] - (rgba.shape[1] / 2 if centered else 0)
            y0 = e['pos'][1] + off[1] - (rgba.shape[0] / 2 if centered else 0)
            sp = Sprite(n['name'], os.path.relpath(p, REPO), e['pos'], (x0, y0, x0 + rgba.shape[1], y0 + rgba.shape[0]),
                        e['z'], e['parent_ysort'], rgba, e['key'],
                        C.kind_of(os.path.splitext(os.path.basename(p))[0]), e['visible'])
            if n['name'] == 'Ground' or (sp.z < 0 and rgba.shape[0] > 500):
                if z.ground is None or rgba.shape[0] * rgba.shape[1] > z.ground.shape[0] * z.ground.shape[1]:
                    z.ground = rgba
                    z.size = (rgba.shape[1], rgba.shape[0])
                continue
            z.sprites.append(sp)
        elif t == 'Marker2D' and '/Spawns/' in '/' + e['key'] + '/' or (t == 'Marker2D' and e['key'].startswith('Spawns')):
            z.spawns[n['name']] = e['pos']
        if 'target_zone' in props:
            z.doors.append(dict(name=n['name'], zone=props['target_zone'], spawn=props.get('target_spawn', 'start'),
                                pos=e['pos'], key=e['key'], gates=_gates(nodes, e)))
        if 'speaker_id' in props:
            z.talkers.append(dict(speaker=props['speaker_id'], pos=e['pos'], key=e['key']))
        if 'camp_id' in props:
            z.camps.append(props['camp_id'])
        for k in ('restore_id', 'site_id'):
            if k in props:
                z.restores.append(props[k])
    wt = os.path.join(GAME, 'zones', zone_id, 'walk.txt')
    if os.path.exists(wt):
        rows = [l.rstrip('\n') for l in open(wt) if l.strip()]
        z.walk = np.array([[c != '#' for c in r] for r in rows], bool)
        if z.size[0]:
            z.walk_cell = int(round(z.size[0] / z.walk.shape[1]))
        _block_object_solids(z, zone_id)
    pp = os.path.join(GAME, 'data', 'plans', zone_id + '.json')
    if os.path.exists(pp):
        z.plan = json.load(open(pp))
    if not z.size[0] or not z.size[1] or z.ground is None:
        raise SceneIntakeError(zone_id, 'no supported ground picture; no empty composite is produced')
    return z


def load_wiring_zone(zone_id: str, zones: dict | None = None) -> Zone:
    """Keep visual intake strict; only missing ground/plan may fall back to static wiring.

    Instance roots and descendant overrides use the existing strict expanded node reader, not
    _walk_nodes (which does not retain instance-root property overrides). This does not read a
    picture or establish visual/bake coverage. Every other visual intake error is still refused.
    """
    try:
        return load_zone(zone_id, zones=zones)
    except SceneIntakeError as err:
        cause = err.__cause__
        missing_plan = (isinstance(cause, FileNotFoundError) and
                        os.path.normpath(cause.filename or '') ==
                        os.path.normpath(os.path.join(GAME, 'kit', 'zones', zone_id + '.json')))
        if not missing_plan and err.reason not in (
                'zone has no authored baked-ground plan',
                'no supported ground picture; no empty composite is produced'):
            raise
        visual_error = str(err)
    try:
        tscn = parse_tscn(zone_scene_path(zone_id, zones))
        roots = [n for n in tscn['nodes'] if n.get('parent') is None]
        if (len(roots) != 1 or tscn['nodes'][0] is not roots[0] or
                not isinstance(roots[0].get('name'), str) or not roots[0]['name'] or
                roots[0]['name'] in ('.', '..') or '/' in roots[0]['name'] or
                not (isinstance(roots[0].get('type'), str) and
                     re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]*', roots[0]['type']) or roots[0].get('instance'))):
            raise ValueError('missing or invalid scene root')
        # The barrow shard and the trial marks are unshaded polygon leaves. Their local
        # light mode has no effect on wiring. Only this private static parse can omit it.
        parents = {n.get('parent') for n in tscn['nodes']}
        for node in tscn['nodes']:
            props = node['props']
            if (node.get('type') != 'Polygon2D' or not node.get('parent') or 'instance' in node or
                    set(props) != {'material', 'color', 'polygon'}):
                continue
            key = '/'.join(v for v in (node['parent'], node['name']) if v != '.')
            ref = props['material']
            if key not in parents and isinstance(ref, tuple) and ref[0] == 'SubResource' and (
                    tscn['sub'].get(ref[1]) == dict(type='CanvasItemMaterial', id=ref[1], light_mode=1)):
                del props['material']
        nodes = _kit_nodes(tscn)
        if (not nodes or nodes[0]['key'] != '.' or
                not isinstance(nodes[0]['node'].get('type'), str) or
                not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]*', nodes[0]['node']['type'])):
            raise ValueError('no valid expanded scene root')
        z = Zone(zone_id, (0, 0), None, visual_error=visual_error)
        for e in nodes:
            n, props = e['node'], e['node']['props']
            for k in ('target_zone', 'target_spawn', 'speaker_id', 'camp_id', 'restore_id', 'site_id'):
                if k in props and (not isinstance(props[k], str) or not re.fullmatch(r'[A-Za-z0-9_-]+', props[k])):
                    raise ValueError('unsupported wiring id ' + k + ' at ' + e['key'])
            if 'only_if' in props and props['only_if'] != '' and _condition(props['only_if']) is None:
                raise ValueError('unsupported wiring condition at ' + e['key'])
            if n.get('type') == 'Marker2D' and '/Spawns/' in '/' + e['key'] + '/':
                z.spawns[n['name']] = e['pos']
            if 'target_zone' in props:
                z.doors.append(dict(name=n['name'], zone=props['target_zone'], spawn=props.get('target_spawn', 'start'),
                                    pos=e['pos'], key=e['key'], gates=_gates(nodes, e)))
            if 'speaker_id' in props:
                z.talkers.append(dict(speaker=props['speaker_id'], pos=e['pos'], key=e['key']))
            if 'camp_id' in props:
                z.camps.append(props['camp_id'])
            z.restores += [props[k] for k in ('restore_id', 'site_id') if k in props]
        return z
    except (ValueError, KeyError, TypeError, OSError, IndexError, RecursionError) as err:
        raise SceneIntakeError(zone_id, 'wiring not covered: ' + str(err)) from err


def composite(z: Zone, actors: bool = False) -> np.ndarray:
    """The whole zone in one picture: ground, then sprites by z and y-sort (origin y)."""
    W, H = z.size
    if W <= 0 or H <= 0 or z.ground is None or z.ground.shape[:2] != (H, W):
        raise SceneIntakeError(z.id, 'missing ground or invalid composite extent')
    out = np.zeros((H, W, 3), float)
    if z.ground is not None:
        out[:] = z.ground[..., :3]
    order = sorted([s for s in z.sprites if s.visible and (actors or not s.parent.startswith('Actors'))],
                   key=_draw_key)
    for s in order:
        x0, y0 = int(round(s.box[0])), int(round(s.box[1]))
        h, w = s.rgba.shape[:2]
        sx0, sy0 = max(0, -x0), max(0, -y0)
        dx0, dy0 = max(0, x0), max(0, y0)
        dx1, dy1 = min(W, x0 + w), min(H, y0 + h)
        if dx1 <= dx0 or dy1 <= dy0:
            continue
        src = s.rgba[sy0:sy0 + dy1 - dy0, sx0:sx0 + dx1 - dx0].astype(float)
        a = src[..., 3:4] / 255.0
        out[dy0:dy1, dx0:dx1] = out[dy0:dy1, dx0:dx1] * (1 - a) + src[..., :3] * a
    return np.dstack([out.astype(np.uint8), np.full((H, W), 255, np.uint8)])


def sprite_mask(s: Sprite, size):
    W, H = size
    m = np.zeros((H, W), bool)
    x0, y0 = int(round(s.box[0])), int(round(s.box[1]))
    a = s.rgba[..., 3] > 128
    h, w = a.shape
    sx0, sy0 = max(0, -x0), max(0, -y0)
    dx0, dy0 = max(0, x0), max(0, y0)
    dx1, dy1 = min(W, x0 + w), min(H, y0 + h)
    if dx1 > dx0 and dy1 > dy0:
        m[dy0:dy1, dx0:dx1] = a[sy0:sy0 + dy1 - dy0, sx0:sx0 + dx1 - dx0]
    return m


# ------------------------------------------------------------------------------------------
def check_occlusion(z: Zone, H=GAME_H) -> list[Finding]:
    fs = []
    for s in z.sprites:
        if not s.ysort or s.parent.startswith('Actors') or 'damage' in s.path or 'fx' in s.path:
            continue
        if s.z < 0:
            # drawn on a layer under the people (a ground piece: a fall's foam and its loop, a
            # footbridge, at z_index -5 by kit_zone.gd): never sorted against them, so its y-sort point
            # cannot put anyone wrongly in front or behind (woodland review, round 7: the fall's loop
            # strip reaches 20 px past its foot onto the pool)
            continue
        a = s.rgba[..., 3] > 128
        if not a.any():
            continue
        ys = np.nonzero(a.any(1))[0]
        bottom = s.box[1] + ys.max() + 1
        gap = s.origin[1] - bottom
        if abs(gap) > 0.25 * H:
            fs.append(Finding('logic.occlusion', 'fault', tuple(int(v) for v in s.box),
                              f'{s.name} ({s.kind}): its y-sort point is {gap:+.0f} px from its drawn feet, so people '
                              f'{"behind it draw over it" if gap < 0 else "in front of it draw under it"}',
                              'put the node origin on the foot line (the bottom of the footprint, where it meets the '
                              'ground), or split overhanging parts into their own sorted sprite',
                              score=float(gap), threshold=0.25 * H, subject=s.name))
    return fs


def _draw_key(s: Sprite):
    """The order composite() draws in, as Godot does: z, then the y-sort point, then the scene."""
    return (s.z, s.origin[1] if s.ysort else -1e9, s.draw_order if s.draw_order is not None else s.origin[0])


def check_ground_layer(z: Zone, H=GAME_H) -> list[Finding]:
    """Ground-layer sprites (z_index below 0: a fall's loop and foam, a bridge deck, a floor plate)
    are never sorted against people (check_occlusion skips them), so where two of them overlap they
    must sort sensibly among themselves (woodland water review, round 8, L8-1): on one z the one
    drawn later, over the other, does not stand behind it, its drawn feet more than a quarter of a
    character above the other's. Two parts of one piece (one y-sort point) keep their scene order,
    and two states of one thing are never shown together."""
    fs = []
    g = [s for s in z.sprites if s.z < 0 and s.visible and not s.parent.startswith('Actors')]
    ms = {id(s): sprite_mask(s, z.size) for s in g}
    feet = {}
    for s in g:
        rows = np.nonzero(ms[id(s)].any(1))[0]
        feet[id(s)] = int(rows.max()) + 1 if len(rows) else None
    for i, a in enumerate(g):
        for b in g[i + 1:]:
            if a.z != b.z or feet[id(a)] is None or feet[id(b)] is None or _alternates(a, b):
                continue
            if a.ysort == b.ysort and tuple(a.origin) == tuple(b.origin):
                continue
            if a.box[2] <= b.box[0] or b.box[2] <= a.box[0] or a.box[3] <= b.box[1] or b.box[3] <= a.box[1]:
                continue
            n = int((ms[id(a)] & ms[id(b)]).sum())
            if n < 0.004 * H * H:
                continue
            under, top = sorted((a, b), key=_draw_key)
            lift = feet[id(under)] - feet[id(top)]
            if lift > 0.25 * H:
                x0, y0 = int(min(a.box[0], b.box[0])), int(min(a.box[1], b.box[1]))
                x1, y1 = int(max(a.box[2], b.box[2])), int(max(a.box[3], b.box[3]))
                fs.append(Finding('logic.ground_order', 'fault', (x0, y0, x1, y1),
                                  f'{top.name} ({top.kind}) draws over {under.name} ({under.kind}) on the ground layer '
                                  f'(z {top.z}), though its feet are {lift} px behind; they overlap by {n} px',
                                  'put each y-sort point on its piece\'s foot line so the nearer piece sorts in front, '
                                  'or give the one meant to lie under a lower z_index',
                                  score=float(lift), threshold=0.25 * H, subject=f'{top.name} x {under.name}'))
    return fs


def footprint(s: Sprite, size, H=GAME_H):
    """The ground a solid thing stands on: the lowest 0.12 H of its drawn pixels, column by
    column (a trunk's base, a log's underside, a bench's feet)."""
    m = sprite_mask(s, size)
    if not m.any():
        return m
    out = np.zeros_like(m)
    cols = np.nonzero(m.any(0))[0]
    band = max(3, int(0.12 * H))
    bottoms = {}
    for x in cols:
        ys = np.nonzero(m[:, x])[0]
        bottoms[x] = ys.max()
    gb = max(bottoms.values())
    for x, b in bottoms.items():
        if gb - b <= band:            # columns that reach the ground line (not the crown's overhang)
            out[max(0, b - band + 1):b + 1, x] = m[max(0, b - band + 1):b + 1, x]
    return out


def check_intersect(z: Zone, H=GAME_H) -> list[Finding]:
    fs = []
    sol = [s for s in z.sprites if s.kind in SOLID and s.visible and not s.parent.startswith('Actors')]
    fps = {id(s): footprint(s, z.size, H) for s in sol}
    for i, a in enumerate(sol):
        for b in sol[i + 1:]:
            if a.box[2] < b.box[0] or b.box[2] < a.box[0] or a.box[3] < b.box[1] or b.box[3] < a.box[1]:
                continue
            if _alternates(a, b):
                continue
            ov = fps[id(a)] & fps[id(b)]
            n = int(ov.sum())
            if n >= 0.006 * H * H:
                ys, xs = np.nonzero(ov)
                box = (int(min(a.box[0], b.box[0])), int(min(a.box[1], b.box[1])),
                       int(max(a.box[2], b.box[2])), int(max(a.box[3], b.box[3])))
                box = (int(xs.min()) - 20, int(ys.min()) - 40, int(xs.max()) + 20, int(ys.max()) + 10)
                fs.append(Finding('logic.intersect', 'fault', box,
                                  f'{a.name} ({a.kind}) and {b.name} ({b.kind}) stand in the same ground: their footprints '
                                  f'overlap by {n} px, so one is drawn through the other',
                                  'move one clear of the other (a log lies beside a trunk or ends against its root flare, '
                                  'never through it), or draw them as one piece that meets on purpose',
                                  score=float(n), threshold=0.006 * H * H, subject=f'{a.name} x {b.name}'))
    return fs


def _alternates(a: Sprite, b: Sprite) -> bool:
    """Two states of one thing (broken and restored, lit and dark, a damage overlay): never
    shown together, or meant to overlap."""
    if 'damage' in a.path or 'damage' in b.path or 'rubble' in a.path or 'rubble' in b.path:
        return True
    pa = [p for p in a.parent.split('/') if p.startswith('If_')]
    pb = [p for p in b.parent.split('/') if p.startswith('If_')]
    if (pa or pb) and pa != pb:
        return True
    return a.kind == b.kind and abs(a.origin[0] - b.origin[0]) < 4 and abs(a.origin[1] - b.origin[1]) < 4


def check_crowns(z: Zone, H=GAME_H) -> list[Finding]:
    fs = []
    W, Hh = z.size
    for s in z.sprites:
        if s.kind not in TREES or not s.visible:
            continue
        a = s.rgba[..., 3] > 128
        fam = D.family_map(s.rgba[..., :3])
        crown = a & (fam == 1)
        if crown.sum() < 0.2 * H * H:
            continue
        ys, xs = np.nonzero(crown)
        gx, gy = xs + s.box[0], ys + s.box[1]
        inside = ((gx >= 0) & (gx < W) & (gy >= 0) & (gy < Hh)).mean()
        foot_in = 0 <= s.origin[0] < W and 0 <= s.origin[1] < Hh
        if foot_in and inside < 0.7:
            fs.append(Finding('logic.crown_cut', 'fault', (max(0, int(s.box[0])), max(0, int(s.box[1])),
                                                           min(W, int(s.box[2])), min(Hh, int(s.box[3]))),
                              f'{s.name} ({s.kind}): the trunk stands in the zone but {1 - inside:.0%} of its crown is '
                              'outside it, so the screen edge shows a bare trunk',
                              'move the tree in until its crown is on screen, or move it out so the edge shows only '
                              'crown (a forest edge two or three trees deep, art-faults rule 13)',
                              score=float(inside), threshold=0.7, subject=s.name))
    return fs


def path_mask(img: np.ndarray, H=GAME_H) -> np.ndarray:
    """Paths, worn ground and paving in a ground picture: dirt and stone families in large
    connected fields."""
    fam = D.family_map(img[..., :3])
    m = np.isin(fam, (3, 5, 6, 7))
    h, s, v = hsv(img[..., :3])
    m &= ~((fam == 7) & (s > 0.5))          # not yellow grass tips
    m = ndi.binary_closing(m, structure=np.ones((3, 3)), iterations=2)
    lab, regs = regions(m, min_area=int(0.5 * H * H))
    out = np.zeros_like(m)
    for lid, sl, a in regs:
        out[sl] |= lab[sl] == lid
    return out


def check_reach(z: Zone, H=GAME_H) -> list[Finding]:
    fs = []
    if z.ground is None:
        return fs
    paths = path_mask(z.ground, H)
    reach = None
    if z.walk is not None and z.spawns:
        start = z.spawns.get('start') or next(iter(z.spawns.values()))
        c = z.walk_cell
        lab, n = ndi.label(z.walk)
        sy, sx = int(start[1] // c), int(start[0] // c)
        if 0 <= sy < lab.shape[0] and 0 <= sx < lab.shape[1] and lab[sy, sx]:
            reach = lab == lab[sy, sx]
    for s in z.sprites:
        need = NEEDS_FRONT.get(s.kind, 'skip')
        if need == 'skip' or need is None or not s.visible or s.parent.startswith('Actors'):
            continue
        a = s.rgba[..., 3] > 128
        if not a.any():
            continue
        ys, xs = np.nonzero(a)
        fx0, fx1 = int(s.box[0] + xs.min()), int(s.box[0] + xs.max() + 1)
        fy = int(s.box[1] + ys.max() + 1)
        depth = int(0.3 * H)
        apron = (max(0, fx0), min(z.size[1], fy + 2), min(z.size[0], fx1), min(z.size[1], fy + 2 + depth))
        if apron[3] <= apron[1] or apron[2] <= apron[0]:
            continue
        if reach is not None:
            c = z.walk_cell
            cells = reach[apron[1] // c:(apron[3] - 1) // c + 1, apron[0] // c:(apron[2] - 1) // c + 1]
            if cells.size and not cells.any():
                fs.append(Finding('logic.reach', 'blocker', apron,
                                  f'{s.name} ({s.kind}): no walkable stand in front of it that the player can reach from '
                                  'the zone start', 'open its apron in the walk mask and connect it to the paths '
                                  '(world-rules.md 6.6)', score=0.0, threshold=1.0, subject=s.name))
                continue
        if need == 'path':
            share = paths[apron[1]:apron[3], apron[0]:apron[2]].mean()
            if share < 0.3:
                fs.append(Finding('logic.reach', 'fault', apron,
                                  f'{s.name} ({s.kind}): its front is open lawn ({share:.0%} path or worn ground): no path '
                                  'leads to it and nobody has worn the grass where people sit',
                                  'lead a worn branch from the nearest path to the bench front, with a small apron of bare '
                                  'ground under the seat (the pilot golden does this), or face it onto the path',
                                  score=float(share), threshold=0.3, subject=s.name))
    return fs


def check_shadows(z: Zone, H=GAME_H) -> list[Finding]:
    """Painted cast shadows on the ground picture (which holds no sprites) must start at the
    foot of a sprite: a lawn-hued blob two ramp steps down with no sprite foot at its head
    (its north-west half) is a shadow without a caster."""
    if z.ground is None:
        return []
    g = z.ground[..., :3]
    k = keys(g, 32)
    vals, cnt = np.unique(k, return_counts=True)
    top = vals[np.argmax(cnt)]
    h, s, v = hsv(g)
    lm = k == top
    lh, lv = float(np.median(h[lm])), float(np.median(v[lm]))
    dh = np.abs(((h - lh) + 180) % 360 - 180)
    ratio = v / max(lv, 1e-3)
    cand = (ratio >= 0.45) & (ratio <= 0.8) & (dh <= 40) & (s >= 0.15)
    cand = ndi.binary_closing(cand, structure=np.ones((3, 3)), iterations=2)
    # a wall's own top (a vault's cut-away dark, a coping in shade) is not a shadow on the ground
    if z.plan and z.plan.get('walls') and z.plan.get('box'):
        d = z.size[0] / float(z.plan['box'][2])
        for w in z.plan['walls']:
            x, y, ww, hh = (int(round(v * d)) for v in w['rect'])
            cand[max(0, y):y + hh, max(0, x):x + ww] = False
    # what the player sees of it: not hidden under a sprite
    cover = np.zeros(cand.shape, bool)
    feet = np.zeros(cand.shape, bool)
    for sp in z.sprites:
        if not sp.visible:
            continue
        cover |= sprite_mask(sp, z.size)
        feet |= footprint(sp, z.size, H)
    vis = cand & ~cover
    rr = max(2, int(0.1 * H))
    disk = np.hypot(*np.mgrid[-rr:rr + 1, -rr:rr + 1]) <= rr
    vis = ndi.binary_opening(vis, structure=disk)
    dist = ndi.distance_transform_edt(~feet)
    lab, regs = regions(vis, min_area=int(0.35 * H * H))
    fs = []
    for lid, sl, area in regs:
        comp = lab == lid
        x0, y0, x1, y1 = slice_box(sl)
        bw, bh = x1 - x0, y1 - y0
        if area / max(1, bw * bh) < 0.4 or bw > 4 * H:
            continue          # forest-floor shade bands, not a cast shadow
        far = float((dist[comp] > 0.6 * H).mean())
        if far > 0.5:
            fs.append(Finding('logic.shadow_orphan', 'fault', (x0, y0, x1, y1),
                              f'a cast shadow {bw} x {bh} px lies in the open with nothing over it: {far:.0%} of it is '
                              f'more than 0.6 H from any foot, so it reads as a blob with no caster',
                              'a cast shadow joins the foot of what casts it and sits under it (a crown\'s shadow under '
                              'the crown, round the trunk base), thrown only a little east and down; move it under its '
                              'tree, shrink it to the caster, or remove it (eastward-edges.md 7)',
                              score=far, threshold=0.5, subject='shadow'))
    return fs


LIGHT_SOURCES = ('torch', 'brazier', 'lamp', 'lantern', 'candle', 'fire', 'hearth', 'forge', 'window', 'skylight')
POOL_RISE = 35.0          # L units: a pool stands this far over the ground's median (blurred at 0.2 H)
POOL_MIN = 0.25           # H^2
POOL_REACH = 1.4          # H: the pool's brightest point lies this near a source


def light_sources(z: Zone) -> list[tuple]:
    """Where light comes from: every visible sprite named as a light (torch, brazier, lamp, window,
    ...) at its foot, and the plan's skylight and stair hatch (zone texels)."""
    pts = []
    for sp in z.sprites:
        if sp.visible and any(k in (sp.name + ' ' + sp.path).lower() for k in LIGHT_SOURCES):
            pts.append((float(sp.origin[0]), float(sp.origin[1])))
    if z.plan and z.plan.get('box'):
        d = z.size[0] / float(z.plan['box'][2])
        sk = z.plan.get('skylight')
        if sk:
            pts.append((sk['at'][0] * d, sk['at'][1] * d))
        st = z.plan.get('stair')
        if st:
            x, y, w, h = st['rect']
            pts.append(((x + w) * d, (y + h / 2) * d))
    return pts


def check_light_sources(z: Zone, H=GAME_H) -> list[Finding]:
    """A pool of light painted on a dark ground (an interior, a night street) needs its source: a
    torch, brazier, lamp or window over it, or the opening it falls through. A bright patch at least
    POOL_RISE over the ground's median and POOL_MIN large, with no source within POOL_REACH of its
    brightest point, is a light from nowhere (Claude A's review of the Undercroft, 26 Oct)."""
    if z.ground is None:
        return []
    L = lum(z.ground[..., :3])
    floor = np.ones(L.shape, bool)
    if z.plan and z.plan.get('walls') and z.plan.get('box'):
        d = z.size[0] / float(z.plan['box'][2])
        for w in z.plan['walls']:
            x, y, ww, hh = (int(round(v * d)) for v in w['rect'])
            floor[max(0, y):y + hh, max(0, x):x + ww] = False
    if np.median(L[floor]) >= 90:
        return []                      # a daylit ground: its light is the sun's
    bl = ndi.gaussian_filter(L, 0.2 * H)
    pool = floor & (bl >= np.median(bl[floor]) + POOL_RISE)
    lab, regs = regions(pool, min_area=int(POOL_MIN * H * H))
    src = light_sources(z)
    fs = []
    for lid, sl, area in regs:
        comp = lab == lid
        yy, xx = np.nonzero(comp)
        k = int(np.argmax(bl[comp]))
        px, py = float(xx[k]), float(yy[k])
        near = min((np.hypot(px - sx, py - sy) for sx, sy in src), default=1e9)
        if near > POOL_REACH * H:
            fs.append(Finding('logic.light_source', 'fault', slice_box(sl),
                              f'a pool of light {area / (H * H):.1f} H^2 with no source: the nearest torch, lamp or '
                              f'opening is {near / H:.1f} H from its brightest point',
                              'hang a torch or brazier on the wall over the pool (or make it the skylight\'s pool with '
                              'its beam), or take the pool away; light never comes from nowhere (art-style.md)',
                              score=near / H, threshold=POOL_REACH, subject='light'))
    return fs


def check_rows(z: Zone, H=GAME_H) -> list[Finding]:
    """The same drawing three or more times on one line at even spacing."""
    fs = []
    by = {}
    for s in z.sprites:
        if s.parent.startswith('Actors') or not s.visible or s.kind in ('fence',):
            continue
        sig = (s.rgba.shape, hash(s.rgba.tobytes()))
        by.setdefault(sig, []).append(s)
    for sig, ss in by.items():
        if len(ss) < 3:
            continue
        for axis in (0, 1):
            ss2 = sorted(ss, key=lambda s: s.origin[axis])
            for i in range(len(ss2) - 2):
                trio = ss2[i:i + 3]
                other = [t.origin[1 - axis] for t in trio]
                d = np.diff([t.origin[axis] for t in trio])
                if max(other) - min(other) <= 0.1 * H and d.min() > 0 and d.max() - d.min() <= 0.15 * H and d.max() < 3 * H:
                    box = (int(min(t.box[0] for t in trio)), int(min(t.box[1] for t in trio)),
                           int(max(t.box[2] for t in trio)), int(max(t.box[3] for t in trio)))
                    fs.append(Finding('logic.prop_row', 'fault', box,
                                      f'the same drawing ({trio[0].kind}) placed {len(trio)} times on one line at even '
                                      f'spacing: {", ".join(t.name for t in trio)}',
                                      'vary the drawings (a sibling, flipped, a different size or state) and break the line '
                                      'unless people set them out so (world-rules.md 6.7)',
                                      score=3.0, threshold=3, subject=trio[0].kind))
                    break
    from .core import merge_findings
    return merge_findings(fs, 0.3)


# Flags the game sets from code for any id (so a start condition on one may hold): camp.gd:73/82
# "camp_cleared:<camp>", zones.gd:100 "visited:<zone>", game.gd:257 "seen:<card>", raids.gd:197/206
# "<raid>_announced" / "<raid>_postponed".
CODE_FLAG_PREFIXES = ('camp_cleared:', 'visited:', 'seen:')
CODE_FLAG_SUFFIXES = ('_announced', '_postponed')
ZONE_BUILT = 'zone_built:'        # core/quests.gd has_flag: holds while the zone is in data/zones.json
QUEST_REFS = ('done', 'active', 'started')     # core/quests.gd check(): each needs that quest started
PLACEHOLDER_BOX = (0, 0, 1, 1)    # a wiring finding about the build, not a place in a zone
_TEXT_EXT = ('.gd', '.json', '.tscn', '.tres', '.cfg')


def _quoted_in(arg: str, texts) -> bool:
    return any(f'"{arg}"' in t for t in texts)


def _game_text(cache: dict, with_dialogue: bool) -> str:
    """Every text file under game/ but data/quests/, test/ and .godot/ (and, unless `with_dialogue`,
    data/dialogue/), joined. A file that cannot be read is replaced by a marker that matches anything."""
    key = 'all' if with_dialogue else 'setters'
    if key not in cache:
        skip = {os.path.join(GAME, 'data', 'quests'), os.path.join(GAME, 'test'), os.path.join(GAME, '.godot')}
        if not with_dialogue:
            skip.add(os.path.join(GAME, 'data', 'dialogue'))
        texts, blind = [], False
        for root, dirs, files in os.walk(GAME):
            dirs[:] = sorted(d for d in dirs if os.path.join(root, d) not in skip)
            for f in sorted(files):
                if f.endswith(_TEXT_EXT):
                    try:
                        with open(os.path.join(root, f), encoding='utf-8', errors='replace') as h:
                            texts.append(h.read())
                    except OSError:
                        blind = True
        cache[key] = (None if blind else '\n'.join(texts))
    return cache[key]


def _content(cache: dict) -> dict:
    """The camps, restore sites and zones that exist as structured data anywhere in game/, registered
    or not (content that is written and waiting for its zone):

      camp      camp_id values in any scene under zones/ and kit/, "camp"/"camp_id" keys in plans
                (data/plans) and kit zone plans (kit/zones), data/camps.json's camps and room ids;
      restore   restore_id / site_id values in those scenes, "restore"/"restore_id"/"site_id" keys and
                `restores[].id` in those plans, and every raid's reward offers.id (data/raids);
      zone      a scene file in game/zones/<id>/, kit/zones/<id>.json or data/plans/<id>.json.

    Prose and comments do not count. A file that cannot be read adds nothing (undecided: startable)."""
    if 'content' in cache:
        return cache['content']
    out = dict(camp=set(), restore=set(), zone=set())
    for root in (os.path.join(GAME, 'zones'), os.path.join(GAME, 'kit')):
        for path in glob.glob(os.path.join(root, '**', '*.tscn'), recursive=True):
            try:
                with open(path, encoding='utf-8', errors='replace') as h:
                    text = h.read()
            except OSError:
                continue
            out['camp'] |= set(re.findall(r'^camp_id\s*=\s*"([^"]+)"', text, re.M))
            out['restore'] |= set(re.findall(r'^(?:restore_id|site_id)\s*=\s*"([^"]+)"', text, re.M))

    def keys(o, plan_restores=False):
        if isinstance(o, dict):
            for k, v in o.items():
                if isinstance(v, str) and k in ('camp', 'camp_id'):
                    out['camp'].add(v)
                elif isinstance(v, str) and k in ('restore', 'restore_id', 'site_id'):
                    out['restore'].add(v)
                elif k == 'restores' and isinstance(v, list):
                    out['restore'] |= {r['id'] for r in v if isinstance(r, dict) and isinstance(r.get('id'), str)}
                keys(v)
        elif isinstance(o, list):
            for x in o:
                keys(x)

    plans = glob.glob(os.path.join(GAME, 'data', 'plans', '*.json')) + glob.glob(os.path.join(GAME, 'kit', 'zones', '*.json'))
    for path in plans:
        keys(_json_or(path, None))
        out['zone'].add(os.path.basename(path)[:-5])
    camps = _json_or(os.path.join(GAME, 'data', 'camps.json'), {})
    for cid, entry in (camps.items() if isinstance(camps, dict) else []):
        if isinstance(entry, dict):
            out['camp'].add(cid)
            out['camp'] |= {r['id'] for r in entry.get('rooms', []) if isinstance(r, dict) and isinstance(r.get('id'), str)}
    for path in glob.glob(os.path.join(GAME, 'data', 'raids', '*.json')):
        raid = _json_or(path, {})
        offer = (raid.get('reward') or {}).get('offers') if isinstance(raid, dict) else None
        if isinstance(offer, dict) and isinstance(offer.get('id'), str):
            out['restore'].add(offer['id'])
    zdir = os.path.join(GAME, 'zones')
    if os.path.isdir(zdir):
        out['zone'] |= {d for d in os.listdir(zdir)
                        if any(os.path.isfile(p) for p in glob.glob(os.path.join(zdir, d, '*.tscn')))}
    cache['content'] = out
    return out


def _flag_set_outside_quests(flag: str, cache: dict) -> bool:
    """True when something other than a quest file may set `flag`: a code path that sets flags of its
    kind, or the literal anywhere under game/ outside data/quests/, data/dialogue/ (dialogue.gd only
    reads conditions) and test/. Conservative: a mention that only reads the flag still counts."""
    if flag.startswith(CODE_FLAG_PREFIXES) or flag.endswith(CODE_FLAG_SUFFIXES):
        return True
    text = _game_text(cache, with_dialogue=False)
    return text is None or flag in text


def quest_refs(q: dict) -> list:
    """(where, quest id, key) for every quest a quest's conditions name (start `if`, step `if`/`done_if`)."""
    conds = [('start', (q.get('start') or {}).get('if'))]
    for st in q.get('steps', []):
        conds += [(f'step {st.get("id", "?")}', st.get('if')), (f'step {st.get("id", "?")}', st.get('done_if'))]
    out = []
    for where, cond in conds:
        if not isinstance(cond, dict):
            continue
        for k in QUEST_REFS + ('not_started',):
            out += [(where, r, k) for r in cond.get(k, []) if isinstance(r, str)]
        for k in ('step', 'past', 'not_past'):
            if isinstance(cond.get(k), list) and cond[k]:
                out.append((where, cond[k][0], k))
    return out


@dataclass
class EventSources:
    """What can send each quest event in this build (core/quests.gd's notify callers)."""
    zones: dict                   # data/zones.json: enter:<zone> (zones.gd:103), zone_built:<zone>
    speakers: set                 # talk:<speaker>: placed speaker_ids (interactable.gd, rest_spot.gd) and
                                  # restore_<id> for every restore site (restore_site.gd:15-16)
    camps: set                    # camp:<id>: placed camp_ids and their room camps (camp.gd:70-74, data/camps.json)
    restores: set                 # restore:<id>: placed restore sites and raid offers (raids.gd:356-370,
                                  # raid_night.gd:438-452)
    dialogue: set                 # speakers with a dialogue entry
    unreadable_texts: list | None = None   # the text of zones that cannot be read; None: some of it is unreadable

    def sends(self, ev: str) -> bool:
        kind, _, arg = ev.partition(':')
        if kind == 'talk':
            return arg in self.speakers
        if kind == 'camp':
            return arg in self.camps
        if kind == 'restore':
            return arg in self.restores
        if kind == 'enter':
            return arg in self.zones
        return True

    def maybe_in_unreadable(self, ev: str) -> bool:
        kind, _, arg = ev.partition(':')
        if kind not in ('talk', 'camp', 'restore') or self.unreadable_texts is None:
            return kind in ('talk', 'camp', 'restore')
        names = [arg] + ([arg[len('restore_'):]] if kind == 'talk' and arg.startswith('restore_') else [])
        return any(_quoted_in(n, self.unreadable_texts) for n in names)


def dormant_quests(quests: dict, src: EventSources, cache: dict | None = None) -> dict:
    """{quest id: why it cannot start in this build} for every quest the game can never start,
    mirroring core/quests.gd: a quest starts only in notify() (quests.gd:226-231), when its start
    `on` event arrives and its start `if` holds (check(), quests.gd:149-186). So it is dormant when

      - its start event can never be sent (EventSources.sends) and what it waits for is real content:
        a talk to a speaker with a dialogue entry, or a camp, restore site or zone that exists as
        structured data in some zone's files, registered or not (_content). Any other name is a typo,
        and the quest stays startable (its events stay blockers);
      - its start condition asks for "zone_built:<zone>", the zone is not in data/zones.json
        (has_flag, quests.gd:145-150) and the zone has a scene or plan (_content; not a typo);
      - its start condition needs another quest done, active or started (done/active/started, and the
        quest named by step/past) and that quest is dormant (a quest that does not exist is a fault of
        its own, quest_refs, never a reason);
      - its start condition needs a flag that nothing outside the quest files may set and that only
        dormant quests set (step set_flags, rewards flags, next_visit_flags; at least one).

    Anything this cannot decide counts as startable: no start event, an unknown event kind, an event
    whose name appears in a zone that cannot be read, any other condition (glint, restores, not_*)."""
    cache = {} if cache is None else cache

    def waiting(kind, arg):
        if kind == 'talk':
            return arg in src.dialogue
        return arg in _content(cache)['zone' if kind in ('enter', 'zone') else kind]

    setters = {}
    for qid, q in quests.items():
        fl = list(q.get('next_visit_flags', [])) + list((q.get('rewards') or {}).get('flags', []))
        for s in q.get('steps', []):
            fl += list(s.get('set_flags', []))
        for f in fl:
            setters.setdefault(f, set()).add(qid)
    why = {}
    for qid, q in quests.items():
        start = q.get('start') or {}
        reasons = []
        ev = start.get('on')
        if ev and not src.sends(ev) and not src.maybe_in_unreadable(ev):
            kind, _, arg = ev.partition(':')
            if waiting(kind, arg):
                reasons.append(f'it starts on "{ev}" and no zone in this build '
                               + (f'has {arg} in data/zones.json' if kind == 'enter' else f'places a {kind} "{arg}"'))
        for f in (start.get('if') or {}).get('flags', []):
            z = f[len(ZONE_BUILT):]
            if f.startswith(ZONE_BUILT) and z not in src.zones and waiting('zone', z):
                reasons.append(f'its start needs "{f}" and {z} is not in data/zones.json')
        if reasons:
            why[qid] = '; '.join(reasons)
    # chains: iterate until nothing more becomes dormant (the least set the game can start)
    changed = True
    while changed:
        changed = False
        for qid, q in quests.items():
            if qid in why:
                continue
            cond = (q.get('start') or {}).get('if') or {}
            refs = [r for k in QUEST_REFS for r in cond.get(k, [])]
            for k in ('step', 'past'):
                if isinstance(cond.get(k), list) and cond[k]:
                    refs.append(cond[k][0])
            reason = next((f'its start needs quest {r}, which cannot start ({why[r]})' for r in refs if r in why), None)
            if reason is None:
                for f in cond.get('flags', []):
                    if f.startswith(ZONE_BUILT) or _flag_set_outside_quests(f, cache):
                        continue
                    by = setters.get(f, set())
                    if by and all(s in why for s in by):
                        reason = f'its start needs flag "{f}", set only by {", ".join(sorted(by))}, which cannot start'
                        break
            if reason:
                why[qid] = reason
                changed = True
    return why


def _zone_texts(zones: dict, zid: str) -> tuple[list, bool]:
    """The text of a zone that cannot be read: its folder, the scenes it instances (followed), its kit
    plan and its plan. The flag is True when a file of it could not be opened."""
    texts, blind, seen = [], False, set()
    todo = glob.glob(os.path.join(os.path.dirname(res_path(str(zones[zid]))), '**', '*'), recursive=True)
    todo += [os.path.join(GAME, 'kit', 'zones', zid + '.json'), os.path.join(GAME, 'data', 'plans', zid + '.json')]
    while todo:
        path = os.path.normpath(todo.pop())
        if path in seen or not os.path.isfile(path) or not path.endswith(('.tscn', '.json', '.tres')):
            continue
        seen.add(path)
        try:
            with open(path, encoding='utf-8', errors='replace') as h:
                text = h.read()
        except OSError:
            blind = True              # a file nobody can read might place anything
            continue
        texts.append(text)
        todo += [res_path(m) for m in re.findall(r'path="(res://[^"]+\.(?:tscn|tres))"', text)]
    return texts, blind


def _json_or(path: str, default):
    try:
        with open(path) as h:
            return json.load(h)
    except (OSError, ValueError):
        return default


def event_sources(zones: dict, loaded: dict, unreadable: dict, dialogue: dict) -> EventSources:
    camps = {c for z in loaded.values() for c in z.camps}
    rooms = _json_or(os.path.join(GAME, 'data', 'camps.json'), {})
    for cid, entry in (rooms.items() if isinstance(rooms, dict) else []):
        if cid in camps and isinstance(entry, dict):
            camps |= {r['id'] for r in entry.get('rooms', []) if isinstance(r, dict) and r.get('id')}
    restores = {r for z in loaded.values() for r in z.restores}
    for p in sorted(glob.glob(os.path.join(GAME, 'data', 'raids', '*.json'))):
        raid = _json_or(p, {})
        offer = (raid.get('reward') or {}).get('offers') if isinstance(raid, dict) else None
        if isinstance(offer, dict) and offer.get('id') and (not raid.get('zone') or raid['zone'] in zones):
            restores.add(str(offer['id']))
    speakers = {t['speaker'] for z in loaded.values() for t in z.talkers} | {'restore_' + r for r in restores}
    texts, blind = [], False
    for zid in unreadable:
        t, b = _zone_texts(zones, zid)
        texts += t
        blind = blind or b
    return EventSources(zones, speakers, camps, restores, set(dialogue), None if blind else texts)


def _test_raid_events(listed, loaded, quests, dialogue):
    """The two called nights in test_build.json. Credit only their own quest steps.

    RaidNight instantiates the caller while show_if holds. The talk advances the
    quest before Raids.call_raid checks the next step. Only win sends reward.notify.
    Do not turn the shared bell into a permanent speaker or a raid into a placed camp.
    """
    if not listed:
        return set(), {}

    def has_waves(raid):
        waves = raid.get('waves')
        return (isinstance(waves, list) and waves and
                all(isinstance(w, dict) and isinstance(w.get('creatures'), list) and w['creatures'] for w in waves))

    available = {}
    for path in sorted(glob.glob(os.path.join(GAME, 'data', 'raids', '*.json'))):
        base = _json_or(path, {})
        if (isinstance(base, dict) and isinstance(base.get('id'), str) and not base.get('like') and not base.get('after')
                and isinstance(base.get('zone'), str) and base['zone'] in loaded and has_waves(base)
                and isinstance(base.get('reward'), dict) and isinstance(base['reward'].get('flags'), list)
                and base['reward']['flags']):
            available[base['id']] = base['zone']
    pending, rejected, events = {}, {}, set()
    for rid, path in sorted(listed.items()):
        if rid in available:  # shipping definitions take precedence
            continue
        try:
            if not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]*', rid) or path != f'res://data/test_raids/{rid}.json':
                raise ValueError('unsupported raid registration')
            raid = _json(res_path(path))
            zone = loaded[raid['zone']]
            if (raid['id'] != rid or not has_waves(raid) or not isinstance(raid['after'], str)
                    or available.get(raid['like']) != raid['zone']):
                raise ValueError('missing raid, waves or base in this zone')
            call = raid['call']
            speaker, at = call['speaker'], call['at']
            qid, siege = call['if']['step']
            quest = quests[qid]
            start = quest['start']
            if (quest.get('id') != qid or not isinstance(start['if']['flags'], list)
                    or f'raid_built:{rid}' not in start['if']['flags']
                    or not any(start['on'] == 'talk:' + t['speaker'] and t['speaker'] in dialogue for t in zone.talkers)
                    or raid.get('only_while') not in (None, {'active': [qid]})):
                raise ValueError('missing quest, actor or matching start conditions')
            steps = quest['steps']
            i = next(i for i, step in enumerate(steps) if step['id'] == siege)
            if i == 0:
                raise ValueError('missing preceding bell step')
            ring, win = steps[i - 1], steps[i]
            talk, camp, flag = 'talk:' + speaker, 'camp:' + rid, 'camp_cleared:' + rid
            if (call['if'] != {'step': [qid, siege]} or call['on'] != talk or ring['on'] != talk
                    or speaker not in dialogue or speaker not in zone.restores or not isinstance(at, list)
                    or len(at) != 2 or not all(type(n) in (int, float) and math.isfinite(n) for n in at)
                    or not all({'restored': [speaker], 'step': [qid, s]} in call['show_if'] for s in (ring['id'], siege))):
                raise ValueError('missing bell caller, restore site or matching steps')
            if (win['on'] != camp or win['done_if'] != {'flags': [flag]}
                    or raid['reward']['flags'] != [flag] or raid['reward']['notify'] != [camp]):
                raise ValueError('missing win flag or notification')
            pending[rid] = (raid, {(qid, ring['id'], talk), (qid, siege, camp)})
        except (KeyError, TypeError, OSError, ValueError, StopIteration) as err:
            rejected[rid] = str(err) or 'missing quest step'
    # A later raid may sort before its predecessor. Missing or cyclic chains stay uncovered.
    while pending:
        ready = [rid for rid, (raid, _) in pending.items() if available.get(raid['after']) == raid['zone']]
        if not ready:
            rejected.update(dict.fromkeys(pending, 'unverified preceding raid'))
            break
        for rid in ready:
            raid, sources = pending.pop(rid)
            available[rid] = raid['zone']
            events.update(sources)
    return events, rejected


def check_wiring(zone_ids=None, *, build: str = 'release') -> list[Finding]:
    """Static wiring in an explicit build: release by default, test adds test_build.json.

    Release diagnostics may identify test-only sources, but those never satisfy release events
    or make a release quest startable. No picture or gameplay coverage is implied.
    """
    if build not in ('release', 'test'):
        raise ValueError('wiring build must be release or test')
    zones = _json(os.path.join(GAME, 'data', 'zones.json'))
    if not isinstance(zones, dict):
        raise SceneIntakeError(build, 'wiring not covered: zone registry must be an object')
    test_error = None
    try:
        path = os.path.join(GAME, 'data', 'test_build.json')
        if build == 'test' and not os.path.isfile(path):
            raise ValueError('test-build zone registry is missing')
        doc = _json(path) if os.path.isfile(path) else {}
        testing = doc.get('zones', {}) if isinstance(doc, dict) else None
        if not isinstance(testing, dict):
            raise ValueError('test-build zone registry must be an object')
        test_raids = doc.get('raids', {})
        if not isinstance(test_raids, dict):
            raise ValueError('test-build raid registry must be an object')
    except (ValueError, TypeError, OSError) as err:
        if build == 'test':
            raise SceneIntakeError(build, 'wiring not covered: ' + str(err)) from err
        testing, test_raids, test_error = {}, {}, str(err)
    # A conservative source-only counterpart of add_test_zones: release entries win, and
    # only native-valid ASCII ids with existing, statically readable scene resources qualify.
    # Other registrations remain NOT COVERED, never members of the event-source registry.
    listed, testing, rejected_testing = testing, {}, {}
    for zid, resource in listed.items():
        if zid in zones:
            continue
        if not isinstance(zid, str) or not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]*', zid):
            rejected_testing[zid] = 'unsupported test-build zone identifier'
        elif (not isinstance(resource, str) or not resource.startswith('res://') or
              not resource.endswith('.tscn') or not os.path.isfile(res_path(resource))):
            rejected_testing[zid] = 'no existing static scene resource'
        else:
            testing[zid] = resource
    test_zones = {**testing, **zones}
    if build == 'test':
        zones = test_zones
    # One unreadable zone must not abort the review of another. A zone under review is still refused
    # (its intake error is raised); any other zone that cannot be read is left out of the cross-zone
    # data, named in a finding, and a door into it is a blocker because its spawn cannot be verified.
    loaded, unreadable = {}, {}
    for zid in zones:
        try:
            loaded[zid] = load_wiring_zone(zid, zones)
        except SceneIntakeError as err:
            if zone_ids is None or zid in zone_ids:
                raise
            unreadable[zid] = err
    # Read test-only sources for truthful release diagnostics, not release event satisfaction.
    test_loaded, test_unreadable = {}, {}
    if build == 'release':
        for zid in testing:
            if zid in zones:
                continue
            try:
                test_loaded[zid] = load_wiring_zone(zid, test_zones)
            except SceneIntakeError as err:
                test_unreadable[zid] = err
    # Review an explicitly requested kit candidate's own doors/spawns/speakers, but keep it out
    # of runtime event sources: being reviewable does not make an unregistered zone reachable.
    reviewed = dict(loaded)
    for zid in zone_ids or ():
        if zid not in zones:
            if zid in test_unreadable:
                raise test_unreadable[zid]
            reviewed[zid] = test_loaded[zid] if zid in test_loaded else load_wiring_zone(zid)
    dialogue = {}
    for p in glob.glob(os.path.join(GAME, 'data', 'dialogue', '*.json')):
        dialogue.update(_json(p))
    fs = []
    if test_error is not None:
        fs.append(Finding('logic.wiring', 'polish', PLACEHOLDER_BOX,
                          'test-build wiring not covered: ' + test_error,
                          'fix data/test_build.json before reviewing that build', subject='test-build',
                          extra=dict(wiring_covered=build != 'test')))
    for zid, reason in sorted(rejected_testing.items()):
        fs.append(Finding('logic.wiring', 'polish', PLACEHOLDER_BOX,
                          f'test-build registration {zid}: wiring not covered ({reason}); no zone or event source is credited',
                          'supply a native-valid zone id and an existing supported scene resource', subject=zid,
                          extra=dict(wiring_covered=build != 'test')))
    for zid, z in reviewed.items():
        if zone_ids and zid not in zone_ids:
            continue
        if 'start' not in z.spawns:
            fs.append(Finding('logic.wiring', 'blocker', PLACEHOLDER_BOX, f'{zid}: no spawn named start',
                              'add a Marker2D "start" under Spawns', subject=zid))
        for d in z.doors:
            x, y = d['pos']
            box = (int(x) - 20, int(y) - 20, int(x) + 20, int(y) + 20)
            if d['zone'] not in zones and d['zone'] in testing and _gated_on_built(d, d['zone']):
                # a door to a zone of the test build (data/test_build.json) that waits for that zone to be
                # built: shut in this build, open only in the test build, so its spawn is checked there
                try:
                    there = scene_spawns(testing[d['zone']])
                except (ValueError, KeyError, TypeError, OSError, IndexError, RecursionError) as err:
                    fs.append(Finding('logic.wiring', 'blocker', box,
                                      f'{zid}: door {d["name"]} leads to the test build\'s {d["zone"]}, which cannot be '
                                      f'read, so spawn "{d["spawn"]}" cannot be verified ({err})',
                                      f'fix {testing[d["zone"]]} or its entry in data/test_build.json', subject=d['name']))
                    continue
                if d['spawn'] not in there:
                    fs.append(Finding('logic.wiring', 'blocker', box,
                                      f'{zid}: door {d["name"]} sends the player to spawn "{d["spawn"]}" in the test '
                                      f'build\'s {d["zone"]}, which has no such marker',
                                      f'add Spawns/{d["spawn"]} in {d["zone"]} or fix target_spawn', subject=d['name']))
            elif d['zone'] not in zones:
                fs.append(Finding('logic.wiring', 'polish', box,
                                  f'{zid}: door {d["name"]} leads to "{d["zone"]}", which is not in data/zones.json (the door '
                                  'is refused at runtime)', 'add the zone, or mark the door as waiting for its act in the '
                                  'plan and show a closed gate', subject=d['name']))
            elif d['zone'] in unreadable:
                fs.append(Finding('logic.wiring', 'blocker', box,
                                  f'{zid}: door {d["name"]} leads to {d["zone"]}, which cannot be read, so spawn '
                                  f'"{d["spawn"]}" cannot be verified ({unreadable[d["zone"]]})',
                                  f'make {d["zone"]} pass scene intake (review it on its own)', subject=d['name']))
            elif d['spawn'] not in loaded[d['zone']].spawns:
                fs.append(Finding('logic.wiring', 'blocker', box,
                                  f'{zid}: door {d["name"]} sends the player to spawn "{d["spawn"]}" in {d["zone"]}, which '
                                  'has no such marker', f'add Spawns/{d["spawn"]} in {d["zone"]} or fix target_spawn',
                                  subject=d['name']))
        for t in z.talkers:
            if t['speaker'] not in dialogue:
                x, y = t['pos']
                fs.append(Finding('logic.wiring', 'fault', (int(x) - 20, int(y) - 40, int(x) + 20, int(y) + 10),
                                  f'{zid}: {t["key"]} speaks as "{t["speaker"]}", who has no dialogue entry',
                                  'add the speaker to data/dialogue/*.json', subject=t['speaker']))
    quests = {}
    for p in sorted(glob.glob(os.path.join(GAME, 'data', 'quests', '*.json'))):
        # Quests.add_def requires id and steps. Dropping even an unrelated file
        # could make its missing event sources disappear from a complete report.
        try:
            q = _json(p)
            if not isinstance(q, dict):
                raise ValueError('quest must be an object')
            if not isinstance(q.get('id'), str) or not q['id'].strip():
                raise ValueError('quest needs a nonempty string id')
            if q['id'] in quests:
                raise ValueError('duplicate quest id ' + q['id'])
            if not isinstance(q.get('steps'), list) or not all(isinstance(s, dict) for s in q['steps']):
                raise ValueError('quest needs an array of step objects')
            if not isinstance(q.get('start', {}), dict):
                raise ValueError('quest start must be an object')
        except (OSError, ValueError) as err:
            raise SceneIntakeError(build, f'wiring not covered: {os.path.relpath(p, GAME)}: {err}') from err
        quests[q['id']] = q
    # Even an existing test scene can fail intake: do not verify enter:<id> or zone_built:<id>
    # from registry membership when that test registration has no readable wiring source.
    def sources_for(registry, readable, failures):
        src = event_sources(registry, readable, {zid: err for zid, err in failures.items() if zid in registry}, dialogue)
        if any(zid not in registry for zid in failures):
            src.unreadable_texts = None  # excluded registrations cannot establish dormancy from absent text
        return src

    source_zones = {zid: path for zid, path in zones.items() if zid not in testing or zid in loaded}
    src = sources_for(source_zones, loaded, unreadable)
    verified_test_zones = {**{zid: path for zid, path in testing.items() if zid in test_loaded}, **source_zones}
    test_src = (sources_for(verified_test_zones, {**test_loaded, **loaded}, {**test_unreadable, **unreadable})
                if build == 'release' and testing else None)
    raid_events, rejected_raids = _test_raid_events(test_raids, {**test_loaded, **loaded}, quests, dialogue)
    for rid, reason in sorted(rejected_raids.items()):
        fs.append(Finding('logic.wiring', 'polish', PLACEHOLDER_BOX,
                          f'test-build raid {rid}: wiring not covered ({reason})',
                          'check the registered raid, caller and quest steps', subject=rid,
                          extra=dict(wiring_covered=build != 'test')))
    # Quests this build can never start (core/quests.gd): their unsendable events cannot leave a player
    # stuck, so they are advice; in a quest that can start they stay blockers.
    dormant = dormant_quests(quests, src)
    for qid, q in quests.items():
        for where, ref, key in quest_refs(q):
            if ref not in quests:
                # state() of an unknown id is "none" (quests.gd:90-91): not_started / not_past always hold
                holds = ('always holds' if key in ('not_started', 'not_past') else 'can never hold')
                fs.append(Finding('logic.wiring', 'fault', PLACEHOLDER_BOX,
                                  f'quest {qid}: its {where} condition names quest "{ref}" ({key}), which does not '
                                  f'exist, so the condition {holds} as written', 'fix the quest id', subject=qid))
        events = [(None, q.get('start', {}).get('on'))] + [(s.get('id'), s.get('on')) for s in q.get('steps', [])]
        seen = set()
        for step, ev in events:
            called = (qid, step, ev) in raid_events
            if build == 'test' and called:
                continue
            if not ev or ev in seen:
                continue                  # the same event twice in one quest is one finding
            seen.add(ev)
            if src.sends(ev):
                continue
            kind, _, arg = ev.partition(':')
            if called or (test_src is not None and test_src.sends(ev)):
                msg = (f'quest {qid}: event "{ev}" has a source only in the test build; no {kind} "{arg}" '
                       'is available in this release build')
            elif (kind in ('talk', 'camp', 'restore') and
                  (unreadable or test_unreadable or rejected_testing or test_error) or
                  kind == 'enter' and (arg in rejected_testing or arg in test_unreadable or
                                       arg in testing and arg in unreadable)):
                msg = (f'quest {qid}: source of event "{ev}" could not be verified; wiring not covered in '
                       + ', '.join(sorted(set(unreadable) | set(test_unreadable) | set(rejected_testing)))
                       + (' (test-build registry unreadable)' if test_error else ''))
            else:
                msg = f'quest {qid}: event "{ev}" can never be sent (no {kind} "{arg}" in any zone in this {build} build)'
            if qid in dormant:
                fs.append(Finding('logic.wiring', 'polish', PLACEHOLDER_BOX,
                                  msg + f'; the quest cannot start in this build, so no player meets it: '
                                  f'{dormant[qid]}', 'place the speaker, camp, zone or restore site before the '
                                  'quest can start, or fix the event name', subject=qid,
                                  extra=dict(dormant=dormant[qid])))
            else:
                fs.append(Finding('logic.wiring', 'blocker', PLACEHOLDER_BOX, msg,
                                  'place the speaker, camp, zone or restore site, or fix the event name',
                                  subject=qid))
    for zid, err in sorted(unreadable.items()):
        fs.append(Finding('logic.wiring', 'polish', PLACEHOLDER_BOX,
                          f'cross-zone wiring not covered: left out {zid}, which cannot be read ({err}); its doors, speakers, camps '
                          'and restore sites were not counted', f'review {zid} on its own: it is refused until its '
                          'scene intake passes', subject=zid))
    for zid, err in sorted(test_unreadable.items()):
        fs.append(Finding('logic.wiring', 'polish', PLACEHOLDER_BOX,
                          f'test-build wiring not covered for {zid} ({err}); no event source is credited',
                          f'fix {zid} before reviewing the test build', subject=zid))
    for zid, z in sorted({**test_loaded, **reviewed}.items()):
        if z.visual_error is not None:
            scope = 'test-only' if build == 'release' and zid in test_loaded else build
            fs.append(Finding('logic.wiring', 'polish', PLACEHOLDER_BOX,
                              f'{zid}: {scope} static wiring only; visual/bake checks not covered ({z.visual_error})',
                              'supply supported ground and pass ordinary visual scene intake separately', subject=zid,
                              extra=dict(build=scope, coverage='static-wiring-only', visual_covered=False)))
    return fs


GRID_CELL = 8.0          # world px: the soft grid's cell (eastward-edges.md 1.1)
GRID_CLUTTER = ('damage', 'smoke', 'fire', 'glow', 'rubble', 'debris', 'shadow', 'fx', 'boards', 'mushroom',
                'fern', 'flower', 'tuft', 'leaf')


def check_grid(z: Zone, H=GAME_H, tol: float = 0.5) -> list[Finding]:
    """logic.off_grid: every structure and prop stands on the soft grid (Matt, 26 Oct 10:42:
    "following the soft grid should also make world design and placement easier"; the board note
    to-all-grid-placement-1026). A sprite's foot (its y-sort origin) lies on a half-cell column (x a
    multiple of 4 world px) and a cell row (y a multiple of 8), within `tol` world px; clutter
    (rubble, debris, smoke and fire, damage overlays and shadows, low plants) may sit anywhere."""
    d = 3.0
    if z.plan and z.plan.get('box') and z.size[0]:
        d = z.size[0] / float(z.plan['box'][2])
    elif z.size[0]:
        d = 3.0
    fs = []
    for sp in z.sprites:
        if not sp.visible:
            continue
        nm = (sp.name + ' ' + sp.path).lower()
        if any(k in nm for k in GRID_CLUTTER):
            continue
        if any(k in sp.parent for k in ('Camp', 'Enem', 'People', 'Villager', 'Player')):
            continue                      # what walks (creatures, people) is not placed on the grid
        fx, fy = sp.origin[0] / d, sp.origin[1] / d
        ex = min(fx % (GRID_CELL / 2), GRID_CELL / 2 - fx % (GRID_CELL / 2))
        ey = min(fy % GRID_CELL, GRID_CELL - fy % GRID_CELL)
        if ex > tol or ey > tol:
            x0, y0, x1, y1 = (int(v) for v in sp.box)
            fs.append(Finding('logic.off_grid', 'fault', (x0, y0, x1, y1),
                              f'{sp.name}: its foot ({fx:.1f}, {fy:.1f}) world px is off the soft grid by '
                              f'{ex:.1f} across and {ey:.1f} down (a cell is {GRID_CELL:g} world px)',
                              'stand it on a cell: its foot on a multiple of 4 world px across and 8 down (python3 -m '
                              'scripts.art.grid_snap --write <zone> lays a plan on the grid, then regenerate the zone)',
                              score=max(ex, ey), threshold=tol, subject=sp.name))
    return fs


def review_zone(zone_id: str, H=GAME_H, wiring=True) -> dict:
    z = load_zone(zone_id)
    fs = []
    fs += check_occlusion(z, H)
    fs += check_ground_layer(z, H)
    fs += check_intersect(z, H)
    fs += check_crowns(z, H)
    fs += check_reach(z, H)
    fs += check_shadows(z, H)
    fs += check_light_sources(z, H)
    fs += check_rows(z, H)
    fs += check_grid(z, H)
    from . import scale as S
    fs += S.check_zone(z, H)          # logic.scale: sizes against a person, doors, stairs, ground grain
    if wiring:
        fs += check_wiring([zone_id])
    return dict(zone=z, findings=fs)
