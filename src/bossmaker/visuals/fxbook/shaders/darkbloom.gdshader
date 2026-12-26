shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 腹の裂け目からあふれて部屋をのみこむ闇（2026-12-26）。ふちは綿のようにもくもくと盛り上がり、内側ほど真っ黒になる。
uniform vec2 size = vec2(640., 360.);
uniform vec2 center = vec2(390., 195.);
uniform float radius = 40.;
uniform float t = 0.;
uniform vec3 pal[5];
float bill(vec2 p, float s){
	// もくもくした丸みの重なり（丸い山と、細い谷）
	float v = 0.;
	float a = .55;
	for (int i = 0; i < 5; i++) {
		float w = i < 3 ? 1. : clamp(s - float(i - 3), 0., 1.);
		v += a * w * min(1., abs(hfx_n(p) * 2. - 1.) * 1.7);
		p = p * 2.03 + vec2(11.3, 4.7);
		a *= .55;
	}
	return v;
}
void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, 2.);
	vec2 p = uv * size;
	float bay = hfx_bayer(FRAGCOORD.xy, 2.);
	vec2 q = p - center;
	float r = length(q);
	vec2 dir = q / max(r, .001);
	// 外へ流れ出しながら形が変わる
	float zoom = max(radius, 14.);
	float fine = log2(zoom / 60.);
	vec2 np = q / zoom * 3.1 + vec2(7. + t * .16, 3. - t * .22);
	float b = bill(np, fine);
	float e = .10;
	float bx = bill(np + vec2(e, 0.), fine) - b;
	float by = bill(np + vec2(0., e), fine) - b;
	float wob = (hfx_fbm(dir * 1.7 + vec2(3., t * .4), 2) - .5) * .34;
	float edge = radius * (.90 + wob) + b * (5. + radius * .20);
	float d = edge - r;
	COLOR = vec4(0.);
	if (d > 0.) {
		float depth = d / (12. + radius * .20);
		float lam = clamp(.42 + (bx * .5 + by * .9) * 2.4 + b * .22, 0., 1.);
		float li = lam * 1.15 * exp(-depth * 1.35) + .12 * exp(-depth * 3.);
		li = clamp(li - .05 + (bay - .5) * .05, 0., .999);
		COLOR = vec4(pal[int(li * 5.)], 1.);
	} else {
		// 部屋の光が闇に吸われて、ふちの外が少し沈む
		float g = floor(clamp(1. + d / (14. + radius * .12), 0., 1.) * 5. + bay) / 5.;
		COLOR = vec4(0., 0., 0., g * .55);
	}
}
