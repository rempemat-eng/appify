"""Read-only scene intake regressions; no kit artwork, approvals or painters are changed.

    python3 -m unittest scripts.review.test_kit_scene_intake
"""
from __future__ import annotations

import base64
import contextlib
import hashlib
import io
import json
from pathlib import Path
import shutil
import struct
import tempfile
import unittest
from unittest import mock

import numpy as np
from PIL import Image

from scripts.review import scene as SN
from scripts.review import run


ROOT = Path(SN.REPO)
KIT_ZONES = ('kitlab', 'kitlab_tiers', 'kitlab_widths', 'woodland_kit')


def packed(cells):
    data = b'\0\0' + b''.join(struct.pack('<hhHHHH', x, y, 0, ax, 0, 0) for x, y, ax in cells)
    return 'PackedByteArray("' + base64.b64encode(data).decode() + '")'


class RealSource(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.zones = {name: SN.load_zone(name) for name in KIT_ZONES}

    def test_all_four_registered_zones_have_real_grid_extents_and_baked_pixels(self):
        registered = json.loads((ROOT / 'game/data/zones.json').read_text())
        for name, z in self.zones.items():
            with self.subTest(zone=name):
                self.assertIn(name, registered)
                plan = json.loads((ROOT / f'game/kit/zones/{name}.json').read_text())
                self.assertEqual(z.size, (24 * len(plan['rows'][0]), 24 * len(plan['rows'])))
                baked = np.asarray(Image.open(ROOT / f'game/zones/{name}/ground_baked.png').convert('RGBA'))
                np.testing.assert_array_equal(z.ground, baked)
                composite = SN.composite(z)
                self.assertEqual(composite.shape, (z.size[1], z.size[0], 4))
                self.assertGreater(np.unique(composite[..., :3].reshape(-1, 3), axis=0).shape[0], 20)

    def test_freshness_digest_matches_authoritative_bake_function_for_all_zones(self):
        from scripts.art.kit import bake
        lib = bake._pieces_lib()
        for name in KIT_ZONES:
            plan = json.loads((ROOT / f'game/kit/zones/{name}.json').read_text())
            self.assertEqual(SN._bake_hash(plan, lib), bake.input_hash(plan, lib))

    def test_actual_rock_variant_and_runtime_foot_override(self):
        z = self.zones['kitlab']
        sp = next(s for s in z.sprites if s.parent == 'Props/rock-1/Sprite')
        entry = json.loads((ROOT / 'game/kit/props/index.json').read_text())['woodland_boulder']['variants']['b4']
        expected = np.asarray(Image.open(SN.res_path(entry['png'])).convert('RGBA'))
        np.testing.assert_array_equal(sp.rgba, expected)
        self.assertEqual(sp.origin, (836, 96))
        self.assertEqual(sp.box[:2], tuple(np.floor(np.array([836, 96]) - entry['foot'] + 0.5).astype(int)))
        self.assertTrue(sp.ysort)

    def test_actual_painted_structures_are_hidden_not_pasted_twice(self):
        expected = {'kitlab_tiers': 2, 'kitlab_widths': 2, 'woodland_kit': 2}
        for name, count in expected.items():
            z = self.zones[name]
            hidden = [s for s in z.sprites if not s.visible and s.parent.startswith('Props/')]
            self.assertEqual(len(hidden), count, name)
            before = SN.composite(z)
            original = z.sprites
            try:
                z.sprites = [s for s in original if s.visible]
                np.testing.assert_array_equal(SN.composite(z), before)
                z.sprites = [s for s in original if s.visible or s is hidden[0]]
                hidden[0].visible = True
                self.assertTrue(np.any(SN.composite(z) != before), name)
            finally:
                hidden[0].visible = False
                z.sprites = original

    def test_legacy_woodland_and_crossroads_are_byte_unchanged(self):
        expected = {
            # #513 (the stair redrawn in a cut) changes the woodland ground only: 11,448 composite
            # pixels, all at x 288..425, y 756..873, the audited ground change (was ed0afbae...).
            # #535 round 2 places the thaw band's woodland half (frost_woodland_thaw, Claude A): 8,374
            # composite pixels, all at x 0..620, y 0..137, inside the band's 624 x 216 box (was 5a7553ce...)
            'woodland': '4fea5f4f055a47a9730f78122a83317aff7bbc1b7e7890c0bae6a64f0b65cb50',
            # #499 (the bell tower) adds cupola_empty/cupola_hung, cupola_shadow, fallen_bell and
            # fallen_bell_shadow; every changed pixel lies within those pictures (was 1b38e86c...)
            # SUN2 (Matt, 28 Nov: "Redraw and re-review") regenerates the ground only, its house shadows
            # by the one sun: 40,264 composite pixels, all at x 343..1697, y 60..1275, round the seven
            # houses; every sprite keeps its bytes (was 68cbf3c7...). Round 2 throws the ten oaks by the
            # sun too (kit/props.crown_levels) and shades the casts' edges by colour: 60,097 more pixels
            # change against round 1 (x 12..1919, y 86..1679), 99,947 against main (x 12..1919,
            # y 60..1679), the ground only (was 276cbc20...)
            # The layout pass (#553; Matt, 1 Dec: "Pass by eye, merge") moves the green lane, the ring
            # and the green wall, adds Morel's garden and its wicket, and re-lays the ground's detail
            # (was 0aad639f...)
            'crossroads': '933e37dc1a67a56927adf899b3b230a472aa732b93196efbd0c670c4803ab749',
        }
        for name, digest in expected.items():
            self.assertEqual(hashlib.sha256(SN.composite(SN.load_zone(name)).tobytes()).hexdigest(), digest)

    def test_actual_ice_caves_and_frostline_have_static_wiring_without_visual_acceptance(self):
        zones = {**SN.test_build_zones(), **SN._json(str(Path(SN.GAME) / 'data/zones.json'))}
        loaded = {zid: SN.load_wiring_zone(zid, zones) for zid in ('ice_caves', 'frostline')}
        sources = SN.event_sources(zones, loaded, {}, {})
        for ev in ('talk:tam_bead', 'talk:cutters_rope', 'talk:frost_shard', 'talk:tam',
                   'camp:ice_caves_rooms', 'camp:rime_wyrm', 'camp:fells_ibex', 'talk:bothy_stove'):
            self.assertTrue(sources.sends(ev), ev)
        self.assertIn('ice_caves', loaded['frostline'].spawns)
        self.assertIn('frostline', loaded['ice_caves'].spawns)
        for zid, zone in loaded.items():
            self.assertIsNone(zone.ground)
            self.assertIsNotNone(zone.visual_error)
            with self.assertRaises(SN.SceneIntakeError):
                SN.load_zone(zid, zones=zones)
            with self.assertRaisesRegex(SN.SceneIntakeError, 'missing ground'):
                SN.composite(zone)


class IntakeFixture(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.game = self.root / 'game'
        self.patch = mock.patch.object(SN, 'GAME', str(self.game))
        self.patch.start()
        self.addCleanup(self.patch.stop)
        for path in ('data', 'world/terrain', 'kit/terrain', 'kit/zones', 'kit/props', 'kit/pieces/material', 'zones/example'):
            (self.game / path).mkdir(parents=True, exist_ok=True)
        for source in ('scripts/art/kit/bake.py', 'scripts/art/kit/surface.py',
                       'scripts/art/kit/structures.py', 'scripts/art/native/softground.py',
                       'scripts/art/native/volume.py', 'scripts/art/native/screen.py',
                       'scripts/art/native/softedge.py'):
            target = self.root / source
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / source, target)
        (self.game / 'world/terrain/terrain_ground.gd').write_text('@export var grid_size := Vector2i(3, 2)\n')
        self.write('data/zones.json', {'example': 'res://zones/example/example.tscn'})
        self.write('kit/terrain/manifest.json', {'cell': 24, 'materials': [{'id': 'lawn'}, {'id': 'path'}]})
        self.lib = {'lawn': {'id': 'lawn'}, 'earth_face': {'id': 'earth_face'}, 'test_piece': {'id': 'test_piece'}}
        for name, data in self.lib.items():
            self.write('kit/pieces/material/' + name + '.json', data)
        self.index = {'test_piece': {'painted': False, 'variants': {
            'small': {'png': 'res://kit/props/small.png', 'foot': [1, 2]},
            'large': {'png': 'res://kit/props/large.png', 'foot': [2, 4]},
        }}}
        self.write('kit/props/index.json', self.index)
        a = np.zeros((2, 2, 4), np.uint8)
        a[:] = (220, 30, 40, 255)
        a[0, 0] = (10, 210, 40, 255)
        Image.fromarray(a).save(self.game / 'kit/props/small.png')
        Image.fromarray(np.repeat(np.repeat(a, 2, 0), 2, 1)).save(self.game / 'kit/props/large.png')
        Image.new('RGB', (72, 48), (10, 20, 30)).save(self.game / 'zones/example/ground_baked.png')
        (self.game / 'kit/props/test_piece.tscn').write_text('''[gd_scene format=3]
[ext_resource type="Script" path="res://world/terrain/kit_piece.gd" id="script"]
[ext_resource type="Texture2D" path="res://kit/props/small.png" id="art"]
[node name="TestPiece" type="Node2D"]
script = ExtResource("script")
piece_id = "test_piece"
[node name="Sprite" type="Sprite2D" parent="."]
texture = ExtResource("art")
centered = false
offset = Vector2(-1, -2)
''')
        self.plan = {'zone': 'example', 'bake': True, 'legend': {'.': 'lawn'}, 'rows': ['...', '...'],
                     'pieces': [{'id': 'rock', 'piece': 'test_piece', 'at': [24, 24], 'variant': 'large'}],
                     'spawns': {'start': [36, 24]}}
        self.text = '''[gd_scene format=4]
[ext_resource type="Script" path="res://world/terrain/terrain_ground.gd" id="ground"]
[ext_resource type="Texture2D" path="res://zones/example/ground_baked.png" id="bake"]
[ext_resource type="PackedScene" path="res://kit/props/test_piece.tscn" id="piece"]
[node name="Example" type="Node2D"]
y_sort_enabled = true
[node name="Ground" type="Node2D" parent="."]
z_index = -10
script = ExtResource("ground")
grid_size = Vector2i(3, 2)
baked = ExtResource("bake")
[node name="Cells" type="TileMapLayer" parent="Ground"]
tile_map_data = CELL_DATA
[node name="Props" type="Node2D" parent="."]
y_sort_enabled = true
[node name="rock" parent="Props" instance=ExtResource("piece")]
position = Vector2(24, 24)
variant = "large"
[node name="Spawns" type="Node2D" parent="."]
[node name="start" type="Marker2D" parent="Spawns"]
position = Vector2(36, 24)
'''.replace('CELL_DATA', packed([(x, y, 0) for y in range(2) for x in range(3)]))
        self.flush()

    def write(self, path, data):
        (self.game / path).write_text(json.dumps(data) + '\n')

    def flush(self, stamp=True):
        (self.game / 'zones/example/example.tscn').write_text(self.text)
        self.write('kit/zones/example.json', self.plan)
        if stamp:
            self.write('zones/example/ground_baked.json', {'zone': 'example', 'hash': SN._bake_hash(self.plan, self.lib)})

    def fails(self, fragment):
        with self.assertRaisesRegex(SN.SceneIntakeError, fragment):
            SN.load_zone('example')

    def test_empty_garbage_or_invalid_scene_roots_have_no_wiring_coverage(self):
        (self.game / 'zones/example/empty_base.tscn').write_text('')
        cases = ('', 'not a Godot scene\n', '[gd_scene format=3]\n',
                 '[gd_scene format=3]\n[node name="Child" type="Node2D" parent="."]\n',
                 '[gd_scene format=3]\n[node name="Untyped"]\n',
                 '[gd_scene format=3]\n[node name="." type="Node2D"]\n',
                 '[gd_scene format=3]\n[node name="Root" type="?"]\n',
                 '[gd_scene format=3]\n[node name="A" type="Node2D"]\n[node name="B" type="Node2D"]\n',
                 '[gd_scene format=3]\n[ext_resource type="PackedScene" path="res://zones/example/empty_base.tscn" id="base"]\n'
                 '[node name="Root" instance=ExtResource("base")]\n')
        for text in cases:
            with self.subTest(text=text):
                (self.game / 'zones/example/example.tscn').write_text(text)
                with self.assertRaisesRegex(SN.SceneIntakeError, 'wiring not covered: .*scene root'):
                    SN.load_wiring_zone('example')
                with self.assertRaisesRegex(SN.SceneIntakeError, 'wiring not covered'):
                    SN.check_wiring(['example'])

    def test_test_registration_guards_precede_enter_and_placed_event_credit(self):
        (self.game / 'zones/testing').mkdir()
        (self.game / 'data/dialogue').mkdir()
        (self.game / 'data/quests').mkdir()
        (self.game / 'zones/testing/testing.tscn').write_text('''[gd_scene format=3]
[node name="Testing" type="Node2D"]
[node name="Spawns" type="Node2D" parent="."]
[node name="start" type="Marker2D" parent="Spawns"]
[node name="Talker" type="Area2D" parent="."]
speaker_id = "test_only"
''')
        self.write('data/dialogue/testing.json', {'test_only': {}})
        self.write('data/unsupported.json', {})
        sources, captured = SN.event_sources, []

        def record(registry, loaded, unreadable, dialogue):
            src = sources(registry, loaded, unreadable, dialogue)
            captured.append(src)
            return src

        cases = (('invalid-id', 'res://zones/testing/testing.tscn'),
                 ('9invalid', 'res://zones/testing/testing.tscn'),
                 ('missing_scene', 'res://zones/missing/missing.tscn'),
                 ('wrong_resource', 'res://data/unsupported.json'),
                 ('wrong_path_type', 7))
        for zid, resource in cases:
            self.write('data/test_build.json', {'zones': {zid: resource, 'example': 'res://missing.tscn'}})
            self.write('data/quests/testing.json', {'id': 'test_quest', 'start': {'on': 'enter:' + zid},
                                                   'steps': [{'id': 'talk', 'on': 'talk:test_only'}]})
            for build in ('release', 'test'):
                with self.subTest(zone=zid, build=build):
                    captured.clear()
                    with mock.patch.object(SN, 'event_sources', side_effect=record):
                        findings = SN.check_wiring(['example'], build=build)
                    self.assertTrue(captured)
                    self.assertTrue(all(not src.sends('enter:' + zid) for src in captured))
                    self.assertTrue(all(not src.sends('talk:test_only') for src in captured))
                    self.assertTrue(any(f.subject == zid and 'registration' in f.message and
                                        'not covered' in f.message for f in findings))
                    self.assertFalse(any(f.subject == 'example' and 'registration' in f.message for f in findings))
                    events = [f for f in findings if f.subject == 'test_quest']
                    self.assertEqual(len(events), 2)
                    self.assertTrue(all('could not be verified' in f.message for f in events))
                    self.assertTrue(all('source only in the test build' not in f.message for f in events))

    def test_existing_but_unreadable_test_scene_cannot_verify_enter_from_membership(self):
        (self.game / 'zones/testing').mkdir()
        (self.game / 'data/quests').mkdir()
        (self.game / 'zones/testing/testing.tscn').write_text('not a Godot scene\n')
        self.write('data/test_build.json', {'zones': {'testing': 'res://zones/testing/testing.tscn'}})
        self.write('data/quests/testing.json', {'id': 'test_quest', 'start': {'on': 'enter:testing'}, 'steps': []})
        sources, captured = SN.event_sources, []

        def record(registry, loaded, unreadable, dialogue):
            src = sources(registry, loaded, unreadable, dialogue)
            captured.append(src)
            return src

        for build in ('release', 'test'):
            with self.subTest(build=build):
                captured.clear()
                with mock.patch.object(SN, 'event_sources', side_effect=record):
                    findings = SN.check_wiring(['example'], build=build)
                self.assertTrue(captured)
                self.assertTrue(all(not src.sends('enter:testing') for src in captured))
                self.assertTrue(any(f.subject == 'testing' and 'not covered' in f.message for f in findings))
                events = [f for f in findings if f.subject == 'test_quest']
                self.assertEqual(len(events), 1)
                self.assertIn('could not be verified', events[0].message)
                self.assertNotIn('source only in the test build', events[0].message)

    def test_static_wiring_without_a_kit_plan_or_ground_does_not_supply_a_picture(self):
        path = self.game / 'zones/example/example.tscn'
        text = '''[gd_scene format=3]
[node name="Example" type="Node2D"]
[node name="Spawns" type="Node2D" parent="."]
[node name="start" type="Marker2D" parent="Spawns"]
position = Vector2(12, 24)
[node name="Talker" type="Area2D" parent="."]
speaker_id = "static_speaker"
[node name="Camp" type="Node2D" parent="."]
camp_id = "static_camp"
'''
        (self.game / 'kit/zones/example.json').unlink()
        for ground in ('', '[node name="Ground" type="Node2D" parent="."]\nscript = ExtResource("ground")\n'):
            with self.subTest(terrain_ground=bool(ground)):
                path.write_text(text.replace('[node name="Example"',
                                             '[ext_resource type="Script" path="res://world/terrain/terrain_ground.gd" id="ground"]\n'
                                             '[node name="Example"') + ground)
                with self.assertRaises(SN.SceneIntakeError):
                    SN.load_zone('example')
                z = SN.load_wiring_zone('example')
                self.assertEqual(z.spawns, {'start': (12, 24)})
                self.assertEqual([t['speaker'] for t in z.talkers], ['static_speaker'])
                self.assertEqual(z.camps, ['static_camp'])
                self.assertEqual(z.sprites, [])
                self.assertIsNone(z.ground)
                self.assertIsNotNone(z.visual_error)
                with self.assertRaises(SN.SceneIntakeError):
                    SN.composite(z)
                coverage = [f for f in SN.check_wiring(['example']) if f.extra.get('visual_covered') is False]
                self.assertEqual(len(coverage), 1)
                self.assertIn('visual/bake checks not covered', coverage[0].message)

    def test_unshaded_polygon_leaf_is_only_supported_for_static_wiring(self):
        path = self.game / 'zones/example/example.tscn'
        text = '''[gd_scene format=3]
[sub_resource type="CanvasItemMaterial" id="lit"]
light_mode = 1
[node name="Example" type="Node2D"]
[node name="Spawns" type="Node2D" parent="."]
[node name="start" type="Marker2D" parent="Spawns"]
[node name="Shard" type="Polygon2D" parent="."]
material = SubResource("lit")
color = Color(1, 1, 1, 1)
polygon = PackedVector2Array(0, 0, 0, 2, 2, 2)
'''
        path.write_text(text)
        z = SN.load_wiring_zone('example')
        self.assertIn('start', z.spawns)
        self.assertIsNone(z.ground)
        with self.assertRaises(SN.SceneIntakeError):
            SN.load_zone('example')
        with self.assertRaises(SN.SceneIntakeError):
            SN.composite(z)
        for source in (text.replace('light_mode = 1', 'light_mode = 2'),
                       text.replace('CanvasItemMaterial', 'ShaderMaterial'),
                       text + '[node name="Child" type="Node2D" parent="Shard"]\n',
                       text + 'speaker_id = "speaker"\n', text + 'skew = 0.3\n',
                       text.replace('[node name="Spawns"', 'modulate = Color(1, 0, 0, 1)\n[node name="Spawns"')):
            with self.subTest(source=source):
                path.write_text(source)
                with self.assertRaisesRegex(SN.SceneIntakeError, 'material or modulation'):
                    SN.load_wiring_zone('example')

    def test_wiring_cli_defaults_to_release_without_captures_and_fails_on_incomplete_test_intake(self):
        out = self.root / 'wiring'
        self.enterContext(mock.patch.object(run, 'REPO', str(self.root)))
        self.enterContext(mock.patch.object(run, 'render', side_effect=AssertionError('unexpected render')))
        self.enterContext(mock.patch.object(SN, 'composite', side_effect=AssertionError('unexpected composite')))
        self.enterContext(contextlib.redirect_stdout(io.StringIO()))
        self.enterContext(contextlib.redirect_stderr(io.StringIO()))

        def check(args, status, build, complete):
            self.assertEqual(run.main(['--wiring-only', *args, '--out', str(out)]), status)
            report = json.loads((out / 'report.json').read_text())
            self.assertEqual(report['pictures'], [])
            self.assertEqual(report['scene']['wiring_build'], build)
            self.assertFalse(report['scene']['visual_covered'])
            self.assertEqual(report['complete'], complete)
            return report

        check([], 0, 'release', True)
        self.write('data/test_build.json', {'zones': {'missing': 'res://zones/missing.tscn'}})
        check(['release'], 0, 'release', True)
        check(['test'], 1, 'test', False)
        self.write('data/test_build.json', {'zones': {}})
        check(['test'], 0, 'test', True)
        (self.game / 'data/test_build.json').unlink()
        self.assertIn('missing', check(['test'], 1, 'test', False)['scene']['error'])
        with self.assertRaises(SystemExit):
            run.main(['example', '--wiring-only', 'test'])
        with self.assertRaises(SystemExit):
            run.main(['--wiring-only', 'test', '--spawn', 'start'])

    def test_unrelated_invalid_quest_fails_wiring_intake_in_both_builds(self):
        (self.game / 'data/quests').mkdir()
        self.write('data/test_build.json', {'zones': {}})
        self.write('data/quests/main.json', {'id': 'main', 'start': {'on': 'enter:example'}, 'steps': []})
        path = self.game / 'data/quests/unrelated.json'
        out = self.root / 'quest-review'
        self.enterContext(mock.patch.object(run, 'REPO', str(self.root)))
        self.enterContext(contextlib.redirect_stdout(io.StringIO()))
        self.enterContext(contextlib.redirect_stderr(io.StringIO()))
        for build in ('release', 'test'):
            args = ['--wiring-only', build, '--out', str(out)]
            self.write('data/quests/unrelated.json', {'id': 'extra', 'steps': []})
            self.assertEqual(run.main(args), 0)
            for data in ('{', '[]', '{"steps":[]}', '{"id":"  ","steps":[]}', '{"id":2,"steps":[]}',
                         '{"id":"main","steps":[]}', '{"id":"extra"}', '{"id":"extra","steps":[null]}'):
                with self.subTest(build=build, data=data):
                    path.write_text(data)
                    self.assertEqual(run.main(args), 1)
                    report = json.loads((out / 'report.json').read_text())
                    self.assertFalse(report['complete'])
                    self.assertFalse(report['scene']['complete'])
                    self.assertIn('data/quests/unrelated.json', report['scene']['error'])

    def test_static_wiring_retains_instance_root_and_descendant_overrides_and_gates(self):
        (self.game / 'zones/example/actor.tscn').write_text('''[gd_scene format=3]
[node name="Actor" type="Area2D"]
speaker_id = "base_speaker"
camp_id = "base_camp"
target_zone = "base_zone"
target_spawn = "base_spawn"
[node name="Site" type="Node2D" parent="."]
site_id = "base_site"
''')
        (self.game / 'zones/example/example.tscn').write_text('''[gd_scene format=3]
[ext_resource type="PackedScene" path="res://zones/example/actor.tscn" id="actor"]
[node name="Example" type="Node2D"]
[node name="Gate" type="Node2D" parent="."]
only_if = "{\\"flags\\":[\\"zone_built:example\\"]}"
[node name="Override" parent="Gate" instance=ExtResource("actor")]
position = Vector2(24, 48)
speaker_id = "placed_speaker"
camp_id = "placed_camp"
target_zone = "example"
target_spawn = "start"
[node name="Site" parent="Gate/Override"]
site_id = "placed_site"
[node name="Spawns" type="Node2D" parent="."]
[node name="start" type="Marker2D" parent="Spawns"]
''')
        z = SN.load_wiring_zone('example')
        self.assertEqual([t['speaker'] for t in z.talkers], ['placed_speaker'])
        self.assertEqual(z.camps, ['placed_camp'])
        self.assertEqual(z.restores, ['placed_site'])
        self.assertEqual([(d['zone'], d['spawn'], d['pos']) for d in z.doors], [('example', 'start', (24, 48))])
        self.assertEqual(z.doors[0]['gates'], [{'flags': ['zone_built:example']}])

    def test_test_build_sources_are_explicit_and_do_not_make_release_quests_startable(self):
        (self.game / 'zones/testing').mkdir()
        (self.game / 'data/dialogue').mkdir()
        (self.game / 'data/quests').mkdir()
        (self.game / 'zones/testing/testing.tscn').write_text('''[gd_scene format=3]
[node name="Testing" type="Node2D"]
[node name="Spawns" type="Node2D" parent="."]
[node name="start" type="Marker2D" parent="Spawns"]
[node name="Talker" type="Area2D" parent="."]
speaker_id = "test_only"
[node name="Door" type="Area2D" parent="."]
target_zone = "example"
target_spawn = "start"
''')
        self.write('data/test_build.json', {'zones': {'testing': 'res://zones/testing/testing.tscn'}})
        self.write('data/dialogue/testing.json', {'test_only': {}})
        self.write('data/quests/testing.json', {'id': 'test_quest', 'start': {'on': 'talk:test_only'}, 'steps': []})
        registry = (self.game / 'data/zones.json').read_bytes()
        release = [f for f in SN.check_wiring(['example']) if f.subject == 'test_quest']
        self.assertEqual([f.severity for f in release], ['polish'])
        self.assertIn('source only in the test build', release[0].message)
        self.assertIn('dormant', release[0].extra)
        self.assertNotIn('can never be sent', release[0].message)
        testing = SN.check_wiring(['testing'], build='test')
        self.assertFalse(any(f.subject == 'test_quest' for f in testing))
        self.assertFalse(any(f.subject == 'Door' for f in testing))
        self.assertTrue(any(f.subject == 'testing' and f.extra.get('visual_covered') is False for f in testing))
        self.assertEqual((self.game / 'data/zones.json').read_bytes(), registry)
        with self.assertRaisesRegex(ValueError, 'wiring build'):
            SN.check_wiring(build='implicit')
        # Test-build registrations cannot replace release paths, as in core/zones.gd.
        self.write('data/test_build.json', {'zones': {'example': 'res://zones/missing.tscn'}})
        self.assertFalse(any('cannot be read' in f.message for f in SN.check_wiring(['example'], build='test')))

    def test_unreadable_test_build_wiring_is_not_credited_as_an_event_source(self):
        (self.game / 'zones/testing').mkdir()
        (self.game / 'data/dialogue').mkdir()
        (self.game / 'data/quests').mkdir()
        (self.game / 'zones/testing/testing.tscn').write_text('''[gd_scene format=3]
[node name="Testing" type="Node2D"]
modulate = Color(1, 0, 0, 1)
speaker_id = "test_only"
''')
        self.write('data/test_build.json', {'zones': {'testing': 'res://zones/testing/testing.tscn'}})
        self.write('data/dialogue/testing.json', {'test_only': {}})
        self.write('data/quests/testing.json', {'id': 'test_quest', 'start': {'on': 'talk:test_only'}, 'steps': []})
        findings = SN.check_wiring(['example'])
        self.assertTrue(any(f.subject == 'testing' and 'not covered' in f.message for f in findings))
        event = [f for f in findings if f.subject == 'test_quest']
        self.assertEqual(len(event), 1)
        self.assertIn('could not be verified', event[0].message)
        self.assertNotIn('can never be sent', event[0].message)
        with self.assertRaises(SN.SceneIntakeError):
            SN.check_wiring(build='test')
        self.write('data/test_build.json', {'zones': []})
        self.assertTrue(any('test-build wiring not covered' in f.message for f in SN.check_wiring(['example'])))
        with self.assertRaisesRegex(SN.SceneIntakeError, 'wiring not covered'):
            SN.check_wiring(build='test')
        (self.game / 'data/test_build.json').unlink()
        with self.assertRaisesRegex(SN.SceneIntakeError, 'registry is missing'):
            SN.check_wiring(build='test')

    def test_wiring_fallback_never_accepts_stale_bakes_or_unsupported_nodes(self):
        self.write('zones/example/ground_baked.json', {'zone': 'example', 'hash': 'old'})
        with self.assertRaisesRegex(SN.SceneIntakeError, 'stale baked-ground'):
            SN.load_wiring_zone('example')
        for source, message in (('[node name="Example" type="Node2D"]\nmodulate = Color(1, 0, 0, 1)\n', 'modulation'),
                                ('[node name="Example" type="Node2D"]\nskew = 0.5\n', 'unsupported explicit transform'),
                                ('[node name="Example" type="Node2D"]\nspeaker_id = StringName("dynamic")\n', 'unsupported wiring id'),
                                ('[node name="Example" type="Node2D"]\nonly_if = "unknown"\n', 'unsupported wiring condition'),
                                ('[node name="Example" type="Node2D"]\nonly_if = 0\n', 'unsupported wiring condition')):
            with self.subTest(message=message):
                (self.game / 'zones/example/example.tscn').write_text('[gd_scene format=3]\n' + source)
                with self.assertRaisesRegex(SN.SceneIntakeError, message):
                    SN.load_wiring_zone('example')

    def test_unregistered_kit_id_and_scene_path_reach_scene_review_without_registration(self):
        self.write('data/zones.json', {})
        registry = (self.game / 'data/zones.json').read_bytes()
        self.assertEqual(SN.load_zone('example').size, (72, 48))
        for target in ('example', str(self.game / 'zones/example/example.tscn')):
            with self.subTest(target=target):
                out = self.root / ('id-report' if target == 'example' else 'path-report')
                with mock.patch.object(run, 'REPO', str(self.root)), \
                        contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                    run.main([target, '--no-render', '--out', str(out)])
                report = json.loads((out / 'report.json').read_text())
                self.assertNotIn('complete', report)
                self.assertEqual(report['scene']['zone'], 'example')
                self.assertFalse(report['scene']['registered'])
                self.assertEqual([p['picture'] for p in report['pictures']], ['example_zone'])
                self.assertIn('findings', report['scene'])
        self.assertEqual((self.game / 'data/zones.json').read_bytes(), registry)

    def test_unregistered_kit_does_not_attempt_a_runtime_fallback_capture(self):
        self.write('data/zones.json', {})
        out = self.root / 'unregistered-capture'
        with mock.patch.object(run, 'REPO', str(self.root)), mock.patch.object(run, 'render') as render, \
                contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            code = run.main(['example', '--out', str(out)])
        report = json.loads((out / 'report.json').read_text())
        self.assertEqual(code, 2)
        self.assertTrue(report['incomplete'])
        self.assertIn('no capture was attempted', report['errors'][0])
        self.assertFalse(report['scene']['registered'])
        render.assert_not_called()

    def test_unregistered_kit_checks_local_wiring_without_adding_runtime_event_sources(self):
        self.write('data/zones.json', {})
        z = SN.load_zone('example')
        z.spawns.clear()
        z.talkers.append(dict(speaker='only_in_kit', pos=(24, 24), key='People/kit_speaker'))
        event_sources = SN.event_sources
        captured = {}

        def sources(zones, loaded, unreadable, dialogue):
            captured['loaded'] = dict(loaded)
            captured['sources'] = event_sources(zones, loaded, unreadable, dialogue)
            return captured['sources']

        with mock.patch.object(SN, 'load_wiring_zone', return_value=z), \
                mock.patch.object(SN, 'event_sources', side_effect=sources):
            findings = SN.check_wiring(['example'])
        self.assertTrue(any(f.subject == 'example' and 'no spawn' in f.message for f in findings))
        self.assertTrue(any(f.subject == 'only_in_kit' and 'no dialogue' in f.message for f in findings))
        self.assertEqual(captured['loaded'], {})
        self.assertFalse(captured['sources'].sends('talk:only_in_kit'))
        self.assertFalse(captured['sources'].sends('enter:example'))

    def test_registered_scene_path_wins_over_valid_unregistered_kit_fallback(self):
        self.write('data/zones.json', {'example': 'res://zones/example/registered_missing.tscn'})
        self.fails('registered_missing.tscn')
        self.write('data/zones.json', {'example': None})
        self.fails('registered scene path')

    def test_unregistered_kit_missing_or_malformed_inputs_write_fresh_incomplete_reports(self):
        self.write('data/zones.json', {})
        out = self.root / 'bad-kit-report'
        out.mkdir()
        for bad in ('missing_plan', 'invalid_json', 'not_object', 'wrong_zone', 'bad_rows',
                    'bad_legend', 'missing_scene', 'malformed_scene'):
            with self.subTest(bad=bad):
                self.flush()
                plan = self.game / 'kit/zones/example.json'
                scene = self.game / 'zones/example/example.tscn'
                if bad == 'missing_plan':
                    plan.unlink()
                elif bad == 'invalid_json':
                    plan.write_text('{invalid')
                elif bad == 'not_object':
                    plan.write_text('[]')
                elif bad == 'wrong_zone':
                    self.write('kit/zones/example.json', dict(self.plan, zone='another'))
                elif bad == 'bad_rows':
                    self.write('kit/zones/example.json', dict(self.plan, rows='...'))
                elif bad == 'bad_legend':
                    self.write('kit/zones/example.json', dict(self.plan, legend=[]))
                elif bad == 'missing_scene':
                    scene.unlink()
                else:
                    scene.write_text('not a Godot scene')
                (out / 'report.json').write_text('{"stale": true}')
                with mock.patch.object(run, 'REPO', str(self.root)), mock.patch.object(run, 'render') as render, \
                        contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                    code = run.main(['example', '--no-render', '--out', str(out)])
                report = json.loads((out / 'report.json').read_text())
                self.assertEqual(code, 1)
                self.assertFalse(report['complete'])
                self.assertFalse(report['scene']['complete'])
                self.assertIn('incomplete scene intake', report['scene']['error'])
                self.assertNotIn('stale', report)
                self.assertEqual(report['pictures'], [])
                self.assertEqual(list(out.glob('*.png')), [])
                render.assert_not_called()

    def test_unregistered_kit_cannot_bypass_a_malformed_runtime_registry(self):
        for content in ('[]', '{invalid'):
            with self.subTest(registry=content):
                (self.game / 'data/zones.json').write_text(content)
                self.fails('incomplete scene intake')

    def test_vector2i_default_and_nonempty_extent(self):
        self.assertEqual(SN._val('Vector2i(-2, 3)'), (-2, 3))
        self.assertEqual(SN.load_zone('example').size, (72, 48))
        self.text = self.text.replace('grid_size = Vector2i(3, 2)\n', '')
        self.flush()
        self.assertEqual(SN.load_zone('example').size, (72, 48))

    def test_missing_texture_stamp_and_unbaked_fail_closed(self):
        for name in ('ground_baked.png', 'ground_baked.json'):
            with self.subTest(missing=name):
                path = self.game / 'zones/example' / name
                content = path.read_bytes()
                path.unlink()
                self.fails(name)
                path.write_bytes(content)
        self.text = self.text.replace('baked = ExtResource("bake")\n', '')
        self.flush()
        self.fails('unbaked TerrainGround')

    def test_stale_stamp_or_changed_bake_source_is_rejected(self):
        self.write('zones/example/ground_baked.json', {'zone': 'example', 'hash': 'old'})
        self.fails('stale baked-ground input hash')
        for source in ('scripts/art/kit/surface.py', 'scripts/art/native/softground.py', 'scripts/art/native/volume.py',
                       'scripts/art/native/screen.py'):
            with self.subTest(source=source):
                self.flush()
                with (self.root / source).open('a') as f:
                    f.write('\n# changed producer\n')
                self.fails('stale baked-ground input hash')

    def test_baked_texture_extent_must_match_grid(self):
        Image.new('RGB', (72, 24)).save(self.game / 'zones/example/ground_baked.png')
        self.fails('texture extent')

    def test_material_change_without_export_cannot_reuse_old_plan_stamp(self):
        self.text = self.text.replace(packed([(x, y, 0) for y in range(2) for x in range(3)]),
                                      packed([(x, y, 1 if (x, y) == (1, 1) else 0) for y in range(2) for x in range(3)]))
        self.flush()
        self.fails('scene/plan material differs at 1,1')

    def test_missing_logical_cells_or_unknown_packed_format_is_rejected(self):
        old = packed([(x, y, 0) for y in range(2) for x in range(3)])
        for data in ('PackedByteArray()', 'PackedByteArray("AQ==")'):
            with self.subTest(data=data):
                original = self.text
                self.text = original.replace(old, data)
                self.flush()
                self.fails('material differs|packed format')
                self.text = original

    def test_tiers_surface_variants_and_spawn_changes_are_stale(self):
        original = self.text
        alterations = [
            ('[node name="Props"', '[node name="Tiers" type="TileMapLayer" parent="Ground"]\ntile_map_data = ' + packed([(1, 1, 1)]) + '\n[node name="Props"', 'tiers differ'),
            ('grid_size = Vector2i(3, 2)', 'grid_size = Vector2i(3, 2)\nvariant_rows = PackedStringArray("a..", "...")', 'surface variants differ'),
            ('position = Vector2(36, 24)', 'position = Vector2(48, 24)', 'spawn differs'),
        ]
        for before, after, error in alterations:
            with self.subTest(error=error):
                self.text = original.replace(before, after)
                self.flush()
                self.fails(error)

    def test_piece_move_variant_and_inventory_changes_are_stale(self):
        original = self.text
        for before, after, error in [
            ('position = Vector2(24, 24)', 'position = Vector2(48, 24)', 'piece transform differs'),
            ('variant = "large"', 'variant = "small"', 'piece variant differs'),
            ('[node name="rock"', '[node name="renamed"', 'piece identity differs'),
        ]:
            with self.subTest(error=error):
                self.text = original.replace(before, after)
                self.flush()
                self.fails(error)

    def test_selected_variant_and_foot_replace_instanced_sprite_defaults(self):
        sp = SN.load_zone('example').sprites[0]
        self.assertEqual(sp.rgba.shape, (4, 4, 4))
        self.assertEqual(sp.origin, (24, 24))
        self.assertEqual(sp.box, (22, 20, 26, 24))
        self.assertTrue(sp.path.endswith('large.png'))
        self.assertTrue(sp.ysort)

    def test_inherited_scene_and_descendant_sprite_override_preserve_resource_tables(self):
        path = self.game / 'kit/props/test_piece.tscn'
        (self.game / 'kit/props/base.tscn').write_text(path.read_text())
        path.write_text('''[gd_scene format=3]
[ext_resource type="PackedScene" path="res://kit/props/base.tscn" id="base"]
[node name="TestPiece" instance=ExtResource("base")]
[node name="Sprite" parent="."]
flip_h = true
''')
        sp = SN.load_zone('example').sprites[0]
        self.assertEqual(sp.box, (22, 20, 26, 24))
        with Image.open(self.game / 'kit/props/large.png') as img:
            expected = np.asarray(img.convert('RGBA'))[:, ::-1]
        np.testing.assert_array_equal(sp.rgba, expected)

    def test_unknown_variant_or_missing_index_never_falls_back(self):
        self.plan['pieces'][0]['variant'] = 'unknown'
        self.text = self.text.replace('variant = "large"', 'variant = "unknown"')
        self.flush()
        self.fails('unknown KitPiece variant')
        self.write('kit/props/index.json', {})
        self.fails('piece missing from KitPiece index')

    def test_parent_transform_and_index_foot_are_applied_in_source_geometry(self):
        self.text = self.text.replace('y_sort_enabled = true\n[node name="rock"',
                                      'y_sort_enabled = true\nposition = Vector2(5, 7)\nscale = Vector2(-2, 3)\n[node name="rock"')
        self.flush()
        nodes = SN._kit_nodes(SN.parse_tscn(str(self.game / 'zones/example/example.tscn')))
        piece = next(e for e in nodes if e['key'] == 'Props/rock')
        entry = next(e for e in nodes if e['key'] == 'Props/rock/Sprite')
        sp = SN._kit_sprite(entry, self.index, {'Props/rock': piece})
        self.assertEqual(sp.origin, (-43, 79))
        self.assertEqual(sp.box, (-47, 67, -39, 79))
        expected = np.asarray(Image.open(self.game / 'kit/props/large.png'))[:, ::-1]
        expected = np.repeat(np.repeat(expected, 3, 0), 2, 1)
        np.testing.assert_array_equal(sp.rgba, expected)
        # A transform omitted from the bake plan cannot silently reuse its old shadows.
        self.fails('piece transform differs')

    def test_quarter_turn_supported_but_skew_and_fractional_rotation_fail_closed(self):
        self.text = self.text.replace('position = Vector2(24, 24)', 'position = Vector2(24, 24)\nrotation_degrees = 90')
        self.flush()
        nodes = SN._kit_nodes(SN.parse_tscn(str(self.game / 'zones/example/example.tscn')))
        piece = next(e for e in nodes if e['key'] == 'Props/rock')
        entry = next(e for e in nodes if e['key'] == 'Props/rock/Sprite')
        sp = SN._kit_sprite(entry, self.index, {'Props/rock': piece})
        self.assertEqual(sp.box, (24, 22, 28, 26))
        np.testing.assert_array_equal(sp.rgba, np.rot90(np.asarray(Image.open(self.game / 'kit/props/large.png')), -1))
        self.text = self.text.replace('rotation_degrees = 90', 'rotation_degrees = 30')
        self.flush()
        self.fails('piece transform differs')
        self.text = self.text.replace('rotation_degrees = 30', 'skew = 0.1')
        self.flush()
        self.fails('unsupported explicit transform')

    def test_painted_visibility_is_runtime_index_driven(self):
        self.index['test_piece']['painted'] = True
        self.write('kit/props/index.json', self.index)
        z = SN.load_zone('example')
        self.assertFalse(z.sprites[0].visible)
        np.testing.assert_array_equal(SN.composite(z), z.ground)

    def test_ancestor_modulation_and_unsupported_ground_layer_fail_closed(self):
        original = self.text
        for before, after, reason in [
            ('[node name="Example" type="Node2D"]',
             '[node name="Example" type="Node2D"]\nmodulate = Color(1, 0, 0, 1)', 'inherited material or modulation'),
            ('[node name="Props" type="Node2D" parent="."]',
             '[node name="Props" type="Node2D" parent="."]\nself_modulate = Color(1, 0, 0, 1)', 'inherited material or modulation'),
            ('z_index = -10', 'z_index = 100', 'TerrainGround draw order'),
            ('position = Vector2(24, 24)', 'position = Vector2(24, 24)\nz_index = -20', 'TerrainGround draw order'),
        ]:
            with self.subTest(reason=reason):
                self.text = original.replace(before, after)
                self.flush()
                self.fails(reason)

    def test_transparent_logic_layer_as_the_editor_saves_it_is_supported_and_nothing_else(self):
        # The world editor saves Ground/Cells (and Tiers) with self_modulate alpha 0, the value
        # terrain_ground.gd sets again in _ready; it draws nothing, so the composite is unchanged.
        before = SN.composite(SN.load_zone('example'))
        original = self.text
        cells = '[node name="Cells" type="TileMapLayer" parent="Ground"]'
        tiers = ('[node name="Tiers" type="TileMapLayer" parent="Ground"]\nself_modulate = Color(1, 1, 1, 0)\n'
                 'tile_map_data = PackedByteArray()\n[node name="Props"')
        self.text = original.replace(cells, cells + '\nself_modulate = Color(1, 1, 1, 0)').replace('[node name="Props"', tiers)
        self.flush()
        np.testing.assert_array_equal(SN.composite(SN.load_zone('example')), before)
        for before_text, after_text in [
            (cells, cells + '\nself_modulate = Color(1, 1, 1, 0.45)'),           # the visible debug overlay
            (cells, cells + '\nself_modulate = Color(1, 0, 0, 0)'),
            (cells, cells + '\nmodulate = Color(1, 1, 1, 0)'),                   # modulate reaches children
            (cells, cells + '\nself_modulate = Color(1, 1, 1, 0)\nmaterial = ExtResource("bake")'),
            ('[node name="Props" type="Node2D" parent="."]',
             '[node name="Props" type="Node2D" parent="."]\nself_modulate = Color(1, 1, 1, 0)'),
            ('[node name="Props" type="Node2D" parent="."]',                    # not a layer of the TerrainGround
             '[node name="Props" type="Node2D" parent="."]\n[node name="Cells" type="TileMapLayer" parent="Props"]\n'
             'self_modulate = Color(1, 1, 1, 0)'),
        ]:
            with self.subTest(change=after_text):
                self.text = original.replace(before_text, after_text, 1)
                self.flush()
                self.fails('inherited material or modulation')

    def test_review_of_a_healthy_zone_runs_while_another_zone_is_incomplete(self):
        # A second registered zone whose intake fails (as brackens_lab's did on d5cc6927).
        broken = self.text.replace('[node name="Cells" type="TileMapLayer" parent="Ground"]',
                                   '[node name="Cells" type="TileMapLayer" parent="Ground"]\nmodulate = Color(1, 0, 0, 1)')
        (self.game / 'zones/broken').mkdir()
        (self.game / 'zones/broken/broken.tscn').write_text(broken)
        self.write('data/zones.json', {'example': 'res://zones/example/example.tscn',
                                       'broken': 'res://zones/broken/broken.tscn'})
        out = self.root / 'healthy-report'
        with mock.patch.object(run, 'REPO', str(self.root)), contextlib.redirect_stdout(io.StringIO()), \
                contextlib.redirect_stderr(io.StringIO()):
            run.main(['example', '--no-render', '--out', str(out)])
        report = json.loads((out / 'report.json').read_text())
        self.assertNotIn('complete', report)
        self.assertEqual(report['scene']['zone'], 'example')
        self.assertEqual([p['picture'] for p in report['pictures']], ['example_zone'])
        self.assertTrue(report['pictures'][0]['grid'])
        for cell in report['pictures'][0]['grid']:
            self.assertTrue((out / cell).is_file(), cell)
        left_out = [f for f in report['scene']['findings'] if f['detector'] == 'logic.wiring' and f['subject'] == 'broken']
        self.assertEqual(len(left_out), 1)
        self.assertIn('broken: incomplete scene intake', left_out[0]['message'])
        # The incomplete zone is still refused, on its own and wherever the full wiring needs it.
        with self.assertRaisesRegex(SN.SceneIntakeError, 'broken: incomplete scene intake'):
            SN.load_zone('broken')
        with self.assertRaisesRegex(SN.SceneIntakeError, 'broken: incomplete scene intake'):
            SN.check_wiring()
        with self.assertRaisesRegex(SN.SceneIntakeError, 'broken: incomplete scene intake'):
            SN.check_wiring(['example', 'broken'])
        bad = self.root / 'broken-report'
        with mock.patch.object(run, 'REPO', str(self.root)), contextlib.redirect_stderr(io.StringIO()):
            code = run.main(['broken', '--no-render', '--out', str(bad)])
        report = json.loads((bad / 'report.json').read_text())
        self.assertEqual(code, 1)
        self.assertFalse(report['complete'])
        self.assertIn('broken: incomplete scene intake', report['scene']['error'])
        self.assertEqual(report['pictures'], [])
        self.assertEqual(list(bad.glob('*.png')), [])

    def test_door_into_an_unreadable_zone_is_a_blocker(self):
        (self.game / 'zones/broken').mkdir()
        (self.game / 'zones/broken/broken.tscn').write_text('[gd_scene format=3]\n[node name="Broken" type="Node2D"]\n'
                                                            'modulate = Color(1, 0, 0, 1)\n')
        self.write('data/zones.json', {'example': 'res://zones/example/example.tscn',
                                       'broken': 'res://zones/broken/broken.tscn'})
        z = SN.load_zone('example')
        z.doors.append(dict(name='gate', zone='broken', spawn='start', pos=(36, 24), key='Doors/gate'))
        with mock.patch.object(SN, 'load_wiring_zone', side_effect=lambda zid, zones=None: z if zid == 'example' else
                               (_ for _ in ()).throw(SN.SceneIntakeError(zid, 'unreadable'))):
            fs = SN.check_wiring(['example'])
        gate = [f for f in fs if f.subject == 'gate']
        self.assertEqual([f.severity for f in gate], ['blocker'])
        self.assertIn('cannot be verified', gate[0].message)

    def test_nonopaque_bake_is_not_silently_composited_as_opaque(self):
        Image.new('RGBA', (72, 48), (10, 20, 30, 100)).save(self.game / 'zones/example/ground_baked.png')
        self.fails('opaque RGB')

    def test_missing_scene_instance_and_invalid_registry_are_intake_errors(self):
        (self.game / 'kit/props/test_piece.tscn').unlink()
        self.fails('test_piece.tscn')
        (self.game / 'data/zones.json').write_text('{invalid')
        self.fails('incomplete scene intake')

    def test_cyclic_instance_is_incomplete_with_no_picture(self):
        (self.game / 'kit/props/test_piece.tscn').write_text('''[gd_scene format=3]
[ext_resource type="PackedScene" path="res://kit/props/test_piece.tscn" id="self"]
[node name="Cycle" instance=ExtResource("self")]
''')
        self.fails('cyclic scene instance')
        out = self.root / 'cyclic-report'
        with mock.patch.object(run, 'REPO', str(self.root)), contextlib.redirect_stderr(io.StringIO()):
            code = run.main(['example', '--no-render', '--out', str(out)])
        report = json.loads((out / 'report.json').read_text())
        self.assertEqual(code, 1)
        self.assertFalse(report['complete'])
        self.assertIn('cyclic scene instance', report['scene']['error'])
        self.assertEqual(report['pictures'], [])
        self.assertEqual(list(out.glob('*.png')), [])

    def test_equal_y_kit_overlap_retains_scene_order_without_changing_legacy_tie(self):
        # The right-hand piece is authored first, then the left-hand one. X sorting
        # would reverse the intended last draw at their shared overlap pixel.
        ground = np.zeros((8, 8, 4), np.uint8)
        red = np.full((3, 3, 4), (255, 0, 0, 255), np.uint8)
        green = np.full((3, 3, 4), (0, 255, 0, 255), np.uint8)
        right = SN.Sprite('right', 'right', (4, 6), (3, 3, 6, 6), 0, True, red, 'Props/right', draw_order=0)
        left = SN.Sprite('left', 'left', (3, 6), (2, 3, 5, 6), 0, True, green, 'Props/left', draw_order=1)
        z = SN.Zone('ties', (8, 8), ground, [right, left])
        np.testing.assert_array_equal(SN.composite(z)[4, 4, :3], (0, 255, 0))
        right.draw_order = left.draw_order = None
        np.testing.assert_array_equal(SN.composite(z)[4, 4, :3], (255, 0, 0))

    def test_unsupported_ground_and_empty_composite_fail_closed(self):
        self.text = self.text.replace('terrain_ground.gd', 'another_ground.gd')
        self.flush()
        self.fails('no supported ground')
        with self.assertRaisesRegex(SN.SceneIntakeError, 'invalid composite extent'):
            SN.composite(SN.Zone('empty', (0, 0), None))

    def test_runner_writes_incomplete_report_and_exit_one_before_any_picture(self):
        out = self.root / 'report'
        err = SN.SceneIntakeError('kitlab', 'stale baked-ground input hash')
        with mock.patch.object(SN, 'load_zone', side_effect=err), contextlib.redirect_stderr(io.StringIO()):
            code = run.main(['kitlab', '--no-render', '--out', str(out)])
        report = json.loads((out / 'report.json').read_text())
        self.assertEqual(code, 1)
        self.assertFalse(report['complete'])
        self.assertFalse(report['scene']['complete'])
        self.assertIn('stale baked-ground', report['scene']['error'])
        self.assertEqual(report['pictures'], [])
        self.assertEqual(list(out.glob('*.png')), [])

    def test_runner_registry_failure_writes_incomplete_report(self):
        out = self.root / 'bad-registry-report'
        for content in ('{invalid', '[]'):
            with self.subTest(registry=content):
                with mock.patch.object(run, 'REPO', str(self.root)), contextlib.redirect_stderr(io.StringIO()):
                    (self.game / 'data/zones.json').write_text(content)
                    code = run.main(['example', '--no-render', '--out', str(out)])
                report = json.loads((out / 'report.json').read_text())
                self.assertEqual(code, 1)
                self.assertFalse(report['complete'])
                self.assertIn('cannot read zone registry', report['scene']['error'])
                self.assertEqual(report['pictures'], [])


if __name__ == '__main__':
    unittest.main()
