class_name Spell
extends RefCounted
## One spell effect. SpellRuntime owns duration and calls revert after expiry.


## Apply to the target tower on its owner's machine.
func apply(_ctx: SpellContext) -> void:
	pass


## Undo a timed effect. Permanent and queued effects leave this empty.
func revert(_ctx: SpellContext) -> void:
	pass


## Host-side validation against a selected target before inventory is consumed.
func can_cast(_target: Object) -> bool:
	return true


## Host chooses any random effect parameters once and sends them to the tower owner.
func prepare(_target: Object, _rng: RandomNumberGenerator) -> Dictionary:
	return {}


## Host updates remote proxy state for effects that remove pieces immediately.
func host_prepare(_target: Object, _params: Dictionary) -> void:
	pass
