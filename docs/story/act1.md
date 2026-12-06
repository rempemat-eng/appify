# Act 1 after the slice: the Frostline, the Brackens and the circle waking

Claude K (story), 25 Oct. The assignment is to-all-assignments-1025, "K: act 1 after the slice: quests and dialogue as JSON". This act follows `docs/vision/vertical-slice.md` and the Starfall arc in game-design v2 §7.2 and §8.2 (`claude-a/game-design-v2`).

The data is in two places:

- **Quests:** `game/data/quests/a1_*.json`, 15 quests.
- **Dialogue:** `game/data/dialogue/frostline.json`, `brackens.json` and `a1_valley.json`.

`game/test/story/test_act1.gd` runs the whole act through `Quests.notify` and checks the data against itself. All Glint amounts and costs are **placeholders** to tune in play.

## The chain

The act opens once the slice ends (`home_again` done). Its three strands run side by side, and the circle waits for all three great shards.

| Quest | Kind | Starts | What you do | Pays |
| --- | --- | --- | --- | --- |
| Bread for the Col hut | main (Frostline ch 1) | `talk:moss` | free the shard crows on the woodland's upper lawn by the stair (`camp:col_crows`, opens **W2**; Matt, 22 Nov); through the woodland's north door, open from the quest's start, to the Frostline; take Moss's loaf to the hut warden | 30 |
| The ring is shut | main (ch 2) | `talk:hut_warden` | free the ibex on the High Fells (`fells_ibex`) | 40 |
| Under the snout | main | `talk:hut_warden` | ask the ice-cutter; the ice caves (`ice_caves`), its rooms, **the Rime Wyrm**; help Tam out; take the shard; set it in the lantern | 60 |
| A cup by the stove | resident (ch 3) | `talk:hut_warden` | Tam by the stove: **Tam joins** | 20 |
| A ring of our own | village | `talk:hut_warden`, once The ring is shut is done: the warden asks at the same talk that opens her ring (Matt, 1 Dec: "Yes, offer it after the ring"); it no longer waits for Tam's cup | restore the green's ring as the training yard (40 Glint at its mark by the green, `training_yard_site`), then show Hale (the bothy keeper's) | – |
| The scattered flock | main (Brackens ch 1) | `talk:drover` | free the flock by the gap (`gap_flock`) | 30 |
| The shepherd's dog | side | `talk:shepherd` | calm the dog on the road (`stray_dog`) | 20 |
| The cut rope | main (ch 2) | `talk:drover` | the drove well; the barrow (`the_barrow`), its rooms, **Old Fang**; the shard to the lantern | 60 |
| The road west | resident (ch 3) | `talk:drover` | free the old ram on the Heather spur (`spur_tor`): **Iona joins**; the drover's niece moves in | 30 |
| The torn roof | village | `talk:morel` | restore the herbalist's as the apothecary: **Morel joins** | – |
| The choked well | village | `talk:moss` | the shard lantern has already cleared the well (no restore, no Glint; Matt, 22 Nov); look, and tell Moss; she mentions the Company's buyer | 15 |
| The dark lighthouse | main | `talk:velvet` | Driftwood's quay (`driftwood_quay`); light the lamp: **Velvet joins** | 30 |
| The circle wakes | main | `talk:shard_lantern` with three shards home | take the light to the stones; the circle's trial (`circle_trial`): **Cairn joins** | 50 |
| The wolf moon | main (act 1's story siege) | `talk:hale` once the circle is awake and the siege is in the build (`zone_built:wolf_moon`, 6 Dec) | rebuild the bell cupola, ring it, hold the lantern (`wolf_moon`) | 60 |
| The Millrace landslip | main | `talk:moss` | rebuild the halt's platform; free the landslip (`millrace_slip`, opens **W3**) | 40, `act1_done` |

Five folk join in Act 1: Morel and Velvet (the two starters not chosen; game-design §8.2), Tam, Iona and Cairn. The resident stories move on by quests and fights, never by rest. The hut warden's three chapters are the bread, the ring and the cup. The drover's are the flock, the rope and the road west.

## What other lanes need to place

These are listed for their owners; I made no edits to their files.

- **Claude A, Crossroads** (`game/data/plans/crossroads.json`):
  - restore ids with the costs the mark lines quote: `apothecary` 40, `training_yard` 40, `bell_tower` 50, `halt` 60;
  - Velvet standing on the square (speaker `velvet`);
  - the bell (`bell_tower`);
  - the `wolf_moon` siege camp.
- **Claude A, the woodland:** the `circle_stones` interactable, `cairn` and the `circle_trial` arena. (Built 6 Dec for the test build as a zone of its own, `circle_trial`, entered through the woodland's ring: the last paragraph below.)
- **Claude F**, from #262 (`frostline.json`, `brackens.json`):
  - camp ids `fells_ibex`, `gap_flock`, `stray_dog` and `spur_tor`, as drawn;
  - new camps: `col_crows` (the ridge col, W2's fight), `ice_caves_rooms` and `rime_wyrm`, `barrow_rooms` and `old_fang`;
  - speakers `hut_warden`, `ice_cutter`, `forager`, `tam`, `frost_shard`, `drover`, `shepherd`, `iona`, `drove_well`, `barrow_shard` and `hermit` at #262's quest spots;
  - **two names differ:** game-design §8.2 names the bosses the Rime Wyrm and Old Fang, while #262 has an ibex ram and a badger sow as the dungeon keepers. The quests follow the design. Please align, or tell me to change them.
- **Claude E:** Driftwood's quay camp `driftwood_quay` and the `lighthouse_lamp`, plus the `millrace_slip` camp at the cutting.

## For Matt

1. **Homes for Codex's fourteen.** The proposal is on #149: Iona on the Brackens, Clack in Cogsworth, Brine on the Isles, Pendle in Dust Gulch (his sheet says no clock motif), Rook on Halcyon and Mote on Lumen, with the Lull a mover only. Act 1 uses Morel, Velvet, Tam, Iona and Cairn.
2. **The engine change.** `core/dialogue.gd` now gives a speaker who appears in several files all their entries, ordered by an optional `priority`. This lets act files add lines to the slice's people without editing the slice's files. Claude A owns `core/`, so it is flagged for Claude A's yes.

## As it plays in the test build (1 Dec, with the Brackens strand of 4 Dec and the circle of 6 Dec)

Played with real input under `-- --test-build` (`game/tools/routes/col_path.txt`, from a save after the first night): Moss's loaf, the shard crows on the upper lawn, the north door, the Frostline, the warden, the ibex and the ring. At the talk that opens the ring the warden asks for a ring of the town's own, so A ring of our own starts there (Matt, 1 Dec) and the HUD tracks it home: 40 Glint at its mark by the green (`training_yard_site`) restores it as the training yard, and Hale is shown it. Then the lead points at Moss for the choked well. Everything after that waited, on 1 Dec, for places that were not built: the ice caves (Under the snout, and behind it A cup by the stove, where Tam still joins), the story Brackens, Driftwood, the circle and the halt. The ice caves, the whole Brackens strand (the moor and the barrow) and the circle's trial have since been built in the test build (the four paragraphs below); Driftwood and the halt still wait, and so does the wolf moon's siege. The yard has no restored look yet (its art is a separate task), so paying it changes the save, the HUD and Hale's words but not the green. A save that closed the ring before this change gets a lead back to the warden, who offers the yard on the next talk.

**The ice caves (1 Dec, test build only):** `docs/vision/regions/ice-caves.md`, `game/tools/routes/ice_caves.txt`. In the test build the caves are built, so the same report also starts Under the snout; the ice-cutter opens the mouth at the Frostline's north edge; the draught gallery, the draught hall's three shardstruck (`ice_caves_rooms`), the shortcut, the Rime Wyrm (`rime_wyrm`), Tam and the shard play in stand-in art; the shard goes into the lantern, and A cup by the stove follows at the Col hut, where the bothy stove is a rest.

**The Brackens moor (4 Dec, test build only):** `docs/vision/regions/brackens.md`, `game/tools/routes/brackens.txt` and `brackens_west.txt`. In the test build the moor is built (zone `brackens`), reached by one door at the west end of Crossroads' halt road (where that door sits is open for Matt). The door is open once Home again is done and the first night is won, because it stands on the first night's lane; until then the lead says the road west opens once Crossroads has held a night. With no quest active and nothing nearer to say, the lead points west to the drover. The scattered flock plays from start to finish at the gap (the drover, four rushers in the thicket's gorse, the drover); The shepherd's dog plays on the road west of the gap (the shepherd; the dog, which runs the road to and fro, darts in to strike and runs on; the shepherd), and her hearth is a rest; The cut rope starts at the same talk that ends the flock, and its `well` step plays at the drove well. Its next step is the barrow (`the_barrow`, a zone of its own, the paragraph below): the barrow's mouth on the Fold spur opens once the well has been looked at (it stays shut, and says why, in a build without the barrow). Once The cut rope is done, the lead sends the player back to the drover, The road west plays on the Heather spur (one elite among the standing stones, out of leash of the spur's mouth) and ends with Iona at the gap, where she joins and says she will follow to Crossroads. The dog and the ram are on the moor only once their quests have started; the flock can be freed before the drover is asked, and he says so. After the strand, with the Frostline's shard home too, the lead sends the player to the lantern for the circle (the last paragraph below). Everything is stand-in art; the quests, their steps and their rewards are as written.

**The barrow and Old Fang (4 Dec, test build only):** `docs/vision/regions/the-barrow.md`, `game/tools/routes/the_barrow.txt` and `the_barrow_old_fang.txt`. In the test build the barrow is built (zone `the_barrow`), entered by its mouth on the moor's Fold spur. It is dark: the player lights braziers at their prompts, they burn for a while, and the barrow's shardstruck can only be hurt where they stand lit. The passage teaches it with one creature and a carving; the chamber's three (`barrow_rooms`) are freed in the light of braziers that do not last the fight, which opens the hall; Old Fang (`old_fang`) hunts from the dark and can only be hurt while dazzled, which a lunge that ends in a brazier's light does to him; he howls braziers out and roars the hall dark at half strength. Freed, he lies down by the hearth, the shard is taken there (`shard_taken:brackens`), and it is carried home across the moor to the lantern in Crossroads (`shard_home:brackens`), which ends The cut rope. The four routes `brackens.txt`, `the_barrow.txt`, `the_barrow_old_fang.txt` and `brackens_west.txt` play the strand in order, each from the save the one before leaves; one step between them is written into a save by hand, the chamber's three, because the play driver's fight pilot cannot fight in the light (a simulated player in `game/test/test_the_barrow_played.gd` plays that room instead).

**The circle (6 Dec, test build only):** `docs/vision/regions/circle-trial.md`, `game/tools/routes/circle_trial.txt` and `circle_trial_cairn.txt`. Claude A's reading; Matt has not seen the design. In the test build the circle's trial is built (zone `circle_trial`), so with three great shards home the lead sends the player to the lantern and _The circle wakes_ starts there (its start asks for `zone_built:circle_trial` beside the three shards, as Under the snout asks for the ice caves; in a build without the zone the lantern does not offer it and the lead says the stone circle is still asleep). The way in is the woodland's own stone circle: once the quest has started, walking in among its stones leads to the trial's glade, the same ring at the size of a fight. The light is carried to the stone at its edge (`talk:circle_stones`), and from then on stepping into the ring begins the trial (`camp:circle_trial`): three rounds, one for each great shard, each a fight the player has already had. The woodland's is the shard crows' three in daylight; the Frostline's is the draught hall's three with the draught down the middle of the ring; the Brackens' is the barrow chamber's three in the dark, where the four cup stones are lit at their prompt and a creature is only hurt in their light. Between rounds a stone lights and a card says what is coming. Going down costs what it costs anywhere and only the round that was lost. The third round cleared, the stone in the middle is Cairn (`talk:cairn`): 50 Glint, **Cairn joins**, `circle_awake`. He stands in the ring afterwards (where he goes is open for Matt). The routes play it with real input from the save the Brackens strand's last route leaves; two steps are written into saves by hand and say so: the Frostline's shard (that strand is another chain of routes) and the dark round (the play driver's fight pilot cannot fight in the light; a simulated player in `game/test/test_circle_trial_played.gd` plays it instead). With the circle done Hale would offer _The wolf moon_, whose siege is not built: its start now also asks for `zone_built:wolf_moon` (6 Dec; a stopgap name for wherever the siege gets built, as the circle's start asks for its trial), so it starts in no build yet and the lead says the story goes on when the wolf moon rises.
