## Mission list of one arena (T-054): `res://missions/<arena_id>/missions.json`
## `{"arena": id, "missions": [{id, kind, text: {pl, en}, par_s?, spawn?: {pos, yaw_deg}, …goal spec}]}`.
## Validation keeps bad data out of the scene; `text_for` picks the locale and fills `{q}`.
## Public (static): `path_for(arena_id)`, `load_missions(arena_id) -> Array[Dictionary]`,
## `validate(data) -> PackedStringArray`, `text_for(mission, quiz, locale := "") -> String`.
class_name MissionCatalog
extends RefCounted


static func path_for(arena_id: String) -> String:
	if ArenaRegistry.is_pack(arena_id):
		return ArenaRegistry.pack_dir(arena_id).path_join("missions.json")
	return "res://missions/%s/missions.json" % arena_id


## Valid missions of the arena in file order (empty when the file is missing or invalid).
static func load_missions(arena_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var path: String = path_for(arena_id)
	if not FileAccess.file_exists(path):
		return out
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary) or not validate(parsed as Dictionary).is_empty():
		push_warning("missions: invalid %s" % path)
		return out
	for m: Variant in (parsed as Dictionary)["missions"]:
		out.append(m as Dictionary)
	return out


static func validate(data: Dictionary) -> PackedStringArray:
	var problems := PackedStringArray()
	var list: Variant = data.get("missions", null)
	if not (list is Array) or (list as Array).is_empty():
		problems.append("missions must be a non-empty array")
		return problems
	var ids: Dictionary = {}
	for m: Variant in list:
		if not (m is Dictionary):
			problems.append("mission must be an object")
			continue
		var d: Dictionary = m
		var id: String = str(d.get("id", ""))
		if id.is_empty() or ids.has(id):
			problems.append("mission id empty or repeated: '%s'" % id)
		ids[id] = true
		var kind: String = str(d.get("kind", ""))
		if not MissionGoal.KINDS.has(kind):
			problems.append("%s: unknown kind %s" % [id, kind])
		var text: Variant = d.get("text", null)
		if not (text is Dictionary) or not (text as Dictionary).has("pl") or not (text as Dictionary).has("en"):
			problems.append("%s: text needs pl and en" % id)
		match kind:
			"pick_zone":
				if not d.has("pos") and not d.has("spots"):
					problems.append("%s: pick_zone needs pos (gate) or spots" % id)
				if d.has("spots") and (d["spots"] as Array).size() != MathQuiz.CHOICES:
					problems.append("%s: spots must have %d entries" % [id, MathQuiz.CHOICES])
			"reach_zone":
				if not d.has("pos"):
					problems.append("%s: reach_zone needs pos" % id)
			"pickup":
				if str(d.get("pickup_kind", "")).is_empty():
					problems.append("%s: pickup needs pickup_kind" % id)
			"fly_rings":
				var rings: Variant = d.get("rings", null)
				if not (rings is Array) or (rings as Array).is_empty():
					problems.append("%s: fly_rings needs non-empty rings array" % id)
			"paint_shop":
				var coins: Variant = d.get("coins", null)
				if not d.has("shop_pos") or not (coins is Array) or (coins as Array).is_empty():
					problems.append("%s: paint_shop needs shop_pos and non-empty coins" % id)
	return problems


## The mission text in `locale` (default: the current one, `pl` or else `en`), `{q}` = the question.
static func text_for(mission: Dictionary, quiz: MathQuiz, locale: String = "") -> String:
	var loc: String = locale if not locale.is_empty() else TranslationServer.get_locale()
	var texts: Dictionary = mission.get("text", {})
	var t: String = str(texts.get("pl" if loc.begins_with("pl") else "en", ""))
	return t.replace("{q}", quiz.text()) if quiz != null else t
