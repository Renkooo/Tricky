extends CharacterDrawer
## c2 Moth sage: tall robe, dusty wings, lantern. Accent = sash.


func _body() -> void:
	var b: float = p.bob
	var sw: float = p.sway
	var slump: float = p.slump
	var flap: float = sin(float(p.t) * 4.0) * 0.12 * (1.0 - slump) + 0.35 * float(p.arm)
	var wing: Color = Color(pal.second, 0.9)
	# wings behind
	ell(Vector2(-14, -78 + b), 26, 13, wing, -0.7 - flap)
	ell(Vector2(-12, -60 + b), 18, 9, Color(pal.second.darkened(0.12), 0.9), 0.6 + flap)
	v.draw_circle(Vector2(-26, -91 + b - flap * 12.0), 3.0, Color(pal.main, 0.5))
	# robe
	poly(PackedVector2Array([Vector2(-12, -82 + b), Vector2(12, -82 + b), Vector2(22, -4), Vector2(11, 0),
			Vector2(0, -3), Vector2(-11, 0), Vector2(-22, -4)]), pal.main)
	poly(PackedVector2Array([Vector2(-14, -55 + b), Vector2(14, -55 + b), Vector2(15, -48 + b), Vector2(-15, -48 + b)]), accent)
	poly(PackedVector2Array([Vector2(5, -49 + b), Vector2(11, -49 + b), Vector2(12 + sw * 3.0, -26), Vector2(6 + sw * 3.0, -27)]), accent)
	# arms + lantern
	var hand := Vector2(25 + sw, -58 - 22.0 * float(p.arm) + 8.0 * slump)
	var lan: Vector2 = hand + Vector2(sw * 3.0, 15)
	limb(Vector2(-14, -70 + b), Vector2(-21, -46 + 8.0 * slump), 6, pal.main)
	limb(Vector2(13, -70 + b), hand, 6, pal.main)
	v.draw_line(hand, lan, INK, 1.5)
	glow(lan + Vector2(0, 6), 24.0 + 4.0 * float(p.arm), pal.extra)
	poly(PackedVector2Array([Vector2(-5, 0) + lan, Vector2(5, 0) + lan, Vector2(6, 13) + lan, Vector2(-6, 13) + lan]), pal.extra)
	ell(lan + Vector2(0, 6.5), 3, 4, Color(1, 0.97, 0.8), 0.0, false)
	# head with fluffy collar
	ell(Vector2(0, -82 + b), 14, 6, pal.second)
	ell(Vector2(0, -94 + b), 11, 11.5, pal.skin)
	for s: float in [-1.0, 1.0]:
		var base := Vector2(s * 4.0, -104 + b)
		var tip := Vector2(s * (10.0 + sw * 2.0), -121 + b)
		v.draw_line(base, tip, INK, 2.0)
		v.draw_circle(tip, 2.4, pal.extra)
	eye(Vector2(-4.5, -94 + b), 3.0)
	eye(Vector2(5.5, -94 + b), 3.0)
	smile(Vector2(0.5, -88 + b), 2.5)
	ell(Vector2(0, -92 + b), 3, 2, Color(pal.second, 0.0), 0.0, false)
