extends Node
## Minimal dialogue: who says what, chosen by quest state. Data lives in res://data/dialogue/*.json:
##
##   { "stone_sign": { "name": "Weathered sign",
##                     "entries": [ { "if": { "done": ["woodland_stones"] }, "lines": ["..."] },
##                                  { "lines": ["the default, last"] } ] } }
##
## `talk(id)` picks the first entry whose condition holds (Quests.check), shows its lines through
## whatever box listens to `opened` (ui/dialogue_box.gd), waits for `closed`, then reports
## "talk:<id>" to Quests. With no box listening (tests, headless checks) it closes at once.
## Entries marked "report" at the head of a talk give a reply for each matching hand-in, since
## one talk can finish several quests. An "accept" entry asks Yes or Not now in the same row as
## a gear offer. Only Yes sends "accept:<id>", and only if the offer was there when the talk began.
## Dialogic was considered and not adopted yet: see docs/godot.md.
##
## A speaker who sells gear (core/gear.gd, data/gear.json) adds the offer as a last line, with two answers
## (`choice`: Buy, greyed out without the Glint, and Not now). The box shows them after that line and sets
## `picked`; Buy pays through Gear.buy once the talk is over. With no box, nothing is picked and nothing bought.

signal opened(speaker: String, lines: PackedStringArray)
signal closed

const DIR := "res://data/dialogue"

var speakers: Dictionary = {}
var busy := false
## The answers the box offers after the talk's last line ({} for none): "options" (the buttons' text) and
## "enabled" (one bool each). Set while a talk is open; `picked` is the answer chosen, -1 for none.
var choice: Dictionary = {}
var picked := -1
## A declined job gives the same seller one turn to show gear if the same job still waits.
var _declined_job := {}

func _ready() -> void:
	SaveGame.loaded.connect(func() -> void: _declined_job = {})
	Zones.zone_changing.connect(func(_id: String) -> void: _declined_job = {})
	var files := Array(DirAccess.get_files_at(DIR))
	files.sort()
	for f in files:
		if f.ends_with(".json"):
			var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR.path_join(f)))
			if typeof(doc) == TYPE_DICTIONARY:
				add_doc(doc)
			else:
				push_error("Dialogue: %s is not a JSON object" % f)

## Adds one file's speakers. A speaker named in several files (an act's file adding lines to the
## slice's Moss, say) keeps the first file's name and gets every file's entries, ordered by each
## entry's optional "priority" (default 0, higher first); equal priorities keep file order.
func add_doc(doc: Dictionary) -> void:
	for id in doc:
		var sp: Dictionary = doc[id]
		if not speakers.has(id):
			speakers[id] = {"name": sp.get("name", id), "entries": []}
		var all: Array = speakers[id].entries + sp.get("entries", [])
		var keyed := []
		for i in all.size():
			keyed.append([-int(all[i].get("priority", 0)), i, all[i]])
		keyed.sort()
		speakers[id].entries = keyed.map(func(k): return k[2])

func _entry_for(id: String) -> Dictionary:
	var sp: Dictionary = speakers.get(id, {})
	var reports := PackedStringArray()
	for e: Dictionary in sp.get("entries", []):
		if not Quests.check(e.get("if")):
			continue
		if e.get("report", false):
			reports.append_array(PackedStringArray(e.lines))
		elif reports.is_empty():
			return e
		else:
			break
	return {"lines": reports}

func lines_for(id: String) -> PackedStringArray:
	return PackedStringArray(_entry_for(id).get("lines", []))

func talk(id: String) -> void:
	if busy:
		return
	var entry := _entry_for(id)
	var lines := PackedStringArray(entry.get("lines", []))
	var accept := bool(entry.get("accept", false))
	var offer := {} if lines.is_empty() else Gear.offer(id)
	if accept and is_same(entry, _declined_job) and not offer.is_empty():
		accept = false
		lines.clear()
	if not accept and not offer.is_empty():
		# On the turn after Not now, the seller's gear line is the whole conversation.
		lines.append(offer.text)
	_declined_job = {}
	picked = -1
	if not lines.is_empty():
		busy = true
		if opened.get_connections().is_empty():
			busy = false
		else:
			if accept:
				choice = {"options": PackedStringArray(["Yes", "Not now"]), "enabled": [true, true]}
			elif not offer.is_empty():
				choice = {"options": offer.options, "enabled": offer.enabled}
			opened.emit(speakers[id].get("name", id), lines)
			await closed
			if accept and picked == 1 and not offer.is_empty():
				_declined_job = entry
			choice = {}
			# stay busy a moment, so the key that closed the box does not reopen it or swing
			await get_tree().create_timer(0.15).timeout
			busy = false
	Quests.notify("talk:" + id)
	if picked == 0:
		if accept:
			Quests.notify("accept:" + id)
		elif not offer.is_empty():
			Gear.buy(offer.line, get_tree())
	picked = -1
