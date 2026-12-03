shader_type canvas_item;
// One painted silhouette band (hills / peaks / trees / water) filled down to the screen bottom.
// Watercolor look: wobbly edge, darker pigment pooled at the edge, pigment blotches, paper grain.
#include "res://assets/shaders/bg_common.gdshaderinc"

uniform vec4 col_top : source_color = vec4(0.58, 0.72, 0.53, 1.0);
uniform vec4 col_bottom : source_color = vec4(0.5, 0.64, 0.43, 1.0);
uniform vec4 haze : source_color = vec4(1.0, 1.0, 1.0, 0.0); // alpha = how much of the top fades into haze
uniform float base = 0.7;      // ridge line, 0 = top of screen, 1 = bottom
uniform float amp = 0.1;
uniform float freq = 1.5;
uniform float seed = 0.0;
uniform int kind = 0;          // 0 hills, 1 peaks, 2 trees, 3 water
uniform float spike = 0.04;    // tree tooth height
uniform float teeth = 40.0;    // tree teeth across the screen
uniform float shift_x = 0.0;
uniform float shift_y = 0.0;
uniform float aspect = 1.7778;

void fragment() {
	float x = UV.x * aspect * freq + seed + shift_x;
	float h;
	if (kind == 1) {
		h = (1.0 - abs(fbm(vec2(x, seed)) * 2.0 - 1.0)) * amp;
	} else if (kind == 2) {
		h = fbm(vec2(x, seed)) * amp;
		float t = UV.x * aspect * teeth + seed * 3.0 + shift_x * teeth / freq;
		float tri = 1.0 - abs(fract(t) * 2.0 - 1.0);
		h += spike * (0.3 + 0.7 * tri) * (0.55 + 0.45 * hash21(vec2(floor(t), seed)));
	} else if (kind == 3) {
		h = 0.002 * sin(x * 18.0 + TIME * 0.5);
	} else {
		h = fbm(vec2(x, seed)) * amp;
	}
	float wob = (fbm(UV * vec2(60.0, 34.0) + seed) - 0.5) * 0.008;
	float d = UV.y - (base + shift_y - h) + wob;
	float a = smoothstep(0.0, 0.003, d);
	float depth = clamp(d * 4.0, 0.0, 1.0);
	vec3 c = mix(col_top.rgb, col_bottom.rgb, depth);
	c = mix(c, haze.rgb, haze.a * (1.0 - depth));
	c *= 1.0 - 0.1 * (1.0 - smoothstep(0.0, 0.012, d));            // pigment pooled at the edge
	c *= 0.92 + 0.16 * fbm(UV * vec2(26.0, 15.0) + seed * 7.0);     // pigment blotches
	c += (hash21(floor(UV * vec2(960.0, 540.0))) - 0.5) * 0.025;    // paper grain
	COLOR = vec4(c, a);
}
