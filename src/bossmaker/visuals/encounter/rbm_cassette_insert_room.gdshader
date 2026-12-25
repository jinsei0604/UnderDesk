shader_type canvas_item;
render_mode unshaded;
// カセットを差し込む場面の仕上げ（rbm_tv_entry.gd。表示専用）: 部屋のコマ画像 ＋ カセット ＋ テレビの中の題の画面を1枚にまとめ、
// 640×360 のドットと 28段の色（4×4 の網点）にそろえる。承認された動画（post.gdshader）と同じ仕上げ。
uniform sampler2D plate_tex : hint_default_black, filter_nearest, repeat_disable;   // 部屋のコマ（640×360。A=255-127×テレビのガラス）
uniform sampler2D cart_tex : filter_linear, repeat_disable;     // カセット（1280×720、透明つき）
uniform sampler2D title_tex : filter_nearest, repeat_disable;   // 題の画面（320×180）
uniform bool in_room = false;       // false=カセットだけを、閉じていく画面の上に重ねる
uniform bool has_cart = true;
uniform vec3 cam = vec3(0.0, 3.6, 13.0);
uniform vec3 tar = vec3(0.0, 2.0, 0.0);
uniform float lens = 5.0;
uniform float expo = 1.25;
uniform float power = 0.0;
uniform float tube_y = 1.0;
uniform float noise_k = 0.0;
uniform float pic_zoom = 0.0;
uniform float time = 0.0;
uniform float title_mix = 0.0;      // 最後の2コマは、くっきりした題の画面へつなぐ
uniform float glass_k = 1.0;        // 画面のガラスに映る光の強さ（HAMALからの挑戦状は、字が読めるように弱くする）
const vec2 SCR = vec2(2.62, 1.74);
const vec2 SCR_C = vec2(-0.55, 3.90);

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float bulge(vec2 q) { vec2 u = q / SCR; return 0.16 * (1.0 - 0.55 * u.x * u.x - 0.45 * u.y * u.y); }
vec3 inv_aces(vec3 y) { y = clamp(y, 0.0, 0.97); vec3 a = 2.43 * y - 2.51, b = 0.59 * y - 0.03, c = 0.14 * y; return (-b - sqrt(max(b * b - 4.0 * a * c, 0.0))) / (2.0 * a); }
vec3 aces(vec3 x) { return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }
float bayer(ivec2 p) { int b[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5}; return (float(b[(p.y & 3) * 4 + (p.x & 3)]) + 0.5) / 16.0 - 0.5; }

// テレビの画面の絵（ふくらんだガラスの上の q の場所）
vec3 picture(vec2 q) {
	vec2 u = q / SCR;
	float h = mix(SCR.y * 1.02, SCR.x / 1.7778, pic_zoom);
	vec2 w = q * (1.0 + 0.02 * dot(u.yx, u.yx) * (1.0 - pic_zoom));
	vec2 uv = vec2(w.x / (h * 1.7778), -w.y / h) * 0.5 + 0.5;
	vec3 c = textureLod(title_tex, uv, 0.0).rgb;
	if (uv.y < 0.0 || uv.y > 1.0) c = vec3(0.0);
	float n = hash(floor(uv * vec2(200.0, 112.0)) + floor(time * 30.0) * 7.3);
	c = mix(c, vec3(n * 0.8), noise_k);
	if (abs(u.y) > tube_y) c = vec3(0.0); else if (tube_y < 0.98) c = mix(c, vec3(1.0, 1.0, 1.1), 0.75 * (1.0 - tube_y));
	return c * power;
}
void fragment() {
	vec2 p = floor(UV * vec2(640.0, 360.0));
	vec2 at = (p + 0.5) / vec2(640.0, 360.0);
	vec4 cart = has_cart ? textureLod(cart_tex, at, 0.0) : vec4(0.0);
	vec3 col = vec3(0.0); float a = 1.0;
	if (in_room) {
		vec4 plate = textureLod(plate_tex, at, 0.0);
		col = plate.rgb;
		float glass = clamp((1.0 - plate.a) * 255.0 / 127.0, 0.0, 1.0);
		if (glass > 0.01 && power > 0.0) {
			vec3 f = normalize(tar - cam), r = normalize(cross(f, vec3(0.0, 1.0, 0.0))), u = cross(r, f);
			vec3 base = inv_aces(pow(col, vec3(2.2))) / expo * mix(0.25, 1.0, glass_k);
			vec3 sum = vec3(0.0);
			for (int i = 0; i < 4; i++) {
				vec2 s = ((p * 2.0 + vec2(float(i % 2), float(i / 2)) + 0.5) / vec2(1280.0, 720.0) - 0.5) * 2.0; s.x *= 1.77778; s.y = -s.y;
				vec3 rd = f * lens + r * s.x + u * s.y;
				vec2 q = vec2(0.0); float z = -0.40;
				for (int k = 0; k < 4; k++) { q = (cam + rd * ((z - cam.z) / rd.z)).xy - SCR_C; z = bulge(q) - 0.52; }
				vec2 w = abs(q / SCR);
				vec3 em = inv_aces(pow(picture(q), vec3(2.2))) / expo * smoothstep(1.0, 0.93, max(w.x, w.y)) * 1.10;
				em *= 0.86 + 0.14 * cos(q.y * 3.14159 * 2.0 * 36.0);
				em += vec3(0.006, 0.008, 0.012) * power * (1.0 - pic_zoom) * glass_k;
				sum += pow(aces((base + em) * expo), vec3(1.0 / 2.2));
			}
			col = mix(col, sum * 0.25, glass);
		}
		col = col * (1.0 - cart.a) + cart.rgb;
	} else if (cart.a < 0.46) {
		a = 0.0;
	} else {
		col = cart.rgb / cart.a;
	}
	col = clamp(floor(col * 28.0 + bayer(ivec2(p)) * 0.9 + 0.5) / 28.0, 0.0, 1.0);
	if (title_mix > 0.0) col = mix(col, textureLod(title_tex, at, 0.0).rgb, title_mix);
	COLOR = vec4(col, a);
}
