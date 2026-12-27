shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 上空の黒雲の渦（斜めに見上げた、厚みのある渦）。5枚の高さを手前から順に調べ、当たった雲を煙の色で、
// 奥の裂け目の火に照らされた内側を炎の色で描く。内側ほど速く回る。
uniform vec3 smoke[7];
uniform vec3 fire[9];
uniform float t = 0.;
uniform float open = 1.;
uniform float heat = .6;
uniform float fade = 1.;
uniform float seed = 0.;
uniform float thick = .62;
uniform float grid_px = 2.;

float cloud(vec2 p, float h){
	float r = length(p) + .001;
	float a = t * .34 / (.30 + r) + 2.0 * log(r + .13);
	float s = sin(a);
	float c = cos(a);
	return hfx_fbm(vec2(c * p.x - s * p.y, s * p.x + c * p.y) * vec2(2.9, 2.9) + vec2(seed + h * .8, h * 1.3), 4);
}

void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, grid_px);
	float bay = hfx_bayer(FRAGCOORD.xy, grid_px);
	// 四角の端で雲がまっすぐ切れて見えないように、端へ近づくほど雲をちぎって消す
	vec2 near_edge = smoothstep(vec2(0.), vec2(.17, .12), min(uv, 1. - uv));
	float rim = near_edge.x * near_edge.y;
	vec2 p = (uv - .5) * vec2(2.3, 2.9) / mix(.42, 1., open);
	vec4 col = vec4(0.);
	bool hit = false;
	for (int i = 0; i < 9; i++) {
		float h = (float(i) + bay * .9) / 9.;
		vec2 q = vec2(p.x, p.y + (h - .5) * thick);
		float r = length(q);
		if (r > 1.25) { continue; }
		float n = cloud(q, h);
		float hole = mix(.44, .13, h);
		float d = (n - .42) * mix(1.7, 3.6, smoothstep(.55, 1.05, r)) + .40 * smoothstep(1.12, .55, r) - .62 * smoothstep(.60, 1.20, r) - 1.3 * smoothstep(hole + .10, hole - .06, r) - (1. - open) * .55 - (1. - rim) * 1.3;
		if (d > .12) {
			vec2 in_ = -q / max(r, .05);
			float ni = cloud(q + in_ * .085, h);
			float nu = cloud(q + vec2(-.03, -.09), h);
			float li = .30 + (n - nu) * 2.3 + (d - .3) * .22 - (1. - h) * .10 + (bay - .5) * .05;
			float he = heat * clamp(1.28 - r * 1.75, 0., 1.) * clamp(.30 + (n - ni) * 3.6 + h * .25, 0., 1.3) + (bay - .5) * .06;
			vec3 c = smoke[int(clamp(li, 0., .999) * 7.)];
			c += fire[2] * clamp(1.05 - r * 1.05, 0., 1.) * heat * .55 * (.4 + .6 * h);
			if (he > .17) { c = fire[clamp(int((he - .17) * 8.5), 0, 6)]; }
			if (bay < fade * smoothstep(.12, .22, d) + .001) { col = vec4(c, 1.); }
			hit = true;
			break;
		}
	}
	if (!hit) {
		// 裂け目の奥（渦の中心）の火
		vec2 q = vec2(p.x, p.y + .5 * thick);
		float r = length(q);
		float n = cloud(q * 1.6, 2.);
		float he = heat * (1.25 - r / .30) + (n - .5) * .9 * heat;
		if (r < .42 && he > .12 && bay < fade) { col = vec4(fire[clamp(int(he * 8.), 0, 8)], 1.); }
	}
	if (col.a < .5) {
		float r = length(p * vec2(.95, 1.2));
		float g = floor(clamp(exp(-r * 2.6) * heat * .9 * fade * rim, 0., 1.) * 8. + bay) / 8.;
		col = vec4(fire[4] * g * .42, 0.);
	}
	COLOR = col;
}
