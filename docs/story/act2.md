# Act 2 outline: the Cogsworth journey

Claude A, 8 Dec 2026. An outline, not data. **Status (9 Dec): the first three strands are built** in the test build with stand-in art (build order 1: the zone `foothill_road`, _The last stop_ and _The eel-catcher's trap_, `docs/vision/regions/foothill-road.md`; build order 2: `cogsworth`, _The stopped clock_ and _The buried bell_, `docs/vision/regions/cogsworth-town.md`; build order 3: `foundry`, _The cold foundry_, `docs/vision/regions/foundry.md`); nothing else of act 2 has a quest, dialogue, zone or raid file yet. It follows `docs/story/act1.md` so that builders can build act 2 strand by strand in the test build with stand-in art, as act 1 was built (`data/test_build.json`, `zone_built:<id>` and `raid_built:<id>` start gates, a route and a played test for each strand).

**Whose design this is.** Two kinds of line are on this page, as on the decisions pages. A line headed "Matt" quotes his words. Everything else is **Claude A's reading (8 Dec)** and binds nobody until he confirms it; the list at the foot ("Open for Matt") collects each choice. Matt has said nothing about act 2 itself. These of his words and decisions bear on it:

- Matt, 22 Nov: "Yes, test build first" (`decisions-2026-11-22.md`).
- Matt, 1 Dec: "the game needs to feel like a proper game. think about what that means", and "you're spending a lot of time on small things. think about how you can progress faster" (`decisions-2026-12-01.md`).
- Matt, 3 Dec: "Gear upgrades" (what Glint buys), and "None, just pushback" (what a gust costs).
- Matt, 9 Dec, answering four questions with the recommended option each time: the Deep Seam's coal tubs "Yes, build tubs"; the Foreman Engine "Yes, as described"; the diggers siege "Yes, mid-lane diggers"; act 2's gear "Yes, as listed" (the three tier-3 rows below, at those prices and effects).
- Matt, 8 Dec: act 2 is "Cogsworth only" (Cogsworth, the coal hills and the Narrows); the journey is "Train to Fernhollow, walk on"; and builders may start the first strand in the test build from this outline while he reads it.
- Matt decided on #290 (26 Oct) that the stone circle and the ring of falls hold the world together (`world-and-cast.md`, decision 1).
- Matt decided on 13 Nov that the first night happens once and the bell is rung for the wolf moon (`decisions-2026-11-13.md`, (b) and (c)).

## Where it starts, what it is about, how it ends

**Start.** Act 1 ends with Moss's 40 Glint, `act1_done` and the card "The line is open": the platform at Valley Halt is mended, the Millrace cutting is clear, and the journey to Cogsworth is not built. Moss has already said the hook in act 1's own words (`a1_valley.json`): "Go and tell the tinkerers we're still here", and "Tinkerers always have news". Act 2 opens at her talk on the halt's platform. The train runs east, but stops short at Fernhollow's siding, so the first leg is walked up the Foothill Road through the coal forest to Cogsworth (Claude A's reading: a journey the player plays, and a first zone small enough to build in a day).

**What it is about.** Cogsworth's verb is rail and machines (`pillars.md`). The town's automata ran wild on shard power at the Starfall, and the Company has fenced the Deep Seam, where the region's great shard fell down the shaft (`world-and-cast.md`, `cogsworth-plan.md`). The act's turn is the Company. In act 1 it is a rumour: Moss's "man in a good coat" offering Glint for "starlight" at the well, and a Company pay tin under the slip. In act 2 the player meets him on Cogsworth's platform, and at the bottom of the Deep Seam finds the Company's crates: part of the great shard has been cut away and sent west. The shape is act 1's, one region's worth: free what the shard twisted, carry the great shard home, and a new folk joins (Clack).

**End.** With the fourth great shard in the lantern, the diggers held at Crossroads, Clack joined and the workshop open on the halt road, Moss meets the player on Cogsworth's platform. The desert line's train stands where it stopped on the Starfall night. The stationmaster says the line's marshal went west with the last train, and that the Rift's viaduct (W5) is down; the Company's crates were labelled for the same line. Moss's talk ends the act: 40 Glint, `act2_done`, and a card in act 1's words: the desert line west is the way on, and the journey there is not built yet. That hands act 3 the Sunstone basin, the Company's drill and Pendle, the Cogsworth-built marshal (`world-and-cast.md`), who is named here and not met.

**Left out.** `world-and-cast.md` also puts the Lull and the Tidebloom Isles in act 2. Act 2 covers Cogsworth, the coal hills and the Narrows only (Matt, 8 Dec: "Cogsworth only"); the Lull and the Isles come later. Act 1's Driftwood strand (_The dark lighthouse_, Velvet) is built in the test build on its own PR; nothing in act 2 waits for it.

## The chain

All new zone ids, speakers and flags below are proposals (Claude A's reading), named after the region plan where it has a name (`art/regions/cogsworth.json`: the camps `coal_forest`, `spoil_loop` and `gorge_head`, the dungeon `deep_seam`). Every Glint amount is a placeholder to tune in play.

| Quest | Kind | Place (zone) | Starts | What you do (steps) | Pays |
| --- | --- | --- | --- | --- | --- |
| The last stop | main | `foothill_road` (new: Fernhollow, the pit head, the coal forest) | `talk:moss` at Valley Halt once `a1_the_landslip` is done and `zone_built:foothill_road` | the train to Fernhollow's siding (`enter:foothill_road`); the woodcutter (`talk:woodcutter`); free the burners' clearing (`camp:coal_forest`); free the runaway shunter on the line (`camp:runaway_shunter`); the charcoal burner points to town (`talk:charcoal_burner`) | 30, `line_open:cogsworth` |
| The eel-catcher's trap | side | `foothill_road`, Fernhollow's eel pond | `talk:eel_catcher` | free the pond's reeds (`camp:eel_pond`); find the trap (`talk:eel_trap`); take it back (`talk:eel_catcher`) | 20 |
| The stopped clock | resident (Cogsworth ch 1) | `cogsworth` (new: the platform, the station square under the clock tower, Workshop Street, the spoil loop above the town) | `talk:tinkerer` once The last stop is done and `zone_built:cogsworth` | free the spoil loop, where the porter automata ran to the shard in the heap's crown (`camp:spoil_loop`); the porter winds the clock (`talk:clock_tower`); the man in the good coat on the platform (`talk:company_buyer`, words only: nothing can be sold); back to the tinkerer | 40, `met_company_buyer` |
| The buried bell | side | `foothill_road`, the coal forest's pocket | `talk:tinkerer` once The stopped clock is done | find the clock's bell, blown off in the storm (`talk:bell_forest`); tell the tinkerer, and the clock strikes again | 15 |
| The cold foundry | resident (ch 2) | `foundry` (new: the casting floor and the crane bay) | `talk:tinkerer` once The stopped clock is done and `zone_built:foundry` | into the foundry (`enter:foundry`); free its automata, run wild on the Company's shard cells (`camp:foundry_rooms`); Clack in the pattern shop (`talk:clack`) | 50, `foundry_free` |
| The fenced seam | main | `foothill_road` (the pit head), `deep_seam` (new dungeon) | `talk:tinkerer` once The cold foundry is done and `zone_built:deep_seam` | the Company's gate at the pit head (`talk:pit_gate`); `enter:deep_seam`; free the pump chamber (`camp:deep_seam_rooms`); free **the Foreman Engine** (`camp:foreman_engine`); take the shard (`talk:seam_shard`, `shard_taken:cogsworth`); the Company's crates (`talk:company_crate`, `company_cut_shard`); set it in the lantern (`talk:shard_lantern`, `shard_home:cogsworth`) | 60, `foreman_engine_freed` |
| The Narrows signal | resident (ch 3) | `towpath` (new: the east gate, the tipple yard, the Narrows lookout, the Cog foot) | `talk:tinkerer` once The fenced seam is done and `zone_built:towpath` | free the tipple yard above the Narrows (`camp:gorge_head`); Clack's signal post (`talk:signal_post`); Clack fires his first rocket since the storm (`talk:clack`): **Clack joins**; the tinkerer's journeyman moves to Crossroads | 40, `folk:clack`, `mover:journeyman`, `region_free:cogsworth` |
| The workshop | village | Crossroads, a burnt lot on the halt road | `talk:journeyman` once The Narrows signal is done | restore the lot as the workshop (60 Glint at its mark, `restore:workshop`); show the journeyman | 0, `workshop_open` |
| The diggers | main (act 2's story siege) | Crossroads (a raid, not a zone) | `talk:hale` once The fenced seam is done and `raid_built:diggers` | ring the bell (`talk:bell_tower`); hold the lantern (`camp:diggers`); Hale (`talk:hale`) | 60, `diggers_held` |
| The desert line | main | `cogsworth`, the platform | `talk:moss` on Cogsworth's platform once The diggers and The Narrows signal are done | the stationmaster (`talk:stationmaster`); the desert line's train (`talk:desert_train`); Moss | 40, `act2_done` |

One folk joins in act 2: Clack, at the end of the tinkerer's third chapter, as Tam and Iona join at the end of theirs. The tinkerer's three chapters are the clock, the foundry and the Narrows signal; the main line is the journey, the seam, the siege and the desert line. Every strand moves on by quests and fights, never by rest.

**Glint.** By their files act 1's fifteen quests pay 485 Glint and its restores take back 190 (150 without the optional bell), so a player leaves act 1 with about 300 to spend on gear. Act 2's quests above pay 355, with about 80 more from its fights at 3 a creature and 10 a boss, and its one restore takes 60. That leaves act 2 about as generous as act 1: enough to finish act 1's gear and buy one or two of act 2's tiers (below), never everything.

## Fights, strand by strand

Every creature is one of the four existing roles (rusher, shooter, shield bearer, elite: `enemies/README.md`) in the woodland's looks until its own are drawn, as in act 1. Machines are freed, not killed: the shard splinter pops out of the boiler, and the automaton winds down and sits, as `FreedCreature` plays it for a creature.

- **The last stop.** The burners' clearing is the region plan's camp: a thicket-hog and her litter (a shield bearer and two rushers) drawn by the charcoal smoke. The runaway shunter is the first automaton the player meets: a `RoadRunner` (the shepherd's dog's run) on the line beside the road, with the elite's strength and tell, darting at whoever comes near; freed, it rolls to a stop on the siding and the line is clear. Nothing new.
- **The eel-catcher's trap.** A shield bearer in the reeds and a shooter on the bank. Nothing new.
- **The stopped clock.** The spoil loop is the plan's camp: three rushers and a shooter throwing clinker from the heap's crown, round the heap's loop (the porter automata and the coal moles the shard woke). Nothing new.
- **The cold foundry.** One camp of two rooms (`data/camps.json`, as the Millrace cutting's): the casting floor (a rusher, a shooter and a shield bearer) with two steam vents that blow across it, which are the ice caves' `Draught` with a steam look (a push that costs ground, never a heart: Matt, 3 Dec, "None, just pushback"); then the crane bay (a shield bearer, two rushers and an elite). Nothing new.
- **The fenced seam: the Deep Seam.** The region's one dungeon, three rooms and a shortcut in the ice caves' pattern. Its idea is the seam's rails: coal tubs run their rails to and fro (the road runner's run with no dart; a tub cannot be hurt), a tub's touch pushes the player back like a gust, and a tub stops shots, so it is moving cover. The tub gallery teaches it with nothing to fight; the pump chamber is a fight of three (rusher, shooter, shield bearer) with a tub crossing the floor; a lever by the cage sends it up to the pit head as a shortcut back, like the ice caves' shutter. **The tubs are new; Matt said yes on 9 Dec ("Yes, build tubs").**
- **The Foreman Engine**, the act's boss: the Company's digging engine, sent down the shaft to cut the shard out, running wild on it. It rolls along the seam's rails in lanes with a long lane tell; when it misses, its cutter bites the coal face and it sticks for about 3 s with its boiler door open, and only then do arrows hurt it (the rest glance, by the glance rule). Below half strength two tubs start on the cross rails. Strength 12, the Rime Wyrm's. **A new boss script, as every boss is; Matt said yes on 9 Dec ("Yes, as described").** It is the region's boss and the dungeon's keeper in one, as the Rime Wyrm and Old Fang are.
- **The Narrows signal.** The tipple yard is the plan's camp: two shooters (the Narrows' crows gone wild), a rusher and the Starfall's elite on the rim. Nothing new.
- **The diggers.** The wolf moon a step up, as the wolf moon was the first night's: a raid on Crossroads in `data/test_raids/diggers.json` with the first night as `like`, rung at the library's bell, down the halt road, Hale's hurdles on both pads, six waves of the four roles carded as the Company's diggers, and a lantern of 32 health (four great shards, as the wolf moon's 24 holds three). Losing keeps the first night's rule: the lantern dark and the square's repairs, nothing else taken. One new idea: in two waves a pair of diggers surfaces mid-lane, behind the hurdles, with the Rime Wyrm's line of cracks as the tell. **Matt said yes on 9 Dec ("Yes, mid-lane diggers").**

Every look here (the automata, the Foreman Engine, the tubs) is a stand-in under the "unfinished art" tag; nothing sets an art direction.

## What Glint buys in act 2

`gear-upgrades.md` leaves "What act 2's cast sells" open. Claude A's reading: a third tier on each of the three lines, retuning the same numbers (no new button, no new rule), sold in Cogsworth by the people the player has helped, each from the strand that frees them. **Matt said yes to the table as listed on 9 Dec ("Yes, as listed"); prices still tune in play like every Glint amount.**

| Gear | Tier | Name | Price | Effect | Seller | On sale once |
| --- | --- | --- | --- | --- | --- | --- |
| Bow | 3 | Geared draw | 120 | The draw plays 1.6 times as fast | the tinkerer | The cold foundry is done |
| Coat | 3 | Burner's leather | 110 | Eight hearts | the charcoal burner | The last stop is done |
| Boots | 3 | Hobnails | 100 | Each roll charge back after 0.6 s | the woodcutter | The last stop is done |

## Build order

Each job is one builder's work of about a day, in stand-in art, with its route in `game/tools/routes/`, a played test, and the strand's quest and dialogue files (`data/quests/a2_*.json`, `data/dialogue/cogsworth.json`, and act 2's lines for the valley's people in `a2_valley.json`). `game/test/story/test_act2.gd` runs the act through `Quests.notify` as `test_act1.gd` does.

1. **`foothill_road` with The last stop and The eel-catcher's trap. Build this first.** _Built 8 Dec in the test build (`docs/vision/regions/foothill-road.md`; route `foothill_road.txt`): the door is the halt's line end, Moss's speaker on the platform is `moss_halt` (the stall's Moss still says act 1's last line), the dialogue is in `data/dialogue/cogsworth.json`, and the shunter has the road runner's strength, not the elite's; its open questions are on that page._ It needs one new zone (the region plan's screens `fernhollow`, `pit_head` and `coal_forest`, with the Deep Seam's door drawn shut), one door from the `millrace_slip` zone's platform, two camps and one road runner, and only systems the game already has. It joins straight onto act 1's last zone, so act 1's closing card and lead give way to a real next step.
2. **`cogsworth` with The stopped clock and The buried bell.** _Built 8 Dec in the test build (`docs/vision/regions/cogsworth-town.md`; route `cogsworth.txt`): reached by a step past the Foothill Road's fallen pine, which stays lying with its Look, once The last stop is done; the porter is `clock_tower`, back at the tower once the loop is freed; the bell starts in the talk that ends the clock and lies in a pocket off the burners' clearing; its open questions are on that page._ A cut-down block-out of three screens (the platform, the square under the clock tower, Workshop Street with a stair up to the spoil loop), not the plan's whole 704 x 960 town. The town's waystone goes in its square.
3. **`foundry` with The cold foundry.** _Built 9 Dec in the test build (`docs/vision/regions/foundry.md`; route `foundry.txt`): the gate is on Workshop Street's south side, just short of the stair, open once The stopped clock is done; the machines stand still (dug in, the Millrace cutting's rule) until the tinkerer has asked; the vents are the ice caves' draughts with a steam look; Clack stays in the pattern shop. **The tinkerer offers it only once the player has looked through the gate** (its start asks for `visited:foundry`), not at the talk that ends The stopped clock: that talk and the bell's end are held by `routes/cogsworth.txt`, whose tracker shows the bell and then the cold foundry's lead. That is the page's first open question._ Two rooms, the reused draughts, Clack standing in the pattern shop.
4. **`deep_seam`, part one: the rooms and the tubs.** The mouth, the tub gallery, the pump chamber and the cage shortcut. The tubs are agreed (Matt, 9 Dec).
5. **`deep_seam`, part two: the Foreman Engine and the shard.** Its arena, its pattern, the shard chamber, the crates and the shard to the lantern.
6. **`towpath` with The Narrows signal.** The east gate, the tipple yard, the signal post and Clack's joining.
7. **The diggers raid with The diggers.** A second test raid beside the wolf moon, with the mid-lane diggers (Matt, 9 Dec).
8. **The workshop and The desert line**, together: the workshop's mark in Crossroads' plan, the desert line's train on Cogsworth's platform, the `act2_done` card and lead.

The gear tiers are a small job of their own (`data/gear.json`, three rows); Matt said yes to them on 9 Dec.

## Open for Matt

1. **Clack** as Cogsworth's folk, joining at the end of the tinkerer's third chapter.
2. **The tinkerer** as the resident with three chapters, and his journeyman moving to Crossroads with the workshop (60 Glint).
3. **The man in the good coat** met in person on Cogsworth's platform, in words only: nothing can be sold to him.
4. **The act's turn**: the Company has already cut part of the great shard away and sent it west.
5. **The Foreman Engine** at the bottom of the Deep Seam (the older game design put it in the foundry), hurt only while stuck in the coal face. _Decided: yes (Matt, 9 Dec)._
6. **The Deep Seam's idea**: coal tubs on rails that push like a gust and stop shots. A new mechanic. _Decided: yes (Matt, 9 Dec)._
7. **The diggers**: the wolf moon a step up, with or without diggers that surface mid-lane (a new mechanic). _Decided: with them (Matt, 9 Dec)._
8. **Act 2's gear**: a third tier on each line, sold in Cogsworth; the prices and effects. _Decided: yes (Matt, 9 Dec)._
9. **The Glint**: about 355 from act 2's quests, every amount a placeholder.
10. **The ending**: `act2_done` on Cogsworth's platform, pointing west to the Sunstone basin, with Pendle named but not met; or let Pendle ride in early on the desert line, as `world-and-cast.md` offers as a fallback.
11. **The names**: the zones `foothill_road`, `cogsworth`, `foundry`, `deep_seam` and `towpath`, and the raid `diggers`.
