# The Towpath and The Narrows signal (first version, 9 Dec 2026)

Act 2's sixth strand, build order 6 of `docs/story/act2.md`: the zone `towpath` and _The Narrows signal_ (`game/data/quests/a2_the_narrows_signal.json`, the tinkerer's third chapter). Once the Deep Seam's shard is in the lantern the tinkerer says Clack wants to fire a signal rocket off the Narrows lookout again, as he did every evening before the storm, and unbars Cogsworth's east gate. Out on the riverside quay Clack will not fire under the crows on the tipple yard. The player frees the yard, checks the rail on Clack's signal post, and Clack fires his first rocket since the storm and joins: 40 Glint, `folk:clack`, `mover:journeyman` and `region_free:cogsworth`. It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/towpath.json` by `game/tools/gen_towpath.py`; everything it runs on the game already had.

**Whose design this is.** A line headed "Matt" quotes his words. Everything else is **Claude A's reading (8 Dec)** or, where marked, its builder's (9 Dec): the place, the way there, the fight, the words and every number below were drafted from the act 2 outline and have not been seen by Matt. They bind nobody until he has played them.

- Matt, 8 Dec: act 2 is "Cogsworth only"; builders may build act 2 strand by strand in the test build from the outline while he reads it (`docs/story/act2.md`).
- Matt, 9 Dec: "dont ask me for Oks on things right now. just build and i'll review once the game is pretty far along" (`decisions-2026-12-01.md`).
- Matt, 22 Nov: "Yes, test build first". Matt, 1 Dec: "the game needs to feel like a proper game".
- The outline's row "The Narrows signal", its fight ("two shooters (the Narrows' crows gone wild), a rusher and the Starfall's elite on the rim. Nothing new") and build order 6 (`docs/story/act2.md`, Claude A's reading, 8 Dec).
- The region plan (`art/regions/cogsworth.json`, `cogsworth-plan.md`): the Towpath leaves the east gate on the riverside quay; the screens `cog_foot` and `gorge_head`; the camp `gorge_head` with its roles and cover; the tram tipple and the Narrows lookout. `world-and-cast.md`: Clack made the railway's signal rockets.

## The place

| Thing | Where (world px) | Why there |
| --- | --- | --- |
| The zone | 448 x 280 | the quay, the towpath, the yard, the lookout and the bridge's near span, about 1.4 x 1.6 screens, not the plan's whole route to the Lull belt |
| The east gate in Cogsworth | a room of its own, 40 x 48, past the stair at Workshop Street's east end; `ToTowpath`, 8 x 48 at the box's east edge; an iron leaf with bars across it (a solid and a flat picture while it is shut) and two posts on the walls either side; a Look beside it says why it is barred | the plan's east gate; the street still ends at the stair (`test_cogsworth.gd`), and the gate's room and its arrival are out of the spoil loop's notice |
| The riverside quay | 96 x 56 inside the gate, the door back on its west edge under the gate's arch | where the player comes out; Clack waits here while the yard is wild |
| The towpath | 288 x 40 east along the Cog's north bank | the way to the lookout; every point of it out of the yard's notice; the lock-keeper's bench on its north edge |
| The stair | 40 x 48 up from the towpath to the yard | the plan's rule: a stair on a north-south leg, 34 px or wider, the upper tier north; its top wakes the yard |
| The tipple yard | 256 x 96 above the towpath, the Narrows at its east edge | the camp `gorge_head`: the tram tipple at its north-west corner (a picture covering only wall), the tipple's spoil, a fallen viaduct stone and boulders off the rim as cover (low: they stop feet and let shots over) |
| The lookout | 32 x 56 at the towpath's east end, over the gorge | Clack's signal post: an iron post, its rail pointing up the Narrows, the rocket standing on it until it is fired. Walls between it and the yard |
| The Cog foot bridge | 32 x 32 off the towpath's south side | its near span only; the far span is down in the river (a Look) |

Every floor is a rectangle on the 8 px grid. The Cog along the south and the Narrows down the east are low (they stop feet and let shots over, as the Foothill Road's eel pond); every other cell is the coal hills, a full wall. `game/test/test_towpath.gd` floods the place from where the player gets up and holds that every room, Clack (on the quay, then at his post), the post, the bridge and the door are walked to.

## How it runs

- **The tinkerer offers it** once _The fenced seam_ is done, in a build with the Towpath. That quest ends at the lantern in Crossroads, not at him, so his next talk is the offer; there is nothing to tell apart (unlike the foundry's offer). His offer unbars the east gate: the leaf and its solid go and the door opens (`started`, and `zone_built:towpath` for the door). In a build without the Towpath the gate stays shut and a save holding the quest active is put back to not started (`core/quests.gd` `shelve_unbuilt`); what was freed stays freed.
- **The steps are the outline's**: free the tipple yard (`camp:gorge_head`, done at once if already freed); Clack's signal post (`talk:signal_post`, verb Check: the rail is true); Clack (`talk:clack`): he fires the rocket in words and joins. 40 Glint, `folk:clack`, `mover:journeyman`, `region_free:cogsworth`, the reward flags act 1's joinings use (`a1_the_road_west`: `folk:iona`, `mover:drover_niece`, `region_free:brackens`). As with Iona, nothing moves: Clack stays at his post and says he will follow to Crossroads, and the journeyman's move is the workshop's strand (build order 8). The tinkerer says the lad is packing, no more.
- **Clack** stands on the quay while the quest is on its first step (`started`, `not_past` the yard), and at his post once the yard is freed (`past` the yard), where he stays. He is a stand-in figure with his name over him, as in the foundry.
- **The yard**: one plain camp (`world/camp.gd`), as Cogsworth's spoil loop: two shooters, a rusher and the elite on the rim, Codex's creatures unchanged in the woodland's looks, freed, not killed. Every home is more than 100 px from every point of the quay, the towpath, the lookout and the bridge and from every arrival, and more than 140 px (a leash) from Clack on the quay; the stair's top wakes it.
- **The rocket** stands on the post's rail until Clack has fired it (`folk:clack`), then the rail is empty. Nothing moves on screen: no effect is added.
- **Beat**: "The tipple yard is quiet" ("The splinters drop out of the crows and they settle on the tipple's rail. Clack sets off for the lookout").
- **Losing** is the game's own rule: up again on the quay with full hearts, a share of the carried Glint left where you fell, the yard back whole unless freed.
- **Decorative**: the bridge's Look, the gate's Look, the tipple, the bench and the cover are things to see; no reward, cost or chore; no effect loops.

## The leads

The Deep Seam's last lead ("Cogsworth's great shard is home in the lantern ... The Narrows and the diggers are next, and they are not built yet") is held by `routes/deep_seam.txt`. In a build with the Towpath a new lead stands before it and keeps those words at its head: "... and they are not built yet past the towpath to the Narrows lookout. The tinkerer on Workshop Street has news of Clack". It asks for what the quest's start asks for and for the quest not started, so a fixture that marks every quest done still shows act 1's end (and `test_deep_seam.gd`, whose fixture marks this quest done, still sees the seam's own lead). After the quest: "Clack has joined, and the tinkerer's journeyman is packing for Crossroads. The diggers and the workshop are next, and they are not built yet", on `folk:clack`.

## How it is checked, and what is not

- `game/test/test_towpath.gd` (15 tests): the zone is in the test build only, under its tag; both scenes are what their plans write; switching the test build off changes nothing a player can reach; a save with the quest active is shelved without the Towpath; the east gate is shut, its leaf a solid, until the quest starts and only opens with the Towpath built, the street still ends at the stair, the gate is out of the loop's notice, and the doors meet with every arrival 20 px clear of every door; the place is closed and on the grid, every room, the things, Clack in each place and the door walked to; the water low, the hills full walls, the blocks low; every standing picture sorts by its foot, Props draws nothing, the tipple covers no walked ground, the rocket goes once Clack has fired it; the yard's creatures in the outline's roles, at homes they can stand on, out of notice of the quay, the towpath, the lookout, the bridge and the arrivals, beyond a leash from Clack, the elite nearest the rim, woken at the stair's top; the tinkerer offers it only after the seam and with the Towpath; the quest from the tinkerer to Clack's rocket with its own rewards, Glint once a creature, Clack staying at his post; a freed yard stays freed; the leads; no dash in any word added and no word claiming a sound; and, in the whole game scene, the tag, the beat, the tracker and the save file.
- `game/tools/routes/towpath.txt` plays the strand with real input in the test build from the save `routes/deep_seam.txt` leaves, the yard with the driver's own pilot.
- `test_test_build.gd` lists the zone; `test_menu_model.gd` counts 26 quests.
- **Not checked:** anything by a person's hands or on a pad; whether five hearts are enough for the yard with its elite; the fight with gear; touch.

## When the foundry lands (#581)

The foundry is built on another branch, and its Clack stands in the pattern shop with no condition. The towpath's Clack and the foundry's share the speaker `clack`, so once both are in one build: the foundry's Clack should stand in his shop only until The Narrows signal starts (or a talk with him there would answer this quest's step `clack`), and this file's Clack lines, at priority 20, sit above the foundry's 10 as they should. The tinkerer's lines here are at priority 40, above the seam's 30 and the foundry's 20.

## What is stand-in

Everything seen: the hills, the Cog and its ripples, the Narrows and its white water, the town wall and the gate's arch, the quay's setts, the towpath, the stair, the yard's spoil, the lookout's and the bridge's planks, the tipple, the cover, the bench, the signal post and its rocket (flat polygons), and Cogsworth's east gate. Clack is a stand-in figure with his name over him. The creatures are the woodland's looks; the crows are not drawn as crows. There is no sound of its own.

## Open for Matt

None of this is decided. All of it is Claude A's reading (8 Dec) or its builder's (9 Dec).

1. **The way there**: Cogsworth's east gate past the stair, unbarred by the tinkerer when he offers the quest.
2. **The place**: one zone of 448 x 280: the quay, the towpath, the stair, the tipple yard, the lookout over the Narrows and the Cog foot bridge's near span.
3. **Clack**: waiting on the quay while the yard is wild, then at his post, where he stays after joining and says he will follow to Crossroads.
4. **The signal**: a green rocket for all's well, fired in words; the rail empty afterwards, and nothing in the sky.
5. **The journeyman**: `mover:journeyman` is set and nobody moves yet; the tinkerer says the lad is packing for Crossroads (the workshop's strand, build order 8).
6. **The words**: the tinkerer's 7 lines, Clack's 10, the post, the bridge, the gate, the beat and the two leads.
7. **The Glint**: 40, the outline's placeholder; each creature's 3, as everywhere.
8. **The art and the sound**: all of it. The stand-in figures' collision post (5 texels, as Cogsworth's and the foundry's) is the same open fault the foundry's page lists.
