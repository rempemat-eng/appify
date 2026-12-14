# Palm Spring · Act 3, build order 3

**Build plan only.** Wait for [Drover's Road, #602](https://github.com/rempemat-eng/appify/pull/602) on main before writing code. Recheck its landed map, dialogue and exit save first. This follows [the Act 3 outline](../../story/act3.md#build-order). Dialogue below is draft copy. The numbers are the outline's proposals and remain open for review.

The player comes out of the glare to find plenty of shade and no water. By the time they leave they can point to two clues, a channel full of sand and a witness who saw the water run north. The pool stays dry.

## Walk the bank

Extend the west end of `drovers_road` in the test build. Use the existing plan and generator (`game/data/plans/drovers_road.json` and `game/tools/gen_drovers_road.py`). Keep the return route east to the wreck, wind pump and Rift open. Check the generated scene against the plan and walk both ways with the test build on. With it off, check that the old saves and leads still work.

| Place | What the player sees and does |
| --- | --- |
| Awning and cart | The water-seller stands beside the mud. Keep #602's single seller and cart, which move here after the wreck step. Keep the talk prompt clear of the path and the camp's reach. |
| Beyond the hurdle | Open a walk into the grove, extending the bank west if needed. Two rushers, a shooter and a shield bearer fight among the palms. Give the player shade almost everywhere with the road's existing shade shapes. Walk the gaps and check that the sun indicator agrees with the shadows. |
| Far lip of the pool | Mirra points north. A separate Look at the outlet shows the drift across the channel. Leave the orchard sluice closed and the channel dry until build order 7. |
| Rock arch | A side path off the bank leads to a rusher and a shooter at the arch's foot. Only the arch gives shade. The barrel lies beyond them, visible from the approach. The player can skip this pocket and still follow Mirra's lead. |

Use the existing unfinished-art tag and stand-ins. Give the cart, palms and loose barrels no incidental pickups or fees. Keep the glare as shipped. No change to the player, raids or waves.

## Conversations and quest state

Keep the seller's road hand-in first. Once `a3_the_dry_road` is done, `talk:water_seller_spring` can start both quests. The seller offers the work, hears what happened and sells the coat when eligible. She never asks the player to buy water or rest to move a quest on.

**The dry pool** (`a3_the_dry_pool`, resident chapter 1)

1. Seller — “I used to fill the cart here. Now I bring it back full. Will you see if Mirra's safe beyond the palms?”
2. Clear `camp:palm_grove`. Let an earlier clear count through the existing camp flag. At `talk:mirra` she says, “See the line on that stone? The water went down in a week. I watched the last of it go north, under the Lode.”
3. At `talk:pool_outlet` show “Sand fills the cut right up to the roots. Under the crust the mud is still wet.” Looking leaves the drift intact.
4. Return to `talk:water_seller_spring`. “North, you say? Then it's the folk up the fan we need to ask.” Pay **40 Glint** once and set `met_mirra`. Mirra stays here. Hold the marshal lead until `zone_built:dust_gulch`. Leave `folk:mirra`, `spring_flows` and the pump hand's move for the later outlet chapter.

**The last barrel** (`a3_the_last_barrel`, optional)

1. Seller — “I lost a barrel on the bend. If you go by the arch, see where it came to rest.”
2. Clear `camp:rock_arch`, accepting the existing clear flag. At `talk:lost_barrel` show “Wedged between two stones. The bung's still in.”
3. Report to `talk:water_seller_spring`. “Still sealed? I'll take the cart round for it.” Pay **15 Glint** once. There is no hauling step.

Test both orders, early visits, both reports due together, and talking again after reload. In `game/core/quests.gd`, one talk advances all matching active steps before checking new starts. Cover that case with a combined reply so neither report disappears behind a shop pitch. Check that a completed chapter cannot pay twice and a player who leaves the barrel alone can continue.

**Caravan cloth.** The outline gives the seller coat tier 4 after The dry pool, with coat tier 3 already owned. The proposed price is 150 Glint for a ninth heart. Check the unavailable offer, short funds, one successful purchase, the receipt and hearts after restart, and refusal of a duplicate purchase. Keep these checks separate from the two quest payments.

## Play it from the road

1. On the landed build, play `drovers_road.txt` to a real pass. Capture its actual final private `MyGame/save_0.json` before cleanup. Record commit, route and exit SHA-256, and compare the seed byte for byte. The file named `drovers_road.save.json` is the **input** from the Rift. Using it would start one quest too early.
2. Start the proposed `palm_spring.txt` with `--test-build` from a copy of that exit. At #602 head `62430654`, the player has crossed back from the Rift, with The dry road done, `road_open:sunstone`, 1,039 Glint and no gear. Check the actual landed exit, the one seller and cart, and the return path. Preserve the original save unchanged.
3. Talk at the awning, walk into shade, clear the grove, speak to Mirra and Look at the outlet. Restart there. Check the tracker, report back and verify the 40-Glint delta against the pre-talk balance. Leave the barrel open through this hand-in. Capture the grove, dry outlet and reply.
4. Walk the arch, clear its camp, find the barrel, report and check the 15-Glint delta. Restart, repeat the talk and walk back east. Verify one payout per quest, both clear flags, dry pool, no early join, no second seller at the Rift and no premature Dust Gulch prompt. Keep the exit for the next strand.
5. Use a separate played profile that actually bought coat tiers 1–3 for the purchase path. The no-gear route must prove no tier skip. Cover reversed and simultaneous reports in Godot. Run quest validation, the plan/scene and reachability checks, real input and the full final chain with three consecutive passes on each changed route. Retain first failures and captures for review.

## Questions for Claude A

- #602 asserts the hurdle's Look, the unfinished-grove lead and zero enemies on re-entry. How should the road-only state remain testable when the grove opens? Agree the transition and coverage before changing any existing expectation.
- Should the road hand-in start both quests immediately, or should the seller offer them on a second talk? Which objective should the tracker show when both start together?
- Should the arch be visible from the cart or discovered from the far lip? How far west can the bank grow while preserving existing road coordinates?
- Are the draft lines, the two payments and the tier-4 coat terms right for this build? Which played tier-3 profile should supply the purchase check?
