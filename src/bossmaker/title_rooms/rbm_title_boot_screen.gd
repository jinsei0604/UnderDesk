extends Control
## タイトルの演出 A2（2026-12-21 ユーザー決定）のモニターの中の起動の画面。576x336 = 288x168 のドットを2倍で描く。
## 光の線が開く → 網の目が上から描かれる → カセットの印が差し込まれる → ロゴ → ゲージ → READY。
## 試作: C:\src\tools\claude-mc\title_boot_1221\boot_screen2.gd の A2（A1・A3 は使わないので入れていない）。
## t は起動の画面の時刻（秒）。t < 0 の間は黒。t を入れた時だけ描き直す。

const S := 2.0
const SIZE := Vector2(288 * S, 168 * S)
const FONT := preload("res://assets_bossmaker/fonts/PixelMplus12-Regular.ttf")
const BG := Color("07141b")
const GRID := Color(0.12, 0.31, 0.36, 0.22)
const CYAN := Color("39c6d8")
const WHITE := Color("e4f5f7")
const GOLD := Color("ffe38a")
const WORD := "MAKERS & CHALLENGERS"

var t := -1.0:
	set(v):
		t = v
		queue_redraw()

func _init() -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func box(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x * S, y * S, w * S, h * S), c)

func frame_box(x: float, y: float, w: float, h: float, c: Color) -> void:
	box(x, y, w, 1, c); box(x, y + h - 1, w, 1, c); box(x, y, 1, h, c); box(x + w - 1, y, 1, h, c)

func text(x: float, base_y: float, s: String, c: Color) -> void:
	draw_string(FONT, Vector2(x * S, base_y * S), s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * S), c)

func width(s: String) -> float:
	return FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * S)).x / S

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color.BLACK)
	if t < 0.0: return
	var u := t
	if u < 0.16:
		# 光の線が横に伸び（0〜0.08）、上下に開く（0.08〜0.16）
		var k := clampf(u / 0.08, 0.0, 1.0)
		var w := roundf(288.0 * (1.0 - pow(1.0 - k, 3.0)))
		var o := clampf((u - 0.08) / 0.08, 0.0, 1.0)
		var h := maxf(1.0, roundf(168.0 * o * o))
		box((288.0 - w) * 0.5, 84.0 - h * 0.5, w, h, BG.lerp(Color("bff3ff"), 0.45 * (1.0 - o)))
		box((288.0 - w) * 0.5, 83.0, w, 2, Color("e8fbff") * Color(1, 1, 1, 1.0 - o))
		return
	draw_rect(Rect2(Vector2.ZERO, SIZE), BG)
	# 網の目が上から描かれる（0.16〜0.36）
	var gy := 168.0 * clampf((u - 0.16) / 0.2, 0.0, 1.0)
	for x in range(8, 288, 16): box(x, 0, 1, gy, GRID)
	for y in range(4, int(gy), 16): box(0, y, 288, 1, GRID)
	if gy < 168.0: box(0, gy, 288, 1, CYAN * Color(1, 1, 1, 0.5))
	# カセットの印（0.30 から上から差し込まれ、0.46 で止まる）
	var c0 := 0.30
	if u >= c0:
		var k := clampf((u - c0) / 0.16, 0.0, 1.0)
		var y := lerpf(-34.0, 40.0, k * k)
		if u > c0 + 0.16 and u < c0 + 0.22: y += 1.0
		_cassette(126.0, y)
		if u >= c0 + 0.16:
			var f := clampf(1.0 - (u - c0 - 0.16) / 0.2, 0.0, 1.0)
			box(118, 71, 52, 1, CYAN * Color(1, 1, 1, f))
	# ロゴ（0.44 から 1文字 0.018 秒。MAKERS だけ金）
	var l0 := 0.44
	var n := clampi(int((u - l0) / 0.018), 0, WORD.length())
	var x0 := roundf((288.0 - width(WORD)) * 0.5)
	if u >= l0:
		var head := mini(n, 6)
		text(x0, 96, WORD.substr(0, head), GOLD)
		if n > 6: text(x0 + width("MAKERS"), 96, WORD.substr(6, n - 6), WHITE)
		if n < WORD.length(): box(x0 + width(WORD.substr(0, n)) + 1, 86, 6, 11, CYAN)
	# ロゴを光が横切る（1.42〜1.62）
	if u >= 1.42 and u < 1.62:
		var sx := x0 - 10.0 + (width(WORD) + 20.0) * (u - 1.42) / 0.2
		box(sx, 84, 3, 14, Color(1, 1, 1, 0.55))
		box(sx + 4, 84, 1, 14, Color(1, 1, 1, 0.3))
	_gauge(u - 0.42, 110.0, 0.4)

## カセットの印（36x30 ドット。決まったカセット 案1 の形: 灰色の本体・左右のみぞ・ラベルの絵・下の差し込み口）
func _cassette(x: float, y: float) -> void:
	box(x, y, 36, 30, Color("15242c"))
	box(x + 1, y + 1, 34, 28, Color("9aa3ad"))
	box(x + 1, y + 1, 34, 1, Color("d0d7de"))
	box(x + 1, y + 2, 1, 26, Color("bcc4cc"))
	box(x + 2, y + 27, 33, 1, Color("66707c"))
	for i in range(5):
		box(x + 2, y + 6 + i * 3, 3, 1, Color("6d7783"))
		box(x + 31, y + 6 + i * 3, 3, 1, Color("6d7783"))
	box(x + 6, y + 3, 24, 21, Color("15242c"))
	box(x + 7, y + 4, 22, 9, Color("2b5f8f"))
	box(x + 7, y + 4, 22, 1, Color("4a86b8"))
	box(x + 7, y + 13, 22, 4, Color("3f8f4f"))
	box(x + 10, y + 12, 6, 2, Color("57a862"))
	box(x + 20, y + 6, 4, 4, Color("ffe38a"))
	box(x + 7, y + 17, 22, 6, Color("f1e8d2"))
	box(x + 9, y + 18, 14, 1, Color("c9473a"))
	box(x + 9, y + 20, 10, 1, Color("6b6355"))
	box(x + 12, y + 25, 12, 4, Color("5a6470"))
	box(x + 13, y + 26, 10, 2, Color("2a323c"))

## ゲージ（10こま。開始 0.5 から 0.06 秒ごと、1.12 で光って READY）
func _gauge(u: float, gy: float, appear: float) -> void:
	var gx := 144.0 - 61.0
	if u >= appear:
		frame_box(gx, gy, 122, 9, CYAN)
		for i in range(10):
			if u >= 0.5 + i * 0.06:
				box(gx + 2 + i * 12, gy + 2, 10, 5, CYAN)
	if u >= 1.12:
		var f := clampf(1.0 - (u - 1.12) / 0.3, 0.0, 1.0)
		box(gx - 1, gy - 1, 124, 11, Color(1, 1, 1, f * 0.9))
		if u >= 1.16: text(144.0 - width("READY") * 0.5, gy + 22, "READY", CYAN * Color(1, 1, 1, clampf((u - 1.16) / 0.06, 0.0, 1.0)))
