shader_type canvas_item;
render_mode unshaded;
// 立体で回るカセットの1コマ（rbm_cassette_turn.gd）。本体・光・映り込みは立体の道具で焼いた絵（ドットの大きさ）、
// ラベルはその場で作った絵（どのボス・どの名前でも出せる）。ラベルの場所は、焼いた時と同じカメラの式で計算する。
// 仕上げ（1ドット = 2×2 点の平均、色の段 28、4×4 のディザ）は、承認された動画の絵と同じ。
uniform sampler2D body_tex : filter_nearest, repeat_disable;    // 本体（ラベルの所は黒）。A=カセットのある所
uniform sampler2D light_tex : filter_nearest, repeat_disable;   // ラベルに当たる光（平方根）。A=4点のうちラベルの点（下4ビット）と、カセットの点の数
uniform sampler2D spec_tex : filter_nearest, repeat_disable;    // ラベルの照り返し（平方根）
uniform sampler2D label_a : filter_nearest, repeat_disable;
uniform sampler2D label_b : filter_nearest, repeat_disable;
uniform vec4 region_a = vec4(0.0, 0.0, 1.0, 1.0);               // ラベルの絵の中の四角（左上・大きさ）
uniform vec4 region_b = vec4(0.0, 0.0, 1.0, 1.0);
uniform float use_b = 0.0;
uniform vec2 cell = vec2(240.0, 216.0);                         // 1コマの大きさ（ドット）
uniform vec2 origin = vec2(0.0);                                // 絵の中の、このコマの左上（ドット）
uniform vec3 ax = vec3(1.0, 0.0, 0.0);                          // カセットの向き（横・縦・手前の軸）
uniform vec3 ay = vec3(0.0, 1.0, 0.0);
uniform vec3 az = vec3(0.0, 0.0, 1.0);
uniform float lens = 27.7778;
const float LAB_K = 1.5;
const float EXPO = 0.66;
const float L_MAX = 4.0;
const float S_MAX = 2.0;
varying vec4 tint;
void vertex() { tint = COLOR; }
vec3 inv_aces(vec3 y) { y = clamp(y, 0.0, 0.97); vec3 a = 2.43 * y - 2.51, b = 0.59 * y - 0.03, c = 0.14 * y; return (-b - sqrt(max(b * b - 4.0 * a * c, 0.0))) / (2.0 * a); }
vec3 aces(vec3 x) { return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }
float bayer(ivec2 p) {
	int x = p.x & 3, y = p.y & 3;
	int a = (x ^ y) & 1, b = y & 1, c = ((x >> 1) ^ (y >> 1)) & 1, d = (y >> 1) & 1;
	return (float(a * 8 + b * 4 + c * 2 + d) + 0.5) / 16.0 - 0.5;
}
void fragment() {
	ivec2 at = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
	ivec2 q = at - ivec2(origin);
	vec4 body = texelFetch(body_tex, at, 0);
	COLOR = vec4(0.0);
	if (body.a > 0.5 && q.x >= 0 && q.y >= 0 && q.x < int(cell.x) && q.y < int(cell.y)) {
		if (tint.r + tint.g + tint.b < 0.01) COLOR = vec4(0.0, 0.0, 0.0, tint.a);   // 影
		else {
			vec4 li = texelFetch(light_tex, at, 0);
			vec3 sp = texelFetch(spec_tex, at, 0).rgb; sp = sp * sp * S_MAX;
			vec3 lg = li.rgb * li.rgb * L_MAX;
			int code = int(floor(li.a * 255.0 + 0.5)) / 4;
			vec3 c = body.rgb;
			if ((code & 15) != 0) {
				float w = 1.0 / float(code / 16 + 1);
				for (int i = 0; i < 4; i++) {
					if (((code >> i) & 1) == 0) continue;
					// 焼いた時と同じカメラ（(0,0,50) から、幅640・高さ360ドットの画面）で、ラベルの紙の上の場所を求める
					vec2 px = vec2(q) + vec2(float(i & 1), float(i >> 1)) * 0.5 + 0.25 - cell * 0.5;
					vec3 rd = vec3(px.x / 180.0, -px.y / 180.0, -lens);
					vec3 o = vec3(0.0, 0.0, 50.0);
					vec3 p = o + rd * ((0.151 - dot(az, o)) / dot(az, rd));
					vec2 uv = vec2((dot(p, ax) + 0.82) / 1.64, 1.0 - (dot(p, ay) + 0.67) / 1.4);
					uv = clamp(uv, vec2(0.0005), vec2(0.9995));
					vec3 al = use_b > 0.5 ? textureLod(label_b, region_b.xy + uv * region_b.zw, 0.0).rgb : textureLod(label_a, region_a.xy + uv * region_a.zw, 0.0).rgb;
					al = inv_aces(pow(al * 0.92, vec3(2.2))) * LAB_K;
					c += pow(aces((al * lg + sp) * EXPO), vec3(1.0 / 2.2)) * w;
				}
			}
			float b = bayer(q) * 0.9;
			COLOR = vec4(clamp(floor(c * 28.0 + b + 0.5) / 28.0, 0.0, 1.0), 1.0) * vec4(tint.rgb, 1.0);
			COLOR.a = tint.a;
		}
	}
}
