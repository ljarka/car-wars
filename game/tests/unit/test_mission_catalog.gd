## T-054: the Warsaw mission file validates; bad data is rejected; `{q}` and locale in the text.
extends TestCase


func test_education_town_missions_load() -> void:
	var list: Array[Dictionary] = MissionCatalog.load_missions("education_town")
	assert_true(list.size() >= 8, "Education Town missions loaded (%d)" % list.size())
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MissionCatalog.path_for("education_town")))
	assert_eq(MissionCatalog.validate(data).size(), 0, "valid: %s" % str(MissionCatalog.validate(data)))


func test_missing_arena_is_empty() -> void:
	assert_eq(MissionCatalog.load_missions("no_such_arena").size(), 0, "no file -> no missions")


func test_bad_data_rejected() -> void:
	var bad: Dictionary = {"missions": [
		{"id": "a", "kind": "fly_to_moon", "text": {"pl": "x", "en": "x"}},
		{"id": "a", "kind": "pick_zone", "text": {"pl": "x"}},
		{"id": "b", "kind": "pickup", "text": {"pl": "x", "en": "x"}},
	]}
	var problems: PackedStringArray = MissionCatalog.validate(bad)
	assert_eq(problems.size(), 5, "kind, repeated id, text, pick_zone pos, pickup kind: %s" % str(problems))
	assert_eq(MissionCatalog.validate({}).size(), 1, "empty file rejected")


func test_text_for_fills_question_and_locale() -> void:
	var q := MathQuiz.new()
	q.a = 7
	q.b = 8
	q.answer = 15
	var m: Dictionary = {"text": {"pl": "Wynik: {q}", "en": "Answer: {q}"}}
	assert_eq(MissionCatalog.text_for(m, q, "pl"), "Wynik: 7 + 8", "pl")
	assert_eq(MissionCatalog.text_for(m, q, "en"), "Answer: 7 + 8", "en")
	assert_eq(MissionCatalog.text_for({"text": {"pl": "Jedź", "en": "Go"}}, null, "pl"), "Jedź", "no quiz")
