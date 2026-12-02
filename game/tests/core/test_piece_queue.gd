extends GutTest

const SAMPLE := 50

func _seq(seed: int, n: int) -> Array[int]:
	var q := PieceQueue.new(seed)
	var out: Array[int] = []
	for i in n:
		out.append(q.pop())
	return out


func test_same_seed_same_sequence() -> void:
	assert_eq(_seq(42, SAMPLE), _seq(42, SAMPLE))


func test_different_seeds_differ() -> void:
	assert_ne(_seq(1, SAMPLE), _seq(2, SAMPLE))


func test_each_bag_has_all_kinds() -> void:
	var s: Array[int] = _seq(7, PieceDefs.KIND_COUNT * 7)
	for b in 7:
		var bag: Array = s.slice(b * PieceDefs.KIND_COUNT, (b + 1) * PieceDefs.KIND_COUNT)
		bag.sort()
		assert_eq(bag, range(PieceDefs.KIND_COUNT))


func test_peek_does_not_consume() -> void:
	var q := PieceQueue.new(5)
	var p: Array[int] = q.peek(10)
	assert_eq(p.size(), 10)
	assert_eq(q.peek(10), p)
	assert_eq(q.pop(), p[0])
	assert_eq(q.pop(), p[1])


func test_inject_front() -> void:
	var q := PieceQueue.new(5)
	var p: Array[int] = q.peek(3)
	q.inject_front(PieceDefs.Kind.Z)
	assert_eq(q.pop(), PieceDefs.Kind.Z)
	assert_eq(q.pop(), p[0])
