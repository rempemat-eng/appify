# Valley Halt and the Millrace landslip (first version, 7 Dec 2026)

Act 1's last quest, the whole of _The Millrace landslip_ (`game/data/quests/a1_the_landslip.json`): Moss asks for the halt's platform to be rebuilt, the player pays it at the halt, walks the line into the Millrace cutting, frees the shardstruck boars dug into the landslip, and tells Moss. That ends act 1 (`act1_done`). It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/millrace_slip.json` by `game/tools/gen_millrace_slip.py`; the rooms are run by `game/world/millrace_slip.gd`, and everything else is what the game already had: Codex's creatures (`enemies/slice_enemy.gd`), the shepherd's dog's run (`enemies/road_runner.gd`), the camp of rooms (`world/camp.gd`, `data/camps.json`), restore marks (`world/restore_site.gd`), Conditionals and the story's cards and leads (`data/leads.json`).

**Whose design this is.** Two kinds of line are on this page, as on the decisions pages. A line headed "Matt" quotes his words. Everything else is **Claude A's reading (7 Dec)**: the zone, its door, the fight, the heaps and every number below were drafted by Claude A and its builder and have not been seen by Matt. They bind nobody until he has played them; the list at the foot says what waits for him.

- Matt, 1 Dec: "the game needs to feel like a proper game. think about what that means" (`decisions-2026-12-01.md`).
- The story's own words, written by Claude K before this page (`game/data/dialogue/a1_valley.json`, `docs/story/act1.md`): Moss, "Valley Halt's platform is matchwood and the Millrace cutting's under a landslip. Fix both and Cogsworth's a morning's ride away"; "The halt's platform first, then the Millrace cutting. The slip's full of boars dug in for the winter"; the mark, "You pay 60 Glint for sleepers and planks. The platform goes back up, lamp and all"; "The landslip's gone? Then the line to Cogsworth runs."
- The world's rules (`world-rules.md` 11.1): a way is a thing being mended at a chokepoint, and W3 is "a landslip in the Millrace gorge"; once open, open for good.
- Matt has said nothing about the halt or the landslip themselves.

## The one idea: boars on the rails

Claude A's reading (7 Dec). The circle's trial was an exam of what the regions taught and added nothing. This fight is the valley's own and has one rule of its own, made from a creature the player has met once: the shepherd's dog on the Brackens road, which runs its road to and fro, darts in at whoever comes near, strikes once and runs on. Here that creature is a boar and its road is a rail. The cutting is a corridor 56 px across with the line down its middle, so a boar on its run is where the player wants to walk, and the fight is about where to stand: off the rails, in a refuge in the wall, or at the far end of a boar's run.

The cutting is cleared in stages. It is one camp of three rooms, each behind a heap of the slip that lies across the line. Freeing a room's boars takes its heap away, and the next room wakes.

| Room | Its boars | What it asks |
| --- | --- | --- |
| The mouth | one on the rail, one standing by the heap | the rule, with one runner: it comes down the line at you, and the one by the heap fights as any camp creature does |
| The cutting | two, a rail each, starting from opposite ends | two runs that cross: there is no end of the room that stays empty |
| The slip's head | one on the rail, two dug into the slip either side of the line | the runner behind you while you free the two that stand |

Seven creatures, four of them runners. No creature kind, number or rule is new: a runner is `RoadRunner` exactly as on the moor (strength 8, the run-in pace, one dart and one strike, two seconds of running on before it turns on anyone again), and one that stands is a rusher exactly as in the woodland. They wear the woodland's boarlet look. `game/test/test_millrace_slip.gd` holds the scene to that.

**What was not used.** A boss: act 1 has had three, and the story's last fight is the wolf moon. Shooters: in a corridor with a runner they make the refuges useless. A timer on the heaps, or anything to carry or fetch: the brief was no chore.

## The place

One zone holds the halt and the cutting. On the world plan they are far apart (the halt is west of Crossroads; the cutting is on the line near Cogsworth), and the walk between them is the valley line itself, which is not built. So the line is drawn short: the platform, a siding's length of track, and the cutting begins. This is a stand-in for the distance as much as for the art, and it is on the list for Matt.

| Thing | Where (world px) | Why there |
| --- | --- | --- |
| The zone | 608 x 216 | two strips: the road along the top, the line below it, a bank between |
| The halt road | y 24 to 64, the whole width | it is the Drover's Road: in from Crossroads at its east end, on to the Brackens gap at its west end |
| The yard | 96 x 56, south of the road at its west end | the platform's mark and the halt's name board; a downed player gets up here |
| The platform | 96 x 24, between the yard and the line | 24 px deep, as the size guide has a halt's platform; 96 long where the guide has 192 to 240 |
| The line | two rails 12 px apart, from a buffer by the platform to the east edge | the boars' runs lie on the rails |
| The cutting's three rooms | 144, 144 and 136 px long, 56 across | each a little under half a screen, so a room is seen whole |
| The heaps | 8 px thick across the line between rooms; the slip itself 32 px, to the east edge | each stands on its room's flag and is a full solid: nothing is shot or walked past it |
| The refuges | one a room, 24 x 16, in the north wall | a place to stand off the rails |

**The platform is the way down.** Before the 60 Glint is paid the platform is a heap of matchwood, and it is a solid: it lies across the only way from the yard to the line. Paid, it is planks with a white edge, a lamp and a name board on the bank beside it, and the player walks over it onto the track. So the quest's order (the platform, then the cutting) is the place's order too, and the visible change is the door.

**The way in is the halt road.** Crossroads' west door (`to_halt`) has always been refused, and since 4 Dec the Brackens door stands one cell inside it on the same road. The halt's door (`to_millrace_slip`, 4 x 40 px) stands against the inside of the Brackens door, and is shut until _The Millrace landslip_ has started (and in any build without this zone). Until then the road leads to the moor as it did. From then on it leads to the halt, and the moor is reached through the halt, by the road's west end (`ToBrackens`): that is the world plan's order, Crossroads, the halt, the gap. The moor's own door back still leads straight to Crossroads. A door draws nothing, so Crossroads' tag does not change. The door is 4 px wide, not 8, so that the arrival from the moor (x 40) stays 20 px clear of every door, as it was.

**The restore is this plan's.** `halt`, 60 Glint, offered once Moss has asked, is in `data/plans/millrace_slip.json`, not in Crossroads' plan: the halt is no part of the town (`docs/story/act1.md` had listed it for Crossroads' plan). `core/village.gd` now adds the restores of a test-build zone's plan only in the test build (`add_test_restores`, as `core/zones.gd` adds the zones): in a shipped build, which has no halt, `halt` is not a site at all. Without that the story's own model failed, rightly (`game/test/story/test_story_model.gd`: every restore that exists must be payable from every state, and a mark in a zone the build does not have never is).

## How it runs

- **Moss offers the quest** once _The wolf moon_ is done and the zone is in the build (the quest's start asks for `zone_built:millrace_slip`, as the circle's asks for its trial). In a build without the zone she does not, a save that holds the quest active is put back to not started when it loads (`core/quests.gd` `shelve_unbuilt`), and the lead says the line is still down.
- **Every room is dug in until what wakes it** (`data/camps.json`, `wake_if`): the platform rebuilt for the mouth, the room before it cleared for the others. Dug in, its boars are seen, dim and still, and are switched off and out of the physics. Each is behind a solid.
- **A room wakes 2 s after its condition holds** (`rest`), and again 2 s after every load of the zone. The clock stops while a talk is open.
- **A room cleared** sets its flag, its heap goes, the game saves, a card says so ("The first heap slides", "The cutting opens"), and dust settles where the heap stood (`world/camp_settle.gd`: finite, still under reduced motion).
- **The last room cleared is the camp cleared** (`camp_cleared:millrace_slip`): the slip itself goes, the quest's step is done and sets `way_open:W3`, and the game's own card for a camp shows ("The landslip is clear"). Where the slip lay the rails run to the zone's east edge and stop there; a thing to look at says "The line to Cogsworth is open. No train has come down it yet."
- **Losing** is the game's own rule and no more: up again at the zone's start (the yard) with full hearts, a share of the carried Glint left as a cache where you fell. A cleared room stays cleared; the room that was lost is whole again and wakes after its rest.
- **Moss ends it**: 40 Glint and `act1_done`, the quest's own rewards, unchanged.

## The end of act 1

A card, once ("The line is open", "Here act 1 ends": "Valley Halt has a platform again and the Millrace cutting is clear, so the line to Cogsworth is open. The journey there is not built yet. The story goes on when it is."), and from then on the lead when nothing else has anything to say ("Act 1 is done. The line to Cogsworth is open, and the journey there is not built yet"). Nothing in the zone or the words offers a train, a ticket or a departure. Moss's last line is Claude K's ("A train to Cogsworth! I'll need to order things").

**Words added.** The halt's name board (three states), the line at the slip, three cards for the rooms, the end card and three leads (Moss's offer, the same in a build without the zone, and after the act). Every other line is Claude K's.

## The numbers, and where they are kept

| Number | Value | Where |
| --- | --- | --- |
| The platform | 60 Glint | the plan's `restores` (the story's number) |
| Rooms, their creatures, homes and runs | 2, 2 and 3 | the plan's `camp.rooms`; which creature is in which room, `data/camps.json` `millrace_slip` |
| What wakes a room, and its rest | 2 s | `data/camps.json` (`wake_if`, `rest`) |
| A run's length | 116, 112 and 100 px | the plan (`run`) |
| The cards' time | 4 s, the end card 14 s | `data/leads.json` |
| A runner's strength, pace, notice and leash | 8, 54 px a second, 100 px, 140 px | `enemies/road_runner.gd`, `enemies/slice_enemy.gd`, unchanged |
| Glint | 3 a creature, once (21), and the quest's 40 | `data/balance/glint.json` and the quest, unchanged |

No rule of any other zone, no creature, no price and no reward was changed. One line of `core/` was: `core/village.gd`, for the test build's restores (above).

## How it is checked, and what is not

- `game/test/test_millrace_slip.gd` (20 tests): the zone is in the test build only, under its tag, and is what its plan writes; the rooms are what `data/camps.json` and the plan say, runner for runner and run for run; no creature number is new; Moss offers the quest only after the wolf moon and with the halt built, and a build without it shelves the quest; the halt road's door is shut until the quest starts and leaves the Brackens door and the refused halt door as they were; every door's arrival is a spawn that stands 20 px clear of every door, and the doors carry the player there and back; the platform costs the 60 Glint its lines quote, is offered only once Moss has asked, and is the only way down to the line; the cutting is closed room by room and at every edge (a flood of the player's own body at each of the four stages); every creature's home and every step of every run is in its own room, clear of every solid by its own body and a texel, and can be walked to; every room is dug in until the platform is rebuilt; a boar on its run keeps to its rail and its room; the rooms one after another, each taking its heap away, with the Glint paid once; going down keeps the cleared rooms; no clock while a talk is open; Moss ends the quest and the act with the quest's own rewards, and the card and the lead say what they say; the words added have no dash and promise no train; the whole quest; and, in the whole game scene, the cards on the HUD, the save file after each room and the dug-in boars out of the physics.
- `game/tools/routes/millrace_slip.txt` plays the quest with real input in the test build: Moss, the halt road, the board, the mark and its 60 Glint, the three rooms with the driver's own pilot, the line, Moss again, the card, and a quit and a load.
- `game/test/story/test_act1.gd` and `game/test/test_test_build.gd` hold the new zone (a fixture stands in for it in the story's own test, as for the circle).
- **One step of the route is written by hand**, and its header lists every field: **the wolf moon.** The route's save is the one `circle_trial_cairn.txt` leaves, with _The wolf moon_ marked done as that quest's own end writes it. Its siege is being built on another branch.
- **Not checked:** anything by a person's hands or on a pad; whether five hearts are enough for seven creatures (the driver's pilot lost none, and it is a machine); how the runs feel; the fight with gear.

## What is stand-in

Everything seen: the bank, the road, the yard and the trackbed (flat polygons), the rails and sleepers, the matchwood and the mended platform, the lamp and the board, the heaps. The boars are the woodland's boarlets. A dug-in boar is a boarlet tinted with earth, standing still: nothing shows it buried. A heap that goes is there and then not, with the camps' settling dust. There is no sound of its own. The art backlog has the real pieces (`props-backlog.md`: the Halt's set, `mill_landslip`).

## Still open for Matt

None of this is decided. All of it is Claude A's reading (7 Dec).

- **The design itself**: boars that run the rails, in three rooms cleared in stages, with no boss.
- **One zone for the halt and the cutting**, with the line between them drawn short. The other way is two zones and the valley line between them, or a journey from the halt.
- **The halt on the road to the moor**: once the quest starts, the Brackens are reached through the halt. Whether the halt should stand there from the start of the test build, and whether the moor's door back should lead to the halt too.
- **The platform as the gate**: the cutting cannot be reached before the 60 Glint is paid.
- **Why a heap goes when its boars are freed**: they were dug into it, and it slides when they come out. Nothing is dug or carried.
- **The rooms' contents and the numbers**: seven creatures, four runners; the 2 s before a room wakes; the refuges.
- **The end of the act**: a card and a lead that say the journey to Cogsworth is not built. Whether act 1's end wants more than a card (the town on the square, the folk who joined).
- **The words**: the board, the line, the cards, the leads.
- **Touch.** The prompt is E or the pad's Y, as everywhere; nothing in the game takes a prompt by touch yet, so on a touch screen the platform cannot be paid.
- **The art and the sound**: all of it.
