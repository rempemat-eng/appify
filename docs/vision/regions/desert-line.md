# The workshop and The desert line (first version, 9 Dec 2026)

Act 2's build order 8 of `docs/story/act2.md`, built together: _The workshop_ (`game/data/quests/a2_the_workshop.json`, village) on the burnt lot on Crossroads' halt road, and _The desert line_ (`game/data/quests/a2_the_desert_line.json`, main) on Cogsworth's platform, which ends act 2 with 40 Glint, `act2_done` and a card in act 1's words. No new zone: the workshop's mark and the journeyman are in Crossroads' plan, the train, the stationmaster and Moss in Cogsworth's. Their words are in `game/data/dialogue/desert_line.json`. Everything new is in the test build only, in stand-in art.

**Whose design this is.** A line headed "Matt" quotes his words. Everything else is **Claude A's reading (8 and 9 Dec)**: the outline's rows for the two quests and its End paragraph, drafted by Claude A, and the places, words and positions below, drafted by Claude A's builder. Matt has not seen any of it.

- Matt, 8 Dec: act 2 is "Cogsworth only"; builders may build act 2 strand by strand in the test build from the outline while he reads it.
- Matt, 22 Nov: "Yes, test build first".
- The outline's rows "The workshop" and "The desert line", its End paragraph, build order 8 and its open question 10 (`docs/story/act2.md`, Claude A's reading, 8 Dec).

## Keyed on flags, for now

The Narrows signal (build order 6) and The diggers (build order 7) are built on other branches and do not exist on this one, and the quest validator (`npm run check:quests`) holds every quest a condition names to exist. So both quests start on those quests' reward flags, not their states:

| Quest | Starts | On this branch keyed on | Once the strands meet, may become |
| --- | --- | --- | --- |
| The workshop | `talk:journeyman` | `region_free:cogsworth` (The Narrows signal's reward) | `done: [a2_the_narrows_signal]` |
| The desert line | `talk:moss_cogsworth` | `region_free:cogsworth`, `diggers_held` (The diggers' reward), `zone_built:cogsworth` | `done: [a2_the_narrows_signal, a2_the_diggers]`, `zone_built:cogsworth` |

The journeyman stands in Crossroads on `mover:journeyman` (The Narrows signal's other reward flag); the stationmaster and Moss stand on Cogsworth's platform on `region_free:cogsworth`. The leads ask for the same flags. The integrator can switch any of these to quest states once the three branches are on one; flags work either way, since each quest sets its flag as its reward.

## The workshop

- **The journeyman** (a stand-in figure with his name, not drawn from the cast) stands at the north-east corner of the burnt lot by the halt road (`people` journeyman, 78, 324) once `mover:journeyman` is set, in a build with the halt road's line (`zone_built:millrace_slip`, the way he came down; only the test build has it). That second flag is also what makes Crossroads' corner tag say "test build: unfinished art" while he stands there (`core/test_build.gd` shows_piece): he is a stand-in, not cast.
- **His talk** starts the quest. The lot's Look (`burnt_workshop`) gives way to the workshop's mark (`restore_sites` workshop_site, where the Look stood), which takes 60 Glint (shown once the quest has started, as the training yard's waits for the warden). The restore itself (`restores` workshop) is kept in Cogsworth's plan, not Crossroads': the game adds a test-build zone's restores only in the test build, so a shipped build, where the quest can never start, has no restore that can never be paid (`game/test/story/test_story_model.gd` holds that every restore can be), as Valley Halt's platform is kept in the halt's plan. Paid, the mark goes; showing the journeyman his workshop ends the quest: 0 Glint, `workshop_open`, as the outline says.
- **No new art**: the lot's look when restored remains a separate art task, as the training yard's does. Crossroads' scene was regenerated from its plan by `game/tools/gen_village.py crossroads`; its pictures did not change (only `kit.json`'s input hash).
- **Decorative**: none. The journeyman sells nothing and mends nothing; his last line says only that he has a bench.

## The desert line

- **The train** stands on the line along Cogsworth's platform, where it stopped on the Starfall night: an engine at the west end, headed west, and three carriages short of the buffers, each with a board that says WEST (`desert_train` in the plan; stand-in polygons drawn on the wall north of the platform, under everything that stands on it, as the rails are, so it needs no solid). It is there in every state of act 2, since it has stood there since the storm; its Look (`things` desert_train) says so before the quest and more during it.
- **The stationmaster** (a stand-in) is back on his platform once Cogsworth is free. **Moss**, drawn from the cast, comes up to the platform then too (`moss_cogsworth`, as the halt's is `moss_halt`), and offers the quest once the diggers are held as well.
- **The steps**: the stationmaster (`talk:stationmaster`: the train is the desert line's, bound west; Pendle, the line's brass marshal the tinkerer built, went west with the last train before it; the viaduct over the Rift is down; every crate the Company sent west was labelled for this line), the train (`talk:desert_train`), and Moss (`talk:moss_cogsworth`). 40 Glint and `act2_done`.
- **Pendle** is named, not met (the outline's open question 10 asks Matt whether he should ride in early instead).
- **The end**: the card "The way west", "Here act 2 ends": _Cogsworth is free and its great shard is home. The desert line west is the way on, after the Company's crates and the marshal who went with the last train. The journey there is not built yet. The story goes on when it is._ Then the lead: _Act 2 is done. The desert line west is the way on, and the journey there is not built yet_. Moss stays on the platform for the talk after the act's last, and from the next load after the card (`seen:act2_end`) she is gone from it, as her stall went after act 1's card.

## The leads

In order, before every lead of act 2's earlier strands: the journeyman (once The Narrows signal's flags are set and The workshop is not started: "The tinkerer's journeyman has come down to Crossroads. He is waiting on the burnt lot on the halt road"), then act 2's end (`act2_done`), then Moss ("Cogsworth is free and the diggers are held. Moss is waiting on Cogsworth's platform"). A side quest left over has its say first, as act 1's do. Each asks for flags, so a fixture that marks every quest done and sets no flag still shows act 1's end. **For the integrator**: between `region_free:cogsworth` and `diggers_held` (or the other way round), once the workshop is done, the tracker falls through to The fenced seam's lead ("The Narrows and the diggers are next, and they are not built yet"); the other branches' own leads should stand before it.

## Moss: one or two

Matt's rule (8 Dec, as Claude A reads it) is that exactly one Moss stands anywhere. On this branch the halt's Moss (`data/plans/millrace_slip.json` moss_halt, `{"flags": ["seen:act1_end", "zone_built:foothill_road"]}`) still stands on Valley Halt's platform while Cogsworth's Moss stands on hers: from `region_free:cogsworth` until act 2's card. Hiding the halt's Moss in that window wants her condition to gain `not_flags: ["region_free:cogsworth"]` (and a way back after `seen:act2_end`, which a condition cannot say without a flag of its own), and `game/test/test_foothill_road.gd` asserts her condition word for word; this builder was asked to make only count-only edits to other suites, so it is left to the integrator (below, 5).

## How it is checked, and what is not

- `game/test/test_desert_line.gd`: both quests start on the other strands' flags and not before, the desert line only with the town; a save with it active is shelved without the town; the journeyman stands on the lot in the test build only and the tag says unfinished art while he does; the Look gives way to the mark, which takes 60 Glint and goes; every talk on the lot and on the platform is walked to, and no two on the platform meet; the train is drawn behind the platform with no solid; the stationmaster and Moss come once the town is free and Moss offers nothing until the diggers are held; the quest from Moss to Moss with its own rewards, the card and the lead, and Moss gone after the card; switching the test build off changes nothing; the leads hand on; no dash in any word added and no word claiming a sound; and, in the whole game scene, the tag in Crossroads, the card's banner and the save file.
- `game/tools/routes/desert_line.txt` plays both quests end to end with real input in the test build, from a save with the other strands' flags written in by hand (its header lists them).
- `test_menu_model.gd` counts 27 quests; `test_cogsworth.gd` counts the plan's two new names; `test_millrace_slip.gd` lists the test build's restores as the halt's and the workshop's.
- **Not checked:** anything by a person's hands or on a pad; touch; the two branches' quests themselves.

## What is stand-in

The train, the stationmaster and the journeyman (flat polygons and named figures). Moss is the cast's. The workshop has no restored look. No sound of its own.

## Open for Matt

All of it is Claude A's reading (8 and 9 Dec).

1. **The ending**: `act2_done` on Cogsworth's platform, west to the Sunstone basin, Pendle named but not met; or Pendle riding in early on the desert line (`world-and-cast.md`'s fallback; the outline's open question 10).
2. **The train** standing at Cogsworth's platform since the Starfall night, in every state of act 2, rather than appearing only for the last strand.
3. **The workshop**: the journeyman as its keeper, at 60 Glint, with no restored look yet and nothing sold there; whether it should open a shop (act 2's gear tiers are sold by the tinkerer, the burner and the woodcutter in the outline).
4. **The words**: Moss's eight lines, the stationmaster's five, the train's three, the journeyman's six, the mark's three, the card and the three leads.
5. **One Moss**: hide the halt's Moss while Cogsworth's stands (a change to `millrace_slip.json` and `test_foothill_road.gd`), or let Moss stand on both platforms in that window.
6. **The Glint**: 40 for the desert line and 60 for the workshop, the outline's placeholders.
