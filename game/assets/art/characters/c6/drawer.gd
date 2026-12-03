extends CharacterDrawer
## c6 Mushroom witch: spotted cap, stalk body, ladle. Accent = cap rim band.


func _body() -> void:
	var b: float = p.bob
	var sw: float = p.sway
	var slump: float = p.slump
	var cap_x: float = sw * 1.5 - 4.0 * slump
	var cap_y: float = -58.0 + b + 6.0 * slump
	var hand := Vector2(24, -34 - 30.0 * float(p.arm) - 4.0 * float(p.cheer) + 10.0 * slump)
	# ladle
	limb(hand + Vector2(-2, 14), hand + Vector2(3, -22), 2.5, pal.extra.darkened(0.35))
	ell(hand + Vector2(3, -26), 7, 5, pal.extra)
	v.draw_circle(hand + Vector2(1, -30 - 3.0 * sin(float(p.t) * 4.0)), 2.6, Color(0.6, 0.9, 0.5, 0.9))
	# feet, stalk, apron
	ell(Vector2(-8, -2), 7, 3.5, pal.skin)
	ell(Vector2(8, -2), 7, 3.5, pal.skin)
	poly(PackedVector2Array([Vector2(-13, -52 + b), Vector2(13, -52 + b), Vector2(19, -6), Vector2(-19, -6)]), pal.second)
	poly(PackedVector2Array([Vector2(-11, -34 + b), Vector2(11, -34 + b), Vector2(15, -9), Vector2(-15, -9)]), pal.extra)
	ell(Vector2(0, -23 + b), 4, 4, pal.extra.lightened(0.3), 0.0, false)
	# arms
	limb(Vector2(14, -42 + b), hand, 5, pal.second)
	limb(Vector2(-14, -42 + b), Vector2(-22, -26 + 6.0 * slump), 5, pal.second)
	# face under the cap
	eye(Vector2(-6, -43 + b), 2.2)
	eye(Vector2(6, -43 + b), 2.2)
	cheek(Vector2(-10, -39 + b))
	cheek(Vector2(10, -39 + b))
	smile(Vector2(0, -38 + b), 3.0)
	# cap: dome, spots, accent rim
	var dome := PackedVector2Array()
	for i in 17:
		var a: float = PI + PI * i / 16.0
		dome.append(Vector2(cos(a) * 34.0 + cap_x, sin(a) * 28.0 + cap_y))
	ell(Vector2(cap_x, cap_y), 36, 7.5, accent)
	poly(dome, pal.main)
	for s: Vector3 in [Vector3(-16, -14, 5), Vector3(6, -22, 6), Vector3(19, -10, 4.5), Vector3(-3, -8, 3)]:
		ell(Vector2(s.x + cap_x, s.y + cap_y), s.z, s.z * 0.8, pal.second, 0.0, false)
