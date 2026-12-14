# The Drover's Road, The dry road and the glare (first version, 14 Dec 2026)

Act 3's second strand, build order 2 of `docs/story/act3.md`: the zone `drovers_road`, _The dry road_ (`game/data/quests/a3_the_dry_road.json`, main) and the act's first new mechanic, **the glare**. Once Drover's bridge is clear the water-seller cannot haul her cart west while something runs the road, so the player goes ahead: through the drovers' gate on the Rift's far pier, along the dry road under the sun, past the wind pump whose Look teaches the glare, freeing the dust runner and the wagon wreck under the mesa, to the water-seller at Palm Spring's dry pool: 30 Glint and `road_open:sunstone`. It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/drovers_road.json` by `game/tools/gen_drovers_road.py`.

**Whose design this is.** A line headed "Matt" quotes his words. Everything else is **Claude A's reading (14 Dec)** or, where marked, its builder's (14 Dec): the place, the mechanic and its numbers, the fights, the words and every amount below were drafted from the act 3 outline and have not been seen by Matt. They bind nobody until he has played them.

- Matt, 9 Dec: "dont ask me for Oks on things right now. just build and i'll review once the game is pretty far along" (`decisions-2026-12-01.md`).
- Matt, 22 Nov: "Yes, test build first". Matt, 1 Dec: "the game needs to feel like a proper game".
- Matt, 3 Dec: "None, just pushback" (what a gust costs: ground, never a heart). Claude A's reading: the glare costs only the roll, never a heart.
- Matt, 11 Nov: `game/actors/player.gd` is edited by one stream at a time, with the combat auditor checking feel.
- The outline's row "The dry road", its fight ("The dust runner is a `RoadRunner` on the road between the wind pump and the wreck ... with shade only at each end of its run. The wagon wreck is a camp of a shield bearer and two rushers; the mesa's shadow lies across half of its ground"), "The two new mechanics", 1, build order 2 and open question 8 (`docs/story/act3.md`, Claude A's reading, 14 Dec).
- `art/regions/sunstone.json` and `sunstone-basin-fire-country.md`: the place `palm-spring` and the named things "wind pump" and "wagon wreck" on the Drover's Road; "shadows two tones down and a little longer in the desert sun" (`size-guide.md`, Sunstone Reach).

## The glare

In a zone under the sun the player may stand in the open for 8 s. After that the glare is on: **the roll's charges stop coming back** until he stands in shade. In shade the count runs down, a full count in 1 s, and the charges come back at the rate he owns from the moment he is in it; a recharge that was under way goes on where it stopped. Charges he holds can always be spent. It costs no heart and no ground, and nothing else of the roll changes: its length, its speed and its invulnerability are the same. The count stands still while a talk is open and while he is down, runs only while the zone is on screen, and is not saved: every visit starts at nothing.

- **Shade is what is drawn as shade.** A `ShadePool` (`world/shade_pool.gd`) is a circle or a rectangle that draws its own shape on the ground in one flat dark tone, and that shape is the shade. The glare also has the lee test of `world/draught.gd` with the sun in place of the wind (a tall solid within a set reach on the sunward side, never a low one), proved on the lab and **not used on this road**: here the scrub off the road is a wall with nothing tall drawn on it, and by the lee test it would shade the whole north edge of the road.
- **What is seen.** A small sun over the player's head fills as the count runs and gets a ring of rays while the glare is on; the HUD shows the same dial right of the roll meter, in this zone only. Both show a count: nothing blinks or moves on its own, and both are gone when the count is nothing. Under reduced motion the dial fills in four steps; the timing is the same.
- **In the code.** `game/actors/player.gd` has one flag, `roll_recharge_paused`, false unless a glare sets it, read where the charges come back. Everything else is in `world/glare.gd`, one node in the zone, which clears the flag when it leaves the tree, so no other zone is touched. `ui/hud.gd` reads the glare for its dial and changes nothing.
- **Where it is.** This zone only. No dungeon, raid or older zone is under the sun (`test_drovers_road.gd` reads every scene of the build).
- **The lab** is a test, not a zone: `game/test/test_glare.gd` builds a bare floor with a glare, a round and a square pool and a tall and a low block, and holds the count, the pause, the return, the shade tests, the tell, and that the roll itself and a hit taken are unchanged. The outline's `sun_lab` zone was not built (builder's choice: nothing about the glare needs a place to walk).

## The place

| Thing | Where (world px) | Why there |
| --- | --- | --- |
| The zone | 960 x 240, three screens long | the outline's "about three screens long", walked east to west |
| The road | 48 px wide on one line (y 104 to 152) through every room, drawn on past both edges | size guide: a two-way road 48 to 64 |
| The road by the gate | 128 x 48 from the east edge | where the player arrives (in the sun, 12 px from the first shade) and where a downed player gets up (in the thorn tree's shadow); more than 160 px from the dust runner's run |
| The thorn tree | at the road's north edge, 44 px tall | the first shade |
| The wind pump's yard | 96 x 96 | the pump 86 px tall with its wheel (a tower of 72, 24 wide at its foot, and a wheel of 14 px radius with a red vane), its trough dry at its foot; its shadow across the yard. The Look is in the shadow; the yard's south corner is open sun |
| The dust runner's road | 232 x 48 | the runner runs 128 px of its middle; a rock stack's shadow 18 px past the east end of the run and the mesa's shadow 8 px past the west end, none between |
| The wagon wreck's ground | 144 x 112 under the mesa | the wreck (64 long, a wheel up to 30 px) against the mesa's foot; the mesa's face 40 px high; its shadow across the ground's north 64 px (57 % of it) and 24 px on over the road |
| The road on west | 128 x 48 | open sun |
| Palm Spring's bank | 192 x 88 | the pool, 104 x 48, drawn dry north of the bank (low: it stops feet, shots cross it); three palms at its rim; the water-seller's awning with two barrels east of the pool, its shadow on the bank where she stands |
| The hurdle | across the road at the bank's west edge | the way on into the grove; its Look says that part of Palm Spring is not built yet. **Palm Spring's own strand (build order 3) starts here** |

Everything tall (the thorn tree, the wind pump, the rock stack, the mesa, the palms, the awning) stands north of a floor's edge on ground nobody walks, so it is drawn flat with the ground and nobody is ever behind it. The trough, the hurdle and the wreck stand on a floor and sort with the people by their foot. Every floor is a rectangle on the 8 px grid; every other cell is scrub, a full wall. The eight shades lie south-east of what casts them (the house light is from the upper left). Along the road's middle the longest stretch in the open is 162 px, between the rock stack's shadow and the mesa's: 6.2 s at Bramble's walk (26 px a second), inside the glare's 8.

**The drovers' gate** (in `rift_crossing`, `data/plans/rift_crossing.json`): shut, a low solid, until _The broken span_ is done, and for good in a build without this zone; open once `rift_crossed` holds in a build with it, its leaf drawn swung back along the road and the door `ToDroversRoad` between its posts. The way back is the road's east end, to the Rift's far pier, always open. Its Look is true in each state: shut and the road not built (no zone); shut "while the bridge is not safe to cross" (the zone, before `rift_crossed`); "swung back against the fence" (open).

## How it runs

- **The water-seller offers it** in the talk that ends _The broken span_: one talk, two quests, since quests that are active move before quests that start (`core/quests.gd`). Her words in a build with the road give the 30 Glint for the crossing and ask the player to go ahead. A save that finished _The broken span_ before the road was built gets a lead back to her, and her next talk starts it. In a build without the zone nothing of this is said and a save holding the quest active is put back to not started.
- **The steps are the outline's**: through the gate (`enter:drovers_road`); the wind pump's Look (`talk:wind_pump`); the dust runner (`camp:dust_runner`); the wagon wreck (`camp:wagon_wreck`); the water-seller at Palm Spring (`talk:water_seller_spring`). 30 Glint and `road_open:sunstone`. A camp freed early is passed over when its step is reached.
- **One water-seller, in one place.** She stays on the Rift's east bank until the road behind the player is clear: the wreck's step sets `water_seller_crossed` as it is passed, which takes her off the bank (`world/gone_if.gd`, a small part that hides its parent as a Conditional hides its children, so her node keeps its path) and stands her under her awning at Palm Spring. **This departs from the outline**, which moves her when _The broken span_ is done: she says she will not haul water past what runs the road, and the earlier route and test of the Rift find her on the bank after that quest.
- **The dust runner**: one `RoadRunner` (`enemies/road_runner.gd`, unchanged), the rusher's tell and strike and the runner's own strength of 8, on 128 px of the road. **The wagon wreck**: one plain camp, a shield bearer in the mesa's shadow and two rushers in the sun. Codex's creatures unchanged in the woodland's looks; the words call them a dust runner, a tortoise and lizards. Freed, not killed.
- **Beats**: "The dust runner is free", "The wagon wreck is clear".
- **Losing** is the game's own rule: up again by the gate, in the thorn tree's shadow, with full hearts, a share of the carried Glint left where you fell, each camp back whole unless freed.
- **Decorative**: the hurdle's Look, the gate's Look, the trough, the wreck and everything drawn flat are things to see; no reward, cost or chore; nothing here moves on its own (the pump's wheel is still).

## The leads

In a build with the zone: for a save that finished _The broken span_ before the road was built, "Drover's bridge is clear and the Rift is crossed. The water-seller at the bridge's east end knows the dry road west to Palm Spring", in place of the Rift's own lead (which says the road is not built and stays for builds without the zone). While the quest runs the tracker shows its five steps. After it, on `road_open:sunstone`: "The dry road is clear and the water-seller is at Palm Spring, where the pool has gone to mud. The grove beyond her is next, and it is not built yet". Both stand before the Rift's lead.

## How it is checked, and what is not

- `game/test/test_glare.gd` (9 tests): the lab above.
- `game/test/test_drovers_road.gd` (21 tests): the zone in the test build only, under its tag; both scenes what their plans write; the test build off changes nothing; a save shelved at every step without the zone; the gate in its four states (flag and zone, each way) with its solid, its picture, its door and its Look, the doors meeting and every arrival clear; the place closed and on the grid in every state; one water-seller in one place in every state; the pool low, the scrub a wall, the roads past the edges; what stands sorted by its foot and what is tall off every floor, to the size guide; the shade drawn where it counts, on floor, south-east of its caster, never further apart on the road than the glare allows, the runner's run bare with shade past each end, half the wreck's ground shaded; the glare played in the zone at one heart and handed back at the door; the camps in the outline's roles, out of notice of every arrival; no spot that shelters the player or holds a creature; the quest as the outline's row; no step skipped; the strand played from the east bank to Palm Spring with its own rewards, and from an older save; a camp freed stays freed; no earlier line hidden; the leads; no dash and no claimed sound in any word added; and in the whole game scene the tag, the beats, the save file, the HUD's sun and every talk spot clear of the HUD.
- `game/test/test_rift_crossing.gd` now holds the Rift **as it stands in a build without this zone** (its setup takes the zone out of the table): the gate shut, its road not built, the water-seller staying. One count in it changed: the Rift's scene has two doors.
- `game/tools/routes/drovers_road.txt` plays the strand with real input from the save `routes/rift_crossing.txt` leaves on this branch, copied byte for byte. The glare is held by the rays over the player's head (`shown Glare/Hot`) and by where a roll leaves him, since the driver reads no charges. One `fight` frees both camps.
- `test_test_build.gd` lists the zone; `test_menu_model.gd` counts 32 quests.
- **Not checked:** anything by a person's hands or on a pad; touch; whether 8 s is the right length or the glare is felt at all in fights this short; the fight with act 2's gear (three rolls, a faster recharge) compared with none; the pilot does not know shade, so the route says nothing about a fight stood in it.

## What is stand-in

Everything seen: the sand and its tufts, the road and its ruts, the mesa, the pool's mud, the thorn tree, the wind pump, the rock stack, the palms, the awning and barrels, the trough, the hurdle, the wreck, the gate's open leaf on the Rift, the shade (one flat tone), and the sun over the player's head and on the HUD (drawn in code, not from `ui/art`). The water-seller is a stand-in figure with her name over her. The creatures are the woodland's looks. There is no sound of its own.

Known faults of the stand-in:

- The scrub off the road is a wall with nothing drawn to say so but its tufts, as on the Rift.
- The shadows are circles and rectangles, not the shapes of what casts them, and one tone, not "two tones down"; the mesa's is a block with a straight edge. A circle's shadow under a palm reads; the pump's lattice does not cast a lattice.
- The sun's dial is circles drawn in code, off the pixel grid; on the HUD it is 15 texels across beside 9 texel roll icons.
- The wind pump's wheel does not turn and its vane does not swing; the pool has no depth; the palms are five flat fronds.
- Nothing under the sun looks hot but the tones: no haze, no bleached light. The sun is told only by the dial and the shade.
- The gate's open leaf lies along the road as a long block seen from the side.
- The awning's shadow lies in front of it, not under it, since the awning stands on ground nobody walks.
- The stand-in figure's collision post (5 texels) is the same open fault the Rift's page lists.

## Open for Matt

None of this is decided. All of it is Claude A's reading or its builder's (14 Dec).

1. **The glare** (the outline's open question 8): 8 s, 1 s to clear, the roll only, shade as drawn. Its fallback, a hot wind with no player code, was not needed.
2. **The tell**: a sun over the head and one beside the roll meter. Enough, or should the roll icons themselves dim?
3. **The lab as a test**, with no `sun_lab` zone to walk.
4. **The water-seller's crossing**: after the road is clear, not when the bridge is.
5. **Palm Spring's edge in this zone**: the pool, three palms and her awning here; the grove, the orchard and Mirra behind the hurdle for build order 3. If that strand needs the bank larger, this zone grows west.
6. **The place**: 960 x 240, one straight road; the mesa north of the wreck; no way off the road but the pump's yard and the wreck's ground.
7. **The fights**: the runner's 128 px run with shade past each end; the wreck's three with the shield in the shadow.
8. **The words**: the water-seller's 9 lines on the bank and 6 at Palm Spring, the gate's 3, the wind pump's 5, the hurdle's 2, the beats and the leads.
9. **The Glint**: 30, the outline's placeholder; each creature's 3.
10. **The art and the sound**: all of it.
