## Solo tournament progress (T-063, specs/game-design.md §1.2): which fight comes next, the stars
## won so far, the fighting time and the best finished run. Saved inside `profile.json`.
## Stars per won fight: 3, minus 1 when a round was not won, minus 1 when it took more than one try.
## Pure `RefCounted` — zero scene-tree dependencies.
## Public: `FIGHTS`, `MAX_STARS`, `stars`, `failed_tries`, `time_s`, `best_stars`, `best_time_s`,
## `new_record`, `fight()`, `is_complete()`, `is_started()`, `has_record()`, `total_stars()`,
## `record_win(rounds_dropped, fight_s) -> stars`, `record_loss(fight_s)`, `restart()`, `to_dict()`,
## `from_dict(d)`, static `stars_for(rounds_dropped, failed_tries)`, `time_text(seconds)`.
class_name TournamentProgress
extends RefCounted

const FIGHTS: int = 5
const MAX_STARS: int = 3

## Stars of the fights won in this run, in ladder order (its size = the next fight's index).
var stars: PackedInt32Array = PackedInt32Array()
## Lost or abandoned tries of the current fight.
var failed_tries: int = 0
## Fighting time of this run, lost tries included.
var time_s: float = 0.0
var best_stars: int = 0
var best_time_s: float = 0.0
## The run just finished beat the record (not saved: only its own finish screen shows it).
var new_record: bool = false


## Index of the next fight; `FIGHTS` once the tournament is won.
func fight() -> int:
	return stars.size()


func is_complete() -> bool:
	return stars.size() >= FIGHTS


func is_started() -> bool:
	return not stars.is_empty() or failed_tries > 0


func has_record() -> bool:
	return best_stars > 0


func total_stars() -> int:
	var sum: int = 0
	for s: int in stars:
		sum += s
	return sum


static func stars_for(rounds_dropped: int, tries_failed: int) -> int:
	return MAX_STARS - (1 if rounds_dropped > 0 else 0) - (1 if tries_failed > 0 else 0)


## The current fight is won: moves on to the next one and returns the stars it gave.
func record_win(rounds_dropped: int, fight_s: float) -> int:
	if is_complete():
		return 0
	var won: int = stars_for(rounds_dropped, failed_tries)
	stars.append(won)
	failed_tries = 0
	time_s += maxf(0.0, fight_s)
	if is_complete():
		_update_record()
	return won


## Lost, drawn or abandoned: the same fight again, for at most 2 stars.
func record_loss(fight_s: float) -> void:
	if is_complete():
		return
	failed_tries += 1
	time_s += maxf(0.0, fight_s)


## A new run from the first fight; the record stays.
func restart() -> void:
	stars = PackedInt32Array()
	failed_tries = 0
	time_s = 0.0
	new_record = false


## More stars win; with equal stars the shorter fighting time does.
func _update_record() -> void:
	var total: int = total_stars()
	new_record = total > best_stars or (total == best_stars and time_s < best_time_s)
	if new_record:
		best_stars = total
		best_time_s = time_s


func to_dict() -> Dictionary:
	return {
		"stars": Array(stars), "failed_tries": failed_tries, "time_s": time_s,
		"best_stars": best_stars, "best_time_s": best_time_s,
	}


func from_dict(d: Dictionary) -> void:
	restart()
	var saved: Variant = d.get("stars", [])
	if saved is Array:
		for s: Variant in (saved as Array).slice(0, FIGHTS):
			stars.append(clampi(int(s), 1, MAX_STARS) if (s is float or s is int) else 1)
	failed_tries = maxi(0, int(d.get("failed_tries", 0)))
	time_s = maxf(0.0, float(d.get("time_s", 0.0)))
	best_stars = clampi(int(d.get("best_stars", 0)), 0, FIGHTS * MAX_STARS)
	best_time_s = maxf(0.0, float(d.get("best_time_s", 0.0)))


## `m:ss`
static func time_text(seconds: float) -> String:
	var s: int = roundi(seconds)
	return "%d:%02d" % [s / 60, s % 60]
