# Cogsworth: the platform, the square and Workshop Street (first version, 8 Dec 2026)

Act 2's second strand, build order 2 of `docs/story/act2.md`: _The stopped clock_ (`game/data/quests/a2_the_stopped_clock.json`, the tinkerer's first chapter) and _The buried bell_ (`game/data/quests/a2_the_buried_bell.json`, side). The road past the Foothill Road's fallen pine brings the player to Cogsworth's west end. The tinkerer on Workshop Street says the clock has stood at ten to four since the storm: the porters who keep it ran up the spoil heap after a shard. Free the spoil loop, the old porter winds the clock, the man in the good coat on the platform says what he buys, and back at the tinkerer it pays 40 Glint and `met_company_buyer`. The same talk asks for the clock's bell, which the storm dropped in the coal forest; found in a pocket off the burners' clearing, it pays 15 and the bell hangs in the belfry again. It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/cogsworth.json` by `game/tools/gen_cogsworth.py`; everything it runs on the game already had.

**Whose design this is.** A line headed "Matt" quotes his words. Everything else is **Claude A's reading (8 Dec)**: the zone, the way there, the fights, the words and every number below were drafted by Claude A's builder from the act 2 outline and have not been seen by Matt. They bind nobody until he has played them.

- Matt, 8 Dec: act 2 is "Cogsworth only"; the journey is "Train to Fernhollow, walk on"; "Yes, start the first strand", and builders may build act 2 strand by strand in the test build from the outline while he reads it (`docs/story/act2.md`).
- Matt, 22 Nov: "Yes, test build first". Matt, 1 Dec: "the game needs to feel like a proper game".
- The outline's rows "The stopped clock" and "The buried bell", its fights and build order 2 (`docs/story/act2.md`, Claude A's reading, 8 Dec).
- The region plan (`cogsworth-plan.md`, `art/regions/cogsworth.json`): the platform on the town's north edge, the station square under the clock tower, Workshop Street at 48 px, the west gate where the Foothill Road comes in, the town's waystone in its square, the camp `spoil_loop` (three rushers and a shooter round the heap, cover of tipped tubs and a sleeper stack), and the quest spot `bell_forest`, a pocket in the coal forest just south-west of the burners' clearing.

## The place

| Thing | Where (world px) | Why there |
| --- | --- | --- |
| The zone | 480 x 248 | three of the town plan's places cut down to about 1.5 x 1.4 screens, not the plan's 704 x 960 town |
| The platform | 224 x 32 on the north edge, the line drawn behind it to the buffers | the town plan's platform; no train has stopped since the storm. The man in the good coat stands on it, the name board at its west end |
| The station square | 192 x 112 under the platform (the plan's 240 x 176) | the clock tower at its north-west corner (a solid, drawn tall, the clock face high on it), the waystone in the middle |
| Workshop Street | 440 x 48 along the square's south side, ending at the stair | its west end is where the road comes in (the door back down it; no gate is drawn yet); the tinkerer's workshop (64 x 48) fronts it east of the square, its picture over wall only |
| The stair | 40 x 48 from the street's east end up north | the plan's rule: stairs 34 px or wider, the upper tier north |
| The spoil loop | 152 x 120 above the town round a 48 x 56 heap | the region plan's camp, its arena cut from 240 to 152 px; the heap is low (it stops feet, shots fly over it, as the eel pond), the tubs and the sleepers are cover |
| The way there | the Foothill Road's north end, at the fallen pine | see below |
| The bell's pocket | 32 x 48 off the burners' clearing's south-west corner, in the Foothill Road | the region plan's `bell_forest` spot, open to the clearing for 24 px |

Every floor is a rectangle on the 8 px grid; every other cell is the town and the hill (a full wall) or the heap (low). `game/test/test_cogsworth.gd` floods the place from where the player gets up and holds that every room, person, thing and the door is walked to.

**The way there is a step past the fallen pine.** The Foothill Road's north end gets a door (`ToCogsworth`, 40 x 8, the road's full width under the pine) to the street's west end. It is open in a build with the town once _The last stop_ is done (its reward, `line_open:cogsworth`, is the burner putting the player on the road), so the clearing beside the arrival is always quiet by then. **The pine stays where it lies, and so does its Look.** With the way open it adds: "That part of the way is not built yet, so a step past the pine takes you up to the town"; the climb itself is not built, and the step stands for it, as the walk along the halt's cutting stands for the ride. In a build without the town the pine says what it said before and the door stays shut.

Why not take the pine away when the town is built: `routes/foothill_road.txt` talks to the pine after _The last stop_ in the test build and expects "That part of the way is not built yet", and route expectations are not changed by a later strand. The same goes for its last lead, so the town's lead keeps the first strand's words at its head and adds what is true now (below).

## How it runs

- **The tinkerer offers The stopped clock** once _The last stop_ is done and the town is in the build. In a build without it a save holding either quest active is put back to not started (`core/quests.gd` `shelve_unbuilt`); what was freed stays freed. The bell's quest asks for both the town and the road.
- **The steps are the outline's**: free the spoil loop (`camp:spoil_loop`, done at once if already freed); the porter winds the clock (`talk:clock_tower`); the man in the good coat (`talk:company_buyer`); back to the tinkerer. 40 Glint and `met_company_buyer`.
- **The porter** stands at the tower's door once the loop is freed (he ran up the heap with the others and walks back down). His talk is `talk:clock_tower`; the clock's hands are drawn stopped at ten to four until he winds it, then going (drawn still).
- **The man in the good coat**: words only. He sells nothing and buys nothing (`Gear.offer` is empty for him; the test holds the Glint unchanged across his talk).
- **The buried bell** starts at the same talk that ends the clock (quests move, then start, on one event: `Quests.notify`), so the tinkerer's last line of the clock asks for it. The bell is drawn in the pocket only while the quest is under way, found at its first step and waiting for the cart after; once the tinkerer has heard, it is gone from the forest and hangs in the belfry. The burner, asked at that step, says where it came down.
- **The spoil loop**: one camp, `spoil_loop`, the region plan's roles: three rushers round the loop and a shooter by the heap's crown throwing across it. Codex's creatures unchanged, in the woodland's looks. Every person, where the player gets up, where he arrives and every point of Workshop Street are out of every creature's notice (straight-line, through the hill), so a talk or a walk along the street never wakes the loop; the stair's top does. The tinkerer is beyond every creature's leash, so a fight never reaches him. If the loop is freed before he is met, his first talk says so and sends the player to the porter.
- **Beat**: "The spoil loop is quiet" when it is freed.
- **Losing** is the game's own rule: up again in the square with full hearts, a share of the carried Glint left where you fell, the loop's creatures back.
- **Decorative**: the town clock, the waystone (Touch: "cold and dark"; nothing travels yet) and the station board (drawn on two posts at the platform's west end) are things to look at. No reward, cost or chore; no effect loops.

## The leads

The first strand's last lead says "Cogsworth is up the Foothill Road, and the town is not built yet" and `routes/foothill_road.txt` holds it. In a build with the town a new lead stands before it: "The line is clear past Fernhollow. Cogsworth is up the Foothill Road, and the town is not built yet past its square and Workshop Street. The tinkerer there has news", true as written, the way the first strand kept act 1's words at the head of its own lead. The eel-catcher's lead still comes first while her quest is not started. After the clock a guard lead points back to the tinkerer for the bell (in play the bell starts at once, so it is not reached), and after the bell: "The clock's bell is back in the belfry. The tinkerer's foundry is cold, and it is not built yet". Each asks for a flag a quest sets (`line_open:cogsworth`, `met_company_buyer`) and for the town, so the older suites' fixtures, which mark every quest done and set no flag, still show act 1's end.

## How it is checked, and what is not

- `game/test/test_cogsworth.gd`: the zone is in the test build only, under its tag; both scenes are what their plans write; switching the test build off changes nothing a player can reach (no shipped scene names the town, its people or quests, no talk starts either quest, the tracker names neither the street nor the foundry); a save with either quest active is shelved without its zones; the road on opens past the pine only once The last stop is done and only with the town built, the pine and its words staying, the doors meet with every arrival 20 px clear of every door; everything that stands (the workshop, the tower, the blocks, the board) is drawn in `Actors` at its foot and y-sorts with the people, nothing else is drawn over walked ground, and the workshop's picture covers none; the street never wakes the loop and the tinkerer is beyond every leash; the place is closed and on the grid, every room, person, thing and the door walked to, the workshop door on the street, the stair joining the street and the loop; the heap is low and the town a wall; the loop is Codex's creatures at homes they can stand on, out of every person's and arrival's notice; both quests from start to end with their own rewards, Glint once a creature, the beat, the porter, the clock's hands, the buyer who buys nothing, the bell in the pocket only while its quest runs and in the belfry after; the leads; no dash in any word added and no word claiming a sound; and, in the whole game scene, the tag, the beat, the tracker and the save file.
- `game/tools/routes/cogsworth.txt` plays both quests with real input in the test build from the save `foothill_road.txt` leaves, copied unchanged.
- `game/test/test_foothill_road.gd` counts the words of the shared dialogue file and checks its road lead with and without the town; `test_test_build.gd` lists the zone; `test_menu_model.gd` counts 24 quests.
- **Not checked:** anything by a person's hands or on a pad; whether five hearts are enough for the loop; the fight with gear; touch (the prompt is E or the pad's Y, as everywhere).

## What the audit of c5bcee49 changed

The player was drawn over the clock tower and walked on the workshop's roof: standing pictures were in a fixed layer under the people. Now each is drawn in `Actors` at its foot, and the workshop moved west so its picture covers wall only. The station board is drawn. The bell is "in the coal forest below the town, off the burners' clearing" (it said "past Fernhollow", the wrong way). Words that claimed sounds the game does not play were reworded to what can be seen, the clock face no longer overlaps the belfry, the loop's south rusher moved to its north side so the street never wakes it, the street stops at the stair, and the bell lies in moss, as the pocket is drawn.

## What is stand-in

Everything seen in the town: the walls, the hill, the platform, the line and buffers, the square, the street, the stair, the loop and the heap, the workshop, the clock tower, its clock and bell, the waystone, the tubs and sleepers (flat polygons), and the bell in the coal forest. The tinkerer, the porter and the man in the good coat are stand-in figures with their names over them. The creatures are the woodland's looks; the porters are not drawn as machines. There is no sound of its own, and the bell does not ring.

## Open for Matt

None of this is decided. All of it is Claude A's reading (8 Dec).

1. **The way there**: a step past the fallen pine, with the pine left lying and its Look saying the climb is not built; or the pine cleared and the road drawn on (that changes the first strand's route).
2. **The place**: one zone of 480 x 248 for three of the plan's places: the platform, a 192 x 112 square with the clock tower and waystone, Workshop Street with one building (the workshop), a 40 px stair, and a loop of 152 x 120 round a low heap.
3. **The porter**: an automaton who comes back to the tower once the loop is freed, his talk the clock's winding.
4. **The man in the good coat** on the platform, words only, as the outline proposes (outline's open item 3).
5. **The bell's quest starting in the same talk that ends the clock**, so the tinkerer asks for it straight away.
6. **The bell's pocket** off the burners' clearing, and the burner's hint.
7. **The leads**: the town's lead keeping the first strand's words at its head, and the foundry lead saying it is not built.
8. **The words**: the tinkerer, the porter, the man in the good coat, the town clock, the waystone, the station board, the bell, the pine's added line, the burner's added line, the beat and the three leads.
9. **The Glint**: 40 and 15, the outline's placeholders; each creature's 3, as everywhere.
10. **The art and the sound**: all of it.
