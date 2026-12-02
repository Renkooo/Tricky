class_name PieceDefs
extends RefCounted
## Tetromino definitions: cell layouts for 4 rotations and placeholder colors.
##
## Convention: a piece's origin (node position) is the TOP-LEFT corner of its square
## bounding box (box_size cells: I=4, O=2, others=3; y grows down). Cells are integer
## offsets inside that box. Rotation turns the cells inside the box, so they always stay
## on whole cells relative to the origin; only the origin x snaps to half cells.

## WHEEL (round, 2x2 box, rolls) is never in the 7-bag (KIND_COUNT = bag kinds); only Tower.inject_next.
enum Kind { I, O, T, S, Z, J, L, WHEEL }

const KIND_COUNT := 7
const ROTATIONS := 4
enum Variant { NORMAL, SHRUNK, GIANT }
const VARIANT_COUNT := 3
const CELLS_PER_PIECE := 4
const BOX_SMALL := 2
const BOX_NORMAL := 3
const BOX_LONG := 4

## Rotation 0 layouts (spawn orientation).
const _BASE: Dictionary = {
	Kind.I: [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)],
	Kind.O: [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
	Kind.T: [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
	Kind.S: [Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)],
	Kind.Z: [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)],
	Kind.J: [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
	Kind.L: [Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
	Kind.WHEEL: [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
}

const _COLORS: Dictionary = {
	Kind.I: Color("4dd0e1"), Kind.O: Color("fdd835"), Kind.T: Color("ab47bc"),
	Kind.S: Color("66bb6a"), Kind.Z: Color("ef5350"), Kind.J: Color("5c6bc0"),
	Kind.L: Color("ffa726"), Kind.WHEEL: Color("8d9aa6"),
}

static var _cache: Dictionary = {}


## Side length (in cells) of the square bounding box of a kind.
static func box_size(kind: int, variant: int = Variant.NORMAL) -> int:
	if variant == Variant.GIANT and kind != Kind.WHEEL:  # a wheel is always one size
		return box_size(kind) * 2
	if kind == Kind.I:
		return BOX_LONG
	if kind == Kind.O or kind == Kind.WHEEL:
		return BOX_SMALL
	return BOX_NORMAL


## The 4 cell offsets of a kind at a rotation (0..3, clockwise; wraps).
static func cells(kind: int, rotation: int, variant: int = Variant.NORMAL) -> Array[Vector2i]:
	if kind == Kind.WHEEL:
		variant = Variant.NORMAL
	var key: int = (kind * VARIANT_COUNT + variant) * ROTATIONS + posmod(rotation, ROTATIONS)
	if not _cache.has(key):
		_build(kind, variant)
	return _cache[key]


## Placeholder color of a kind.
static func color(kind: int) -> Color:
	return _COLORS[kind]


static func _build(kind: int, variant: int) -> void:
	var size: int = box_size(kind, variant)
	var current: Array[Vector2i] = []
	current.assign(_BASE[kind])
	if variant == Variant.SHRUNK:
		current.remove_at(0 if kind == Kind.O else 3)
	elif variant == Variant.GIANT:
		var expanded: Array[Vector2i] = []
		for c in current:
			for y in 2:
				for x in 2:
					expanded.append(c * 2 + Vector2i(x, y))
		current = expanded
	for r in ROTATIONS:
		_cache[(kind * VARIANT_COUNT + variant) * ROTATIONS + r] = current
		var next: Array[Vector2i] = []
		for c in current:
			next.append(Vector2i(size - 1 - c.y, c.x))  # clockwise inside the box
		current = next
