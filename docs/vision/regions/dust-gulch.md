# Dust Gulch · Act 3, build order 4

The water from [Palm Spring](palm-spring.md) went north. In town the saloon keeper points out a locked wagon selling the town its own water. The marshal on the platform has run dry. Freeing the pumps restores enough pressure for one boiler and leaves the Company’s gate on the Lode track as the next lead.

This is the test build’s fourth [Sunstone job](../../story/act3.md#build-order), from [the plan and Claude A’s decisions](https://github.com/rempemat-eng/appify/pull/606#issuecomment-7731119368). The marshal uses the imported Pendle cast. The scenery and other figures are stand-ins under the unfinished art tag.

## North from the bend

Finish *The dry pool*, then ask the seller at the cart. Her first page is still “The cart can go round again tomorrow.” The choice starts on **Not now**. Declining keeps the track shut. If *The last barrel* has never started, one offer names both jobs and Yes accepts both. If the barrel is already under way, its report takes priority when due. Caravan cloth is available after the pending offer is settled.

The orchard hurdle still closes the west end. A separate track turns north from the bend and runs to the edge of the map. The hurdle across it is visible on the first visit. Its Look and solid join the bank when the grove opens. All three follow the opening condition of `ToDustGulch`. The player must have started *Steam for the marshal* and the build must include the town. With the zone missing, the hurdle says so. The road registers the return point when the bank opens for *The dry pool*. On the way back the player stands at (32,112) with no prompt.

## A walk through town

The [zone plan](../../../game/data/plans/dust_gulch.json) uses world pixels from the upper left. One world pixel is three texels. The 640 × 384 box contains a street, its buildings and platform, the row, and the wash. Outside the floors the scrub stops the player. The rails end at the sleeper buffer. No train stands here.

| Place | What to look for |
| --- | --- |
| Fan road | The south door goes back to Palm Spring. The cold waystone is west of the junction. |
| Platform | Pendle stands at (456,320) through both jobs. His idle frame holds still until he has steam. The water crane stands to his east. When the tank fills, the spout swings over his head. |
| Street | Timber rails flank the saloon porch where a downed player gets up. The Company wagon is a Look with a locked tap. The three doorways are 30 px high. The two false fronts stand 56 px high. The saloon fits the 48 px between the row and its porch. |
| East end | The driver and cart stand past the second false front. A timber barrier blocks the street where the walkable ground ends. Look there to learn how far the road goes in this build. |
| Tank yard | A turn north from the street leads to the pump hand and the three windpumps. |
| Lode track | The gate’s board claims the Lode for the Company. The path beside it leads to the dry wash. |

## Two jobs

**Steam for the marshal** pays 40 Glint. Enter the town, Look at Pendle, ask the keeper and Look at the wagon. The row camp is always present until cleared. Clearing it early counts when the tracker reaches that step. The pump hand only fills the tank once the job reaches him. Passing `pump_hand` shows the water mark, swings the crane arm and changes Pendle from Look to Talk. The second conversation, `steam`, sets `tank_full` and `met_pendle`. The marshal stays here. The way beyond the Lode gate remains unfinished.

**The lost mule** pays 20 Glint. Talking to the mule driver starts the job and brings two rushers into the wash. The mule stands at (562,128), fully inside the bank’s shade. Her Look appears once the camp is free. Reporting to the driver moves her to the cart. Both camps keep their own clear flags across visits.

The east barrier, gate, waystone and wagon charge nothing. The bow and boots keep their current tiers. There is no new fast travel, companion or village move.

## The windpump row

The glare uses the road’s eight seconds in sun and one second to clear in shade. The lee setting is zero. The sun is high in the north-west. For every 9 px of height a tower or building casts 10 px south with its shadow centred 1 px east, rounded to the nearest pixel. Each pump casts 24 × 80 and the tank casts 48 × 80. The long bank casts across the wash. The six small contact shadows under the cart, mule, waystone, crane, rail buffer and Lode gate also count as shade. The mule takes hers back to the cart.

`test_dust_gulch_map.gd` walks a two-pixel grid against the real collision shapes. It measures the shortest walk to shade from each accessible stand. Diagonal steps need both adjacent cells free. A separate search from each shooter stops at its leash. These are the longest walks measured with the cart east of the false fronts.

| Search | Stands | Walk | From |
| --- | ---: | ---: | --- |
| West shooter at (310,110) | 5,136 | 34.49 px | (279,189) |
| East shooter at (345,116) | 4,932 | 34.49 px | (279,189) |
| Entire row | 5,283 | 34.49 px | (369,189) |
| Entire zone | 17,511 | 168.23 px | (93,381) |

The suite also checks both edges of each pump against the sun dial. No creature home is within notice of the street, porch, platform or track, even through a wall. The elite starts at (354,134) and the rusher at (340,130). All four start outside shade. A hit on the first shooter from (230,176) wakes the whole camp. Even the farthest corner of the first shadow is within every leash. The wagon’s Look stays outside them all. The two wash homes are (574,110) and (592,118), clear of the Lode gate.

The [independent combat audit](https://github.com/rempemat-eng/appify/pull/607#issuecomment-7738223095) found that the original row often split into separate fights. It also found that glare cost hearts even with no downs. The pilot does not seek out shade. Matt still has to judge the difficulty by hand.

## Rebuild and play

Run `python3 game/tools/gen_drovers_road.py --check` and `python3 game/tools/gen_dust_gulch.py --check` from the repository root. Omit `--check` to regenerate the scenes. The map and quest suites cover both doors, the choice, the 24 orders of the three visits and the row fight, loading at each step, builds without the zone and one payment per job.

Play the [route](../../../game/tools/routes/dust_gulch.txt) with `bash game/tools/playtest.sh game/tools/routes/dust_gulch.txt`. The [seed](../../../game/tools/routes/dust_gulch.save.json) is a byte copy of the test build save from the third and last session of a passing `palm_spring.txt` at `a337188f`. It starts at the Rift end of the road with both Palm Spring jobs done, five hearts, two rolls and no gear. Its SHA-256 is `913a3f92862e20d8921db801db5a3d7d7576456f198081936b051624a433372e`.

The first play measured the following balances. The route checks each one and loads the game again after the wagon, Pendle’s payment and the mule report. It ends back in town after checking the shut Lode gate, the cold waystone and both directions of the fan road.

| Checkpoint | Glint | Change |
| --- | ---: | ---: |
| Palm Spring and the locked tap | 1,112 | 0 |
| Row caches and the full tank | 1,124 | +12 |
| Pendle’s reply | 1,164 | +40 |
| Wash caches and the mule’s Look | 1,170 | +6 |
| Driver’s report and return to town | 1,190 | +20 |
