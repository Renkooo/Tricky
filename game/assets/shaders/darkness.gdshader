shader_type canvas_item;
// Darkness: opaque black everywhere except a circle around `center` (local px) with a soft radial falloff.
// Fully clear inside `clear_radius`, fully dark from `dark_radius` on.

uniform vec2 center = vec2(0.0);
uniform float clear_radius = 100.0;
uniform float dark_radius = 220.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float d = distance(local_pos, center);
	float a = smoothstep(clear_radius, dark_radius, d) * opacity;
	COLOR = vec4(0.0, 0.0, 0.0, a);
}
