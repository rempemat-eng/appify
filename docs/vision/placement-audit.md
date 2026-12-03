# Placement audit (Claude A, 2 Nov)

Matt, 2 Nov: "think deeply about parts of the game like fences. where would they be? what would they
fence in?" Every prop and structure in `game/kit/pieces` has been checked against
[placement-logic.md](placement-logic.md): what it is for (**purpose**), where it may stand (**requires**,
**forbids**, read by `scripts/art/kit/relations.py` on every kit zone in `check:kit`), and whether its
drawing fits that purpose. The table is generated from `scripts/art/kit/placement_audit.py`, which also
writes each piece's `placement.purpose`, requires and forbids; `--check` (in `check:kit`) fails when a
piece has no purpose or drifts from the table. Terrain materials and transitions are ground, not
placed objects, and are not listed.

Verdicts: **fine** (fits), **fixed** (its data or a placement was corrected in this audit), **redraw**
(the drawing does not fit its purpose: the art queue), **missing** (cannot be placed sensibly until a
companion piece exists).

Totals: 236 fine, 28 fixed.

## Placements fixed in the kit zones

- `woodland_kit`: the footbridge's two `rules.requires` faults (a walkable piece now stands on its
  deck's cells, so the bridge stands on the water it spans with the path meeting it at both banks);
  the willow's trunk off the east path; a bush off the cascade's face; the stone ring's east stone
  clear of the north-south path; with the woodland's solid boxes restored, a holly inside the zone's
  west edge, a bramble clear of an oak, a boulder clear of the oak by the pool; the north path ends
  in trodden ground at the glade instead of stopping dead in the lawn; the waterfall's top.
- `kitlab_widths`: the stepping stones' path relation (their deck carries their landing stones).
- `kitlab`, `kitlab_tiers`: nothing out of place (a lab's bench, oak, stump and boulders beside its
  routes).

## Missing pieces

- ~~Animals and pen boundaries~~ (3 Nov): hens, sheep, a hen ark, a field shelter and fence cells in
  wattle and picket that close loops (`scripts/art/kit/farm.py`, `fences.py`; the loops and what they
  hold are checked by `enclosures.py`). Still missing: a cow, a horse and a paddock rail.
- ~~A signpost for junctions~~ (3 Nov): fingerposts, one per set of arms (`commons_fingerpost_*`);
  their arms must point along the routes that leave the junction (`placement.points`): the routes crossing a band 3 to 5 cells out from the post on each side.

## Placement logic beyond relations (3 Nov)

`placement_audit.check_plan` (in `--check`, over every kit zone and the village-green study) reads
four fields relations cannot express: **needs** (a tag some piece `provides` within N cells, e.g. a
woodpile needs a hearth; `side: yard` means behind the provider, so washing never hangs before the
front door), **faces** (from the piece's `facing`, a cone N cells deep must hold a feature, a view,
water or lower ground), **avoid** (`wild_woods`: three or more trees within 4 cells and no home
within 8) and **points** (a signpost's arms equal the sides on which routes leave it, read 3 to 5 cells
out, so a two-cell lane counts once; three ways or more make a junction).

## Doors, paths, gates and where fences meet buildings (4 Nov)

Matt's review of the farm study ("the placement of the fence, doors and pathways does not align"):
`thresholds.py`, run by `check_plan`, so the editor's live overlay and Validate read it too. Doors
are each building's `geometry.doors` (the opening between the frame posts, texels from the foot).
**door_path**: a path leaving a door starts centred on the opening (within a texel) and runs
straight out a cell before it bends; a door whose centre is off the half-cell grid can never have a
path of whole cells centred on it, so `houses.building` draws every door and the forge's mouth on
that grid (`houses.doors_on_grid`; the fern cottage's door and the smithy's mouth moved 2 world px
east, their frame post and boards with them). **door_clear**: nothing stands in a door's threshold and swing. **gate_path**: a gate
or a stile is centred on the path through it (a north-south run's cells centre on row lines, so its
path is an even number of cells wide). **path_through_fence**: a path crosses a boundary only at a
gate or a stile. **fence_wall**: a boundary meets a building at a front corner or along its wall
foot, its end post beside the wall, never drawn in front of the façade; a front garden is enclosed
from the house's front corners. The editor snaps a path painted from a door onto the door's centre
line and a gate onto the path crossing its run.

## Table

| Piece | Purpose | Role | Requires | Forbids | Verdict | Why, and what was done |
|---|---|---|---|---|---|---|
| `barrow_entrance` | mark | tomb | near route 5 | on route; on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A turf mound in soft masses of grass with a portal of jambs and a capstone, the passage receding in perspective, set stones either side. |
| `barrow_kerb` | mark | marker | near barrow_entrance 4 | on route; on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A stone seated in the turf, carried in planes (a lit top, a shaded side), with a crack, lichen and its contact shadow: a dressed slab, a low boulder, a pillar. |
| `brackens_bench` | rest | seat | near route 2 | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone slab on two uprights, two back slabs set in the ground behind it. |
| `brackens_cairn` | guide | marker | near route 2 | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A waymark of stones in shrinking rings, a long stone upright on top; or tumbled, its top stones spilled east. |
| `brackens_cart_broken` | mark | story | near route 2 | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): The story slot "cart with a broken wheel": the bed propped on a stone, the wheel lying broken, turves spilled. |
| `brackens_drove_well` | water | well | near route 2 | on route; not_near water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A spring-house over the well and a trough in front; the trickle and rings loop (8 frames). |
| `brackens_fire_ring_cold` | mark | story | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): The story slot "cold fire ring": stones round grey ash and charcoal, a half-burnt brand. |
| `brackens_fire_ring_lit` | light | hearth | near route 6 | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A small wood fire in a ring of stones; the flames loop (8 frames), held still under reduced motion. |
| `brackens_fold_ruin` | mark | ruin | near route 4 | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A round fold tumbled to a horseshoe: the back stands, the front is footings and spilled stones. |
| `brackens_gorse` | grow | shrub | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gorse clump at the moor's edge (a fade clump for grass and fields, size-guide boundaries). |
| `brackens_peat_stack` | store | store | within house 3 | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): Cut turves stacked to dry in shrinking courses. |
| `brackens_shepherds_hut` | live | house | near route 3 | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): One room of gritstone under roped heather thatch; the chimney's smoke loops (8 frames) over the still. |
| `coast_boat_beached` | mark | boat | near water 4 | on route; on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A 3 m clinker rowing boat drawn up on the shingle, dry, built from the gunwale outward: the gunwale the widest line, a stem post and a transom; under the white sheer strake the south side's lapped strakes, blue, then red below the waterline with weed along it; frames, floor boards, two thwarts and an oar inside; a stone chocked under the forefoot. |
| `coast_buoy` | guide | marker | on water | - | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A red can buoy with a white band and its cage, riding the swell (8 frames), held still under reduced motion. |
| `coast_harbour_light` | light | beacon | near water 1 | on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A turned cast-iron column, banded and fluted, on a granite plinth with a mooring ring; a ladder bar on scrolls; a red-glazed lantern with its glazing bars, a conical cap, vent ball and finial; it glows (8 frames). |
| `coast_lobster_pots` | store | store | near water 3 | on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): Woven withy creels on timber bases, half-cylinders in three-quarter view (a lit back, hooped south face, a D-shaped east end with its funnel mouth): three stacked (a), or one with its rope coil and float (b). |
| `coast_mooring_bitt` | contain | mooring | near water 1 | on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A cast-iron bitt on a bolted plate, a hawser made fast round its waist and the rest flaked down in a flat coil. |
| `coast_net_rack` | store | rack | near water 4 | on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): Three oak posts and a rail with a net hung to dry: mostly air, twine in diamonds lit to the upper left, folds where the mesh closes, an uneven weighted foot; corks, two glass floats, its tail in a flat coil. |
| `commons_bench` | rest | seat | - | on route; on water | **fine** | Facing a feature, a view, water or the land falling away (faces, 6 cells). |
| `commons_cart` | store | cart | at_edge route 1 | on route; on water | **fine** | At a road's edge, off the way. |
| `commons_chopping_block` | work | chopping_block | - | on route; on water | **fine** | Near a hearth (needs hearth 6), by the woodpile. |
| `commons_fingerpost_esw` | guide | signpost | - | on route; on water | **fine** | At a junction whose routes leave E-S-W (points). |
| `commons_fingerpost_nes` | guide | signpost | - | on route; on water | **fine** | At a junction whose routes leave N-E-S (points). |
| `commons_fingerpost_nesw` | guide | signpost | - | on route; on water | **fine** | At a junction whose routes leave N-E-S-W (points). |
| `commons_fingerpost_new` | guide | signpost | - | on route; on water | **fine** | At a junction whose routes leave N-E-W (points). |
| `commons_fingerpost_nsw` | guide | signpost | - | on route; on water | **fine** | At a junction whose routes leave N-S-W (points). |
| `commons_notice_board` | guide | marker | at_edge route 1 | on route; on water | **fine** | At a route's edge where people pass; never in wild woods. |
| `commons_pump` | water | centrepiece | near house 8 | on route; on water | **fine** | On a green near homes; a feature benches face. |
| `commons_shrine` | mark | marker | at_edge route 1 | on route; on water | **fine** | At the wayside; a feature to face. |
| `commons_stall_cloth` | work | stall | at_edge route 1 | on route; on water | **fine** | As the produce stall. |
| `commons_stall_produce` | work | stall | at_edge route 1 | on route; on water | **fine** | At a route's edge on the green or square, beside its pair. |
| `commons_washing_line` | work | washing_line | - | on route; on water | **fine** | In a house's back yard (needs home 4, yard side); never in wild woods. |
| `commons_woodpile` | store | store | - | on route; on water | **fine** | Against a house with a chimney (needs hearth 4). |
| `crossroads_anvil` | work | workplace | near forge 3 | on route | **fine** | Beside the forge. |
| `crossroads_bakery` | live | house | - | on route; on water | **fine** | A shop-home on the square; its door onto a route. |
| `crossroads_barrel` | store | store | within house 2 | on route | **fine** | By a door or a shop, never loose on a lawn. |
| `crossroads_beds_dug` | grow | garden | - | on route; on water | **fixed** | Redrawn (3 Nov, scripts/art/kit/farm.py): three soil ridges with a crop on each (cabbage, leek, lettuce; carrot, cabbage, beans) in a dug patch with a rough spade edge, no boards. Holds crops for a kitchen garden's wattle (placement.enclosure). |
| `crossroads_beds_scorched` | grow | garden | - | on route; on water | **fixed** | Redrawn with the beds (3 Nov): the same ridges burnt, crops black stubs in ash, green coming back. |
| `crossroads_bench` | rest | seat | adjacent route_edge 2 | on route; on water | **fine** | Beside a route, facing it. |
| `crossroads_boulder` | mark | rock | - | not_overlap rock; on route | **fine** | Field stones at the village edge. |
| `crossroads_bush` | grow | shrub | - | on route; on water | **fine** | Hedges and garden shrubs. |
| `crossroads_bush_nonblocking` | grow | shrub | - | on route; on water | **fine** | Low shrubs the companion walks through. |
| `crossroads_coal` | store | store | near forge 2 | on route | **fine** | Heaped by the forge. |
| `crossroads_crater_smoke` | aftermath | clutter | - | on water | **fine** | Storm debris: only in the broken stage, under its condition (rules.stage_debris); clears as the village is restored. |
| `crossroads_crates` | store | store | within house 2 | on route | **fine** | As the barrel. |
| `crossroads_debris_a` | aftermath | clutter | - | on water | **fine** | Storm debris: only in the broken stage, under its condition (rules.stage_debris); clears as the village is restored. |
| `crossroads_debris_b` | aftermath | clutter | - | on water | **fine** | Storm debris: only in the broken stage, under its condition (rules.stage_debris); clears as the village is restored. |
| `crossroads_debris_c` | aftermath | clutter | - | on water | **fine** | Storm debris: only in the broken stage, under its condition (rules.stage_debris); clears as the village is restored. |
| `crossroads_debris_d` | aftermath | clutter | - | on water | **fine** | Storm debris: only in the broken stage, under its condition (rules.stage_debris); clears as the village is restored. |
| `crossroads_fallen_bell` | aftermath | clutter | - | on route; on water | **fine** | The library's bell where the storm threw it, on its side under the library's east window, until the bell tower is restored (its condition). |
| `crossroads_fence` | contain | boundary | - | on route; on water | **fixed** | Retired (3 Nov): one straight post-and-rail segment could not close an enclosure. Replaced by the modular fence cells `fence_wattle_*` and `fence_picket_*` (scripts/art/kit/fences.py): straights, corners, Ts, a cross, end posts and a gate three cells wide, which close loops (enclosures.py). |
| `crossroads_fern_cottage` | live | house | - | on route; on water | **fine** | A cottage on a lane. |
| `crossroads_fern_rubble` | aftermath | clutter | - | on water | **fine** | Storm debris: only in the broken stage, under its condition (rules.stage_debris); clears as the village is restored. |
| `crossroads_flower_tub` | care | planter | within house 1 | on route | **fine** | By a door. |
| `crossroads_garden_fence_e` | contain | boundary | - | on route; on water | **fine** | Morel's garden fence (#553): closes her herb garden between the herbalist's yard and the green wall. |
| `crossroads_garden_fence_n` | contain | boundary | - | on route; on water | **fine** | Morel's garden fence (#553): closes her herb garden between the herbalist's yard and the green wall. |
| `crossroads_garden_fence_w` | contain | boundary | - | on route; on water | **fine** | Morel's garden fence (#553): closes her herb garden between the herbalist's yard and the green wall. |
| `crossroads_garden_gate` | contain | boundary | - | on water | **fine** | The wicket in Morel's garden fence (#553), on the herbalist's path; locked until the apothecary is restored, then a shortcut down to the lower green. |
| `crossroads_grindstone` | work | workplace | near forge 3 | on route | **fine** | In the smithy's yard. |
| `crossroads_handcart` | store | cart | at_edge route | on route | **fine** | At a road's edge by a shop or the market. |
| `crossroads_hay` | feed | feed | near stock 6 | on route | **fixed** | Redrawn (3 Nov): three tied bales stacked, and a heap forked out loose; placed by the animals it feeds. |
| `crossroads_herb_bed` | grow | garden | - | on route; on water | **fine** | Morel's herb bed inside her fenced garden (#553): the herbalist grows what she sells. |
| `crossroads_herbalist` | live | house | - | on route; on water | **fine** | A shop-home. |
| `crossroads_hut` | live | house | - | on route; on water | **fine** | The companion's hut. |
| `crossroads_kit_lantern` | light | light | at_edge route 1 | on route; not_near centrepiece | **fixed** | Along streets, at junctions and gates. Props sweep (3 Nov): never on a well. |
| `crossroads_lantern_dark` | light | light | at_edge route 1 | on route; not_near centrepiece | **fixed** | As the lantern, unlit (story). |
| `crossroads_lantern_lit` | light | light | at_edge route 1 | on route; not_near centrepiece | **fixed** | As the lantern; its solid box is the plinth (was 22 world px deep up the post). |
| `crossroads_library` | live | house | - | on route; on water | **fine** | A public building on the square. |
| `crossroads_north_cottages` | live | house | - | on route; on water | **fine** | A terrace on the north lane. |
| `crossroads_notice_board` | guide | marker | at_edge route 1 | on route | **fine** | On the square, at a route's edge. |
| `crossroads_oak` | grow | tree | - | on route; on water | **fine** | The square's tree. |
| `crossroads_sacks` | store | store | within house 2 | on route | **fine** | As the barrel. |
| `crossroads_smithy` | work | forge | - | on route; on water | **fine** | The forge: the hearth anvil, coal and grindstone gather round. |
| `crossroads_smithy_rubble` | aftermath | clutter | - | on water | **fine** | Storm debris: only in the broken stage, under its condition (rules.stage_debris); clears as the village is restored. |
| `crossroads_square_puddles` | aftermath | clutter | - | on water | **fine** | Storm debris: only in the broken stage, under its condition (rules.stage_debris); clears as the village is restored. |
| `crossroads_square_rubble_a` | aftermath | clutter | - | on water | **fine** | Storm debris: only in the broken stage, under its condition (rules.stage_debris); clears as the village is restored. |
| `crossroads_square_rubble_b` | aftermath | clutter | - | on water | **fine** | Storm debris: only in the broken stage, under its condition (rules.stage_debris); clears as the village is restored. |
| `crossroads_stall` | work | stall | at_edge route | on route | **fine** | In rows on the square with aisles; its front to the route. |
| `crossroads_trough` | feed | trough | near stock 4; within boundary 4 | on route | **fixed** | The kit now has animals (`farm_sheep*`, `farm_hen_*`, role stock) and pens (the fence cells): it stands inside a fold with its flock (placement.enclosure: what sheep and horses need). |
| `crossroads_waystone` | guide | marker | at_corner route 2 | - | **fixed** | At a junction, pointing down real routes. Props sweep (3 Nov): at_corner route (was at_edge, which a straight path also met). |
| `crossroads_well` | water | centrepiece | near house 8 | on route; not_near water | **fixed** | Central to the square. Props sweep (3 Nov): requires homes within 8 cells, forbids a river within 6. |
| `crossroads_well_choked` | water | centrepiece | - | on route | **fine** | The storm-broken well (story stage). |
| `crossroads_woodpile` | store | store | within house 2 | on route | **fine** | Against a gable wall or under the eaves; never away from a hearth. |
| `farm_calf` | live | stock | within trough 14; within boundary 5 | on route; on water | **fine** | As the cow, near her. |
| `farm_churns` | store | churns | near gate 3 | on route; on water | **fine** | By a yard or paddock gate, where the cart stops. |
| `farm_coop` | live | coop | within boundary 2; near stock 4 | on route; on water | **fine** | In the run's back corner against its fence; the hens about it. |
| `farm_cow` | live | stock | within trough 14; within boundary 8 | on route; on water | **fine** | In a paddock of 10 cells or more with water and a field shelter. |
| `farm_feed_sacks` | store | sacks | near stock 8 | on route; on water | **fine** | By the stock they feed, at a shelter or coop. |
| `farm_goat` | live | stock | within shelter 8; within boundary 5 | on route; on water | **fine** | In a pen of 4 to 8 cells with a shelter and water. |
| `farm_goat_b` | live | stock | within shelter 8; within boundary 5 | on route; on water | **fine** | As the goat. |
| `farm_hen_brown` | live | stock | within coop 4; within boundary 3 | on route; on water | **fine** | As the white hen. |
| `farm_hen_speckled` | live | stock | within coop 4; within boundary 3 | on route; on water | **fine** | As the white hen. |
| `farm_hen_white` | live | stock | within coop 4; within boundary 3 | on route; on water | **fine** | In a chicken run of 3 to 4 cells, near its coop. |
| `farm_horse` | live | stock | within trough 14; within boundary 8 | on route; on water | **fine** | In a paddock of 10 cells or more with water and a field shelter. |
| `farm_muck_heap` | store | muck_heap | near stock 10 | on route; on water | **fine** | Beside the pens it is mucked out of, away from the house door. |
| `farm_pig` | live | stock | within wallow 6; within boundary 5 | on route; on water | **fine** | In the run before its sty, with a wallow and a trough. |
| `farm_scarecrow` | grow | scarecrow | within garden 3 | on route; on water | **fine** | In the crops, never on the path. |
| `farm_sheep` | live | stock | within trough 9; within boundary 5 | on route; on water | **fine** | In a fold of 6 to 10 cells with its trough and shelter. |
| `farm_sheep_graze` | live | stock | within trough 9; within boundary 5 | on route; on water | **fine** | As the sheep. |
| `farm_sheep_lie` | live | stock | within trough 9; within boundary 5 | on route; on water | **fine** | As the sheep. |
| `farm_shelter` | live | shelter | within boundary 2; near stock 8 | on route; on water | **fine** | Its back to the fold's hurdles, its open side away from the weather. |
| `farm_sty` | live | sty | near stock 6 | on route; on water | **fine** | The north wall of its pigs' run, its door and trough facing into it. |
| `farm_wallow` | live | wallow | within boundary 5 | on route; on water | **fine** | In the pigs' run, off the trodden way. |
| `farm_water_butt` | water | water_butt | adjacent house 1 | on route; on water | **fine** | Against a building, under its downpipe. |
| `farm_wheelbarrow` | work | barrow | near muck_heap 4 | on route; on water | **fine** | By the muck heap or the beds it serves. |
| `fence_picket_e` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms e): closes a loop with its neighbours (enclosures.py). |
| `fence_picket_es` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms es): closes a loop with its neighbours (enclosures.py). |
| `fence_picket_esw` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms esw): closes a loop with its neighbours (enclosures.py). |
| `fence_picket_ew` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms ew): closes a loop with its neighbours (enclosures.py). |
| `fence_picket_gate_ew` | mark | gate | on route | - | **fine** | A picket gate three cells wide, on the path its owner walks (requires on route). |
| `fence_picket_gate_ns` | mark | gate | on route | - | **fine** | A picket gate three cells wide, on the path its owner walks (requires on route). |
| `fence_picket_n` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms n): closes a loop with its neighbours (enclosures.py). |
| `fence_picket_ne` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms ne): closes a loop with its neighbours (enclosures.py). |
| `fence_picket_nes` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms nes): closes a loop with its neighbours (enclosures.py). |
| `fence_picket_nesw` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms nesw): closes a loop with its neighbours (enclosures.py). |
| `fence_picket_new` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms new): closes a loop with its neighbours (enclosures.py). |
| `fence_picket_ns` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms ns): closes a loop with its neighbours (enclosures.py). |
| `fence_picket_nsw` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms nsw): closes a loop with its neighbours (enclosures.py). |
| `fence_picket_nw` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms nw): closes a loop with its neighbours (enclosures.py). |
| `fence_picket_s` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms s): closes a loop with its neighbours (enclosures.py). |
| `fence_picket_sw` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms sw): closes a loop with its neighbours (enclosures.py). |
| `fence_picket_w` | mark | boundary | - | on route; on water | **fine** | A picket fence cell (arms w): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_e` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms e): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_es` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms es): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_esw` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms esw): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_ew` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms ew): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_gate_ew` | contain | gate | on route | - | **fine** | A rail gate three cells wide, on the path its owner walks (requires on route). |
| `fence_rail_gate_ns` | contain | gate | on route | - | **fine** | A rail gate three cells wide, on the path its owner walks (requires on route). |
| `fence_rail_n` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms n): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_ne` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms ne): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_nes` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms nes): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_nesw` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms nesw): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_new` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms new): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_ns` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms ns): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_nsw` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms nsw): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_nw` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms nw): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_s` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms s): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_stile_ew` | contain | stile | on route | - | **fine** | Where a footpath crosses a paddock's rails: people over, stock in. |
| `fence_rail_stile_ns` | contain | stile | on route | - | **fine** | As the stile along x. |
| `fence_rail_sw` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms sw): closes a loop with its neighbours (enclosures.py). |
| `fence_rail_w` | contain | boundary | - | on route; on water | **fine** | A rail fence cell (arms w): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_e` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms e): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_es` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms es): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_esw` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms esw): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_ew` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms ew): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_gate_ew` | contain | gate | on route | - | **fine** | A wattle gate three cells wide, on the path its owner walks (requires on route). |
| `fence_wattle_gate_ns` | contain | gate | on route | - | **fine** | A wattle gate three cells wide, on the path its owner walks (requires on route). |
| `fence_wattle_n` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms n): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_ne` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms ne): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_nes` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms nes): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_nesw` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms nesw): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_new` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms new): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_ns` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms ns): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_nsw` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms nsw): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_nw` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms nw): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_s` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms s): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_sw` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms sw): closes a loop with its neighbours (enclosures.py). |
| `fence_wattle_w` | contain | boundary | - | on route; on water | **fine** | A wattle fence cell (arms w): closes a loop with its neighbours (enclosures.py). |
| `footbridge_2` | cross | bridge | on water; adjacent route 1 | - | **fine** | Exactly where a route meets a two-cell stream, the route's width. |
| `footbridge_4` | cross | bridge | on water; adjacent route 1 | - | **fine** | As footbridge_2, over four cells. |
| `frost_bench` | rest | seat | near route 2 | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): A granite slab on two blocks, the snow brushed off half the seat. |
| `frost_boulder` | mark | rock | - | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): A granite boulder of two or three facetted masses, a snow cap on its top plane, a west drift. |
| `frost_boulder_large` | mark | rock | - | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): A big granite block with two smaller ones in its lee, snow on each top. |
| `frost_cairn` | guide | marker | near route 2 | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): A granite waymark with snow on each ring: standing, toppled east, or a small marker. |
| `frost_col_hut` | live | house | near route 3 | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): The hut warden's bothy: rubble granite under slate at the Frostline hut scale (door leaf 87 art px, eaves 123), snow lying on the roof as a mass with a cornice, icicles at the corners and over the door, a drift at the foot with the doorway dug clear; the stove's plume loops (8 frames) over the still. |
| `frost_crag` | exclude | rock | - | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): Granite blocks stacked in a jagged mass with snow on every ledge: the north frame of the cirque. |
| `frost_fire_ring` | mark | story | - | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): The fallen climbers' camp: a ring of granite under snow, soot only where scraped. |
| `frost_footbridge` | cross | bridge | on water | - | **fine** | Frostline set (scripts/art/kit/sets/frost.py): Planks across the way, snow in their joints and on the log rails, granite abutments. |
| `frost_hut_tools` | work | story | within house 4 | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): The warden's ice saw, felling axe and snow shovel leaning on a plank rack by the hut, snow on their tops. |
| `frost_ice_stack` | store | story | near water 4 | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): Blocks of lake ice cut at the hole, stacked in two courses on the shore. |
| `frost_icefall` | exclude | rock | - | - | **fine** | Frostline set (scripts/art/kit/sets/frost.py): The tarn's outlet open and thawing (Matt, 23 Nov) where it falls over the cirque's step: the house's sheet as wide as the channel at the lip, widening 5 to 6 texels by its foot with each edge wobbling at its own period, in the outlet's winter water a step lighter, its 8-frame loop; wet granite either side following its edges, a glaze in short runs, and a fringe of short icicles from the lip beside it. |
| `frost_inflow` | mark | water | - | - | **fine** | Frostline set (scripts/art/kit/sets/frost.py): The rill into the tarn frozen over, its banks wandering and its jog a bend: one body tone, clear dark ice in short lenses down its middle, wandering cracks, snow banked over both banks, running in under a drift's scalloped lip at the frame's top. |
| `frost_krummholz` | grow | tree | - | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): A spruce at the tree line grown low and wide, flagged to the lee, snow on its boughs (two of each form). |
| `frost_lost_hat` | mark | story | - | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): The brief's "lost hat": a red bobble hat half drifted over by the path. |
| `frost_noticeboard` | guide | sign | near route 2 | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): Two posts, a board under a pent roof with snow on it, notices pinned. |
| `frost_outlet` | mark | water | - | - | **fine** | Frostline set (scripts/art/kit/sets/frost.py): The tarn's outlet open and thawing (Matt, 23 Nov), painted from the zone's plan over its water cells: calm winter water (water_winter) with a darker thalweg, a dark band stepping back under the north banks, the snow's broken reflection under the south banks, paired lit streaks along the flow lanes; soft-grid banks that wander off the cells on every reach, a face only on north banks and a rim on every other shore; the tarn's one lead fanning into a ragged mouth; the pool climbing in value into the fall's tongue; shelf ice and floes near the tarn; the ice-cutter's hole in the same water; the climb to the brook's own colours in tongues along the flow below the bridge. Its foot is the top of its box (it lies under every other ground piece); regenerate after changing the zone's water cells. |
| `frost_pine` | grow | tree | - | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): A pine in tiers of boughs, snow lying on each bough heaped west and thinning east (three variants). |
| `frost_pine_squat` | grow | tree | - | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): A squat pine cropped by the wind, its snow heaped on the west of each bough (three variants). |
| `frost_plunge` | mark | water | - | - | **fine** | Frostline set (scripts/art/kit/sets/frost.py): The house's foam churning where the open fall lands (8 frames, held still under reduced motion), in the outlet's winter blues, and two floes with their wet contact. |
| `frost_pressure_ridge` | mark | water | - | - | **fine** | Frostline set (scripts/art/kit/sets/frost.py): Where the tarn's ice pushed against its shore: plates of every size tilted every way along a bending line, piled at its kink, lit tops, broken blue fronts, snow banked on the west, a short shade east on the ice. |
| `frost_rock_stair` | climb | rock_steps | - | - | **fine** | Frostline set (scripts/art/kit/sets/frost.py): Six steps of laid granite up the face, lit noses over shaded risers, snow in the tread corners, the trod worn into the middle, cheeks of the face either side: the Col Path's way up the cirque's step. |
| `frost_rockface` | exclude | rock | - | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): A south granite face 32 world px high (Eastward 12's block cliff): stratified granite blocks with lit tops, shaded undersides, dark joints, snow on the ledges, a snow lip over the top and a stony foot; three plain looks that tile into one face, and ends (west, east, both) for a tier's real ends. |
| `frost_rockface_short` | exclude | rock | - | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): A four-cell length of the face. |
| `frost_sledge` | work | story | near water 4 | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): Curled runners shod with iron, three blocks of lake ice lashed on, the bow saw leaning on it. |
| `frost_snag` | grow | tree | - | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): A weathered dead pine with a broken top and two stub limbs, snow on the break and the stubs. |
| `frost_snow_pole` | guide | marker | near route 2 | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): A stake banded red and white to find the path under drifts. |
| `frost_spruce` | grow | tree | - | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): A tall narrow spruce in tiers of boughs, snow lying in a lump on each bough (three variants). |
| `frost_stone` | mark | rock | - | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): A small granite stone with a snow cap, for a cluster's lee. |
| `frost_thaw` | mark | ground | - | - | **fine** | Frostline set (scripts/art/kit/sets/frost.py): The short thaw band at the woodland's north seam (Matt, 23 Nov) across the zone's width, its top edge wandering: a calm wet crust, bare hollows lit from the upper left growing and merging toward the seam, earth in clusters with combed flattened grass, meandering rivulets to the water, a trodden slush lane on the Col Path to the door, the snow pulled back round the trees' feet. |
| `frost_woodland_thaw` | mark | ground | - | - | **fine** | Frostline set (scripts/art/kit/sets/frost.py): The woodland's half of the thaw at the Frostline door (round 1 audits of #535), drawn over the woodland's own ground.png: old snow in the scree's lee and along the north edge with no halo, meltwater channels to the brook's rim, flattened brown grass on the lawn's first row. Its foot is its top-left corner, the woodland's origin, where woodland_base.tscn places it (Claude A, round 2). It is registered to ground.png: regenerate it if that picture changes (draft #421). |
| `frost_woodpile` | store | store | within house 4 | on route; on water | **fine** | Frostline set (scripts/art/kit/sets/frost.py): Split logs between two stakes, cut ends south, snow on top and at the west end. |
| `garden_flower_border` | care | planter | within boundary 3; near house 6 | on route; on water | **fine** | In a front garden, beside the door path. |
| `halt_churn_stand` | store | store | near route 1 | on route; on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A board deck on four posts, three galvanised churns in mid-value tin with bands, shoulders, necks, ringed lids and handles. |
| `halt_platform_edge` | cross | platform | near route 3 | on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): One cell of the platform's edge along x: dressed blocks, a coping slab standing proud with a worn white lip, flags behind; four variants to shuffle along a run; cells meet. |
| `halt_platform_lamp` | light | lamp | near route 5 | on route; on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A green column on a fluted foot, a ladder bar, a lantern of two panes lit from inside (8 frames), a domed cap. |
| `halt_semaphore` | guide | signal | near route 3 | on route; on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A three-tone post with cap and finial, the red arm at danger, its spectacle cast with it, a ladder beside. |
| `halt_timetable_board` | guide | notice | near route 2 | on route; on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A printed sheet behind glass (a header with a train and a clock, rows of print, a notice pinned askew) under a gabled hood. |
| `halt_waiting_shelter` | rest | shelter | near route 5 | on route; on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A green-and-cream lean-to: boarded walls, a slate roof with fascia and gutter, a scalloped valance, a board bench, a poster, a flagged floor in the roof's shade. |
| `hive_skep` | work | hive | near route 3 | on route; on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A bell of coiled straw sitting on its stone stool, bound coil to coil, its notch at the foot, under a straw hackle. |
| `hive_wbc` | work | hive | near route 3 | on route; on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A white WBC hive: legs, plinth, three lifts with overhanging skirts, a gabled roof lit west, the landing board. |
| `log_steps` | climb | stair | on face | - | **fine** | Where a route climbs a face; on the face, a route at head and foot. |
| `log_steps_1` | climb | stair | on face | - | **fine** | As log_steps. |
| `log_steps_3` | climb | stair | on face | - | **fine** | As log_steps. |
| `mill_fence_broken` | mark | story | near route 3 | on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A snapped post, a leaning one, the top rail split and hanging to the grass. |
| `mill_landslip` | mark | barrier | on route | - | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A break in a low bank: a raw scar under a torn turf lip (the bank's own, it has none of its own); a spill of earth in lumps with turf clods, seated boulders and a snapped birch. |
| `mill_millstones` | store | store | near route 3 | on route; on water | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A dressed millstone flat and one on edge against a post: bevels, eyes, harps of furrows; a sack of meal. |
| `mill_sluice` | water | sluice | near water 1 | on route | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): Two coursed stone piers, an oak gate of planks drawn up on its rack, a toothed gear, the water white under it. |
| `mill_wheel` | work | wheel | near water 2 | on route | **fine** | Act 1 set (scripts/art/kit/sets/act1.py): A two-storey water mill of rubble with quoins under a slate roof (ridge tiles, barge boards, fascia and gutter) from the house builder: a loading door 32 x 22 with a hoist door and beam above, windows on both storeys; the undershot wheel turning (8 frames) on the water side, its lower floats dipping into the race, which is the zone's own water. |
| `stepping_stones_1` | cross | bridge | on water; within route 1 | - | **fixed** | A footpath over a rill; its deck includes its landing stones, so the path meets it within a cell (was "adjacent", which no landing can satisfy). |
| `stepping_stones_2` | cross | bridge | on water; within route 1 | - | **fixed** | As stepping_stones_1, over a stream. |
| `wall_drystone_e` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall's end, its run built against a house or a byre (enclosures.py: an end stands against a wall). |
| `wall_drystone_es` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall cell: closes a fold with its neighbours (enclosures.py); dry joints, cock-and-hen coping. |
| `wall_drystone_esw` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall cell: closes a fold with its neighbours (enclosures.py); dry joints, cock-and-hen coping. |
| `wall_drystone_ew` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall cell: closes a fold with its neighbours (enclosures.py); dry joints, cock-and-hen coping. |
| `wall_drystone_gate_ew` | contain | gate | on route | - | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A five-bar oak gate hung on two gritstone stoops, shut: it keeps the flock in. |
| `wall_drystone_gate_ns` | contain | gate | on route | - | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): The five-bar gate in a run along y, shut, seen edge-on as the run is. |
| `wall_drystone_n` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall's end, its run built against a house or a byre (enclosures.py: an end stands against a wall). |
| `wall_drystone_ne` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall cell: closes a fold with its neighbours (enclosures.py); dry joints, cock-and-hen coping. |
| `wall_drystone_nes` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall cell: closes a fold with its neighbours (enclosures.py); dry joints, cock-and-hen coping. |
| `wall_drystone_nesw` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall cell: closes a fold with its neighbours (enclosures.py); dry joints, cock-and-hen coping. |
| `wall_drystone_new` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall cell: closes a fold with its neighbours (enclosures.py); dry joints, cock-and-hen coping. |
| `wall_drystone_ns` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall cell: closes a fold with its neighbours (enclosures.py); dry joints, cock-and-hen coping. |
| `wall_drystone_nsw` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall cell: closes a fold with its neighbours (enclosures.py); dry joints, cock-and-hen coping. |
| `wall_drystone_nw` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall cell: closes a fold with its neighbours (enclosures.py); dry joints, cock-and-hen coping. |
| `wall_drystone_s` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall's end, its run built against a house or a byre (enclosures.py: an end stands against a wall). |
| `wall_drystone_stile_ew` | cross | stile | on route | - | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): Three through-stones jut from the face as steps; walkers cross, sheep do not (a closed wall to enclosures.py). |
| `wall_drystone_sw` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall cell: closes a fold with its neighbours (enclosures.py); dry joints, cock-and-hen coping. |
| `wall_drystone_w` | contain | boundary | - | on route; on water | **fine** | Brackens set (scripts/art/kit/sets/brackens.py): A gritstone wall's end, its run built against a house or a byre (enclosures.py: an end stands against a wall). |
| `waterfall_1` | flow | waterfall | on face; under water | - | **fixed** | Water crossing a rim: the sheet starts at the rim, the channel's width, foam on the pool only (2 Nov). |
| `waterfall_1_tall` | flow | waterfall | on face; under water | - | **fixed** | Water crossing a rim: the sheet starts at the rim, the channel's width, foam on the pool only (2 Nov). |
| `waterfall_2` | flow | waterfall | on face; under water | - | **fixed** | Water crossing a rim: the sheet starts at the rim, the channel's width, foam on the pool only (2 Nov). |
| `waterfall_2_tall` | flow | waterfall | on face; under water | - | **fixed** | Water crossing a rim: the sheet starts at the rim, the channel's width, foam on the pool only (2 Nov). |
| `waterfall_3` | flow | waterfall | on face; under water | - | **fixed** | Water crossing a rim: the sheet starts at the rim, the channel's width, foam on the pool only (2 Nov). |
| `waterfall_3_tall` | flow | waterfall | on face; under water | - | **fixed** | Water crossing a rim: the sheet starts at the rim, the channel's width, foam on the pool only (2 Nov). |
| `waterfall_4` | flow | waterfall | on face; under water | - | **fixed** | Water crossing a rim: the sheet starts at the rim, the channel's width, foam on the pool only (2 Nov). |
| `waterfall_4_tall` | flow | waterfall | on face; under water | - | **fixed** | Water crossing a rim: the sheet starts at the rim, the channel's width, foam on the pool only (2 Nov). |
| `woodland_beech` | grow | tree | - | on route; on water | **fine** | As the oak. |
| `woodland_birch` | grow | tree | - | on route; on water | **fine** | As the oak. |
| `woodland_boulder` | mark | rock | - | not_overlap rock; on route | **fixed** | Talus under the escarpment and bank stones; one overlapped an oak's trunk and was moved clear (2 Nov). |
| `woodland_bramble` | grow | shrub | - | on route; on water | **fine** | Thickets at the wood's edge; blocks the way like a hedge. |
| `woodland_bramble_b` | grow | shrub | - | on route; on water | **fixed** | One overlapped an oak's trunk; moved clear (2 Nov). |
| `woodland_bush` | grow | shrub | - | on route; on water | **fine** | Understorey under and between trees, at path margins. |
| `woodland_bush_b` | grow | shrub | - | on route; on water | **fixed** | One stood on the cascade's face; moved onto the raised ground (2 Nov). |
| `woodland_bush_c` | grow | shrub | - | on route; on water | **fine** | As the bush. |
| `woodland_footbridge` | cross | bridge | on water; adjacent route 1 | - | **fixed** | Its two rules.requires faults: a walkable piece now stands on its deck's cells, the water it spans (relations._deck_cells). |
| `woodland_forest_bench` | rest | seat | adjacent route_edge 2 | on route; on water | **fine** | Beside the path, facing it, at the stone ring's view. |
| `woodland_hollow_tree` | grow | tree | - | on route; on water | **fine** | A landmark tree; a creature's home in story. |
| `woodland_holly` | grow | shrub | - | on route; on water | **fine** | Understorey. |
| `woodland_holly_b` | grow | shrub | - | on route; on water | **fixed** | One crossed the zone's west edge once its solid box was restored; moved inside (2 Nov). |
| `woodland_lintel` | mark | ruin | within marker 2 | on route | **fine** | Fallen among the ring's stones. |
| `woodland_mossy_log` | rest | log | - | on route; on water | **fine** | A fallen trunk lying along the ground, a seat in a clearing. |
| `woodland_oak` | grow | tree | - | on route; on water | **fine** | Woodland and field-edge tree; never on a path or in water. Trunk box authored (2 Nov). |
| `woodland_pine` | grow | tree | - | on route; on water | **fixed** | As the oak; one's trunk stood on the rill's bank and moved a cell west (2 Nov). |
| `woodland_sapling` | grow | tree | - | on route; on water | **fine** | Young growth at a wood's edge or in a clearing. |
| `woodland_standing_stone` | mark | marker | within marker 4 | on route | **fine** | A stone of the ring. |
| `woodland_standing_stone_b` | mark | marker | within marker 4 | on route | **fine** | A stone of the ring. |
| `woodland_standing_stone_broken` | mark | marker | within marker 4 | on route | **fine** | A stone of the ring, broken. |
| `woodland_standing_stone_lean` | mark | marker | within marker 4 | on route | **fine** | A stone of the ring, leaning. |
| `woodland_standing_stone_low` | mark | marker | within marker 4 | on route | **fixed** | A stone of the ring; the east one stood on the north-south path's edge and moved a half cell clear (2 Nov). |
| `woodland_standing_stone_runes` | mark | marker | within marker 4 | on route | **fine** | The ring's rune stone. |
| `woodland_stone_sign` | guide | marker | at_edge route | on route | **fine** | A way-marker at a path; not placed yet. |
| `woodland_stone_top` | mark | ruin | within marker 3 | on route | **fine** | Fallen beside the ring. |
| `woodland_stump` | mark | stump | - | on route; on water | **fine** | Where a tree was felled: near paths and clearings, with mushrooms at its foot. |
| `woodland_willow` | grow | tree | within water 4 | on route; on water | **fixed** | Willows grow by water: requires water within 4 cells. It stood far from any water with its trunk on the east path; moved to the river's south bank (2 Nov). |
