# The barrow on the Fold spur (first version, 4 Dec 2026)

The Brackens' one dungeon and act 1's second (`pillars.md`, pillar 4: each region has one dungeon with its own puzzle idea). It carries the dungeon half of _The cut rope_ (`game/data/quests/a1_the_cut_rope.json`): into the barrow, its rooms, **Old Fang**, the great shard at the hearth. It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/the_barrow.json` by `game/tools/gen_the_barrow.py`; the dark is `game/world/dark.gd`, a brazier `game/world/brazier.gd`, the daylight at the mouth `game/world/light_pool.gd`, a creature of the dark `game/world/dark_creature.gd`, Old Fang `game/bosses/old_fang.gd`.

**Whose design this is.** Two kinds of line are on this page, as on the decisions pages. A line headed "Matt" quotes his words. Everything else is **Claude A's reading (4 Dec)**: the idea, the rooms, the fight and every number below were drafted by Claude A and its builder and have not been seen by Matt. They bind nobody until he has played them; the list at the foot says what waits for him.

- Matt, 1 Dec: "the game needs to feel like a proper game. think about what that means" (`decisions-2026-12-01.md`).
- Matt, 4 Dec, on what comes after the Frostline: "Brackens strand" (`decisions-2026-12-01.md`, "Added 4 December").
- Matt, 1 Dec, of the ice caves: "think what's best from a gameplay perspective" (`ice-caves.md`).
- Claude A's reading (4 Dec): the same brief holds for the barrow, and the ice caves (#555) are its model in size and structure: three rooms, each asking one thing, a shortcut back, a boss with clear tells, freed not killed. Matt has said nothing about the barrow itself.
- The story's own words (`game/data/dialogue/brackens.json`, written before this page): the drover's "Old Fang. Biggest wolf on the moor. He used to follow the flock at a polite distance. Now he's not polite", and afterwards "Old Fang's lying quiet in the barrow?"; the great shard "sits in the barrow's old hearth like a coal".

## The one idea: light is kept, and what is in the dark cannot be touched

Claude A's reading (4 Dec). The Frostline's verb was cold and shelter; the barrow's is **light and dark**. An old burial mound: low stone passages with no daylight past the mouth. Four rules, and no new ability (walking, the prompt, the arrow, the roll):

1. **It is dark.** Everything in the barrow is drawn dim (one canvas colour, `world/dark.gd`), except inside a light's circle. Bramble is always seen: a small cool glow of his own goes with him (22 px). The glow is not light for any rule. What must be read in the dark is drawn at full brightness whatever the light: eyes, every tell, a flame, the glance mark.
2. **A brazier is lit at its prompt** ("Light": E, the pad's Y, a tap, like every prompt in the game). It takes 1.2 s to catch, then burns for 20 s and lights a circle of 32 px round its foot. The circle that is drawn is the circle that counts. For its last 4 s it burns low (the same circle, dimmer), then it is out and **cold for 5 s**: it cannot be struck again until then, and a burning one cannot be fed. So light is kept by lighting the next brazier, not by standing at one. Lighting is free and nothing is saved: every brazier is out again when the barrow is entered.
3. **The barrow's shardstruck can only be hurt where they stand in light.** In the dark an arrow glances off them (the clink, as for every arrow that does no harm), though the shot still brings them, as a hit would. They come for the player wherever he stands, so the answer is to stand where they must cross a light to reach him.
4. **Old Fang can only be hurt while dazzled, and only a lunge that ends in light dazzles him.** The fight is where he lands (below).

How it differs from the ice caves, on purpose: there the floor was read (where the gust blows, where the Wyrm bursts, which rime is safe) and the player got out of the way. Here the player decides where the enemy ends up. The Rime Wyrm is dodged; Old Fang is placed.

**Why interacting, not shooting, lights a brazier.** Both were open. Interacting is the simplest thing that plays the same by keyboard, pad and touch (one press at the shared prompt, a 20 px reach, no aiming at a small dark target), it keeps the bow for what can be hurt, and it makes crossing the dark to the next brazier the cost of light, which is what the boss is built on. Open for Matt below.

## Room by room

| Room | Size (world px) | What happens | What it offers (pillar 2) |
| --- | --- | --- | --- |
| The mouth | 112 x 72 | In from the Fold spur. Daylight lies on the floor (a steady pool of light, 44 px): the one place that needs no fire. A slab stands on edge in its east wall | Paw prints and the scrape of a dragged bucket, going on into the dark (Look): the well's rope came this way. The slab is a promise of a way back |
| The passage | 56 x 168 | Teaches the light with one creature. The first brazier stands in the middle of the way a few steps in; lit, its circle fills the passage from wall to wall. Everywhere its prompt reaches is further from the creature (118 px up the passage) than a creature notices (100 px), so the light comes first, and inside its leash (140 px), so it comes to whoever stands there. A step past the light and a pair of eyes shows; an arrow glances off them and they come. In the brazier's light the creature is freed like any other | A carving beside the brazier (Look): figures crowded inside a ring of flame, and outside the ring only pairs of eyes. The rule, without a word of instruction |
| The chamber | 192 x 136 | `barrow_rooms`: a fight for light that does not last. Three shardstruck at the far end (two rushers and a shield bearer: Codex's roles, in the woodland creatures' looks). Three braziers, none of whose circles touch. The one inside the door is in reach before any of the three notices. One burn (20 s) is shorter than the fight (16 strength: 10 s of arrows if every one counted and none was dodged for), so a second brazier is lit before the first is out, and the east rusher keeps to the east end, by the east brazier. Freeing the three clears `barrow_rooms` and takes away the hurdle of roots across the way to the hall, so the chamber cannot be run past | The three braziers are the room: which is burning, which is cold, which is next |
| The threshold and the dig | 96 x 40, and a passage down the mound's east side | Between the chamber and the hall, outside the arena: Old Fang does not wake while the player stands here. An old robbers' dig leaves it eastward and runs down to the mouth, where an oak bar wedges the slab from the dig's side (Push: `the_barrow_shortcut_open`, saved). After that, getting up at the mouth is a short walk back to the hall | A rotten pick in the dig (Look): who dug it. The shortcut itself |
| The hearth hall | 224 x 136 | The arena. Four braziers in a ring 68 px apart, so their circles leave 4 px of dark between them: a howl is a step across that dark, not a free ride. The hearth is in the north wall with the great shard in it. Old Fang lies in front of it, two eyes, until the player steps in. Pattern below | His eyes by the hearth before he wakes. Freed: the hall's braziers catch and burn steady, he lies by the hearth (Look), and the shard can be taken (Take) |

## Old Fang's pattern (phase 1 / phase 2, from half strength)

| State | Time (s) | What the player sees | Can be hurt |
| --- | --- | --- | --- |
| Asleep | until you step into the hall | two eyes by the hearth | no |
| Waking | 1.2 | he gets up | no |
| Prowl | 2.6 / 1.8 | his eyes, and the splinter in his shoulder, pacing an arc 64 px from you. He keeps 8 px outside every circle that burns or is catching; where the arc meets a wall or a light he turns and paces back | no: arrows glance |
| Howl | 1.0 / 0.9 | before every second lunge (**every** lunge in phase 2), if a brazier burns: he stops and lifts his head, rings of sound go out, and the burning brazier nearest you gutters. At the end that brazier is out and cold for 8 s. Then 1.6 s more of prowling before the crouch: from the first ring to the crouch there are 2.6 s (2.5) to be standing in another burning circle | no |
| Crouch (the tell) | 1.0 / 0.8 | the spot locks where you stood as it began. His eyes go pale and wide, a broken line runs from him to the spot, and a ring (16 px) fills there, its edge brightening for the last fifth | no |
| Lunge | 0.3 | he crosses to the spot. 2 hearts to whoever is still in the ring as he lands | no |
| **Dazzled** | 3.2 / 2.6 | the spot was lit as he landed: he stands in the light with his eyes screwed shut, stars round his head and a bar over his back running down. It ends early if that light goes out | **yes**: the only window, and only from inside the hall (from the threshold every arrow glances) |
| Recover | 0.7 | the spot was dark: he shakes himself and is gone again | no |
| Roar | 1.0 | once, at half strength: the hit that takes him there counts, the dazzle ends, and every brazier in the hall is out and cold for 3 s, lit or not. No brazier can catch before his next lunge lands, so that one is only dodged | no |

He has 12 strength, as the Rime Wyrm has; arrows do 1, and Bramble's draw takes 0.65 s (the arrow leaves a third of a second into it), so a window is worth up to four arrows in phase 1 and three in phase 2, and the fight about four windows. A brazier takes longer to catch (1.2 s) than he crouches (1.0 s, 0.8 s): light is kept, it cannot be struck on the tell. From the middle of the ring Bramble walks out (0.62 s at his 26 px a second) with a human's reaction time to spare in phase 1 (1.3 s from the crouch to the landing) and with little in phase 2 (1.1 s), where the roll is the comfortable answer. After the player has been out of the hall for 3 s he is back by the hearth and whole (the Thornback's rule of 11 Nov; the clock runs down again while you are back in). At 0 he is freed, never killed: he lies down by the hearth and is drawn there on every later visit. One live attack at a time; he takes a slot of the shared attack cap (`SliceAttackSlots`) for his crouch and lunge.

**The fight, step by step, as it is meant to be played.** Step in: he gets up. Strike the nearest brazier and stand in its circle. He prowls, crouches, and the ring fills under your feet: step out of the ring (inside or outside the light, it does not matter where you go, only where he lands). He lands in the light, dazzled: shoot. He slips back into the dark. Before the next lunge he will howl your brazier out, so strike a second one in time and cross to it when yours gutters; he lands in that one. At half strength he roars and the hall is black: dodge one lunge in the dark, then start again, faster, with a howl before every lunge. A light kept ready is the whole fight.

**With gear** (`game/data/gear.json`). The roar is what keeps the fight from being a matter of the bow. With bodkin heads (2 an arrow) and the waxed string (a draw of 0.5 s) the first window still ends at half strength, at the third arrow, however hard the bow hits, and the hall goes dark: he must be made to land in light again, in phase 2, after a lunge that can only be dodged. Two windows at the least, against one surfacing for the Rime Wyrm with the same gear.

**Played by the test's simulated player** (`game/test/test_the_barrow.gd`, on the real scene, braziers and boss, at 60 steps a second; Bramble's walk, roll and draw; a quarter of a second of reaction; a careful player who keeps a spare alight):

| Gear | Freed after | Windows | Lunges | Howls | Hearts lost |
| --- | --- | --- | --- | --- | --- |
| none (5 hearts, 1 an arrow, 2 rolls) | 36 s | 4 | 5 | 3 | 0 |
| all six tiers (7 hearts, 2 an arrow, the faster draw, 3 rolls) | 18.5 s | 2 | 3 | 1 | 0 |
| all six tiers, no brazier struck, every lunge dodged, 90 s | not freed: 12 of 12 strength left | 0 | 19 | 0 | 0 |
| none, standing still in the dark | downed after 14 s | 0 | 3 | 0 | 5 |

The Rime Wyrm is about four surfacings of 7.3 s and its waking, about 30 s played perfectly, so the two fights are the same length to within a window. Both numbers are a careful machine's; a person's first try will be longer and will cost hearts.

## The quest

- _The cut rope_ is as `a1_the_cut_rope.json` had it: steps, rewards and flags unchanged. Entering is `enter:the_barrow`; the chamber's three are `camp:barrow_rooms`; Old Fang is `camp:old_fang`; the shard at the hearth is `talk:barrow_shard` (`shard_taken:brackens`), with the lines `brackens.json` already had; then the lantern in Crossroads (`talk:shard_lantern`, `shard_home:brackens`), which already had the moor's line ("For a moment the square smells of heather") and takes this shard as it took the Frostline's.
- The passage's creature is a camp of its own (`barrow_passage`); it is no part of the quest's step.
- The way in is the moor's: this zone has the spawn `brackens` just inside the mouth and the door back (`to` brackens, `spawn` the_barrow). The door is shut while the moor is not in the build.
- **Losing** costs what going down costs anywhere (a share of the carried Glint left as a cache where you fell), never progress: you get up at the mouth, a freed room stays free and the slab stays open. Old Fang is whole again when you come back, and every brazier is out.

## How it is checked, and what is not

- `game/test/test_the_barrow.gd` (29 tests): the zone is in the test build only and is what its plan writes; the moor's spawn and door; every place can be walked to and the seals hold until they open; the light rule to the texel and to the second; reduced motion; a creature of the dark is only hurt in light; each room's ask, with the creatures' own steps and steering (whoever stands behind a lit brazier is struck at from inside its light); Old Fang's every state; the quest on the scene, the shard to the lantern; going down; and the fight played by the simulated player in the table above.
- `game/tools/routes/the_barrow.txt`, real input from the mouth: the paw prints, the first brazier, the carving, the eyes, an arrow that glances off them, the passage's creature freed in the light, and into the chamber. **It stops there.** The play driver's `fight` knows nothing of light: it shoots whatever is nearest from wherever it stands and rolls a body's length aside at every wind-up, so the fight drifts out of the brazier's circle and every arrow glances (tried on this branch: about 160 shots in 160 s in the chamber, a brazier alight for 40 s of them, and none of the three freed). The driver belongs to another team and was not changed; what it needs is in the PR.
- `game/tools/routes/the_barrow_old_fang.txt`, real input from the threshold, from a save with the two rooms freed: Old Fang freed by hand with the driver's own commands, timed on what the player sees (his crouch's ring, his howl, the dazzle), losing no heart; the shard; Old Fang at rest; out by the dig and the slab; a quit and a load.
- **Not checked:** the chamber's three freed by real input; anything by a person's hands, on a pad or on a touch screen; the door from the moor (the moor is on another branch); how the fight feels.

## What is stand-in

Everything seen and heard: the floor and walls (flat polygons), the braziers and their flames, the eyes, Old Fang (polygons, with his tells as lines and rings), the daylight, the dark's colour and the glow, the hearth and the shard. The creatures wear the woodland's looks. Sounds are borrowed cues: the Thornback's for Old Fang (his howl is its volley tell, his roar its roar), the pressure plate's for the spark of a brazier. Light does not stop at walls: a circle shows through them.

## Still open for Matt

None of this is decided. All of it is Claude A's reading (4 Dec).

- **The idea itself**: light and dark as the Brackens' dungeon verb, and Old Fang as a boss who is placed rather than dodged.
- **How braziers are lit**: by the prompt, as built, or by an arrow, or both. And whether a burning brazier may be fed.
- **Old Fang's design**: his look, his size, the splinter, how much of him shows in the dark (eyes and a faint shape now), and whether he stays in the barrow afterwards (the drover says so; here he lies by the hearth for good).
- **The look** of the barrow: stone, the hearth, the braziers, how dark the dark is (everything is at about a sixth of its brightness now, cool), and whether light should stop at walls.
- **The sound**: his howl, his roar, a brazier catching and going out, the barrow's room tone.
- **The numbers**: 12 strength, 2 hearts a bite, the burn (20 s), the catch (1.2 s), the cold (5 s; 8 s after a howl; 3 s after the roar), the circle (32 px), his timings. First values from the simulated player, not from a person's hands.
- **The roar**: that the whole hall goes dark at half strength, whatever gear the player carries.
- **Names**: "Old Fang" is the story's; "the barrow", "the dig", "the hearth hall" are working names.
- **Where the mouth sits** on the Fold spur is the moor's question (`brackens.md`, the other half of this strand).
- **A title card for the moment he is freed** (the ice caves have "The Rime Wyrm is free"): it needs a line in `game/data/leads.json`, which this work did not touch.
