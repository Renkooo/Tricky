class_name Meteor
extends RigidBody2D
## Chaos meteor: a heavy round body that falls onto a tower. Not a SettledPiece; frees itself
## once it is below `free_y` (tower-local px).

var free_y: float = 0.0


func setup(pos: Vector2, p_free_y: float) -> void:
	position = pos
	free_y = p_free_y
	mass = Tuning.chaos_meteor_mass
	linear_velocity = Vector2(0.0, Tuning.chaos_meteor_speed)
	var shape := CircleShape2D.new()
	shape.radius = Tuning.chaos_meteor_radius_cells * Grid.CELL
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	var fire := MeteorFire.new()  # visual only (assets/effects/meteor_fire.gd)
	fire.setup(shape.radius)
	add_child(fire)


func _physics_process(_delta: float) -> void:
	if position.y > free_y:
		queue_free()


func _draw() -> void:
	var r: float = Tuning.chaos_meteor_radius_cells * Grid.CELL
	draw_circle(Vector2.ZERO, r, Color("5d4037"))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color("ff7043"), 3.0)
