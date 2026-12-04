class_name CharacterPose
extends RefCounted
## Procedural animation: state + times -> pose numbers the drawers read.
## bob px (down +), squash y-scale about the feet, sway -1..1, blink 0..1, arm 0..1 (raised),
## shake px, lean rad, jump px (up), float px (hover), cheer -1..1 (waving), slump 0..1.


static func compute(state: StringName, st: float, t: float) -> Dictionary:
	var p := {"bob": sin(t * 2.0) * 1.5, "squash": 1.0 + sin(t * 2.0) * 0.014, "sway": sin(t * 1.3),
		"blink": 0.0, "arm": 0.0, "shake": 0.0, "lean": 0.0, "jump": 0.0, "float": 4.0 + sin(t * 1.7) * 3.0,
		"cheer": 0.0, "slump": 0.0, "t": t}
	var bt: float = fmod(t, 3.4) - 3.2
	if bt > 0.0 and bt < 0.14:
		p.blink = sin(bt / 0.14 * PI)
	match state:
		&"cast":
			var k: float = st / 1.1
			p.arm = smoothstep(0.0, 0.25, k) * (1.0 - smoothstep(0.7, 1.0, k))
			p.squash = 1.0 + 0.03 * sin(k * PI)
		&"action":  # quick wave over a placed piece
			var k: float = clampf(st / 0.6, 0.0, 1.0)
			p.arm = smoothstep(0.0, 0.2, k) * (1.0 - smoothstep(0.6, 1.0, k))
			p.lean = -0.08 * sin(k * PI)
			p.squash = 1.0 + 0.04 * sin(k * PI)
		&"react":
			var k: float = clampf(st / 0.5, 0.0, 1.0)
			p.shake = sin(st * 60.0) * 3.0 * (1.0 - k)
			p.squash = 1.0 - 0.08 * sin(k * PI)
			p.blink = 1.0 if k < 0.8 else 0.0
		&"win":
			p.jump = absf(sin(st * 5.0)) * 16.0
			p.arm = 1.0
			p.cheer = sin(st * 12.0)
			p.blink = 0.0
		&"lose":
			var k: float = smoothstep(0.0, 0.5, st)
			p.slump = k
			p.lean = 0.12 * k
			p.squash = 1.0 - 0.1 * k
			p.bob = 0.0
			p.float = 0.0
			p.blink = 0.6 * k
	return p
