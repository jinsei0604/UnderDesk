shader_type canvas_item;
render_mode unshaded;
// 戦場（ステージ）が揺れて画面の端からずれた時、のぞいた帯を、すぐ内側の出来上がった絵を折り返して埋める（rbm_battlefield_camera.gd）。
// 戦場の内側は何も描かない。揺れの量・時間は変えない。
uniform sampler2D scr : hint_screen_texture, filter_nearest, repeat_disable;
// 今の戦場の四角（この部品と同じ座標。xy = 左上、zw = 右下）
uniform vec4 stage_rect = vec4(0.0, 0.0, 1280.0, 720.0);
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 low = stage_rect.xy;
	vec2 high = stage_rect.zw;
	vec2 inside = at;
	if (at.x < low.x) { inside.x = 2.0 * low.x - at.x; } else if (at.x > high.x) { inside.x = 2.0 * high.x - at.x; }
	if (at.y < low.y) { inside.y = 2.0 * low.y - at.y; } else if (at.y > high.y) { inside.y = 2.0 * high.y - at.y; }
	if (inside == at) { discard; }
	// この部品の1px が画面の UV でいくつか（ウィンドウの大きさ・拡大に左右されない）
	vec2 per = vec2(dFdx(SCREEN_UV.x) / dFdx(at.x), dFdy(SCREEN_UV.y) / dFdy(at.y));
	COLOR = vec4(texture(scr, SCREEN_UV + (inside - at) * per).rgb, 1.0);
}
