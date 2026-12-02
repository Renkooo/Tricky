extends GutTest


func test_no_repeat_before_delay() -> void:
	var t := DasTimer.new(0.17, 0.05)
	t.press()
	assert_eq(t.step(0.16), 0)


func test_first_repeat_at_delay_then_interval() -> void:
	var t := DasTimer.new(0.17, 0.05)
	t.press()
	assert_eq(t.step(0.17), 1)
	assert_eq(t.step(0.04), 0)
	assert_eq(t.step(0.01), 1)
	assert_eq(t.step(0.10), 2)


func test_release_stops_repeats() -> void:
	var t := DasTimer.new(0.17, 0.05)
	t.press()
	t.release()
	assert_eq(t.step(1.0), 0)


func test_press_restarts() -> void:
	var t := DasTimer.new(0.17, 0.05)
	t.press()
	t.step(0.3)
	t.press()
	assert_eq(t.step(0.1), 0)
