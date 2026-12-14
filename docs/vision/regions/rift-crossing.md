# The Rift crossing and The broken span (first version, 14 Dec 2026)

Act 3's first strand, build order 1 of `docs/story/act3.md`: the zone `rift_crossing` and _The broken span_ (`game/data/quests/a3_the_broken_span.json`, main). Once act 2 is done the stationmaster on Cogsworth's platform can run the desert line's train as far as the line is whole, the Rift's east rim. The player rides to the rail's end, looks at the gap where the viaduct came down, follows the rim path north to Drover's bridge, hears from a water-seller why she cannot cross, frees the bridge and tells her: 30 Glint and `rift_crossed`. It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/rift_crossing.json` by `game/tools/gen_rift_crossing.py`; everything it runs on the game already had.

**Whose design this is.** A line headed "Matt" quotes his words. Everything else is **Claude A's reading (14 Dec)** or, where marked, its builder's (14 Dec): the place, the way there, the fight, the words and every number below were drafted from the act 3 outline and have not been seen by Matt. They bind nobody until he has played them.

- Matt, 9 Dec: "dont ask me for Oks on things right now. just build and i'll review once the game is pretty far along" (`decisions-2026-12-01.md`).
- Matt, 22 Nov: "Yes, test build first". Matt, 1 Dec: "the game needs to feel like a proper game".
- Matt, 3 Dec: "None, just pushback" (what a gust costs: ground, never a heart).
- The outline's row "The broken span", its fight ("two rushers on the deck and a shooter on the far pier ... one `Draught` with a dust look, shoving toward the downwind parapet"), its Speakers paragraph, build order 1 and its open questions 3 and 11 (`docs/story/act3.md`, Claude A's reading, 14 Dec).
- The W5 way (`routes-thresholds-edges.md`): Drover's bridge at (4330, 3440) and the desert line viaduct at (4290, 3720), "a water-seller crosses to trade; lizards on the parapet; a vulture over the gorge". `sunstone-basin-fire-country.md`: the Rift's gorge with banded walls, its green strip a thread in the gorge.

## The place

| Thing | Where (world px) | Why there |
| --- | --- | --- |
| The zone | 576 x 448, about 1.8 screens by 2.5 | the two crossings 275 px apart along the east rim (280 in the brief), with a strip of the west bank |
| The Rift | a gorge 80 px wide down the whole zone, x 192 to 272 | drawn past the north and south edges with its banded walls, its green strip and its stream (world-rules 9.1); low, so shots cross it |
| The rail's end | the trackside, 240 x 48, south of the line | where the player steps down and where a downed player gets up; more than 260 px from the bridge |
| The train | on the line north of the trackside, headed west: the engine 72 long and 52 tall, its tender, one carriage 72 long and 40 tall with its WEST board | the very rectangles it has at Cogsworth's platform (size guide: a locomotive 52 to 68 tall and 96 to 160 long). The line's bed and the ground behind it are no floor, so nobody walks behind it and it is drawn flat, as at Cogsworth. Its carriage door stands open over a step; the door back is under it |
| The buffer | old sleepers across the rails 8 px short of the engine, with a red board | the outline's "sleeper buffer" |
| The crossing | 40 x 88, the rim path over the rails between the buffer and the rim | the Look at the gap is here. A rail and a red board across the track keep walkers off the stump |
| The broken viaduct | its east stump 20 px out from the east rim and its west stump 20 px out from the west rim, each on a pier; 40 px of air between; the fallen span askew across the stream between them, in the darker stone, on the foot of its middle pier | drawn, never walked. All of it is in the picture from every spot the Look is read from, wherever the aim's look-ahead (48 px) has moved the camera (`test_rift_crossing.gd`): that is why the gorge is 80 px wide and the span lies between the stumps and not south of them. The line goes on west from the far stump to the zone's edge |
| The rim path | 40 px wide, north along the rim for 152 px, then one bend east round a patch of boulders and north again to the road | railed on its open side (world-rules 3.7). The bend takes it out of the bridge's notice, so the water-seller is reached before the bridge wakes |
| Drover's bridge | a deck 80 x 48 over the gorge, a parapet 4 px thick along each side, 40 px open between them | the outline's "deck about 40 px wide"; it spans exactly the gorge (world-rules 7.5), on one pier in the stream and an abutment on each wall |
| The east bridgehead | 200 x 64 on the Drover's Road | the water-seller and her handcart; only its west 56 px, the bridge's mouth, are in the deck's notice |
| The handcart | 40 long, two barrels on its bed, a parasol 38 px above the road, its shafts down | size guide: a handcart with a parasol 28 to 44 long, parasol 36 to 40. Flush with the road's north edge, so nobody stands behind it; a full solid |
| The road east | 104 x 48 to the zone's east edge, with a waymark | the Drover's Road back to the Brackens gap. No door yet (the outline's open question 3): the waymark's Look says that stretch is not built |
| The far pier | 64 x 64 on the west bank | the camp's shooter. A drovers' gate is shut across its west edge and the road is drawn on beyond it to the zone's edge. The gate's Look says the road beyond is not built yet. **Since build order 2 the next zone's door is in the gate** (below, "Since the Drover's Road") |

Every floor is a rectangle on the 8 px grid. The gorge is low (it stops feet and lets shots over); every other cell is scrub on the two banks or the line's bed, a full wall. `game/test/test_rift_crossing.gd` floods the place from where the player gets up and holds that every room, every talk spot and the door are walked to in every state of the quest.

## How it runs

- **The stationmaster offers it** once _The desert line_ is done, in a build with the zone. His talk starts the quest and opens the train: the carriage's door on Cogsworth's platform stands open over a step board (drawn on the door's own condition) and the door `ToRiftCrossing` under it takes the player to the rail's end. It stays open from then on, at every step and after the quest, and the door under the carriage at the rail's end is always open, so the same train is the way back. In a build without the zone the door stays shut, his lines are the ones he had, and a save holding the quest active is put back to not started (`core/quests.gd` `shelve_unbuilt`); what was freed stays freed.
- **The steps are the outline's**: the train to the rail's end (`enter:rift_crossing`); the gap in the viaduct (`talk:broken_span`, a Look); the water-seller (`talk:water_seller`); free the bridge (`camp:drovers_bridge`, passed over at once if already freed); tell her (`talk:water_seller`). 30 Glint and `rift_crossed`. The step ids are `enter`, `broken_span`, `water_seller`, `camp` and `tell`: the last has its own id because two steps cannot share one.
- **The bridge freed early.** A player can walk past her and free the bridge first. Her first talk is then still the asking, with words for it ("Was that you on the bridge just now?"), and her second the telling: one talk never does both.
- **The water-seller** is a stand-in figure with her name over her, on the east bridgehead beside her handcart, in every state. She stays there after the quest and says she will cross once her barrels are checked. She is one person in one place: since build order 2 she stands at Palm Spring instead once the dry road is clear (`water_seller_spring`; below, "Since the Drover's Road").
- **The bridge**: one plain camp (`world/camp.gd`), `drovers_bridge`: two rushers on the deck's west half and a shooter on the far pier, Codex's creatures unchanged in the woodland's looks, freed, not killed. The words call them lizards and a vulture, as the outline cards them. Every home is more than 100 px from every arrival, the trackside, the crossing, every point of the rim path and its bend, the road east and the bridgehead east of its mouth, and more than 140 px (a leash) from the water-seller.
- **The wind**: one `Draught` (`world/draught.gd`, unchanged) over the 40 px between the parapets, blowing down the gorge, north to south, with a dust look: calm 2.5 s, a tell of 1 s, a gust of 1 s at the hall draught's push. A gust puts whoever is on the deck against the south parapet, which stops the shove as a wall does. It costs ground, never a heart (Matt, 3 Dec). Nothing on the deck gives a lee (`lee_mask` 0), so the dust is drawn exactly where it shoves. Only the player is shoved. Under reduced motion the streaks stand still and the shove is the same; the effect is the draught's own, finite and off while the zone is not on screen.
- **Beat**: "Drover's bridge is clear" ("The splinters drop out of the lizards and the vulture, and they go back down the gorge wall").
- **Losing** is the game's own rule: up again at the rail's end with full hearts, a share of the carried Glint left where you fell, the bridge back whole unless freed.
- **Decorative**: the train's Look, the gate's Look, the waymark's Look, the handcart, the boulders, the buffer and the rails are things to see; no reward, cost or chore; no effect loops.

## The leads

In a build with the zone, once act 2's card has been seen, a lead stands before act 2's own ("Act 2 is done. The desert line west is the way on, and the journey there is not built yet") and keeps its first words: "Act 2 is done. The stationmaster at Cogsworth can run the desert line's train as far as the Rift". Act 2's lead stays for builds without the zone, and its card is as it was. While the quest runs the tracker shows its five steps. After it, on `rift_crossed`: "Drover's bridge is clear and the Rift is crossed. The dry road west to Palm Spring is next, and it is not built yet". Both stand after the journeyman's lead, so a side quest left over still has its say first, and both ask for flags, so a fixture that marks every quest done and sets none still shows act 1's end.

## How it is checked, and what is not

- `game/test/test_rift_crossing.gd` (20 tests): the zone is in the test build only, under its tag; both scenes are what their plans write; switching the test build off changes nothing a player can reach; a save with the quest active is shelved at every step without the zone; the train is a door only once the stationmaster has been asked and only with the zone, its drawn door on the door's own condition, clear of every talk, the doors meeting with every arrival 20 px clear, open at every step and after; the place is closed and on the grid, every room, talk spot and arrival walked to in every state, no talk behind a picture, no two meeting, one water-seller; the gorge low, the banks walls, the blocks low and the handcart not; the gorge, the stream, the line and the roads carried on past the edges; every standing picture sorted by its foot; every rim railed, 40 px between the parapets, a pier under every span; the train and the handcart to the size guide, no floor behind the train; both stumps, their piers and the fallen span in the camera's view from the Look at every look-ahead; the bridge's creatures in the outline's roles at homes they can stand on, out of notice everywhere but the bridge's mouth and beyond a leash from the water-seller; no spot the player fits where a creature cannot come beside him, none a creature can reach and the player cannot; the wind's lane, its look, a gust that shoves to the south parapet and costs no heart at five hearts and at one, with and without reduced motion; the quest as the outline's row; no step skipped, the tracker's line in each state, the bridge freed early; the quest played from the stationmaster to the water-seller with its own rewards; a freed bridge stays freed; no earlier line of the stationmaster, the train, Moss or the tinkerer hidden; the leads; no dash in any word added and no word claiming a sound; and, in the whole game scene, the tag, the beat, the tracker, the save file and every talk spot clear of the HUD's top pieces.
- `game/tools/routes/rift_crossing.txt` plays the strand with real input in the test build from the save `routes/desert_line.txt` leaves, copied byte for byte, the bridge with the driver's own pilot in one `fight` begun while the rushers stand on the deck (the pilot keeps out of a draught's lane that a fight did not begin in, so a second `fight` begun after they have left it never crosses to the far pier). The route holds the gust by where it leaves the player; the driver has no command that compares hearts before and after a wait.
- `test_test_build.gd` lists the zone; `test_menu_model.gd` counts 31 quests.
- **Not checked:** anything by a person's hands or on a pad; touch; whether the wind on a 40 px deck is fun or only a nuisance; the fight with act 2's gear compared with none.

## Since the Drover's Road (build order 2, 14 Dec)

Everything above is the Rift **in a build without the next zone**, and `game/test/test_rift_crossing.gd` now holds exactly that (its setup takes `drovers_road` out of the zone table). In a build with it (`docs/vision/regions/drovers-road.md`, `game/test/test_drovers_road.gd`):

- **The gate opens.** Once `rift_crossed` holds, the drovers' gate is drawn swung back along the road, its solid is gone and the door `ToDroversRoad` stands between its posts; the road's east end over there comes back to the far pier. Before that it is shut and its Look says the drovers keep it shut while the bridge is not safe; open, the Look says where the road goes. Without the zone it stays shut and says the road is not built, as above.
- **The telling starts the next quest.** The talk that ends _The broken span_ starts _The dry road_, so the tracker shows that quest's first step and not the lead above; her words at that talk and after it are that strand's (`data/dialogue/drovers_road.json`). `routes/rift_crossing.txt` plays this build: three of its lines changed their text and nothing else (the gate's Look before the bridge is clear, and the tracker after the telling and after the load).
- **The water-seller crosses.** She stays on the east bank until the dry road is clear and is then at Palm Spring, never both (`world/gone_if.gd` under her own node, on the flag `water_seller_crossed`).

## What is stand-in

Everything seen: the scrub and its tufts, the boulders, the gorge's bands, green and stream, the roads and paths, the bridge's deck, parapets, pier and abutments, the viaduct's stumps, piers and fallen span, the rails and sleepers, the buffer, the train, the rim's rails and the red board, the gate, the waymark and the handcart (flat polygons), and the carriage door and step board on Cogsworth's platform. The water-seller is a stand-in figure with her name over her. The creatures are the woodland's looks; the lizards and the vulture are not drawn as such. There is no sound of its own.

Known faults of the stand-in:

- The scrub off the roads is a wall with nothing drawn to say so but its tufts; a walker stops at the road's edge on open ground.
- The train does not move and nobody is seen driving it: the ride is a door, as the halt's is, and the fireman is only in the stationmaster's words.
- The gorge has no depth: its walls are three flat bands, and the fallen span lies between the stumps at the height of the line, told apart only by its angle and its darker stone. Of each stump's pier only the head shows.
- The rim's rail and the parapets are drawn as strips seen from above; a walker's body overlaps the rim rail by a pixel or two.
- The gate reads as two posts and a bar seen end on.
- The stand-in figure's collision post (5 texels) is the same open fault the foundry's and the Towpath's pages list.
- The brief's two crossings are 280 px apart; here the bridge's centre line and the rails' are 275 px apart. The brief gives the Rift no width at the crossings; here it is 80 px, set by what the Look at the gap must show.

## Open for Matt

None of this is decided. All of it is Claude A's reading or its builder's (14 Dec).

1. **The way there**: the desert line's train as a door on Cogsworth's platform, opened by the stationmaster, with a fireman who is spoken of and not seen; the train drawn at both ends and never seen moving. The door is walked into, as every door is: a player who walks along the platform's north edge under the open carriage door rides out, and rides back the same way.
2. **The place**: one zone of 576 x 448 with the rail's end, the broken viaduct, the rim path, Drover's bridge, a strip of each bank; the Rift 80 px wide, so that the whole broken viaduct is on screen from the Look.
3. **The wind**: every gust pins the player to the south parapet (60 px of push on a 40 px deck), every 4.5 s, with no shelter on the deck. Softer would be a weaker push or a longer calm.
4. **The water-seller**: nameless, with a handcart and a parasol, no animal; staying on the east bank after the quest until Palm Spring is built.
5. **The second way in** (the outline's open question 3): the road east ends at a waymark's Look today; the door from the Brackens' west reach comes later.
6. **The Company** (the outline's open question 11): nothing of it stands at the Rift. The water-seller says only that nobody at Palm Spring can say why the pool went to mud.
7. **The words**: the stationmaster's 7 lines, the two trains' 6, the gap's 4, the water-seller's 12, the gate's and the waymark's 2 each, the beat and the two leads.
8. **The Glint**: 30, the outline's placeholder; each creature's 3, as everywhere.
9. **The art and the sound**: all of it.
