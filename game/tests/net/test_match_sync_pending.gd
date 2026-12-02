extends GutTest
## Host messages that arrive before Match.configure are dropped by Match.reset / Net.leave.


func test_reset_drops_pending() -> void:
	Match.reset()
	var hits: Array[int] = []
	Net.match_sync._when_ready(func() -> void: hits.append(1))  # not configured -> queued
	Match.reset()
	Net.match_sync.flush_pending()
	assert_eq(hits.size(), 0)
	Net.match_sync._when_ready(func() -> void: hits.append(2))
	Net.leave()
	Net.match_sync.flush_pending()
	assert_eq(hits.size(), 0)
