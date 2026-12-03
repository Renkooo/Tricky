shader_type canvas_item;
// Painted sky: vertical gradient, soft sun / moon glow, watercolor blotches, paper grain, optional stars.
#include "res://assets/shaders/bg_common.gdshaderinc"

uniform vec4 top : source_color = vec4(0.62, 0.83, 0.91, 1.0);
uniform vec4 bottom : source_color = vec4(0.97, 0.93, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform vec2 glow_pos = vec2(0.78, 0.22);
uniform float glow_size = 0.28;
uniform float glow_strength = 0.5;
uniform float stars = 0.0;
uniform float aspect = 1.7778;

void fragment() {
	vec2 uv = UV;
	vec3 c = mix(top.rgb, bottom.rgb, smoothstep(0.0, 1.0, uv.y));
	float blot = fbm(uv * vec2(5.0 * aspect, 4.0) + TIME * 0.004);
	c *= 0.95 + 0.1 * blot;                                    // wet-wash blotches
	vec2 d = (uv - glow_pos) * vec2(aspect, 1.0);
	c += glow_color.rgb * exp(-pow(length(d) / glow_size, 2.0)) * glow_strength * (0.96 + 0.04 * sin(TIME * 0.4));
	float s = step(0.9965, hash21(floor(uv * vec2(aspect, 1.0) * 260.0)));
	c += s * stars * (1.0 - uv.y) * (0.6 + 0.4 * sin(TIME * 1.5 + uv.x * 90.0));
	c += (hash21(floor(uv * vec2(960.0, 540.0))) - 0.5) * 0.03;  // paper grain
	COLOR = vec4(c, 1.0);
}
