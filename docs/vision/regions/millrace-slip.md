# Valley Halt and the Millrace landslip (first version, 7 Dec 2026)

Act 1's last quest, the whole of _The Millrace landslip_ (`game/data/quests/a1_the_landslip.json`): Moss asks for the line to Cogsworth to be opened, the player walks to the halt and down the line into the Millrace cutting, frees the shardstruck boars dug into the landslip, finds a Company pay tin where the slip lay, pays for the halt's platform with it, and tells Moss. That ends act 1 (`act1_done`). It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/millrace_slip.json` by `game/tools/gen_millrace_slip.py`; the rooms are run by `game/world/millrace_slip.gd`, and everything else is what the game already had: Codex's creatures (`enemies/slice_enemy.gd`), the shepherd's dog's run (`enemies/road_runner.gd`), the camp of rooms (`world/camp.gd`, `data/camps.json`), restore marks (`world/restore_site.gd`), Conditionals and the story's cards and leads (`data/leads.json`).

**Whose design this is.** Two kinds of line are on this page, as on the decisions pages. A line headed "Matt" quotes his words. Everything else is **Claude A's reading (7 Dec)**: the zone, its door, the fight, the heaps and every number below were drafted by Claude A and its builder and have not been seen by Matt. They bind nobody until he has played them; the list at the foot says what waits for him.

- Matt, 1 Dec: "the game needs to feel like a proper game. think about what that means" (`decisions-2026-12-01.md`).
- The story's own words, written by Claude K before this page (`game/data/dialogue/a1_valley.json`, `docs/story/act1.md`): Moss, "Valley Halt's platform is matchwood and the Millrace cutting's under a landslip. Fix both and Cogsworth's a morning's ride away"; "The halt's platform first, then the Millrace cutting. The slip's full of boars dug in for the winter"; the mark, "You pay 60 Glint for sleepers and planks. The platform goes back up, lamp and all"; "The landslip's gone? Then the line to Cogsworth runs."
- The world's rules (`world-rules.md` 11.1): a way is a thing being mended at a chokepoint, and W3 is "a landslip in the Millrace gorge"; once open, open for good.
- **Matt, 7 Dec 2026: "Earn it in the cutting".** His answer to the platform's 60 Glint being out of reach for a player who had spent the wolf moon's purse ("The platform's 60 Glint" below). Decided: the platform keeps its price and is no gate, and the cutting always pays for it.
- Matt has said nothing else about the halt or the landslip themselves.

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
| The yard | 96 x 56, south of the road at its west end | the platform's mark and the halt's name board; a downed player gets up here. The board's prompt is at the yard's east edge, at the board as it is drawn: lying in the grass before the restore, on its posts on the bank beside it after (16 px away; a prompt reaches 20) |
| The platform | 96 x 24, between the yard and the line | 24 px deep, as the size guide has a halt's platform; 96 long where the guide has 192 to 240 |
| The line | two rails 12 px apart, from a buffer by the platform to the east edge | the boars' runs lie on the rails |
| The cutting's three rooms | 144, 144 and 136 px long, 56 across | each a little under half a screen, so a room is seen whole |
| The heaps | 8 px thick across the line between rooms; the slip itself 32 px, to the east edge | each stands on its room's flag and is a full solid: nothing is shot or walked past it |
| The refuges | one a room, 24 x 16, in the north wall | a place to stand off the rails |

**The platform is no gate (Matt, 7 Dec: "Earn it in the cutting").** Before the 60 Glint is paid the platform is a heap of matchwood over its west three quarters, a solid, and the way down to the line is open at its east end, beside the matchwood. Paid, it is planks with a white edge over the whole strip, a lamp and a name board on the bank beside it. It can be paid before the fight or after. (In the first version the matchwood lay across the only way down and the platform had to be paid first.)

**The way in is the halt road.** Crossroads' west door (`to_halt`) has always been refused, and since 4 Dec the Brackens door stands one cell inside it on the same road. The halt's door (`to_millrace_slip`, 4 x 40 px) stands against the inside of the Brackens door, and is shut until _The Millrace landslip_ has started (and in any build without this zone). Until then the road leads to the moor as it did. From then on it leads to the halt, and the moor is reached through the halt, by the road's west end (`ToBrackens`): that is the world plan's order, Crossroads, the halt, the gap. The moor's own door back still leads straight to Crossroads. A door draws nothing, so Crossroads' tag does not change. The door is 4 px wide, not 8, so that the arrival from the moor (x 40) stays 20 px clear of every door, as it was.

**The restore is this plan's.** `halt`, 60 Glint, offered once Moss has asked, is in `data/plans/millrace_slip.json`, not in Crossroads' plan: the halt is no part of the town (`docs/story/act1.md` had listed it for Crossroads' plan). `core/village.gd` now adds the restores of a test-build zone's plan only in the test build (`add_test_restores`, as `core/zones.gd` adds the zones): in a shipped build, which has no halt, `halt` is not a site at all. Without that the story's own model failed, rightly (`game/test/story/test_story_model.gd`: every restore that exists must be payable from every state, and a mark in a zone the build does not have never is). **The cost of that: the model's guard does not see the halt's 60 Glint at all**, because it plays the shipped build, and the rule holds for any later test-build zone's restores too. What is true of the 60 Glint in the test build is in "The platform's 60 Glint" below.

## How it runs

- **Moss offers the quest** once _The wolf moon_ is done and the zone is in the build (the quest's start asks for `zone_built:millrace_slip`, as the circle's asks for its trial). In a build without the zone she does not, a save that holds the quest active is put back to not started when it loads (`core/quests.gd` `shelve_unbuilt`), and the lead says the line is still down.
- **The quest's steps are the cutting, the platform, Moss**, in that order (`a1_the_landslip.json`): the cutting pays for the platform. A platform paid early is a step already done when the cutting is.
- **Every room is dug in until what wakes it** (`data/camps.json`, `wake_if`): the quest started for the mouth (so it is awake 2 s after the player walks in), the room before it cleared for the others. Dug in, its boars are seen, dim and still, and are switched off. Until its heap goes a room is behind a solid. For the 2 s after that it stands in the open, so each dug-in boar has a body where it stands, a circle of its own size that is a wall: nobody walks into it or stands in it, an arrow stops on it as on a stone, and it cannot be hurt (the audit of 7 Dec, 4).
- **A room wakes 2 s after its condition holds** (`rest`), and again 2 s after every load of the zone. The clock stops while a talk is open. Every boar wakes from idle, the runners onto their rails: a hit in one room alerts the camp mates within 100 px, the next room's dug-in boar among them, and without the reset in `world/millrace_slip.gd` it woke already coming (the audit of 7 Dec, 3).
- **A room cleared** sets its flag, its heap goes, the game saves, a card says so ("The first heap slides", "The cutting opens"), and dust settles where the heap stood (`world/camp_settle.gd`: finite, still under reduced motion).
- **The last room cleared is the camp cleared** (`camp_cleared:millrace_slip`): the slip itself goes, the quest's step is done and sets `way_open:W3`, and the game's own card for a camp shows ("The landslip is clear": "A Company pay tin lies where the slip was, split open").
- **The pay tin** (`find` in the plan: 45 Glint) is laid where the slip lay at that moment, once in the life of the save (`found:millrace_pay_tin`). It is a cache of the save, the same thing a downed player leaves (`core/glint_cache.gd`, `world/glint_cache_pickup.gd`): walked over to pick up, and kept through a quit, a door and a defeat until it is. A save whose cutting was cleared before the find existed gets it on its next load. Where the slip lay the rails run to the zone's east edge and stop there; a thing to look at says "The line to Cogsworth is open. No train has come down it yet."
- **Losing** is the game's own rule and no more: up again at the zone's start (the yard) with full hearts, a share of the carried Glint left as a cache where you fell. A cleared room stays cleared; the room that was lost is whole again and wakes after its rest.
- **The platform's mark** shows its "!" once the cutting is freed; 60 Glint, as before.
- **Moss ends it**: 40 Glint and `act1_done`, the quest's own rewards, unchanged.

## The platform's 60 Glint

**Decided (Matt, 7 Dec 2026): "Earn it in the cutting".**

What was found (the audit of 7 Dec, 2). The wolf moon pays 60 Glint just before, exactly the platform's price, but nothing kept it: no defeat floor (`never_below` is 0), and Hale, at whose talk the wolf moon ends, offers a bow tier for 40 at her next talk. In the first version the platform had to be paid before the cutting and everything the quest pays lay behind it, so a player who bought one tier, with every other quest done, could not finish act 1. The story model's guard did not see it, because it plays the shipped build and `halt` is a site in the test build only.

What is built for it:

- The platform is no gate: the cutting can be freed with the platform unpaid.
- The cutting always covers the cost: its seven boars pay their usual 3 each (21) and the pay tin gives 45, **66 Glint against 60**, each of them once in the life of the save.
- So a player who arrives with nothing can always pay. `test_a_player_with_no_glint_earns_the_platform_in_the_cutting_and_the_find_is_given_once` plays it in the whole game scene from 0 Glint: the quest, the three rooms, the tin, the mark, Moss, act 1 done with 46 Glint. It also holds that the tin is laid once: not again on a load of the zone, a walk out and in or a defeat, before it is picked up or after.
- The price, the quest's rewards (40 Glint, `act1_done`) and `way_open:W3` are as they were. The story model's guard is as it was and still does not see the halt; the test above is what holds this.

The 45 Glint is new income (the act's total goes from about 258 to about 303 against gear's 370). The number is Claude A's, to cover the price "with a little to spare"; it is on the list below.

## The end of act 1

A card, once ("The line is open", "Here act 1 ends": "Valley Halt has a platform again and the Millrace cutting is clear, so the line to Cogsworth is open. The journey there is not built yet. The story goes on when it is."), and from then on the lead when nothing else has anything to say ("Act 1 is done. The line to Cogsworth is open, and the journey there is not built yet"). Nothing in the zone or the words offers a train, a ticket or a departure. Moss's last line is Claude K's ("A train to Cogsworth! I'll need to order things").

**Words changed (7 Dec, for the new order).** Two of Moss's entries, Claude K's before: with the quest active she says "The Millrace cutting first. The slip's full of boars dug in for the winter, and a Company pay tin went under it. What's in the tin will pay for the halt's platform. Sixty Glint of sleepers and planks, the carpenter says"; and her offer ends "Free the cutting and mend the platform and the line to Cogsworth is open" where it said Cogsworth was "a morning's ride away". The quest's summary. 

**Words added.** The halt's name board (three states; after the act it says the timetable is still blank and no train has come), the line at the slip, three cards for the rooms, the end card and three leads (Moss's offer, the same in a build without the zone, and after the act). Every other line is Claude K's.

## The numbers, and where they are kept

| Number | Value | Where |
| --- | --- | --- |
| The platform | 60 Glint | the plan's `restores` (the story's number) |
| The pay tin | 45 Glint, once | the plan's `find` |
| Rooms, their creatures, homes and runs | 2, 2 and 3 | the plan's `camp.rooms`; which creature is in which room, `data/camps.json` `millrace_slip` |
| What wakes a room, and its rest | 2 s | `data/camps.json` (`wake_if`, `rest`) |
| A run's length | 116, 112 and 100 px | the plan (`run`) |
| The cards' time | 4 s, the end card 14 s | `data/leads.json` |
| A runner's strength, pace, notice and leash | 8, 54 px a second, 100 px, 140 px | `enemies/road_runner.gd`, `enemies/slice_enemy.gd`, unchanged |
| Glint | 3 a creature, once (21), and the quest's 40 | `data/balance/glint.json` and the quest, unchanged; and the tin's 45 above |

No creature, no price and no quest reward was changed; one source of Glint was added, the pay tin (Matt, 7 Dec). Two things outside the zone were. `core/village.gd` gained about 25 lines: `load_dir` skips the restores of a plan whose zone is a test-build zone, and a new function, `add_test_restores`, adds them when the test build is on (above). And Crossroads' road west leads somewhere else once the quest has started: to the halt, and through it to the moor.

## How it is checked, and what is not

- `game/test/test_millrace_slip.gd` (25 tests): the zone is in the test build only, under its tag, and is what its plan writes; the rooms are what `data/camps.json` and the plan say, runner for runner and run for run; no creature number is new; Moss offers the quest only after the wolf moon and with the halt built, and a build without it shelves the quest; the halt road's door is shut until the quest starts and leaves the Brackens door and the refused halt door as they were; every door's arrival is a spawn that stands 20 px clear of every door, and the doors carry the player there and back; the platform costs the 60 Glint its lines quote, is a site in the test build only, is offered only once Moss has asked, and does not gate the cutting (the way down is open beside the matchwood, and it can be paid before the fight); the name board's prompt is at the board as drawn, before and after; a player with no Glint earns the platform in the cutting and finishes act 1, and the pay tin is given exactly once (above); a save cleared before the find gets it once; the cutting is closed room by room and at every edge (a flood of the player's own body at each of the four stages); every creature's home and every step of every run is in its own room, clear of every solid by its own body and a texel, and can be walked to; every room is dug in until the quest starts, and the first wakes with the platform unpaid; all four runners, each on the game's own physics, keep to their room with the player in its refuge and are back on their rail with nobody near; a hit in one room does not wake the next already coming; a dug-in boar in the open is solid and cannot be reached; the rooms one after another, each taking its heap away, with the Glint paid once; going down in the game itself (the player's own `downed`, `game.gd`) keeps the cleared rooms and leaves the cache where he fell; no clock while a talk is open; Moss ends the quest and the act with the quest's own rewards; every line the zone added (24 of them) has no dash and none of a list of words a train to catch would need (a time, a day, a fare, boarding), and a line that names a train says none has come; the whole quest; and, in the whole game scene, the cards on the HUD, the save file after each room and the dug-in boars out of the physics.
- `game/tools/routes/millrace_slip.txt` plays the quest with real input in the test build: Moss, the halt road, the board, the mark left unpaid, down beside the matchwood, the three rooms with the driver's own pilot, the pay tin, the line, back to the mark and its 60 Glint, Moss again, the card, and a quit and a load. Its save holds 535 Glint, so the route does not show the cutting alone paying; the test above does.
- `game/test/story/test_act1.gd` and `game/test/test_test_build.gd` hold the new zone (a fixture stands in for it in the story's own test, as for the circle).
- **One step of the route is written by hand**, and its header lists every field: **the wolf moon.** The route's save is the one `circle_trial_cairn.txt` leaves, with _The wolf moon_ marked done as that quest's own end writes it. Its siege is being built on another branch.
- **Not checked:** a quit in the middle of a room; a real defeat in each room (one is played, in the second, by the player's own `downed` signal, not by losing hearts); anything by a person's hands or on a pad; whether five hearts are enough for seven creatures (the driver's pilot lost none, and it is a machine); how the runs feel; the fight with gear.

## What is stand-in

Everything seen: the bank, the road, the yard and the trackbed (flat polygons), the rails and sleepers, the matchwood and the mended platform, the lamp and the board, the heaps. The boars are the woodland's boarlets. A dug-in boar is a boarlet tinted with earth, standing still: nothing shows it buried. The name board in the grass is a pale slat. A heap that goes is there and then not, with the camps' settling dust. There is no sound of its own. The art backlog has the real pieces (`props-backlog.md`: the Halt's set, `mill_landslip`).

## Still open for Matt

None of this is decided. All of it is Claude A's reading (7 Dec).

- **The pay tin's 45 Glint** (the amount; "Earn it in the cutting" itself is decided, above), that it is a Company pay tin, and that it lies on the ground as a downed player's Glint does, with that look.
- **The design itself**: boars that run the rails, in three rooms cleared in stages, with no boss.
- **One zone for the halt and the cutting**, with the line between them drawn short. The other way is two zones and the valley line between them, or a journey from the halt.
- **The halt on the road to the moor**: once the quest starts, the Brackens are reached through the halt. Whether the halt should stand there from the start of the test build, and whether the moor's door back should lead to the halt too: today the halt is there on the way west and not on the way back.
- **Why a heap goes when its boars are freed**: they were dug into it, and it slides when they come out. Nothing is dug or carried.
- **The rooms' contents and the numbers**: seven creatures, four runners; the 2 s before a room wakes, during which its boars stand solid and cannot be hurt; the refuges. The first room is awake 2 s after the player walks into the zone, before he is near it.
- **The end of the act**: a card and a lead that say the journey to Cogsworth is not built. Whether act 1's end wants more than a card (the town on the square, the folk who joined).
- **The words**: the board, the line, the cards, the leads. Two of Claude K's lines lean towards a train that is not there and are reached for the first time: Moss at the last step, "Go and tell the tinkerers we're still here", and after it, "A train to Cogsworth! I'll need to order things". And in a build with the wolf moon but without the halt Moss would still speak her offer though no quest starts (no such build exists today).
- **Touch.** The prompt is E or the pad's Y, as everywhere; nothing in the game takes a prompt by touch yet, so on a touch screen the platform cannot be paid.
- **The art and the sound**: all of it.
