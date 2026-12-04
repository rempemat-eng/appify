# The Brackens moor (first version, 4 Dec 2026)

The overworld half of act 1's Brackens strand: the gap, the Drover's Road, the drove well, the shepherd's hut and the two spurs, as one zone (`brackens`). Three of the strand's four quests play on it from start to finish, and the fourth, The cut rope, begins here and goes down into the barrow (`the_barrow`, a zone of its own, with its own page). It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/brackens.json` by `game/tools/gen_brackens.py`; `game/test/test_brackens.gd` holds the numbers on this page.

**Two kinds of line are on this page.** A line headed "Matt, <date>" quotes his words. Everything else is Claude A's reading (4 Dec): it is not his, and where it is a look, a place on the map, a name or a number he has not seen it is listed again under "Still open for Matt".

- Matt, 4 Dec: the next block after the Frostline is the "Brackens strand".
- Matt, 1 Dec: "the game needs to feel like a proper game. think about what that means".
- Matt, 1 Dec: "you're spending a lot of time on small things. think about how you can progress faster".

Claude A's reading (4 Dec) of those three: play first, in the test build, with stand-in art, built the way the ice caves were (#555); the land comes from the region's brief (`home-valley-frostline-brackens.md`: a low heather ridge with pines and gorse, two bluffs either side of the gap where the Drover's Road leaves the valley, the drove well, sheepfolds and a shepherd's hut along the road, the Heather spur and the Fold spur) and the quests from `docs/story/act1.md`, unchanged.

## The one idea: open ground, and what little stands on it

Claude A's reading (4 Dec). After the tight ice caves the moor is wide and windy: long sightlines, the road as the spine, the gap's two bluffs as the landmark you steer by, and two spurs as short side trips. Almost nothing stands on it, so the few things that do decide each fight: the thicket's gorse stops arrows, the road has nothing on it at all, and the spur has three stones. No new ability and no new rule: walking, the arrow and the roll, against the enemy roles the game already has (`enemies/slice_enemy.gd`), in the woodland creatures' looks until the Brackens' own are drawn.

## The map in words

One zone, 864 x 480 world px (2.7 screens wide, 2.7 high), the road running east to west through its middle.

| Place | Where (world px) | What is there | What it offers (pillar 2) |
| --- | --- | --- | --- |
| The valley side | x 696 to 864, y 208 to 480 | In from Crossroads at the east edge, on the Drover's Road. The drover at his fire north of the road; Iona at the gap's mouth; the thicket south of the road | The first screen holds the whole first quest: the drover, the gap ahead between its two bluffs, the gorse the flock ran into |
| The gap | x 592 to 696, y 256 to 336 | 80 px between the north and the south bluff, the road through its middle | The landmark: seen from the arrival and from most of the moor |
| The moor | x 208 to 592, y 56 to 448 | Open ground, more than a screen each way. The shepherd's hut and her hearth just through the gap, north of the road; the road's long bend; the drove well a short way south of it; the hermit at his fire on the north side | The hearth (a rest), the well, the hermit, and the road with nothing on it, where the dog is met |
| The west reach | x 0 to 208, y 176 to 320 | The road running on to the west edge, between the mouths of the two spurs. A waymark where it leaves | Where the road goes, and why the walk stops here (the waymark's line) |
| The Heather spur | x 96 to 184, y 24 to 176 | A tongue 88 px wide and 152 long going north, three standing stones on it, the tor at its end | Wool on the stones before the ram is asked for; then the ram |
| The Fold spur | x 24 to 208, y 320 to 440 | The broken sheepfold; the barrow's mound at its west end, its mouth facing east | The barrow's mouth, shut, and what it says; the paw prints leading to it from the well |

Everything outside those rectangles is heather bank or bluff: solid, so the zone's shape is the walkable shape.

## The fights

Each asks something different and uses a role the game already has. No number of any role is changed; what differs is how many, where, and what stands near.

| Camp | Quest step | Who | The ground | What it asks |
| --- | --- | --- | --- | --- |
| `gap_flock` | The scattered flock, `flock` | Four rushers (4 strength each, a 0.95 s tell, one heart) | The thicket: four clumps of gorse along the road with 16 px gaps, three more inside. Gorse is a full solid: feet and arrows stop | A flock in cover. From the road most arrows stop in gorse, so the player goes in on foot, where the lines are short. Every rusher stands more than 100 px (their notice) from the road, the drover, Iona and the arrival, so the fight starts when the player chooses. They wake together (each within 100 px of another) and two strike at once (the shared cap); the clumps are the cover to break their lines with |
| `stray_dog` | The shepherd's dog, `dog` | One rusher | The road on the open moor: no solid within 100 px of it | A duel of timing with nowhere to hide: woken by an arrow it runs in at 1.6 times its speed, and the answer to its tell is a step or a roll, not a wall |
| `spur_tor` | The road west, `ram` | One elite (12 strength, a 0.65 s tell, two hearts) | The Heather spur: 88 px wide, banks either side, the tor behind him, three standing stones (full solids) | A charger where there is no room to run wide. He strikes only along a clear line and his charge locks when his tell starts, so a stone between you and him makes him walk round or spend his charge on it |

- **The dog and the ram are there once they are asked for.** The dog's camp stands in a Conditional until The shepherd's dog has started, the ram's until The road west has, as the woodland's shard crows wait for Moss's loaf. The road is quiet on the first walk to the well; the spur has only its stones and the wool on them.
- **Freed, not killed.** Each creature is freed as every shardstruck creature is (`enemies/freed_creature.gd`). After the flock is freed five sheep graze by the drover's fire; after the ram, he is with them; after the dog's quest is reported he sleeps at the hut's door, paws in the air, as the shepherd says.
- **Glint.** The quests pay what their files say (30, 20, 60, 30). Each creature freed pays the existing fight Glint once (`data/balance/glint.json`: 3 a creature, so 18 for the moor's six). No new source and no sink.
- **Losing** costs what going down costs anywhere (a share of the carried Glint left as a cache where you fell), never progress: you get up by the shepherd's hearth (the zone's `start`), and a freed camp stays free.

## The quests on the ground

Unchanged: ids, steps, rewards and every line already in `data/dialogue/brackens.json` are as they were.

1. **The scattered flock.** The drover at his fire (`talk:drover`), the thicket (`camp:gap_flock`), the drover again. The same talk starts The cut rope.
2. **The shepherd's dog** (side). The shepherd at her hut's door (`talk:shepherd`), the dog on the road (`camp:stray_dog`), the shepherd again.
3. **The cut rope**, its moor steps. The drove well (`talk:drove_well`): the rope bitten through, and from then on big paw prints run from the well across the heather to the Fold spur. The barrow's mouth is the next step (`enter:the_barrow`).
4. **The road west.** Once The cut rope is done the drover asks for the old ram (`camp:spur_tor`); then Iona at the gap (`talk:iona`): **Iona joins** (`folk:iona`, with `mover:drover_niece` and `region_free:brackens`). Iona is drawn from the cast; she stands at the gap from the first visit and has her own lines there.

The hermit sits at a fire on the moor's north side, off every path: one line, no quest.

## The barrow's door

- The door is in the barrow's mouth, a notch in the mound's east face on the Fold spur: `to` `the_barrow`, `spawn` `brackens`. Coming back out lands at the spawn `the_barrow`, beside the mouth, facing away from it.
- It is open when both hold: the barrow is in the build (`zone_built:the_barrow`) and the well has been looked at (`past: [a1_the_cut_rope, well]`), as the Frostline's cave door waits for the caves and the ice-cutter.
- **Shown.** While either is missing a hurdle stands across the mouth (a solid: the door cannot be walked into). It is two Conditionals over the same spot, one for each reason, so the mouth looks shut exactly while the door is.
- **Spoken.** The mouth's Look says which: before the well, a shepherd's hurdle tied across it to keep the sheep out; after the well, with no barrow in the build, "The barrow is still shut. The story goes on when it opens."; with the barrow in the build, the hurdle lies flat, its ties bitten through.
- **The tracker.** The cut rope starts without the barrow (its quest file does not ask for `zone_built:the_barrow`, and the file is unchanged). So in a build with the moor and without the barrow the tracker shows the quest's own step, "Go into the barrow on the Fold spur", and it is the mouth that says the barrow is not built. A lead cannot say it there, because a lead only shows while no quest is active.

## The way there

- **One door.** `to_brackens` in Crossroads, on the halt road one cell inside the halt door, open only while `zone_built:brackens` holds, with the spawn `brackens` beside it; on the moor, `ToCrossroads` at the east edge and the spawn `crossroads`. In a shipped build the door is shut and the player meets the refused halt door exactly as before. Crossroads' scene gained that door and that spawn and nothing else (`gen_village.py --no-render`: no picture and no baked ground was regenerated).
- **Why there.** On the world plan the Drover's Road leaves the valley westwards past Valley Halt and through the gap. Valley Halt is not built, so the moor is reached from the halt road's west end, as if the halt were walked through. When the halt is built the door belongs on its far side.
- **The lead.** With no quest active and nothing nearer to say, the tracker reads "The Drover's Road: A drover is stuck at the Brackens gap. Take the halt road west out of Crossroads" (only while the moor is in the build). After The cut rope it reads "The Brackens: Old Fang is free and the moor's shard is home. Tell the drover at the gap".

## The shepherd's hearth

A rest like the bothy stove (`world/rest_spot.gd`): full hearts and a save, for nothing, never in a fight. It is the peat fire by the shepherd's door, in the middle of the moor between the gap and the spurs, more than its fight range (160 px) from every camp's home, so a creature standing at home never forbids it. A downed player gets up beside it.

## What is stand-in

All of it: the ground, the bank, the road, the bluffs, the gorse, the stones, the hut, the well, the fold's walls, the barrow's mound and its hurdle are flat polygons; the drover, the shepherd and the hermit are coloured figures with their names over them; the sheep, the dog asleep and the fires are blobs; the flock, the dog and the ram wear the woodland's boarlet and thornback. Only Iona is drawn (her cast art). The Brackens kit's pieces (`game/kit/pieces`, the lab zone `brackens_lab`) are not used here: placing them is the art pass.

## Still open for Matt

Each of these is Claude A's reading (4 Dec) and waits for him.

- **Where the door to the Brackens sits**: the halt road's west end in Crossroads now. It is a map decision: the world plan has Valley Halt between the town and the gap.
- **The moor's size and shape**: one zone of 864 x 480 px, the brief's 800 x 2700 px of ridge drawn together so the strand plays on about seven screens; where the hut, the well, the hermit and the two spurs sit on it.
- **The rest at the shepherd's hearth**, and that a downed player gets up there rather than at the east edge.
- **The dog and the ram appearing only once asked for.** The other way is to have them out from the first visit (the quest files allow a camp cleared early).
- **The dog as one rusher.** The game has no faster, ranging role; the brief's dog "ranges ahead". A creature that patrols the road and circles before it darts in would be a new enemy behaviour, not built here.
- **The looks**: the whole zone's art, the drover, the shepherd and the hermit, the Brackens' own creatures (sheep, dog, ram), the barrow's mouth.
- **The names on screen**: "The Drover's Road" and "The Brackens" as the leads' titles, "The shepherd's hearth", "Waymark", "Standing stones", "The barrow's mouth".
- **The new lines**: the hearth's two, the mouth's four, the stones' two, the waymark's two, and the flock's beat card ("The flock is calm").
- **The road's west end**: closed at the zone's edge, with the waymark saying so. Where it leads is the steppe, another region.
- **After the strand**: nothing leads on once Iona has joined; what the tracker says then belongs with act 1's next strand.
