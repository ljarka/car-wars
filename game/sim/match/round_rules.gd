## Pure Best-of-3 round & tiebreak rules (specs/game-design.md §8, T-017a).
## Decides KO winner, timeout winner by HP percentage, Sudden Death trigger, drawn round,
## 5-round cap, and total-damage match tiebreak. Zero scene dependencies.
## Public (static): `DRAW`, `Reason`, `ko_winner(hp0, hp1)`, `timeout_winner(...)`,
## `apply_round_result(wins, winner, round_index, total_damage, wins_needed, max_rounds)`.
class_name RoundRules
extends RefCounted

const DRAW: int = -1
const PCT_EPS: float = 0.0001

enum Reason { NONE, KO, TIMEOUT_HP, SUDDEN_DEATH_HP, DRAW, MAX_ROUNDS_DAMAGE }


## Checks whether one or both cars have reached 0 HP.
static func ko_winner(hp0: int, hp1: int) -> Dictionary:
	var dead0: bool = hp0 <= 0
	var dead1: bool = hp1 <= 0
	if dead0 and dead1:
		return {"decided": true, "winner": DRAW, "reason": Reason.DRAW}
	if dead0:
		return {"decided": true, "winner": 1, "reason": Reason.KO}
	if dead1:
		return {"decided": true, "winner": 0, "reason": Reason.KO}
	return {"decided": false, "winner": DRAW, "reason": Reason.NONE}


## Resolves round timeout by HP percentage; exact tie starts Sudden Death once, then draws.
static func timeout_winner(hp0: int, max0: int, hp1: int, max1: int,
		in_sudden_death: bool) -> Dictionary:
	var pct0: float = clampf(float(hp0) / maxf(float(max0), 1.0), 0.0, 1.0)
	var pct1: float = clampf(float(hp1) / maxf(float(max1), 1.0), 0.0, 1.0)
	var diff: float = pct0 - pct1
	if absf(diff) > PCT_EPS:
		var w: int = 0 if diff > 0.0 else 1
		var r: Reason = Reason.SUDDEN_DEATH_HP if in_sudden_death else Reason.TIMEOUT_HP
		return {"decided": true, "start_sudden_death": false, "winner": w, "reason": r}
	if not in_sudden_death:
		return {"decided": false, "start_sudden_death": true, "winner": DRAW, "reason": Reason.NONE}
	return {"decided": true, "start_sudden_death": false, "winner": DRAW, "reason": Reason.DRAW}


## Applies a round winner (`0`, `1`, or `DRAW`) and checks Best-of-3 win / `max_rounds` cap.
static func apply_round_result(wins: PackedInt32Array, winner: int, round_index: int,
		total_damage: PackedInt32Array, wins_needed: int = 2, max_rounds: int = 5) -> Dictionary:
	var host_wins: int = wins[0] + (1 if winner == 0 else 0)
	var guest_wins: int = wins[1] + (1 if winner == 1 else 0)
	if host_wins >= wins_needed:
		return {"host_wins": host_wins, "guest_wins": guest_wins, "match_over": true,
				"match_winner": 0, "tiebreak": false}
	if guest_wins >= wins_needed:
		return {"host_wins": host_wins, "guest_wins": guest_wins, "match_over": true,
				"match_winner": 1, "tiebreak": false}
	if round_index + 1 >= max_rounds:
		var mw: int = DRAW
		var tiebreak: bool = false
		if host_wins > guest_wins:
			mw = 0
		elif guest_wins > host_wins:
			mw = 1
		else:
			tiebreak = true
			if total_damage[0] > total_damage[1]:
				mw = 0
			elif total_damage[1] > total_damage[0]:
				mw = 1
		return {"host_wins": host_wins, "guest_wins": guest_wins, "match_over": true,
				"match_winner": mw, "tiebreak": tiebreak}
	return {"host_wins": host_wins, "guest_wins": guest_wins, "match_over": false,
			"match_winner": DRAW, "tiebreak": false}
