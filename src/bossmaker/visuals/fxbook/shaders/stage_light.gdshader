shader_type canvas_item;
render_mode blend_add;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 爆発の光が、床と壁の絵そのものを照らす（背景の絵 × 光の色 を足す。画面の写し取りは使わない）。光は最大6つ。
// lights: x,y=床の上の位置（ドット） z=床からの高さ w=届く大きさ / cols: rgb=光の色×強さ / waves: x,y=中心 z=今の半径 w=強さ（床を走る光の輪）
uniform sampler2D bg : filter_nearest, repeat_disable;
uniform vec4 lights[6];
uniform vec4 cols[6];
uniform int count = 0;
uniform vec4 waves[3];
uniform vec3 wave_col = vec3(1., .6, .25);
uniform float wave_w = 26.;
uniform int wave_count = 0;
uniform float horizon = 176.;
uniform vec2 origin = vec2(0.);
uniform vec2 size = vec2(640., 360.);
uniform float steps = 9.;
// 壁（遠景）に届く割合
uniform float wall = 1.;
// 1 = 明るさの段を網点にせず、なめらかにする（登場・撃破）
uniform float smooth_a = 0.;
void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, 2.);
	vec2 p = floor(origin + uv * size) + .5;
	vec3 base = texture(bg, p / vec2(640., 360.)).rgb;
	float floor_k = smoothstep(horizon - 10., horizon + 10., p.y);
	float bay = hfx_bayer(FRAGCOORD.xy, 2.);
	vec3 sum = vec3(0.);
	for (int i = 0; i < count; i++) {
		vec4 l = lights[i];
		float r2 = l.w * l.w;
		// 床: 真上から見た距離（奥行きは 0.32 につぶれて見えている）と、光の高さ
		vec2 df = vec2(p.x - l.x, (p.y - l.y) / .32);
		float hh = l.z + 14.;
		float d2 = dot(df, df) + hh * hh;
		float on_floor = r2 / (d2 + r2 * .35) * (.35 + .65 * hh / sqrt(d2)) * 1.25;
		// 壁: 床の奥にまっすぐ立つ面
		float back = max(20., (l.y - horizon) / .32);
		vec2 dw = vec2(p.x - l.x, (horizon - p.y) - l.z);
		float w2 = dot(dw, dw) + back * back;
		float on_wall = r2 / (w2 + r2 * .35) * (back / sqrt(w2)) * 1.1 * wall;
		float k = mix(on_wall, on_floor, floor_k);
		k = smooth_a > .5 ? max(k - .015, 0.) : floor(k * steps + bay * .9) / steps;
		sum += cols[i].rgb * k;
	}
	for (int i = 0; i < wave_count; i++) {
		vec4 a = waves[i];
		vec2 df = vec2(p.x - a.x, (p.y - a.y) / .32);
		float e = (length(df) - a.z) / wave_w;
		float k = exp(-e * e) * a.w * floor_k;
		sum += wave_col * (smooth_a > .5 ? k : floor(k * steps + bay * .9) / steps);
	}
	COLOR = vec4(base * sum + sum * sum * .012, 1.);
}
