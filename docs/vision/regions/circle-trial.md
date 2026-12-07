# The circle's trial (first version, 6 Dec 2026)

Act 1's exam, and the whole of _The circle wakes_ (`game/data/quests/a1_the_circle_wakes.json`): the lantern's light is carried to the stone circle, the circle tries the player in three rounds, one for each great shard, and the stone in the middle wakes as **Cairn**. It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/circle_trial.json` by `game/tools/gen_circle_trial.py`; the rounds are run by `game/world/circle_trial.gd`, the cup stones are `game/world/circle_stone.gd`, and everything else is what the three regions already had: Codex's creatures (`enemies/slice_enemy.gd`), the ice caves' draught (`world/draught.gd`), the barrow's dark, braziers and creatures of the dark (`world/dark.gd`, `world/brazier.gd`, `world/dark_creature.gd`), and the camp of rooms (`world/camp.gd`, `data/camps.json`).

**Whose design this is.** Two kinds of line are on this page, as on the decisions pages. A line headed "Matt" quotes his words. Everything else is **Claude A's reading (6 Dec)**: the zone, the door, the three rounds, where Cairn stands and every number below were drafted by Claude A and its builder and have not been seen by Matt. They bind nobody until he has played them; the list at the foot says what waits for him.

- Matt, 1 Dec: "the game needs to feel like a proper game. think about what that means" (`decisions-2026-12-01.md`).
- Matt, on the stone circle (`cast.md`): "something magic related".
- Claude A's reading (4 Dec, `decisions-2026-12-01.md`): the Brackens strand "brings home the third great shard, which the circle's waking waits for".
- The story's own words, written by Claude K before this page (`game/data/dialogue/a1_valley.json`, `docs/story/act1.md`): "The light comes up the stair behind you and runs into the stones. The ground shakes. Something in the ring wants to see what you're made of"; "One in the ring is not a stone at all: it is turning its head"; Cairn: "You stood well. The circle had to know."
- Matt has said nothing about the trial itself.

## The one idea: nothing new

Claude A's reading (6 Dec). The trial asks for what each region taught, in the order the shards came home, and teaches nothing. Each round is a fight the player has already had, with the same creatures in the same numbers and the same rule:

| Round | Shard | The fight it is | Its rule | Where the player met it |
| --- | --- | --- | --- | --- |
| 1 | the woodland's | two rushers and a shooter | none: daylight, open ground | the shard crows on the upper lawn (`zones/woodland/col_crows_camp.tscn`) |
| 2 | the Frostline's | a rusher, a shooter and a shield bearer, with a draught down the middle of the ring | the draught: calm 2 s, a tell 1 s, a gust 1 s that shoves whoever stands in its lane 60 px downwind and never hurts; a lee behind a solid | the ice caves' draught hall (`ice-caves.md`, `ice_caves_rooms`), with that draught's own numbers |
| 3 | the Brackens' | two rushers and a shield bearer, in the dark | the ring goes dark; the four cup stones are lit at their prompt ("Light"), catch after 1.2 s, burn 12 s (low for the last 6), light a circle of 32 px, and are cold for 5 s after; a creature can only be hurt where it stands lit | the barrow's chamber (`the-barrow.md`, `barrow_rooms`), with that room's own numbers |

`game/test/test_circle_trial.gd` holds the three rounds to their regions' fights, role for role, and the draught and the stones to the hall's and the chamber's numbers, so a later change to a region shows up here.

**What was not used.** The Rime Wyrm's burrowing is a boss's pattern (12 strength, an arena of its own); a round of it would be a second boss fight in the middle of an exam, so the Frostline's round is the hall, its draught and its three. Old Fang is left in his barrow for the same reason. The trial has no boss: Cairn is the one who watches.

## The place

| Thing | Where (world px) | Why there |
| --- | --- | --- |
| The glade | 224 x 192, the ring 82 px round its middle | one screen and a little more (the screen is 320 x 180), with room to walk round outside the stones |
| The path | east side, 48 x 32 | the woodland's own ring opens to the east, between its two eastern stones; the player comes in that way and a downed player gets up here, outside the ring |
| The stone at the edge | by the path, 107 px from the middle | where the light is carried to (`circle_stones`, "Touch"). Its prompt cannot be had from inside the ring (the nearest a player can stand with it is 84 px out), so the talk begins no round by itself |
| The three great stones | 72 px out: south, north and west | one for each shard, by where its region lies (the woodland's towards the valley, the Frostline's north, the Brackens' west). Each shows a mark once its round is cleared: the beat between rounds. A mark is a picture and lights nothing |
| The four cup stones | 56 px out, 80 px from each other | the lights of the dark round. Their circles (32 px) leave 16 px of dark between them, as the chamber's braziers leave dark between theirs. The ring takes in everywhere a player can stand with a cup stone's prompt (80.5 px out at the most, with the player's body counted), so nobody stands at one outside a round |
| The stone in the middle | the middle | Cairn asleep: "One in the ring is not a stone at all". A solid: cover from the shooters of the first two rounds, and a lee in the draught's lane |
| The draught's lane | 48 px wide, down the middle from the Frostline's stone | the cold comes from the north; the north stone is its first lee and the middle stone its second, and either side of the lane is out of it |
| The creatures' homes | the west side | the far side of the ring from the path, so every round comes at the player from the front |

**The way in is the woodland's own stone circle.** The woodland's ring (seven stones, about 75 px across, approved art in a shipped zone) is too small to fight in and is not this branch's to redraw, so the trial is a zone of its own: the same circle at the size of a fight. Its door is the middle of the woodland's ring (`zones/woodland/woodland.tscn`, `Doors/ToCircleTrial`, 16 x 16 px): walk in among the stones and you stand on the trial's path. It is shut until _The circle wakes_ has started (and in any build without this zone), like the north door before Moss's loaf; from then on it stays open, because Cairn stands in the ring. The door back puts the player beside the woodland's ring, east of its gap. A door draws nothing, so the woodland's tag does not change. The kit copy of the woodland (`zones/woodland_kit`) has the same door and spawn, as its test asks.

## How a round runs

- **Nothing wakes before the light is carried.** Until the quest is past its step `stones`, every creature is hidden and switched off, no draught blows, it is daylight and no cup stone has a prompt.
- **A round begins when the player stands in the ring** (82 px from the middle) with the round before it cleared. Its condition is set at once (the draught starts its rhythm from a calm; the dark falls and the cup stones take a light) and its three creatures are seen standing where they will wake, faint and brightening, for the round's **prelude**: 3 s, 5 s for the dark round. Nothing can be hurt and nothing hurts during it. Its clock, and the rest's, stop while a talk is open, as the draught does. In the dark round those 5 s are for the first light: the played pilot has its first stone alight 2 s after the dark falls and 3 s before the three wake.
- **Then they wake and come** for the player, as a camp mate's hit wakes them.
- **Cleared**, the round's condition is lifted (the draught stops; the dark lifts and what burnt goes out), a card says which stone has lit and what is coming ("The south stone lights. The woodland's shard knows you. A cold wind is getting up in the north"), and the game saves. After **4 s** the next round's prelude begins, if the player is in the ring.
- **The third round cleared is the trial stood**: the camp is cleared, which is the quest's step; the cup stones burn steady from then on; the stone in the middle is gone and Cairn stands there ("The circle is awake. The ring's stones are lit, and the one in the middle is turning its head").
- **Losing** is the game's own rule and no more (`game.gd`: up again at the zone's start with full hearts, a share of the carried Glint left as a cache where you fell). The start is the path, outside the ring. A cleared round stays cleared, as a cleared room of the Undercroft does; the round that was lost is whole again and asleep, and begins again when the player steps back in. No chore and nothing to redo but that round.
- Hearts are not given back between rounds. Without gear the player has five for nine creatures; going down in the third round costs only that round.

**Cairn.** His talk ends the quest: 50 Glint, `folk:cairn`, `circle_awake` (the quest's own rewards, unchanged). He is the cast's Cairn (`assets/characters/cairn`, the drawing the game already has). Afterwards he stands where he woke, with his later line ("Fourteen stones. A few are lit. I am counting"). That is the least that could be built; where he goes is open below.

**Words added.** One line for the stone at the edge while the trial is under way ("The stones are awake and waiting. Step in among them when you're ready"), the three cards, and the lead for a build with the trial ("Three great shards are home in the lantern. Look at the lantern on the square: its light wants to go up to the stone circle"). In a build without the trial the lead still says the circle is asleep. After the circle the lead says where the story stands ("The circle is awake and Cairn has joined. The moor has noticed the lantern's light. The story goes on when the wolf moon rises"). Every other line is Claude K's.

## The numbers, and where they are kept

| Number | Value | Where |
| --- | --- | --- |
| The ring | 82 px | `data/plans/circle_trial.json` `ring` |
| Rounds, their creatures and where they stand | 3 x 3 | the plan's `camp.rounds`; which creature is in which round, `data/camps.json` `circle_trial` |
| Prelude | 3 s, 3 s, 5 s | `data/camps.json` (`prelude`) |
| Rest between rounds | 4 s | `data/camps.json` (`rest`) |
| The draught | lane 48 px, calm 2 s, tell 1 s, gust 1 s, 60 px a gust | the plan's `draughts` (the ice caves' hall draught's) |
| The cup stones | circle 32 px, burn 12 s | the plan's `stones` (the barrow chamber's braziers'); catch 1.2 s, low 6 s, cold 5 s are `world/brazier.gd`'s |
| The cards' time | 4 s | `data/leads.json` `beats` |
| Creatures' strength, speed, tells, damage | Codex's | `enemies/slice_enemy.gd`, unchanged |
| Glint | 3 a creature, once (27), and the quest's 50 | `data/balance/glint.json` and the quest, unchanged |

No rule of any other zone, no creature, no price and no reward was changed. `world/dark.gd` gained a switch (`on`, true everywhere but here) so one zone can be dark for part of a fight.

## The dark round, played

`game/test/test_circle_trial_played.gd` plays the third round with the barrow chamber's pilot (the independent auditor's of #564, taken from `test_the_barrow_played.gd` as it stands: the real Player moved by pressed input, real arrows that can miss, a stone struck only when the game's own focus is on it), from the path: he walks into the ring, the dark falls, he strikes the nearest cup stone and frees the three in its light and the next one's. Careful: 0.25 s of reaction, every tell answered. Clumsy: 0.4 s, three tells in ten not answered at all, aim off by 8 degrees, a quarter of a second between arrows. 8 runs a row, 6 Dec (run again after the audit's fixes), half of them making first for the north-east stone and half for the south-east:

| Player | Gear | Stood | Time | Hearts lost | Stones lit |
| --- | --- | --- | --- | --- | --- |
| careful | none | 8 of 8 | 35 or 41 s | 0 | 4 |
| clumsy | none | 8 of 8 | 35 to 56 s | 2 to 4 of 5 | 4 to 6 |
| careful | all six tiers | 8 of 8 | 20 or 25 s | 0 | 2 or 3 |
| clumsy | all six tiers | 8 of 8 | 20 to 29 s | 0 to 2 of 7 | 2 or 3 |

(The careful pilot takes no chances, so its runs differ only by which stone it makes for.) These are machines, and they start the round whole. A person reaches it after two rounds with whatever hearts are left: a clumsy first try that goes down here gets up at the path with full hearts and only this round to stand.

## How it is checked, and what is not

- `game/test/test_circle_trial.gd` (26 tests): the zone is in the test build only, under its tag, and is what its plan writes; the rounds are what `data/camps.json` and the plan say and are the regions' own fights and numbers; the lantern offers the quest only with three shards home and the trial built, and a build without it shelves the quest; the woodland's ring is the door, shut until the quest starts, and the two doors meet; every place can be walked to; the ring takes in every cup stone's prompt and stops short of the stone at the edge; nothing wakes before the light is carried; a round's prelude and waking; the three rounds one after another, each in its own condition, with the stones' marks, the cards, the save and the Glint; the draught shoves in the second round only; the dark round's light rule and its prompt, and no prompt outside it; going down, in a daylight round and in the dark one; Cairn, his talk, the rewards and a later visit; the whole quest from the lantern to Cairn; a save and a load in the middle; reduced motion; no clock while a talk is open or the zone is off screen; and, in the whole game scene, the cards on the HUD, the save file after each round and the sleepers out of the physics.
- `game/test/test_circle_trial_played.gd` (2 tests, and the batch behind the table): the dark round stood by the pilot with no gear, from either near stone, and with all of it.
- `game/tools/routes/circle_trial.txt` and `circle_trial_cairn.txt` play the quest with real input in the test build (below).
- `game/test/test_brackens.gd`, `test_the_barrow.gd` and `test_test_build.gd` said the lantern does not offer the quest because the trial is not built; they now say so for a build without it and hold the new truth for the test build.
- **Two steps of the routes are written by hand**, and say so in their headers:
  - **The Frostline's shard.** The last route of the Brackens strand (`brackens_west.txt`) leaves a save with two shards home: the Frostline's strand is played by another chain of routes (`ice_caves.txt`), from another save. So `circle_trial.save.json` is the save `brackens_west.txt` leaves with the Frostline's strand written in as `ice_caves.txt` leaves it (its header lists every field).
  - **The dark round.** The play driver's `fight` knows nothing of light (`the-barrow.md`: it shoots what is nearest from wherever it stands and rolls out of the light), and the driver belongs to another team and was not changed. So `circle_trial.txt` plays the first two rounds with the driver's own pilot, walks into the dark, lights a stone, sees an arrow glance off a pair of eyes, goes down there, gets up at the edge with the two rounds kept, steps in to see the dark round begin again, and quits and loads; and `circle_trial_cairn.txt` starts from the save that leaves with the third round written in (its header lists every field). The pilot above plays that round instead.
- **After the circle, The wolf moon waits.** _The wolf moon_ starts at Hale's talk once the circle is done, and its siege (`wolf_moon`) is not built: with the circle playable it could be started and then waited at its siege step. So its start now also asks for `zone_built:wolf_moon` (`a1_the_wolf_moon.json`, Claude A, 6 Dec), as the circle's asks for its trial. The id is a stopgap name for wherever the siege gets built; no such zone exists, so the quest starts in no build yet, and whoever builds the wolf moon sets the real condition. Nothing else in that quest changed. Hale still says the moor has noticed the lantern, and the lead after the circle says the story goes on when the wolf moon rises. A save that already holds the quest active from before this is put back to not started when it loads (`core/quests.gd` `shelve_unbuilt`, unchanged); a cupola already paid for stays paid and counts when Hale offers the quest again (`game/test/story/test_act1.gd`). (7 Dec: the siege is built as a raid of the test build, and the condition is now `raid_built:wolf_moon`; `wolf-moon.md`.)
- **Not checked:** the dark round by the driver; anything by a person's hands or on a pad; how the three rounds feel one after another, and whether five hearts are enough for them.

## What is stand-in

Everything seen and heard but Cairn: the glade and the thicket round it (flat polygons), every stone (blocks), the marks, the cup stones and their flames (the barrow's flame on a grey block), the dark's colour and the glow (the barrow's). The creatures wear the woodland's looks in all three rounds. There is no sound of its own: the creatures', the brazier's spark and the cards are what there is. Light does not stop at stones.

## Still open for Matt

None of this is decided. All of it is Claude A's reading (6 Dec).

- **The design itself**: the trial as an exam of three rounds that reuse the regions' fights, with nothing new and no boss.
- **Where the door is**: the middle of the woodland's own ring, into a zone that is the same circle drawn larger. The other ways were a path up from the upper lawn to a hilltop, or redrawing the woodland's ring at fighting size.
- **Where Cairn goes afterwards.** He stands in the ring. His sheet says he lives in the woodland; the quest says he joins (`folk:cairn`), and Iona "will follow to Crossroads". Nothing moves him yet.
- **Which stone is Cairn.** The story's line is "One in the ring is not a stone at all"; here it is the stone in the middle of the ring.
- **The rounds' contents**: the crows, the draught hall and the barrow's chamber, in that order; whether the Frostline's round should have the burrowing instead; whether the last round should be harder than the fight it repeats.
- **Hearts between rounds**: none are given back, and a lost round costs only that round. A rest between rounds, or the whole trial again after a loss, are the two other ways.
- **The numbers**: the preludes (3, 3 and 5 s), the rest (4 s), the ring (82 px), and everything borrowed (the draught's rhythm, the stones' 12 s).
- **Which great stone is whose** (south the woodland's, north the Frostline's, west the Brackens'), and that a mark is all that lights between rounds.
- **The words**: "Touch" at the stone at the edge, the three cards, the lead, "cup stones" (a working name).
- **Touch.** The prompt is E or the pad's Y, as everywhere; nothing in the game takes a prompt by touch yet (`the-barrow.md`), so on a touch screen the light cannot be carried and no stone can be lit.
- **The art and the sound**: the glade, the stones, the marks, a lit cup stone, the dark here (the barrow's colour, out of doors), the rounds' creatures (a region's own look each), Cairn waking (he appears; nothing is animated), and every sound.
