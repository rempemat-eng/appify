# The world editor

## Status (10 November, faults and tools updated 11 November): what works, what does not, and the decision

This section was rewritten after driving the editor for real: the dock's own handlers and the plugin's canvas input were run inside a Godot editor process on an existing kit zone, and then used to build a new one-screen zone, which was loaded in the game and played with real key and mouse input. Each line says how it was checked.

**Can a zone be built in the editor end to end today? Yes, as a lab zone of one screen. Not yet as a zone that ships.**

The proof is `editor_glade` (`game/kit/zones/editor_glade.json`, `game/zones/editor_glade/editor_glade.tscn`): lawn, a path with a bend and a spur, a pond, eleven props, two spawns, a door, a sign to read and a camp of three mosslings. It was built with the dock in about 20 actions, validated, saved and exported. In the game it plays the sample quest from start to finish (read the sign, clear the camp, read the sign again, 40 Glint) and the door leads to the next zone. It stays in the repo as a regression fixture and is not in `data/zones.json`.

### What works today (checked)

| What                                                                                                                                                                                                                                                                                  | How it was checked                                       |
| ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------- |
| Open a kit zone, the dock lists 12 materials and 226 pieces                                                                                                                                                                                                                           | Editor run on `kitlab`                                   |
| Paint ground with the brush, the rectangle and the route tool; one undo per gesture                                                                                                                                                                                                   | Editor run, canvas input; GdUnit                         |
| Place a piece by clicking; the rules refuse a bench on a path and an oak in the pond, with the rule's message                                                                                                                                                                         | Editor run on the new zone                               |
| Undo and redo of every dock action                                                                                                                                                                                                                                                    | Editor run; GdUnit                                       |
| Move and delete a placed piece with Godot's own tools, with the walk mask, shadows and previews following                                                                                                                                                                             | Editor run before and after the fix; GdUnit              |
| Spawns, doors, talk areas, villagers, restore sites and camps placed from the dock with one click, then edited in the inspector                                                                                                                                                       | Editor run; GdUnit                                       |
| Save, reopen, export: the plan round trip loses nothing, actors included. For `editor_glade`, plan to scene to plan gives the same bytes. The four older plans come back equal in data with their keys in another order, so the first Save and export plan rewrites each of them once | Editor run, the command-line tool, GdUnit                |
| Validate zone runs the full Python validator and lists faults before advice                                                                                                                                                                                                           | Editor run                                               |
| Bake ground paints the shipping ground with the woodland's painters: 15 to 19 seconds for one screen, beside the editor (it stays usable, shows progress and can be cancelled)                                                                                                        | Editor run on the new zone                               |
| The zone loads in the game; the pond, the props and the zone edge block; the path is open; the quest and the door work                                                                                                                                                                | Played with real input under Xvfb, about 100 seconds     |
| The walk mask is the same from Python (`walk.py`) and from Godot (`walk.gd`) on all five kit zones                                                                                                                                                                                    | Cell by cell comparison; a shared fixture now holds both |

### What does not work, or is missing

1. **Nothing in the library is approved.** All 263 usable pieces are `candidate` (one is retired), so in an ordinary zone the palette is empty and every paint or placement is refused. Only a zone marked `lab` can be authored. A zone that ships needs Matt's approval of every material and piece it uses. This is a decision, not a code fault.
2. **Height and water flow are painted with brushes (11 November), but stairs, falls and decks are still pieces to place by hand.** The tier brush sets a cell's height (0 to 3); the game derives the faces and the walls from it. The flow brush puts one of eight directions on water. Neither brush checks the whole stream: an arrow that runs onto dry ground or uphill is named in the status line and left for Validate zone.
3. **Pieces do not carry their function.** A sign piece is a picture and a solid. The talk area is a second click (the Gameplay row). The `function` block in the piece file is not wired, and a piece's `stage` (broken, restored) is stored but changes nothing in the game.
4. **Some things under Actors cannot be held by a plan**: loose sprites, and anything that is not an interactable, villager, restore site, camp or actor scene. Validate now lists them as advice. They stay in the scene and are lost if the scene is rebuilt from its plan.
5. **A sign blocks only its post.** The three signs (`woodland_stone_sign`, `crossroads_waystone`, `crossroads_notice_board`) now have the round post their records give (radius 5 texels at the foot), as a body in the piece scene and as the cells that circle touches in the walk mask. The board and the waystone are drawn much wider than that post. The hand-built Crossroads blocks their drawn base instead; giving the kit pieces a reviewed box is a change to the piece records and is not done.
6. **A new zone starts as live tiles** (the preview look) until it is baked. The bake no longer freezes the editor (11 November).
7. **No frame or resize tools.** The dock cannot change a zone's size, show screen boundaries or preview the camera. A new zone starts from `kit_zone.gd --new`.
8. **Materials stop at the home valley.** There are 12 terrain materials (lawn, path, cobbled road, worn ground, scree, water, earth face, and the Brackens' and coast's five). There is one cliff material, earth, two cells high. No snow, ice, rock ground or rock cliff exists.

### The Brackens' first screen (11 November): a lab for Matt to play

`brackens_lab` (`game/kit/zones/brackens_lab.json`, `game/zones/brackens_lab/brackens_lab.tscn`) is the test named under "Recommendation" below: one screen of the Brackens built in the dock from the Brackens' own candidate pieces. **It is a lab zone. It is not part of the game, nothing leads to it, and no piece in it is approved.** Start it with `--zone=brackens_lab` (`--spawn=west` for the far end). A lab zone is never where the game resumes: the save keeps the zone the player came from, nothing done in a lab is saved, and the HUD shows no quest and no story card there.

What is in it: heath, the Drover's Road (drove) in at the east and out at the west with one bend, a peat cutting, the heather ridge along the north painted with the tier brush (two tiers; nothing climbs it), the shepherd's hut with its peat stack, the drove well, a ruined fold with a cold fire ring, a stone seat, two cairns, a broken peat cart and seven gorse clumps. 16 pieces of 9 kinds, 3 grounds, two spawns, no door, no actor. The region brief puts the drove well about 500 px north of the hut; it stands on this screen so that the screen has one thing that moves.

How it was built: every step went through the dock's own handlers and the plugin's canvas input in an editor process (the route and rectangle tools, the tier brush, single placements, the Gameplay row, Validate, Save and export). It shows live tiles: no ground was baked, because a bake is a new picture.

What building it showed:

- **The Brackens' drystone wall cannot stand in a valid zone today, so the screen has no wall and no fold.** A wall run must close into a loop (an end at the zone's edge is a fault), a closed loop must hold stock and a trough, and the 59 pieces hold neither. With the farm's sheep and the village trough the dock still cannot fill a fold: the trough is refused until stock is near and the sheep are refused until a trough is in, so neither can be placed first. A first build with an empty fold failed Validate zone (`rules.enclosures`), and the fold was taken out.
- **The fence run could not draw a drystone wall at all.** It named every cell `fence_<style>_<joins>`; the wall's cells are `wall_drystone_<joins>`. Fixed: the run takes the library's own name for the style and the joins. A gate then needs a fixed order (the ring first, the road under the gate's three cells second, the gate on the run third), because a wall cell is refused on a route and a gate is refused off one.
- **The heath has no picture for a tier's side or back.** Only a south face is drawn. A bluff with a side in view has an invisible wall along it, so the ridge runs off the screen at both ends and the south bluff of the gap was left out.
- **Validate zone reports 15 faults on this screen, all piece data.** 13 are `size_cells disagrees with art size on the cell grid`: a piece with a size class has its footprint (`size_cells`) held to its art box as a fault, where an unclassified piece gets advice. One is the stone seat, larger than the bench class. One is the cart, whose spec names a kind (`cart`) the size guide does not have. The validator used to report 29: it looked up the whole size spec ("bush (41 to 81 tall, 44 to 115 wide)") instead of its head word, as `scripts/review/scale.py` does; that is fixed (16 false faults across 61 pieces of the library). The piece data is not changed here.
- The 59 hold no animal, no tree and no person: the screen has no sheep, no pine and nobody at the hut.

### The Frostline (11 November; round 2 on 12 November after the audits of #478): the first quest zone built this way

`frostline` (`game/kit/zones/frostline.json`, its design and quest bindings in `game/data/plans/frostline.json`, the scene `game/zones/frostline/frostline.tscn` from `kit_zone.gd --plan`) is two screens on two shelves. The Col Path comes in from the south. On the lower shelf are the Col hut and its yard, with the warden at the door, and the tarn's outlet under a footbridge. A granite step 32 px high crosses the zone, climbed by a stair. On the upper bench are the frozen tarn, with its ice-cut and the ice-cutter's sledge, and the High Fells' moraine under the headwall's crags, where the shardstruck ibex are. **It is a lab and is not in `data/zones.json`**: every piece in it is a candidate, and in the shipped build nothing leads to it. A playtest opens it with `--try-zone=frostline` (debug builds; `core/zones.gd`), as `game/tools/routes/frostline.txt` does from a save at the top of the Col Path. **The test build** (Matt, 22 Nov: "Yes, test build first"; `core/test_build.gd`, `data/test_build.json`) plays it as a real zone before its art is approved: an export with the custom feature `test_build`, or `-- --test-build` in a debug build, puts it in the zone table, so the woodland's north door (`Doors/ToFrostline`, at the north edge by the rill's head, to spawn `woodland`) opens when Moss's *Bread for the Col hut* starts, and the shard crows (`Actors/ColCrowsCamp`, `zones/woodland/col_crows_camp.tscn`, two rushers and a shooter in the woodland creatures' looks) wake on the upper lawn by the stair. Both wait for `zone_built:frostline` and the quest, so in the shipped build the door stays shut and the camp stays hidden and switched off. The Frostline autosaves, shows its card and its quest there, a corner tag says "test build: unfinished art", and the test build keeps its own save (`user://test_build_save.json`, first a copy of the real one, which it never writes). `game/tools/routes/col_path.txt` plays it from the end of the slice. The scene review knows such a door: one to a zone of `data/test_build.json` gated on `zone_built:<that zone>` is shut in the shipped build, so it is no finding, and its spawn is checked in the test build's scene (`scripts/review/scene.py` `check_wiring`).

- **Ground**: four materials, `snow`, `snow_trod`, `moraine` and `ice` (not walkable), with their own fills in `scripts/art/kit/fills.py`. Their transitions use their own edge painters in `scripts/art/kit/edges.py`: the snow's lip over the trod, snow thinning over the moraine, a snow cornice over a granite bank, and the ice's cut edge. Only the kit's input hashes moved; no existing fill or tile changed a pixel. Like the Brackens lab, the Frostline shows live tiles, because bake.py would paint an unknown painter as lawn.
- **The step is pieces, not tiers.** The kit derives every tier face in its one face material, earth. A granite face would be a change to the shared renderer, so the step is drawn as `frost_rockface`, `frost_rockface_short`, `frost_icefall` and `frost_rock_stair` pieces. They block movement like a face and leave the stair open. Since round 3 every panel of the step stands on one row, so its top is level, and its blocks run across the panel edges; the face has three plain looks placed so no two neighbours match, and its end looks are kept for a tier's real ends.
- **Pieces** (`scripts/art/kit/sets/frost.py`): snow is modelled as solids lying on what faces the sky. The set holds the Col hut at the Frostline hut scale (door 87 art px, eaves 123), four conifer silhouettes from the woodland pine's tiered painter plus a snag, and granite boulders, stones and crags. It also has the granite cairns, the climbers' fire ring, the sledge and the cut-ice stack, the warden's yard, the Col Path's markers and the footbridge. Shadows are ellipses no wider than the footprint and a tenth, thrown east and down. The trees cast their crown shadows.
- **Not drawn (stand-ins, not placeable)**: the hut warden and the ice-cutter have no cast and speak from the hut's door and the sledge. The ibex use the woodland creatures' looks. The ice caves are not built, so Under the snout waits for `zone_built:ice_caves`.
- **To ship it**: Matt's approval of the Frostline set, then `lab` off and the zone listed in `data/zones.json`. The woodland door hookup is deferred: its geography (the Col Path at the garden's trail gate, valley-plan.md) is Matt's decision.

### Open faults (not fixed)

- **`walk.gd` still looks up a saved process id** if one reaches a scene (`_ground_owner`). The dock no longer saves one.
- **The fold ruin's side walls can be walked through** (its only box is the back wall), and the notch in the Brackens lab's ridge looks open but has an invisible wall at its mouth (the heath has no tier-side picture). Piece data and art; found by the audit of #471.

### Faults found and fixed on 11 November (wave 2)

Each has a test that fails on the old code unless it says otherwise.

- **The committed `woodland_kit.tscn` was behind the woodland it copies its actors from** (fixed in #472). Since #463 Hale stands at (600, 1296) in the woodland and stood at (800, 1330) in the committed kit scene, with the camp and the `crossroads` spawn also at their old places. The scene is rebuilt from its plan, and `test_the_kit_woodland_has_the_woodland_s_people_spawns_and_doors` (`game/test/test_world_fixes.gd`) now compares the copied Actors, Spawns and Doors with the woodland's, which the scene-and-plan test could not see. After moving anything in `woodland.tscn`, rebuild: `$GODOT --headless --path game -s tools/kit_zone.gd -- --plan=res://kit/zones/woodland_kit.json`.
- The first dock edit on an older lab scene added a `KitWalk` node that undo did not take out. The node now joins the scene inside that edit's own undo action. Checked in the editor on `kitlab`: paint, undo, and the scene's text is the one it was.
- **A zone that had been saved once could not be edited without errors.** `walk.gd` was not a tool script, so the `KitWalk` node of a reopened zone was a placeholder in the editor: every edit raised a script error instead of refreshing the walk mask, and the walk export after a bake failed. Found on 11 November while driving the tier brush on `editor_glade`; the 10 November runs had only edited zones whose walk node was made in the same session. The test for this one reads the script's tool flag; the fault itself only shows in an editor process.
- `kit_zone.gd --new --ground=water` is refused: a new zone needs ground somebody can stand on.
- `kit/terrain/materials.tres` and `tiers.tres` carry their own ids (written by `scripts/art/kit/build.py`, derived from their paths), so the editor no longer invents one.
- A baked ground that is out of date stays out of date through a save and a reopen (`baked_stale` on the ground).
- The bake froze the editor for its whole run. It is a separate process now: the dock shows the painter's last line and the seconds, the button reads Cancel bake, and closing the editor stops it. Checked in the editor: over 2,000 editor frames during one 15 second bake, an edit accepted meanwhile, cancel, then a full bake that binds and saves.
- The three signs had no body in their piece scenes while the walk mask blocked their whole 2 by 2 footprint (see point 5 above).
- From the audit of #471: an edit made while the painters ran was lost from the picture, and the picture was then marked current and saved. The bake now compares the zone's plan at its start and its end; if the zone changed, the picture is bound but stale (not shown) and the scene is not saved over the edit.
- From the same audit: a cancel during the picture's save left a 0-byte `ground_baked.png` that the scene named. `bake.py` writes the picture beside its name and moves it into place whole, so a cancel never leaves a partial picture; the cancel also removes the temporary file the killed painter could not.
- One start of a lab zone made it the save's zone, so every later start opened inside it, with no door out, under the woodland's banner and quest. A lab is never where the game resumes, nothing is autosaved there, and the HUD shows no quest or card in it. A save that already names a lab is written once, at the start, with the woodland as its zone, so the next start opens there.
- A zone never edited (no walk node) baked without `walk.txt`. The bake derives the mask from the ground itself now.
- The tier brush said "Painted tier 0 on 1 cells" for a stroke that changed nothing; land painted over water left the water's flow arrow behind (now removed in the same undo step).
- A bake job nobody holds any more (the editor closing mid-bake) stops its process.

### Faults found and fixed on 10 November

Most have a test that fails on the old code (`game/test/test_world_editor_authoring.gd`, `scripts/art/kit/test_walk_coordinates.py`). Four could only be checked in a running editor, before and after, because they live in the editor plugin: the first bake, the dock keeping its zone after a delete, the pinned status line, and the abort at exit.

- Once a brush was picked there was no way to put it down: every click placed another piece, so a placed piece could not be selected or moved on the canvas. The dock has a Select button and Escape does the same.
- A second click on one spot stacked an identical piece under the first.
- Moving or deleting a piece with Godot's own tools left the walk mask, the shadows and the baked preview stale.
- A zone saved after a dock edit made every fresh game that loaded it log an engine error (a process id saved in the scene).
- A zone's first bake was reported as failed although it had succeeded.
- Actors could not be authored: anything added under Actors was dropped when the scene was rebuilt from its plan. The plan now has an `actors` list.
- Placed pieces and enemies were saved as copies of their scene's values, not as instances.
- Python's walk mask left out the walls on tier edges (204 cells in `kitlab_tiers`, 122 in `woodland_kit`). Two committed `walk.txt` files were also out of date (`kitlab` by 10 cells, `woodland_kit` by 104); `kitlab_tiers` changed only through the new tier walls.
- The player could walk off the edge of a kit zone into empty space. A zone built from a plan now has walls round it, and a plan whose door, spawn or actor lies outside the ground is refused, because the walls would shut it out. The four older lab scenes get their walls when they are next rebuilt from their plans.
- The status line sat below three lists, off the screen, so a refusal could not be read. It is now pinned at the top, and a result (a saved plan, a bake) is no longer wiped by the palette refresh that its own files cause.
- Deleting the selected piece emptied the dock and blamed the library.
- The editor aborted when it closed (exit 134, "corrupted size vs. prev_size in fastbins") after any session in which a piece's ghost had been checked. The plugin started a worker task for the ghost's validator and never waited for it; even an empty task left like that corrupts the heap at shutdown. It is older than this work (it happens on the add-on as merged in #417). The plugin now waits for the task. Before: 4 of 4 runs aborted. After: 0 of 6.

### Building the Frostline (about four screens) in the editor

| Need                                     | Today                                                        | Missing                                                                                                                               |
| ---------------------------------------- | ------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------- |
| Ground materials                         | None for the region: no piece carries the Frostline's biome  | Snow, ice, alpine turf, rock ground and their transitions: about 5 materials and 10 transitions, each through the library gate        |
| Height                                   | One earth face, two cells per tier, derived under south rims | A rock cliff of 32 world px and more with its own face strip (the kit holds one face material), a tier brush in the dock, rock stairs |
| Props and structures                     | The 17 Frostline records are concepts, none built            | Conifers, the bothy, the cave mouth, cairns, about 15 to 25 pieces                                                                    |
| Placement rules                          | The relation engine and the validator are general            | Nothing new in code; the new pieces need their roles and relations                                                                    |
| Doors, spawns, talk areas, camps         | Now in the dock and the plan                                 | Nothing                                                                                                                               |
| The region's own verb (cold and shelter) | Any actor scene can be placed (`kind: scene`)                | The cold and shelter areas themselves, which are game code                                                                            |
| Conditional states                       | `if` on a door and on an actor                               | A piece's `stage` does nothing yet                                                                                                    |
| Size                                     | `woodland_kit` is 40 by 72 cells and works                   | Screen guides in the dock                                                                                                             |

The editor code is a small part of that. Most of it is art (materials, the rock cliff, props) and approvals, and that art is needed whichever tool lays the zone out.

### Recommendation for Matt's open decision

**Keep the generators for the three zones that exist. Lay out M1's new zones in the editor, but only after two things are true, and decide zone by zone until they are.**

1. The zone's materials and pieces exist and are approved. For the Brackens that is mostly an approval: 59 pieces and 3 materials are built as candidates. For the Frostline it is new art.
2. The dock can paint tiers. That is the one missing tool a mountain zone cannot do without, and it is about a day of work.

Why not adopt it for everything now: the editor has built one screen of flat valley ground, nothing approved exists, and the Frostline's ground does not exist in any tool. Why not shelve it: the layout, the rules, the wiring, the save format and the game runtime all held up when driven for real, and the faults that would have stopped a person were small and are fixed. One screen took 20 dock actions and a 19 second bake. The same screen from a generator is a Python file and a render for every change.

The cheap test that settles it: build the Brackens' first screen in the editor from its candidate pieces, as a lab, and let Matt play it. If it reads as well as a generated zone, approve those pieces and carry on in the editor. If not, the Brackens go to a generator and the editor is shelved with nothing lost but that screen.

The sections below describe the design (27 October onwards). Where they say "not yet", the list above is the current state.

## Why

Matt, 27 Oct 13:40: "you dont need to draw every piece of path, water etc. individually all the time if you first create paths, water, lawn, sandy desert, stony mountain terrain and other background parts and perfect them ... like in a simulation game you can then pretty much plant these parts in the scenery, make some adjustments here and there to make it fit better and you're done ... you create a prop, path etc. that can be placed on the soft grid, you save it and you can use it any time".

13:43: "when creating the prop/background in the first place you need to make sure it adheres to the standard before you apply it everywhere". He also said the first terrain list "is not everything the game needs, that needs to be expanded later". He asked how ChatGPT (Codex) can take the mechanical work so Claude's tokens go to the art.

13:46: "put a lot of care into all the info each prop/part has stored (size... on the grid, where can/cannot be placed, shadow, does it tie into the story/a character, does it have a special feature/functionality ...)".

Today each zone's ground is one picture painted by Python (`screen.py`, `town.py`, `undercroft.py`), and every fix repaints it. The editor replaces that with a library of perfected pieces placed on the soft grid. The painters stay. They now paint pieces once, not zones.

## Architecture

```
game/kit/pieces/<kind>/<id>.json      the library: one piece per file (schema: game/kit/schema/piece.schema.json)
        |  python3 -m scripts.art.kit.build     (paints only what changed; the soft-grid painters)
        v
game/kit/terrain/                     fills, transition tiles, palette, materials.tres, manifest.json
game/kit/props/<id>.tscn              prop scenes generated from their piece (scripts/art/kit/props.py)
        |
        v
zones/<zone>/<zone>.tscn              a Zone: Ground (TerrainGround + Cells TileMapLayer), Tiers, Water,
                                      Decals, Props (piece instances), Actors, Spawns, Doors
        ^  game/tools/kit_zone.gd    <->  game/kit/zones/<zone>.json   (the compact plan; round trip)
        |
validator: the ground rules (scripts/review/ground_rules.py) on the scene's cell and piece metadata,
           live in the dock while placing, and in check:godot / review:scene before a PR
```

The data is authoritative. A zone holds which material is in each cell and which piece stands where. Its pictures are derived from that data. The live tiles show while it is edited, and the baked ground (`bake.py`, kept current by `check:kit`) ships. So a fix to a piece or a painter reaches every zone at its next bake, without anyone repainting it by hand.

## The kit: terrain

### Dual grid, not the 47-tile blob

The logical layer (`Cells`, a Godot `TileMapLayer` with `kit/terrain/materials.tres`) holds one material per 24-texel cell (8 world px). The picture is drawn on a second grid, offset by half a cell. Each display tile is centred on a cell corner and shows a quarter of each of its four cells. Its look depends on 4 bits (which corners hold the upper material), so a material pair needs 16 tiles (14 transitions) where a blob set needs 47.

Why dual grid:

- **It is the soft grid's own geometry.** `softgrid.py` already traces a plan as "the cell mask laid on the texel grid" (its dual-grid outline). Outlines run along cell lines through the middle of display tiles, so a rounded corner (0.4 cell outer, 0.25 inner) sits whole inside one tile.
- **It is simpler.** With 16 masks, lump profiles per crossing are affordable, and so are many material pairs.
- **It handles several materials at a corner.** Materials are layered by priority (turf over a path, a path over sand). Each higher material is laid over the one below it with its pair's tiles, so three materials meeting at a corner need no special tiles.
- **Painting is ordinary.** People paint cells, not edge tiles. The editor needs no peering bits.

Godot's built-in terrain autotiling (corner matching) works on the cell grid itself and puts a coloured tile in each cell. It cannot offset the display by half a cell, and it cannot draw a fill by world position. Both are needed below, so the logical layer uses Godot's TileSet and painting tools while the picture comes from the kit's shader.

### Fills: one perfected texture per material, never repeating

A material's inside is painted once by its soft-grid painter as a periodic texture, 768 texels square (32 cells; `scripts/art/kit/fills.py`). Its right edge runs into its left edge and its bottom into its top, so it tiles without seams.

It is laid by world position (texel mod 768), so every cell shows a different part of it and nothing repeats within a screen: the screen is 960 texels wide, the period 768, and props and decals break it further. The lawn and the path are `softground.lawn` and `softground.dirt` made periodic in three ways:

- noise on a wrapped lattice;
- wrap-around morphology;
- every tuft, blade, flower and pebble stamped at all nine periodic copies.

The look is the approved woodland's, painted by the same recipes.

### Transitions: operations, not colours

A transition tile (`scripts/art/kit/edges.py`) does not store colours. Each texel is an operation on the palette codes under it:

| Op            | Meaning                                                                   |
| ------------- | ------------------------------------------------------------------------- |
| keep          | show what is below                                                        |
| upper + delta | the upper material's fill, stepped along its own ramp                     |
| delta         | what is below, stepped (the shadow under the turf's north lip, a lit row) |
| absolute      | a palette code (kept for kerbs and banks)                                 |

So one tile fits any position of the fills and any lower material of its class, and light and shade stay on the house ramps (`palette.step`).

The lawn-over-path tiles draw `softground.sunken_edge`'s bands along the outline:

- the turf's dark underside and a row of shadow on the dirt under a north lip;
- the lit south lip;
- the shade at a west edge and the lit east turf;
- the turf thinning (a tone down) at the edge.

**The outline.** Along every cell edge between two materials, the outline is displaced by a lump curve: one of four smooth profiles over the whole cell edge (24 texels, lumps 12 to 24 long and 1 to 3 deep, out, in, out-then-in, leaning), chosen by a hash of that cell edge's place. A cell edge is split between two display tiles at its middle, and both draw the same curve, so lumps run across tile borders with no seam and no flat stretch.

The curves meet at zero at the grid vertex in a tile's middle, and the corners are rounded there with radius 9 texels outer and 8 inner. That is the largest that leaves the border strips untouched (10 broke the seams); eastward-edges.md asks for 0.4 and 0.25 of a cell. With the turf's bands it reads as about 6 texels, which is Eastward's 4 to 5 px corner (`05-round-corner`) at the same character height. A lane turning reads as a rounded bend, and a single lawn cell inside a path is a rounded turf patch.

A mask's tiles are its crossings' profile combinations: 16 per mask, 256 for the two diagonal saddles, 704 for a pair (`edges.layout`). Everything in a tile follows from its mask and its profiles, and `test_kit.py` checks the border strips of every tile against each other.

**Dressing.** What is random (tufts on the south lip, blades hanging from the north lip, pebbles across the edge) is not in the tiles. It is edge dressing (`scripts/art/kit/dressing.py`): small decals from softground's own tuft and pebble recipes. Each cell edge of a dressed pair gets at most one, chosen by a hash and seated on the lumped outline. The transition's piece sets the density and the decal lists. Godot (`world/terrain/terrain_dressing.gd`) and `compose.py` place them identically.

**Fills per look.** The woodland path is calm packed earth. It uses `fills.dirt` with the clods' joints in the damp sibling at the body's tone, few lit rims and sparse stones. The cobbled look (most joints showing dark) is its own material, `cobble_road`. Ruts follow a route's direction, so they come with the route tool as decals, not with a fill.

### The renderer

`game/world/terrain/terrain.gdshader` draws a `TerrainGround` node's whole rectangle in one pass:

1. Read the four cells round the texel's display tile.
2. Sort their materials by priority.
3. Start from the lowest material's fill.
4. Apply each higher material's tile operations, from the tile chosen by the pair (that material, the one below), the mask of cells at its priority or higher, and the crossing profiles.
5. Look up the palette.

`scripts/art/kit/compose.py` is the same algorithm in numpy, so Python sheets, `review:scene` and the tests see the pixels Godot draws. It is live in the editor (`@tool`): paint a cell and the edge redraws at once.

The cost is a few texel fetches per texel, and one draw call. Memory per zone is a cells texture of a few KB, plus the shared kit: about 2.4 MB of fills per 4 materials, and about 1.6 MB per transition once its atlas is decoded.

### What each tile carries (metadata)

Per material (the piece's `terrain` block, mirrored into `materials.tres` custom data, so `get_cell_tile_data(c).get_custom_data("walkable")` works):

- `material` (piece id), `material_id` (stable, stored in zones) and `priority`;
- `walkable`;
- `surface` (turf, earth, stone, paving, sand, snow, rock, water, wood);
- `route` (a route surface: benches and lamps relate to its edge);
- `water` (body still, stream, river or sea; depth; whether cells carry flow).

Per cell, beyond the material:

- the **tier** (height level, a second channel of the cells texture);
- the **flow** direction on water cells (a third channel).

Both are painted on their own layers (`Tiers`, `Flow`).

### Tiers, faces, stairs

Raised ground is painted as tier numbers per cell: the `Tiers` TileMapLayer (`kit/terrain/tiers.tres`), or the plan's `tiers` rows. Tiers are whole cells with one height each (ground-rules 1). Nothing else about a face is painted.

**Faces are derived.** Under every south rim, the next two cells of the column (16 world px, the high ledge of eastward-edges.md 2.1) become the `earth_face` material on the lower tier, two more for each further tier. `TerrainGround._derive` and `compose.derive` do this identically.

**Higher tiers lie over lower ones.** A layer is a material on a tier, and its priority is tier x 256 + the material's priority. So:

- the plateau's turf lies over its face;
- the face lies over the ground at its foot;
- the plateau lies over lower ground at its sides and back.

**A face is a strip.** `fills.face_strip` is periodic across, and the shader indexes it by the texel's depth below the rim (it counts the face cells above it):

- the under-lip shade;
- clods wider than tall, lit at their upper left;
- roots;
- a dark foot with pebbles.

**The transitions follow the lumped outline:**

| Transition                                  | What it draws                                                                                                                                                          |
| ------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `lip` (turf over its face)                  | the turf's darker last row, a lit row behind it, the rim line and the under-lip line                                                                                   |
| `foot` (a face over any ground, `*`)        | the dark foot band, the ground's first row in shade, the side bands at the face's ends (lit facing west, in shade facing east, the darkest line broken on the outside) |
| `tier_side` (turf over any lower tier, `^`) | the plateau's west and east walls seen edge-on, and its back rim                                                                                                       |

Their bands are keyed to the cell configuration, never to stray texels, so the border strips stay canonical (test_kit).

**Stairs are pieces.** `log_steps` is `softground.log_steps` as a structure two cells wide. Its deck makes the face cells walkable. `rules.stair` holds its head flush with one rim and its foot on the lower ground, and `rules.tier_route` refuses a route that changes tier without one.

**Walking.** Walls stand on every tier edge between walkable cells, except across a deck.

The lab is `kit/zones/kitlab_tiers.json` (`--zone=kitlab_tiers`): a plateau with a spur, a knoll two tiers up, a path climbing by log steps, a pond.

**Not yet:**

- the rock cliff (32 world px and up), a material with its own strip;
- the low ledge (12 world px), which needs a face 1.5 cells tall;
- the raised turf's warmer light (softground.ledge's lit top);
- falls.

### Water

`water` is terrain with a `water` block. Its fill is `softground.water`'s body made periodic: a calm tone, soft sky patches, sparse ripple lines and glints.

**Depth** is drawn per texel from the true distance to the shore cells within two cells (`compose.water_delta`, the shader's `water_delta`):

- a darker band under a north bank, stepping back through a checker;
- darker again in the middle of wide water;
- lit shallows along the other shores.

The bands follow the shore's shape and wander off it by up to 7 texels with a smooth periodic noise (`kit/terrain/noise.png`), so they never show the cell grid.

`bank` draws the shores, as the woodland's painted river had them:

- **Under a north bank:** an earth face 6 rows tall (a lit top, two courses of clods hashed from the cell edge, a wet dark foot), the light waterline, and two rows of shade on the water.
- **On a south, east or west shore:** no face (eastward-edges.md 5.3a). The grass lip over the water, lit, then the rim: a texel of wet earth (`earth_cool` 1) and the water's mid tone running on into the lit shallows.

`path_over_water` uses the same painter.

The dressing adds clumps of rushes standing in the shallows off a south shore and the sides (`rushes_*`, `softground.rush`). It also adds bank stones (`bankstone_*`, `props.boulder4` small) set on the north banks only, so no stone stands in the water. A boulder stands in water only when placed as a stepping stone. A stream keeps its width through a meander (`woodland_kit.keep_width`), and one-cell notches and spurs are smoothed out of any body of water (`smooth_cells`).

**Crossings.** A route crosses water only on a deck: `woodland_footbridge` is `softground.footbridge` as a structure (`rules.route_water`, `rules.deck`).

**Falls.** Where water crosses a south rim, the face under it must be covered by a fall piece (`rules.water_fall`). `waterfall_2` and `waterfall_3` are the woodland's painted fall (`structures.fall_sheet`): the glassy tongue and the bend line at the rim, the falling sheet with streaks, and where it lands `rocks.plunge`, the same foam the woodland's fall draws (broken clumps in 4 to 5 tones within the foot plus 8 px, flecks, spray on the water, ripple arcs, a churn in every frame). Each covers a channel two or three cells wide over the two-cell face. Below a fall, `water_over_earth_face` carries the water down the face.

**Not yet:**

- flow per cell and its animation (the ripples are static);
- the fall's animated strip.

## Baking the ground: the painted woodland is the bar

Matt, 27 Oct 17:00, on the woodland before and after: "i prefer the water, paths, shadows of the trees before (left). can you not create elements in the editor that mirror that level of detail?" Yes, and the hand-painted woodland is the bar, not a target to approach.

**Why the tiles alone could not.** Tiles cut from a painter's work must agree at every border, so whatever crosses a border has to be fixed per edge. The painters that drew the woodland work on a whole outline at once instead. That covers the bank's face of clods, the depth band that follows the shore, the ripples along the flow and the grass lip hanging in lumps. Forced into tiles, they became the simplified versions Matt rejected.

**So the editor keeps two pictures of one zone.**

- **The live tiles** (the shader above) are the preview while cells are painted.
- **The baked ground ships.** `python3 -m scripts.art.kit.bake <zone>`, or the dock's **Bake ground** button, takes each material's whole outline from the zone's cells on the soft grid (`softgrid.shape`, lumped and rounded). It then runs the painters that drew the woodland with their own parameters, which each terrain piece's `terrain.paint` block holds:
  - **Lawn:** `softground.lawn`.
  - **Path and worn ground:** `softground.dirt`, the cobbled packed earth with its clods, then `sunken_edge`: turf lobes, the shadow under the north lip, the lit south lip, tufts and stones.
  - **Water:** `softground.water`:
    - the north bank's earth face under the grass lip;
    - the light waterline;
    - the depth band;
    - ripples along the flow;
    - lit shallows, rushes and bank stones.
  - **Raised ground:** `softground.ledge`, the plateau and cliff swatches' painter:
    - a lit band and the grass lip rounded over the face, with hanging tufts;
    - the shadow under the lip;
    - clods of varied size, darker towards the foot, with roots;
    - a foot band with pebbles and weeds;
    - side faces at the ends;
    - the cast shadow on the ground below.
  - **Scree:** `screen.scree`.
  - **Trees:** the tree's crown mask (`props.crown_shadow`), laid with its steps as the runtime lays it, so a baked tree's shadow and the same tree's live one agree (SUN2; Matt, 28 Nov: "Yes, switch it"). It replaced `screen.tree_shadow_hd`'s ellipses with sun flecks. On water a shadow darkens within the water's own ramp and stops at its shade tone (`volume.WATER_SHADE`, the deep thread's tone 1), never the navy under a north bank. A crown's shade keeps each material's own marks (`volume.lay_levels(soft=True)`; the detail and logic audits of #548). On water, a lit band or streak (tone 3 and up) steps one tone, the deep thread (tone 1) stays, and the body (tone 2) becomes a 50 % checker of tones 1 and 2 on the parity of the river's own depth fade, so a shaded stretch is never one flat slab. On packed earth or path every texel steps one tone, rim and core alike, and never goes below tone 1 (which stays the lip's and the contact lines'), so a clod's face and its joint stay a tone apart and the clods read under the shade; two steps with that floor merged them into one flat slab (Matt, 29 Nov). Under a crown the path keeps its own lit clods: the close clods that `screen.ground_detail_hd` lays on a path in shade (its step 2b) follow only the other casts in the kit bake (`path_shade`: they are drawn as under the whole shade, so the random stream and the litter, twigs, clover and mushrooms drawn after them land where they did, and kept only under the other casts); every other caller is unchanged. `screen.py` and `softedge.py` are among the bake's inputs (`bake.SOURCES`). The live view does not cap water or soften earth or path yet: the shader (`terrain.gdshader` `step_code`) and `compose.shadows` still step every ground the mask's full levels, so an edited cell shows the uncapped shade (navy on water, tone 0 on a path) until the zone is baked again. Bringing the runtime into line waits for Matt.
  - **Everything else:** the shadow of its own sprite.
  - **Afterwards:** the woodland's ground detail and lawn dressing.

The bake writes `zones/<zone>/ground_baked.png` and a hash of its inputs (`bake --check` in `check:kit`). `TerrainGround.baked` shows it until a cell or tier is painted. From then on, the live tiles show until the zone is baked again.

A narrow channel keeps its own, smaller rounding and gaussian easing (the woodland rill's). A wide body keeps the river's. Every width shares one bank rule (eastward-edges.md 5.3a): a face only on a north bank, one rim of wet earth and the water's mid tone round every other shore, no walls on the east and west shores. A fall's channel runs straight into its lip at exactly the sheet's width for a cell above the rim, easing into its own banks over the cell above that (`surface.fall_run_in`); no tongue, reed or stone stands there. Stones in the water are laid with their wet contact (`softground.seat_stones`). Raised ground reads on every side: the plateau swatch's calmer, lighter top, `ledge`'s lip, face and side walls, and a back rim (a lit last row with a dark row of earth beyond it). Side bands along the top's west and east edges keep 4 px all the way back. A top two tiers over the ground beside it shows a face four cells high. Worn tracks and paths ease their cell staircases into curves (`shape.smooth`).

### Feature pieces, painted where they stand

Some pieces carry a `rendering.paint` block. The bake paints them into the ground, and their sprite is only the preview:

| Piece                                                                                           | What the bake paints                                                                                                                                                                                                                                                                                                            |
| ----------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `waterfall_1` to `_4`, and `_tall` for a two-tier drop (a face four cells high, the woodland's) | The woodland's cascade: the rock face (`rocks.face`), the stepped slabs either side and the lip ledge (`rocks.rock`), the wet rock beside the sheet, the falling sheet with its streaks (`rocks.fall`), its foam and rings inside the pool. The validator requires one wherever water crosses a south rim (`rules.water_fall`). |
| `log_steps_1`, `log_steps` (2), `log_steps_3`                                                   | `softground.log_steps`: the cheeks of earth either side, treads with depth and shade under each nose, the head flush with the rim.                                                                                                                                                                                              |
| `footbridge_2`, `woodland_footbridge` (3), `footbridge_4`                                       | `softground.footbridge` over the zone's own banks: an abutment in each bank, deck, kerbs, posts and rails.                                                                                                                                                                                                                      |
| `stepping_stones_1`, `_2`                                                                       | Flat stones a stride apart with their wet rings: a footpath's crossing of a rill or a stream. Its deck carries the route (`rules.route_water`, `rules.deck`).                                                                                                                                                                   |

Bends, junctions, pool ends and widenings need no pieces of their own. Each is the painted outline of the whole body, eased where its width changes (`surface.taper`), so a stream widens into a river rather than stepping.

### Widths and variants (Matt, 17:05)

`scripts/art/kit/surface.py` draws over a surface that its painter has already painted across its whole outline. The variants therefore share its palette, clods and edges, and any mix reads as one surface.

**Width classes.** A cell's width is the largest square of the body that covers it, so a junction of two lanes stays a lane:

- **Paths:**
  - 1, a footpath: one worn, dry line down the middle, the turf close;
  - 2, a lane;
  - 3, a road: two wheel ruts, broken, and a grassy crown;
  - 4 and over, a street's approach: compacted, more stones.
- **Water:**
  - 1, a rill: the narrow rounding;
  - 2, a stream: stones standing in it with lit rings;
  - 3 to 5, a river: a shingle bar on the inside of every real bend (not a meander's one-cell step) and a scoured channel on the outside;
  - 6 and over, a wide river or a lake: broad lit shallows and swell lines along the shore.

**Variants.** There is one per cell. A plan's `variants` rows hold them, and the dock's variant brush paints them. Where none is painted, the bake picks by weight and context:

- under trees: leaf litter;
- by water: damp ground and long grass;
- by doors and spawns: compacted earth;
- along routes: trampled lawn;
- on footpaths: the verge creeping in;
- in shallow streams: stones showing through;
- in the trees' shade: long dark tufts (the woodland's rule);
- on river and lake shores: reeds and lilies.

The pick never repeats the variant of the cell to the west or north. The plain surface is exempt and may run on, which keeps the lawn as calm as the painted one (the `lawn` region below). Each variant is drawn as a soft blob round its cells, never their square. A slow tone field shifts the body hue over about 200 texels, so a long path never looks stamped.

| Material  | Variants                                                                            |
| --------- | ----------------------------------------------------------------------------------- |
| dirt path | plain, worn centre, grassy verge, stony, damp with a puddle, leaf litter, compacted |
| lawn      | calm field, clover, daisies, long grass, trampled                                   |
| water     | still, rippled, reedy, lilies, shallow over stones                                  |

`kitlab_widths` shows them all:

- a path network of all four widths;
- a stream with stepping stones, widening into a river under a footbridge;
- the river's bends, then a wide river.

### Measured against the painted woodland

`python3 -m scripts.art.kit.detail_bar` measures `woodland_kit`'s baked ground and the hand-painted woodland's ground in the same regions, all taken from the kit plan:

- **water:** the water cells and a cell of bank;
- **path:** the routes and a cell of verge;
- **shadow:** the trees' crown shadows, laid from their crown masks as the bake lays them (`bake.crown_cast`). Until SUN2 the region was `screen.tree_shadow_hd`'s ellipses; Matt approved moving it onto the crown masks with the same 0.02 flat margin (28 Nov). The lawn region still leaves out the old ellipses;
- **lawn:** the open lawn, held to the painted grain in both directions, so neither busier nor calmer;
- **tiers:** the faces in `kitlab_tiers` against the plateau swatch Matt liked.

The measures:

- **edges:** MEASURE.md's edge share;
- **tones:** distinct colours per 24 x 24 window;
- **flat:** the share of pixels in a 7 x 7 window of one colour;
- **lone:** single pixels unlike all four neighbours;
- **outlines:** teeth, jags (`review/edges.py`) and `ruler`, the share of the outline in straight runs of a cell or more.

A region passes when its edges and tones reach 95 % of the painted, its flat share is at most the painted's plus 0.02, and its outline stays within the painted's plus a small margin. `test_kit.Surface` holds it.

| Region                                          | Edges, painted / kit | Tones       | Flat          | Outline teeth / ruler        | Result |
| ----------------------------------------------- | -------------------- | ----------- | ------------- | ---------------------------- | ------ |
| water                                           | 0.274 / 0.282        | 12.2 / 14.8 | 0.29 / 0.28   | 0.011 / 0.023, 0.13 / 0.06   | pass   |
| path                                            | 0.306 / 0.310        | 14.3 / 14.9 | 0.062 / 0.080 | 0.096 / 0.096, 0.024 / 0.013 | pass   |
| tree shadows                                    | 0.319 / 0.364        | 10.8 / 10.5 | 0.012 / 0.023 |                              | pass   |
| open lawn (held both ways: as calm, not busier) | 0.277 / 0.274        | 8.3 / 8.7   | 0.031 / 0.049 |                              | pass   |
| tier faces (vs the plateau swatch)              | 0.334 / 0.335        | 13.6 / 17.4 | 0.006 / 0.008 |                              | pass   |

**Not yet:**

- The painted woodland's stone slabs beside the fall (its heap) are not a piece yet.
- Its pool is a union of rectangles plus the river's meander, where the kit's is whole cells.
- The bake takes about two minutes for the woodland, so painting a cell shows the preview until the next bake.

## The kit: pieces

Every placeable thing is a **piece**, one JSON file in `game/kit/pieces/<kind>/`. The kinds are terrain, transition, tier, water, structure, prop, decal, effect, spawn and trigger. Terrain pieces are built into the kit's textures.

Props and structures are built into a scene each by `python3 -m scripts.art.kit.props`. It writes `game/kit/props/<id>.tscn` and `index.json`. A prop scene contains:

- a `KitPiece` root (`world/terrain/kit_piece.gd`) at the foot;
- the picture as a `Sprite2D` offset so the foot is the origin (y-sorted by it), with `variant` choosing another picture;
- the solid box as a `StaticBody2D` on the walls layer.

The ground draws the pieces' cast shadows itself, in ramp steps (core two tones down, the outer 2 world px one tone), in the shader and in `compose.shadows` alike. A tree's shadow is its whole silhouette thrown east and south by the one sun (`props.crown_shadow`, saved as `art/shadow_<id>.png`), and a house casts its volume (`props.volume_shadow`).

Every other piece whose `rendering.cast_shadow` has `shape: ellipse` casts by **the footprint rule** (`props.footprint_shadow`, 12 Nov, from the Frostline audit's Z4, reworked after the audit of #479). The light comes from the upper left, by **the one sun** (below), so:

- **One mask per variant.** Every variant gets its own mask (`art/shadow_<id>.png` for the first, `art/shadow_<id>__<variant>.png` for the others), carried in the index's variant entry as `shadow`. `KitPiece.shadow` and `compose.shadows` lay the placed variant's mask. The piece's `shadow.mask` is the first variant's, for readers of the piece as a whole.
- **The base.** Per column, the picture's lowest opaque row where the column stands on the ground (within 6 texels of the foot, or below it), else the foot line (an overhang, a seat between legs). A texel's height is measured from its column's base, so what is drawn below the foot stays on its own row.
- **Contact.** An ellipse centred on the base line under the standing columns (and the low ones between them, such as a seat between its legs, widened to the solid box), not across an open gateway. At least 3 texels (1 world px) show below the picture in the core tone (house-style 6), up to 7 under a wide piece, and the contact runs on east past the base by the sun's throw of its own depth, so a piece reads as grounded at play scale. A fence's or wall's contact is an even strip, not an ellipse, so a run has no scallop.
- **Cast.** The picture's own silhouette, thrown by the sun, closed into one shape on a canvas padded past the closing, so tips keep their full length, and smoothed without taking anything away. Any part of the shadow that shows apart from the picture (a stack's top thrown past a stake, a crate's streak) is dropped.
- **Depth is not height.** Fences and drystone walls (and stiles) cast their ground footprint, the cell's arms (`n`, `e`, `s`, `w`) and junction, swept up the heights of their east-west section, so a north-south run casts a band along its east side. Each arm runs on past the cell (`RUN_ON`) before the ramp and the band is then cut back to the cell, so a cell carries its run's core and rim and a run laid cell by cell is one band, with no rim at the seams (`test_kit.FenceRuns` lays five-cell runs each way). A post or stile at the junction is swept up its full height and ramped with the band, keeping its whole shadow past the cut. A gate in a north-south run casts its run (or, open, its two posts) swept up its east-west twin's height, and its open leaf from its own lower edge. The fold ruin casts its walls' footprint swept up an authored height (`props.CAST_HEIGHT`), so the back wall's shadow lies on the fold's floor.
- **Blocks.** A solid piece whose box is `BLOCK_DEPTH` (30 texels) deep or more (the drove well) casts its box swept up its height, as wide as it stands, and what rises above the box's back row (the well's house behind its trough) is thrown from that row, not from the front's foot.
- **Buildings** (roles house, coop, shelter, sty and stall) cast their solid box swept up their height, and nothing before their lit front: under the picture only the contact, and south of the foot line only the wedge east of the sun's ray through the box's front-east foot corner (eastward-edges 11.6; Matt, 28 Nov: "Wedge, softer"). The cut is made before the ramp, with the ground before the front counted as inside, so the core stands on the foot corner and the rim grows in along the diagonal only from 6 world px out; the core lies only within 6 world px of the box's walls, the rim beyond. What shows is a column east of the building, from its back to its front, ending in that wedge.
- **Nothing west** of where the piece stands (or of its picture, for a run, a gate or the fold).
- **Ramp steps.** The core is two steps down and the rim one (3 texels, or 6 on a large shadow), with the core taken from the local thickness (a distance transform), so any shadow at least 3 texels thick keeps a core.

The ellipse's `size` and `dir` are no longer read. The sets had written full widths there and the woodland half widths, and both renderers drew them as radii, centred on the foot. On main that made them a median 2.5 times the footprint (up to 5.4), reaching a median 16.5 texels west of it (up to 141). `test_kit.FootprintShadows` lays every variant alone with the reference renderer and measures what shows: the contact under the base, nothing west, the cast's full throw east, a core on every thick shadow, no fragment apart from the picture, and regressions for boulder b5, the gates' open leaves, the hens, the drove well, the broken cart and the muck heap.

**The one sun.** `game/data/sun.json` holds the projection every cast shadow is thrown by: a texel h above the ground lands `cast[0]` h east and `cast[1]` h south (0.46 and 0.22). The painted zones' bake reads it (`scripts/art/sun.py`, `native/compose.SHADOW`, so the kit bake too), the prop masks are made from it (the index records it as `shadow.sun`), and the live ground reads the same file (`TerrainGround.sun()`; `KitPiece.shadow` warns when the masks were made for another sun). The biomes' old `shadow.project` copies are no longer read (`test_kit.Sun` holds them to the sun). Kit trees' crown masks (`props.crown_shadow`) and houses' volumes (`native/volume.house_cast`, in the kit index and the Crossroads painter alike) are thrown by it too, and their index entries record it as `shadow.sun` (Matt, 27 Nov: one fixed sun; shadows fall south-east; light from the upper left). A house's column ends south of its foot line in the wedge its front-east corner throws along the sun's ray, with nothing before its lit front, and steps three tones only within 7 world px of its walls (eastward-edges 11.6; Matt, 28 Nov: "Wedge, softer"). Night never rotates the sun: a day-night cycle would only soften or fade the shadows under the night tint. The Crossroads painted ground (`town.py`) throws its houses, solid props, fallen bell, oaks (the kit trees' mask, `kit/props.crown_levels`, from each oak's own picture) and the cupola on the library roof (`belfry.CAST`) by it since its redraw on 28 Nov (Matt: "Redraw and re-review"); its record went back to pending for independent review. Its waystone still keeps the short soft shade east of its foot (Matt, 26 Oct: no hard wedge), not yet thrown by the sun.

**Not yet:** the `function` block wiring an `Interactable`, `Door`, `RestoreSite` or `Conditional`, and lights and looping effects from `rendering`.

The generator writes these scenes from the piece. Nobody edits them by hand. Pieces the kit paints itself (the footbridge, talus boulders, log steps) come from `python3 -m scripts.art.kit.structures`. The woodland's and Crossroads' props were seeded from their zones (`seed_props.py`). The woodland's had no solid boxes, so their collision and shadows are first guesses by kind, listed in `audit.todo`.

Decals (tufts, flowers, pebbles, puddles, leaves) are pieces too, with `snap: free`. The dock scatters them with a brush (a seeded Poisson-disc, so they are reproducible), and the clutter rule (never on a route's centre, never in water) holds them.

## Piece schema

`game/kit/schema/piece.schema.json` (`napattack.piece/1`) is versioned and closed: an unknown key fails, so a typo cannot pass. `python3 -m scripts.art.kit.schema` validates every piece. CI has no `jsonschema` package, so this is a small validator for the subset the schema uses; where `jsonschema` is installed, the test checks that the two agree.

The schema has semantic rules too:

- a kind's own block must be present;
- an approved piece names who approved it and when;
- the id must match the file name.

A breaking change bumps the version (`napattack.piece/2`), and the build migrates old pieces.

| Block        | What it holds                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| ------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| identity     | `id`, `name`, `kind`, `biomes`, `variants` (id, weight, png), `version`, `approval` (state candidate, gated, approved, rejected or retired; who, when, against which standard, from which sheet)                                                                                                                                                                                                                                                |
| `terrain`    | `material_id`, `priority`, `fill` painter and args, `walkable`, `surface`, `route`, `water` (body, depth, flow), palette swatch                                                                                                                                                                                                                                                                                                                 |
| `transition` | `upper`, `lower` (or `*`), painter and args, `variants`, whose plan is softened, `dressing` (density, decals for south, north and side edges)                                                                                                                                                                                                                                                                                                   |
| `geometry`   | size in cells and art px, foot anchor, footprint cells (solid), overhang cells (drawn over, walkable behind), height above ground, z-sort rule, collision shape, interaction points (with verb and radius), door cells                                                                                                                                                                                                                          |
| `placement`  | role (the ground-rules role), allowed and denied ground, tiers, `requires` and `forbids` relations (adjacent, within, on, facing, near, under, at_edge, at_corner, on_anchor, not_on, not_near, not_overlap, each with what, cells and facing), clearance, orientations, snap (cell, half, free), min and max per zone, stage tags (broken, restored, night, season:x, raid), composition role (centre, edge, corner, axis, row, cluster, free) |
| `rendering`  | lit picture, shadow picture, cast shadow (shape, direction, length), contact AO, light (radius, colour, flicker, when), animation clips (loop, frames, reduced-motion fallback, on-screen only), sound cues, day/night and weather variants                                                                                                                                                                                                     |
| `function`   | interact (verb: enter, use, read, sit, open, talk, harvest, forge, rest, restore, look; triggers: scene, menu, quest, shop, dialogue, flag, restore with a data ref), state it saves, costs and yields as data refs, raid behaviour (destructible, defended, repairable)                                                                                                                                                                        |
| `story`      | quests, dialogue ids, owner (Hale's anvil), lore note, gating (region, act, a quest condition), restoration milestone                                                                                                                                                                                                                                                                                                                           |
| `gameplay`   | blocks movement, blocks shots, cover, hazard, spawn, navigation cost                                                                                                                                                                                                                                                                                                                                                                            |
| `audit`      | source painter and args, review records (gate, result, date, sha256), size-guide class, Eastward reference shot, what it was seeded from, open todos                                                                                                                                                                                                                                                                                            |

Relations name things the validator can find: a material id, a surface (`route`), a tier edge (`rim`), an anchor kind (`hearth`), a role (`seat`), or a piece id. Two examples from the ground rules:

```json
"placement": {"role": "seat", "snap": "cell",
  "requires": [{"rel": "adjacent", "what": "route_edge", "cells": 2, "facing": true}],
  "forbids": [{"rel": "on", "what": "route"}, {"rel": "on", "what": "water"}]}

"placement": {"role": "fire", "requires": [{"rel": "on_anchor", "what": "hearth"}]}
```

The first is a bench beside a route, facing it. The second is a fire only on a hearth.

The validator, the dock (which shows a piece's rules and function on hover and refuses a placement that breaks them), the prop-scene generator and the walk-mask derivation all read these fields. Nothing about a piece is hard-coded elsewhere.

**Seeded entries:**

- the lawn, the path and the lawn-over-path transition (complete);
- the woodland and Crossroads props, seeded from their `kit.json` (size, foot, solid box) and plans (function, story) as `candidate`, with `audit.todo` listing what a person must still decide.

## The library gate

Matt, 13:43: a piece "adheres to the standard before you apply it everywhere". A piece moves from `candidate` to `gated` only when all of these pass:

1. **`review:asset`** on its pictures: for terrain, the fill and every tile composed over its partners; for props, the sprite.
2. **The ground rules on a test layout.** Terrain gets the kit lab (`game/kit/zones/kitlab.json`, every mask). A prop gets a lab with legal and illegal placements; the illegal ones must be refused.
3. **A 3x sheet** per material (`python3 -m scripts.art.kit.approval OUT --eastward CROPS`). It shows the fill, every transition tile, the dressing, and a test layout from the lab next to Bramble. The matching Eastward crops sit beside them at the same character height. Those crops are local only, so the sheets are never committed. Props add the bench and lamp style anchors (`sheet.py`).
4. A **detail-auditor** run from another chat.

It becomes `approved` only with Matt's approval for every new material and every new prop design. A new variant of an approved piece needs the gate and a reviewer. The build marks unapproved pieces. The dock refuses to place them in any zone but a lab (`"lab": true`), and `kit_rules` faults them in a zone marked `"ship": true`. Today every kit zone is a lab.

## Zone authoring

A kit zone is a Godot scene (`zones/<zone>/<zone>.tscn`). It is either painted in the editor or written as a compact JSON plan (`game/kit/zones/<zone>.json`), and `game/tools/kit_zone.gd` turns one into the other:

```sh
$GODOT --headless --path game -s tools/kit_zone.gd -- --plan=res://kit/zones/kitlab.json   # plan -> scene
$GODOT --headless --path game -s tools/kit_zone.gd -- --export=res://zones/kitlab/kitlab.tscn   # scene -> plan
```

The scene contains:

- **Ground**: a `TerrainGround` holding the `Cells` and `Tiers` layers;
- the edge dressing, drawn by the ground;
- **Props**: piece instances, y-sorted;
- **Actors**, **Spawns** and **Doors**: what the hand-made zones have, so `Zones.go_to`, quests and saves work unchanged.

Regenerating touches only what changed. The kit build caches each piece by its inputs, and a zone scene stores no pixels, so changing a piece redraws it everywhere without touching any zone.

**The walk mask and collision** are derived, never hand-edited. A cell is blocked when any of these holds:

- its material is not walkable;
- it lies on a face;
- it is in a solid footprint of a piece.

The derivation writes merged collision rectangles, as `gen_zone.py` does today, plus a `walk.txt` for the review tools. It replaces the woodland's hand-edited `walk.txt`.

Today `TerrainGround._build_blocked` makes the blocked cells (with decks subtracted) and the tier walls at run time, the pieces' own bodies block their footprints, and `python3 -m scripts.art.kit.walk <zone>` writes `walk.txt`. The woodland's is `zones/woodland_kit/walk.txt`.

A kit zone can also take its gameplay from a hand-made zone (`gameplay_from`: its Actors, Spawns and Doors are copied in). That is how `woodland_kit` keeps the woodland's sign, camp, Hale, doors and spawns exactly.

**Actors in the plan (10 Nov).** A plan's `actors` list holds what a quest needs in the zone. Each entry has an `id` (its node name under `Actors`), a `kind` and a position `at`:

| Kind           | Fields                                                                   | The node it becomes                                                        |
| -------------- | ------------------------------------------------------------------------ | -------------------------------------------------------------------------- |
| `interactable` | `speaker`, and optionally `verb`, `radius` (texels, 30), `marker_height` | An `Interactable` area with a round `Shape`                                |
| `villager`     | `speaker`, `character`, and optionally `facing`, `work`                  | An `Interactable` with a cast `Body` (`Villager`) and a small solid `Post` |
| `restore`      | `restore`, optionally `speaker`                                          | A `RestoreSite`                                                            |
| `camp`         | `camp`, `enemies` (a list of positions), optionally `scene`              | A `Camp` with one enemy instance per position                              |
| `scene`        | `scene`, optionally `set` (property values)                              | An instance of any actor scene                                             |

`"if": {...}` on an entry puts the actor inside a `Conditional` with that quest condition. Export reads the entries back from the nodes, so a value changed in Godot's inspector reaches the plan. A node under `Actors` that is none of these kinds stays in the scene only; `Validate zone` and the export list it. Actors copied in by `gameplay_from` stay with their source scene.

**A new zone** starts from the command line, then is authored in the dock:

```sh
$GODOT --headless --path game -s tools/kit_zone.gd -- --new=my_zone --size=40x23 --ground=lawn --lab=1
```

It writes `kit/zones/my_zone.json` and `zones/my_zone/my_zone.tscn` and refuses to replace either. A zone built from a plan has an `Edge` body: four walls just outside the ground. A plan whose door, spawn or actor lies outside the ground is refused for that reason: a door at an edge lies on the ground's last cells.

**The scene and the plan are one document in two files.** The scene is what Godot edits and the game loads. The plan is what the Python checks, the bake and reviewers read. The dock's **Save and export plan** writes both, and `test_world_editor_authoring.gd` fails when a committed pair disagrees.

**The dock** (`game/addons/world_editor/`, enabled in `project.godot`; its own guide is `game/addons/world_editor/README.md`). Today it has:

- the status line pinned at the top, where every refusal and result is shown;
- **Select / move** (or Escape), which puts the brush down so Godot's own select, move and delete tools work on the canvas;
- the palette of materials and pieces with their swatches and approval states, with a search and categories;
- terrain painting: a brush of 1 to 3 cells, a rectangle and a route tool laying runs of 2 or 3 cells, one undo per gesture;
- surface variants with their own brush;
- piece placement snapped by the piece's `snap`, with facing, variant and stage, a live fault overlay, fence runs, gates and stiles on runs, group copy and paste, and a scatter brush;
- the piece card (size, foot, role, needs and nevers, use, owner, blocking, shadow);
- refusals with the rule's message: a piece not through the library gate outside a lab zone, a relation that fails, a second identical piece on one spot;
- **Gameplay**: a spawn, a door, a talk area, a villager, a restore site or a camp placed with one click and then selected for the inspector;
- **Validate zone**, **Save and export plan** and **Bake ground**.

Still missing in the dock: a tier brush, a flow brush, zone size and screen guides.

## The validator

`docs/vision/ground-rules.md` and `scripts/review/ground_rules.py` define the physical model. Their checks are `rules.water_source`, `water_end`, `water_fall`, `ground_water`, `route_grid`, `route_ends`, `route_clear`, `seating`, `rock_overlap`, `clutter` and `stage_debris`, plus `logic.tiers`, `roads_clear`, `logic.composition`, the crowns gate and `grid_snap`.

**On kit zones today**, `scripts/review/kit_rules.py` (in `check:kit`) applies them to the plan's cells and the pieces' metadata. It reads data, never pixels, so a fault is caught where it is placed. Its checks:

| Check                 | What it catches                                                                                     |
| --------------------- | --------------------------------------------------------------------------------------------------- |
| `rules.unknown_piece` | a piece or material the library does not have                                                       |
| `rules.unapproved`    | an unapproved piece or material: advice in a lab, a fault where the plan says `ship`                |
| `rules.route_clear`   | a blocking piece on a route cell; bridges and signposts are allowed                                 |
| `rules.route_water`   | a route meeting water with no deck                                                                  |
| `rules.water_end`     | water that reaches neither the zone edge nor a pool                                                 |
| `rules.deck`          | a bridge that does not span water from land to land                                                 |
| `rules.overlap`       | two solid footprints sharing a cell                                                                 |
| `rules.seating`       | a seat with no route edge within two cells in front of it                                           |
| `rules.off_grid`      | a foot off the 4 by 8 world px grid                                                                 |
| `rules.walk`          | a spawn on a blocked cell                                                                           |
| `rules.stair`         | a stair's flight not on a face, or its head and foot not flush                                      |
| `rules.tier_route`    | a route that changes tier with no stair                                                             |
| `rules.water_fall`    | water crossing a south rim with no fall piece over the face below it, or a fall with no water above |

Faces are derived the way the game draws them. `test_kit.Rules` holds a plan that trips each rule and one that keeps it. It caught two faults while the prototype was built:

- the woodland's stone ring was a route under the stones; it became `worn` ground;
- the lab's path ran into the river.

**Still to come (Codex W5, W6):**

- **Zone-level physics on the painted-plan checks.** An adapter turns an exported kit zone into the plan shape `ground_rules.check_plan` reads, so the same code checks both kinds of zone.
- **More cell-native checks:** water flowing uphill, fire on a hearth, debris in the broken stage, scale against the size guide.
- **One relation engine, twice.** The dock's refusals are a first GDScript version of it. Both the GDScript and Python versions run one shared fixture file (`game/kit/schema/relations.cases.json`) so they cannot drift.

## How a lane builds a zone in under an hour

1. **Plan the cells (10 minutes).** Copy a plan in `game/kit/zones/` and draw the ground in its rows: lawn, routes 2 or 3 cells wide, tiers, water. Or paint it in the editor over the region brief's crop.
2. **Expand and look (2 minutes).** Run `kit_zone.gd --plan=...`, open the scene, or `--shot` at 1080p.
3. **Place pieces (20 minutes).** In the dock: select a piece, read its card, click to place. It snaps to the soft grid and refuses a bench on a path or anything unapproved outside a lab. Or list them in the plan's `pieces`. Edge dressing comes with the terrain.
4. **Validate (5 minutes).** Run `python3 -m scripts.review.kit_rules <zone>`, which `npm run check:kit` also runs, and `npm run check:godot`. Fix what they list.
5. **Wire gameplay (15 minutes).** Doors, spawns, camps and quest interactables, as today (`docs/godot.md`, "How lanes add a region").
6. **Review.** Run `npm run review:scene -- <zone>`, then the two auditors, then the PR.

No painting is needed unless a piece is missing. A missing piece goes through the library first.

## Adding a material or a prop once

**A material:**

1. Add `game/kit/pieces/terrain/<id>.json` with a new `material_id`, its priority and its fill painter. Write the painter in `scripts/art/kit/fills.py` if no existing one fits; it is periodic by the three rules above.
2. Add a `transition/<upper>_over_<lower>.json` for each partner it meets, with an edge painter in `edges.py`. One painter serves a whole class: sunken, bank, kerb, ledge.
3. Run `python3 -m scripts.art.kit.build` (only the new pieces are painted) and `python3 -m scripts.art.kit.sheet <out>`.
4. Put it through the library gate and get Matt's approval.

No editor, shader or tool code changes: the manifest carries everything.

A biome pack is a set of such pieces sharing `biomes` tags. Its colours come from the house palette's families.

**A prop:**

1. Add `pieces/prop/<id>.json` with geometry, placement, rendering, function, story and gameplay, and its picture from the existing prop painters.
2. Build its scene.
3. Run the gate.

From then on every lane places it.

## Materials the regions need (backlog)

From `docs/vision/regions/` (counts of mentions across the briefs) and the region plans. Each is one terrain piece plus its transitions. The classes (sunken, bank, kerb, ledge, shore) are shared painters.

| Material                                   | Regions                                        | Transitions it needs                | Painter today                          |
| ------------------------------------------ | ---------------------------------------------- | ----------------------------------- | -------------------------------------- |
| lawn, meadow (lush and dry variants)       | valley, isles, woodland                        | over path, sand, water bank, ledge  | `softground.lawn`                      |
| packed-earth path, worn ground             | everywhere                                     | under lawn, under heather           | `softground.dirt`                      |
| cobble road, wheel-rutted road             | Crossroads, Cogsworth                          | under lawn (frayed), kerb to paving | `softground.dirt` with ruts, `town.py` |
| paving and flags (with kerb)               | Crossroads, Cogsworth, Neon Harbour, Hearthold | kerb over road, under lawn          | `softground.paving`                    |
| forest floor (litter, dapples)             | woodland, the Brackens, old forest             | under lawn, under path              | `softground.forest_floor`              |
| sand, dunes                                | Sunstone, isles, Shell Bar, dune sea           | under lawn, shore to sea            | `softground.sand`, `shore`             |
| scree and gravel                           | the massif, coal hills, Frostline              | under rock ground                   | new                                    |
| rock ground and highland stone             | the massif, Sunstone                           | ledge faces (rock cliff)            | `softground.ledge` (rock)              |
| snow, ice, glacier                         | Frostline, the massif                          | over rock, bank to ice              | new (snow ramp exists)                 |
| heather, moor                              | Frostline, the Brackens                        | over path                           | new                                    |
| fen, marsh, peat, mud                      | the fens, the delta                            | bank to still water                 | new                                    |
| tilled field, orchard rows, garden beds    | valley, Cogsworth, isles                       | bed frame (kerb class)              | `softground.bed`                       |
| ash, basalt, obsidian, lava                | fire country                                   | glowing seam edges                  | new (ash and lava ramps exist)         |
| coal, slag, cinder                         | coal hills, Cogsworth                          | under path                          | new                                    |
| salt flats                                 | Sunstone basin                                 | under sand                          | new                                    |
| docks, boardwalk, decking                  | Neon Harbour, isles                            | over water (pier class)             | `village.py` timber                    |
| brick, concrete, rail beds                 | Cogsworth, Neon Harbour                        | kerb class                          | new                                    |
| water: still, stream, river, sea, shallows | everywhere                                     | bank class, shore class, falls      | `softground.water`                     |
| earth ledge and rock cliff faces, stairs   | everywhere                                     | tier pieces                         | `softgrid.ledge`, `log_steps`          |
| regolith (moon)                            | Lumen                                          | crater rims as tier pieces          | new                                    |

## The work split: Codex and Claude

Matt, 13:43: "consider how chatgpt can help here to conserve claude tokens".

**Claude** keeps what needs art judgement:

- the painters and their Eastward fidelity;
- the seams and the look of every tile and prop;
- the library gate's reviews;
- the piece data that encodes design intent (roles, relations, story);
- approving Codex's PRs.

**Codex** takes the engineering that a test can define. Each task below is self-contained, names the files it owns and ends with acceptance tests. Post them on the Codex handoff issue (#149) as W1 to W7, after C29 to C34. They touch only `game/addons/world_editor/`, `game/tools/`, `game/test/` and `scripts/art/kit/` (outside the painters, which are `fills.py` and `edges.py`).

### W1. Schema tooling and seed completeness

**Files:**

- `scripts/art/kit/schema.py`;
- `scripts/art/kit/test_kit.py`;
- `scripts/art/kit/seed_props.py` (new);
- `game/kit/pieces/prop/**`, `structure/**`.

**Task:**

- Complete the seeding of every woodland and Crossroads prop and structure from `game/zones/*/kit.json`, `game/data/plans/crossroads.json` and `game/zones/*/*.tscn`. Fill in:
  - geometry: size, foot, footprint cells from the solid box, collision;
  - function and story: from the plan's `restores`, interactables, speakers and quests;
  - gameplay.
- Leave design calls (`placement.role`, `requires`, `composition`) to Claude as `audit.todo` items.
- Add `--migrate` to the schema tool, for version bumps.

**Acceptance:**

- `python3 -m scripts.art.kit.schema` passes on all pieces.
- `python3 -m unittest scripts.art.kit.test_kit` passes, including a test that every object id in both zones' `kit.json` maps to a piece.
- Where `jsonschema` is installed, it agrees with `schema.py` on every piece and on the invalid fixtures in `game/kit/schema/invalid/`.

### W2. JSON plan round trip for the whole zone

**Files:** `game/tools/kit_zone.gd`, `game/test/test_kit_zone.gd`.

**Task:** extend the plan format to tiers (rows of digits), flow (rows of arrows), piece instances (`{"piece", "at": [cx, cy], "variant", "facing", "stage"}`), doors (cell rectangle, target zone and spawn) and spawns. The plan becomes the scene with the right nodes, and the export reads the scene back.

**Acceptance:** a GdUnit test builds `kitlab.json` and a fixture with every field. It exports each one and compares the result byte for byte with the input (sorted keys). It edits one cell in the scene and checks the export changed exactly that row.

### W3. The dock plugin

**Files:** `game/addons/world_editor/**`.

**Task:** build an `EditorPlugin` with these parts:

- a palette of approved materials and pieces from the manifest and the library, with their swatches;
- terrain painting on the selected `TerrainGround`'s `Cells` (brush 1 to 3 cells, rectangle, a route tool laying 2- or 3-cell runs with rounded turns);
- piece placement snapping by `placement.snap`, with orientation keys;
- hover cards showing size, rules, function and story from the piece;
- a refusal when the relation engine (W5) says no, with the rule's message;
- a "Validate zone" button;
- undo and redo through `EditorUndoRedoManager`.

**Acceptance:**

- A GdUnit test drives the plugin's non-UI API (`paint_cells`, `place_piece`, `validate`) on a fixture zone.
- A bench placed on a path is refused with the `rules.seating` message, and a bench beside a path facing it is accepted.
- Undo restores the cells.
- `npm run check:godot` stays clean, with no editor errors on import.

### W4. Walk mask and collision from metadata

**Files:** `game/world/terrain/walk.gd`, `game/test/test_walk.gd`.

**Task:**

- From the `Cells` custom data `walkable`, the tiers' faces and the pieces' footprint cells, compute the blocked cells.
- Build merged `CollisionShape2D` rectangles at runtime (the same merge as `gen_zone.py`).
- Write `walk.txt` (4 world px cells, the format `gen_zone.py` reads) for the review tools.

**Acceptance:**

- A test zone with a water cell, a footprint and a face blocks exactly those cells.
- The player cannot walk into them (a physics test like `test_quests`).
- The merged rectangles cover the blocked cells exactly, with no overlaps.

### W5. The relation engine, twice

**Files:**

- `game/world/terrain/relations.gd`;
- `scripts/art/kit/relations.py`;
- `game/kit/schema/relations.cases.json`;
- tests in `game/test/` and `scripts/art/kit/test_kit.py`.

**Task:** evaluate a piece's `placement` (ground allow and deny, tiers, `requires` and `forbids` relations, clearance, snap, per-zone counts) against a zone's cells and pieces, in GDScript and in Python.

**Acceptance:** both pass all cases in `relations.cases.json` (Claude writes the first 30: a bench on, beside and away from a route; a lamp at an edge and a corner; a fire on and off a hearth; overlaps; snap), with identical verdicts and messages.

### W6. Validator plumbing

**Files:**

- `scripts/review/kit_scene.py` (new);
- `game/test/test_kit_rules.gd`;
- `package.json` scripts.

**Task:**

- Build the adapter that turns an exported kit zone into the plan shape `scripts/review/ground_rules.check_plan` reads.
- Add the cell-native checks listed under "The validator".
- Run both from `review:scene` for kit zones and from a GdUnit suite in `check:godot`.

**Acceptance:** for each check, one fixture zone trips it and one passes, in `scripts/review/test_review.py`. The kit lab passes. A lab with a path under a structure fails `route_clear`.

### W7. Godot equals Python

**Files:** `game/test/test_terrain.gd`, `game/tools/kit_shot.gd`.

**Task:** render a kit zone headless to an image (a SubViewport at 1:1), then compare it with `compose.render` output written by Python into `game/test/fixtures/kit/`.

**Acceptance:** the kit lab and a fixture with three materials at one corner (once a third material exists) match pixel for pixel (ground and dressing), and a deliberately shifted profile hash fails.

### What Claude does next (in order)

1. Matt's steer on the kit's look; then the library gate on the lawn, path, water and earth face (review:asset, the auditors, the 3x sheets), and Matt's approval.
2. The rock cliff and the low ledge, flowing water (the woodland's flow strip over the baked water), the falls' animation, the fall's slabs as a piece.
3. The woodland's pieces: roles and relations filled in, real collision.
4. The Crossroads (#301's plan, with a role and a relation on every prop, as the second seed) rebuilt with the editor.
5. The first 30 relation cases for W5.
6. Reviews and approvals of W1 to W7.

## Status of this stage

See "Status (10 November)" at the top of this file. In numbers: 264 pieces in the library (12 terrain, 25 transitions, 23 structures, 204 props; 263 candidates and one retired, none approved), 227 built prop scenes, five kit zones (`kitlab`, `kitlab_tiers`, `kitlab_widths`, `woodland_kit` and the editor-built fixture `editor_glade`), and W1 to W7 merged in #417.

**Kept identical:** the pilot golden, the woodland, Crossroads and the Undercroft. No painter they use was changed.
