## Unit tests for pure Best-of-3 `RoundRules` (T-017a, specs/game-design.md §8).
extends TestCase


func test_ko_winner_table() -> void:
	var alive: Dictionary = RoundRules.ko_winner(50, 80)
	assert_false(alive["decided"], "both alive")
	var p0: Dictionary = RoundRules.ko_winner(40, 0)
	assert_true(p0["decided"], "p1 KO")
	assert_eq(p0["winner"], 0, "p0 wins")
	assert_eq(p0["reason"], RoundRules.Reason.KO, "KO reason")
	var p1: Dictionary = RoundRules.ko_winner(0, 12)
	assert_eq(p1["winner"], 1, "p1 wins")
	var both: Dictionary = RoundRules.ko_winner(0, 0)
	assert_true(both["decided"], "double KO decided")
	assert_eq(both["winner"], RoundRules.DRAW, "double KO is draw")
	assert_eq(both["reason"], RoundRules.Reason.DRAW, "draw reason")


func test_timeout_compares_hp_percentage_not_raw_hp() -> void:
	# Crusher (90/165 = 54.5%) vs Viper (60/90 = 66.7%): Viper has higher % despite lower raw HP.
	var res: Dictionary = RoundRules.timeout_winner(90, 165, 60, 90, false)
	assert_true(res["decided"], "decided by percentage")
	assert_false(res["start_sudden_death"], "no sudden death")
	assert_eq(res["winner"], 1, "higher HP percentage wins")
	assert_eq(res["reason"], RoundRules.Reason.TIMEOUT_HP, "timeout reason")


func test_timeout_exact_tie_triggers_sudden_death_then_draws() -> void:
	# 50% vs 50% (different max HP) -> Sudden Death.
	var sd: Dictionary = RoundRules.timeout_winner(50, 100, 45, 90, false)
	assert_false(sd["decided"], "not decided yet")
	assert_true(sd["start_sudden_death"], "starts sudden death")
	# Still tied at end of Sudden Death -> drawn round (no pip).
	var draw: Dictionary = RoundRules.timeout_winner(50, 100, 45, 90, true)
	assert_true(draw["decided"], "decided after sudden death")
	assert_false(draw["start_sudden_death"], "no second sudden death")
	assert_eq(draw["winner"], RoundRules.DRAW, "drawn round")
	assert_eq(draw["reason"], RoundRules.Reason.DRAW, "draw reason")
	# Higher % at end of Sudden Death -> wins with SUDDEN_DEATH_HP reason.
	var sd_win: Dictionary = RoundRules.timeout_winner(80, 100, 45, 90, true)
	assert_eq(sd_win["winner"], 0, "p0 wins sudden death")
	assert_eq(sd_win["reason"], RoundRules.Reason.SUDDEN_DEATH_HP, "sudden death reason")


func test_best_of_3_wins_and_draw_gives_no_pip() -> void:
	var r0: Dictionary = RoundRules.apply_round_result(
			PackedInt32Array([0, 0]), 0, 0, PackedInt32Array([100, 40]), 2, 5)
	assert_eq(r0["host_wins"], 1, "host 1")
	assert_false(r0["match_over"], "match continues")
	var r1: Dictionary = RoundRules.apply_round_result(
			PackedInt32Array([1, 0]), RoundRules.DRAW, 1, PackedInt32Array([160, 100]), 2, 5)
	assert_eq(r1["host_wins"], 1, "draw gives no pip to host")
	assert_eq(r1["guest_wins"], 0, "draw gives no pip to guest")
	assert_false(r1["match_over"], "still ongoing")
	var r2: Dictionary = RoundRules.apply_round_result(
			PackedInt32Array([1, 0]), 0, 2, PackedInt32Array([260, 120]), 2, 5)
	assert_eq(r2["host_wins"], 2, "host reaches 2")
	assert_true(r2["match_over"], "match over at 2 wins")
	assert_eq(r2["match_winner"], 0, "host wins match")


func test_5_round_cap_and_total_damage_tiebreak() -> void:
	# After 5 rounds (index 4), 1-1 -> total damage tiebreak decides.
	var tb: Dictionary = RoundRules.apply_round_result(
			PackedInt32Array([1, 1]), RoundRules.DRAW, 4, PackedInt32Array([310, 420]), 2, 5)
	assert_true(tb["match_over"], "capped at 5 rounds")
	assert_true(tb["tiebreak"], "total-damage tiebreak used")
	assert_eq(tb["match_winner"], 1, "higher total damage wins")
	# 1-0 at round cap -> lead wins without damage tiebreak.
	var lead: Dictionary = RoundRules.apply_round_result(
			PackedInt32Array([1, 0]), RoundRules.DRAW, 4, PackedInt32Array([100, 400]), 2, 5)
	assert_true(lead["match_over"], "capped at 5 rounds")
	assert_false(lead["tiebreak"], "win lead beats damage")
	assert_eq(lead["match_winner"], 0, "host lead wins")
	# Exact tie on wins AND damage -> DRAW.
	var exact: Dictionary = RoundRules.apply_round_result(
			PackedInt32Array([0, 0]), RoundRules.DRAW, 4, PackedInt32Array([200, 200]), 2, 5)
	assert_true(exact["match_over"], "capped at 5 rounds")
	assert_eq(exact["match_winner"], RoundRules.DRAW, "exact tie is draw")
