extends CharacterDrawer
## c3 Fox-eared apprentice: tiny, huge pointed hat, bushy tail. Accent = hat band.


func _body() -> void:
	var b: float = p.bob
	var sw: float = p.sway
	var slump: float = p.slump
	var hat_sag: float = 10.0 * slump
	# tail
	ell(Vector2(-21, -12), 15, 7, pal.second, -0.5 + sw * 0.25)
	ell(Vector2(-31 - sw * 2.0, -19 + sw * 2.0), 6, 5, pal.skin, 0.0, false)
	# body, feet
	ell(Vector2(-6, -2), 6, 3.5, pal.extra)
	ell(Vector2(8, -2), 6, 3.5, pal.extra)
	ell(Vector2(0, -16 + b), 14, 16, pal.main)
	ell(Vector2(0, -13 + b), 7, 9, pal.skin, 0.0, false)
	# arm with wand
	var hand := Vector2(15, -21 - 20.0 * float(p.arm) - 4.0 * float(p.cheer))
	limb(Vector2(11, -24 + b), hand, 5, pal.main)
	limb(hand + Vector2(-3, 4), hand + Vector2(10, -13), 2.5, pal.extra)
	glow(hand + Vector2(11, -15), 11.0 + 3.0 * float(p.arm), Color(1.0, 0.9, 0.5))
	limb(Vector2(-11, -24 + b), Vector2(-16, -12 + 3 * slump), 5, pal.main)
	# ears poking out under the hat
	poly(PackedVector2Array([Vector2(-17, -48 + b), Vector2(-24, -62 + b), Vector2(-8, -54 + b)]), pal.second)
	poly(PackedVector2Array([Vector2(17, -48 + b), Vector2(24, -62 + b), Vector2(8, -54 + b)]), pal.second)
	# head
	ell(Vector2(0, -42 + b), 16, 14, pal.second)
	ell(Vector2(4, -37 + b), 9, 6.5, pal.skin, 0.0, false)
	ell(Vector2(8, -40 + b), 2.2, 1.7, INK, 0.0, false)
	eye(Vector2(-6, -44 + b), 2.4)
	eye(Vector2(8, -44 + b), 2.4)
	cheek(Vector2(-11, -39 + b), 2.6)
	# huge hat
	ell(Vector2(0, -53 + b), 30, 6.5, pal.extra)
	poly(PackedVector2Array([Vector2(-17, -54 + b), Vector2(-9, -82 + b), Vector2(25 + sw * 3.0, -100 + b + hat_sag * 1.4),
			Vector2(10, -78 + b + hat_sag * 0.4), Vector2(17, -54 + b)]), pal.extra)
	poly(PackedVector2Array([Vector2(-17, -54 + b), Vector2(17, -54 + b), Vector2(16, -61 + b), Vector2(-16, -61 + b)]), accent)
	star(v, Vector2(-1, -72 + b), 5.0, Color(1.0, 0.92, 0.55))
