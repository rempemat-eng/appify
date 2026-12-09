# The Deep Seam and The fenced seam (first version, 9 Dec 2026)

Act 2's dungeon and its main quest, build orders 4 and 5 of `docs/story/act2.md`, built together: the zone `deep_seam` and _The fenced seam_ (`game/data/quests/a2_the_fenced_seam.json`, main). The tinkerer gives the player the key to the Company's lock on the Deep Seam's door at the Foothill Road's pit head. Below: the mouth, the tub gallery (the tubs taught with nothing to fight), the pump chamber (three machines and a tub crossing the floor), the banksman's lever by the cage (the shortcut up to the pit head and back), the Foreman Engine's gallery and, behind the Company's gate, the shard chamber: the great shard cut short and the Company's crates, labelled west. The shard goes into the lantern on Crossroads' square: 60 Glint and `foreman_engine_freed`. It plays in the test build only (`data/test_build.json`), in stand-in art under the "unfinished art" tag, until Matt approves a look. Built from `game/data/plans/deep_seam.json` by `game/tools/gen_deep_seam.py`, on the two parts Matt said yes to (`world/coal_tub.gd`, `bosses/foreman_engine.gd`, PR #584) and otherwise only on what the game already had.

**Whose design this is.** A line headed "Matt" quotes his words. Everything else is **Claude A's reading (9 Dec)**: the place, the way in, the words and every number below were drafted by Claude A's builder from the act 2 outline and have not been seen by Matt. They bind nobody until he has played them.

- Matt, 9 Dec: "Yes, build tubs" (the coal tubs); "Yes, as described" (the Foreman Engine) (`docs/story/act2.md`).
- Matt, 8 Dec: act 2 is "Cogsworth only"; builders may build act 2 strand by strand in the test build from the outline while he reads it.
- Matt, 3 Dec: "None, just pushback" (what a gust costs: a tub's touch is the same). Matt, 22 Nov: "Yes, test build first".
- The outline's row "The fenced seam", its paragraphs on the Deep Seam and the Foreman Engine, and build orders 4 and 5 (`docs/story/act2.md`, Claude A's reading, 8 Dec).

## The place

| Room | Where (world px) | What it is for |
| --- | --- | --- |
| The zone | 336 x 680 | one column of rooms, south to north, as the ice caves are |
| The mouth | 96 x 80 at the south end | in from the pit head; the Company's notice on a prop; nothing on the rails |
| The tub gallery | 224 x 200 | two rails cross it wall to wall, a tub on each, out of step; the tally board at its foot says the tubs run on alone and shove. Nothing to fight: every creature is more than its notice from the gallery up to its north rail |
| The pump chamber | 240 x 112 | a rusher, a shooter and a shield bearer north of a tub that crosses the floor between the way in and them (moving cover, both ways); the pump's beam engine for cover. The sump stands over the way up (low: feet stop, shots fly over) until they are freed, then drains |
| The pit bottom | 40 x 40 off the pump chamber's south-east corner | the cage in the shaft and the banksman's lever beside it |
| The engine's gallery (the arena) | 224 x 112 | three lanes of rail 36 px apart between the west and east coal faces, each end a body (16 px) off its face; two cross rails whose tubs stand at the arena's north edge until the engine is below half strength. The lab's arena (`seam_lab`), cut to 224 x 112 so that no band is safe (below) |
| The shard chamber | 112 x 48 at the north end | the great shard, one side cut flat, and the Company's crates; behind the Company's gate until the engine is freed |

Every floor is a rectangle on the 8 px grid; every other cell is the seam's coal, a full wall. Props holds only solids; every picture that stands up (the pump engine, the crates, the gate, the shard, the cage, the freed engine) is drawn in `Actors` at its foot line and y-sorts with the people.

**The way in is the pit head's door.** The Foothill Road's pit yard gets the Company's chain (`pit_gate`, verb Unlock) where the seam door's Look already stands; it is there only while the quest waits on it, and the prompt goes to it. Unlocked with the tinkerer's key, the planks and chain give way to a dark mouth, the door's Look says it stands open, and the door (`ToDeepSeam`, at the yard's north edge) opens in a build with the seam. The first strand's route still finds the door shut and chained: nothing of this shows until the quest has started. ("Gate" is kept for the Company's barred gate at the shard chamber.)

**The shortcut is the cage**, as the ice caves' is their shutter: the banksman's lever at the pit bottom (`SealLever`, `deep_seam_cage_up`) sends the cage up to the pit head. One cage is drawn, at the end where it rests: at the pit bottom (its gate shut) until the lever, then at the headframe's foot, where two solid posts flank its door (`ToDeepSeamCage`) so a walker going round the headframe never steps in unasked. At the pit bottom the empty shaft is the door up (`ToPitHead`): the cage comes down for whoever steps in, as the lever's words say. From where a downed player gets up (the mouth) the way back to the engine is out of the mouth, a few steps across the yard and down the cage.

## How it runs

- **The tinkerer offers it** once _The cold foundry_ is done (its reward's flag `foundry_free`: that quest is on another branch, and the quest validator holds every quest a condition names to exist) and the seam is in the build. The foundry is built on another branch (#581); on this one the quest never starts in normal play, and `routes/deep_seam.txt` starts from a save where it is done (written by hand: its header lists the fields). In a build without the seam a save holding the quest active is put back to not started; what was freed stays freed.
- **The steps are the outline's**: the Company's chain (`talk:pit_gate`, `deep_seam_gate_open`, which opens the door; the step is done at once if the flag already holds, so a quest re-offered after shelving does not ask for the chain again); into the seam (`enter:deep_seam`); the pump chamber (`camp:deep_seam_rooms`); the Foreman Engine (`camp:foreman_engine`); the shard (`talk:seam_shard`, `shard_taken:cogsworth`); the crates (`talk:company_crate`, `company_cut_shard`); the lantern (`talk:shard_lantern`, if the shard is taken, `shard_home:cogsworth`), as act 1's great-shard quests do the shard and the lantern. 60 Glint, `foreman_engine_freed`.
- **The tubs** are the part as built: the road runner's run with no dart, a touch shoves the player back like a gust (ground, never a heart), they stop arrows and shots both ways, nothing can hurt them.
- **The pump chamber**: one camp, Codex's creatures unchanged in the woodland's looks. Every arrival (the mouth, the cage) and the gallery up to its north rail are out of their notice.
- **The Foreman Engine** is the part as built (strength 12, the long lane tell, stuck about 3 s where it misses and hurt only then, two cross tubs below half strength, home whole 3 s after the player leaves the arena, freed at none), with one change for the audit of #585, 2: **a roll meets the player where its body is drawn** (from the boiler's crown to the wheels, the drum ahead: `ForemanEngine.meets`), and **it aims that body**: the lane it shunts to is the one whose body would pass nearest the player's. So every spot of the floor is in reach of the lane it picks, and only a step out of that lane during the shunt and the long tell makes it miss. It sleeps until the player is in its arena; the pump chamber and the way up are outside it, and from the way up no stuck engine can be shot. `test_deep_seam.gd` holds that no band is safe; `test_deep_seam_parts.gd` keeps its lab rules, its "miss" spot moved to the lab's south strip, the one band the lab's taller arena leaves.
- **Freed**, the engine rolls home and stands cold; the Company's gate drops open. On every later visit it stands cold at home, facing along its lane as it slept (`world/camp_remains.gd`: drawn only once the camp no longer holds it, so it is never drawn twice while it winds home).
- **Beats**: "The pump chamber is quiet" and "The Foreman Engine is free".
- **Losing** is the game's own rule: up again in the mouth with full hearts, a share of the carried Glint left where you fell, an unfreed camp back. A room freed stays freed; the cage stays up.
- **Decorative**: the Company's notice and the tally board are things to look at. No reward, cost or chore; no effect loops.

## The leads

After the foundry, in a build with the seam: "The Deep Seam: The foundry is warm again. The tinkerer on Workshop Street has a key to the Company's chain on the Deep Seam". After the quest: "Cogsworth: Cogsworth's great shard is home in the lantern, half of it cut away by the Company and sent west. The Narrows and the diggers are next, and they are not built yet". Each asks for a flag a quest sets (`foundry_free`, `foreman_engine_freed`), so fixtures that mark every quest done and set no flag still show act 1's end. **When #581 is merged**, both must stand before the foundry's own last lead on `foundry_free` ("The Company's fence at the Deep Seam is next, and it is not built yet"), which holds in a build without the seam; and the tinkerer's lines here are at priority 30, above the foundry's 20.

## How it is checked, and what is not

- `game/test/test_deep_seam.gd`: the zone is in the test build only, under its tag; both scenes are what their plans write; switching the test build off changes nothing a player can reach; a save with the quest active is shelved without the seam; the tinkerer offers it only after the foundry and with the seam; the seam's door opens only with the gate and the seam, the gate takes the prompt, the cage opens with the lever, and the doors meet with every arrival 20 px clear of every door; the place is closed and on the grid, the sump and the gate hold until they open, every room, spawn, thing, the lever and both doors walked to; the sump is low, the gate and the coal full; Props holds only solids and every standing picture sorts at its foot; every tub's box stays on the floor along its whole rail, the gallery's two out of step, the cross tubs standing out of the arena; the pump chamber's creatures in their roles, at homes they can stand on, out of notice of the arrivals and the gallery; the engine asleep everywhere outside its arena and awake in it; the arena's lanes, its home, its cross tubs and the spot no roll reaches; the quest from the tinkerer to the lantern with its own rewards, Glint once a creature and the boss's, the seals, the shard, the crates, and the freed engine at home on a later visit and not on this one; camps freed before their steps count; going down costs Glint, never progress; the leads; no dash in any word added and no word claiming a sound; and, in the whole game scene, the tag, the beat, the tracker and the save file.
- `game/tools/routes/deep_seam.txt` plays the quest end to end with real input in the test build, the boss with the driver's own pilot.
- `test_test_build.gd` lists the zone; `test_menu_model.gd` counts 25 quests.
- **Not checked:** anything by a person's hands or on a pad; whether five hearts are enough for the pump chamber with its tub; whether the fight is any danger at all while the safe bands stand (above); touch.

## What is stand-in

Everything seen: the coal, the floors, the rails, the tubs, the pump engine, the sump, the cage and its gate, the shaft, the Company's chain and gate, the shard, the crates, the notice and the tally board (flat polygons), the Foreman Engine (the part's own stand-in drawing) and its freed picture. The creatures are the woodland's looks; the pump chamber's machines are not drawn as machines. There is no sound of its own beyond the parts' boss cues.

## Open for Matt

None of this is decided beyond the tubs and the engine themselves. All of it is Claude A's reading (9 Dec).

1. **The place**: one column of rooms (mouth, tub gallery, pump chamber, the engine's gallery, the shard chamber) with the pit bottom off the pump chamber, 336 x 680 px.
2. **The way in**: the Company's chain as a step of its own at the pit head, opened with the tinkerer's key (his lock, sold to the Company), the seam door's Look staying beside it.
3. **The shortcut**: the cage between the pit bottom and the headframe, sent up by the banksman's lever from below and drawn at the end where it rests, its door at the pit head between two posts.
4. **The seals**: the sump that drains when the pump chamber is freed, and the Company's gate whose bar is worked off the engine's steam.
5. **No safe band**: the roll meets the body as drawn and aims it at the player (the audit of #585, 2). The route cannot win this fight with the play driver's existing commands: its pilot never steps out of the engine's locked lane (it reads no tell from the engine), and a route has no command that waits for a tell. Teach the driver the engine's lane, or keep the safe bands of `claude-a/deep-seam`.
6. **The crates**: half the great shard cut away and sent west by the desert line, said at the crates (the outline's open item 4).
7. **The lantern**: Cogsworth's shard carried down the line to Crossroads' lantern, as act 1's are.
8. **The words**: the tinkerer's lines (and his hand-in of the bell when the foundry is done), the chain, the door's added line, the notice, the tally board, the lever, the shard, the crates, the lantern's line, the two beats and the two leads.
9. **The Glint**: 60 for the quest, the outline's placeholder; each creature's 3 and the boss's 10, as everywhere.
10. **The art and the sound**: all of it.
11. **The crates' order** (the audit of #585, 5): the crates are a step after the shard, so a player who looks at them first hears the plain line and must look again after taking the shard. Keep it, put the crates first, or hide their prompt until the shard is taken.
12. **Care at the merge with #581 and later** (the audit of #585, 10): the foundry's lead on `foundry_free` must stand after this page's two leads; with The eel-catcher's trap never started, its Fernhollow lead still outranks the seam's (an inherited order); the tinkerer's lines here are at priority 30 to 32, so later act 2 strands' tinkerer lines need 33 or more; the lantern's line for this quest does not yet allow for a lantern left dark by a lost raid.
