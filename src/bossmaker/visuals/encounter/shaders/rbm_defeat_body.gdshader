shader_type canvas_item;
// 撃破・登場のボス本体（2026-12-27）。絵の形・位置は変えず、燃え広がり・光るひび・赤熱・色だけを、キャラのドット（2px）の格子で付ける。
#include "res://src/bossmaker/visuals/hero_boss/shaders/hfx.gdshaderinc"
// 燃え広がり: burn 0〜1。burn_from から外へ（burn_dir=1）／模様のまま（0）。pal は [燃えている縁, 炎, 暗い炎, 焦げ, 焦げの奥]
uniform float burn = 0.0;
uniform vec2 burn_from = vec2(0.0);
uniform vec2 burn_axis = vec2(0.0);
uniform float burn_reach = 160.0;
uniform float burn_dir = 0.6;
uniform float burn_grain = 0.075;
uniform vec3 pal[5];
uniform vec4 widths = vec4(0.018, 0.045, 0.085, 0.20);
uniform float char_k = 0.8;
// ひび: crack_map の r=現れる順 g=まわりの明かり。crack 0〜1 で伸びる
uniform sampler2D crack_map : filter_nearest, hint_default_black, repeat_disable;
uniform vec4 crack_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float crack = 0.0;
uniform float crack_glow = 1.0;
uniform vec3 crack_hot = vec3(1.0, 0.95, 0.75);
uniform vec3 crack_warm = vec3(1.0, 0.55, 0.2);
uniform vec3 crack_dark = vec3(0.05, 0.04, 0.06);
// 全体の色
uniform float heat = 0.0;
uniform vec3 heat_col = vec3(1.0, 0.5, 0.2);
uniform float heat_low = 1.0;     // 1=足元ほど熱い 0=全体
uniform vec2 heat_y = vec2(0.0, 1.0); // 熱の上端・下端（ステージ px）
uniform float flash = 0.0;
uniform vec3 flash_col = vec3(1.0);
uniform float desat = 0.0;
uniform float dark = 0.0;
uniform vec3 dark_col = vec3(0.02, 0.02, 0.05);
// 線で2つに分ける: split_n（単位の向き）・split_d の片側だけを描く（0=使わない 1=プラス側 -1=マイナス側）
uniform vec2 split_n = vec2(0.0, 1.0);
uniform float split_d = 0.0;
uniform float split_side = 0.0;
// 色の升目の大きさ（絵を描いている座標で。ふつうは 2px = 1ドット）
uniform float cell_px = 2.0;
varying vec2 vpos;
varying vec4 vcol;

void vertex() {
	vpos = VERTEX;
	vcol = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * vcol;
	vec2 cell = floor(vpos / cell_px);
	vec2 at = (cell + 0.5) * cell_px;
	if (split_side != 0.0 && (dot(at, split_n) - split_d) * split_side < 0.0) {
		c.a = 0.0;
	}
	if (c.a > 0.01) {
		float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		c.rgb = mix(c.rgb, vec3(l) * vec3(0.95, 0.95, 1.0), desat);
		if (heat > 0.0) {
			float k = heat * mix(1.0, smoothstep(heat_y.x, heat_y.y, at.y + (hfx_n(cell * 0.12) - 0.5) * 40.0), heat_low);
			k = floor(k * 6.0 + 0.5) / 6.0;
			c.rgb = mix(c.rgb, heat_col * (0.35 + 1.25 * l), clamp(k, 0.0, 1.0));
		}
		c.rgb = mix(c.rgb, dark_col, dark);
		if (crack > 0.0) {
			vec2 q = (at - crack_rect.xy) / crack_rect.zw;
			if (q.x >= 0.0 && q.y >= 0.0 && q.x < 1.0 && q.y < 1.0) {
				vec4 m = texture(crack_map, q);
				if (m.g > 0.0 && m.b <= crack) {
					c.rgb = mix(c.rgb, crack_warm * (0.30 + 0.9 * l), clamp(floor(m.g * crack_glow * 4.0 + 0.5) / 4.0, 0.0, 0.85));
				}
				if (m.r > 0.0 && m.b <= crack) {
					c.rgb = mix(crack_dark, m.r > 0.6 ? crack_hot : crack_warm, clamp(crack_glow, 0.0, 1.0));
				}
			}
		}
		if (burn > 0.0) {
			float n = clamp((hfx_fbm(cell * burn_grain, 3) - 0.22) / 0.56, 0.0, 1.0);
			float d = dot(burn_axis, burn_axis) > 0.0 ? dot(at - burn_from, burn_axis) / burn_reach : distance(at, burn_from) / burn_reach;
			float e = mix(n, clamp(d, 0.0, 1.0), burn_dir) - burn * (1.0 + widths.w) + widths.w * 0.0;
			e += (hfx_h(cell) - 0.5) * 0.02;
			if (e < 0.0) {
				c.a = 0.0;
			} else if (e < widths.x) {
				c.rgb = pal[0];
			} else if (e < widths.y) {
				c.rgb = pal[1];
			} else if (e < widths.z) {
				c.rgb = pal[2];
			} else if (e < widths.w) {
				float k = 1.0 - (e - widths.z) / (widths.w - widths.z);
				k = floor(k * 4.0 + 0.5) / 4.0;
				c.rgb = mix(c.rgb, mix(pal[4], pal[3], clamp(l * 1.6, 0.0, 1.0)), k * char_k);
			}
		}
		c.rgb = mix(c.rgb, flash_col, flash);
	}
	COLOR = c;
}
