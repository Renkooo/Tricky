extends GutTest


func test_lives_lose_and_out() -> void:
	var l := LivesComponent.new()
	l.setup([1, 2] as Array[int], 2)
	watch_signals(l)
	l.lose_life(1)
	assert_signal_emitted_with_parameters(l, "life_lost", [1, 1])
	assert_signal_not_emitted(l, "out_of_lives")
	l.lose_life(1)
	assert_signal_emitted_with_parameters(l, "out_of_lives", [1])
	l.lose_life(1)  # ignored
	assert_signal_emit_count(l, "life_lost", 2)
	assert_eq(l.alive_players(), [2] as Array[int])


func test_finish_needs_hold_and_resets() -> void:
	var f := FinishLineWatcher.new()
	f.setup(10.0, 3.0)
	watch_signals(f)
	f.update(0, 10.0, 2.0)
	assert_true(f.is_holding(0))
	assert_almost_eq(f.hold_left(0), 1.0, 0.001)
	f.update(0, 9.0, 0.1)  # dropped below: reset
	assert_false(f.is_holding(0))
	f.update(0, 11.0, 2.9)
	assert_signal_not_emitted(f, "reached")
	f.update(0, 11.0, 0.2)
	assert_signal_emit_count(f, "reached", 1)
	f.update(0, 11.0, 5.0)
	assert_signal_emit_count(f, "reached", 1)


func test_laser_shared_lower_clamp_and_shift() -> void:
	var w := LaserWatcher.new()
	w.setup(7.0, 5.0)
	w.lower()
	w.lower()
	w.lower()
	assert_eq(w.row(), 5.0)  # clamped at the floor
	assert_eq(w.row(2), 3.0)  # tower shifted up 2 sees it lower
	assert_false(w.touches(5.0))  # resting exactly on the line is allowed
	assert_false(w.touches(5.1))  # within tilt tolerance
	assert_true(w.touches(5.5))
	assert_false(w.touches(4.0))
	assert_true(w.touches(4.5, 1))


func test_piece_counter() -> void:
	var c := PieceCounter.new()
	c.setup([0] as Array[int], 2)
	c.add(0)
	assert_false(c.is_done(0))
	c.add(0)
	assert_true(c.is_done(0))
	assert_eq(c.placed(0), 2)


func test_round_scorer_default_and_custom() -> void:
	var r: Array[int] = [4, 2, 7, 1, 5]
	var p: Dictionary[int, int] = RoundScorer.points_for(r)
	assert_eq(p, {4: 3, 2: 2, 7: 1, 1: 0, 5: 0})
	assert_eq(RoundScorer.points_for([9, 8] as Array[int], [5] as Array[int]), {9: 5, 8: 0})
