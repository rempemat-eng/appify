# The wolf moon (first version, 7 Dec 2026)

Act 1's story siege, and the whole of _The wolf moon_ (`game/data/quests/a1_the_wolf_moon.json`): after the circle wakes Hale asks for a bell, the bell is rung from the library door, and the shard lantern is held on the square through a night that is longer than the first one. It plays in the test build only (`game/data/test_build.json`, `raids`), with the creatures and the square the game already has, until Matt has played it. It is not a zone: it is a second raid on Crossroads, `game/data/test_raids/wolf_moon.json`, run by the first night's own systems (`game/core/raids.gd`, `game/world/raid_night.gd`, `game/enemies/raid_creature.gd`).

**Whose design this is.** Two kinds of line are on this page, as on the decisions pages. A line headed "Matt" quotes his words. Everything else is **Claude A's reading (7 Dec)**: that the siege is the first night made longer, how it is called, its waves, its colour and every number below were drafted by Claude A and its builder and have not been seen by Matt. They bind nobody until he has played them; the list at the foot says what waits for him.

- Matt, 13 Nov (`decisions-2026-11-13.md`, (b)): the first night is signalled by Hale striking her anvil, not by a bell. The bell tower is rebuilt later, and its bell is rung for the wolf moon.
- Matt, 13 Nov (`decisions-2026-11-13.md`, (a)): "Shard dims until held". A lost night leaves the lantern dark and the square looking worse until a night is held, and nothing else is lost.
- Matt, 1 Dec: "the game needs to feel like a proper game. think about what that means" (`decisions-2026-12-01.md`).
- The story's own words, written by Claude K before this page (`game/data/dialogue/a1_valley.json`, `docs/story/act1.md`): Hale, "That lantern's too bright to miss now, and the moor's noticed"; "Ring when you're ready, not before. The bell tells them we're waiting"; the bell, "You ring the bell. Across the square shutters close, lamps go out, and Hale picks up her hammer"; Hale, "Here they come, down the halt road. Stand by the lantern with me".
- Matt has said nothing about the siege itself.

## The one idea: the first night, a step up

Claude A's reading (7 Dec). The player has held this square once. The wolf moon asks for the same thing with more of it, and adds no rule: the same lane down the halt road, the same two pads with Hale's hurdles, the same lantern with the same stake. The raid's file names the first night as `like` and writes down only what differs.

| | The first night | The wolf moon |
| --- | --- | --- |
| Called by | Hale's anvil, after an announcement on a walk into town and a prepare screen that can be put off twice | the player, at the bell: no announcement, no screen, no putting off |
| Waves | 3 | 5 |
| Creatures | 8 | 16 |
| Elites | one, last in the last wave | one, in the last wave, second in its line, with the hurdles long broken by then |
| Hurdles | Hale's, on two pads, chosen on the screen | Hale's, on both pads, always |
| Lantern | 12 health (six lights) | 24 health (twelve lights): three great shards are in it now |
| Reward | the village's purse, and the bell tower offered | none of its own: the quest's 60 Glint and `wolf_moon_held` |
| Light | day | a moonlit blue over the square while the night runs |

The waves, each with what its card says after "Wave n of 5":

| Wave | Creatures | Card | The fight it comes from |
| --- | --- | --- | --- |
| 1 | two rushers, a shield bearer | "the woodland's, down the halt road" | the woodland's camps |
| 2 | a rusher, a shooter, a rusher | "the Frostline's, down the halt road" | the fells' three (`fells_ibex`) |
| 3 | four rushers | "the Brackens', down the halt road" | the flock at the gap (`gap_flock`) |
| 4 | a rusher, a shield bearer, a rusher | "all three at once, down the halt road" | a mixed wave behind a shield bearer |
| 5 | a rusher, an elite, a rusher | "and the last of them" | the horned elite the first night ended on, between two boarlets |

Every region's creatures are the four roles in the woodland's looks until their own are drawn, so the card is what says where a wave comes from. No role's number is changed, and every number here is a placeholder to tune in play-tests.

**What was not used.** No wolves: the game has none to draw (Old Fang is a boss, freed and lying by his hearth), so the moon is called the wolves' in Hale's words only. No region's rule comes to the square (no draught, no dark): the siege is the square's own fight. No second lane: the raiders come down the halt road, as on the first night.

## How it plays

1. **Hale asks.** With the circle awake the lead says "Hale wants a word on the square". Her talk starts the quest (`talk:hale`).
2. **The bell.** The quest's first step is the library's bell cupola (`restore:bell_tower`, 50 Glint at its mark, as since 16 Nov). A bell paid for after the first night already counts, so for most saves the quest opens at its second step.
3. **Ring when ready.** Once the bell hangs and Hale has asked, it has a prompt at the library door ("Ring", speaker `bell_tower`), where its restore mark stood. The prompt stands only while ringing does something: not before Hale has asked, not while a night runs, not once the night is held. With the quest at `ring`, ringing it moves the quest to `siege` and begins the night at once: a card ("The bell rings out over the square"), the hurdles on both pads, the lantern's health, the night's colour. Wave 1 comes 4 seconds later.
4. **The night.** Five waves down the halt road, the tracker counting them. Raiders batter the hurdles, then the lantern; they turn on the player who comes near. All of it is the first night's.
5. **Held.** The last creature freed, the lantern "held": `camp_cleared:wolf_moon` is set and `camp:wolf_moon` reported, so the quest moves to "Find Hale on the square". Nothing is paid by the raid.
6. **Hale.** Her talk ends the quest: 60 Glint and `wolf_moon_held`. The lead then sends the player to Moss ("The square held through the wolf moon. Moss at the stall is talking about the train") where the Millrace halt is in the build; in a build without it the lead says the halt and the cutting are still down and sends the player to nobody.

**Losing** follows the first night's rule (Matt, 13 Nov): the lantern falls or the player goes down, the lantern stands dark (`shard_lantern_dark`), the square's two repairs show, and no Glint, quest or restore is taken (going down in the night leaves no cache). The quest stays at `siege`. The cards end "ring the bell to call them again", Hale says the same, and ringing the bell begins a whole new night from wave 1, in the same visit or a later one. A night held lights the lantern and mends the square at once.

**Walking out or quitting mid-night** is not a loss: the night is over, the bell begins it again from wave 1, and meanwhile the town is as it was (the gear sellers sell; the raid is never left `pending`). If a night had been lost before, the lantern stays dark and the repairs stay through it, and through any save and load, until a night is held.

## How it is built

- **A raid, not a zone.** `core/raids.gd` already held everything a siege needs. It gained four small things, each read from the raid's data: `like` (take what is not given from another raid), `after` (wait for another raid to be won; the save's record still holds one raid at a time, and becomes the next raid's when the bell is rung), `call` (the player calls it: an event, a condition, a cue, and where its prompt stands) and `reward.notify` (a won raid reports a quest event, as a cleared camp does). `world/raid_night.gd` sets out the bell's prompt, lays the night's colour, can begin a second night in the same visit, and takes a wave's card, the win card and the loss cards' ending from the data. The first night's data has none of these fields and plays as it did (`game/test/test_raids.gd` is unchanged).
- **The bell's prompt is set out by the raid**, not written into the Crossroads plan: `call.at` (248, 214), in front of the library door, the spot the bell tower's restore mark leaves when it is paid. So the Crossroads scene, its plan and its art are untouched, and a shipped build has no prompt for a bell that would ring nothing.
- **The gate.** The quest's start asks for `raid_built:wolf_moon` in place of the stopgap `zone_built:wolf_moon`. `core/quests.gd` answers it as it answers `zone_built:`: it holds while that raid is in this build (`Raids.has_raid`). The raid's file is not in `data/raids/`, which every build (and the town's art) reads; it is listed in `data/test_build.json` under `raids`, and `core/raids.gd` adds it only when the test build is on. In a shipped build the raid does not exist, Hale offers nothing, the lead says the story waits for the wolf moon, and a save that holds the quest active from a test build is put back to not started on load, with the bell kept (`shelve_unbuilt`). A lantern left dark by a lost wolf moon is lit again on such a load, because the only raid that build has is won.
- **The night's colour** is a `CanvasModulate` under the night's node: `#8f9ac8`, faded in over 0.6 s when the bell rings and out when the night ends, set at once under reduced motion. The HUD is on its own layer and keeps its colours.
- **The sound.** The bell rung has no sound yet. Its cue `raid_bell` was made in November and is still reserved in `core/sound.gd` ("nothing plays it yet"), and nothing here plays it: a raid's `call.cue` is played when its data names one, and the wolf moon's names none. The first wave's cue and the night's loop are the first night's.
- **Words added.** The two cards and the wave cards above; the win card ("The lantern held through the wolf moon. Find Hale on the square.", true whether or not the lantern was struck); a line for the bell rung again ("You ring the bell again. Out on the halt road, something answers."); Hale after a lost night ("They put the lantern out, and we're still here. Get your breath, then ring the bell again. We'll hold it this time."); and the two leads.

## How it was checked

- `game/test/test_wolf_moon.gd` (12 tests): a shipped build has no raid, no prompt and no quest; a test build's save is shelved there and its lantern lit; the data is the first night's square with five waves from the three regions; it waits behind the first night and is never announced; the bell's prompt stands at the library door once the bell hangs; ringing with the quest ready begins the night with no screen; five waves are freed and the quest ends with its own rewards and nothing else; a loss follows the first night's rule and the bell calls a whole new night, in the same visit too; a walk out, a quit (a real save and load) and a fall all wait for the bell and leave the gear sellers selling; no load lights a lantern a lost wolf moon put out, whatever state the record was saved in; a record left under way for a raid the build does not know starts afresh; the night's colour comes and goes, at once under reduced motion.
- `game/test/story/test_act1.gd` and `game/test/test_bell_tower.gd` hold the new gate in place of the stopgap.
- `game/tools/routes/wolf_moon.txt`, with real input in the test build, from the save `circle_trial_cairn.txt` leaves: the walk down from the glade, Hale, the bell, five waves held from the first night's two stations, Hale again, a quit and a load. Ten counted runs of ten passed on the final data (7 Dec; the foot of this page says what was measured before that).
- **Not checked:** a lost night by the driver (the tests hold it); anything by a person's hands, on a pad or on a touch screen; whether five waves on five hearts feel like a step up or a slog; how the blue reads on a phone.

## What is stand-in

The night (one flat colour over the day's square: no moon, no lamps going out, no shutters, though the bell's line says so), the creatures of the Frostline and the Brackens (the woodland's looks), the bell's prompt (a prompt in front of the door, with nothing drawn: no rope, and the bell in the cupola does not swing), and the wolves, who are heard of and not seen. The corner tag on the square says "test build", not "unfinished art": the tag's rule counts pictures of the test build's zones, and this piece has none of its own.

## Still open for Matt

None of this is decided. All of it is Claude A's reading (7 Dec).

- **The design itself**: the wolf moon as the first night made longer on the same square, with nothing new, called by the player at the bell.
- **Walking out mid-siege costs nothing.** A night that is going badly can be dodged at any door (the Drover's Road door stands beside the raiders' way in): the night is over, nothing is lost, and the bell begins it again from wave 1 with whatever hearts and gear the player has fetched meanwhile. The first night forces its retry on the next walk into town; this one never does.
- **Every wave comes down the halt road, from the west.** The cards now say so ("the Frostline's, down the halt road"), but the Frostline lies north and the woodland east of the square. Whether a region's creatures should come by its own road is his call.
- **The bell has no sound.** `raid_bell` exists and is reserved; playing it is a line of data once the sound is approved.
- **The folk who have joined do not help yet.** Hale's line says "Stand by the lantern with me. We'll see them off together", and Morel, Velvet, Tam, Iona and Cairn have joined by now, but nobody fights or stands at the hurdles: the game has no villager who fights, and the raid's only helpers are Hale's hurdles. The cheapest honest ways would be a hurdle or a ward for each who has joined (the pads and defence kinds exist) or folk standing at the lantern as pictures. Which, if any, is his call.
- **No prepare screen.** "Ring the bell when you're ready" is the whole preparation: both pads always hold Hale's hurdles. The first night's screen (choose what stands on each pad) could come up at the bell instead.
- **No purse.** The first night pays the village's purse; this one pays only the quest's 60 Glint, because no new reward was to be added.
- **The waves and the lantern**: five waves, sixteen creatures, one elite in the last wave. Two elites were tried and taken out: with both in the last wave the pilot won three runs and was downed in a fourth by the two together; with one in each of the last two waves the lantern fell on the first run. Whether the siege should have a second elite is his call. Which region each wave stands for; whether one lane is enough for a siege (the Drover's Road door and the north door are other ways in). No wave has a shield bearer and a shooter together: with two such waves the pilot won one run unhurt and went down in the next, spat at from the street. Whether that pairing belongs in the siege is his call.
- **Why the lantern fell, and where the elite walks** (measured 7 Dec with the driver's pilot; every count is a night played with real input). The rule is the first night's: a raider at the lantern batters it, whatever is shot at it, until the player comes within its notice (60 world px), and only then turns on the player. The pilot's second station is a little outside that, so the lantern is spared only by the raiders the pilot happens to draw off. A health trace of 21 nights with wave 5 as two rushers and then the elite showed how: the pilot's first arrows wake one raider on the march, the second in the line in 20 of the 21, and the pilot then fights that one while the others reach the lantern unshot. With the elite last in the line it was never the one drawn off, and its blows are 2 health every 1.5 s where a rusher's are 1 every 1.8 s. Counts with that order: lantern 12, lost in the last wave, the pilot unhurt; lantern 18, eight nights held and one lost; lantern 24, 26 held and one lost. The night lost at 24 was not traced; its log has the lantern at 23 as wave 5 came and gone about 12 s after the first raider reached it, the pilot at 4 hearts of 5, which is the rate of the elite and one rusher battering together. The same thing was traced once in wave 4 without an elite: one rusher battered for 17.5 s while the pilot fought the shield bearer and the other rusher away to the south-east, 13 health, and that night ended held with the lantern at 3 of 24. So no bug was found (nothing battered through a standing hurdle, no blow counted twice), more health alone does not answer it, and 18 would have lost that night too: the lantern stays at 24.
- **What was changed for it**: only the order of wave 5, to a rusher, the elite, a rusher. Second in the line, the elite was the raider woken in six traced nights of six: it came for the pilot and never touched the lantern, and the two rushers cost the lantern 1 to 4 health in the wave. On that data the route then passed ten counted runs of ten in a row (the defend took 125 to 150 s; the pilot was hurt in six, by 1 or 2 hearts, never downed; the lantern's lowest logged reading in any of them was 17 of 24). This fits the pilot's habits, not a person's, and sixteen held nights do not rule out the rare one: the wave 4 case above can still happen, and in wave 5 it would now be two rushers at the lantern, about 1.1 health a second. For Matt: where the elite walks in its wave; and whether a raider at the lantern should turn on whoever shoots it (today it does not, on either night), which is a rule of the game and was not touched.
- **Wolves.** Whether the wolf moon needs a creature of its own.
- **Losing**: the first night's stake, tried again by the bell with no wait. Whether hearts should be given back before a second try (none are; the hut's bed is a walk away).
- **The night**: the colour, and that it lasts only while the raid runs. Hale's "Howling all night" says a night passes; nothing else in the game has a time of day.
- **Where the bell is rung**: at the library door, where its mark stood. A rope on the wall, or the bell itself, are a drawing away.
- **The words**: "Ring", the cards, the two new lines, the two leads.
- **Touch.** The prompt is E or the pad's Y, as everywhere; nothing in the game takes a prompt by touch yet, so on a touch screen the bell cannot be rung.
- **The art and the sound**: the night, the regions' creatures, the bell rung (nothing moves), and whether `raid_bell` and the first night's `night` loop are the wolf moon's sounds.
