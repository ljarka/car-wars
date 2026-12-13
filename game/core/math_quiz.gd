## 2nd-grade math question for Mission Mode (T-054): one equation, its answer and 3 distinct answer
## choices (the right one + typical mistakes: ±1, ±2, ±10) in a seeded random order.
## Levels: 1 add/sub ≤ 20 · 2 full tens ≤ 100 · 3 add/sub ≤ 100 · 4 multiplication/division ≤ 30.
## Pure `RefCounted`, deterministic for a seeded `RandomNumberGenerator`.
## Public: `MIN_LEVEL`, `MAX_LEVEL`, `a`, `b`, `op`, `answer`, `choices`, `correct_index`,
## static `make(level, rng, min_answer := 0, max_answer := 100) -> MathQuiz`, `text()`, `equation()`,
## static `clamp_level(level)`.
class_name MathQuiz
extends RefCounted

const MIN_LEVEL: int = 1
const MAX_LEVEL: int = 4
const CHOICES: int = 3
const MAX_TRIES: int = 64
const MISTAKES: Array[int] = [1, -1, 2, -2, 10, -10]

var a: int = 0
var b: int = 0
var op: String = "+"
var answer: int = 0
var choices: PackedInt32Array = PackedInt32Array()
var correct_index: int = 0


static func clamp_level(level: int) -> int:
	return clampi(level, MIN_LEVEL, MAX_LEVEL)


## A question of `level` whose answer lies in [`min_answer`, `max_answer`] (e.g. "knock N lamps"
## needs 1..6). Falls back to a small addition when the level cannot fit the range.
static func make(level: int, rng: RandomNumberGenerator, min_answer: int = 0,
		max_answer: int = 100) -> MathQuiz:
	var q := MathQuiz.new()
	var lvl: int = clamp_level(level)
	for _i: int in MAX_TRIES:
		q._roll(lvl, rng)
		if q.answer >= min_answer and q.answer <= max_answer:
			q._make_choices(rng)
			return q
	q._fallback(rng, maxi(0, min_answer), maxi(min_answer, max_answer))
	q._make_choices(rng)
	return q


## "7 + 8"
func text() -> String:
	return "%d %s %d" % [a, op, b]


## "7 + 8 = 15"
func equation() -> String:
	return "%s = %d" % [text(), answer]


func _roll(level: int, rng: RandomNumberGenerator) -> void:
	var add: bool = rng.randi_range(0, 1) == 0
	match level:
		1:
			var total: int = rng.randi_range(2, 20)
			var part: int = rng.randi_range(1, total - 1)
			_set_add_or_sub(add, part, total - part, total)
		2:
			var total_t: int = rng.randi_range(2, 10)
			var part_t: int = rng.randi_range(1, total_t - 1)
			_set_add_or_sub(add, part_t * 10, (total_t - part_t) * 10, total_t * 10)
		3:
			var total3: int = rng.randi_range(21, 100)
			var part3: int = rng.randi_range(3, total3 - 3)
			_set_add_or_sub(add, part3, total3 - part3, total3)
		_:
			var x: int = rng.randi_range(2, 10)
			var y: int = rng.randi_range(1, maxi(1, 30 / x))
			if add:  # multiplication
				a = x
				b = y
				op = "×"
				answer = x * y
			else:  # division (Polish notation ":")
				a = x * y
				b = x
				op = ":"
				answer = y


## add: `p + q = total`; sub: `total - p = q`.
func _set_add_or_sub(add: bool, p: int, q_part: int, total: int) -> void:
	if add:
		a = p
		b = q_part
		op = "+"
		answer = total
	else:
		a = total
		b = p
		op = "-"
		answer = q_part


func _fallback(rng: RandomNumberGenerator, lo: int, hi: int) -> void:
	answer = rng.randi_range(lo, hi)
	a = rng.randi_range(0, answer)
	b = answer - a
	op = "+"


func _make_choices(rng: RandomNumberGenerator) -> void:
	var wrong: Array[int] = []
	var offsets: Array[int] = MISTAKES.duplicate()
	for i: int in range(offsets.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t: int = offsets[i]
		offsets[i] = offsets[j]
		offsets[j] = t
	for off: int in offsets:
		var v: int = answer + off
		if v >= 0 and not wrong.has(v) and wrong.size() < CHOICES - 1:
			wrong.append(v)
	var extra: int = 3
	while wrong.size() < CHOICES - 1:
		if not wrong.has(answer + extra):
			wrong.append(answer + extra)
		extra += 1
	correct_index = rng.randi_range(0, CHOICES - 1)
	choices = PackedInt32Array()
	var w: int = 0
	for i: int in CHOICES:
		if i == correct_index:
			choices.append(answer)
		else:
			choices.append(wrong[w])
			w += 1
