class_name RaidNight
extends Node2D
## One raid played in its zone (core/raids.gd keeps its state in the save; data/raids/<id>.json holds its
## numbers). Raids adds one to the raid's zone on every load. It shows the brief repairs after a lost night,
## and while the night runs it stands the chosen defences on the pads (world/raid_barricade.gd), gives the
## shard lantern its health (world/raid_lantern.gd), sends the waves along the lane from the halt road
## (enemies/raid_creature.gd), and reports the outcome to Raids. When the night ends it clears the hurdles
## and the bar away and says how it went (a card); a night lost by going down says so on getting up. Once
## the raid is won it sets out the restore mark of a restore it offers that no plan defines, until it is paid
## (none since 16 Nov: the bell tower's mark is the Crossroads plan's, bell_tower_site).
##
## The stake (Matt, 13 Nov: "Shard dims until held"): while Raids.lantern_dark holds (a night was lost and
## none held since) the lit lantern stands dark: the pane RaidLantern darkens for a blow, laid over the
## glass of the zone's own picture (data lantern.picture) in a deeper dark (RaidLantern.DIM), and round it
## the pixels of the zone's unlit lantern picture where the lit one shows the shard's light on the iron
## (data lantern.unlit, lantern.unlit_parts: the two posts beside the glass, the sill and the line of light
## down the pedestal). Both are still, set on every load and taken away the moment a night is won. The
## brief repairs show for as long (core/raids.gd keeps `repairs` while the lantern is dark).
## The call (Matt, 13 Nov: "Hale's anvil signals"): the night begins with Hale striking her anvil. Raids
## plays the cue (`raid_anvil`, three blows); here a card says so and each blow throws a spark off the anvil
## (world/raid_signal.gd, the glance's own spark), while the anvil stands in the zone.
##
## Its creatures walk the lane towards the lantern, batter whatever stands on it, and turn on the player
## when the player comes near. Villagers are never a target: Hale and Moss stay where they are, unhurt.
## Its time is counted in physics steps (no clock, nothing while the tree is paused), and each wave comes
## when the one before is freed. Positions in the data are world px; here they are texels (x3).
## The lantern shows no health until it is first struck, and each wave's coming swells its light once.
##
## A raid the player calls (data `call`; the wolf moon, docs/vision/regions/wolf-moon.md) has its caller set
## out here while `call.show_if` holds: an Interactable at `call.at` (world px) that speaks as `call.speaker`
## (the bell by the library door, whose talk is the event Raids.call_raid waits for). Such a night can begin
## a second time in the same visit (a loss to the lantern does not reload the zone), so `start` clears the
## last night's camp away first. Its data may also give: `night` (a colour laid over the zone while the
## night runs, by a CanvasModulate that fades in and out, or is set at once under reduced motion), a wave's
## `from` (what its card says after "Wave n of m"), `win` (the card of a night held) and `again` (how the
## loss cards say the raid comes back).
##
## A raid with `surfacing` (the diggers, data/test_raids/diggers.json) brings a wave's `surfaces` up mid-lane,
## behind the hurdles, after the Rime Wyrm's line of cracks (world/raid_dig.gd): this node steps each RaidDig
## with the night, spawns its creatures where it says, and holds the wave open until they have come up and
## been freed. A night that ends or begins again takes the marks away and brings nothing up.
## A raid that becomes the current one while the player is in town (the diggers, once Hale asks) is taken
## over by this node, while no night of its own runs (`follow_current`), so its bell is set out at once. A night
## that ends tells its own cards first and only then lets the next raid in (a won first night makes the wolf
## moon the current raid as its reward flag is told: the audit of #587, B1).

const DENSITY := 3.0
const STOP := 40.0            ## texels: a marching creature stops this far short of a standing hurdle
const SPAWN_IN := 20.0        ## world px along the lane where a creature appears (inside the zone's edge)
const SPREAD := 16.0          ## texels: creatures of one wave appear this far either side of the lane
const CARD := 2.5             ## seconds the wave's card shows
const DUSK := 0.6             ## seconds the night's colour takes to come and go
const AGAIN := "they will come again on your next walk into town."   ## how the loss cards end, unless data `again`

## What the loss cards say. Either way the lantern is dark until a night is held, and nothing else is lost.
## They claim only what happened: going down ends the night where the raiders are, so that card does not
## say they reached the lantern; and a lantern already dark (a second lost night) stays dark, it does not
## go out again (the `_AGAIN` texts; `loss_card`).
const LOST_DOWN := "You went down, and the shard lantern's light went out with you. It stays out until a night is held. Nothing else is lost; they will come again on your next walk into town."
const LOST_DOWN_AGAIN := "You went down. The shard lantern stays dark until a night is held. Nothing else is lost; they will come again on your next walk into town."
const LOST_LANTERN := "Its light goes out, and stays out until a night is held. They scatter back down the halt road. Nothing else is lost; they will come again on your next walk into town."
const LOST_LANTERN_AGAIN := "It stays dark until a night is held. They scatter back down the halt road. Nothing else is lost; they will come again on your next walk into town."

signal ended(won: bool)

var def: Dictionary
var zone: Zone
var lane := PackedVector2Array()       ## texels
var _cum := PackedFloat32Array()       ## the lane's length up to each of its points
var barricades: Array[RaidBarricade] = []
var lantern: RaidLantern
var camp: Node2D
var slots: SliceAttackSlots
var repairs: Array[Node2D] = []
var offer_site: RestoreSite
var dimmed: Node2D                     ## the dark glass over the lit lantern's picture, while it is dark
var anvil_call: RaidSignal             ## the sparks of Hale's three blows, while they last
var caller: Interactable               ## what the player calls this raid at (data `call`), while it shows
var dusk: CanvasModulate               ## the night's colour over the zone, while the night runs (data `night`)
var digs: Array[RaidDig] = []          ## creatures coming up mid-lane (data `surfacing`) that have not come up yet
var wave := -1
var _queue: Array = []                 ## roles still to come in this wave
var _spawned := 0
var _spawn_t := 0.0
var _gap_t := 0.0
var _wait_t := 0.0                     ## seconds since the anvil, until wave 1 comes
var _alive := 0
var _started := false
var _over := false
var _ending := false                   ## true inside `_end`: the raid that ended keeps this node until its cards are out

func _ready() -> void:
	zone = get_parent() as Zone
	for p: Vector2 in Raids.lane(def):
		lane.append(p * DENSITY)
	_cum.resize(lane.size())
	for i in lane.size():
		_cum[i] = 0.0 if i == 0 else _cum[i - 1] + lane[i - 1].distance_to(lane[i])
	Raids.changed.connect(_on_raids_changed)
	Village.changed.connect(func(_what: String) -> void: _story_moved())
	Quests.advanced.connect(func(_id: String, _step: int) -> void: _story_moved())
	Quests.started.connect(func(_id: String) -> void: _story_moved())
	Quests.completed.connect(func(_id: String) -> void: _story_moved())
	_show_repairs()
	_set_out_offer()
	_show_dimmed()
	_set_out_caller()
	if Raids.running():
		start()
	elif Raids.state() == "lost" and Raids.loss_untold == "down":
		# the night was lost by going down: the zone has just reloaded, so this is where it is told
		Raids.loss_untold = ""
		var card := told_loss("down", Raids.lost_while_dark)
		_card.call_deferred(String(def.get("title", "")), card[0], card[1], 8.0)

func _on_raids_changed(st: String) -> void:
	_show_repairs()
	_set_out_offer()
	_show_dimmed()
	_set_out_caller()
	if st == "running" and (not _started or _over):
		_started = false               # a called raid tried again in the same visit: a new night
		start()
		_call_from_the_anvil()         # only when the anvil is struck now, not for a night found running on a load

func actors() -> Node:
	return zone.actors if zone != null else get_parent()

func _story_moved() -> void:
	follow_current()
	_set_out_caller()

## The current raid changed while this node stands in its zone (core/raids.gd `only_while`: the diggers become
## the current raid when Hale starts their quest on the square). With no night of this node's own running, it
## plays that raid from now on: its lane, its repairs and stake, its offer and its caller. Returns true when
## it changed.
func follow_current() -> bool:
	var next := Raids.current()
	if next.is_empty() or String(next.get("id", "")) == String(def.get("id", "")):
		return false
	if String(next.get("zone", "")) != String(def.get("zone", "")) or _ending or (_started and not _over):
		return false
	def = next
	lane = PackedVector2Array()
	for p: Vector2 in Raids.lane(def):
		lane.append(p * DENSITY)
	_cum.resize(lane.size())
	for i in lane.size():
		_cum[i] = 0.0 if i == 0 else _cum[i - 1] + lane[i - 1].distance_to(lane[i])
	_show_repairs()
	_set_out_offer()
	_show_dimmed()
	return true

# --- the lane -------------------------------------------------------------------------------
func length() -> float:
	return _cum[_cum.size() - 1] if _cum.size() > 0 else 0.0

## How far along the lane (texels) the point nearest `at` lies.
func progress(at: Vector2) -> float:
	var best := INF
	var out := 0.0
	for i in range(lane.size() - 1):
		var a := lane[i]
		var b := lane[i + 1]
		var ab := b - a
		var t := clampf((at - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := at.distance_to(a + ab * t)
		if d < best:
			best = d
			out = _cum[i] + ab.length() * t
	return out

## The point `s` texels along the lane (clamped to its ends).
func point_at(s: float) -> Vector2:
	if lane.is_empty():
		return Vector2.ZERO
	s = clampf(s, 0.0, length())
	for i in range(lane.size() - 1):
		if s <= _cum[i + 1] or i == lane.size() - 2:
			var seg := _cum[i + 1] - _cum[i]
			return lane[i].lerp(lane[i + 1], 0.0 if seg <= 0.0 else (s - _cum[i]) / seg)
	return lane[lane.size() - 1]

func direction_at(s: float) -> Vector2:
	var a := point_at(s - 6.0)
	var b := point_at(s + 6.0)
	return a.direction_to(b) if a.distance_to(b) > 0.01 else Vector2.RIGHT

func march_speed() -> float:
	return float(def.get("march_speed", 30.0)) * DENSITY

func notice() -> float:
	return float(def.get("notice", 60.0)) * DENSITY

## What blocks a creature `s` texels along the lane: a standing hurdle just ahead of it (or one it is
## pressed against, off the lane), else the lantern when it stands beside the post (within `lantern.reach`
## world px of its solid, `lantern.box`); null when the way is open.
func blocker_ahead(creature: Node2D, s: float) -> Node2D:
	for b in barricades:
		if is_instance_valid(b) and b.standing():
			var on_lane := s >= b.lane_s - STOP and s <= b.lane_s + 12.0
			if on_lane or creature.global_position.distance_to(b.global_position) < STOP + 8.0:
				return b
	if is_instance_valid(lantern) and lantern.standing() and lantern_distance(creature.global_position) <= lantern_reach():
		return lantern
	return null

## The lantern's plinth in texels (the lit lantern's solid; data/raids/<id>.json lantern.box).
func lantern_box() -> Rect2:
	var b: Array = def.get("lantern", {}).get("box", [344, 314, 16, 6])
	return Rect2(Vector2(float(b[0]), float(b[1])) * DENSITY, Vector2(float(b[2]), float(b[3])) * DENSITY)

func lantern_reach() -> float:
	return float(def.get("lantern", {}).get("reach", 10.0)) * DENSITY

## How far `at` (texels) is from the lantern's post.
func lantern_distance(at: Vector2) -> float:
	var box := lantern_box()
	return at.distance_to(Vector2(clampf(at.x, box.position.x, box.end.x), clampf(at.y, box.position.y, box.end.y)))

func batter_damage(role: String) -> int:
	var b: Dictionary = def.get("batter", {})
	return int(b.get("elite_damage", 2)) if role == "elite" else int(b.get("damage", 1))

# --- the night ------------------------------------------------------------------------------
func start() -> void:
	if _started:
		return
	_started = true
	_over = false
	wave = -1
	_alive = 0
	_queue = []
	_wait_t = 0.0
	_clear_last_night()
	_fall_dusk(true)
	slots = SliceAttackSlots.new()
	slots.name = "RaidSlots"
	add_child(slots)
	camp = Node2D.new()
	camp.name = "RaidCamp"
	camp.y_sort_enabled = true
	actors().add_child(camp)
	var dresser := CreatureDresser.new()
	dresser.name = "Dresser"
	dresser.with_den = false
	camp.add_child(dresser)
	_stand_defences()
	_light_the_lantern()

## A night begun again in the same visit: the last night's camp (its raiders are fading out) and slots go.
func _clear_last_night() -> void:
	_clear_digs()
	if is_instance_valid(camp):
		camp.name = "RaidCampGone"
		camp.queue_free()
	if is_instance_valid(slots):
		slots.name = "RaidSlotsGone"
		slots.queue_free()
	camp = null
	slots = null

func _stand_defences() -> void:
	for pad: Dictionary in Raids.pads(def):
		var kind := Raids.pad_kind(String(pad.id), def)
		if kind == "":
			continue
		var b := RaidBarricade.new()
		b.name = "Raid_" + String(pad.id)
		b.pad_id = String(pad.id)
		b.kind = def.get("kinds", {}).get(kind, {})
		b.span = float(pad.get("span", 0.0))
		b.position = (pad.at as Vector2) * DENSITY
		b.lane_s = progress(b.position)
		b.across = direction_at(b.lane_s)
		actors().add_child(b)
		barricades.append(b)

func _light_the_lantern() -> void:
	# its health and its struck light are drawn from the plinth's foot (data lantern.foot), else the lane's end
	var foot: Variant = def.get("lantern", {}).get("foot")
	var at := Vector2(float(foot[0]), float(foot[1])) * DENSITY if foot is Array else point_at(length())
	lantern = RaidLantern.new()
	lantern.name = "RaidLantern"
	lantern.max_hp = int(def.get("lantern", {}).get("hp", 12))
	lantern.dark = Raids.lantern_dark(def)
	lantern.position = at
	lantern.fell.connect(func() -> void: _end(false))
	actors().add_child(lantern)

func _physics_process(delta: float) -> void:
	if not _started or _over:
		return
	if not Raids.running():
		# lost elsewhere (the player went down): the zone reloads; nothing more happens here
		_over = true
		return
	_step_digs(delta)
	if not _queue.is_empty():
		_spawn_t -= delta
		if _spawn_t <= 0.0:
			_spawn(String(_queue.pop_front()))
			_spawn_t = float(def.get("spawn_spacing", 1.0))
		return
	if _alive > 0 or not digs.is_empty():
		return
	if wave < 0:
		# wave 1 waits for the player to reach the square (or a while), so the hurdles can be held
		_wait_t += delta
		if first_wave_due(_wait_t, _player_at()):
			_next_wave()
		return
	var waves: Array = def.get("waves", [])
	if wave >= waves.size() - 1 and wave >= 0:
		_end(true)
		return
	_gap_t -= delta
	if _gap_t <= 0.0:
		_next_wave()

## True when wave 1 may come, `waited` seconds after the anvil with the player at `at` (texels; INF: none):
## never before `first_wave.at_least`; then once the player is within `within` world px of the plan's place
## `near`, or after `or_after` seconds whatever happens.
func first_wave_due(waited: float, at: Vector2) -> bool:
	var fw: Dictionary = def.get("first_wave", {})
	if waited < float(fw.get("at_least", 2.0)):
		return false
	if waited >= float(fw.get("or_after", 25.0)):
		return true
	var place := near_place()
	if at == Vector2.INF or place.size == Vector2.ZERO:
		return false
	var p := at / DENSITY
	var nearest := Vector2(clampf(p.x, place.position.x, place.end.x), clampf(p.y, place.position.y, place.end.y))
	return p.distance_to(nearest) <= float(fw.get("within", 60.0))

## The plan's place wave 1 waits for the player to near (world px), or an empty Rect2.
func near_place() -> Rect2:
	var id := String(def.get("first_wave", {}).get("near", ""))
	for place: Dictionary in Village.plans.get(String(def.get("zone", "")), {}).get("places", []):
		if place.get("id", "") == id:
			var r: Array = place.rect
			return Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	return Rect2()

func _player_at() -> Vector2:
	if not is_inside_tree():
		return Vector2.INF
	var p := get_tree().get_first_node_in_group("player") as Node2D
	return p.global_position if p != null and p.is_inside_tree() else Vector2.INF

func _next_wave() -> void:
	wave += 1
	var waves: Array = def.get("waves", [])
	_queue = (waves[wave].get("creatures", []) as Array).duplicate()
	_spawned = 0
	_start_dig(waves[wave])
	_spawn_t = 0.0
	_gap_t = float(def.get("wave_gap", 3.0))
	Raids.wave_started(wave)
	Sound.play(&"raid_wave")
	if is_instance_valid(lantern):
		lantern.swell()                # they have come for its light: it shows which thing that is
	_card(String(def.get("title", "")), "Wave %d of %d, %s" % [wave + 1, waves.size(), String(waves[wave].get("from", "down the halt road"))], "", CARD)

## A creature of the wave, `role`, at the lane's start, or at `at` (texels) when it comes up mid-lane.
func _spawn(role: String, at := Vector2.INF) -> void:
	var c := RaidCreature.new()
	c.role = role
	c.night = self
	c.slots = slots
	c.name = "%s_%d_%d" % [role.capitalize(), wave + 1, _spawned + 1]
	var s := SPAWN_IN * DENSITY
	var side := direction_at(s).orthogonal() * SPREAD * (1.0 if _spawned % 2 == 0 else -1.0)
	if at != Vector2.INF:
		c.position = at - camp.global_position
	else:
		c.position = point_at(s) + (side if _spawned > 0 else Vector2.ZERO) - camp.global_position
	_spawned += 1
	_alive += 1
	c.died.connect(_on_freed)
	camp.add_child(c)

func _on_freed() -> void:
	_alive = maxi(_alive - 1, 0)

# --- coming up mid-lane (data `surfacing`, a wave's `surfaces`) -------------------------------------
## The wave `w` brings creatures up mid-lane: their RaidDig starts counting from its card.
func _start_dig(w: Dictionary) -> void:
	var roles: Array = w.get("surfaces", [])
	var table: Variant = def.get("surfacing")
	if roles.is_empty() or not table is Dictionary:
		return
	var d := RaidDig.make(self, table, roles)
	actors().add_child(d)
	digs.append(d)

func _step_digs(delta: float) -> void:
	for d: RaidDig in digs.duplicate():
		if not is_instance_valid(d):
			digs.erase(d)
			continue
		if d.step(delta):
			var at := d.places()
			for i in d.creatures.size():
				_spawn(String(d.creatures[i]), at[i])
			digs.erase(d)

## The marks of every dig not yet come up go, and nothing comes up (a night over, or begun again).
func _clear_digs() -> void:
	for d: RaidDig in digs:
		if is_instance_valid(d):
			d.clear()
	digs.clear()

## The creatures of this night still on their feet.
func creatures() -> Array:
	var out := []
	if is_instance_valid(camp):
		for c in camp.get_children():
			if c is RaidCreature and not c.dead:
				out.append(c)
	return out

func _end(won: bool) -> void:
	if _over:
		return
	_over = true
	_ending = true                     # Raids.win tells its flags (Village.changed): this raid's cards come first
	var night_def := def
	_queue.clear()
	_clear_digs()
	if won:
		var relit := Raids.lantern_dark(night_def)
		var purse := Raids.win()
		_card(String(night_def.get("title", "")), "The shard lantern is lit again" if relit else "The shard lantern held",
			String(night_def.win) if night_def.has("win") else "The village's purse: %d Glint. Hale has a word for you at her forge." % purse, 6.0)
	else:
		for c: RaidCreature in creatures():
			c.leave()
		Raids.lose("lantern")
		Raids.loss_untold = ""
		var card := told_loss("lantern", Raids.lost_while_dark)
		_card(String(night_def.get("title", "")), card[0], card[1], 8.0)
	_clear_defences()
	_fall_dusk(false)
	_ending = false
	ended.emit(won)
	_story_moved()                     # now the next raid, if the story has moved on to one

## The loss card of this raid: `loss_card`, ending as the raid's data says it comes back (`again`; a raid the
## player calls does not come on the next walk into town).
func told_loss(how: String, was_dark: bool) -> Array[String]:
	var card := loss_card(how, was_dark)
	if def.has("again"):
		card[1] = card[1].replace(AGAIN, String(def.again))
	return card

## The loss card's subtitle and text: `how` is "lantern" (it fell) or "down" (the player went down), and
## `was_dark` says the lantern was dark before this night (it cannot go out a second time).
static func loss_card(how: String, was_dark: bool) -> Array[String]:
	if how == "down":
		return ["The night is lost", LOST_DOWN_AGAIN if was_dark else LOST_DOWN]
	if was_dark:
		return ["The shardstruck reached the shard lantern", LOST_LANTERN_AGAIN]
	return ["The shardstruck broke the shard lantern", LOST_LANTERN]

## The night is over: the hurdles (standing or broken) and the lantern's bar go. They fade unless reduced
## motion is on, when they go at once. Finite.
func _clear_defences() -> void:
	var gone: Array[Node2D] = []
	for b in barricades:
		if is_instance_valid(b):
			b.collision_layer = 0
			gone.append(b)
	if is_instance_valid(lantern):
		gone.append(lantern)
	barricades.clear()
	lantern = null
	for n in gone:
		n.remove_from_group("raid_defence")
		if n.is_in_group("raid_lantern"):
			n.remove_from_group("raid_lantern")   # no longer the night's lantern while its lights fade
		if SaveGame.setting("reduced_motion", false) or not n.is_inside_tree():
			n.queue_free()
		else:
			var t := n.create_tween()
			t.tween_property(n, "modulate:a", 0.0, 0.6)
			t.tween_callback(n.queue_free)

func is_over() -> bool:
	return _over

func _card(title: String, sub: String, text: String, secs: float) -> void:
	if not is_inside_tree():
		return                       # a deferred card whose zone has already gone
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_card"):
		hud.show_card(title, sub, text, secs)

# --- the stake: the lantern dark until a night is held ------------------------------------------
## The lit lantern's picture in the zone (data lantern.picture, a Sprite2D whose position is the plinth's
## foot), or null: before the shard is home the zone shows its empty lantern, and there is nothing to dim.
func lantern_picture() -> Node2D:
	var path := String(def.get("lantern", {}).get("picture", ""))
	return zone.get_node_or_null(path) as Node2D if zone != null and path != "" else null

## Lays the dark pane over the lit lantern's glass while the lantern is dark, and takes it away when a night
## is held. A child of the picture: it sorts, shows and hides with it, so whoever stands in front of the
## lantern is still drawn in front of its glass. The unlit picture's parts are a child of the pane: a
## canvas item of their own (a texture drawn by an item that also draws a polygon comes out blank in the
## compatibility renderer, as world/raid_lantern.gd notes).
func _show_dimmed() -> void:
	var want := Raids.lantern_dark(def) and lantern_picture() != null
	if want == is_instance_valid(dimmed):
		return
	if not want:
		dimmed.queue_free()
		dimmed = null
		return
	dimmed = Node2D.new()
	dimmed.name = "Dimmed"
	dimmed.draw.connect(func() -> void: dimmed.draw_colored_polygon(RaidLantern.pane(), RaidLantern.DIM))
	lantern_picture().add_child(dimmed)
	var unlit := load(String(def.get("lantern", {}).get("unlit", ""))) as Texture2D
	var pic := lantern_picture() as Sprite2D
	if unlit == null or pic == null:
		return
	var parts := Node2D.new()
	parts.name = "Unlit"
	parts.draw.connect(func() -> void:
		for part: Array in def.get("lantern", {}).get("unlit_parts", []):
			var region := Rect2(float(part[0]), float(part[1]), float(part[2]), float(part[3]))
			parts.draw_texture_rect_region(unlit, Rect2(region.position + pic.offset, region.size), region))
	dimmed.add_child(parts)

# --- the night's colour ---------------------------------------------------------------------------
## Lays the raid's `night` colour over the zone while its night runs (`on`), and takes it away after. A
## CanvasModulate of this node: the HUD is on its own layer and keeps its colours. It fades over DUSK seconds
## and is set at once under reduced motion; finite either way, and a raid with no `night` has none.
func _fall_dusk(on: bool) -> void:
	if not def.has("night"):
		return
	var still := bool(SaveGame.setting("reduced_motion", false)) or not is_inside_tree()
	if on:
		if not is_instance_valid(dusk):
			dusk = CanvasModulate.new()
			dusk.name = "Dusk"
			dusk.color = Color.WHITE
			add_child(dusk)
		var to := Color(String(def.night))
		if still:
			dusk.color = to
		else:
			dusk.create_tween().tween_property(dusk, "color", to, DUSK)
	elif is_instance_valid(dusk):
		var gone := dusk
		dusk = null
		gone.name = "DuskGone"
		if still:
			gone.queue_free()
		else:
			var t := gone.create_tween()
			t.tween_property(gone, "color", Color.WHITE, DUSK)
			t.tween_callback(gone.queue_free)

# --- the caller: what the player calls this raid at ---------------------------------------------------
## Sets out the raid's caller (data `call`: the bell by the library door) while `call.show_if` holds (one
## condition, or a list of which any one holds), the raid is not won and no night runs, and takes it away
## otherwise: the prompt stands only while using it does something. An Interactable like the plan's things: its prompt, its reach and its "!"
## while a quest waits on its talk are the Interactable's own.
func _set_out_caller() -> void:
	var c: Variant = def.get("call")
	var want := c is Dictionary and c.get("at") is Array and String(c.get("speaker", "")) != "" and not Raids.running() \
		and not Raids.won(String(def.get("id", ""))) and _any(c.get("show_if"))
	if want == is_instance_valid(caller):
		return
	if not want:
		caller.queue_free()
		caller = null
		return
	caller = Interactable.new()
	caller.name = String(c.get("name", "RaidCaller"))
	caller.speaker_id = String(c.speaker)
	caller.verb = String(c.get("verb", "Ring"))
	caller.marker_height = float(c.get("marker_height", 40.0))
	caller.position = Vector2(float(c.at[0]), float(c.at[1])) * DENSITY
	actors().add_child(caller)

## True when `conds` holds: one condition, or a list of which any one holds.
func _any(conds: Variant) -> bool:
	if not conds is Array:
		return Quests.check(conds)
	for cond: Variant in conds:
		if Quests.check(cond):
			return true
	return false

# --- the call: Hale strikes her anvil -----------------------------------------------------------
## The anvil is struck (Raids.ring has played the cue): a card says who calls the night, and each of the
## three blows throws a spark off the anvil, where it stands in the zone (data signal.anvil, a node that is
## shown only while the forge is restored; signal.at, world px). Finite: the sparks free themselves.
func _call_from_the_anvil() -> void:
	var sig: Dictionary = def.get("signal", {})
	if sig.is_empty():
		return
	_card(String(def.get("title", "")), String(sig.get("card", "")), String(sig.get("text", "")), CARD)
	var anvil := zone.get_node_or_null(String(sig.get("anvil", ""))) as CanvasItem if zone != null else null
	var at: Variant = sig.get("at")
	if anvil == null or not anvil.is_visible_in_tree() or not at is Array:
		return
	anvil_call = RaidSignal.new()
	anvil_call.name = "AnvilCall"
	anvil_call.position = Vector2(float(at[0]), float(at[1])) * DENSITY
	actors().add_child(anvil_call)

# --- the restore a won raid offers --------------------------------------------------------------
## The mark of the offered restore, while the raid is won, the offer is Raids' own (no plan site), it has a
## `mark` and it is not restored yet. The mark is a RestoreSite like the plan's. The first night's offer (the
## bell tower) has no `mark` since 16 Nov: the Crossroads plan defines the restore and its site.
func _set_out_offer() -> void:
	var offer: Dictionary = def.get("reward", {}).get("offers", {})
	var want := not offer.is_empty() and offer.has("mark") and Raids.won(String(def.get("id", ""))) \
		and bool(Village.sites.get(offer.get("id", ""), {}).has("offered_by")) and not Village.is_restored(String(offer.id))
	if want == is_instance_valid(offer_site):
		return
	if not want:
		return                       # a paid mark stays until the zone reloads; its lines say the bell is back
	offer_site = RestoreSite.new()
	offer_site.name = "BellTowerSite" if offer.id == "bell_tower" else "OfferSite"
	offer_site.restore_id = String(offer.id)
	offer_site.verb = "Restore"
	offer_site.position = Vector2(float(offer.mark[0]), float(offer.mark[1])) * DENSITY
	actors().add_child(offer_site)

# --- the brief repairs ------------------------------------------------------------------------
func _show_repairs() -> void:
	var want := bool(Raids.rec().get("repairs", false)) and String(Raids.rec().get("id", "")) == String(def.get("id", ""))
	if want == not repairs.is_empty():
		return
	for r in repairs:
		if is_instance_valid(r):
			r.queue_free()
	repairs.clear()
	if not want:
		return
	for spec: Dictionary in def.get("repairs", []):
		var r := RaidRepair.new()
		r.name = "Repair_" + String(spec.id)
		r.spec = spec
		var at: Array = spec.get("at", [0, 0])
		r.position = Vector2(float(at[0]), float(spec.get("foot", at[1]))) * DENSITY
		actors().add_child(r)
		repairs.append(r)
