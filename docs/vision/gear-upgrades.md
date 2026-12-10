# Gear upgrades: what Glint buys (3 Dec 2026)

**Status: the lines, tiers, prices and effects below are Matt's decision.** Act 2's third tiers: Matt, 9 Dec, "Yes, as listed" (`docs/story/act2.md`, "What Glint buys in act 2"). Matt, 3 Dec, answering Claude A's questions on the draft: prices and effects "Keep as drafted"; the coat as the third line "Coat is fine"; the bodkin heads' damage "Keep 2". Matt, 3 Dec: "Gear upgrades" (`decisions-2026-12-01.md`, "What Glint buys"). Claude A's reading of that answer: Glint buys tiers of the gear Bramble already carries, sold by act 1's cast, so that spending changes how the game plays; no new currency, and cosmetics and more restores are not the sink.

The data is `game/data/gear.json`; the rules are `game/core/gear.gd`; `game/test/test_gear.gd` holds the numbers below.

## Why a sink

Until now Glint bought restores and nothing else. A full act 1 run ends with about 258 Glint (138 at the bothy stove on the ice caves route), and nothing to spend it on. The six tiers below cost 370 in all, so a run buys about four of them and the player chooses which: two whole lines (bow and boots, or coat and boots, 240), or all three first tiers and one second (200 to 220), never everything.

## The gear

What Bramble already has, audited in the code on 3 Dec: the bow (his primary: draw, release, an arrow that hits for 1), the roll (two charges, each back after 1.2 s) and his hearts (five). There is no carried lantern: the shard lantern is the town's, on the square (`world/raid_lantern.gd`, the choked well), so the third line is the coat he wears, which holds the hearts. Each tier retunes one of those numbers; nothing new to press, no new rule.

| Gear | Tier | Name | Price (Glint) | Effect | Seller | On sale once |
| --- | --- | --- | --- | --- | --- | --- |
| Bow | 1 | Waxed string | 40 | The draw plays 1.3 times as fast (about 0.54 s a shot instead of 0.7) | Hale, at her anvil in Crossroads | *A ring of our own* is done |
| Bow | 2 | Bodkin heads | 90 | Each arrow hits for 2 (the Rime Wyrm's 12 strength in six arrows, a mossling's 5 in three) | Hale | the same |
| Coat | 1 | Warden's wool | 50 | Six hearts (the new one arrives filled) | The hut warden, at the Col hut's door | *The ring is shut* is done |
| Coat | 2 | Oiled wool | 80 | Seven hearts | The hut warden | the same |
| Boots | 1 | Ice cleats | 40 | Three roll charges | The ice-cutter, by the tarn | *Under the snout* is done |
| Boots | 2 | Cutter's soles | 70 | Each roll charge back after 0.8 s, not 1.2 | The ice-cutter | the same |
| Bow | 3 | Geared draw | 120 | The draw plays 1.6 times as fast (about 0.44 s a shot) | The tinkerer, on Workshop Street in Cogsworth | *The cold foundry* is done |
| Coat | 3 | Burner's leather | 110 | Eight hearts | The charcoal burner, in the burners' clearing on the Foothill Road | *The last stop* is done |
| Boots | 3 | Hobnails | 100 | Each roll charge back after 0.6 s | The woodcutter, at Fernhollow on the Foothill Road | *The last stop* is done |

Each tier keeps the effects of the ones before it (the geared draw keeps the bodkin heads); tiers are bought in order, so act 2's seller offers the third only to a player who owns the second. Act 2's three cost 330.

In `gear.json` a tier 3 names its own `seller` and `if`, which stand in for the line's. *The cold foundry* (`a2_the_cold_foundry`) is being built on another branch: until its quest file lands its record is never done, so the geared draw stays off sale with nothing else to change.

### Who sells what, and why then

- **Hale** is the town's smith, and the bow is metal and string. She offers once the town has a ring to practise in, so the first night's talks with her stay as they were.
- **The hut warden** keeps the Col hut warm and knits; the Frostline's verb is cold and shelter (`pillars.md`). The warden sells once the fells are clear and the ring is open again.
- **The ice-cutter** wears cleats on the tarn. She sells only after the ice caves: the draught gallery asks for its icicle because a calm and its tell cannot carry a roller past the gap with two charges back every 1.2 s (`test_ice_caves.gd`). A third roll or a quicker one would answer it without the icicle, so cleats wait until the caves are done (`test_gear.gd` holds this).

## How buying works

- **In the seller's talk.** When the talk is over and nothing in the story waits on it (no quest starts or moves on by talking to them now) and no raid is announced or under way, the seller's last line is the offer ("Ice cleats, for your boots. Cleats like mine. Three rolls before you're winded."), with two answers under it: **Buy, 40 Glint** and **Not now**. The focus starts on Not now, so paging through a talk with E never buys. Without the Glint, Buy is greyed out and says what you have. The mouse over an answer only lights it: the keyboard focus stays where the keys put it, so a cursor drifting over Buy never turns the next E into a purchase, and a key that finds the focus elsewhere puts it back on Not now. Answers are at least 44 screen px tall; tap, click, E, Enter or the pad's A or Y presses the focused one.
- **The ledger.** A purchase pays and records in one save transaction, as the forge's restore does: the tier in `gear.tiers`, and a receipt (`gear:<line>:t<tier>`, a forge or shop spend, eligible, with its tier) in `gear.receipts`. On disk or it did not happen. A save from before gear loads with none bought; a damaged gear record is set aside (`gear_quarantine`) and the rest of the save loads.
- **The hearts.** A coat tier's new heart arrives filled, and the purchase's own save writes the hearts with it, so a crash before the next autosave cannot bring it back empty.
- **The save check.** The tiers must agree with the receipts (each line's receipts are its tiers 1, 2 in order, as many as the tier owned) and stay within the line's tiers. A gear record that fails this is quarantined like a damaged one. A quarantined record keeps the Glint already spent, as the ledger's quarantine does: the purse is the save's, and nothing is refunded or replayed.
- **The effect.** The owned tiers go on the player as the game starts, and at once on a purchase (a new roll charge from the cleats is there on the next frame). The HUD shows what is owned under the Glint count, left of the pause button so the button never moves ("Bow 1/2, Coat 1/2"), the hearts and the roll meter show the new counts. An act 2 tier counts in the HUD once its condition holds or it is owned, so act 1 still reads "Bow 1/2" and act 2 "Bow 2/3".
- In a lab or a picture mode a purchase is in memory only, as restores are there.

## Left for Matt

- The look: no tier changes Bramble's drawing yet (a gold string, steel heads, a jersey collar, cleats would each be a small redraw of the cast sheet).
- The feel of the quicker draw and the three rolls with real input (the combat auditor's check, Matt, 11 Nov).
- The feel of the 1.6 draw and the 0.6 s rolls, and whether eight hearts and those make act 1's fights too easy when a player walks back to them (`test_the_barrow*.gd` and `test_circle_trial_played.gd` still hold act 1's gear only).
