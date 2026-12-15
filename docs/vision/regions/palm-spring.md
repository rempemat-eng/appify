# Palm Spring · Act 3, build order 3

Palm Spring extends the test build of [Drover's Road at 62430654](https://github.com/rempemat-eng/appify/pull/602). The [build order](../../story/act3.md#build-order), [review](https://github.com/rempemat-eng/appify/pull/603#issuecomment-7710418525) and [decision to grow south](https://github.com/rempemat-eng/appify/issues/149#issuecomment-7711870643) set its scope.

The player comes out of the glare to find plenty of shade and no water. By the time they leave they can point to two clues, a channel full of sand and a witness who saw the water run north. The pool stays dry.

## Walk the bank

Keep every existing coordinate in `drovers_road`, including its shade and the return spawns. Build in the test build only. Use the existing plan and generator (`game/data/plans/drovers_road.json` and `game/tools/gen_drovers_road.py`). Keep the return route east to the wreck, wind pump and Rift open. Check the generated scene against the plan and walk both ways with the test build on. With it off, check that the old saves and leads still work.

| Place | What the player sees and does |
| --- | --- |
| Awning and cart | The water-seller stands beside the mud. Keep #602's single seller and cart, which move here after the wreck step. Keep the talk prompt clear of the path and the camp's reach. |
| Beyond the hurdle | Keep the hurdle shut and the camps absent until The dry pool starts. Then open the path through the palms. Two rushers, a shooter and a shield bearer fight among the palms. Give each palm its own circle of shade. From every stand within a shooter's leash the walk to shade must be at most 40 px. Walk the gaps and check that the sun indicator agrees with the shadows. |
| Far lip of the pool | Mirra points north. A separate Look at the outlet shows the drift across the channel. Leave the orchard sluice closed and the channel dry until build order 7. |
| Rock arch | The arch first comes into view from the bank beyond the hurdle. Keep it out of sight at the cart. A rusher and a shooter guard the barrel. The arch casts the only shade in this pocket. The player can skip this pocket and still follow Mirra's lead. |

Use the existing unfinished-art tag and stand-ins. Give the cart, palms and loose barrels no incidental pickups or fees. Keep the glare as shipped. No change to the player, raids or waves.

### The bank

The map grows south from 960 × 240 to 960 × 384 world pixels. The 18 new rows leave the origin, spawns, existing shade and every road coordinate in place. The west bend at (8, 104) feeds a path to the grove at (40, 208). An east cut at (200, 288) leads under the arch. The arch starts at y = 288. From the seller approach (210, 136), even maximum downward look reaches only y = 266. From the far bank at (144, 240), the unshifted view reaches y = 322.

The generator writes the road, the bank scenery and the encounters. Mirra and the shaded bank are visible from the start. A dry runnel runs from the pool to the sluice above the mud face. On quest start or load, `palm_spring.gd` opens the hurdle against the north verge and adds the two camps and four interactions. The orchard hurdle still blocks the west end. The road retains its own glare, camp notifications and arrival points.

## Conversations and quest state

1. **Hand in The dry road.** Pay its 30 Glint and end that quest. Neither new quest starts here. Keep the hurdle, its Look and the quiet road on re-entry.
2. **Offer both jobs on the next talk.** The seller offers the pool and the barrel together. Keep the tracker’s existing priority. Record which objective it actually displays, including after reload.
3. **Open on quest start.** Use `{"started": ["a3_the_dry_pool"]}` for access and `not_started` for the closed state. The path stays open after completion. Spawn neither camp before the start and keep cleared camps cleared. No new flag. She never asks the player to buy water or rest to progress.

The existing dialogue buttons show **Yes** and **Not now** with the latter focused. A normal talk advances the road and any due replies. Only an explicit Yes emits `accept:water_seller_spring` and starts the jobs. This keeps the second talk, hurdle Look and quiet re-entry in `drovers_road.txt` intact. Its two lead checks point to the seller. If a save returns from a build that shelved just one unfinished job, the seller offers that job again.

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

1. Run `drovers_road.txt` with the test build on. Preserve the private `MyGame/test_build_save.json` from its final session and compare the untouched normal seed byte for byte. The file called `drovers_road.save.json` is the earlier Rift input.
2. Use the real exit for `palm_spring.txt`. Check the closed hurdle and the quiet road after declining, then accept. The existing tracker chooses the last quest started. Check both quest states, active shade and the open bank.
3. The fight pilot visits both reachable camps, so it clears the arch too. Leave the barrel untouched. Talk to Mirra and Look at the outlet, then restart. Report the water first for 40 Glint, find the barrel and report it separately for 15. Walk back through the Rift after reloading and check that neither payment repeats.
4. Check the reverse and simultaneous report orders in Godot. The road exit has no gear. Use real purchases in the receipt test to reach coat tier 3 and check Caravan cloth without editing a save.
5. Keep the original failure evidence. Give Claude A the closed and open bank, arch, outlet, both replies and reload captures for one independent audit.
