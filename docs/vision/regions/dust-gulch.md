# Dust Gulch · Act 3, build order 4 (plan)

A build plan, not data. Claude A's reading, 15 Dec 2026, written for the builder (`slot=main`). It follows the [act 3 outline](../../story/act3.md) (the rows "Steam for the marshal" and "The lost mule", its fights paragraph, [build order](../../story/act3.md#build-order) item 4) and joins what [Palm Spring](palm-spring.md) left on main at e592257a. Nothing here has been seen by Matt (Matt, 9 Dec: "just build and i'll review once the game is pretty far along"). Every number is a first draft to be checked in the build. Every choice the outline does not make is listed under "Questions for Claude A" with a recommended answer. Build on the recommended answers unless Claude A says otherwise, and say in the PR which ones you used.

The player climbs the fan to a town with a dry tank, a marshal who has run out of steam and a Company wagon that sells the town its own water. They leave with the tank filling, Pendle awake and pointing at the Company's gate on the Lode track, and 40 Glint. The gate stays shut, and Pendle stays on his platform.

## The zone

A new zone `dust_gulch`, in the test build only (`game/data/test_build.json`), in stand-in art under the "unfinished art" tag. One plan (`game/data/plans/dust_gulch.json`) and one generator (`game/tools/gen_dust_gulch.py`), in the pattern of `drovers_road`. World px, origin top left, the 8 px grid, 3 texels to the px. **Size: 640 x 384**, two screens by a little over two. Entirely desert, no lava (Matt, 20 Oct).

Every floor is a rectangle. Every other cell is scrub, a full wall. Everything tall stands north of a floor's edge on ground nobody walks and is drawn flat, as on the road. One `Glare` with the road's numbers (`limit` 8, `clear` 1, `lee` 0), so shade is the `shade` list alone.

| Place | Floor or foot (x, y, w, h) | What the player sees and does |
| --- | --- | --- |
| The fan road | floor 88, 304, 48, 80 | In from Palm Spring at the south edge. The door back is 88, 376, 48, 8, always open. Arrival spawn `drovers_road` at (112, 348), in the sun. |
| The street | floor 40, 256, 584, 48 | The one street, east to west. The road and the rails are drawn on past the east edge. No door there yet. |
| The waystone | block 64, 256, 8, 8, height 16 | In the street, as Cogsworth's is in its square. Touch at (68, 276). Cold and dark. |
| The saloon and its porch | front 200, 200, 88, 40; porch floor 208, 240, 72, 16 | The saloon keeper stands on the porch at (240, 248), in the porch roof's shadow. A downed player gets up here: spawn `start` at (244, 258). |
| The Company's water wagon | foot 296, 240, 64, 16 | North of the street's edge, drawn flat, no solid. A Look at (328, 272). Nothing is bought, paid or lost at it. |
| Two more false fronts | 384, 216, 48, 40 and 440, 216, 48, 40 | Drawn only. Each casts one shadow on the street. |
| The platform | floor 344, 304, 224, 32 | South of the street. Rails drawn at y 344 to 360 from x 328 to the east edge, a sleeper buffer at their west end (312, 340, 16, 24). The water crane is a block at 560, 328, 8, 8, flush with the platform's south and east edges. Pendle stands at (456, 320). |
| The tank yard | floor 104, 152, 88, 104 | The tank (foot 128, 136, 48, 16, 72 tall: size guide, "Water tower, engine tank") stands north of the yard. The pump hand stands at (124, 216). The yard opens east on to the row over 40 px (x 192, y 152 to 192). |
| The windpump row | floor 192, 104, 264, 88 | Three windpumps north of its edge, feet 216, 96, 24, 8 and 304, 96, 24, 8 and 392, 96, 24, 8, each a tower of 72 with a wheel of 14, as the road's pump. The camp `windpump_row`. Full sun but for the three shadows. |
| The foot of the Lode track | floor 496, 224, 40, 32 | North off the street. The Company's fence and gate are drawn shut across its top (block 496, 224, 40, 4). A Look at (516, 240), as the grove hurdle had. The track is drawn on north beyond the fence. |
| The wash | mouth 536, 224, 40, 24; bed 552, 104, 48, 120 | A dry creek bed running north below the track, entered from the track's foot. The camp `mule_wash` at its head. The mule's Look at (576, 108). |
| The mule driver | at (480, 284) | On the street by the track's foot, his cart drawn flat north of the street's edge. |

**The camps.** `windpump_row`: shooters at (320, 124) and (416, 124), the elite at (384, 132), a rusher at (352, 148). `mule_wash`: rushers at (580, 116) and (588, 132). Codex's creatures unchanged, in the woodland's looks; the words call them vultures, lizards and the row's big one. Freed, not killed.

Distances to hold (drafted on paper, to be measured by the map suite):

- Every person, Look, spawn and door is more than 140 px (the leash) from every creature's home. The nearest is the saloon keeper, 148 px from the west shooter.
- No street, porch, platform or track cell is within 100 px (`NOTICE`) of a home, so nobody wakes a camp through a wall. The nearest is the row's rusher, 108 px from the street.
- The row's east edge and the wash are 96 px of scrub apart. The two camps never wake each other.

### The door from the Drover's Road

Mirra saw the water go north, so the way is north. Add to `game/data/plans/drovers_road.json`:

- A stub of track north off the bend: floor **8, 72, 24, 32** (a new room `fan_track` in `palm_spring.rooms`).
- A thorn hurdle across it, block **8, 80, 24, 4**, with a Look `fan_way` at **(20, 92)**.
- The door `ToDustGulch`, rect **8, 72, 24, 8**, to `dust_gulch` spawn `drovers_road`, `if` `{"started": ["a3_steam_for_the_marshal"], "flags": ["zone_built:dust_gulch"]}`. On the same condition the hurdle's solid, picture and Look go, as the grove's did.
- A spawn `dust_gulch` at **(32, 112)**, 32 px clear of the door and outside the 20 px reach of the orchard hurdle's Look at (12, 128).

The bend is a wall (`Walls/GroveBank`) until The dry pool starts, so nobody reaches the stub before then.

**Nothing else on the road moves.** Keep the box at 960 x 384; every room, shade, palm, block, person, thing, camp and spawn; the door `ToRiftCrossing`; the orchard hurdle at 4, 104, 4, 48 and its Look `OrchardWay` at (12, 128); and the node paths the routes and `palm_spring.gd` use: `Walls/GroveBank`, `Props/GroveHurdleBody`, `Actors/Pic_GroveHurdle`, `Actors/PalmGroveWay`, `Actors/PalmSpring/OpenHurdle`, `Actors/PalmSpring/Mirra`, `Actors/SpringBank/...`, `Actors/If_water_seller_spring/WaterSellerSpring`, `Ground/If_sellers_cart`. `palm_spring.txt` stands at texel (60, 384) and expects the focus on `OrchardWay`: the new Look must not take it. The open grove hurdle swings east from (40, 104), clear of the stub.

## The glare here

This is the glare's hard fight. The row is open fan with three narrow shadows and nothing else. The glare itself is as shipped: no change to `world/glare.gd`, `world/shade_pool.gd` or `actors/player.gd`.

The standing rules:

1. From every stand a shooter can reach inside its leash, the walk to shade is at most about 40 px.
2. Shade is drawn as its caster casts it, south-east of the foot, with the light from the upper left. The shape drawn is the shape that counts.
3. One shade per caster, and a caster for every shade.
4. A fresh, independent combat audit of the row is required before this lands. The builder's own play does not count as that audit.

The shade list, as numbers to be checked (rectangles x, y, w, h):

| Shade | Rect | Caster |
| --- | --- | --- |
| `pump_shadow_west` | 224, 104, 24, 80 | the west windpump |
| `pump_shadow_mid` | 312, 104, 24, 80 | the middle windpump |
| `pump_shadow_east` | 400, 104, 24, 80 | the east windpump |
| `tank_shadow` | 144, 152, 56, 40 | the tank; it reaches 8 px into the row |
| `porch_shadow` | 216, 240, 72, 24 | the saloon's porch roof |
| `wagon_shadow` | 304, 256, 64, 12 | the Company's wagon |
| `front_shadow_a`, `front_shadow_b` | 384, 256, 48, 16 and 440, 256, 48, 16 | the two false fronts |
| `wash_bank_shadow` | 552, 104, 20, 120 | the wash's west bank |

On paper, on a 2 px walk grid: the longest walk to shade from any cell of the row is 35.3 px (its south-east corner). Both shooters' leashes hold only row and yard cells, longest walk 35.3 px. The longest walk anywhere in the zone is 197.6 px (the fan road's south-west corner), under the 208 px a walker covers in 8 s. The wash's is 28 px.

What must be measured in the build and written into the PR:

- The longest walk to shade for each row shooter, by the method of `test_palm_spring_map.gd` (`test_each_shooter_can_walk_to_shade_from_every_stand_in_its_leash`), with the stand it was found at.
- The longest walk to shade from any floor cell of the row and of the zone.
- Whether a player from a fresh save with no gear (two rolls, five hearts) is ever denied a roll: over the audit's fights, the seconds `Glare/Hot` was shown, the number of roll presses made with no charge, and the downs. If a careful player is denied a roll while using the shadows, the layout is wrong, not the player.
- Whether the sun dial agrees with the drawn shadows at each pump's edge.

## Conversations and quest state

### Steam for the marshal (`a3_steam_for_the_marshal`, resident, chapter `["sunstone", 2]`)

Starts on `accept:water_seller_spring` once `a3_the_dry_pool` is done and `zone_built:dust_gulch` holds (question 1). Pays **40 Glint** once and sets `tank_full` and `met_pendle`.

| Step id | Event | Tracker text | Draft line |
| --- | --- | --- | --- |
| `enter` | `enter:dust_gulch` | Take the track north from Palm Spring up the fan to Dust Gulch | |
| `pendle` | `talk:pendle` | Look at the marshal on Dust Gulch's platform | "A brass marshal stands by the water crane with one hand on its chain. His gauge reads empty. He does not move." |
| `saloon_keeper` | `talk:saloon_keeper` | Ask the saloon keeper about the marshal | "That's Pendle. He ran dry the week the tank did, and he's stood by that crane since." / "The pumps up the row still turn, but nobody can get near them. The only water in town is on that wagon." |
| `water_wagon` | `talk:water_wagon` | Look at the Company's water wagon | "The Company's wagon. A board on its side reads WATER BY THE BARREL. The tap is locked and nobody is minding it." |
| `windpump_row` | `camp:windpump_row` | Free the windpump row north of the tank | `done_if` `camp_cleared:windpump_row` |
| `pump_hand` | `talk:pump_hand` | Ask the pump hand to fill the tank | "That's the row clear. Give me a moment on the wheel." / "There. The tank's filling, and the crane on the platform draws from it." |
| `steam` | `talk:pendle` | Tell the marshal the tank is filling | "Pressure. Thank you. Marshal Pendle, of the desert line." / "I came west with the last train. The Company's crates went up the Lode track that night, and then the tank ran dry." / "Their gate is shut. I had no steam to ask them why. Now I have." |

Two steps cannot share the id `pendle`, so the last is `steam`, as the Rift's last step is `tell`.

**The offer.** The water-seller's new entry is an `accept` entry (Yes / Not now, Not now focused), above her `met_mirra` line. Its first page is that line unchanged, so `palm_spring.txt` still reads it:

1. "The cart can go round again tomorrow. A cartful won't last a grove long."
2. "North of here a track climbs the fan to Dust Gulch. Their tank drank from the same water as this pool."
3. "Will you go up and ask the marshal there what he knows?"

One Yes sends `accept:water_seller_spring`, which starts every quest waiting on it. So a save with The last barrel still not started needs its own entry, before the one above, that asks for both: add "One barrel's still missing by the arch, if you pass it." as its third page and keep the question last. The existing "One barrel's still missing" entry stays for builds without the zone and for after the marshal's job has started.

**Before and after.**

- **Pendle** is one node on the platform, never anywhere else. Until the quest has left `pump_hand` behind (`{"past": ["a3_steam_for_the_marshal", "pump_hand"]}`) his verb is Look and the line is the cold one above. From then on his verb is Talk, a plume of steam is drawn over him (a still picture, nothing animated) and the crane's arm is drawn swung over. After the reward he says "I'll keep the platform. The line east is still down at the Rift, and the gate on the Lode track is the Company's." He does not join and does not leave: `folk:pendle` belongs to build order 9.
- **The pump hand** stands at the tank throughout. Before the row is free: "I can't work the row with those things under the pumps. If you go up, keep to the pumps' shadows. They're all the shade there is." After the reward: "It's a thin stream. Enough for one boiler, not for a town." The tank's side shows a water mark as a Conditional on the same `past` condition. `mover:pump_hand` and `pump_hand_crossroads` belong to build order 7.
- **The saloon keeper** afterwards: "He's talking again. First thing he asked was who owns that wagon." She sells nothing in this job (question 6).
- **The water wagon** keeps its one line always. No choice box, no price, no flag.
- **The Lode gate** (`lode_gate`, a Look): "A new fence crosses the Lode track and the gate in it is chained. A painted board says the Lode is the Company's." / "That part of the Lode is not built yet."
- **The fan hurdle** on the road (`fan_way`, a Look): "A track climbs north out of the palms on to the fan. A thorn hurdle bars the way." In a build without the zone it adds "That part of the fan is not built yet."
- **The waystone** (`dust_gulch_waystone`, Touch): Cogsworth's line with the town's name, "Dust Gulch's waystone, the circle's carving cut into it. It's cold and dark."

### The lost mule (`a3_the_lost_mule`, side)

In this build order by the outline. Starts at the mule driver once `zone_built:dust_gulch` holds (question 2). Pays **20 Glint** once, no flag.

| Step id | Event | Tracker text | Draft line |
| --- | --- | --- | --- |
| `mule_wash` | `camp:mule_wash` | Free the wash below the Lode track | `done_if` `camp_cleared:mule_wash` |
| `lost_mule` | `talk:lost_mule` | Find the mule in the wash | "A grey mule stands in the bank's shadow, quite calm, pulling at a thorn bush." |
| `mule_driver` | `talk:mule_driver` | Tell the mule driver where she is | "In the shade, eating? That's her. I'll walk up and fetch her now it's safe." |

The driver's offer: "My mule slipped her halter and went up the wash. There are lizards in the creek bed and I can't get past them." / "Will you look for her?" There is no leading or hauling step, as with the barrel. The mule is drawn in the wash until the quest is done and beside the cart from then on, never both. The camp `mule_wash` exists only once the quest has started (question 3). The driver's line afterwards: "She's back in her traces and not sorry about it."

**Leads** (question 4). In a build with the zone, once `met_mirra` holds and the marshal's job has not started: "Mirra saw the water run north under the Lode. The pool is still dry. Ask at the cart about the track up the fan to Dust Gulch". It keeps the old lead's words in front, so `palm_spring.txt`'s three `expect hud` lines still hold. On `tank_full`: "Dust Gulch's tank is filling and the marshal has steam. The Company's gate on the Lode track is next, and it is not built yet". An active side quest keeps its say first, as now.

**For later build orders, not here:** the Company's gate as a step and the man in the good coat (5), `lode_workings` and the Bore (5 and 6), the dust moon (8), the first train, Moss on this platform, the train door and Pendle's joining (9), the mule cart as a door east (the outline's open question 16), and the bow's and boots' fourth tiers (question 6).

## Shelved and older saves

- **A build without the zone**: `zone_built:dust_gulch` is false. The seller makes no new offer and says her `met_mirra` line. The fan hurdle is shut with its Look. The `met_mirra` lead reads as it does today. A save with either quest active is shelved, as `test_drovers_road.gd` holds for the road; back in a build with the zone, the seller or the driver offers the shelved job again and steps already passed are not lost twice.
- **A save that already freed a camp**: `camp_cleared:windpump_row` and `camp_cleared:mule_wash` are the camps' own flags. The step is passed over when reached (`done_if`), the camp stays free after reload, and nothing pays twice.
- **Wrong order**: the row can be freed before Pendle, the keeper or the wagon is seen. The pump hand's filling line shows only at the `pump_hand` step. Test every order of the three looks and the fight.
- **One person, one place**: the water-seller is unchanged. Pendle is only on this platform, the pump hand only at this tank, the mule driver and the saloon keeper only here. No `If_` pair shows two of anyone in any state, loaded or live.
- **Decorative**: the wagon, the gate, the waystone, the crane, the fronts and the mule add no reward, cost or chore. No pickups, no fees, no rest that moves the story.

## Play it from Palm Spring

`game/tools/routes/dust_gulch.txt`, with `#! args: --test-build` and `#! save: dust_gulch.save.json`. **The save is the test build's own save from the last session of a passing `palm_spring.txt` on this branch, copied byte for byte.** Nothing in it is written by hand. Say in the route's header which head it was taken at.

It starts where that route ends: in `drovers_road` at the Rift's gate, both Palm Spring jobs done, `met_mirra`, 1112 Glint, no gear, the tracker showing "Mirra saw the water run north under the Lode".

1. Walk the road west to the seller. Talk and leave it at Not now: she says "The cart can go round again tomorrow", neither quest starts, the fan hurdle is shut and its Look reads. Picture.
2. Talk again and click Yes: `a3_steam_for_the_marshal active enter`, the hurdle gone, Glint unchanged. Picture.
3. Through `ToDustGulch`. Expect the zone, the tag, the step `pendle`, four enemies (the wash is empty), the sun dial on the fan road and off on the porch. Pictures of the street and the platform.
4. Pendle's Look, the keeper, the wagon's Look (no choices shown, Glint unchanged). `restart` here: same step, same people.
5. The pump hand's line before the fight. Then `fight` the row. Expect `camp_cleared:windpump_row` and no enemies. Write the measured Glint into the route; do not guess it. Pictures of the row before and after. The pilot does not know shade: the audit, not this route, judges the glare.
6. The pump hand: the tank's water mark shown. Pendle: the plume shown, the quest done, plus 40 Glint, `tank_full`, `met_pendle`, no `folk:pendle`, the new lead on the tracker. Picture of each reply.
7. `restart`: nothing pays again, Pendle still awake, the row still free.
8. The mule driver: Not now, then Yes. Two enemies. `fight`, the mule's Look, the report, plus 20 Glint. `restart`.
9. The Lode gate's Look and the waystone. Pictures.
10. Back down the fan road to `drovers_road`: arrive in the bend with no prompt showing, one seller under her awning, then through the door again.

The route's last save is the next strand's input. Keep the original failure evidence for the audit.

**Existing routes whose expects this could touch. None may change without asking Claude A first.**

- `palm_spring.txt` line 190, `expect said The cart can go round again tomorrow` (holds only if the offer's first page is that line), and its `talk` there must still end on Not now.
- `palm_spring.txt` lines 170 and 209, `expect hud Mirra saw the water run north ...` (hold only if the new lead keeps those words in front).
- `palm_spring.txt` lines 68 and 69, the stand at (60, 384) with `expect focus OrchardWay` and `expect prompt Look`.
- `palm_spring.txt` lines 196 to 208 and `drovers_road.txt`'s return through the Rift: the road's spawns and door.
- `desert_line.txt` and `rift_crossing.txt` expect `seen:act2_end` only; they are touched only if the end card changes (question 5).

## Tests to write

- **`game/test/test_dust_gulch_map.gd`**: the zone is in the test build and not shipped; the scenes are what the plans write; the place is closed and every Look, person, door and spawn can be walked to in each state; the two doors meet and the fan door follows its condition; one of each person in every state; tall things stand where nobody walks; one shade per caster; the home distances above; a downed player gets up in shade.
- **`game/test/test_dust_gulch_quests.gd`**: each quest is the outline's row (events, 40 and 20 Glint, flags); no step is skipped and the tracker names each; every order of looks and fight; Not now starts nothing; one Yes with the barrel still waiting starts both and neither reply is lost; reload at each step; shelving without the zone and coming back; no double pay; the wagon offers no choice and changes no Glint; Pendle gains no `folk:` flag; the leads; the words added have no dash and claim no sound (`test_drovers_road.gd`'s `SOUNDS` list).
- **The glare distance check**, in the map suite: the method of `test_palm_spring_map.gd` for both row shooters at 40 px, plus the longest walk from any cell of the row, printed.
- Add both quests to `game/test/story/test_act3.gd` if it exists by then; the outline names it and it is not on main.

**Existing suites that hold exact counts or lists which will follow the data. Ask before changing any of them, and change only the number or list named.**

- `test_menu_model.gd` line 140: `Quests.defs.size()` is 34; two quests make it 36.
- `test_test_build.gd` lines 118 to 119 and 165: the zone table and the order of `Zones.add_test_zones()`; `dust_gulch` goes last.
- `test_drovers_road.gd`: the scenes against their plans, the closed place and its ways, the shade and caster counts (they follow the plan's lists; the stub adds none), the doors, and the earlier lines of the water-seller.
- `test_palm_spring_map.gd`: the approaches table and the walk grid (the stub adds reachable floor); `test_palm_spring_quests.gd`: what the seller says once both jobs are done.
- `test_caravan_cloth.gd`: see question 1, the cloth behind a waiting offer.
- Only if the end card changes (question 5): `test_drovers_road.gd` line 1460 and `test_rift_crossing.gd` line 1283 (three `act2_end` cards), and `test_desert_line.gd` line 700 (58 texts, "the card's 3 three times over").

## Files

**To add**

- `game/data/plans/dust_gulch.json`, `game/tools/gen_dust_gulch.py`
- `game/zones/dust_gulch/dust_gulch.tscn` and whatever part scenes or small script the generator needs (generated, not hand edited)
- `game/data/quests/a3_steam_for_the_marshal.json`, `game/data/quests/a3_the_lost_mule.json`
- `game/data/dialogue/dust_gulch.json`
- `game/test/test_dust_gulch_map.gd`, `game/test/test_dust_gulch_quests.gd`
- `game/tools/routes/dust_gulch.txt`, `game/tools/routes/dust_gulch.save.json`

**To change**

- `game/data/test_build.json`: the zone, last in the list
- `game/data/plans/drovers_road.json` and `game/tools/gen_drovers_road.py`: the stub, hurdle, Look, door and spawn only; then the regenerated `game/zones/drovers_road/*.tscn`
- `game/data/dialogue/palm_spring.json`: the seller's two offer entries; `game/data/dialogue/drovers_road.json`: `fan_way`
- `game/data/leads.json`: the two leads (and the card only by question 5)
- `game/test/test_menu_model.gd`, `game/test/test_test_build.gd`: the counts above, after asking
- `docs/vision/regions/dust-gulch.md`: this page, rewritten as what was built; `docs/story/act3.md`: build order 4's "Built" note; `docs/godot.md`: the test build's zone and route list

Not to change: `actors/player.gd`, `world/glare.gd`, `world/shade_pool.gd`, `core/dialogue.gd`, `core/quests.gd`, `data/gear.json`, any enemy, raid or wave, any other route.

## Questions for Claude A

1. **How the marshal's job is offered.** _Recommended: the same Yes / Not now offer on `accept:water_seller_spring`, its first page her existing line._ The outline says `talk:`, but the built chapter 1 uses `accept:`, and a plain talk would start the job in the last step of `palm_spring.txt` and break its expects. One cost to know: `core/dialogue.gd` shows no gear offer on an `accept` entry, so Caravan cloth is not offered while this offer waits. That is already so today while the barrel waits. The fallback is a change to `dialogue.gd`, which this job should not make.
2. **How The lost mule starts.** _Recommended: a Yes / Not now offer on `accept:mule_driver`._ The outline says `talk:mule_driver`. An offer keeps a camp from appearing because of a stray key press, and matches the barrel.
3. **When the wash's camp exists.** _Recommended: only once The lost mule has started, as the grove's camps wait for The dry pool._ It also keeps the route's pilot at the row, since `fight` walks to every camp it can reach. The row's camp is always there: nobody enters the zone before the marshal's job starts.
4. **The lead after The dry pool.** _Recommended: keep "Mirra saw the water run north under the Lode. The pool is still dry" and add one sentence naming the seller and the fan._ It sends the player to the offer and leaves `palm_spring.txt` unchanged. Note that `leads.json` holds no entry on `zone_built:dust_gulch` today; the `met_mirra` lead only says so in its `why`.
5. **Act 2's end card.** It says "not built yet past the edge of Palm Spring", which was already loose after build order 3 and is untrue with this zone. _Recommended: a fourth `act2_end` card on `zone_built:dust_gulch`, first in order, ending "The journey there is not built yet past Dust Gulch. The stationmaster at Cogsworth can run the desert line's train as far as the Rift."_ It changes three exact counts in three suites (listed above). The cheaper answer is to leave the card alone until build order 9.
6. **The bow's and boots' fourth tiers** (Sinew backing at the saloon keeper, Mule-driver's soles at the mule driver). The outline puts them on sale when these two quests end, but lists the gear rows under build order 9 "or as a small one of their own"; Palm Spring added Caravan cloth with its strand. _Recommended: not in this job; a small PR of its own straight after._ `gear.json` is a shared file, and a fourth roll charge changes the very fight this job must have audited.
7. **How "the tank is full" is shown before the reward.** `tank_full` is the quest's reward, set by the last talk, yet Pendle must already have steam at that talk. _Recommended: draw the tank's water mark and Pendle's steam on `past: [quest, pump_hand]`, and keep `tank_full` as the reward for later quests to read._ No new flag.
8. **Where the door leaves the road.** _Recommended: north off the bend behind the grove hurdle, as drafted._ Mirra points north and the outline says "up the fan". West is the orchard, which build order 7 owns.
9. **The Lode gate's speaker id.** _Recommended: `lode_gate`, the id build order 5 uses for its step, with a "not built yet" line now._ One thing, one id; build order 5 then adds entries and no node.
10. **A train at the buffer?** Act 2 says Pendle "went with the last train", and the outline's block-out lists a platform, a buffer and a crane but no train. _Recommended: draw none in this job, and have Pendle say only that he "came west with the last train"._ Where that train stands is build order 9's to settle with the train door.
11. **Pendle's look.** _Recommended: a named stand-in figure in brass, not a cast sheet._ The outline says the stand-in does not decide between the clock-headed automaton and the gunslinger; the draft line says "brass marshal" and nothing about a hat or a dial.
12. **The row's rule of 40 px.** _Recommended: measure it as Palm Spring does (stands inside a shooter's leash), and also print the longest walk from any cell of the row._ On paper both are 35.3 px. If the audit finds the three shadows too kind for "the hard fight", the lever is the shadows' length (80 px now), not a fourth caster.
13. **The size.** _Recommended: 640 x 384._ The outline says "about two screens by two" and also "not the plan's whole 544 x 320 town", which is smaller than two screens by two. Read here as: the zone is two screens by two and holds a cut-down town plus the fan, the row and the wash.
