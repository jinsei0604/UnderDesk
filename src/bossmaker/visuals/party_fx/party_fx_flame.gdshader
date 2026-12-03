shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 勇者の炎（2026-12-02 採用）。アニメ・ゲームの炎の作り方を参考にした:
// ・炎は水のように流れる形（根元が太く先が細い舌。上へ進む波で S 字に揺れる）。
// ・形（炎の舌を足し合わせた場）に、上へ流れる縦長のノイズを掛けて削り、硬い段で色を切る（ぼかさない）。
//   削られた先端は離れたかけらになり、ノイズと一緒に昇って消える。
// ・外側に暗い紅の輪郭、中は赤→朱→橙→黄→白い芯。2px（キャラのドット1個分）の格子で描く。
// 座標はワールド（ステージの半分の論理ドット）。origin/size はこの矩形の位置と大きさ。
uniform vec2 size = vec2(840., 560.);
uniform vec2 origin = vec2(0.);
uniform float grid_px = 2.;
// 炎の舌: fa = 根元 xy・長さ・太さの半分, fb = 向き（ラジアン。上=0・右が正）・強さ・種・反り（先が横へ曲がる量）
uniform vec4 fa[48];
uniform vec4 fb[48];
uniform int count = 0;
// 輪郭・赤・朱・橙・黄・芯
uniform vec3 pal[6];
uniform float flow = 0.;
uniform float rise = 2.4;
uniform float seed = 0.;
// ノイズで削る量（大きいほど千切れる）と、全体を削る量（燃え尽き）
uniform float grain = .56;
uniform float erode = 0.;
// 段の境目（輪郭・赤・朱・橙・黄・芯）
uniform float t_red = .09;
uniform float t_ver = .26;
uniform float t_org = .46;
uniform float t_yel = .66;
uniform float t_core = .9;
uniform vec3 glow_col = vec3(1., .42, .12);
uniform float glow = .22;
uniform float fade = 1.;

float flame_field(vec2 p){
	float F = 0.;
	for (int i = 0; i < count; i++) {
		vec4 a = fa[i];
		vec4 b = fb[i];
		float L = max(a.z, 1.);
		float hw = max(a.w, .5);
		vec2 dir = vec2(sin(b.x), -cos(b.x));
		vec2 nrm = vec2(cos(b.x), sin(b.x));
		vec2 d = p - a.xy;
		float u = dot(d, dir) / L;
		float ub = -hw / L;
		if (u < ub || u > 1.02) {
			continue;
		}
		float uc = clamp(u, 0., 1.);
		// 上へ進む波で S 字に揺れる（先ほど大きく）と、先が横へ曲がる反り
		float sway = (sin(uc * 5.2 - flow * 7.5 + b.z) * .8 + sin(uc * 10.3 - flow * 12.5 + b.z * 2.3) * .35) * hw * uc;
		float x = dot(d, nrm) - b.w * L * uc * uc - sway;
		float wp;
		if (u < 0.) {
			float r = u / ub;
			wp = hw * sqrt(max(1. - r * r, 0.));
		} else {
			wp = hw * pow(1. - uc, .72) * (1. + .35 * sin(uc * 3.14159));
		}
		if (wp <= 0.) {
			continue;
		}
		float s = 1. - abs(x) / wp;
		if (s <= 0.) {
			continue;
		}
		F += sqrt(s) * (1. - .5 * uc) * b.y;
	}
	// 重なった所が白く飛ばないよう、足し合わせは頭打ちにする
	return 1.35 * (1. - exp(-F * 1.05));
}

void fragment(){
	vec2 uv = hfx_grid(UV, FRAGCOORD.xy, grid_px);
	vec2 p = origin + uv * size;
	COLOR = vec4(0.);
	if (count > 0) {
		float F = flame_field(p);
		if (F > 0.) {
			// 上へ流れる縦長のノイズ（横に少しうねる）
			vec2 q = vec2(p.x * .072 + .55 * sin(p.y * .045 + flow * 2.1), p.y * .031 + flow * rise);
			float n = hfx_fbm(q + vec2(seed * 7.1, seed * 3.3), 3);
			float v = F * fade - erode - (1. - n) * grain;
			if (v >= 0.) {
				int idx = v < t_red ? 0 : (v < t_ver ? 1 : (v < t_org ? 2 : (v < t_yel ? 3 : (v < t_core ? 4 : 5))));
				COLOR = vec4(pal[idx], 1.);
			} else if (glow > 0.) {
				float g = clamp(F * fade, 0., 1.) * glow * smoothstep(-.35, 0., v);
				COLOR = vec4(glow_col * g, 0.);
			}
		}
	}
}
