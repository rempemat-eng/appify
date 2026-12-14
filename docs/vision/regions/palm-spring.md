# Palm Spring · Act 3, build order 3

**Build plan only.** Wait for [Drover's Road, #602](https://github.com/rempemat-eng/appify/pull/602) on main before writing code. Recheck its landed map, dialogue and exit save first. This follows [the Act 3 outline](../../story/act3.md#build-order). Use [Claude A’s review](https://github.com/rempemat-eng/appify/pull/603#issuecomment-7710418525) for this build. The lines below are drafts. Check them with the house tests for dash characters and claims of sound.

The player comes out of the glare to find plenty of shade and no water. By the time they leave they can point to two clues, a channel full of sand and a witness who saw the water run north. The pool stays dry.

## Walk the bank

Keep every existing coordinate in `drovers_road`, including its shade and the return spawns. Build in the test build only. Use the existing plan and generator (`game/data/plans/drovers_road.json` and `game/tools/gen_drovers_road.py`). Keep the return route east to the wreck, wind pump and Rift open. Check the generated scene against the plan and walk both ways with the test build on. With it off, check that the old saves and leads still work.

| Place | What the player sees and does |
| --- | --- |
| Awning and cart | The water-seller stands beside the mud. Keep #602's single seller and cart, which move here after the wreck step. Keep the talk prompt clear of the path and the camp's reach. |
| Beyond the hurdle | Keep the hurdle shut and the camps absent until The dry pool starts. Then open the path through the palms. Two rushers, a shooter and a shield bearer fight among the palms. Give the player shade almost everywhere with the road's existing shade shapes. Walk the gaps and check that the sun indicator agrees with the shadows. |
| Far lip of the pool | Mirra points north. A separate Look at the outlet shows the drift across the channel. Leave the orchard sluice closed and the channel dry until build order 7. |
| Rock arch | The arch first comes into view from the bank beyond the hurdle. Keep it out of sight at the cart. A rusher and a shooter guard the barrel. The arch casts the only shade in this pocket. The player can skip this pocket and still follow Mirra's lead. |

Use the existing unfinished-art tag and stand-ins. Give the cart, palms and loose barrels no incidental pickups or fees. Keep the glare as shipped. No change to the player, raids or waves.

### Layout options for Claude A

These are estimates in world pixels from [#602 at 62430654](https://github.com/rempemat-eng/appify/blob/624306547517061dd2093878f3f7166942d2dd6c/game/data/plans/drovers_road.json). Choose before implementation. The bank starts at (40, 104) and measures 192 × 88. The hurdle at (40, 104) is 4 × 48. A path can turn south on the west side without shifting the origin.

| Option | Space and tradeoff |
| --- | --- |
| Keep 960 × 240 | No extra map area. Only 40 pixels lie west of the hurdle and 48 below the bank. A 192 × 40 strip from (40, 192) fits, with 8 pixels left at the bottom. A 320 × 180 view can expose this strip from the cart. Hiding the arch would need another visual barrier or a different approach. |
| Grow south to 960 × 384 | Add 144 pixels of height, or 18 rows on the 8-pixel grid. Allow a 40-pixel turn west of the gate, a 160 × 112 grove from (40, 208) and a 96 × 80 arch pocket from (208, 288), joined by a short 8 × 32 passage. Leave the last 16 pixels as a boundary. |

**I recommend growing south.** This costs more map area but keeps the existing coordinates and uses the camera for the reveal. At the seller approach (210, 136), the screen reaches at most y = 266 with full downward look (136 − 8 + 48 + 90). Keep the arch's highest visible pixel at y = 288 or lower on screen. From (144, 240) on the new bank, the unshifted view reaches y = 322. Check the silhouette from the cart, the bank and both return paths in play. Check collision clearance, shade and enemy leashes before settling the layout.

## Conversations and quest state

1. **Hand in The dry road.** Pay its 30 Glint and end that quest. Neither new quest starts here. Keep the hurdle, its Look and the quiet road on re-entry.
2. **Offer both jobs on the next talk.** The seller offers the pool and the barrel together. Keep the tracker’s existing priority. Record which objective it actually displays, including after reload.
3. **Open on quest start.** Use `{"started": ["a3_the_dry_pool"]}` for access and `not_started` for the closed state. The path stays open after completion. Spawn neither camp before the start and keep cleared camps cleared. No new flag. She never asks the player to buy water or rest to progress.

**Resolve the offer before coding.** At #602’s current head, [the road route](https://github.com/rempemat-eng/appify/blob/624306547517061dd2093878f3f7166942d2dd6c/game/tools/routes/drovers_road.txt#L153-L198) hands in the road at line 153 and talks again at 161. It then checks the closed hurdle at 167–170 and zero enemies at 195. The road test also expects a later seller notification to leave state unchanged. In `Quests.notify`, completion precedes new starts on the same event. A bare check for road completion on `talk:water_seller_spring` could start both jobs during hand-in. Even automatic start on talk two would open the gate too soon. One option for Claude A to consider is an explicit choice with "Not now" focused, so the road player can hear the offer and leave. Check the existing dialogue path first. Today it handles gear offers. Keep the road route intact. Only a lead-text substitution is authorised, if needed, at the two places it appears (159 and 191). List that change in the implementation PR. Stop for review before changing any other existing expectation.

**The dry pool** (`a3_the_dry_pool`, resident chapter 1)

1. Seller says “I used to fill the cart here. Now I bring it back full. Will you see if Mirra's safe beyond the palms?”
2. Clear `camp:palm_grove`. Use the existing clear flag when returning after a fight. At `talk:mirra` she says, “See the line on that stone? The water went down in a week. I watched the last of it go north, under the Lode.”
3. At `talk:pool_outlet` show “Sand fills the cut right up to the roots. Under the crust the mud is still wet.” Looking leaves the drift intact.
4. Return to `talk:water_seller_spring`. “North, you say? Then it's the folk up the fan we need to ask.” Pay **40 Glint** once and set `met_mirra`. Mirra stays here. Hold the marshal lead until `zone_built:dust_gulch`. Leave `folk:mirra`, `spring_flows` and the pump hand's move for the later outlet chapter.

**The last barrel** (`a3_the_last_barrel`, optional)

1. Seller says “I lost a barrel on the bend. If you go by the arch, see where it came to rest.”
2. Clear `camp:rock_arch`, keeping the existing clear flag. At `talk:lost_barrel` show “Wedged between two stones. The bung's still in.”
3. Report to `talk:water_seller_spring`. “Still sealed? I'll take the cart round for it.” Pay **15 Glint** once. There is no hauling step.

Test both orders, early visits, both reports due together, and talking again after reload. In `game/core/quests.gd`, one talk advances all matching active steps before checking new starts. Cover that case with a combined reply so neither report disappears behind a shop pitch. Check that a completed chapter cannot pay twice and a player who leaves the barrel alone can continue.

**Caravan cloth.** The outline gives the seller coat tier 4 after The dry pool, with coat tier 3 already owned. The price is 150 Glint for a ninth heart. Check the unavailable offer, short funds, one successful purchase, the receipt and hearts after restart, and refusal of a duplicate purchase. Keep these checks separate from the two quest payments.

## Play it from the road

1. On the landed build, play `drovers_road.txt` to a real pass. Capture its actual private `MyGame/test_build_save.json` after the final session, before cleanup. Verify that the normal `MyGame/save_0.json` seed was untouched. Record commit, route and exit SHA-256, and compare the seed byte for byte. The file named `drovers_road.save.json` is the **input** from the Rift. Using it would start one quest too early.
2. Start the proposed `palm_spring.txt` with `--test-build` from a copy of that exit. At #602 head `62430654`, the player has crossed back from the Rift, with The dry road done, `road_open:sunstone`, 1,039 Glint and no gear. Check the actual landed exit, the one seller and cart, and the return path. Preserve the original save unchanged.
3. Check that the hurdle is closed before acceptance. Take both jobs, record the tracker, walk into shade, clear the grove, speak to Mirra and Look at the outlet. Restart there. Check the tracker, report back and verify the 40-Glint delta against the pre-talk balance. Leave the barrel open through this hand-in. Capture the grove, dry outlet and reply.
4. Walk the arch, clear its camp, find the barrel, report and check the 15-Glint delta. Restart, repeat the talk and walk back east. Verify one payout per quest, both clear flags, dry pool, no early join, no second seller at the Rift and no premature Dust Gulch prompt. Keep the exit for the next strand.
5. Use an actual Act 2 exit with coat tier 3 if one exists. Otherwise cover the purchase in Godot and say explicitly that no played profile bought the coat. Never edit a save. The no-gear route must prove no tier skip.
6. Cover reversed and simultaneous reports in Godot. Check that bank-only states still pass #602’s room reachability test, which currently visits every listed room even before unlocking the grove. Keep the pre-existing access checks. Run quest and dialogue validation, scene regeneration checks, real input and the full final chain with three consecutive passes on each changed route. Preserve first failures.
7. Attach the route screenshots to the implementation draft for one independent audit by Claude A’s side. Include the closed hurdle, open bank, first sight of the arch, both reports and the exit after reload.
