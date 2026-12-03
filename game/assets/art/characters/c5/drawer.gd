extends CharacterDrawer
## c5 Cloud spirit: a hovering puff with a wispy tail. Accent = ribbon.


func _body() -> void:
	var h: float = -float(p.float) + float(p.bob)
	var sw: float = p.sway
	var slump: float = p.slump
	var puffs: Array[Vector3] = [Vector3(-15, -34, 15), Vector3(15, -34, 15), Vector3(0, -45, 19), Vector3(0, -26, 17),
			Vector3(-22, -22, 10), Vector3(22, -22, 10)]
	# wispy tail
	for i in 3:
		var c := Vector2(-4 + sw * (3.0 + i * 2.0) + i * 3.0, -14 + h * 0.6 + i * 7.0 * 0.0 - i * 3.0)
		var r: float = 9.0 - i * 2.5
		v.draw_circle(c, r + 1.3, pal.second)
		v.draw_circle(c, r, pal.main)
	# soft outline pass, then body pass
	for pass_i in 2:
		for pf in puffs:
			var c := Vector2(pf.x, pf.y + h + 10.0 * slump * (1.0 if pf.y < -30.0 else 0.0))
			v.draw_circle(c + Vector2(0, 2.0 * (1 - pass_i)), pf.z + 2.0 * (1 - pass_i), pal.second if pass_i == 0 else pal.main)
	v.draw_circle(Vector2(-2, -28 + h), 14, Color(pal.main.lightened(0.5), 0.9))
	# arms (little puffs)
	var hand := Vector2(29, -34 - 30.0 * float(p.arm) - 4.0 * float(p.cheer) + 10.0 * slump + h)
	limb(Vector2(22, -30 + h), hand, 8, pal.main)
	limb(Vector2(-22, -30 + h), Vector2(-30, -26 + h + 8.0 * slump), 8, pal.main)
	# face
	var f := Vector2(0, -40 + h + 6.0 * slump)
	eye(f + Vector2(-7, 0), 2.4)
	eye(f + Vector2(7, 0), 2.4)
	smile(f + Vector2(0, 6), 3.2)
	cheek(f + Vector2(-12, 5), 3.4)
	cheek(f + Vector2(12, 5), 3.4)
	# ribbon (accent) and a floating star
	var rb := Vector2(0, -22 + h)
	poly(PackedVector2Array([rb, rb + Vector2(-12, -5), rb + Vector2(-12, 6)]), accent)
	poly(PackedVector2Array([rb, rb + Vector2(12, -5), rb + Vector2(12, 6)]), accent)
	ell(rb, 3.5, 3.5, accent.darkened(0.2))
	poly(PackedVector2Array([rb + Vector2(-2, 2), rb + Vector2(4, 2), rb + Vector2(8 + sw * 3.0, 17), rb + Vector2(2 + sw * 3.0, 16)]), accent)
	star(v, Vector2(-30, -66 + h + sin(float(p.t) * 2.0) * 3.0), 5.0, pal.extra)
