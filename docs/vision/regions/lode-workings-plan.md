# The Lode workings · plan for act 3, build orders 5 and 6

Claude A, 16 Dec 2026. A plan for builders, not data. It turns the outline's rows for _The thirsty bore_, the Lode's workings and the sluice ([act 3](../../story/act3.md), "The chain", "Fights" and build orders 5 and 6) into rooms, steps and checks. Builders follow it in the test build in stand-in art under the "unfinished art" tag, as Dust Gulch followed [#606](https://github.com/rempemat-eng/appify/pull/606).

**Whose design this is.** Matt has said nothing about the Lode. Everything here is **Claude A's reading (16 Dec)** and binds nobody until he has played it. Building goes ahead on it (Matt, 9 Dec: "dont ask me for Oks on things right now. just build and i'll review once the game is pretty far along"). The list at the foot collects each choice.

## Order of work

1. **The sluice on a lab** (build order 5, first half; `codex/sluice`, assigned 16 Dec). `world/sluice.gd`, a test lab, `test_sluice.gd`. The part only: no zone, no Bore.
2. **The workings, part one** (build order 5, second half): the Company's gate step in Dust Gulch, the zone `lode_workings` from the adit to the pump hall's north shutter, the winze shortcut, and the quest file with all of its steps. The Bore's pit is behind a shutter that is a Look in this build. The route ends at that shutter.
3. **The workings, part two** (build order 6): the Bore's pit, `bosses/the_bore.gd`, the shard chamber, the strongbox and the lantern. The route is extended from where part one stopped.

Each job keeps to one stream with its own branch and PR. Part one starts once the sluice has landed.

## The way in: the marshal's warrant

The Company's gate on the Lode track stays shut and chained, as Dust Gulch built it.

- _The thirsty bore_ starts at Pendle once _Steam for the marshal_ is done and the build has the workings (`zone_built:lode_workings`). With steam up he is the law in town again. He writes the player a marshal's warrant for the workings: the Company may own the Lode, but it has turned the town's water, and that is his business.
- At the gate (`talk:lode_gate`) the board and chain are what the player sees. The man in the good coat stands on the far side (`talk:company_buyer_lode`). He reads the warrant, says the Bore must drink and the town can buy its water from the wagon, and stands aside: he cannot refuse the marshal. That talk sets `lode_gate_open`. The chain drops and the gate swings open. He walks up the track and out of sight. He is met again only as words at the strongbox (part two) and in the act's last card.
- The door `ToLodeWorkings` sits behind the gate at the north end of the Lode track. It opens only with `lode_gate_open` and in a build with the zone. Without the zone the gate keeps its current Look.
- Nothing is bought or paid at the gate. The water wagon stays a Look.

## The place

One column of rooms, south to north, as the ice caves and the Deep Seam are. Every floor is a rectangle on the 8 px grid; every other cell is rock, a full wall. Out of the sun: no glare anywhere in the zone. Sizes are targets; the builder may move them by a cell or two and says so in the PR.

| Room | Size (world px) | What it is for |
| --- | --- | --- |
| The adit | 112 x 96, at the south end | In from the Lode gate. A camp spot by the door, where a downed player gets up. The old stream bed runs dry down its east side, drawn as a dry channel: the water's own course, which runs again once the Bore is freed. A Company shutter in the north-east corner, timber, barred from the far side: the shortcut's end. Nothing to fight |
| The flume gallery | 176 x 208 | Teaches the sluice with nothing to fight. Two flumes cross it west to east, each with its wheel on the south bank. The first is close to its wheel: shut it, walk across, done. The second's wheel stands at the west wall and its crossing at the east, so the walk from wheel to far bank is long enough that dawdling meets the water's return and its push back to the south bank. The tally board at its foot says what a sluice is. Every creature in the zone is out of notice from here |
| The pump hall | 256 x 136 | A fight of three: rusher, shooter, shield bearer. Two flumes run north to south through the hall and split it into three bands. The player enters the middle band from the south; the rusher's home is in the west band and the shield bearer's in the east; the shooter stands on the Company's pump stage at the north end of the middle band. Running, the flumes keep the rushers off and the shooter's shots and the player's arrows cross them. Each flume's wheel stands in the middle band, so shutting one lets one side through at a time. Freeing all three clears `camp:lode_rooms` and lifts the north shutter |
| The winze | 48 x 48 off the pump hall's east band | The lever that knocks the bar off the adit's shutter (`lode_shortcut_open`, saved). A short drift from the winze runs down to the shutter. After that, getting up at the adit is a short walk back to the pump hall. Reached only once the pump hall is free |
| The Bore's pit (part two) | about 288 x 200 | Behind the pump hall's north shutter. In part one the shutter is a Look ("The Company's lift down to the pit. Not built yet") and nothing beyond it exists |
| The shard chamber (part two) | about 112 x 56 | Behind a gate that drops when the Bore is freed. The great shard and the Company's strongbox (40 Glint, the pay tin's rule) |

**Sluice numbers in the zone are the part's numbers** (about 1.2 s to wind, 12 s dry with its last 4 s told, 3 s stiff; `world/sluice.gd`, #610). The gallery's second flume is the only place a walker can be caught. Its walk from the moment the lane is dry to the far bank is between 6 and 7.5 s at Bramble's walk with no gear, so a player who sets off at once is across before the tell starts, one who dawdles walks into the tell, and one who is still in the near half of the lane when the water comes is pushed back to the wheel's bank (past the middle the push carries a walker on to the far bank: the nearer bank wins). `test_lode_workings.gd` holds both numbers.

**Placing flumes.** Leave a body's width of clear ground along both long sides of every lane, so the return's push always has a bank to land on; the zone test checks a 24-texel strip along each side is free of solids. A held refill (someone still in the lane) is walkable and drawn as the bed, so tests use the part's `passable()`, not its picture. Every north-south lane a rusher can face across is at least 46 texels wide, because a rusher's 66-texel reach ignores low solids. Each wheel stands outside its lane on the bank the player arrives from.

**Creatures and flumes.** A running flume stops creatures as it stops the player. A creature in a lane when the water returns is pushed to the nearer bank. No creature home is within notice of the adit, the gallery or the winze drift.

## The quest

_The thirsty bore_ (`a3_the_thirsty_bore`, main), the outline's row with the warrant added:

| Step | Trigger | Built in |
| --- | --- | --- |
| Pendle's warrant | `talk:pendle` (starts it) | part one |
| The Company's gate | `talk:lode_gate` | part one |
| The man in the good coat | `talk:company_buyer_lode`, sets `lode_gate_open` | part one |
| Into the workings | `enter:lode_workings` | part one |
| The pump hall | `camp:lode_rooms` | part one |
| The Bore | `camp:the_bore` | part two |
| The cut piece | `talk:cut_shard`, `cut_shard_found` | part two |
| The great shard | `talk:lode_shard`, `shard_taken:sunstone` | part two |
| The lantern | `talk:shard_lantern`, `shard_home:sunstone`, `cut_shard_home` | part two |

Pays 60 Glint, `the_bore_freed` and `sluices_shut` when done. In part one the quest file holds every step; the pit's shutter keeps the player from reaching the Bore, and the tracker shows "Free the Bore" with the shutter's Look as the answer. Part two only adds what the steps need to be reachable.

**Leads.** After _Steam for the marshal_, in a build with the workings: "Dust Gulch: Pendle has steam again. He has something for the Company's gate on the Lode track." After the pump hall in part one: "The Lode: The pump hall is quiet. The Company's lift down to the Bore is next, and it is not built yet." Part two replaces the second lead.

**Losing** is the game's rule: up at the adit with full hearts, a share of the carried Glint left where you fell, an unfreed camp back. A freed room stays freed; the shortcut stays open; every sluice runs again on entering the zone.

**Decorative.** The tally board, the Company's notices and the dry bed are things to look at: no reward, cost or chore.

## Checks for part one

- `test_lode_workings.gd`: in the test build only; the scene is what its plan writes; the gate opens only after the warrant and the buyer, and only with the zone; every room, spawn, wheel, lever and door walked to; the flumes on the hurdles' layer (feet stop, arrows fly over); the gallery's two walk times above; the pump hall's bands, homes, notice and leash; the shutter's Look in part one; the shortcut lever and its saved flag; going down costs Glint, never progress; the leads; no dash and no claimed sound in any added word.
- A played route `game/tools/routes/lode_workings.txt` from a byte copy of the save a passing `dust_gulch.txt` leaves, through the gate, both gallery flumes (one crossing pushed back on purpose), the pump hall, the lever and back to the adit by the shortcut, ending at the shut pit.
- The combat auditor plays the pump hall's feel, as the row was played.
- `test_test_build.gd` lists the zone; `test_menu_model.gd`'s count rises by one.

## Open for Matt

All Claude A's reading (16 Dec). Building goes ahead on each.

1. **The warrant**: Pendle's paper opens the Company's gate, and the man in the good coat must stand aside for the law.
2. **The place**: one column of rooms (adit, flume gallery, pump hall, winze, the Bore's pit, the shard chamber), out of the sun.
3. **The pump hall's bands**: two north-south flumes making three bands, the player in the middle, the wheels on the player's side.
4. **The shortcut**: the winze lever knocks the bar off the adit's shutter.
5. **The split**: part one ends at the pit's shutter with a "not built yet" Look and lead, and part two adds the Bore.
6. **The words**: Pendle's warrant, the gate, the buyer, the tally board, the lever, the shutter and both leads.
7. **The art and the sound**: all of it.
