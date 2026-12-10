# The diggers (first version, 9 Dec 2026)

Act 2's story siege, and the whole of _The diggers_ (`game/data/quests/a2_the_diggers.json`): once The fenced seam is done Hale says the Company's diggers are on the halt road, the library's bell is rung, and the shard lantern is held on the square through six waves. It plays in the test build only (`game/data/test_build.json`, `raids`), until Matt has played it. Like the wolf moon it is not a zone: it is a third raid on Crossroads, `game/data/test_raids/diggers.json`, run by the first night's systems (`docs/vision/regions/wolf-moon.md` says how those work).

**Whose design this is.** A line headed "Matt" quotes his words. Everything else is **Claude A's reading** (`docs/story/act2.md`, 8 Dec) and its builder's, and binds nobody until Matt has played it.

- Matt, 9 Dec: yes to the mid-lane diggers (act 2's build order 7).
- Matt, 13 Nov (`decisions-2026-11-13.md`): "Shard dims until held". A lost night leaves the lantern dark and the square worse until a night is held, and nothing else is lost.

## What it is

The wolf moon a step up, as the wolf moon was the first night's: one more wave and the diggers, with the wolf moon's number of creatures. Same lane, same two pads with Hale's hurdles, same lantern and stake, same bell at the library door. The file names the first night as `like` and gives only what differs.

| | The wolf moon | The diggers |
| --- | --- | --- |
| Waves | 5 | 6 |
| Creatures | 16, all down the road | 15: 11 down the road, 4 that come up mid-lane |
| Lantern | 24 health (twelve lights), three shards | 40 health (twenty lights), four shards |
| Light | a moonlit blue | the square as it is |
| Reward | the quest's 60 Glint, `wolf_moon_held` | the quest's 60 Glint, `diggers_held` |

| Wave | Down the road | Up mid-lane |
| --- | --- | --- |
| 1 | a rusher, a shield bearer | |
| 2 | a rusher, a shooter | two rushers |
| 3 | a rusher | |
| 4 | a rusher, a shield bearer | |
| 5 | a rusher, a shooter | two rushers |
| 6 | a rusher, the elite | |

Every card says "the Company's diggers", as the roles keep the woodland's looks. The wolf moon's rules are kept: one elite, last in the last wave and second in its line, and no wave with a shield bearer and a shooter together. The night was first drafted with 20 down the road (3, 3, 4, 3, 4 and 3), 24 in all; the driver's pilot lost the lantern in 6 route runs of 14 with that (9 Dec), so it was eased to the wolf moon's total of 16, taking from the road waves, wave 3's four rushers first. That still lost in its last wave in two runs of ten (10 Dec), so the last wave is now the elite behind one rusher (15 in all) and the lantern has 40 (it was 32, the wolf moon's 8 a shard), for a margin. What it adds over the wolf moon is a sixth wave and the diggers, not more creatures. **Every count, and which waves dig, is a placeholder** for Matt to tune by playing.

## The one new idea: diggers that come up behind the hurdles

In waves 2 and 5 a pair of rushers comes up mid-lane, behind both hurdles, at (284, 332) on the lane, south of the well and about 55 px of lane short of the lantern. That spot is out of a raider's notice of the first night's station by the street's mouth: nearer, at (250, 324), the driver's pilot was set on by the first pair as they came up (it does not read the tell) and went down later that night, so the spot is fitted to the pilot, as the wolf moon's elite is. The tell is the Rime Wyrm's: 5 s after the wave's card (3 s at first; lengthened with the easing, 10 Dec) a line of cracks runs under the setts along the lane from the halt road, under both hurdles, to the spot (1.8 s, the Wyrm's phase 1 time under the ice), then a ring of cracks fills there (1.2 s, its burst tell), and only then do they come up. So there are 3 s of warning, heard from the start (the Thornback's charge tell as the line runs, the Wyrm's slam tell as the ring sets: existing cues), and nothing is hurt where they surface. The two come up 16 texels apart across the lane, so they overlap and may read as one: every wider spread tried lost the driver's pilot the lantern (`surfacing.why`), so how far apart they stand is open for Matt. The wave is not over until they have come up and been freed. A night lost or begun again takes the cracks away and brings nothing up.

It is built as a raid feature any raid can use, not as a one-off: a raid's `surfacing` table (where the line starts, where they come up, the three times and how far apart they stand) and a wave's `surfaces` (the roles). `world/raid_night.gd` steps one `RaidDig` (`world/raid_dig.gd`) per such wave with the night. The cracks fade over 0.6 s after the diggers are up; under reduced motion the line and the ring show whole for as long, nothing grows, and they go at once. They are a stand-in drawing under the test build's tag.

## How it plays

1. **Hale asks.** After The fenced seam the lead says "Hale wants a word on the square", and her talk starts the quest. Until then the save's raid record stays the wolf moon's, won: the diggers are the current raid only while their quest runs (`only_while`), and the night's node on the square takes them over at once, so the bell's prompt shows in the same visit.
2. **Ring when ready.** The bell at the library door begins the night: a card, Hale's hurdles on both pads, the lantern's 40 health. Wave 1 comes 4 s later.
3. **Held.** `camp_cleared:diggers`, the quest moves to Hale, and her talk ends it: 60 Glint and `diggers_held`. The lead then names the next real step in either order of play with the Towpath (`docs/vision/regions/towpath.md`): after The fenced seam both the tinkerer and Hale; the diggers held first, the tinkerer; Clack joined first, Hale; both done, the workshop, not built yet. In a build without the Towpath it says the Narrows is next and not built yet. `test_diggers.gd` walks both orders.

**Losing** keeps the first night's rule: the lantern dark, the square's two repairs, nothing else taken; the bell calls it again from wave 1. Walking out or quitting mid-night waits for the bell, as the wolf moon does.

## Checks

`game/test/test_diggers.gd` holds the data, the order, the bell, the six waves, the tell's timing and where they come up, the marks under reduced motion, a loss and a walk out. `game/tools/routes/diggers.txt` plays it from the save `routes/towpath.txt` leaves (The Narrows signal done, Clack joined), so act 2's routes run as one chain: `deep_seam.txt`, `towpath.txt`, `diggers.txt`.

## Open for Matt

1. The waves and their counts, the lantern's 40, and which two waves dig.
2. Where they come up, and how soon after the card (`surfacing.at`, `surfacing.after`).
3. Whether coming up should hurt whoever stands on the spot (the Wyrm's burst does; this does not).
4. No night colour: the diggers come by day. The wolf moon's blue would darken the cracks.
5. The lead's words: after The fenced seam the tracker sends the player to Hale ("The Company's diggers are on the halt road, and Hale wants a word on the square"), as the wolf moon's lead does; The fenced seam's "not built yet" lead holds only in a build without the siege, and never once the diggers are held.
