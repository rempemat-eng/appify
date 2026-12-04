# Crossroads layout pass: a proper game hub (1 Dec 2026)

Matt saw the green lane from the square to the ring curve for no visible reason (the plan's `routes.green_lane`, `"bend": 96`, drawn by `town.py` with `softgrid.curve_texels`) and asked why. Asked whether to straighten it, he said "the game needs to feel like a proper game. think about what that means", and approved a layout pass: tighter frontage, a back lane, a level change, a shortcut gate that opens later, and small decorative interactions with no rewards. This page is that pass for Crossroads. The plan is `game/data/plans/crossroads.json`; the pictures are in the PR.

It follows [pillars.md](../pillars.md), [placement-logic.md](../placement-logic.md) and Matt's decisions of 11 Nov. It changes no game rule: no new flag, reward, cost or chore.

## What "a proper game" means here

These are the rules the pass applies, made specific to Crossroads. Later Crossroads work keeps them.

1. **Every path goes somewhere, and its shape has a cause.** A path ends at something the player can see (a door, a stair, a landmark, the zone's edge with its door) or is told about (a Look line). It runs straight between its ends unless it bends round something solid that the player can see: a wall, a building, a tree, a fenced plot, a slope. No decorative wiggles. A plan route with a bend says what it bends round in `why_shape`.
2. **Hub and spokes.** From the square the player reads every way out, and each spoke ends in a landmark that closes the view:
   - north, up the gate stair: your hut;
   - west, the garden walk (from the stair head): the woodland door, past the old oak;
   - west, the halt road: the Valley Halt door, past the bakery and the burnt workshop lot;
   - east, the harbour road: the forge, then the burnt glassworks lot and the road on to the coast;
   - south, the green lane and the green stair: the ring on the lower green.
3. **Coming home shows what you did (pillar 3).** Each stage changes something the player can see, at the end of a spoke, so there is a reason to walk it (table below).
4. **One loop with a gate that opens later.** A second way between two places, shut at first and seen shut from the far side, opened by a quest flag the game already has. Opening it is a reward of seeing the world change, not of Glint.
5. **One readable level change beyond the hut terrace,** built with the plan's existing tiers, faces, walls and stairs.
6. **Tight frontage.** Buildings face the square and the streets, every door has a path to it, and open ground does a job (the square, the ring, the raid lanes, the burnt lots that later stages rebuild).
7. **Something to notice in every screen region,** with a verb (Look, Read, Touch, Rest). Decorative only: no reward, cost or chore.
8. **Nothing that already works breaks.** The raid lanes and pads of the first night, the doors, spawns, stages, restores, restore sites and quest wiring stay as they were (`core/quests.gd`, `core/village.gd`, `world/restore_site.gd`, `data/raids/first_night.json`).

## The changes

World px, the plan's own unit. Every move keeps the item's id, its index in `art.dressing` and so its picture's name.

1. **The green lane runs straight.** `routes.green_lane` was `[[320, 376], [320, 472], [184, 472]]` with `"bend": 96`: an L rounded into a long curve that bent round nothing. It is now `[[320, 376], [320, 480]]`, straight down the square's axis (x 320) from the square's south edge, through the green stair, to the ring's north rim. Nothing solid stands between its ends, so it does not bend (rule 1). The hut, the gate stair, the well and lantern pair, the lane and the ring now stand on one line.
2. **The ring moves onto the axis and closes the south view.** `art.ring` `[125, 475, 62, 46, 8]` becomes `[320, 518, 56, 36, 8]`, the `green` place follows (`[264, 480, 112, 72]`), and the training yard's mark (`training_yard_site`) moves with it to the lane's arrival (320, 488). Three trees are moved off the ring and the wall line so the ring reads as a landmark: the oak from (328, 552) to (40, 544), the beech from (392, 544) to (432, 552), the boulder to (400, 504) as a seat by the ring, and a bush to (384, 544), clear of the beech's crown.
3. **A level change: the green wall.** A dry-stone retaining wall (`art.walls` `[0, 464, 640, 12]`, the same rubble wall the terrace has) drops the south of the zone one tier, from the square's floor (tier 4) to a new `lower_green` (tier 3). Its faces (`green_face_w`, `green_face_m`, `green_face_e`) are solid; two stairs cut it: the `green_stair` on the axis (x 320, 40 wide, as wide as the gate stair above) and `garden_steps` (x 96, 32 wide). The ring and the crater sit on the lower green. The wall stands 48 px below the Ferns' door and the herbalist's so both keep a front yard, and the walk to the Ferns' mark in the `main` route (to y 452) stays on the upper floor. `town.py` now lets a stair cut only the wall it climbs and finds its walls by height alone (before, a stair under a wall that spanned its column took that wall as its top); the gate stair is drawn as before. Bushes at (448, 480) and (572, 448) moved off the wall's line.
4. **The loop and its gate: Morel's garden.** A `back_lane` runs south off the halt road between the burnt workshop lot and the herbalist's (x 96; the lot moved 8 px west to leave the lane two whole cells), through Morel's garden and down his `garden_steps`; a `green_walk` turns once at the foot of the steps, east along the wall it came down, to the ring's west rim. The garden is a fenced plot (x 76 to 184, y 428 to the green wall at 464) below the herbalist's: a post and rail fence on its north (`garden_fence_n`), west and east (`garden_fence_w`, `garden_fence_e`), the green wall on its south with the steps in it, and Morel's herb bed inside. The back lane enters it through `garden_gate`, a wicket (posts, a ledged and braced leaf, strap hinges, a latch; `village.p_wicket`) shown, with its solid, while `not_restored: apothecary`. Shut, the only way between the square's floor and the lower green is the green stair, and the garden is a dead end seen from either side: its Look line says it is locked and Morel keeps the key while his roof is open. When his roof is mended (the `mended` stage, act 1's The torn roof) the wicket is gone and the loop opens: square, green stair, ring, green walk, garden steps, back lane, halt road, square. Walked on the lanes' centre lines, the back lane's head on the halt road (96, 312) to the foot of the garden steps (96, 496) is 184 px through the garden and about 570 px round by the square and the green stair; to the ring's west rim it is about 360 px through the garden against about 400 round. No new flag or rule: `apothecary` is an existing restore, and the gate is an ordinary conditional prop with its own collision.
5. **Every door on a street.** The herbalist's door (172, 384) faced open grass: the `herbalist_path` from the back lane now runs along its step (y 392, the path's north edge on the step). The Ferns' door (472, 416) faced open grass: the `fern_path` from the green lane along the top of the wall now ends at it (under the fallen rubble until it is cleared, as the smithy's road ends under its slates). The smithy, bakery, library and north cottages already faced the roads and the square.
6. **Something to notice in each region.** Six Look points, invisible talk areas on things already drawn (no new picture, no post, no reward), with their lines in `data/dialogue/crossroads.json`: `old_oak` (the terrace), `burnt_workshop` (west, and where the halt road goes), `burnt_glassworks` (east, and where the harbour road goes), `the_ring` and `shard_crater` (the lower green; the crater's line changes once the shard is home), `garden_gate` (while it is shut, its talk area 14 px round the wicket). The ring's talk area is 16 px round its middle (320, 528), clear of the training yard's mark at its north rim.
7. **Raid pads.** `pad_crater` (stage 1, used by no raid yet) moves to (464, 488) beside the crater on the lower green. The first night's lane, its two pads on the halt road and the plan's stage 0 pads do not move. The back lane joins the halt road west of the first night's pads, through ground that was already open grass, so it opens no new way round them.

What did not change: the square and everything on it, the terrace and the hut, the halt and harbour roads, every building's place and look, every door, spawn and restore cost, the stages and their conditions, the raid lanes.

## Stages and spokes (pillar 3)

| Stage or restore      | What changes                                                                                      | Where, so which spoke it sends you down                                |
| --------------------- | ------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------- |
| broken                | rubble on the square, the well choked, slates across the smithy door, smoke over the crater       | the square, the south (the crater smokes on the lower green)           |
| forge                 | the smithy repaired, its fire and chimney smoke, Hale at the anvil                                | east, the harbour road                                                 |
| homecoming            | the shard in the lantern, the well running, the Ferns home, the crater cold, the terrace beds dug | the square, south-east (the Ferns' path), the lower green, the terrace |
| mended (apothecary)   | Morel's roof mended, **the garden gate opens the loop**                                           | west, the back lane, the lower green                                   |
| bell tower (optional) | the bell hung in the library's cupola, out of the street                                          | the square, north side                                                 |
| training yard (act 1) | the ring's mark, at the foot of the green stair                                                   | south, the axis                                                        |

## Discovery list by screen

A screen is 40 x 22.5 cells (640 x 360 world px); the zone is one screen wide and 560 px tall, so the camera shows the north half or the south half with the square in both.

- **North screen (terrace and square, y 0 to 360):** the hut step (Rest), the old oak (Look), the terrace beds, the notice board (Read), the fallen bell (Look), the shard lantern (Look), the waystone (Touch), Moss's stall, the forge, the halt road and harbour road leaving the screen.
- **South screen (square to the lower green, y 200 to 560):** the shard lantern, the waystone, the burnt workshop (Look), the burnt glassworks (Look), the herbalist's and the Ferns' doors and their marks, the green wall and its two stairs, Morel's garden and its wicket (Look, while shut), the ring (Look), the crater (Look).

## For the next pass

- The lower green is drawn with the same lawn as the square's floor; only the wall says it is lower. A darker or cooler lawn tone below a retaining wall would read the level change faster, but that is an art change for the ground's next audit round, not this layout pass.
- The garden's west and east fences are drawn by a new north-to-south fence painter (`village.p_fence_side`), stacked posts with their rails; the kit's own fence pieces (`scripts/art/kit/fences.py`) could replace both painters when Crossroads moves to the kit.
- The east end of the harbour road still has no door: the glassworks' Look line tells the player where it goes. A door there waits on the harbour zone.
