extends CharacterDrawer
## c1 Forest mage: round-bellied, leaf cloak, glowing staff. Accent = scarf.


func _body() -> void:
	var b: float = p.bob
	var sw: float = p.sway
	var slump: float = p.slump
	var hand := Vector2(27, -36 - 28.0 * float(p.arm) - 4.0 * float(p.cheer) + 10.0 * slump)
	# staff
	limb(hand + Vector2(1, 34), hand + Vector2(2, -30), 3.5, pal.extra)
	glow(hand + Vector2(2, -34), 16.0 + 3.0 * float(p.arm), pal.second)
	# hood behind the head
	poly(PackedVector2Array([Vector2(-17, -56 + b), Vector2(-14, -72 + b), Vector2(0, -88 + b + 4 * slump),
			Vector2(14, -72 + b), Vector2(17, -56 + b)]), pal.main)
	# cloak body, belly, hem leaves
	ell(Vector2(0, -28 + b), 25, 27, pal.main)
	ell(Vector2(0, -24 + b), 14, 17, pal.second, 0.0, false)
	for i in 5:
		var x: float = -20.0 + i * 10.0
		var tip := Vector2(x + sw * 3.0, 3)
		poly(PackedVector2Array([Vector2(x - 7, -14), Vector2(x + 7, -14), tip]), pal.main if i % 2 == 0 else pal.second)
	ell(Vector2(-10, -3), 8, 4, pal.extra)
	ell(Vector2(10, -3), 8, 4, pal.extra)
	# arms
	limb(Vector2(-19, -40 + b), Vector2(-27, -26 + 8.0 * slump), 7, pal.main)
	limb(Vector2(19, -40 + b), hand, 7, pal.main)
	ell(hand, 4.5, 4.5, pal.skin)
	# head, face
	ell(Vector2(0, -62 + b), 14, 13, pal.skin)
	poly(PackedVector2Array([Vector2(-9, -55 + b), Vector2(9, -55 + b), Vector2(0, -40 + b + 3 * sw)]), pal.extra)
	eye(Vector2(-5, -63 + b), 2.1)
	eye(Vector2(5, -63 + b), 2.1)
	cheek(Vector2(-9, -58 + b))
	cheek(Vector2(9, -58 + b))
	# leaf crest on the hood tip
	poly(PackedVector2Array([Vector2(-5, -74 + b), Vector2(0, -90 + b + 3 * sw), Vector2(5, -74 + b)]), pal.second)
	# scarf (accent) with a tail
	ell(Vector2(0, -50 + b), 17, 5, accent)
	poly(PackedVector2Array([Vector2(6, -49 + b), Vector2(15, -49 + b), Vector2(17 + sw * 3.0, -32 + b), Vector2(9 + sw * 3.0, -33 + b)]), accent)
