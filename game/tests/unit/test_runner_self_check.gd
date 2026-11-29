## Proves the runner's checks cannot be silently green (ADR 0006): broken script and scene
## fixtures (stored as .txt so the import/export never sees them) must be detected, and the
## expected-error markers must count engine errors exactly.
extends TestCase

const SCRIPT_FIXTURE: String = "res://tests/fixtures/broken_script.gd.txt"
const SCENE_FIXTURE: String = "res://tests/fixtures/broken_scene.tscn.txt"
const MISSING_RES_FIXTURE: String = "res://tests/fixtures/broken_scene_missing_resource.tscn.txt"
## Measured on 4.6.3: one parse error for the script; 3 errors for the missing ext_resource.
const EXPECTED_SCRIPT_ERRORS: int = 1
const EXPECTED_MISSING_RES_ERRORS: int = 3


func test_broken_script_detected() -> void:
	var source: String = FileAccess.get_file_as_string(SCRIPT_FIXTURE)
	assert_true(source.length() > 0, "fixture readable")
	TestLog.expect_errors_begin()
	var msg: String = LoadChecker.check_script_source(source)
	TestLog.expect_errors_end(EXPECTED_SCRIPT_ERRORS)
	assert_true(msg != "", "broken script must be reported")


func test_valid_script_passes() -> void:
	var msg: String = LoadChecker.check_script_source("extends Node\n\nvar typed: int = 3\n")
	assert_eq(msg, "", "valid script")


func test_untyped_declaration_is_rejected() -> void:
	TestLog.expect_errors_begin()
	var msg: String = LoadChecker.check_script_source("extends Node\n\nvar untyped = 3\n")
	TestLog.expect_errors_end(1)
	assert_true(msg != "", "untyped declaration must not compile")


## Bad parent path: the engine only prints a WARNING, the checker must still fail.
func test_broken_scene_detected() -> void:
	var msg: String = _check_fixture(SCENE_FIXTURE, 0)
	assert_true(msg.contains("warning"), "broken parent path must be reported, got '%s'" % msg)


func test_scene_with_missing_resource_detected() -> void:
	var msg: String = _check_fixture(MISSING_RES_FIXTURE, EXPECTED_MISSING_RES_ERRORS)
	assert_true(msg != "", "missing ext_resource must be reported")


func test_expect_errors_markers_count() -> void:
	TestLog.expect_errors_begin()
	push_error("deliberate error for the marker self-check")
	assert_true(TestLog.expect_errors_end(1), "push_error counted once")


func _check_fixture(fixture: String, expected_errors: int) -> String:
	var tmp: String = "user://selfcheck_%s" % fixture.get_file().trim_suffix(".txt")
	var file: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string(fixture))
	file.close()
	TestLog.expect_errors_begin()
	var msg: String = LoadChecker.check_resource(tmp, ResourceLoader.CACHE_MODE_IGNORE)
	TestLog.expect_errors_end(expected_errors)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	return msg
