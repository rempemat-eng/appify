# The barrow on the Fold spur (first version, 4 Dec 2026; one audit round and its fixes the same day)

The Brackens' one dungeon and act 1's second (`pillars.md`, pillar 4: each region has one dungeon with its own puzzle idea). It carries the dungeon half of _The cut rope_ (`game/data/quests/a1_the_cut_rope.json`): into the barrow, its rooms, **Old Fang**, the great shard at the hearth. It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/the_barrow.json` by `game/tools/gen_the_barrow.py`; the dark is `game/world/dark.gd`, a brazier `game/world/brazier.gd`, the daylight at the mouth `game/world/light_pool.gd`, a creature of the dark `game/world/dark_creature.gd`, Old Fang `game/bosses/old_fang.gd`. The way in is the moor's (`brackens.md`): the barrow's mouth on the Fold spur.

**Whose design this is.** Two kinds of line are on this page, as on the decisions pages. A line headed "Matt" quotes his words. Everything else is **Claude A's reading (4 Dec)**: the idea, the rooms, the fight and every number below were drafted by Claude A and its builder and have not been seen by Matt. They bind nobody until he has played them; the list at the foot says what waits for him.

- Matt, 1 Dec: "the game needs to feel like a proper game. think about what that means" (`decisions-2026-12-01.md`).
- Matt, 4 Dec, on what comes after the Frostline: "Brackens strand" (`decisions-2026-12-01.md`, "Added 4 December").
- Matt, 1 Dec, of the ice caves: "think what's best from a gameplay perspective" (`ice-caves.md`).
- Claude A's reading (4 Dec): the same brief holds for the barrow, and the ice caves (#555) are its model in size and structure: three rooms, each asking one thing, a boss with clear tells, freed not killed. It has no shortcut back (below). Matt has said nothing about the barrow itself.
- The story's own words (`game/data/dialogue/brackens.json`, written before this page): the drover's "Old Fang. Biggest wolf on the moor. He used to follow the flock at a polite distance. Now he's not polite", and afterwards "Old Fang's lying quiet in the barrow?"; the great shard "sits in the barrow's old hearth like a coal".

## The one idea: light is kept, and what is in the dark cannot be touched

Claude A's reading (4 Dec). The Frostline's verb was cold and shelter; the barrow's is **light and dark**. An old burial mound: low stone passages with no daylight past the mouth. Four rules, and no new ability (walking, the prompt, the arrow, the roll):

1. **It is dark.** Everything in the barrow is drawn dim (one canvas colour, `world/dark.gd`), except inside a light's circle. Bramble is always seen: a small cool glow of his own goes with him (22 px). The glow is not light for any rule. What must be read in the dark is drawn at full brightness whatever the light: eyes, every tell, a flame, the glance mark.
2. **A brazier is lit at its prompt** ("Light": E or the pad's Y, like every prompt in the game). It takes 1.2 s to catch, then burns (20 s; 12 s in the chamber) and lights a circle of 32 px round its foot. The circle that is drawn is the circle that counts. For its last 6 s it burns low (the same circle, dimmer): longer than the walk to the farthest next brazier of any room and its catch, so whoever leaves on the warning arrives in time. Then it is out and **cold for 5 s**: it cannot be struck again until then, and a burning one cannot be fed. So light is kept by lighting the next brazier, not by standing at one. Lighting is free and nothing is saved: every brazier is out again when the barrow is entered.
3. **The barrow's shardstruck can only be hurt where they stand in light.** In the dark an arrow glances off them (the clink, as for every arrow that does no harm), though the shot still brings them, as a hit would. Light is asked at the middle of a creature's body, so what looks lit is what can be hurt, and its eyes glow exactly while it cannot be. A creature that stands lit never clinks for being asleep: the arrow that reaches it wakes it and counts. (Two old rules can still make a lit creature clink: one walking home after giving up a chase is deaf until it is home, and one shot from beyond its leash cannot be hurt from there.) They come for the player wherever he stands, so the answer is to stand where they must cross a light to reach him.
4. **Old Fang can only be hurt while dazzled, and only a lunge that ends in light dazzles him.** The fight is where he lands (below).

How it differs from the ice caves, on purpose: there the floor was read (where the gust blows, where the Wyrm bursts, which rime is safe) and the player got out of the way. Here the player decides where the enemy ends up. The Rime Wyrm is dodged; Old Fang is placed.

**Why interacting, not shooting, lights a brazier.** Both were open. Interacting is the simplest thing that plays the same by keyboard and pad (one press at the shared prompt, a 20 px reach, no aiming at a small dark target; the game has no touch input for any prompt yet, see below), it keeps the bow for what can be hurt, and it makes crossing the dark to the next brazier the cost of light, which is what the boss is built on. Open for Matt below.

## Room by room

| Room | Size (world px) | What happens | What it offers (pillar 2) |
| --- | --- | --- | --- |
| The mouth | 112 x 72 | In from the Fold spur. Daylight lies on the floor (a steady pool of light, 44 px): the one place that needs no fire | Paw prints and the scrape of a dragged bucket, going on into the dark (Look): the well's rope came this way |
| The passage | 64 x 168 | Teaches the light with one creature. The first brazier stands in the middle of the way a few steps in; lit, its circle fills the passage from wall to wall. Everywhere its prompt reaches is further from the creature (118 px up the passage) than a creature notices (100 px), so the light comes first, and inside its leash (140 px), so it comes to whoever stands there. A step past the light and a pair of eyes shows; an arrow glances off them and they come. In the brazier's light the creature is freed like any other | A carving beside the brazier (Look): figures crowded inside a ring of flame, and outside the ring only pairs of eyes. The rule, without a word of instruction |
| The chamber | 192 x 136 | `barrow_rooms`: a fight for light that does not last. Three shardstruck at the far end (two rushers and a shield bearer: Codex's roles, in the woodland creatures' looks). Three braziers, none of whose circles touch, and here they burn **12 s**. The one inside the door is in reach before any of the three notices. Played without gear, a careful player lights four braziers in the fight and a clumsy one five (table below): one light does not carry the room, and the east rusher keeps to the east end, by the east brazier. (At 20 s one brazier carried the room with all gear and nearly did without: the audit of #564.) Freeing the three clears `barrow_rooms` and takes away the hurdle of roots across the way to the hall, so the chamber cannot be run past | The three braziers are the room: which is burning, which is cold, which is next |
| The threshold | 96 x 40 | Between the chamber and the hall, outside the arena: Old Fang does not wake while the player stands here | His eyes, seen from the doorway |
| The hearth hall | 224 x 136 | The arena. Four braziers in a ring 68 px apart, so their circles leave 4 px of dark between them: a howl is a step across that dark, not a free ride. The hearth is in the north wall with the great shard in it. Old Fang lies in front of it, two eyes, until the player steps in. Pattern below | His eyes by the hearth before he wakes. Freed: the hall's braziers catch and burn steady, he walks to the hearth and lies down (Look), and the shard can be taken (Take) |

**No shortcut.** The first version had a robbers' dig from the threshold down to a slab at the mouth. It was longer than what it went round: the rooms lie in one straight line, 423 px from the mouth to the hall's doorway (16 s at Bramble's walk), and once they are freed they are empty. So the dig is gone, and getting up at the mouth after going down to Old Fang is that walk.

## Old Fang's pattern (phase 1 / phase 2, from half strength)

| State | Time (s) | What the player sees | Can be hurt |
| --- | --- | --- | --- |
| Asleep | until you step into the hall | two eyes by the hearth | no |
| Waking | 1.2 | he gets up | no |
| Prowl | 2.6 / 1.8 | his eyes, and the splinter in his shoulder, pacing an arc 64 px from you. He keeps 8 px outside every circle that burns or is catching; where the arc meets a wall or a light he turns and paces back | no: arrows glance |
| Howl | 1.0 / 0.9 | before every second lunge (**every** lunge in phase 2), if a brazier burns: he stops and lifts his head, rings of sound go out, and the burning brazier nearest you gutters. At the end that brazier is out and cold for 8 s. Then 1.6 s more of prowling before the crouch: from the first ring to the crouch there are 2.6 s (2.5) to be standing in another burning circle | no |
| Crouch (the tell) | 1.0 / 0.8 | the spot locks where you stood as it began. His eyes go pale and wide, a broken line runs from him to the spot, and a ring (16 px) fills there, its edge brightening for the last fifth | no |
| Lunge | 0.3 | he crosses to the spot. 2 hearts to whoever is still in the ring as he lands | no |
| **Dazzled** | 3.2 / 2.6 | the spot was lit as he landed: he stands in the light with his eyes screwed shut, stars round his head and a bar over his back running down. It ends early if that light goes out | he has a body there (Bramble walks round him). **yes**: the only window, and only from inside the hall (from the threshold every arrow glances) |
| Recover | 0.7 | the spot was dark: he shakes himself and is gone again | no |
| Roar | 1.0 | once, at half strength: the hit that takes him there counts, the dazzle ends, and every brazier in the hall is out and cold for 3 s, lit or not. No brazier can catch before his next lunge lands, so that one is only dodged | no |

He has 12 strength, as the Rime Wyrm has; arrows do 1, and Bramble's draw takes 0.65 s (the arrow leaves a third of a second into it), so a window is worth up to four arrows in phase 1 and three in phase 2, and the fight about four windows. A brazier takes longer to catch (1.2 s) than he crouches (1.0 s, 0.8 s): light is kept, it cannot be struck on the tell. From the middle of the ring Bramble walks out (0.62 s at his 26 px a second) with a human's reaction time to spare in phase 1 (1.3 s from the crouch to the landing) and with little in phase 2 (1.1 s), where the roll is the comfortable answer. After the player has been out of the hall for 3 s he is back by the hearth and whole (the Thornback's rule of 11 Nov; the clock runs down again while you are back in). At 0 he is freed, never killed: he walks from where he stood to his place by the hearth (2.5 s at the most, a plain walk) and lies down, and is drawn there on every later visit. Asleep, dazzled and at rest he has a body: Bramble cannot stand on him. One live attack at a time; he takes a slot of the shared attack cap (`SliceAttackSlots`) for his crouch and lunge.

**The fight, step by step, as it is meant to be played.** Step in: he gets up. Strike the nearest brazier and stand in its circle. He prowls, crouches, and the ring fills under your feet: step out of the ring (inside or outside the light, it does not matter where you go, only where he lands). He lands in the light, dazzled: shoot. He slips back into the dark. Before the next lunge he will howl your brazier out, so strike a second one in time and cross to it when yours gutters; he lands in that one. At half strength he roars and the hall is black: dodge one lunge in the dark, then start again, faster, with a howl before every lunge. A light kept ready makes the fight easy; a quick hand can do without one (below).

**With gear** (`game/data/gear.json`). The roar is what keeps the fight from being a matter of the bow. With bodkin heads (2 an arrow) and the waxed string (a draw of 0.5 s) the first window still ends at half strength, at the third arrow, however hard the bow hits, and the hall goes dark: he must be made to land in light again, in phase 2, after a lunge that can only be dodged. Two windows at the least, against one surfacing for the Rime Wyrm with the same gear.

**The howl, as built and as tried.** From the first ring of a howl to the landing there are 3.9 s (3.6 s in phase 2), and walking to the next brazier and striking it takes 2.8 to 3.8 s, so a player who reacts at once answers a howl without having kept a spare (the audit of #564 played it: freed 6 times in 6 with no spare kept). A shorter wait after the howl (0.8 s for 1.6 s) was tried, so that only a light already burning would answer it: the careful player still freed him 8 times in 8, but the clumsy one only 5 in 8 (6 in 8 as built), under the bar set for the change, so the 1.6 s stands. The howl is pressure, not a wall. Open for Matt.

**Played** (`game/test/test_the_barrow_played.gd`: the independent auditor's pilots, on the real scene with the engine's own physics: the real Player moved by pressed input, real arrows that can miss, the prompt's own focus; 8 runs a row, 4 Dec). Careful: 0.25 s of reaction, every tell answered. Clumsy: 0.4 s, three tells in ten not answered at all, aim off by 8 degrees, a quarter of a second between arrows.

The chamber (braziers 12 s):

| Player | Gear | Freed | Time | Hearts lost | Braziers lit |
| --- | --- | --- | --- | --- | --- |
| careful | none | 8 of 8 | 34 to 54 s | 0 (1 once) | 4 (6 once) |
| clumsy | none | 8 of 8 | 27 to 59 s | 1 to 3 of 5 | 3 to 6 |
| careful | all six tiers | 8 of 8 | 17 to 36 s | 0 | 2 to 4 |
| clumsy | all six tiers | 7 of 8 | 20 to 36 s | 0 or 1 of 7 | 3 or 4 |

The one run not freed was the pilot's, not the room's: it rolled out through the chamber's door and walked at the wall for four minutes with no heart lost (it has no path finding).

Old Fang (as built, 1.6 s after a howl):

| Player | Gear | Freed | Time | Windows, lunges, howls | Hearts lost |
| --- | --- | --- | --- | --- | --- |
| careful | none | 8 of 8 | 37 s | 4, 5, 3 | 0 |
| clumsy | none | 6 of 8 | 39 to 46 s | 4 or 5, 5 or 6, 3 or 4 | 2 to 4 of 5 (down twice, with him at 3) |
| careful | all six tiers | 8 of 8 | 20 s | 2, 3, 1 | 0 |
| clumsy | all six tiers | 8 of 8 | 21 s | 2, 3, 1 | 0 to 4 of 7 |

With 0.8 s after a howl (tried, not kept): careful, none, 8 of 8 in 35 s; clumsy, none, 5 of 8; careful, all six, 8 of 8 in 19 s; clumsy, all six, 8 of 8.

And stepped through by hand at 60 steps a second (`game/test/test_the_barrow.gd`: a simpler simulated player, moved by position, whose arrows cannot miss), for what cannot be won:

| Gear | Result | Windows | Lunges |
| --- | --- | --- | --- |
| none | freed after 36 s | 4 | 5 |
| all six tiers | freed after 18.5 s | 2 | 3 |
| all six tiers, no brazier struck, every lunge dodged, 90 s | not freed: 12 of 12 strength left | 0 | 19 |
| none, standing still in the dark | downed after 14 s | 0 | 3 |

The Rime Wyrm is about four surfacings of 7.3 s and its waking, about 30 s played perfectly, so the two fights are the same length to within a window. All of these are machines; a person's first try will be longer.

## The quest

- _The cut rope_ is as `a1_the_cut_rope.json` had it: steps, rewards and flags unchanged. Entering is `enter:the_barrow`; the chamber's three are `camp:barrow_rooms`; Old Fang is `camp:old_fang`; the shard at the hearth is `talk:barrow_shard` (`shard_taken:brackens`), with the lines `brackens.json` already had; then the lantern in Crossroads (`talk:shard_lantern`, `shard_home:brackens`), which already had the moor's line ("For a moment the square smells of heather") and takes this shard as it took the Frostline's.
- The passage's creature is a camp of its own (`barrow_passage`); it is no part of the quest's step.
- The way in is the moor's (`brackens.md`): its mouth on the Fold spur opens once the well has been looked at, and brings the player to this zone's spawn `brackens`, just inside the mouth. The door back (`to` brackens, `spawn` the_barrow) lands beside the mouth on the moor. Both are in the test build together; in a build without the moor the door back is shut. When he is freed a card says so ("Old Fang is free", `game/data/leads.json`).
- **Losing** costs what going down costs anywhere (a share of the carried Glint left as a cache where you fell), never progress: you get up at the mouth, a freed room stays free, and the way back to the hall is the freed rooms, straight through. Old Fang is whole again when you come back, and every brazier is out.

## How it is checked, and what is not

- `game/test/test_the_barrow.gd` (34 tests): the zone is in the test build only and is what its plan writes; the floor that is drawn is the floor that is walked; the moor's mouth in and the door back, with both zones built; the tracker and the leads through the whole strand; every place can be walked to and the gate holds until it opens; the light rule to the texel and to the second, and that burning low warns in time; reduced motion; a creature of the dark is only hurt where its body is lit, and a lit one never clinks for being asleep; each room's ask, with the creatures' own steps and steering; Old Fang's every state, his walk to his rest and his body; the quest on the scene, the shard to the lantern; going down; and the fight stepped through by hand.
- `game/test/test_the_barrow_played.gd` (3 tests, and the batches behind the tables above): the chamber and Old Fang played by the auditor's pilots with the real Player, pressed input and real arrows. A careful player frees the chamber without gear and needs a second brazier; frees it with all gear; frees Old Fang without gear in four windows and with all of it in no fewer than two.
- `game/tools/routes/brackens.txt`, `the_barrow.txt`, `the_barrow_old_fang.txt` and `brackens_west.txt` play the whole Brackens strand in order with real input, each from the save the one before it leaves: the flock, the dog, the well, in through the barrow's mouth and out and in again; the paw prints, the first brazier, the carving, the eyes, an arrow that glances off them, the passage's creature freed in the light, and into the chamber; Old Fang freed by hand with the driver's own commands, timed on what the player sees (his crouch's ring, his howl, the dazzle), losing no heart; the shard; Old Fang at rest; out by the mouth, home across the moor, the shard set in the lantern in Crossroads; then the ram and Iona.
- **One step of that chain is written by hand:** the chamber's three. The play driver's `fight` knows nothing of light: it shoots whatever is nearest from wherever it stands and rolls a body's length aside at every wind-up, so the fight drifts out of the brazier's circle and every arrow glances (tried on the first version: about 160 shots in 160 s, a brazier alight for 40 s of them, none of the three freed). So `the_barrow.txt` stops in the chamber, and the save `the_barrow_old_fang.txt` starts from is the one it leaves with the chamber's camp written in (its route's header lists every field). The driver belongs to another team and was not changed.
- **Not checked:** the chamber's three freed by real input (the pilots above press real input actions, but they are a test, not the driver); anything by a person's hands or on a pad; how the fight feels.

## What is stand-in

Everything seen and heard: the floor and walls (flat polygons), the braziers and their flames, the eyes, Old Fang (polygons, with his tells as lines and rings), the daylight, the dark's colour and the glow, the hearth and the shard. The creatures wear the woodland's looks. Sounds are borrowed cues: the Thornback's for Old Fang (his howl is its volley tell, his roar its roar), the pressure plate's for the spark of a brazier. Light does not stop at walls: a circle shows through them.

## Still open for Matt

None of this is decided. All of it is Claude A's reading (4 Dec).

- **The idea itself**: light and dark as the Brackens' dungeon verb, and Old Fang as a boss who is placed rather than dodged.
- **How braziers are lit**: by the prompt, as built, or by an arrow, or both. And whether a burning brazier may be fed.
- **Touch.** The prompt is E or the pad's Y. Nothing in the game takes any prompt by touch yet (`core/inputs.gd`, `ui/hud.gd`), so on a touch screen no brazier can be lit, as no sign can be read anywhere. That is the whole game's gap, not the barrow's, and it is not built here.
- **The chamber's burn of 12 s** (20 s elsewhere), chosen so that one light does not carry the room.
- **The howl**: whether it should cost a player who kept no spare (it does not, as built; 0.8 s after it was tried and was too hard on a clumsy player).
- **No shortcut**: the dig is gone because the barrow is a straight line. If a shortcut matters, the rooms would have to stop being one.
- **Old Fang's design**: his look, his size, the splinter, how much of him shows in the dark (eyes and a faint shape now), and whether he stays in the barrow afterwards (the drover says so; here he lies by the hearth for good).
- **The look** of the barrow: stone, the hearth, the braziers, how dark the dark is (everything is at about a sixth of its brightness now, cool), and whether light should stop at walls.
- **The sound**: his howl, his roar, a brazier catching and going out, the barrow's room tone.
- **The numbers**: 12 strength, 2 hearts a bite, the burn (20 s; 12 s in the chamber), the warning (6 s), the catch (1.2 s), the cold (5 s; 8 s after a howl; 3 s after the roar), the circle (32 px), his timings. First values from the simulated player, not from a person's hands.
- **The roar**: that the whole hall goes dark at half strength, whatever gear the player carries.
- **Names**: "Old Fang" is the story's; "the barrow", "the threshold", "the hearth hall" are working names.
- **Where the mouth sits** on the Fold spur is the moor's question (`brackens.md`, the other half of this strand).
- **The card's words** when he is freed: "Old Fang is free. He goes to lie down by the hearth, and the hall's braziers burn steady."
- **Which way the barrow faces.** On the moor its mouth is in the mound's east face; inside, the mouth is at the south end and the hall at the north. Stand-in geometry; the art pass should make them agree.
