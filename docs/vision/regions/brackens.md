# The Brackens moor (first version, 4 Dec 2026; one audit round and its fixes the same day)

The overworld half of act 1's Brackens strand: the gap, the Drover's Road, the drove well, the shepherd's hut and the two spurs, as one zone (`brackens`). Three of the strand's four quests play on it from start to finish, and the fourth, The cut rope, begins here and goes down into the barrow (`the_barrow`, a zone of its own, with its own page). It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/brackens.json` by `game/tools/gen_brackens.py`; `game/test/test_brackens.gd` holds the numbers on this page.

**Two kinds of line are on this page.** A line headed "Matt, <date>" quotes his words. Everything else is Claude A's reading (4 Dec): it is not his, and where it is a look, a place on the map, a name or a number he has not seen it is listed again under "Still open for Matt".

- Matt, 4 Dec: "Brackens strand" (what comes after the Frostline; `decisions-2026-12-01.md`, "Added 4 December").
- Matt, 1 Dec: "the game needs to feel like a proper game. think about what that means".
- Matt, 1 Dec: "you're spending a lot of time on small things. think about how you can progress faster".

Claude A's reading (4 Dec) of those three: play first, in the test build, with stand-in art, built the way the ice caves were (#555); the land comes from the region's brief (`home-valley-frostline-brackens.md`: a low heather ridge with pines and gorse, two bluffs either side of the gap where the Drover's Road leaves the valley, the drove well, sheepfolds and a shepherd's hut along the road, the Heather spur and the Fold spur) and the quests from `docs/story/act1.md`, unchanged.

## The one idea: open ground, and what little stands on it

Claude A's reading (4 Dec). After the tight ice caves the moor is wide and windy: long sightlines, the road as the spine, the gap's two bluffs as the landmark you steer by, and two spurs as short side trips. Almost nothing stands on it, so the few things that do decide each fight: the thicket's gorse stops arrows, the road has nothing on it but the dog that runs it, and the spur has three stones. No new ability: walking, the arrow and the roll. Two of the three fights use the enemy roles the game already has as they are (`enemies/slice_enemy.gd`); the dog adds one small behaviour to a role (below). All three wear the woodland creatures' looks until the Brackens' own are drawn.

## The map in words

One zone, 864 x 480 world px (2.7 screens wide, 2.7 high), the road running east to west through its middle.

| Place | Where (world px) | What is there | What it offers (pillar 2) |
| --- | --- | --- | --- |
| The valley side | x 696 to 864, y 208 to 480 | In from Crossroads at the east edge, on the Drover's Road. The drover at his fire north of the road; Iona at the gap's mouth; the thicket south of the road | The first screen holds the whole first quest: the drover, the gap ahead between its two bluffs, the gorse the flock ran into |
| The gap | x 592 to 696, y 256 to 336 | 80 px between the north and the south bluff, the road through its middle | The landmark: seen from the arrival and from most of the moor |
| The moor | x 208 to 592, y 56 to 448 | Open ground, more than a screen each way. The shepherd's hut and her hearth just through the gap, north of the road; the road's long bend; the drove well a short way south of it; the hermit at his fire on the north side | The hearth (a rest), the well, the hermit, and the road, where the dog runs |
| The west reach | x 0 to 208, y 232 to 320 | The road running on to the west edge, between the mouths of the two spurs. A waymark on its south verge where it leaves | Where the road goes, and why the walk stops here (the waymark's line) |
| The Heather spur | x 96 to 184, y 24 to 232 | A tongue 88 px wide and 208 long going north from the road, three standing stones on it, the tor at its end | Wool on the stones before the ram is asked for; then the ram |
| The Fold spur | x 24 to 208, y 320 to 440 | The broken sheepfold; the barrow's mound at its west end, its mouth facing east | The barrow's mouth, shut, and what it says; the paw prints leading to it from the well, round the fold |

Everything outside those rectangles is heather bank or bluff: solid, so the zone's shape is the walkable shape.

**Solids the art pass must draw to.** These are rules of play, not of the stand-in drawing:

- **Gorse is tall gorse.** The thicket's clumps stop arrows, which makes them the flock fight's cover. A solid is low (shots fly over) when its picture stands under 64 texels (`docs/physics.md`), so the gorse must be drawn over a head high; the stand-in is 66 texels (`gorse_height`). **No slit in the gorse** (4 Dec, the final chain): two clumps, or a clump and the bank, either meet or leave 16 px, twice a creature's body. Two 8 px slits (one between two inner clumps, one between the first edge clump and the west bank) were exactly a creature's body wide: a rusher wedged in one and every arrow from beside it stopped on a corner. The first edge clump now grows out of the bank, and the two inner clumps are one hedge down to the south bank. `test_brackens.gd` checks the rule on the plan and, on the scene, that wherever in the thicket a creature's body fits it can be shot from an arc of 45 degrees inside its leash. The art pass inherits the rule.
- **The drove well stops a shot**, as every well does (`docs/physics.md`, never low). The fold's broken walls and the waymark are low.
- The standing stones, the tor, the hut and the barrow's mound are full solids.

## The fights

Each asks something different. No role's number is changed anywhere; what differs is how many, where, what stands near, and for the dog what it does between strikes.

| Camp | Quest step | Who | The ground | What it asks |
| --- | --- | --- | --- | --- |
| `gap_flock` | The scattered flock, `flock` | Four rushers (4 strength each, a 0.95 s tell, one heart) | The thicket: four clumps of gorse along the road with 16 px gaps, a hedge and a clump inside | A crowd in cover. From the road most arrows stop in gorse. Every rusher stands at least 120 px from the road's south edge, the drover, Iona and the arrival (their notice is 100), so the fight starts when the player leaves the road for the thicket. They wake together (each within 100 px of another), two strike at once (the shared cap), and they come out through the gaps: the gorse is their cover and the player's funnel |
| `stray_dog` | The shepherd's dog, `dog` | One road runner (below): 8 strength, a 0.95 s tell, one heart | 257 px of the Drover's Road, from just west of the hut to the spurs' mouths. Nothing solid stands on it, and on the open moor nothing is within 24 px of it | A moving target and a duel of timing with nowhere to hide: it runs past, darts in at whoever is near, tells, strikes once and runs on. The shots that count are the ones as it comes straight in and while it tells or recovers; the answer to the strike is a step or a roll |
| `spur_tor` | The road west, `ram` | One elite (12 strength, a 0.65 s tell, two hearts) | The Heather spur: 88 px wide, banks either side, the tor behind him, three standing stones (full solids) between him and the mouth | A charger where there is no room to run wide. The spur's mouth is 160 px from his home, outside his leash (140), so he cannot be woken from the road or drawn out onto it: he is fought on the spur. He strikes only along a clear line and his charge locks when his tell starts, so a stone between you and him makes him walk round or spend his charge on it |

**The road runner** (`enemies/road_runner.gd`; Claude A's reading, 4 Dec, after the audit judged a lone rusher on open ground "not a fight": it was freed in its first approach, in 3 s). A subclass of the slice enemy in the pattern of the raid's marcher (`enemies/raid_creature.gd`); it adds a run and changes nothing in the role:

- It runs its road to and fro at the existing run-in pace (the approach speed of 34 px a second times the run-in of 1.6: 54 px a second, a little faster than Bramble's run) and turns at each end. So the shepherd's line is true: "He runs the road above the gap, up and back."
- Whoever comes within its notice (100 px) with nothing solid between, it darts in at: the role's own approach at that pace, the role's own tell (0.95 s, drawn as every creature's is), one strike (one heart), the role's own recovery (0.65 s).
- Then it goes back to its run and keeps to it for 2 s before nearness turns it again. An arrow that lands turns it at once.
- It can always be hurt (it is out in the open; no glancing for being out of a camp's reach).
- Its strength is 8, the mossback's, so that it lives to arrive (Matt, 11 Nov, of the mossling: "a lone mossling now lives long enough to arrive") and is not freed in one approach even with bodkin heads: the arrows of one approach, from its notice to its strike, are 3 with the bow as it comes, 4 with the waxed string, and at most 8 strength's worth with bodkin heads if every one lands.
- It does not heal on its run. Three seconds after the player has left its ground (further than its leash, 140 px, from every point of the road) it is whole again, as a creature is that long after it is home.
- It draws nothing of its own: the tell, the freed look, their finite effects and reduced motion are the creature look's.

Played by the route's pilot on 4 Dec (real input, one run each): with the bow as it comes, 17 s, 17 arrows, 2 rolls, no heart lost; with the waxed string and bodkin heads, 12 s, 12 arrows, 1 roll, no heart lost. Most arrows loosed at it as it crosses miss; the ones as it comes in, tells and recovers land.

- **The dog and the ram are there once they are asked for.** The dog's camp stands in a Conditional until The shepherd's dog has started, the ram's until The road west has, as the woodland's shard crows wait for Moss's loaf. The road is quiet on the first walk to the well; the spur has only its stones and the wool on them.
- **Freed, not killed.** Each creature is freed as every shardstruck creature is (`enemies/freed_creature.gd`). The freed flock stands by the drover's fire the moment the thicket is cleared, whether or not the drover has been spoken to (`world/camp_news.gd` tells the zone when a camp is cleared, as a plate, a lever and a restore tell theirs; the card says "The sheep come out of the gorse and drift up to the drover's fire"). After the ram, he is with them; after the dog's quest is reported he sleeps in front of the hut by the shepherd's fire, paws in the air.
- **Out of order.** The thicket is beside the arrival, so the flock can be freed before the drover is asked. He then says what he sees ("here they come out of the gorse, meek as milk") and counts them at the next talk; the quest's own `done_if` carries the step. The dog and the ram cannot be met before their quests.
- **Glint.** The quests pay what their files say (30, 20, 60, 30). Each creature freed pays the existing fight Glint once (`data/balance/glint.json`: 3 a creature, so 18 for the moor's six). No new source and no sink.
- **Losing** costs what going down costs anywhere (a share of the carried Glint left as a cache where you fell), never progress: you get up by the shepherd's hearth (the zone's `start`), a freed camp stays free, and a camp not yet cleared is whole again.

## The quests on the ground

Unchanged: ids, steps and rewards are as they were. In `data/dialogue/brackens.json` three lines changed and one entry was added, all in this PR's own range or for what is now on screen: the drover's entry for a flock freed first (new), a second line for Iona once she has joined ("I'll see the drover's flock onto the road first. Then I'll follow you down to Crossroads."), and the waymark's line after The road west (it spoke of a flock gone by, and the flock is still at the fire).

1. **The scattered flock.** The drover at his fire (`talk:drover`), the thicket (`camp:gap_flock`), the drover again. The same talk starts The cut rope.
2. **The shepherd's dog** (side). The shepherd at her hut's door (`talk:shepherd`), the dog on the road (`camp:stray_dog`), the shepherd again.
3. **The cut rope**, its moor steps. The drove well (`talk:drove_well`): the rope bitten through, and from then on big paw prints run from the well across the heather, round the fold, to the barrow. The barrow's mouth is the next step (`enter:the_barrow`).
4. **The road west.** Once The cut rope is done the drover asks for the old ram (`camp:spur_tor`); then Iona at the gap (`talk:iona`): **Iona joins** (`folk:iona`, with `mover:drover_niece` and `region_free:brackens`). Iona is drawn from the cast; she stands at the gap from the first visit and has her own lines there. Joined, she stays at the gap and says she will follow to Crossroads; her move to town is not built.

The hermit sits at a fire on the moor's north side, off every path: one line, no quest.

## The barrow's door

- The door is in the barrow's mouth, a notch in the mound's east face on the Fold spur: `to` `the_barrow`, `spawn` `brackens`. Coming back out lands at the spawn `the_barrow`, beside the mouth, facing away from it.
- It is open when both hold: the barrow is in the build (`zone_built:the_barrow`) and the well has been looked at (`past: [a1_the_cut_rope, well]`), as the Frostline's cave door waits for the caves and the ice-cutter.
- **Shown.** While either is missing a hurdle stands across the mouth (a solid: the door cannot be walked into). It is two Conditionals over the same spot, one for each reason, so the mouth looks shut exactly while the door is.
- **Spoken.** The mouth's Look says which: before the well, a shepherd's hurdle tied across it to keep the sheep out; after the well, with no barrow in the build, "The barrow is still shut. The story goes on when it opens."; with the barrow in the build, the hurdle lies flat, its ties bitten through.
- **The tracker.** The cut rope starts without the barrow (its quest file does not ask for `zone_built:the_barrow`, and the file is unchanged). So in a build with the moor and without the barrow the tracker shows the quest's own step, "Go into the barrow on the Fold spur", and it is the mouth that says the barrow is not built. A lead cannot say it there, because a lead only shows while no quest is active. The moor and the barrow are in the test build together since 4 Dec (`the-barrow.md`): there the mouth is open once the well has been looked at, the hurdle is gone, and the mouth says "The way in is open". `game/tools/routes/brackens.txt` walks in through it, out again and in; the strand then plays on through `the_barrow.txt`, `the_barrow_old_fang.txt` (Old Fang, the shard, home across the moor to the lantern) and `brackens_west.txt` (the ram, Iona), each from the save the one before leaves.

## The way there

- **One door.** `to_brackens` in Crossroads, on the halt road one cell inside the halt door, with the spawn `brackens` beside it; on the moor, `ToCrossroads` at the east edge and the spawn `crossroads`. Crossroads' scene gained that door and that spawn and nothing else; a full `gen_village.py crossroads` drew every Crossroads picture as it was, and only the `inputs` stamp of `kit.json` (which covers the plan file) changed.
- **When it is open.** All three: the moor is in the build (`zone_built:brackens`), Home again is done (as the flock's quest and its lead ask), and the first night is won (`first_night_won`). Shut, the player walks through to the halt door and is refused exactly as before: nothing is seen at the door, and the tracker says why (below). In a shipped build it is always shut.
- **Why it waits for the first night** (the audit's finding 3, and what was chosen). The door and its arrival stand on the first night's lane: the lane starts at (0, 300), the raiders appear 20 px along it, the arrival is at (40, 300). The other choice was to move the door at least 100 px off the lane, and the west edge has no honest place for that: its only other drawn way out is the garden walk, which is the woodland's, and the rest is lawn, bank and wall, where a door would need new art. So the place is kept and made safe: a raid not yet won is announced on every walk into town, and once the first night is won there is none to announce, so walking in from the moor cannot announce or restart one, and the door is shut for as long as a night can be running. A later raid on the same lane (the wolf moon) will ask the question again.
- **Why there at all.** On the world plan the Drover's Road leaves the valley westwards past Valley Halt and through the gap. Valley Halt is not built, so the moor is reached from the halt road's west end, as if the halt were walked through. When the halt is built the door belongs on its far side.

## What the tracker says

Leads show only while no quest is active, the first whose condition holds. The strand's five stand after every Frostline and valley lead.

| When | The tracker |
| --- | --- |
| Home again done, the flock not started, the moor in the build, the first night won (the door's own conditions) | The Drover's Road: A drover is stuck at the Brackens gap. Take the halt road west out of Crossroads |
| The same, the first night not yet won (the door is shut) | The Drover's Road: The shardstruck are camped on the halt road. The road west to the Brackens opens once Crossroads has held a night |
| The cut rope done, The road west not started | The Brackens: Old Fang is free and the moor's shard is home. Tell the drover at the gap |
| The road west done, the moor's shard not in the lantern (not reached in play as the quests are written; a guard) | Crossroads: Iona has joined. Set the Brackens' shard in the lantern on the square |
| Three shards home, The circle wakes not started, the circle's trial in the build (the test build since 6 Dec, `circle-trial.md`) | The stone circle: Three great shards are home in the lantern. Look at the lantern on the square: its light wants to go up to the stone circle |
| Three shards home, The circle wakes not started, in a build without the trial | The stone circle: Three great shards are home in the lantern. The stone circle is still asleep. The story goes on when it wakes |

The last is in the words of the sealed ice caves' lead. The circle's own quest no longer starts at the lantern while its trial is not built: its start asks for `zone_built:circle_trial` beside the three shards (4 Dec, with the barrow; Claude A's reading), as Under the snout asks for the ice caves, so the lead stays true and no quest waits at a stone nobody can speak to. The stones, the trial and Cairn are placed since 6 Dec, in the test build's zone `circle_trial` (`circle-trial.md`; Claude A's reading), where the line before the last takes over and the lantern starts the quest.

## The shepherd's hearth

A rest like the bothy stove (`world/rest_spot.gd`): full hearts and a save, for nothing, never in a fight. It is the peat fire by the shepherd's door, in the middle of the moor between the gap and the spurs, more than its fight range (160 px) from every camp's home and from every point of the dog's road (170 px from its near end), so a creature at home or on its run never forbids it. A downed player gets up beside it.

## What is stand-in

All of it: the ground, the bank, the road, the bluffs, the gorse, the stones, the hut, the well, the fold's walls, the barrow's mound and its hurdle are flat polygons; the drover, the shepherd and the hermit are coloured figures with their names over them; the sheep, the dog asleep and the fires are blobs; the flock, the dog and the ram wear the woodland's boarlet and thornback. Only Iona is drawn (her cast art). The Brackens kit's pieces (`game/kit/pieces`, the lab zone `brackens_lab`) are not used here: placing them is the art pass.

## Still open for Matt

Each of these is Claude A's reading (4 Dec) and waits for him.

- **Where the door to the Brackens sits**: the halt road's west end in Crossroads now, on the first night's lane, and so shut until the first night is won. It is a map decision: the world plan has Valley Halt between the town and the gap.
- **That the moor waits for the first night to be won**, which follows from that place.
- **The moor's size and shape**: one zone of 864 x 480 px, the brief's 800 x 2700 px of ridge drawn together so the strand plays on about seven screens; where the hut, the well, the hermit and the two spurs sit on it.
- **The rest at the shepherd's hearth**, and that a downed player gets up there rather than at the east edge.
- **The dog and the ram appearing only once asked for.** The other way is to have them out from the first visit (the quest files allow a camp cleared early).
- **The dog as a road runner**: the new behaviour itself, and its numbers (8 strength, the run at 54 px a second, 2 s of running on after a dart, whole again 3 s after the player leaves its ground).
- **The looks**: the whole zone's art, the drover, the shepherd and the hermit, the Brackens' own creatures (sheep, dog, ram), the barrow's mouth.
- **The names on screen**: "The Drover's Road", "The Brackens" and "The stone circle" as the leads' titles, "The shepherd's hearth", "Waymark", "Standing stones", "The barrow's mouth".
- **The new lines**: the hearth's two, the mouth's four, the stones' two, the waymark's two, the drover's for a flock freed first, Iona's that she will follow, the five leads, and the flock's beat card ("The flock is calm").
- **Promises in older lines that nothing on screen keeps yet**: the drover's fleece (the quest pays 30 Glint) and his niece with her loom (`mover:drover_niece` is set and nobody moves in); Iona's move to Crossroads.
- **The road's west end**: closed at the zone's edge, with the waymark saying so. Where it leads is the steppe, another region.
