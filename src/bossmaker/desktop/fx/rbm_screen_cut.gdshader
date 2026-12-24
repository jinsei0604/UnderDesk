shader_type canvas_item;
render_mode unshaded;
// 前の画面の写し（RBMScreenShot）から、机の地の所だけを抜いた絵にする（窓の影やアイコンの形のまま動かすため）。
// keep = 地と同じ色でも残す四角（ドット、x・y・右・下）。
uniform sampler2D ground : filter_nearest, repeat_enable;
uniform vec4 keep = vec4(0.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 at = UV * vec2(640.0, 360.0);
	bool inside = at.x >= keep.x && at.y >= keep.y && at.x < keep.z && at.y < keep.w;
	vec3 g = textureLod(ground, at / 16.0, 0.0).rgb;
	vec3 d = abs(c.rgb - g);
	c.a = (!inside && max(d.r, max(d.g, d.b)) < 0.012) ? 0.0 : 1.0;
	COLOR = c; // COLOR には初めから絵の色が入っているので、掛けない
}
