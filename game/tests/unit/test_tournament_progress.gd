## Unit tests for `TournamentProgress` (T-063): stars, tries, record, saving inside the profile.
extends TestCase

const PROFILE_PATH: String = "user://test_tournament_profile.json"


func after_each() -> void:
	if FileAccess.file_exists(PROFILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE_PATH))


func _finish(run: TournamentProgress, rounds_dropped: int, fight_s: float) -> void:
	run.restart()
	for i: int in TournamentProgress.FIGHTS:
		run.record_win(rounds_dropped, fight_s)


func test_stars_drop_for_a_lost_round_and_for_another_try() -> void:
	var run: TournamentProgress = TournamentProgress.new()
	assert_eq(run.record_win(0, 60.0), 3, "clean win on the first try")
	assert_eq(run.record_win(1, 60.0), 2, "one round lost")
	run.record_loss(30.0)
	run.record_loss(30.0)
	assert_eq(run.fight(), 2, "a loss keeps the same fight")
	assert_eq(run.record_win(0, 60.0), 2, "clean win after lost tries")
	assert_eq(run.failed_tries, 0, "tries start again with the next fight")
	run.record_loss(10.0)
	assert_eq(run.record_win(2, 60.0), 1, "a win always gives a star")
	assert_near(run.time_s, 310.0, 0.01, "lost tries count into the time")


func test_record_prefers_stars_then_time() -> void:
	var run: TournamentProgress = TournamentProgress.new()
	_finish(run, 1, 60.0)
	assert_true(run.is_complete() and run.new_record, "the first finished run is the record")
	assert_eq(run.best_stars, 10, "best stars")
	_finish(run, 1, 70.0)
	assert_false(run.new_record, "same stars, slower")
	_finish(run, 1, 50.0)
	assert_true(run.new_record, "same stars, faster")
	_finish(run, 0, 90.0)
	assert_true(run.new_record, "more stars beat a shorter time")
	assert_near(run.best_time_s, 450.0, 0.01, "best time belongs to the best run")
	assert_eq(run.record_win(0, 1.0), 0, "nothing to win after the finish")
	run.restart()
	assert_eq(run.fight(), 0, "a new run starts with the first fight")
	assert_eq(run.best_stars, 15, "the record stays")


func test_profile_keeps_the_run_and_survives_damaged_data() -> void:
	var store: ProfileStore = ProfileStore.new(PROFILE_PATH)
	store.tournament.record_win(1, 42.0)
	store.tournament.record_loss(8.0)
	assert_true(store.save(), "saved")
	var again: ProfileStore = ProfileStore.new(PROFILE_PATH)
	assert_true(again.load_from_disk(), "loaded")
	assert_eq(again.tournament.stars, PackedInt32Array([2]), "stars kept")
	assert_eq(again.tournament.failed_tries, 1, "tries kept")
	assert_near(again.tournament.time_s, 50.0, 0.01, "time kept")
	again.from_dict({"tournament": {"stars": [9, "x", -2, 1, 1, 1, 1], "failed_tries": -3}})
	assert_eq(again.tournament.stars, PackedInt32Array([3, 1, 1, 1, 1]), "stars clamped, no sixth fight")
	assert_eq(again.tournament.failed_tries, 0, "tries clamped")
	again.from_dict({"tournament": "broken"})
	assert_eq(again.tournament.fight(), 0, "wrong type starts over")
	assert_eq(TournamentProgress.time_text(125.0), "2:05", "m:ss")
