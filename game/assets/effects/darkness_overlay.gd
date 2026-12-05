class_name DarknessOverlay
extends RefCounted
## Visual of the darkness spell / chaos event: a black cover with a soft-edged round window (shader).
## Drawn by SpellRuntime (a child of the tower, so it works in per-column SubViewports). Data: spell_list.json
## "darkness" effect {radius_cells, fade_cells, opacity}.

const SHADER: Shader = preload("res://assets/shaders/darkness.gdshader")
const MARGIN_X_CELLS := 1.0  ## cover slightly past the play area sideways
const MARGIN_Y_CELLS := 60.0  ## and far above / below, so the whole column view is dark


static func make_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	return m


## Cover rectangle for a tower's play rect.
static func cover_rect(play_rect: Rect2) -> Rect2:
	return play_rect.grow_individual(MARGIN_X_CELLS * Grid.CELL, MARGIN_Y_CELLS * Grid.CELL,
			MARGIN_X_CELLS * Grid.CELL, MARGIN_Y_CELLS * Grid.CELL)


## radius_cells = distance where it is fully dark; fade_cells = width of the soft edge inside that.
static func update(m: ShaderMaterial, center: Vector2, cfg: Dictionary) -> void:
	var dark: float = float(cfg.get("radius_cells", 7.0)) * Grid.CELL
	var fade: float = minf(float(cfg.get("fade_cells", 3.5)) * Grid.CELL, dark)
	m.set_shader_parameter("center", center)
	m.set_shader_parameter("clear_radius", dark - fade)
	m.set_shader_parameter("dark_radius", dark)
	m.set_shader_parameter("opacity", float(cfg.get("opacity", 1.0)))
