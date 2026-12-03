extends GutTest

var doc: EditorMap
var stack: EditorCommandStack


func before_each() -> void:
	doc = EditorMap.new_default()
	stack = EditorCommandStack.new(doc)


func test_undo_redo_single() -> void:
	stack.edit("paint", func() -> void: doc.paint(Vector2i(0, 1), "solid"))
	assert_true(doc.cells.has(Vector2i(0, 1)))
	assert_true(stack.undo())
	assert_false(doc.cells.has(Vector2i(0, 1)))
	assert_true(stack.redo())
	assert_true(doc.cells.has(Vector2i(0, 1)))
	assert_false(stack.redo())


func test_group_is_one_step() -> void:
	stack.begin_group("drag")
	for x: int in 5:
		stack.edit("paint", func() -> void: doc.paint(Vector2i(x, 3), "solid"))
	stack.end_group()
	assert_eq(doc.cells.size(), 9)
	stack.undo()
	assert_eq(doc.cells.size(), 4)
	assert_false(stack.can_undo())


func test_new_edit_clears_redo_and_noop_not_recorded() -> void:
	stack.edit("a", func() -> void: doc.paint(Vector2i(0, 1), "solid"))
	stack.undo()
	stack.edit("noop", func() -> void: doc.erase(Vector2i(9, 9)))
	assert_true(stack.can_redo())
	stack.edit("b", func() -> void: doc.paint(Vector2i(1, 1), "solid"))
	assert_false(stack.can_redo())
	stack.undo()
	assert_false(stack.can_undo())


func test_meta_and_grid_undo() -> void:
	stack.edit("size", func() -> void: doc.set_grid(8, 30))
	stack.undo()
	assert_eq([doc.w, doc.h], [10, 40])
	stack.edit("mirror", func() -> void: doc.mirror())
	stack.undo()
	assert_eq(doc.cells.size(), 4)
