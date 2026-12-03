shader_type canvas_item;
// Painted platform cell (grain in node-local space, so neighbouring cells join and the see-saw plank keeps its texture).
// COLOR (Polygon2D.color) is the base tint; the shader multiplies it with strokes, dapples and cracks.
#include "res://assets/shaders/bg_common.gdshaderinc"

uniform int kind = 0; // 0 stone / earth, 1 crumbling sandstone (cracks), 2 plank wood
varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec2 p = lp / 32.0;
	float strokes = fbm(vec2(p.x * 2.0, p.y * 9.0));            // horizontal brush strokes
	float dapple = fbm(p * 5.0 + 3.0);
	float g = 0.82 + 0.3 * strokes + 0.18 * dapple;
	g *= 0.97 + 0.06 * hash21(floor(lp * 0.5));                 // paper grain
	if (kind == 2) {
		g = 0.8 + 0.4 * fbm(vec2(p.x * 1.5, p.y * 16.0)) + 0.1 * dapple;
		g *= 1.0 - 0.25 * smoothstep(0.06, 0.0, abs(fract(p.y * 2.0) - 0.5) - 0.44);  // plank seams
	} else if (kind == 1) {
		float crack = smoothstep(0.03, 0.0, abs(fbm(p * 3.5 + 9.0) - 0.5));
		g *= 1.0 - 0.45 * crack;
	}
	vec3 c = COLOR.rgb * g;
	vec2 e = abs(fract(p + 0.5) - 0.5);                         // distance to the cell edge in cells
	float edge = 1.0 - smoothstep(0.0, 0.07, min(e.x, e.y));
	c *= 1.0 - 0.18 * edge * (0.6 + 0.4 * dapple);              // soft darker seams between stones
	COLOR = vec4(c, COLOR.a);
}
