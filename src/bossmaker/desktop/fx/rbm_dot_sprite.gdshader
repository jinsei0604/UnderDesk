shader_type canvas_item;
render_mode unshaded;
// 回した・大きさを変えた絵を、640×360 のドットの升目に合わせて描く（rbm_dot_sprite.gd）。
// 1ドット（2px）ごとに元の絵の1点を選ぶので、斜めにしてもドット絵のまま（線がなめらかになったり、細かい点になったりしない）。
uniform vec2 center = vec2(0.0);            // 絵の中心（ドット）
uniform vec2 row_x = vec2(1.0, 0.0);        // 画面のずれ → 絵の中のずれ（逆行列の行）
uniform vec2 row_y = vec2(0.0, 1.0);
uniform vec2 art = vec2(16.0);              // 絵の大きさ（ドット）
uniform float per_dot = 1.0;                // 絵の1ドットが何画素か
uniform vec2 shadow_at = vec2(0.0);
uniform float shadow_a = 0.0;
varying vec2 at;
varying vec4 tint;
void vertex() { at = VERTEX; tint = COLOR; }
// 画面の点 d に出す、元の絵の中の点（絵の外なら x = -1）
ivec2 spot(vec2 d) {
	vec2 q = vec2(dot(row_x, d - center), dot(row_y, d - center)) + art * 0.5;
	if (q.x < 0.0 || q.y < 0.0 || q.x >= art.x || q.y >= art.y) return ivec2(-1);
	return ivec2(q * per_dot);
}
void fragment() {
	vec2 d = floor(at / 2.0) + 0.5;
	ivec2 s = spot(d);
	vec4 c = s.x < 0 ? vec4(0.0) : texelFetch(TEXTURE, s, 0);
	if (c.a < 0.004 && shadow_a > 0.0) {
		ivec2 b = spot(d - shadow_at);
		float a = b.x < 0 ? 0.0 : texelFetch(TEXTURE, b, 0).a;
		COLOR = vec4(0.0, 0.0, 0.0, a * shadow_a * tint.a);
	} else {
		COLOR = c * tint;
	}
}
