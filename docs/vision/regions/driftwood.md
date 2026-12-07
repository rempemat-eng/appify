# Driftwood's quay and the dark lighthouse (first version, 7 Dec 2026)

Act 1's last unbuilt strand, the whole of _The dark lighthouse_ (`game/data/quests/a1_the_dark_lighthouse.json`): Velvet, who keeps the Driftwood light, asks for help in Crossroads; the player goes down the harbour road to Driftwood, frees the shardstruck that have taken the quay, lights the lighthouse's lamp and tells Velvet, who joins (30 Glint, `folk:velvet`). It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/driftwood.json` by `game/tools/gen_driftwood.py`; everything in it is what the game already had: Codex's creatures (`enemies/slice_enemy.gd`) in the woodland looks, a plain camp (`world/camp.gd`), the camp's news (`world/camp_news.gd`), Conditionals, Velvet from the cast (`world/villager.gd`) and the story's beats and leads (`data/leads.json`). No new script, rule, price or reward.

**Whose design this is.** Two kinds of line are on this page, as on the decisions pages. A line headed "Matt" quotes his words. Everything else is **Claude A's reading (7 Dec)**: the zone, its door, Velvet's place, the fight and every number below were drafted by Claude A's builder and have not been seen by Matt. They bind nobody until he has played them; the list at the foot says what waits for him.

- Matt, 1 Dec: "the game needs to feel like a proper game. think about what that means" (`decisions-2026-12-01.md`).
- The story's own words, written by Claude K before this page (`game/data/dialogue/a1_valley.json`, `docs/story/act1.md`): Velvet, "I keep the Driftwood light. Since the storm the quay is overrun and the lamp is out"; "Driftwood's down the harbour road. Mind the quay. Whatever's on it bites"; "You lit it. I saw it from the quay, turning, the way it should"; the lamp, "You trim the wick and light the lamp. The great lens turns, and its beam swings out over the water."
- The cast (`cast.md`): Velvet, moth-folk keeper of the Driftwood lighthouse, a light that "keeps the night dark for the sleepers".
- The world plan (`world-plan.md`, `regions/home-valley-frostline-brackens.md`): Driftwood is the cove at the Sleepwater's mouth, south of town, with a 32 px quay face, jetties and the lighthouse on its rock. Crossroads' layout pass (`regions/crossroads-layout.md`): "The east end of the harbour road still has no door ... A door there waits on the harbour zone."
- The old harbour's faults (`art-faults.md`, row 10): a diagonal breakwater, the lighthouse standing in the sea, jetties ending in open water, a trapezoid harbour, a pile of black rocks at the edge, the sea ending at a straight line against forest.
- Matt has said nothing about Driftwood or Velvet's quest himself.

## The place

| Thing | Where (world px) | Why there |
| --- | --- | --- |
| The zone | 448 x 320 | the hamlet above, the quay below its face, the cove and the lighthouse's rock |
| The harbour road | x 96 to 136, from the north edge to y 144 | the road down from Crossroads (its door is the zone's north edge), straight to the head of the quay steps: nothing stands between its ends |
| The keeper's cottage and the net loft | either side of the road, each with a path from its door to the road | Velvet's house and a loft; stand-in blocks, solid |
| The quay face and its steps | y 144 to 176; the steps 40 px open on the road's line | Driftwood's 32 px quay face (the world plan); the only way down |
| The quay | 336 x 64, y 176 to 240 | the stone the shardstruck have taken; its west end turns against the cove's rock, its east end runs onto the lighthouse's rock |
| The jetty | 16 x 56, off the quay's south edge | it ends at a ladder down to the keeper's boat, tied up at its foot: the jetty ends at something |
| The lighthouse's rock | 72 x 80 at the cove's east horn | on the shore and joined to the quay, the sea on its south and east; the tower stands on it, not in the sea |
| The tower | 32 x 24, drawn 44 px tall | its door faces the quay; the lamp's prompt is 12 px in front of it |
| The sea | every other cell south and east | drawn past the zone's edges, in bands along the grid, so it never ends at a line; it stops feet and lets shots over (low terrain, as water is everywhere: `tools/gen_physics.py`) |

Every floor is a rectangle on the 8 px grid; the faults of row 10 are not repeated. No breakwater was drawn (the world plan has one to the lighthouse; here the rock is the cove's east horn, on the shore). There is no ferry pier yet (W4), no fish market and no harbour master.

**The way in is the harbour road's east end.** Crossroads' harbour road always ran off the zone's east edge, and the burnt glassworks' line says it "runs on east from here, down to the coast". The door (`to_driftwood`, 8 x 40 px, at the road's east end) is open once _The dark lighthouse_ has started in a build with Driftwood; until then, and in any build without the zone, the road meets the zone's edge as before. On the world plan Driftwood lies south of town and the road bends down to it, so the door's place is a stand-in for that bend; it is on the list for Matt. No raid uses the harbour road's lane, so the door stands on no lane a night walks. A door draws nothing, so Crossroads' tag does not change.

**Velvet waits in town.** She stands on the south side of the harbour road at its east end, outside the burnt glassworks' lot, facing the square, from Home again on (the quest's own start), with the quest's "!" over her. She stays there until she has gone down with the player (the quest past its first step); from then on she stands at the head of Driftwood's quay steps, looking down at the quay and out to the light, and stays there when the quest is done. She is drawn from the cast, as Moss and Morel are, so she is no unfinished art and Crossroads keeps the plain "test build" tag.

**Velvet stands in Crossroads in every build** (Claude A's reading; the first thing on the list below). Her condition in town does not name `zone_built:driftwood`. The reason: the test build's tag counts any Conditional in a shipped zone that waits for a test zone as unfinished art on screen (`core/test_build.gd` `shows_piece`), so a Velvet gated on the zone would turn Crossroads' tag to "unfinished art" for a cast-drawn person, and seven routes pin the plain tag there. So the gate is the quest's start and the door, as for the other strands: in a build without Driftwood her quest does not start, she raises no "!", and her words say the road down to the coast is closed for now. That is a change to the shipped build (a person in town who was not there), the first a test-build strand has made.

## How it runs

- **Velvet offers the quest** once Home again is done and Driftwood is in the build (the quest's start asks for `zone_built:driftwood`, as the landslip asks for its halt). In a build without the zone she does not, and a save that holds the quest active is put back to not started when it loads (`core/quests.gd` `shelve_unbuilt`); what was freed stays freed.
- **The steps are the quest's own**, unchanged: Driftwood (`enter:driftwood`, done on arrival), the quay (`camp:driftwood_quay`, done at once if the quay was already freed), the lamp (`talk:lighthouse_lamp`, which sets `lighthouse_lit`), Velvet.
- **The quay's five** are one camp, `driftwood_quay`, in two groups out of each other's alert of a hit (100 px): two rushers either side of the steps' foot with a shooter at the jetty's end, then a rusher and a shield bearer at the foot of the lighthouse's rock. Every creature is Codex's, unchanged, in the woodland's looks. Where a downed player gets up (the top of the road) and where he arrives are out of every creature's notice. Freed, the camp shows its beat ("The quay is clear") and the game saves.
- **The lamp's prompt** is Look before the quay is freed (its lines only look), Light at the lamp's step (with its "!"), and Look again once lit. Lit, the lamp room glows and a still beam lies across the bay; dark, the lamp room is grey. The beam does not turn: a turning light would loop, and effects are finite.
- **Velvet ends it**: 30 Glint and `folk:velvet`, the quest's own rewards. Her lines are Claude K's, and three are added: at the quay's step, at the lamp's, and in a build without Driftwood.
- **Losing** is the game's own rule: up again at the top of the road with full hearts, a share of the carried Glint left where you fell, the quay's creatures back.
- **Decorative**: the keeper's door and the jetty's ladder are things to look at. No reward, cost or chore.

## The lead

The lead to Velvet ("Velvet is waiting where the harbour road leaves Crossroads. Her lighthouse at Driftwood is dark") is the last entry of `data/leads.json`, so it takes nothing from any other: it shows when no strand's lead has anything to say and no quest is active (the Brackens done before the Frostline's ring, say). Every later stage of act 1 has a lead of its own above it (the circle, the wolf moon, the landslip, act 1's end), so after the three great shards are home the tracker names those and only Velvet's "!" points at her. **After act 1 the tracker says act 1 is done even with the lighthouse dark.** Putting Velvet's lead before act 1's end would change what `game/tools/routes/millrace_slip.txt` expects at its end (its save never offered the lighthouse); that is Claude A's to decide.

## How it is checked, and what is not

- `game/test/test_driftwood.gd` (13 tests): the zone is in the test build only, under its tag, and is what its plan writes; Velvet waits in Crossroads from Home again until she has gone down, drawn from the cast, with the plain tag kept, and offers the quest only with Driftwood built (no "!", no quest and her closed-road words without it); a save with the quest active is shelved without the zone; the harbour road's door is shut until the quest starts, sits at the road's east end, can be walked to, and the doors carry the player there and back with every arrival 20 px clear of every door; the place is closed, every floor is on the grid and walked to, the tower stands on its rock and the rock on the shore, the jetty ends at its ladder with the boat at its foot, the road runs straight and each cottage has a path; the sea is low and the cliffs are walls; the five creatures are Codex's, each home ground it can stand on and out of notice of the arrival, in two groups out of each other's alert; the whole quest from Velvet to Velvet, with each creature's Glint once, the beat, the lamp's three prompts, the lit look and the quest's own rewards; a quay freed early counts; the lead shows where nothing else has a word and the leads the routes read stand where they stood; every word added has no dash; and, in the whole game scene, the tag, the beat, the tracker and the save file.
- `game/tools/routes/driftwood.txt` plays the quest with real input in the test build from the save `millrace_slip.txt` leaves (act 1 done), with nothing written in by hand for it (that save's own ancestry has the wolf moon written in, as its header says): Velvet in town, the door, Velvet at the steps, the keeper's door, the quay with the driver's own pilot, the jetty's ladder, the lamp, Velvet, a quit and a load, and back to town.
- `game/test/story/test_act1.gd` and `game/test/test_test_build.gd` hold the new zone (a fixture stands in for it in the story's own test).
- **Not checked:** anything by a person's hands or on a pad; whether five hearts are enough (the pilot lost at most one); how the fight feels; the fight with gear; touch (the prompt is E or the pad's Y, as everywhere).

## What is stand-in

Everything seen in Driftwood: the sea and its bands, the grass, the road and paths, the cottages, the face and steps, the quay, the jetty and its ladder, the boat, the rock and the tower with its lamp room and beam (flat polygons). The creatures are the woodland's boarlets, toad and tortoise. There is no sound of its own. The art backlog has the real pieces (`props-backlog.md`: the lighthouse tower, the pier ladder, the Driftwood quay set).

## Still open for Matt

None of this is decided. All of it is Claude A's reading (7 Dec).

- **Velvet in the shipped Crossroads**: she stands there in every build, saying the road down is closed where Driftwood is not built. The other way is a change to the test build's tag rule (`core/test_build.gd`), so that a cast-drawn person who waits for a test zone does not count as unfinished art; then she can wait in town in the test build only.
- **Where the door sits**: the harbour road's east end, where the road already leaves town. On the world plan Driftwood is south of town and the road bends down to it.
- **Where Velvet stands**, in town and at Driftwood, and that she stays at her light after joining.
- **The fight**: five of Codex's creatures in two groups along the quay, a shooter on the jetty; no rule of its own.
- **The place**: one zone of hamlet, quay, jetty and rock, at 448 x 320 where the world plan has 544 x 352; no breakwater, ferry pier, fish market or harbour master; the lighthouse on the cove's east horn.
- **The lit lighthouse**: a still beam (no turning light, because effects are finite).
- **The lead**: last of all, so after act 1 the tracker says the act is done while the lighthouse may still be dark.
- **The words**: Velvet's three added entries, the keeper's door, the jetty's ladder, the beat and the lead.
- **The art and the sound**: all of it.
