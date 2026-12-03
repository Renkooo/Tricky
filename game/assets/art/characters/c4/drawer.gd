extends CharacterDrawer
## c4 Stone builder: gentle golem with a hammer. Accent = neckerchief.


func _body() -> void:
	var b: float = p.bob * 0.6
	var slump: float = p.slump
	var hand := Vector2(31, -38 - 30.0 * float(p.arm) - 3.0 * float(p.cheer) + 10.0 * slump)
	# hammer
	limb(hand + Vector2(-1, 14), hand + Vector2(4, -22), 4, pal.extra.darkened(0.5))
	poly(PackedVector2Array([hand + Vector2(-6, -30), hand + Vector2(16, -26), hand + Vector2(14, -14), hand + Vector2(-8, -18)]), pal.main.darkened(0.15))
	# legs, torso
	ell(Vector2(-12, -8), 11, 9, pal.main)
	ell(Vector2(12, -8), 11, 9, pal.main)
	poly(PackedVector2Array([Vector2(-24, -24 + b), Vector2(-18, -58 + b), Vector2(18, -58 + b), Vector2(24, -24 + b),
			Vector2(17, -10), Vector2(-17, -10)]), pal.main)
	poly(PackedVector2Array([Vector2(-18, -58 + b), Vector2(18, -58 + b), Vector2(14, -50 + b), Vector2(-14, -50 + b)]), pal.second, false)
	v.draw_polyline(PackedVector2Array([Vector2(-6, -30 + b), Vector2(-2, -36 + b), Vector2(-5, -42 + b)]), INK, 1.3)
	ell(Vector2(-15, -52 + b), 6, 3, pal.skin, 0.0, false)  # moss patch
	ell(Vector2(13, -22), 5, 2.5, pal.skin, 0.0, false)
	# arms
	limb(Vector2(-22, -52 + b), Vector2(-30, -26 + 6.0 * slump), 10, pal.main)
	limb(Vector2(22, -52 + b), hand, 10, pal.main)
	ell(hand, 7, 6.5, pal.second)
	# head
	poly(PackedVector2Array([Vector2(-15, -60 + b), Vector2(-17, -77 + b), Vector2(-10, -84 + b), Vector2(10, -84 + b),
			Vector2(17, -77 + b), Vector2(15, -60 + b)]), pal.main)
	poly(PackedVector2Array([Vector2(-10, -84 + b), Vector2(10, -84 + b), Vector2(14, -80 + b), Vector2(-14, -80 + b)]), pal.second, false)
	for e: Vector2 in [Vector2(-6, -71 + b), Vector2(6, -71 + b)]:
		glow(e, 6.0, pal.extra)
		eye(e, 2.4)
	smile(Vector2(0, -67 + b), 3.0)
	for i in 3:  # moss tuft
		poly(PackedVector2Array([Vector2(-4 + i * 4, -84 + b), Vector2(-5 + i * 4 + float(p.sway) * 2.0, -93 + b), Vector2(-1 + i * 4, -84 + b)]), pal.skin)
	# neckerchief (accent)
	poly(PackedVector2Array([Vector2(-15, -60 + b), Vector2(15, -60 + b), Vector2(0, -42 + b)]), accent)
	ell(Vector2(0, -59 + b), 4, 3, accent.darkened(0.2))
