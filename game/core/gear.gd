class_name Gear
extends RefCounted
## Gear upgrades: what Glint buys (Matt, 3 Dec: "Gear upgrades"; docs/vision/gear-upgrades.md). Tiers of the
## gear Bramble already carries (the bow, his coat, his boots), sold by act 1's cast at the end of their talk
## (core/dialogue.gd asks, ui/dialogue_box.gd shows Buy and Not now). Lines, tiers, prices, sellers and
## effects are data (data/gear.json): Claude A's draft, kept by Matt on 3 Dec ("Keep as drafted"). Act 2's
## third tiers (Matt, 9 Dec: "Yes, as listed") are sold by act 2's cast: a tier may name its own "seller" and
## "if", which then stand in for the line's.
##
## The save holds `gear.tiers` (line id -> tier owned, 0 when none) and `gear.receipts`, one ledger receipt per
## tier bought (core/glint_economy.gd validates them: kind spend, category forge or shop, eligible, with its
## tier). A purchase pays and records in one SaveGame transaction, as the forge's restore does
## (core/village.gd): it is on disk or it did not happen. In a lab, or with guidance off (pictures, demos), it
## applies in memory only, as restores do there.
##
## Effects only retune what the player already has (actors/player.gd): the bow's draw speed and arrow damage,
## the hearts, the roll's charges and recharge. Nothing new to press, no new rule, no new currency. game.gd
## applies the save's tiers to the player before it enters the tree; a purchase applies at once.

const DATA := "res://data/gear.json"
## What the player has with no gear bought (actors/player.gd's own values).
const BASE := {"draw_speed": 1.0, "arrow_damage": 1, "max_hp": 5, "roll_charges": 2, "roll_recharge": 1.2}
## Raid states in which the town's people speak of nothing but the night (core/raids.gd): no offers then.
const RAID_BUSY := ["announced", "postponed", "pending", "running"]

## Test tiers extend the line in the test build's own save only. SaveGame validates
## receipts at boot, before Zones has its table, so only the offer checks zone_built.
static var _docs := {}

static func doc() -> Dictionary:
	var test_build := TestBuild.on()
	if not _docs.has(test_build):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		var catalogue: Dictionary = parsed if parsed is Dictionary else {"lines": []}
		if test_build:
			for item: Dictionary in catalogue.lines:
				item.tiers.append_array(item.get("test_tiers", []))
		_docs[test_build] = catalogue
	return _docs[test_build]

static func lines() -> Array:
	return doc().get("lines", [])

static func line(id: String) -> Dictionary:
	for l: Dictionary in lines():
		if l.id == id:
			return l
	return {}

## The tier of `id` the save owns (0: none).
static func tier(id: String) -> int:
	var gear: Variant = SaveGame.data.get("gear", {})
	if not gear is Dictionary or not gear.get("tiers") is Dictionary:
		return 0
	return int(gear.tiers.get(id, 0))

static func max_tier(id: String) -> int:
	return line(id).get("tiers", []).size()

## The next tier of `id` for sale ({} when the line is complete or unknown), with "tier" (1-based) added.
static func next_tier(id: String) -> Dictionary:
	var tiers: Array = line(id).get("tiers", [])
	var owned := tier(id)
	if owned >= tiers.size():
		return {}
	var out: Dictionary = tiers[owned].duplicate(true)
	out.tier = owned + 1
	return out

static func price(id: String) -> int:
	return int(next_tier(id).get("price", 0))

## Who sells the next tier of `id`, and on what condition: the tier's own "seller" and "if" where it names them
## (act 2's tier 3s), else the line's. A condition on a quest that does not exist yet is never met (its record is
## never done), so such a tier stays off sale until the quest lands.
static func seller(id: String) -> String:
	return String(next_tier(id).get("seller", line(id).get("seller", "")))

static func on_sale(id: String) -> bool:
	var next := next_tier(id)
	return Quests.check(next.get("if", line(id).get("if"))) if not next.is_empty() else false

## The tiers of `id` the player has heard of, for the HUD: a tier with its own condition (act 2's) counts once
## that condition holds or it is owned, so act 1 still shows "Bow 1/2" before act 2's seller exists.
static func known_tiers(id: String) -> int:
	var tiers: Array = line(id).get("tiers", [])
	var known := 0
	for i in tiers.size():
		if i < tier(id) or not (tiers[i] as Dictionary).has("if") or Quests.check(tiers[i].get("if")):
			known = i + 1
	return known

## The effects of everything owned: BASE, with each owned tier's effect laid over it in order.
static func effects() -> Dictionary:
	var out := BASE.duplicate()
	for l: Dictionary in lines():
		var tiers: Array = l.get("tiers", [])
		for i in mini(tier(l.id), tiers.size()):
			out.merge(tiers[i].get("effect", {}), true)
	return out

## Puts the owned tiers on the player. Before it enters the tree (game.gd) this sets its starting hearts and
## rolls; afterwards a new heart arrives filled, and a new roll charge arrives on the next physics frame (the
## recharge clock stands at 0 while the charges are full, so the first missing one is back at once).
static func apply(player: Node) -> void:
	if player == null:
		return
	var fx := effects()
	var hearts := int(fx.max_hp)
	if player.is_inside_tree() and hearts > int(player.max_hp):
		player.hp = int(player.hp) + hearts - int(player.max_hp)
	player.max_hp = hearts
	player.draw_speed = float(fx.draw_speed)
	player.arrow_damage = int(fx.arrow_damage)
	player.max_rolls = int(fx.roll_charges)
	player.roll_recharge = float(fx.roll_recharge)
	if not player.is_inside_tree():
		player.roll_charges = int(fx.roll_charges)

## True when a quest would start or move on by talking to `speaker` now (world/interactable.gd waits_on):
## the talk belongs to the story then, and no offer is made at its end.
static func story_waits(speaker: String) -> bool:
	var event := "talk:" + speaker
	for id: String in Quests.defs:
		var st := Quests.state(id)
		if st == "none":
			var start: Dictionary = Quests.defs[id].get("start", {})
			if start.get("on", "") == event and Quests.check(start.get("if")):
				return true
		elif st == "active":
			var step := Quests.current_step(id)
			if step.get("on", "") == event and Quests.check(step.get("if")):
				return true
	return false

## The line `speaker` sells now, or "": its condition holds, a tier is left, no quest waits on this talk and no
## raid is under way.
static func line_on_offer(speaker: String) -> String:
	if Raids.state() in RAID_BUSY or story_waits(speaker):
		return ""
	for l: Dictionary in lines():
		if not next_tier(l.id).is_empty() and seller(l.id) == speaker and on_sale(l.id):
			return l.id
	return ""

## What `speaker` offers at the end of the talk: {} for nothing, else the line, its next tier, the line the box
## shows and the two answers (Buy is greyed out without the Glint).
static func offer(speaker: String) -> Dictionary:
	var id := line_on_offer(speaker)
	if id == "":
		return {}
	var next := next_tier(id)
	var cost := int(next.price)
	var have := int(SaveGame.data.glint)
	var buy := "Buy, %d Glint" % cost if have >= cost else "Buy, %d Glint (you have %d)" % [cost, have]
	return {"line": id, "tier": int(next.tier), "price": cost,
		"text": "%s, for your %s. %s" % [next.name, String(line(id).name).to_lower(), next.get("says", "")],
		"options": PackedStringArray([buy, "Not now"]), "enabled": [have >= cost, true]}

## Buys the next tier of `id`: pays, records the tier and its receipt, saves in one transaction, then puts the
## effect on the player in `tree`. {ok, applied, code}: "applied", or why not ("unknown", "complete",
## "not_offered" when the seller's condition does not hold, "insufficient_funds", "save_failed").
static func buy(id: String, tree: SceneTree = null) -> Dictionary:
	var l := line(id)
	if l.is_empty():
		return {"ok": false, "applied": false, "code": "unknown"}
	var next := next_tier(id)
	if next.is_empty():
		return {"ok": true, "applied": false, "code": "complete"}
	if not on_sale(id):
		return {"ok": false, "applied": false, "code": "not_offered"}
	var event := {"id": "gear:%s:t%d" % [id, int(next.tier)], "kind": "spend", "amount": int(next.price),
		"source": "gear:" + id, "category": l.category, "item": id, "eligible": true}
	var initial := GlintEconomy.fresh(maxi(int(SaveGame.data.glint), 0))
	if not initial.ok:
		return {"ok": false, "applied": false, "code": initial.code}
	var applied := GlintEconomy.apply(initial.state, event)
	if not applied.ok:
		return {"ok": false, "applied": false, "code": applied.code}
	var stored: Dictionary = applied.receipt.duplicate(true)
	stored.tier = int(next.tier)
	# the hearts go to disk with the purchase: a bought heart arrives filled (apply), and a crash before the
	# next autosave must not bring it back empty
	var player: Node = tree.get_first_node_in_group("player") if tree != null else null
	var hearts_before := int(effects().max_hp)
	var hp_before := int(player.hp) if player != null and player.is_inside_tree() else int(SaveGame.data.player.hp)
	var change := func() -> void:
		SaveGame.data.glint = applied.state.balance
		SaveGame.data.gear.tiers[id] = int(next.tier)
		SaveGame.data.gear.receipts.append(stored.duplicate(true))
		var hearts := int(effects().max_hp)
		SaveGame.data.player.max_hp = hearts
		SaveGame.data.player.hp = clampi(hp_before + maxi(hearts - hearts_before, 0), 1, hearts)
	if not _writes_allowed(tree):
		SaveGame.apply_in_memory(change)
	elif SaveGame.commit_transaction(change) != OK:
		return {"ok": false, "applied": false, "code": "save_failed"}
	if tree != null:
		apply(tree.get_first_node_in_group("player"))
	return {"ok": true, "applied": true, "code": "applied", "receipt": stored}

## The restore's gate (core/village.gd): no durable purchase in a lab or with guidance off.
static func _writes_allowed(tree: SceneTree) -> bool:
	if Zones.in_lab():
		return false
	var game := tree.get_first_node_in_group("game") if tree != null else null
	if game != null:
		var hud := game.get("hud") as Control
		if hud != null and not bool(hud.get("guidance")):
			return false
	return true

## The owned tiers for the HUD: "Bow 1/2, Coat 2/2", owned lines only ("" with none), out of the tiers the
## player has heard of (known_tiers): "Bow 2/3" once act 2's seller has the third.
static func summary() -> String:
	var parts: PackedStringArray = []
	for l: Dictionary in lines():
		if tier(l.id) > 0:
			parts.append("%s %d/%d" % [l.name, tier(l.id), known_tiers(l.id)])
	return ", ".join(parts)
