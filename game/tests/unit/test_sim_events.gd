## SimEventSchema: accept/reject, normalization, envelope JSON round trip deep-equal incl. types.
extends TestCase

const HIT: Dictionary = {"target": 1, "dmg": 32, "hp_after": 63, "pos": Vector3(1.5, 0.25, -4.0),
	"source": "ram"}


func test_valid_event_accepted() -> void:
	assert_eq(SimEventSchema.validate(&"hit_confirmed", HIT), PackedStringArray(), "hit is valid")
	assert_eq(SimEventSchema.validate(&"round_over", {"winner_slot": -1, "host_wins": 1,
		"guest_wins": 1, "match_over": false}), PackedStringArray(), "draw round_over valid")


func test_invalid_events_rejected() -> void:
	assert_eq(SimEventSchema.validate(&"nope", {}).size(), 1, "unknown kind")
	var missing: Dictionary = HIT.duplicate()
	missing.erase("dmg")
	assert_eq(SimEventSchema.validate(&"hit_confirmed", missing).size(), 1, "missing field")
	var extra: Dictionary = HIT.duplicate()
	extra["bonus"] = 1
	assert_eq(SimEventSchema.validate(&"hit_confirmed", extra).size(), 1, "unexpected field")
	var wrong: Dictionary = HIT.duplicate()
	wrong["dmg"] = 32.0
	assert_eq(SimEventSchema.validate(&"hit_confirmed", wrong).size(), 1, "float where int expected")
	wrong["dmg"] = 32
	wrong["pos"] = Vector3(NAN, 0.0, 0.0)
	assert_eq(SimEventSchema.validate(&"hit_confirmed", wrong).size(), 1, "non-finite vec3")


func test_normalize_coerces_json_types() -> void:
	var from_json: Dictionary = {"target": 1.0, "dmg": 32.0, "hp_after": 63.0,
		"pos": [1.5, 0.25, -4.0], "source": &"ram", "junk": true}
	var n: Dictionary = SimEventSchema.normalize(&"hit_confirmed", from_json)
	_assert_deep_typed(n, HIT, "normalized JSON data")
	assert_eq(SimEventSchema.normalize(&"round_over", {"match_over": 1.0})["match_over"], true,
		"bool from JSON number")


func test_envelope_json_round_trip_is_deep_equal_with_types() -> void:
	var local: Dictionary = SimEventSchema.make_envelope("8f9c2a1e", 7, 1234, &"hit_confirmed", HIT)
	var text: String = JSON.stringify(SimEventSchema.envelope_to_wire(local))
	var json: JSON = JSON.new()
	assert_eq(json.parse(text), OK, "wire JSON parses")
	var remote: Dictionary = SimEventSchema.parse_envelope(json.data)
	_assert_deep_typed(remote, local, "envelope")
	assert_eq(SimEventSchema.parse_envelope({"kind": "hit_confirmed"}), {}, "malformed -> empty")


func test_every_kind_has_a_category() -> void:
	for kind: StringName in SimEventSchema.KINDS:
		assert_true(SimEventSchema.CATEGORY.has(kind), "%s has a FlightRecorder category" % kind)


func _assert_deep_typed(actual: Dictionary, expected: Dictionary, label: String) -> void:
	assert_eq(actual.size(), expected.size(), "%s: same key count" % label)
	for key: Variant in expected:
		if not assert_true(actual.has(key), "%s: has %s" % [label, str(key)]):
			continue
		if expected[key] is Dictionary:
			_assert_deep_typed(actual[key], expected[key], "%s.%s" % [label, str(key)])
		else:
			assert_eq(actual[key], expected[key], "%s.%s (value + type)" % [label, str(key)])
