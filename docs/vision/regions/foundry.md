# Cogsworth's foundry: the yard, the pattern shop, the casting floor and the crane bay (first version, 9 Dec 2026)

Act 2's third strand, build order 3 of `docs/story/act2.md`: _The cold foundry_ (`game/data/quests/a2_the_cold_foundry.json`, the tinkerer's second chapter). Once the clock is going the foundry's gate on Workshop Street stands open. Through it the foundry is cold: every machine on the casting floor stands still with a Company shard cell in its boiler, and Clack, shut in the pattern shop since the storm, asks the player to tell the tinkerer. The tinkerer offers the job; back in the foundry the casting floor wakes, then the crane bay behind its iron door, and Clack pays 50 Glint and `foundry_free`. Clack does not join here (he joins at the end of the tinkerer's third chapter, a later strand). It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/foundry.json` by `game/tools/gen_foundry.py`; everything it runs on the game already had.

**Whose design this is.** A line headed "Matt" quotes his words. Everything else is **Claude A's reading (8 Dec)** or, where marked, its builder's (9 Dec): the zone, the way there, the fights, the words and every number below were drafted from the act 2 outline and have not been seen by Matt. They bind nobody until he has played them.

- Matt, 8 Dec: act 2 is "Cogsworth only"; builders may build act 2 strand by strand in the test build from the outline while he reads it (`docs/story/act2.md`).
- Matt, 3 Dec: what a gust costs: "None, just pushback". The vents are that rule.
- Matt, 22 Nov: "Yes, test build first". Matt, 1 Dec: "the game needs to feel like a proper game".
- The outline's row "The cold foundry", its fights ("one camp of two rooms ... the ice caves' `Draught` with a steam look ... Nothing new") and build order 3 (`docs/story/act2.md`, Claude A's reading, 8 Dec).
- The region plan (`cogsworth-plan.md`): the foundry and its yard on the town's south side; `world-and-cast.md`: Clack, of Cogsworth's foundry, who made the railway's signal rockets.

## The place

| Thing | Where (world px) | Why there |
| --- | --- | --- |
| The zone | 368 x 272 | the yard, the pattern shop and the outline's two rooms, about 1.1 x 1.5 screens, not the plan's whole foundry and yard |
| The gate in Cogsworth | `ToFoundry`, 32 x 8 on Workshop Street's south edge at x 344, just short of the stair; drawn flat on the street's south wall, shut iron until it opens, then dark | the plan puts the foundry south of the street; on the street's edge, 11 px south of the line the street is walked along (`routes/cogsworth.txt` walks it at y 206 to 213), and every point of the street is out of the spoil loop's notice (`test_cogsworth.gd`) |
| The yard | 80 x 72 inside the gate | where the player comes down; the door back (`ToCogsworth`) is in its north wall, under the gate's picture |
| The pattern shop | 80 x 64 off the yard's south side, through a 32 px doorway | where Clack stands; walls between it and the floor and the bay |
| The casting floor | 168 x 128 east of the yard, through a 40 px doorway | the first room: a rusher, a shooter and a shield bearer, two moulds in the sand, two steam vents across it |
| The crane bay | 192 x 96 south of the floor, through a 40 px doorway | the second room: a shield bearer, two rushers and an elite, a stack of pig iron, the crane's rails drawn flat along it |
| The bay door | across the bay's doorway | a solid while it is shut; it slides open when the casting floor is cleared |

Every floor is a rectangle on the 8 px grid; every other cell is the foundry's brick, a full wall. The moulds and the pig iron are low (they stop feet and let shots over, as the spoil heap) and give a lee from the steam. `game/test/test_foundry.gd` floods the place from where the player gets up and holds that every room, Clack and the door are walked to once the floor is cleared, and that the bay is not before.

## How it runs

- **The gate opens once _The stopped clock_ is done**, in a build with the foundry. In a build without it the gate stays shut and its picture stays shut iron; a save holding the quest active is put back to not started (`core/quests.gd` `shelve_unbuilt`), and what was freed stays freed.
- **The tinkerer offers _The cold foundry_ once the player has looked through the gate** (`visited:foundry`; Claude A's builder, 9 Dec, and the first open question below). The outline says he offers it once the clock is done; taken literally, the quest starts at the very talk that ends _The stopped clock_ (the same talk starts _The buried bell_) or, failing that, at the one that ends the bell, and nothing a quest file can ask tells that talk from the next one. `routes/cogsworth.txt` holds that after the first the tracker shows the bell, and after the second the lead about the cold foundry, so the offer waits for something the player does in between. Before the gate the tinkerer says "The foundry's next on my list" (`test_cogsworth.gd` holds those words) and sends the player to look; the lead says the same. Through the gate, Clack asks for the tinkerer and the lead points back to him. A player who looks through the gate before finding the bell is offered the foundry at the bell's end, or before, in words that say both.
- **The steps are the outline's**: into the foundry (`enter:foundry`), free its machines (`camp:foundry_rooms`, done at once if already freed), Clack in the pattern shop (`talk:clack`). 50 Glint and `foundry_free`. No `folk:clack`: he stays at his patterns.
- **The rooms**: one camp of two rooms (`data/camps.json` `foundry_rooms`), as the Millrace cutting's: going down in the bay does not bring back the floor. Each room is dug in by the cutting's rule (`world/millrace_slip.gd`, the node `Rooms`): its machines are seen, still, switched off and solid until their waking, the floor 2 s after the tinkerer has asked (so a look through the gate before that is a look at still machines), the bay 2 s after the floor is cleared, when the bay door slides open (a Conditional on `camp_cleared:foundry_casting_floor`). The wait runs again on every load. Codex's creatures unchanged, in the woodland's looks; machines are freed, not killed, as `FreedCreature` plays it for a creature. Every home is more than 100 px from the yard's arrival, from where a downed player gets up and from every spot Clack is talked from, and more than 140 px (a leash) from Clack.
- **The vents**: two of the ice caves' draughts (`world/draught.gd`) down the casting floor's north part from grates in its north wall, 24 px wide and 80 px long (the floor's south strip, 48 px, is out of the steam, so the doorways are joined without a gust; the play driver's fight pilot keeps out of a lane nobody fights in, and a lane the floor's whole height walled it off from the room in the first run of the route), with the hall draught's numbers (calm 2 s, tell 1 s, gust 1 s, 60 px of ground a gust), the second half a cycle after the first. A gust shoves an exposed player south and costs no heart; a mould's lee shelters. The only change to `Draught` is its look: `streak_colour` and `tell_colour`, which the ice caves and the circle leave at their snow. Under reduced motion the streaks stand still, as before.
- **Beats**: "The casting floor is still" when the floor is cleared, "The foundry is quiet" when the bay is.
- **Losing** is the game's own rule: up again in the yard with full hearts, a share of the carried Glint left where you fell, the room's machines back (a cleared room stays cleared).
- **Decorative**: none added. The gate's picture, the grates, the rails and the moulds are things to see; no reward, cost or chore; no effect loops.

## The leads

The second strand's last lead ("The clock's bell is back in the belfry. The tinkerer's foundry is cold, and it is not built yet") is held by `routes/cogsworth.txt`. In a build with the foundry a new lead stands before it and keeps those words at its head: "... and it is not built yet past its casting floor, crane bay and pattern shop. Its gate is open on the south side of Workshop Street". Once the gate is looked through: "The foundry's machines stand still on the casting floor, a Company cell in every boiler. Tell the tinkerer on Workshop Street". After the quest: "The foundry is warm again and Clack is back at his patterns. The Company's fence at the Deep Seam is next, and it is not built yet". Each asks for the foundry in the build and for the quest not started or for the flag it sets, so a fixture that marks every quest done and sets no flag still shows act 1's end.

## How it is checked, and what is not

- `game/test/test_foundry.gd` (15 tests): the zone is in the test build only, under its tag; both scenes are what their plans write; switching the test build off changes nothing a player can reach; a save with the quest active is shelved without the zone; the gate opens only once the clock is done and only with the foundry built, its picture with it, on the street's south edge clear of the walked line, and the doors meet with every arrival 20 px clear of every door; the place is closed and on the grid, every room, Clack and the door walked to, the bay not before its door opens, the shop walled from the rooms; every standing picture sorts by its foot and Props draws nothing; the vents are the ice caves' draughts with the hall's numbers and a steam look, shoving an exposed player and never a heart, a mould's lee sheltering; the rooms are Codex's creatures with the outline's roles, at homes they can stand on, out of notice of the arrivals and of Clack, beyond a leash from him; they stand still until the tinkerer asks and wake one after the other; the quest never starts at the talks that end the clock or the bell, and starts at the bell's end or before once the gate is looked through; the quest from the tinkerer to Clack with its own rewards, Glint once a creature, Clack not joining; the leads; no dash in any word added and no word claiming a sound; and, in the whole game scene, the tag, the beat, the tracker and the save file.
- `game/tools/routes/foundry.txt` plays the strand with real input in the test build from the save `cogsworth.txt` leaves, copied unchanged.
- `test_cogsworth.gd` checks the second strand's last lead with and without the foundry; `test_test_build.gd` lists the zone; `test_menu_model.gd` counts 25 quests.
- **Not checked:** anything by a person's hands or on a pad; whether five hearts are enough for the crane bay with its elite; the fight with gear; whether the steam reads as steam at 1x; touch (the prompt is E or the pad's Y, as everywhere).

## What is stand-in

Everything seen in the foundry: the brick, the yard's setts, the shop's planks, the floor's sand, the bay's plates, the vents' grates and their steam, the moulds, the pig iron, the bay door, the crane's rails and the gate (flat polygons), and Cogsworth's gate on the street. Clack is a stand-in figure with his name over him. The machines are the woodland's looks; they are not drawn as machines. There is no sound of its own.

## Open for Matt

None of this is decided. All of it is Claude A's reading (8 Dec) or its builder's (9 Dec).

1. **When the tinkerer offers the foundry** (the builder's, 9 Dec): once the player has looked through the gate (`visited:foundry`), as built; or at the talk that ends _The stopped clock_, as the outline says, beside the bell, which changes what `routes/cogsworth.txt` expects of the tracker at that talk and at the bell's end. Claude A's call first, then Matt's.
2. **The gate**: on Workshop Street's south side just short of the stair, a door on the street's edge with no building drawn over it.
3. **The place**: one zone of 368 x 272: a yard, a pattern shop, a casting floor of 168 x 128 and a crane bay of 192 x 96, behind an iron door that opens when the floor is cleared.
4. **The machines standing still** until the tinkerer has asked (the eel pond's rule), and Clack, met before the job, asking the player to tell the tinkerer.
5. **The vents**: the hall draught's numbers, two lanes 24 px wide and 80 px long over the floor's north part, half a cycle apart, with the moulds as the lee.
6. **Clack**: met in the pattern shop, pays the reward, stays (he joins in a later strand, outline's open item 1).
7. **The words**: the tinkerer's added lines, Clack's, the two beats and the three leads.
8. **The Glint**: 50, the outline's placeholder; each creature's 3, as everywhere.
9. **The art and the sound**: all of it.
