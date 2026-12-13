## T-054: `MathQuiz` ranges per level, 3 distinct non-negative choices, determinism.
extends TestCase


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func test_levels_stay_in_range_and_choices_are_valid() -> void:
	var rng: RandomNumberGenerator = _rng(42)
	for level: int in range(MathQuiz.MIN_LEVEL, MathQuiz.MAX_LEVEL + 1):
		for _i: int in 200:
			var q: MathQuiz = MathQuiz.make(level, rng)
			var limit: int = 20 if level == 1 else (30 if level == 4 else 100)
			assert_true(q.answer >= 0 and q.answer <= 100, "answer in range: %s" % q.equation())
			assert_true(maxi(q.a, q.answer) <= limit, "level %d operands: %s" % [level, q.equation()])
			assert_eq(q.choices.size(), MathQuiz.CHOICES, "3 choices")
			assert_eq(q.choices[q.correct_index], q.answer, "answer at correct_index")
			var seen: Dictionary = {}
			for c: int in q.choices:
				assert_true(c >= 0, "non-negative choice")
				seen[c] = true
			assert_eq(seen.size(), MathQuiz.CHOICES, "distinct choices: %s" % str(q.choices))


func test_equation_is_correct() -> void:
	var rng: RandomNumberGenerator = _rng(7)
	for level: int in range(1, 5):
		for _i: int in 100:
			var q: MathQuiz = MathQuiz.make(level, rng)
			var v: int = 0
			match q.op:
				"+":
					v = q.a + q.b
				"-":
					v = q.a - q.b
				"×":
					v = q.a * q.b
				":":
					v = q.a / q.b
					assert_eq(q.a % q.b, 0, "division without remainder")
			assert_eq(v, q.answer, q.equation())


func test_same_seed_same_question() -> void:
	var a: MathQuiz = MathQuiz.make(3, _rng(99))
	var b: MathQuiz = MathQuiz.make(3, _rng(99))
	assert_eq(a.equation(), b.equation(), "deterministic")
	assert_eq(a.choices, b.choices, "same choices")


func test_answer_range_for_knock_goals() -> void:
	var rng: RandomNumberGenerator = _rng(5)
	for level: int in range(1, 5):
		for _i: int in 50:
			var q: MathQuiz = MathQuiz.make(level, rng, 1, 6)
			assert_true(q.answer >= 1 and q.answer <= 6, "1..6: %s" % q.equation())
