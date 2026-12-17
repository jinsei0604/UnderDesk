extends RefCounted
## 挑戦の戦闘の終わりの大きな飾り字（VICTORY!・SURVIVED!・CLEAR・GAME OVER。表示専用。2026-12-17 ユーザーが候補7つから選んだ3番）。
## - 高さ14ドットの手描きの形を、2色のべた塗り＋1ドットの縁＋右下へ1ドットの影で塗る。金属のような段や、ほかの絵より細かいドットは
##   使わない（ユーザー「AI感がある、昔の感じがない」で金属の字をやめた）。
## - 1ドット = 320×180 の画面の1ドット（論理座標の4px）。テレビの絵と同じ粗さ。
## - row() が1字ずつの絵と場所を作り、coin() などが時刻だけから描く（戦闘の状態は読まない）。

const GLYPHS := {
	"C": ["....#####..#", "..###...####", ".###.....###", ".##.......##", "###........#", "###.........", "###.........", "###.........", "###.........", "###........#", ".##.......##", ".###.....##.", "..###...##..", "....####...."],
	"L": ["######.....", ".###.......", ".###.......", ".###.......", ".###.......", ".###.......", ".###.......", ".###.......", ".###.......", ".###......#", ".###......#", ".###.....##", ".###....###", "###########"],
	"E": ["###########", ".###....###", ".###.....##", ".###......#", ".###...#...", ".###..##...", ".#######...", ".###..##...", ".###...#...", ".###......#", ".###......#", ".###.....##", ".###....###", "###########"],
	"A": ["......##......", "......##......", ".....####.....", ".....####.....", "....#.###.....", "....#.####....", "...#...###....", "...#...###....", "...########...", "..#.....###...", "..#.....###...", ".#.......###..", ".#.......###..", "####....######"],
	"R": ["#########....", ".###...###...", ".###....###..", ".###....###..", ".###....###..", ".###....##...", ".###...##....", ".#######.....", ".###.###.....", ".###..###....", ".###..###....", ".###...###...", ".###...####..", "#####...#####"],
	"G": ["....#####..#.", "..###...####.", ".###.....###.", ".##.......##.", "###........#.", "###..........", "###..........", "###....######", "###......###.", "###......###.", ".##......###.", ".###.....###.", "..###...####.", "....#####..#."],
	"M": ["####........####", ".###........###.", ".####......####.", ".####......####.", ".#.###....#.###.", ".#.###....#.###.", ".#.###....#.###.", ".#..###..#..###.", ".#..###..#..###.", ".#...####...###.", ".#...####...###.", ".#....##....###.", ".#....##....###.", "###...##...#####"],
	"O": ["....#####....", "..###...###..", ".###.....###.", ".##.......##.", "###.......###", "###.......###", "###.......###", "###.......###", "###.......###", "###.......###", ".##.......##.", ".###.....###.", "..###...###..", "....#####...."],
	"V": ["######...#####", ".####......#..", "..###......#..", "..####....#...", "...###....#...", "...####...#...", "....###..#....", "....###..#....", "....####.#....", ".....####.....", ".....####.....", "......##......", "......##......", "......##......"],
	"I": ["#####", ".###.", ".###.", ".###.", ".###.", ".###.", ".###.", ".###.", ".###.", ".###.", ".###.", ".###.", ".###.", "#####"],
	"T": ["#############", "###..###..###", "##...###...##", "#....###....#", "#....###....#", ".....###.....", ".....###.....", ".....###.....", ".....###.....", ".....###.....", ".....###.....", ".....###.....", ".....###.....", "....#####...."],
	"Y": ["######..#####", ".####.....#..", "..###.....#..", "..####...#...", "...###...#...", "...####.#....", "....###.#....", "....####.....", ".....###.....", ".....###.....", ".....###.....", ".....###.....", ".....###.....", "....#####...."],
	"S": ["..#####..#", ".##...####", "##.....###", "###.....##", "####.....#", "#######...", ".########.", "..########", "....######", "#.....####", "##.....###", "###.....##", "####...##.", "#..#####.."],
	"U": ["#####...#####", ".###......#..", ".###......#..", ".###......#..", ".###......#..", ".###......#..", ".###......#..", ".###......#..", ".###......#..", ".###......#..", ".###......#..", "..###....#...", "..####..##...", "....#####...."],
	"D": ["#########....", ".###...###...", ".###....###..", ".###.....##..", ".###.....###.", ".###.....###.", ".###.....###.", ".###.....###.", ".###.....###.", ".###.....###.", ".###.....##..", ".###....###..", ".###...###...", "#########...."],
	"!": [".##.", "####", "####", "####", "####", ".##.", ".##.", ".##.", ".##.", "....", "....", ".##.", "####", ".##."],
}
const ROWS := 14
const GAP := 2
const SPACE := 8
## 字の絵のまわりの余白（左上は縁1、右下は縁1＋影1）。
const PAD := 2
## 塗り: 上の2/3・下の1/3・縁と影。
const BLUE := [Color("ffffff"), Color("b8d0f8"), Color("101840")]
const RED := [Color("ffffff"), Color("e0a0a0"), Color("280810")]
const GLINT := Color(1.0, 0.98, 0.88)
const SPARK := Color("fff6c4")
const YELLOW := Color("ffe25a")
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## 網の目で現れる段の数（GAME OVER）。
const DISSOLVE_STEPS := 5

## 語の幅（ドット。縁は含まない）。
static func width(word: String) -> int:
	var total := 0
	for ch in word:
		total += SPACE if ch == " " else String(GLYPHS[ch][0]).length() + GAP
	return total - GAP

## 1字ずつの絵と場所。center_x・top は字の形（縁を除く）の中央と上端のドット。with_steps: 網の目で現れる途中の絵も作る。
## 返り値: [{tex, white, steps, x, y, w, h}]（x・y・w・h は余白つきの絵の場所、ドット）。
static func row(word: String, paint: Array, center_x: int, top: int, with_steps := false) -> Array:
	var x := center_x - (width(word) + 8) / 2 + 4
	var out: Array = []
	for ch in word:
		if ch == " ":
			x += SPACE
			continue
		var image := letter_image(ch, paint)
		var e := {"tex": ImageTexture.create_from_image(image), "white": ImageTexture.create_from_image(_silhouette(image)), "steps": [],
			"x": x - PAD, "y": top - PAD, "w": image.get_width(), "h": image.get_height()}
		if with_steps:
			for k in DISSOLVE_STEPS:
				e.steps.append(ImageTexture.create_from_image(_sieve(image, (k + 1) / float(DISSOLVE_STEPS))))
		out.append(e)
		x += String(GLYPHS[ch][0]).length() + GAP
	return out

static func letter_image(ch: String, paint: Array) -> Image:
	var rows: Array = GLYPHS[ch]
	var w := String(rows[0]).length()
	var image := Image.create(w + PAD * 2, ROWS + PAD * 2, false, Image.FORMAT_RGBA8)
	for d in [1, 0]:   # 影 → 縁（どちらも同じ濃い色で、形を1ドット太らせた物）
		for y in ROWS:
			for x in w:
				if rows[y][x] == "#":
					image.fill_rect(Rect2i(x + PAD - 1 + d, y + PAD - 1 + d, 3, 3), paint[2])
	for y in ROWS:
		for x in w:
			if rows[y][x] == "#":
				image.set_pixel(x + PAD, y + PAD, paint[1] if y * 3 / ROWS >= 2 else paint[0])
	return image

static func _silhouette(image: Image) -> Image:
	var out := image.duplicate() as Image
	for y in out.get_height():
		for x in out.get_width():
			if out.get_pixel(x, y).a > 0.0:
				out.set_pixel(x, y, GLINT)
	return out

static func _sieve(image: Image, part: float) -> Image:
	var out := image.duplicate() as Image
	for y in out.get_height():
		for x in out.get_width():
			if (BAYER[(y & 3) * 4 + (x & 3)] + 0.5) / 16.0 > part:
				out.set_pixel(x, y, Color(0, 0, 0, 0))
	return out

# ---------------------------------------------------------------------------
# 動き（t と at は同じ時計の秒。u = 1ドットの px）

## 1字を置く。squash: 横の縮み（硬貨のように回る途中）。
static func put(c: CanvasItem, tex: Texture2D, x: float, y: float, u: float, squash := 1.0) -> void:
	var w := tex.get_width() * u
	var ww := maxf(u, roundf(w * squash / u / 2.0) * 2.0 * u) if squash < 1.0 else w
	c.draw_texture_rect(tex, Rect2(x * u + floorf((w - ww) * 0.5 / u) * u, y * u, ww, tex.get_height() * u), false)

## 硬貨のように回って表になり、軽く沈んで止まる。出た瞬間に火花が散る。
static func coin(c: CanvasItem, e: Dictionary, age: float, u: float) -> void:
	if age < 0.0:
		return
	var squash := 0.16 if age < 0.034 else (0.5 if age < 0.067 else (0.85 if age < 0.10 else 1.0))
	var dy := -4.0 if age < 0.034 else (-3.0 if age < 0.067 else (-1.0 if age < 0.10 else (1.0 if age < 0.15 else 0.0)))
	put(c, e.white if age < 0.067 else e.tex, e.x, e.y + dy, u, squash)
	if age < 0.26:
		var middle := Vector2(e.x + e.w * 0.5, e.y + e.h * 0.5)
		var k := ceilf(age / 0.26 * 6.0) / 6.0
		for i in 8:
			var d := Vector2.from_angle(TAU * (i + 0.5) / 8.0)
			var q := middle + d * Vector2(e.w * 0.5, e.h * 0.5) * (0.9 + 0.75 * k)
			var n := 2.0 if k < 0.5 else 1.0
			c.draw_rect(Rect2((q - Vector2(n, n) * 0.5).floor() * u, Vector2(n, n) * u), SPARK if i % 2 else YELLOW)

## 字の上を斜めに走る光。
static func shine(c: CanvasItem, list: Array, age: float, length: float, u: float) -> void:
	var v := age / length
	if v <= 0.0 or v >= 1.0 or list.is_empty():
		return
	var head := lerpf(list[0].x - 10.0, list[-1].x + list[-1].w + 26.0, v)
	for e: Dictionary in list:
		for y in int(e.h):
			for s: Array in [[0.0, 4.0], [6.0, 2.0]]:
				var a := maxf(floorf(head - y * 0.6 - s[0] - e.x), 0.0)
				var b := minf(floorf(head - y * 0.6 - s[0] - e.x) + s[1], e.w)
				if b > a:
					c.draw_texture_rect_region(e.white, Rect2((e.x + a) * u, (e.y + y) * u, (b - a) * u, u), Rect2(a, y, b - a, 1))

## 字のどこかで、ときどき小さな星が光る。
static func twinkle(c: CanvasItem, list: Array, age: float, u: float) -> void:
	if age < 0.0 or list.is_empty():
		return
	for i in 4:
		var v := age / 1.1 + i * 0.25
		var a := fposmod(v, 1.0) * 1.1
		if a > 0.36:
			continue
		var r := fposmod(sin((floorf(v) * 7.0 + i * 13.0) * 12.9898) * 43758.5453, 1.0)
		var e: Dictionary = list[int(r * list.size()) % list.size()]
		_star(c, floorf(e.x + PAD + fposmod(r * 17.3, 1.0) * (e.w - PAD * 2)), floorf(e.y + PAD + fposmod(r * 31.7, 1.0) * ROWS), a, u)

static func _star(c: CanvasItem, x: float, y: float, a: float, u: float) -> void:
	var n: int = [0, 1, 3, 1, 0][clampi(int(a / 0.072), 0, 4)]
	c.draw_rect(Rect2((x - n) * u, y * u, (n * 2 + 1) * u, u), Color.WHITE)
	c.draw_rect(Rect2(x * u, (y - n) * u, u, (n * 2 + 1) * u), Color.WHITE)
