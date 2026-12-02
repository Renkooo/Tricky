extends GutTest

const MAP := "race_meadow_narrow"


func _scheduler(seed_value: int = 7, towers: int = 2) -> ChaosScheduler:
	var sched := ChaosScheduler.new()
	add_child_autofree(sched)
	var ctx := MatchContext.new()
	ctx.player_ids = [0, 1] as Array[int]
	ctx.seed_value = seed_value
	sched.setup(null, ctx)
	for pid in towers:
		var t := Tower.new()
		add_child_autofree(t)
		t.setup(pid, Registry.maps[MAP], RuleSet.new(), 5)
		var rt := SpellRuntime.new()
		t.add_child(rt)
		rt.setup(t)
		sched.towers[pid] = t
		sched.runtimes[pid] = rt
	return sched


func test_catalog_loaded() -> void:
	assert_eq(Registry.chaos.size(), 9)
	assert_true(Registry.chaos.has("meteor"))


func test_warning_three_seconds_before_start_and_interval_in_range() -> void:
	var sched := _scheduler()
	var rec := {"warned": -1.0, "in_s": 0.0}
	var t: float = 0.0
	sched.warning.connect(func(_id: String, in_s: float, _p: Dictionary) -> void:
		rec.warned = rec.t if rec.has("t") else 0.0
		rec.in_s = in_s)
	var first: String = sched._next_id
	var planned: float = sched._countdown
	var prev: float = planned
	while t < 30.0:
		rec["t"] = t
		sched.tick(0.05)
		t += 0.05
		if sched._countdown > prev:  # replanned = the event started
			break
		prev = sched._countdown
	assert_between(planned, 10.0, 15.0)
	assert_almost_eq(float(rec.in_s), 3.0, 0.06)
	assert_almost_eq(t - float(rec.warned), 3.0, 0.11)
	assert_ne(first, "")


func test_sequence_deterministic_for_seed() -> void:
	var a: Array[String] = []
	var b: Array[String] = []
	for out: Array[String] in [a, b]:
		var s := _scheduler(42)
		for i in 6:
			out.append(s._next_id + str(snappedf(s._countdown, 0.001)))
			s._plan_next()
	assert_eq(a, b)


func test_disabled_events_never_picked() -> void:
	var sched := _scheduler()
	for id: String in sched.events:
		sched.events[id] = sched.events[id].duplicate()
		sched.events[id].enabled = id == "growth"
	for i in 30:
		sched._plan_next()
		assert_eq(sched._next_id, "growth")
	sched.events["growth"].enabled = false
	sched._plan_next()
	assert_eq(sched._next_id, "")


func test_control_swap_needs_two_players() -> void:
	var ev: ChaosEvent = load(Registry.chaos.control_swap.script).new()
	assert_false(ev.can_run([0] as Array[int]))
	var p: Dictionary = ev.make_params(RandomNumberGenerator.new(), [0, 1, 2] as Array[int])
	assert_ne(p.a, p.b)


func test_every_event_applies_and_reverts() -> void:
	var sched := _scheduler(1, 2)
	for id: String in sched.events:
		var params: Dictionary = sched._script(id).make_params(sched._rng, [0, 1] as Array[int])
		if id == "meteor":
			params["target"] = 0
		sched._on_started(id, params)
		if id == "material_swap" or id == "growth" or id == "wind":
			assert_true(sched._active.has(id), id)
		sched._on_ended(id)
		assert_false(sched._active.has(id), id)
	assert_eq(sched.get_hud_state().active.size(), 0)


func test_state_restored_after_revert() -> void:
	var sched := _scheduler(1, 1)
	var tower: Tower = sched.towers[0]
	sched._on_started("low_gravity", {})
	assert_eq(tower._chaos.gravity_scale, 0.35)
	sched._on_ended("low_gravity")
	assert_eq(tower._chaos.gravity_scale, 1.0)
	sched._on_started("growth", {})
	assert_eq(tower._chaos.piece_scale, 1.1)
	sched._on_ended("growth")
	assert_eq(tower._chaos.piece_scale, 1.0)
	sched._on_started("tilt", {"dir": 1})
	var tilt: Node = sched._active.tilt.ctxs[0].state.get("tilt")
	assert_not_null(tilt)
	sched._on_ended("tilt")
	assert_false(is_instance_valid(tilt))
	sched._on_started("wind", {"side": "right"})
	assert_eq(tower.spell_state.wind_accel > 0.0, true)
	sched._on_ended("wind")
	assert_eq(tower.spell_state.wind_accel, 0.0)
	sched._on_started("earthquake", {})
	assert_true(sched.runtimes[0]._active.has("earthquake"))
	sched._on_ended("earthquake")
	assert_false(sched.runtimes[0]._active.has("earthquake"))
