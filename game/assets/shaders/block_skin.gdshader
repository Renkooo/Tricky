shader_type canvas_item;
// One shared shader for all procedural block skins (docs/06 §3). COLOR = the piece colour the node
// draws with. `skin` picks the style, `mat` an overlay so ice/stone/rubber/glue/moss stay readable.
// Cell coordinates come from the node-local position (pieces are drawn on the 32 px grid).

uniform int skin = 0;  // 0 wood, 1 mossy stone, 2 ceramic, 3 paper, 4 crystal, 5 candy
uniform int mat = 0;   // 0 none/wood, 1 stone, 2 ice, 3 rubber, 4 glue, 5 moss
uniform vec4 player_col : source_color = vec4(1.0);
uniform float tint_amount = 0.3;  // 0 = piece colour only, 1 = player colour only
uniform vec4 ink : source_color = vec4(0.24, 0.16, 0.12, 1.0);

varying vec2 lp;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float edge_px(vec2 uv) {
	return min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)) * 32.0;
}

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec2 cell = floor(lp / 32.0 + 0.001);
	vec2 uv = fract(lp / 32.0 + 0.001);
	float id = hash(cell);
	vec3 base = mix(COLOR.rgb, player_col.rgb * mix(vec3(1.0), COLOR.rgb, 0.35), tint_amount);
	float d = edge_px(uv);
	vec3 c = base;

	if (skin == 0) {  // painted wood: planks, grain, nails
		float g = vnoise(vec2(uv.x * 2.5 + id * 9.0, uv.y * 16.0));
		c = base * (0.88 + 0.22 * g);
		c = mix(c, c * 0.72, smoothstep(0.03, 0.0, abs(uv.y - 0.5)));
		c += 0.10 * smoothstep(5.0, 0.0, d) * (1.0 - uv.y);
		vec2 n = abs(uv - 0.5);
		if (length(n - vec2(0.36)) < 0.045) c = mix(c, ink.rgb * 1.6, 0.7);
		c = mix(c, ink.rgb, smoothstep(2.0, 1.0, d));
	} else if (skin == 1) {  // mossy stone: blotchy grey-tinted block, moss on top
		float b = vnoise(uv * 5.0 + id * 11.0);
		vec3 stone = mix(base, vec3(0.6, 0.6, 0.62), 0.5) * (0.78 + 0.35 * b);
		float crack = smoothstep(0.03, 0.0, abs(uv.x - 0.55 - 0.25 * vnoise(vec2(uv.y * 4.0, id * 7.0)) + 0.1));
		stone *= 1.0 - 0.3 * crack * step(0.45, id);
		float moss = smoothstep(0.55, 0.9, vnoise(uv * 7.0 + 3.0 + id * 5.0) + (0.5 - uv.y) * 0.55);
		c = mix(stone, vec3(0.38, 0.55, 0.28) * (0.8 + 0.4 * b), moss * 0.85);
		c += 0.09 * smoothstep(4.0, 0.0, d) * (1.0 - uv.y);
		c = mix(c, ink.rgb * 0.8, smoothstep(2.2, 1.0, d));
	} else if (skin == 2) {  // glazed ceramic tile: grout, gloss streak, crackle
		vec2 q = abs(uv - 0.5) * 2.0;
		float tile = 1.0 - smoothstep(0.82, 0.9, max(q.x, q.y));
		vec3 glaze = base * 1.06 + 0.07 * vnoise(uv * 14.0);
		glaze *= 1.0 - 0.18 * smoothstep(0.55, 0.9, max(q.x, q.y));
		float streak = smoothstep(0.06, 0.0, abs((uv.x + uv.y) - 0.62)) * step(uv.x + uv.y, 0.9);
		glaze += vec3(0.35) * streak * tile;
		float crack = smoothstep(0.012, 0.0, abs(vnoise(uv * 6.0 + id * 4.0) - 0.5)) * 0.18;
		glaze *= 1.0 - crack;
		c = mix(vec3(0.93, 0.89, 0.8), glaze, tile);
		c = mix(c, ink.rgb, smoothstep(1.8, 0.8, d));
	} else if (skin == 3) {  // paper / origami: diagonal fold, fibres
		float fold = uv.x - uv.y;
		vec3 paper = base * 0.55 + 0.45;
		paper *= fold > 0.0 ? 1.04 : 0.88;
		paper *= 0.96 + 0.06 * vnoise(uv * 40.0 + id * 3.0);
		paper = mix(paper, paper * 0.7, smoothstep(0.03, 0.0, abs(fold)));
		float lit = smoothstep(0.1, 0.0, abs(fold - 0.02)) * 0.15;
		c = paper + lit;
		c = mix(c, vec3(1.0), smoothstep(3.0, 0.0, d) * 0.25);
		c = mix(c, ink.rgb * 1.25, smoothstep(1.4, 0.6, d));
	} else if (skin == 4) {  // crystal: facets around the centre, bright rim, inner glow
		vec2 p = uv - 0.5;
		float a = atan(p.y, p.x);
		float sector = floor((a + PI) / (PI / 2.0));
		float shade = 0.75 + 0.25 * sin(sector * 2.1 + 1.0 + id);
		float glow = 1.0 - smoothstep(0.0, 0.7, length(p));
		c = base * 0.95 * shade + vec3(0.6, 0.7, 0.85) * 0.3 * glow;
		c += vec3(1.0) * smoothstep(0.05, 0.0, abs(max(abs(p.x), abs(p.y)) - 0.28)) * 0.18;
		c += vec3(1.0) * smoothstep(0.07, 0.0, length(uv - vec2(0.27, 0.27))) * 0.9;
		c = mix(c, vec3(0.95, 0.98, 1.0), smoothstep(2.5, 0.0, d) * 0.55);
		c = mix(c, ink.rgb * 0.7, smoothstep(1.2, 0.4, d));
	} else {  // candy: diagonal stripes, gloss, soft white rim
		float s = step(0.5, fract((uv.x + uv.y) * 2.0));
		vec3 stripe = mix(base, base * 0.5 + 0.5, s);
		float gloss = smoothstep(0.35, 0.0, length((uv - vec2(0.3, 0.28)) * vec2(1.0, 1.7)));
		c = stripe + vec3(1.0) * gloss * 0.35;
		c = mix(c, vec3(1.0, 0.97, 0.95), smoothstep(3.0, 1.5, d) * 0.6);
		c = mix(c, ink.rgb * 1.3, smoothstep(1.2, 0.5, d));
	}

	// Material overlays (on top of every skin)
	if (mat == 1) {  // stone: grey speckle and chips
		float sp = vnoise(lp * 0.7);
		c = mix(c, vec3(0.62), 0.45) * (0.78 + 0.4 * sp);
		c = mix(c, vec3(0.2), step(0.93, hash(floor(lp * 0.5))) * 0.7);
	} else if (mat == 2) {  // ice: pale blue, white streaks, sparkle
		c = mix(c, vec3(0.75, 0.92, 1.0), 0.5);
		c += vec3(1.0) * smoothstep(0.07, 0.0, abs(fract((uv.x + uv.y) * 1.5) - 0.5)) * 0.35;
		c += vec3(1.0) * step(0.97, hash(floor(lp * 0.6))) * 0.8;
		c = mix(c, vec3(1.0), smoothstep(3.0, 0.0, d) * 0.4);
	} else if (mat == 3) {  // rubber: glossy blob and dimple ring
		float r = length(uv - 0.5);
		c *= 1.0 - 0.28 * smoothstep(0.03, 0.0, abs(r - 0.3));
		c += vec3(1.0) * smoothstep(0.14, 0.0, length((uv - vec2(0.32, 0.3)) * vec2(1.0, 1.5))) * 0.5;
	} else if (mat == 4) {  // glue: slimy, shiny, drips at the bottom edge
		float drip = smoothstep(0.1, 0.0, (1.0 - uv.y) - 0.18 * vnoise(vec2(uv.x * 5.0, id * 9.0)) - 0.06);
		c = mix(c, vec3(0.77, 0.9, 0.55), 0.35 + 0.3 * drip);
		c += vec3(1.0) * smoothstep(0.1, 0.0, length((uv - vec2(0.6, 0.35)) * vec2(1.0, 2.2))) * 0.55;
	} else if (mat == 5) {  // moss: fuzzy green on top and in patches
		float m = vnoise(lp * 0.35) + (0.5 - uv.y) * 0.7;
		c = mix(c, vec3(0.42, 0.62, 0.2) * (0.8 + 0.4 * vnoise(lp * 1.3)), smoothstep(0.55, 0.85, m));
	}
	COLOR = vec4(c, COLOR.a);
}
