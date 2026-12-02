# The ice caves under the glacier's snout (first version, 1 Dec 2026)

Claude A's design, from Matt's answers of 1 Dec 2026 in chat: the ice caves "think what's best from a gameplay perspective"; the Rime Wyrm burrows (it dives under the ice, surfaces with a clear tell, freezes patches of floor, and is weak while surfaced); a bothy stove rest in the Frostline (full hearts and a save, for nothing, as at the hut's door in Crossroads). It is the Frostline's one dungeon (`pillars.md`, pillar 4: the Frostline's verb is cold and shelter). It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/ice_caves.json` by `game/tools/gen_ice_caves.py`; the Wyrm is `game/bosses/rime_wyrm.gd`, the draught `game/world/draught.gd`, the icicle `game/world/icicle.gd`.

## The one idea: the caves breathe, and you shelter

A draught comes through the caves in a rhythm you can read. It is calm, then a tell (streaks of snow start at the crack it comes from and reach across its lane, filling as the tell runs), then a gust that shoves anyone standing in it downwind. Whoever stands in the lee of a solid (anything between them and the crack, within 32 px) is not moved. A gust never hurts; it costs ground. Where the lee runs out, an icicle hangs from the roof: shoot it with the bow the player already carries and it comes down as a block of ice, a new shelter that stays down for the rest of the save. No new ability: walking, the arrow and the roll. The Wyrm's den asks the same question the other way round: its frozen patches hurt while they set, and once set they are the one floor it cannot break through.

## Room by room

| Room | Size (world px) | What happens | What it offers (pillar 2) |
| --- | --- | --- | --- |
| The mouth | 144 x 96 | In from the Frostline's north edge. Calm: no draught, no enemy. A shutter of old timber, frozen shut, in its east wall | Tam's bead frozen to the wall (Look): she came this way. The shutter is a promise of a way back |
| The draught gallery | 112 x 216 | Teaches the idea with nothing to fight. The draught pours down the gallery from the hall above (calm 2.5 s, tell 1.0, gust 1.0; the lee reaches 57 px behind a solid). One ice rock near its foot gives lee; from there the far opening (183 px) is further than a calm and its tell carry a walker (about 91 px at Bramble's 26 px a second), even rolling at every charge (two at once, then one back every 1.2 s: four rolls, about 178 px in all). The icicle is required: it hangs over the gap, is shot from a step beside the rock's lee in a calm (arrows fly over low rocks), comes down as a second shelter, and each hop is then inside one window. `test_ice_caves.gd` holds these numbers. A gust only pushes you back down the gallery: failing costs a few seconds, never a heart | The draught itself, read from the streaks; the icicle, the room's question |
| The draught hall | 256 x 128 | A fight with the draught. A gust lane 48 px deep crosses the middle of the hall west to east (calm 2.0 s, tell 1.0, gust 1.0). Three shardstruck (rusher, shooter, shield bearer: Codex's roles in the woodland creatures' looks) come at you across it; the gust shoves you out of position, never them. One rock gives lee in the lane, an icicle makes a second. Freeing all three clears `ice_caves_rooms` and melts the ice over the den's doorway, so the hall cannot be run past to the Wyrm | The lane makes the floor worth reading; the opening east to the shortcut |
| The shortcut | a corridor east of the hall, down to the mouth | A lever on the inside frees the mouth's shutter (`ice_caves_shortcut_open`, saved). After that, getting up at the mouth (going down anywhere in the caves) is a short walk back to the den | The shortcut itself |
| The Wyrm's den | 288 x 168 | The arena: lake ice under the snout. The Rime Wyrm sleeps under it until you step in. Pattern below | Its shadow under the ice before it wakes |
| The shard chamber | 96 x 48 | An ice wall closes it until the Wyrm is freed, then melts. Tam inside, then the Frostline's great shard (Take) | Tam, the shard, and the light coming down a crevasse |

## The Rime Wyrm's pattern (phase 1 / phase 2, below half strength)

| State | Time (s) | What the player sees | Can be hurt |
| --- | --- | --- | --- |
| Asleep | until you step into the den | a dark shape under the ice at its home | no |
| Waking | 1.2 | the ice bulges at home and it breaks out, roaring | no |
| Surfaced | 3.6 / 3.0 | its head and coils above the ice, still | **yes**: its only weak window, and only from inside the den (from the doorway every arrow glances) |
| Breath (inside Surfaced, from 1.2 s) | patch tell 1.5 / 1.2 | 1 patch / 2 patches of frost (28 px) creep in from their rims and fill; the first at your feet as it breathes, the second 60 px beside you (never touching the first), both inside the den | |
| A patch sets | then lasts 7 | 1 heart to whoever stands in it as it sets. Set, it is rime: the Wyrm never surfaces through it, and whoever stands on it takes nothing from a burst | |
| Dive | 0.5 | it sinks into the hole | no |
| Under | 1.8 / 1.3 | a line of cracks races under the ice towards you (90 px/s); arrows and feet pass over it | no |
| Tell | 1.2 / 1.0 | the spot locks where you stood when the tell began (on set rime: the nearest point off every patch): a ring of cracks fills, its edge brightening for the last fifth | no |
| Burst | 0.2 | it breaks out of the ring: 2 hearts to whoever is inside (24 px) | then Surfaced |

It has 12 strength; arrows do 1, and Bramble's draw takes about 0.7 s, so a surfacing is worth three or four arrows and the fight about four surfacings. From the middle of a ring (0.92 s on foot against a 1.2 s tell) or a patch (1.08 s against 1.5 s) you can walk out in phase 1 with a human's reaction time to spare (Bramble walks 26 px a second); in phase 2 it takes a quick start or a roll, and standing on set rime is the other answer. After the player has been out of the den for 3 s it sinks to its home and is whole again (the Thornback's rule of 11 Nov); the clock runs down again while you are back in, so stepping in and out of the doorway does not stop it. At 0 it is freed, never killed: it lies down at home on the ice, calm (and is drawn there on every later visit), and the chamber's ice wall melts. One live attack at a time; it takes a slot of the shared attack cap (`SliceAttackSlots`) for its tell and burst.

## The quests

- *Under the snout* starts with the warden at the ring's report (`zone_built:ice_caves` holds in the test build). The ice-cutter tells you where the mouth is; the door at the Frostline's north edge opens once she has (`past: cutter`). Entering is `enter:ice_caves`; the hall's three are `camp:ice_caves_rooms`; the Wyrm is `camp:rime_wyrm`; then Tam, then the shard (`shard_taken:frostline`), then the lantern in Crossroads. Unchanged: steps, rewards and prices are as `a1_under_the_snout.json` had them.
- *A cup by the stove*: Tam waits at the Col hut's door once the snout is done; the warden starts it, Tam finishes it (`folk:tam`).
- **The bothy stove** stands at the Col hut's door: a rest (`world/rest_spot.gd`), the hut doorstep's rule: full hearts and a save, for nothing, never in a fight.
- **Losing** costs what going down costs anywhere (a share of the carried Glint left as a cache where you fell), never progress: you get up at the mouth, a freed room stays free, a fallen icicle stays down and the shortcut stays open. The Wyrm is whole again when you come back.

## Left for Matt

The look (stand-in polygons now), the Wyrm's drawing and sounds (it borrows the Thornback's cues), whether the gust should also chill (cost a heart) once the caves are drawn, Tam's canon, and the mouth's place on the Frostline (here at the north edge, where the ice-cutter's "crevasse trod" ends).
