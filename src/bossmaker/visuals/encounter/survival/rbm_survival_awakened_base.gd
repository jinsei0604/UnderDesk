extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## 覚醒後の耐久勝利「力尽きる」の共通部分（2026-12-04〜05 試作 → 2026-12-05 10体を採用。試作は prototypes/survival_exit_2026-12-03/）。
## 表示専用。戦闘の状態・乱数・保存データには触れない。各ボスは rbm_survival_<id>_awakened.gd（RBMVictoryPlayer.SURVIVAL の "<id>_awakened"）。
## 2026-12-04 ユーザー「覚醒後は覚醒前とはまったく違うものにしたい。力を使い切って倒したようにしたいから、逃げるのではなく力尽きた演出に」。
## 流れはボスごとに違うが、骨組みは同じ: 最後の力をふりしぼる → 力が途切れる（オーラが明滅して消える・光が消える）
## → 体が重くなって崩れる・うなだれる → 色が抜けたまま、その場で動かなくなる（逃げない・爆発しない・消えない。結果の画面まで残る）。
## 本体の絵は伸縮・回転しない。崩れる動きは、ポーズの切り替えと「上の帯を下へずらす」（膝が折れる・へたり込む・肩で息をする）だけ。
## 色が抜けるのは本番の絵のシェーダーの desat（石像のように色を抜く）と modulate の暗さ。最後の力の光は単色の板（boss_flat）。

## 色が抜ける量（0〜1）・暗くなる量（0〜1）
var drain := 0.0
var dim := 0.0
## 最後の力の光（本体の形の単色の板を重ねる。0〜1）と色
var flare := 0.0
var flare_col := Color(1.0, 0.4, 0.4)
## 上の帯を下へずらす量（px）と、帯の境目（ステージの y）。sag_split が INF なら、ずらさない
var sag := 0.0
var sag_split := INF

func setup() -> void:
	super.setup()
	keep_aura()
	_bubble = BubbleLayer.new()
	_bubble.name = "SurvivalBubble"
	_bubble.z_index = 7
	_bubble.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bubble.draw_fn = _draw_bubble
	p.stage.add_child(_bubble)

func _cleanup() -> void:
	super._cleanup()
	if is_instance_valid(_bubble):
		_bubble.queue_free()

# --- 吹き出し（せりふ） --------------------------------------------------------
## 2026-12-05 ユーザーの指示で、覚醒後の「力尽きる」に最後のせりふを付ける（武者・ヒーロー・聖獣・花・給仕長・紳士）。
## 吹き出しは粒（z6）より前の専用の層（z7）に描く。開く（下から上へ0.1秒）→ 1文字ずつ出る（句読点・…で少し止まる）
## → 読み終える時間だけ残る → 0.2秒で消える。退場の長さの中で閉じる（退場の後に「耐久成功！」の帯が出るため）。
## 2026-12-05 ユーザー「吹き出しはプレイヤーが英語にしてたら英語になるように」→ せりふは翻訳の表 localization/ui_strings.csv
## （キーは日本語のせりふ）から、ゲームの言語（TranslationServer の locale）で引く。日本語ならそのまま。
## 英語は文字数が日本語の約2.6倍なので、1秒に出す文字数も2.6倍にして、日本語と同じくらいの長さで読み終わるようにする。
const EN_SPEED := 2.6
var _line_en := false

## 吹き出しのせりふ（日本語のせりふをキーにして、今の言語のせりふを返す）。
static func line_for_locale(text: String) -> String:
	if TranslationServer.get_locale().begins_with("ja"):
		return text
	return String(TranslationServer.translate(text))

class BubbleLayer extends Node2D:
	var draw_fn: Callable
	func _process(_delta: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if draw_fn.is_valid():
			draw_fn.call(self)

const BUBBLE_FONT_SIZE := 20
const BUBBLE_LINE_H := 30
const BUBBLE_PAD := Vector2(18, 10)
const BUBBLE_TAIL := 18
const BUBBLE_FILL := Color(0.05, 0.05, 0.07, 0.92)
const BUBBLE_EDGE := Color(0.93, 0.91, 0.86)
const BUBBLE_TEXT := Color(0.98, 0.96, 0.92)
const BUBBLE_OPEN := 0.1
const BUBBLE_FADE := 0.2
const TYPE_CPS := 14.0
const PAUSE_CHARS := "…。、！？"
var _bubble: Node2D
## せりふ（改行は \n）・出し始める時刻・尾の先（口・頭の上。ステージの座標。毎コマ動かしてよい）・飾りの色
var line_text := ""
var line_t0 := INF
var line_tip := Vector2.ZERO
var line_accent := Color(0.93, 0.91, 0.86)
## 1秒に出す文字数・読み終えた後に残す長さ（負なら文字数から決める）・1文字の音の高さ
var line_cps := TYPE_CPS
var line_hold := -1.0
var line_pitch := 1.0
## 箱のうち尾の先より左に出す割合（0〜1。頭の右に高い物があるボスは大きく）
var line_lean := 0.7
## 改行のところで止める長さ（秒。1行目を出し終えてから、間をおいて2行目を出す）
var line_break_pause := 0.0
var _line_times: Array = []
var _line_key := ""

## せりふを決める（setup で1回）。
func say(text: String, t0: float, accent: Color, cps: float = TYPE_CPS, hold: float = -1.0, pitch: float = 1.0) -> void:
	var shown := line_for_locale(text)
	_line_en = shown != text
	line_text = shown
	line_t0 = t0
	line_accent = accent
	line_cps = cps * (EN_SPEED if _line_en else 1.0)
	line_hold = hold
	line_pitch = pitch
	_line_key = ""

## 各文字が出る時刻（t0 から）。改行は時間を使わない。
func _times() -> Array:
	var key := "%s|%s|%s|%s" % [line_text, line_cps, _line_en, line_break_pause]
	if key == _line_key:
		return _line_times
	_line_key = key
	_line_times = []
	var t := BUBBLE_OPEN + 0.04
	for i in range(line_text.length()):
		var c := line_text[i]
		_line_times.append(t)
		if c == "\n":
			t += line_break_pause
			continue
		t += 1.0 / line_cps
		if PAUSE_CHARS.contains(c) or (_line_en and ".,!?".contains(c)):
			t += 0.22
	return _line_times

## 読む量（文字数。英語は日本語の文字数に直す）
func _visible_count() -> int:
	var n := line_text.replace("\n", "").length()
	return int(ceilf(n / EN_SPEED)) if _line_en else n

## 全部の文字が出終わる時刻・閉じ始める時刻・消え終わる時刻（退場の時刻）
func line_typed() -> float:
	var ts := _times()
	return line_t0 + (float(ts[-1]) + 1.0 / line_cps if not ts.is_empty() else BUBBLE_OPEN)

func line_close() -> float:
	var hold := line_hold if line_hold >= 0.0 else maxf(1.2, 0.6 + 0.05 * _visible_count())
	return line_typed() + hold

func line_end() -> float:
	return line_close() + BUBBLE_FADE

## 吹き出しの音（advance から毎コマ呼ぶ）: 開く音と、2文字ごとの小さな音。
func talk(t: float) -> void:
	if line_text.is_empty() or t < line_t0:
		return
	p.at(line_t0, "bubble_open", func(): p.sfx.play("game:ui_cursor", -12.0, 0.0, -1.0, 0.85))
	var ts := _times()
	var n := 0
	# 小さな音は日本語は2文字ごと、英語は5文字ごと（同じくらいの間隔で鳴る）
	var step := 5 if _line_en else 2
	for i in range(line_text.length()):
		if " \n…。、.,!?'".contains(line_text[i]):
			continue
		n += 1
		if n % step == 1 or step == 1:
			var at := line_t0 + float(ts[i])
			if t >= at:
				p.at(at, "blip%d" % i, func(): p.sfx.play("game:ui_cursor", -21.0, 0.0, 0.08, line_pitch * (1.0 + 0.04 * float(i % 3))))

func _draw_bubble(ci: CanvasItem) -> void:
	if line_text.is_empty() or age < line_t0 or age > line_end():
		return
	var a := age - line_t0
	var alpha := 1.0 - smoothstep(line_close(), line_end(), age)
	var font := ThemeDB.fallback_font
	var lines := line_text.split("\n")
	var w := 0.0
	for l in lines:
		w = maxf(w, font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, BUBBLE_FONT_SIZE).x)
	var size := Vector2(ceilf((w + BUBBLE_PAD.x * 2.0) / 2.0) * 2.0, lines.size() * BUBBLE_LINE_H + BUBBLE_PAD.y * 2.0)
	var tip := line_tip.snapped(Vector2(2, 2))
	var bottom := tip.y - BUBBLE_TAIL
	# 箱は尾の先より少し左（味方の側）へ。画面の外に出さない
	var x := clampf(roundf((tip.x - size.x * line_lean) / 2.0) * 2.0, 12.0, 1268.0 - size.x)
	var k := smoothstep(0.0, BUBBLE_OPEN, a)
	var h := maxf(6.0, roundf(size.y * k / 2.0) * 2.0)
	var y := bottom - h
	var edge := Color(BUBBLE_EDGE, alpha)
	var fill := Color(BUBBLE_FILL, BUBBLE_FILL.a * alpha)
	# 影 → 縁（角を1段落とす）→ 中
	ci.draw_rect(Rect2(x + 4, y + 4, size.x - 4, h), Color(0, 0, 0, 0.3 * alpha))
	ci.draw_rect(Rect2(x + 2, y, size.x - 4, h), edge)
	ci.draw_rect(Rect2(x, y + 2, size.x, h - 4), edge)
	ci.draw_rect(Rect2(x + 4, y + 2, size.x - 8, h - 4), fill)
	ci.draw_rect(Rect2(x + 2, y + 4, size.x - 4, h - 8), fill)
	if k < 1.0:
		return
	# 飾りの線（ボスの色。上の縁の内側）
	ci.draw_rect(Rect2(x + 6, y + 4, size.x - 12, 2), Color(line_accent, 0.85 * alpha))
	# 尾（2px ずつ細くなる段。根元は箱の下の縁を開ける）
	var base_x := clampf(tip.x + 8.0, x + 18.0, x + size.x - 24.0)
	var rows := int(BUBBLE_TAIL / 2.0)
	for r in range(rows + 1):
		var q := float(r) / rows
		var cx := roundf(lerpf(base_x, tip.x, q) / 2.0) * 2.0
		var wr := maxf(2.0, roundf(lerpf(16.0, 2.0, q) / 2.0) * 2.0)
		var yy := bottom - 2.0 + r * 2.0
		ci.draw_rect(Rect2(cx - wr * 0.5 - 2.0, yy, wr + 4.0, 2), edge)
		if wr > 2.0 and r < rows:
			ci.draw_rect(Rect2(cx - wr * 0.5, yy - (2.0 if r == 0 else 0.0), wr, 2.0 if r > 0 else 4.0), fill)
	# 文字（1文字ずつ）
	var ts := _times()
	var asc := font.get_ascent(BUBBLE_FONT_SIZE)
	var dsc := font.get_descent(BUBBLE_FONT_SIZE)
	var idx := 0
	for li in range(lines.size()):
		var l: String = lines[li]
		var shown := 0
		for ci_ in range(l.length()):
			if a >= float(ts[idx + ci_]):
				shown = ci_ + 1
		idx += l.length() + 1
		if shown <= 0:
			continue
		var base_y := y + BUBBLE_PAD.y + li * BUBBLE_LINE_H + (BUBBLE_LINE_H - asc - dsc) * 0.5 + asc
		ci.draw_string(font, Vector2(x + BUBBLE_PAD.x, roundf(base_y)), l.substr(0, shown), HORIZONTAL_ALIGNMENT_LEFT, -1, BUBBLE_FONT_SIZE, Color(BUBBLE_TEXT, alpha))

func body_col() -> Color:
	var k := 1.0 - 0.42 * dim
	return Color(k, k, k * 1.03, 1.0)

func apply_drain() -> void:
	p.shader(p.boss_body, "desat", clampf(drain, 0.0, 1.0))

## 戦闘の12ポーズの絵（Sprites）を、上の帯をずらして描く。コマ絵・キーポーズのボスは上書きする。
func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	if sag <= 0.5 or sag_split == INF:
		super.draw_sprite(ci, mod)
		return
	_band(ci, mod, sag_split, INF, 0.0)
	_band(ci, mod, -INF, sag_split, roundf(sag / 2.0) * 2.0)

func _band(ci: CanvasItem, mod: Color, y0: float, y1: float, dy: float) -> void:
	var tex := Sprites.texture(asset, int(bs.get("pose", 0)))
	if tex == null or mod.a <= 0.003:
		return
	var m := Sprites.meta(asset)
	var s: float = m.scale
	var foot: Vector2 = (Vector2(bs.foot) + Vector2(0, sink)).round()
	var o := Sprites.origin(asset, foot)
	var size: Vector2 = Vector2(m.canvas) * s
	var a := clampf(y0 - o.y, 0.0, size.y)
	var b := clampf(y1 - o.y, 0.0, size.y)
	if b <= a:
		return
	if flip:
		ci.draw_set_transform(Vector2(2.0 * foot.x, 0), 0.0, Vector2(-1, 1))
	ci.draw_texture_rect_region(tex, Rect2(Vector2(o.x, o.y + a + dy), Vector2(size.x, b - a)), Rect2(0, a / s, m.canvas.x, (b - a) / s), mod)
	if flip:
		ci.draw_set_transform(Vector2.ZERO)

## キーポーズの絵（320×180、戦闘と同じ2倍・足元）を、split より上の帯を dy 下へずらして描く。
func draw_keypose_sag(ci: CanvasItem, tex: Texture2D, origin: Vector2, foot: Vector2, mod: Color, split_y: float, dy: float) -> void:
	if tex == null or mod.a <= 0.003:
		return
	var o := (foot - origin * 2.0).round()
	var size := tex.get_size() * 2.0
	dy = roundf(dy / 2.0) * 2.0
	if dy <= 0.0 or split_y == INF:
		ci.draw_texture_rect(tex, Rect2(o, size), false, mod)
		return
	var cut := roundf(clampf(split_y - o.y, 0.0, size.y) / 2.0) * 2.0
	ci.draw_texture_rect_region(tex, Rect2(o + Vector2(0, cut), Vector2(size.x, size.y - cut)), Rect2(0, cut / 2.0, tex.get_size().x, (size.y - cut) / 2.0), mod)
	ci.draw_texture_rect_region(tex, Rect2(o + Vector2(0, dy), Vector2(size.x, cut)), Rect2(0, 0, tex.get_size().x, cut / 2.0), mod)

func _draw_body(ci: CanvasItem) -> void:
	if bs.is_empty():
		return
	draw_sprite(ci, body_col())

func _draw_flat(ci: CanvasItem) -> void:
	if bs.is_empty() or flare <= 0.003:
		return
	p.shader(p.boss_flat, "flat_color", flare_col)
	draw_sprite(ci, Color(1, 1, 1, clampf(flare, 0.0, 1.0)))

## 覚醒後の常時オーラが、途切れ途切れに明滅しながら消える（t0〜t1）。
func sputter_aura(t: float, t0: float, t1: float) -> void:
	if not awake:
		return
	if t < t0:
		fade_aura(1.0)
		return
	var q := clampf((t - t0) / (t1 - t0), 0.0, 1.0)
	var on := n1(int(t * 16.0), 5) > q * 0.9
	fade_aura((1.0 - q) * (1.0 if on else 0.2))

## 肩で息をする（重い呼吸）: 0 か 2px（ゆっくり、吸う時に上がる）。
static func breath(t: float, period: float = 1.1) -> float:
	return 2.0 if fposmod(t, period) < period * 0.45 else 0.0

## 力が尽きる明滅（だんだん消えている時間が長くなる）: 0〜1
static func flicker(t: float, q: float, seed_: int = 3) -> float:
	return 0.0 if n1(int(t * 18.0), seed_) < q else 1.0

## ドット（2px）の丸い光
static func glow(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if r < 1.0 or col.a <= 0.003:
		return
	ci.draw_circle(c.snapped(Vector2(2, 2)), r, col)
