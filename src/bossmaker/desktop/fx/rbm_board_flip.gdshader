shader_type canvas_item;
// 基板を縦の軸で裏返す（表と裏の絵を1枚の板に貼って回す。2 ドットの格子に合わせる）。RBMBoardFlipFx が使う。
uniform sampler2D ta : filter_nearest;  // 今まで見えていた面
uniform sampler2D tb : filter_nearest;  // これから見える面
uniform vec2 area;                       // 描く範囲（px）
uniform vec4 card;                       // 板の場所（範囲の中の左上と大きさ）
uniform float ang = 0.0;
uniform float lift = 0.0;
uniform float board_h = 542.0;           // 札を除いた基板の高さ（横を向いた時に見えるふちの長さ）

void fragment() {
	if (ang == 0.0) {
		// 止まっている間は、元の画面と同じ細かさのまま見せる
		vec2 uv = (UV * area - card.xy) / card.zw;
		COLOR = all(greaterThanEqual(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0))) ? texture(ta, uv) : vec4(0.0);
	} else {
		vec2 p = (floor(UV * area / 2.0) * 2.0 + 1.0) - (card.xy + card.zw * 0.5);
		float d = 3000.0 - lift * 130.0;
		float c = cos(ang);
		float s = sin(ang);
		vec3 ro = vec3(0.0, 0.0, -d);
		vec3 rd = vec3(p / 3000.0, 1.0);
		vec3 o = vec3(ro.x * c - ro.z * s, ro.y, ro.x * s + ro.z * c);
		vec3 r = vec3(rd.x * c - rd.z * s, rd.y, rd.x * s + rd.z * c);
		vec3 h = vec3(card.zw * 0.5, 9.0);
		vec4 col = vec4(0.0);
		float face = r.z > 0.0 ? -h.z : h.z;
		vec3 q = o + r * ((face - o.z) / r.z);
		if (abs(q.x) < h.x && abs(q.y) < h.y) {
			vec2 uv = q.xy / card.zw + 0.5;
			col = r.z > 0.0 ? texture(ta, uv) : texture(tb, vec2(1.0 - uv.x, uv.y));
			float sh = mix(0.62, 1.0, abs(c));
			sh += 0.35 * smoothstep(0.75, 1.0, abs(c)) * (1.0 - abs(c)) * 4.0;
			col.rgb *= sh;
		}
		float fx = r.x > 0.0 ? -h.x : h.x;
		vec3 e = o + r * ((fx - o.x) / r.x);
		if (col.a < 0.02 && abs(e.z) <= h.z && e.y > -h.y && e.y < -h.y + board_h) {
			float k = abs(e.z) / h.z;
			col = vec4(mix(vec3(0.85, 0.68, 0.36), vec3(0.36, 0.26, 0.16), step(0.5, k)), 1.0);
		}
		COLOR = col;
	}
}
