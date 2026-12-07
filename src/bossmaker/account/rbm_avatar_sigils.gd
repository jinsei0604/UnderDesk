extends RefCounted
## アカウントの画像の「しるし」（2026-12-07、Claude の案をユーザーが採用「きみの案良すぎる。全部実装しよう」）。
## キャラ・ボスの顔ではなく、そのキャラを表す品の絵。初期のアイコンと同じ 32×32 のドット絵・同じ陰影の付け方
## （縁は暗く、右下に影、左上に光）で、背景はそのキャラの色の段々（機械武者だけ紙の色）。
## - ボスのしるし（15）: スライムの雫・月に吠える・黒い兜・竜の玉・鬼火・核の石・墨の円相と刀・環のある星・紅の眼差し・
##   ボタンの目・ヒーローの紋章・金環・白磁の花・熔けた核・懐中時計。
## - 味方の得物（5）: 勇者の剣・銀の呼び鈴・癒しの杖・旅の笠・鉄の槌。
## 画像の id は RBMAvatar.SIGIL_PREFIX ＋ キャラの id（"sigil_dragon" など）。絵は tools/make_account_avatars.gd が前もって
## 画像にする（RBMAvatar.IMAGE_DIR）。試作: prototypes/account_page_2026-12-07/tools/sigil_avatars.gd。表示専用。
const N := 32

## [キャラの id, 名前（翻訳の元）, 背景の色]
const BOSSES := [
	["slime", "スライムの雫", "c8403c"], ["wolf", "月に吠える", "3e64b0"], ["knight", "黒い兜", "5a3e8a"],
	["dragon", "竜の玉", "a01422"], ["ghost", "鬼火", "c87420"], ["golem", "核の石", "6a58a8"],
	["musha", "墨の円相と刀", "e6e0d2"], ["astronaut", "環のある星", "2e2478"], ["gentleman", "紅の眼差し", "3a2f5c"],
	["plush", "ボタンの目", "7a5a40"], ["hero_boss", "ヒーローの紋章", "1f4ea8"], ["lion", "金環", "a0501a"],
	["flower", "白磁の花", "6e1640"], ["lava", "熔けた核", "8a2008"], ["clock", "懐中時計", "145a78"],
]
const ALLIES := [
	["hero", "勇者の剣", "c83a38"], ["butler", "銀の呼び鈴", "2f6cc0"], ["healer", "癒しの杖", "b08a20"],
	["samurai", "旅の笠", "4a8a2a"], ["tank", "鉄の槌", "6c7078"],
]

static func has(id: String) -> bool:
	return not _entry(id).is_empty()

## 名前（翻訳の元の日本語）。知らない物は空。
static func name_of(id: String) -> String:
	var e := _entry(id)
	return str(e[1]) if not e.is_empty() else ""

static func _entry(id: String) -> Array:
	for e in BOSSES + ALLIES:
		if str(e[0]) == id:
			return e
	return []

## しるしの絵（32×32）。知らない名前は空の絵（背景だけ）。
static func image(id: String) -> Image:
	var theme := Color(str(_theme(id)))
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	_background(img, theme, id == "musha")
	match id:
		"slime": _slime(img)
		"wolf": _wolf(img)
		"knight": _knight(img)
		"dragon": _dragon(img)
		"ghost": _ghost(img)
		"golem": _golem(img)
		"musha": _musha(img)
		"astronaut": _astronaut(img)
		"gentleman": _gentleman(img)
		"plush": _plush(img)
		"hero_boss": _hero_boss(img)
		"lion": _lion(img)
		"flower": _flower(img)
		"lava": _lava(img)
		"clock": _clock(img)
		"hero": _sword(img)
		"butler": _bell(img)
		"healer": _staff(img)
		"samurai": _kasa(img)
		"tank": _hammer(img)
	return img

static func _theme(id: String) -> String:
	var e := _entry(id)
	return str(e[2]) if not e.is_empty() else "1a3a44"

## 背景: 上が明るい5段（初期のアイコンと同じ並び）。墨（機械武者）は紙の色。
static func _background(img: Image, theme: Color, paper: bool) -> void:
	for y in range(N):
		var k := float(mini(4, y * 5 / N)) / 4.0
		var c: Color
		if paper:
			c = Color("e8e2d4").lerp(Color("c4bca8"), k)
		else:
			c = theme.darkened(0.6).lerp(theme.darkened(0.8), k)
		for x in range(N):
			img.set_pixel(x, y, c)

## 形を塗る。mode: "shade"=縁・影・光（初期のアイコンと同じ規則）、"flat"=1色、"rim"=縁だけ暗く中は1色。
static func fill(img: Image, inside: Callable, base: Color, mode := "shade", outline := Color(0, 0, 0, 0)) -> void:
	var ol := outline if outline.a > 0.0 else base.darkened(0.72).lerp(Color("0a0d12"), 0.35)
	var shadow := base.darkened(0.3)
	var light := base.lightened(0.24)
	for y in range(N):
		for x in range(N):
			if not inside.call(x, y):
				continue
			var col := base
			if mode != "flat":
				var edge: bool = not (inside.call(x - 1, y) and inside.call(x + 1, y) and inside.call(x, y - 1) and inside.call(x, y + 1))
				if edge:
					col = ol
				elif mode == "shade":
					if not inside.call(x + 2, y) or not inside.call(x + 2, y + 2) or not inside.call(x, y + 2):
						col = shadow
					elif not inside.call(x - 2, y) or not inside.call(x - 2, y - 2) or not inside.call(x, y - 2):
						col = light
			img.set_pixel(x, y, col)

static func px(img: Image, pts: Array, col: Color) -> void:
	for p in pts:
		var v := p as Vector2i
		if v.x >= 0 and v.y >= 0 and v.x < N and v.y < N:
			img.set_pixelv(v, col)

static func E(cx: float, cy: float, rx: float, ry: float) -> Callable:
	return func(x: int, y: int) -> bool: return pow((x + 0.5 - cx) / rx, 2.0) + pow((y + 0.5 - cy) / ry, 2.0) <= 1.0

static func R(x0: int, y0: int, x1: int, y1: int) -> Callable:
	return func(x: int, y: int) -> bool: return x >= x0 and x < x1 and y >= y0 and y < y1

static func P(pts: Array) -> Callable:
	return func(x: int, y: int) -> bool: return _in_polygon(Vector2(x + 0.5, y + 0.5), pts)

## 太さ w の線（両端は丸い）
static func L(a: Vector2, b: Vector2, w: float) -> Callable:
	return func(x: int, y: int) -> bool:
		var pt := Vector2(x + 0.5, y + 0.5)
		return Geometry2D.get_closest_point_to_segment(pt, a, b).distance_to(pt) <= w * 0.5

static func RING(cx: float, cy: float, ro: float, ri: float) -> Callable:
	return func(x: int, y: int) -> bool:
		var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
		return d <= ro and d > ri

static func U(list: Array) -> Callable:
	return func(x: int, y: int) -> bool:
		for f in list:
			if (f as Callable).call(x, y):
				return true
		return false

static func SUB(a: Callable, b: Callable) -> Callable:
	return func(x: int, y: int) -> bool: return a.call(x, y) and not b.call(x, y)

static func AND(a: Callable, b: Callable) -> Callable:
	return func(x: int, y: int) -> bool: return a.call(x, y) and b.call(x, y)

static func _in_polygon(pt: Vector2, poly: Array) -> bool:
	var inside := false
	var j := poly.size() - 1
	for i in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[j]
		if (a.y > pt.y) != (b.y > pt.y) and pt.x < (b.x - a.x) * (pt.y - a.y) / (b.y - a.y) + a.x:
			inside = not inside
		j = i
	return inside

## 回した長方形（中心 c・長さ len・幅 w・角度 deg）
static func RR(c: Vector2, length: float, w: float, deg: float) -> Callable:
	var d := Vector2.RIGHT.rotated(deg_to_rad(deg))
	var n := d.orthogonal()
	var h := length * 0.5
	var k := w * 0.5
	return P([c - d * h - n * k, c + d * h - n * k, c + d * h + n * k, c - d * h + n * k])

# --- 15のボスのしるし --------------------------------------------------------------
static func _slime(img: Image) -> void:
	var body := U([E(16, 20.5, 9.5, 8.5), P([Vector2(16, 4), Vector2(7.2, 18), Vector2(24.8, 18)])])
	fill(img, body, Color("d8484a"))
	# 怒った目と口
	px(img, [Vector2i(11, 18), Vector2i(12, 19), Vector2i(13, 19), Vector2i(12, 20), Vector2i(13, 20)], Color("3a0c12"))
	px(img, [Vector2i(20, 18), Vector2i(19, 19), Vector2i(18, 19), Vector2i(19, 20), Vector2i(18, 20)], Color("3a0c12"))
	px(img, [Vector2i(14, 24), Vector2i(15, 23), Vector2i(16, 23), Vector2i(17, 24)], Color("3a0c12"))
	px(img, [Vector2i(12, 10), Vector2i(12, 11), Vector2i(11, 12), Vector2i(11, 13)], Color("ffc0b8"))

static func _wolf(img: Image) -> void:
	# 満月
	var moon := E(17, 14, 12.5, 12.5)
	fill(img, moon, Color("ece6c8"))
	px(img, [Vector2i(22, 18), Vector2i(23, 18), Vector2i(22, 19), Vector2i(26, 14), Vector2i(27, 14), Vector2i(20, 4), Vector2i(9, 20)], Color("cfc6a0"))
	# 月に吠える狼の横顔（影絵、上の縁に青い光）
	var wolf := P([Vector2(4, 32), Vector2(5, 22), Vector2(6.5, 15), Vector2(7.5, 7.5), Vector2(10.5, 11.5), Vector2(12.5, 5.5), Vector2(14.2, 11), Vector2(19, 8.5), Vector2(25, 5.5), Vector2(26.2, 7.6), Vector2(21.5, 11.2), Vector2(19.8, 12.6), Vector2(23.8, 12.6), Vector2(23.2, 14.2), Vector2(18, 17.2), Vector2(16.5, 22), Vector2(17, 32)])
	fill(img, wolf, Color("16224a"), "flat")
	for y in range(N):
		for x in range(N):
			if wolf.call(x, y) and not wolf.call(x, y - 1):
				img.set_pixel(x, y, Color("6fa0e8"))
	px(img, [Vector2i(15, 11)], Color("9ac4ff"))

static func _knight(img: Image) -> void:
	# 羽根飾り（紫、後ろへなびく）
	fill(img, P([Vector2(15, 7), Vector2(18, 2.5), Vector2(25, 1.5), Vector2(29, 4), Vector2(24, 5), Vector2(28.5, 8), Vector2(21, 7.5), Vector2(18, 9)]), Color("8a52d0"))
	# 兜
	var helm := U([E(16, 12, 8, 6.5), R(8, 12, 24, 27)])
	fill(img, helm, Color("4a4662"))
	# 目の隙間と息の穴
	fill(img, R(10, 16, 22, 18), Color("08070e"), "flat")
	px(img, [Vector2i(10, 18), Vector2i(21, 18)], Color("08070e"))
	for y in [21, 23]:
		px(img, [Vector2i(12, y), Vector2i(14, y), Vector2i(17, y), Vector2i(19, y)], Color("1c1a28"))
	# 真ん中の稜線
	fill(img, R(15, 7, 17, 16), Color("6e6a88"), "flat")
	px(img, [Vector2i(15, 18), Vector2i(15, 19), Vector2i(15, 20), Vector2i(15, 21), Vector2i(15, 22), Vector2i(15, 23), Vector2i(15, 24)], Color("6e6a88"))
	px(img, [Vector2i(17, 16)], Color("b06aff"))

static func _dragon(img: Image) -> void:
	# 玉
	var orb := E(16, 16, 11, 11)
	fill(img, orb, Color("7a0c18"))
	fill(img, AND(orb, E(16, 18, 7.5, 7)), Color("a8101f"), "flat")
	# 中の赤い雷
	fill(img, U([L(Vector2(12, 7.5), Vector2(17.5, 13.5), 1.7), L(Vector2(17.5, 13.5), Vector2(13, 17.5), 1.7), L(Vector2(13, 17.5), Vector2(19.5, 24.5), 1.7)]), Color("ff4a5a"), "flat")
	px(img, [Vector2i(14, 10), Vector2i(16, 12), Vector2i(15, 16), Vector2i(17, 21)], Color("ffd0d4"))
	# 映り込み
	px(img, [Vector2i(8, 12), Vector2i(8, 13), Vector2i(9, 10), Vector2i(9, 11), Vector2i(10, 9), Vector2i(11, 8)], Color("ff9aa4"))
	# 周りの黒い雷（覚醒の雷）
	fill(img, U([L(Vector2(1, 9), Vector2(4, 12), 1.1), L(Vector2(4, 12), Vector2(2.5, 15), 1.1), L(Vector2(30, 21), Vector2(27, 24), 1.1), L(Vector2(27, 24), Vector2(29.5, 27.5), 1.1)]), Color("0c0608"), "flat")
	px(img, [Vector2i(3, 12), Vector2i(28, 24)], Color("ff4a5a"))

static func _ghost(img: Image) -> void:
	# 鬼火（橙の炎）
	var flame := U([E(16, 20, 9, 8.5), P([Vector2(16, 2), Vector2(7.5, 18), Vector2(24.5, 18)]), P([Vector2(9, 5), Vector2(8, 16), Vector2(14, 14)]), P([Vector2(24, 6), Vector2(18, 14), Vector2(24.5, 16)])])
	fill(img, flame, Color("f0902a"))
	fill(img, AND(flame, E(16, 21, 6.5, 6.5)), Color("ffc860"), "flat")
	# 中の暗い顔（頭巾の中）と光る目
	fill(img, E(16, 21, 4.5, 4.2), Color("1a0c06"), "flat")
	px(img, [Vector2i(14, 20), Vector2i(14, 21), Vector2i(18, 20), Vector2i(18, 21)], Color("ffe680"))

static func _golem(img: Image) -> void:
	var hexa: Array = []
	for k in range(6):
		hexa.append(Vector2(16, 16) + Vector2.from_angle(deg_to_rad(60.0 * k - 90.0)) * 12.5)
	var stone := P(hexa)
	fill(img, stone, Color("6c5cae"))
	# ひび
	fill(img, L(Vector2(7, 10), Vector2(11, 13), 1.0), Color("3a2e68"), "flat")
	fill(img, L(Vector2(24, 21), Vector2(21, 25), 1.0), Color("3a2e68"), "flat")
	# 光るルーン
	var rune := U([L(Vector2(16, 8.5), Vector2(16, 23.5), 1.8), L(Vector2(16, 14), Vector2(11, 9.5), 1.6), L(Vector2(16, 14), Vector2(21, 9.5), 1.6), L(Vector2(16, 19), Vector2(12, 23), 1.4), L(Vector2(16, 19), Vector2(20, 23), 1.4)])
	fill(img, rune, Color("ffd860"), "flat")
	px(img, [Vector2i(16, 12), Vector2i(15, 16)], Color("fff4c0"))

static func _musha(img: Image) -> void:
	# 墨の円相（筆で描いた輪。右上が切れ、左下が太い）
	var enso := func(x: int, y: int) -> bool:
		var v := Vector2(x + 0.5 - 16.0, y + 0.5 - 16.0)
		var a := fposmod(rad_to_deg(atan2(v.y, v.x)), 360.0)
		if a > 292.0 and a < 334.0:
			return false
		var w := 1.4 + 2.4 * (0.5 + 0.5 * cos(deg_to_rad(a - 135.0)))
		if a >= 334.0 or a < 20.0:
			w *= 0.75
		return absf(v.length() - 12.2) <= w * 0.5
	fill(img, enso, Color("1c1a18"), "flat")
	px(img, [Vector2i(26, 7), Vector2i(29, 11), Vector2i(4, 25), Vector2i(2, 20)], Color("1c1a18"))
	# 刀（左下の柄から右上へ。鍔は刃に直角の楕円）
	fill(img, P([Vector2(14.5, 18.5), Vector2(25, 6.5), Vector2(27.8, 3.8), Vector2(27.2, 6.6), Vector2(16.6, 20.4)]), Color("c8ccd4"))
	fill(img, L(Vector2(17, 17.5), Vector2(25.5, 6.8), 0.8), Color("f4f6fa"), "flat")
	fill(img, L(Vector2(5.5, 27.5), Vector2(12.6, 20.6), 3.2), Color("221e1c"))
	for k in [0.2, 0.45, 0.7]:
		var c: Vector2 = Vector2(5.5, 27.5).lerp(Vector2(12.6, 20.6), k)
		px(img, [Vector2i(floori(c.x), floori(c.y))], Color("8a7a5a"))
	fill(img, E(13.6, 19.6, 3.4, 3.4), Color("5a4a30"))
	px(img, [Vector2i(12, 18)], Color("a89060"))
	# 朱の印（右下）
	fill(img, R(24, 24, 29, 29), Color("c8202c"), "flat")
	px(img, [Vector2i(25, 25), Vector2i(27, 25), Vector2i(26, 26), Vector2i(25, 27), Vector2i(27, 27)], Color("e8e2d4"))

static func _astronaut(img: Image) -> void:
	# 星
	for p in [Vector2i(4, 5), Vector2i(27, 4), Vector2i(6, 26), Vector2i(26, 27), Vector2i(29, 15), Vector2i(3, 16)]:
		px(img, [p], Color("c8d4ff"))
	px(img, [Vector2i(24, 7), Vector2i(23, 8), Vector2i(25, 8), Vector2i(24, 9)], Color("ffffff"))
	# 輪の後ろ側
	var ring := func(x: int, y: int) -> bool:
		var v := Vector2(x + 0.5 - 16.0, y + 0.5 - 16.5).rotated(deg_to_rad(18.0))
		var e := pow(v.x / 14.0, 2.0) + pow(v.y / 4.2, 2.0)
		return e <= 1.0 and e >= 0.55
	var back := func(x: int, y: int) -> bool: return ring.call(x, y) and Vector2(x + 0.5 - 16.0, y + 0.5 - 16.5).rotated(deg_to_rad(18.0)).y < 0.0
	fill(img, back, Color("8a9ae0"), "flat")
	# 星の本体
	var planet := E(16, 16.5, 8, 8)
	fill(img, planet, Color("6a52d0"))
	fill(img, AND(planet, R(0, 18, 32, 20)), Color("5440b0"), "flat")
	fill(img, AND(planet, R(0, 13, 32, 14)), Color("8a74e8"), "flat")
	px(img, [Vector2i(12, 11), Vector2i(13, 10), Vector2i(11, 12)], Color("c8b8ff"))
	# 輪の手前側
	var front := func(x: int, y: int) -> bool: return ring.call(x, y) and Vector2(x + 0.5 - 16.0, y + 0.5 - 16.5).rotated(deg_to_rad(18.0)).y >= 0.0
	fill(img, front, Color("b4c8ff"), "flat")

static func _gentleman(img: Image) -> void:
	# 硝子の弾痕（背景の放射状のひび）
	for a in [15.0, 80.0, 150.0, 220.0, 290.0]:
		var d := Vector2.from_angle(deg_to_rad(a))
		fill(img, L(Vector2(25, 7) + d * 1.5, Vector2(25, 7) + d * 7.5, 0.8), Color("6a5c90"), "flat")
	px(img, [Vector2i(24, 6), Vector2i(25, 6), Vector2i(24, 7), Vector2i(25, 7)], Color("c8c0e8"))
	# シルクハット
	fill(img, U([P([Vector2(10, 4), Vector2(22, 4), Vector2(21, 19), Vector2(11, 19)]), E(16, 19.5, 12, 2.6)]), Color("231e30"))
	fill(img, R(11, 15, 22, 18), Color("b01c2c"), "flat")
	px(img, [Vector2i(12, 6), Vector2i(12, 7), Vector2i(12, 8), Vector2i(12, 9), Vector2i(12, 10)], Color("4a4060"))
	# 影の中の紅の眼
	fill(img, E(16, 25.5, 7, 4), Color("0c0a12"), "flat")
	for e in [Vector2i(12, 25), Vector2i(19, 25)]:
		px(img, [e, e + Vector2i(1, 0)], Color("ff3a48"))
		px(img, [e + Vector2i(-1, 0), e + Vector2i(2, 0), e + Vector2i(0, 1), e + Vector2i(1, 1)], Color("7a1020"))

static func _plush(img: Image) -> void:
	# 縫い目（背景の破線）
	for x in range(2, 30, 3):
		px(img, [Vector2i(x, 27), Vector2i(x + 1, 27)], Color("c8a888"))
	# 大きなボタン
	var button := E(15, 14.5, 10.5, 10.5)
	fill(img, button, Color("4e5a6e"))
	fill(img, RING(15, 14.5, 10.5, 8.2), Color("6a768a"), "flat")
	for h in [Vector2(12, 11.5), Vector2(18, 11.5), Vector2(12, 17.5), Vector2(18, 17.5)]:
		fill(img, E(h.x, h.y, 1.6, 1.6), Color("1a1e28"), "flat")
	# 赤い糸の×
	fill(img, U([L(Vector2(12, 11.5), Vector2(18, 17.5), 1.5), L(Vector2(18, 11.5), Vector2(12, 17.5), 1.5)]), Color("e04a5c"), "flat")
	px(img, [Vector2i(9, 8), Vector2i(8, 9), Vector2i(8, 10)], Color("98a4b8"))
	# 針（右下、糸を引く）
	fill(img, L(Vector2(21, 30), Vector2(29.5, 20), 1.6), Color("d0d4dc"), "flat")
	px(img, [Vector2i(28, 21)], Color("4a4040"))
	fill(img, L(Vector2(18, 17.5), Vector2(22, 26), 0.9), Color("e04a5c"), "flat")

static func _hero_boss(img: Image) -> void:
	var shield := P([Vector2(6.5, 5), Vector2(25.5, 5), Vector2(25.5, 17), Vector2(16, 28.5), Vector2(6.5, 17)])
	fill(img, shield, Color("2a66d8"))
	fill(img, AND(shield, R(0, 5, 32, 8)), Color("5cc6fa"), "flat")
	# 橙の V
	fill(img, U([L(Vector2(10, 10.5), Vector2(16, 21), 2.6), L(Vector2(22, 10.5), Vector2(16, 21), 2.6)]), Color("f0902a"), "flat")
	px(img, [Vector2i(10, 10), Vector2i(21, 10), Vector2i(15, 20), Vector2i(16, 20)], Color("ffd080"))
	# 真ん中の星
	px(img, [Vector2i(16, 11), Vector2i(15, 12), Vector2i(16, 12), Vector2i(17, 12), Vector2i(16, 13)], Color("ffffff"))

static func _lion(img: Image) -> void:
	# 光の筋（8本）
	for k in range(8):
		var d := Vector2.from_angle(deg_to_rad(45.0 * k - 90.0))
		var n := d.orthogonal()
		var c := Vector2(16, 16)
		fill(img, P([c + d * 11.0 - n * 2.2, c + d * 15.2, c + d * 11.0 + n * 2.2]), Color("ffd860"), "flat")
	# 金の環
	fill(img, RING(16, 16, 10.5, 6.2), Color("f2a42a"))
	fill(img, RING(16, 16, 9.0, 8.2), Color("ffe08a"), "flat")
	# 中の柔らかい光
	fill(img, E(16, 16, 4.4, 4.4), Color("ffe88c"), "flat")
	fill(img, E(16, 16, 2.4, 2.4), Color("fff8e0"), "flat")
	px(img, [Vector2i(9, 9), Vector2i(10, 8), Vector2i(8, 10)], Color("fff0b8"))

static func _flower(img: Image) -> void:
	# 葉と茎
	fill(img, P([Vector2(14, 30), Vector2(6, 22), Vector2(5, 15), Vector2(11, 21), Vector2(15, 26)]), Color("3e6a3a"))
	fill(img, L(Vector2(17, 31), Vector2(17, 19), 2.2), Color("5a8a4a"), "flat")
	# 白い仏炎苞（上が右へ開く漏斗）
	var spathe := P([Vector2(17, 22), Vector2(11, 14), Vector2(9.5, 7), Vector2(13, 3.5), Vector2(20, 3), Vector2(26, 5.5), Vector2(25, 9), Vector2(21, 13)])
	fill(img, spathe, Color("f2eee8"), "shade", Color("5a3a58"))
	# 中の影（白磁の青み）と黄色い芯
	fill(img, P([Vector2(14, 8), Vector2(20, 6), Vector2(23, 8), Vector2(19, 12), Vector2(16, 15)]), Color("c8c0d4"), "flat")
	fill(img, L(Vector2(16.5, 14), Vector2(19.5, 7.5), 2.0), Color("f2c84a"), "flat")
	px(img, [Vector2i(19, 7)], Color("fff0a8"))
	px(img, [Vector2i(12, 5), Vector2i(12, 6)], Color("ffffff"))

static func _lava(img: Image) -> void:
	# 熔けた岩の塊
	var rock := P([Vector2(6, 12), Vector2(11, 6), Vector2(19, 5), Vector2(26, 9), Vector2(28, 17), Vector2(24, 26), Vector2(15, 28.5), Vector2(7, 24), Vector2(4.5, 18)])
	fill(img, rock, Color("4a2418"))
	# 光るひび
	var cracks := U([L(Vector2(11, 8), Vector2(15, 15), 1.3), L(Vector2(15, 15), Vector2(13, 22), 1.3), L(Vector2(15, 15), Vector2(22, 12), 1.3), L(Vector2(22, 12), Vector2(25, 18), 1.2), L(Vector2(13, 22), Vector2(19, 26), 1.2), L(Vector2(8, 18), Vector2(13, 22), 1.1)])
	fill(img, AND(rock, cracks), Color("f68a1e"), "flat")
	px(img, [Vector2i(14, 14), Vector2i(15, 15), Vector2i(14, 15), Vector2i(21, 12), Vector2i(13, 21)], Color("ffd060"))
	# 立ち上る火の粉
	px(img, [Vector2i(20, 2), Vector2i(24, 4), Vector2i(9, 3)], Color("ffb040"))
	px(img, [Vector2i(16, 1)], Color("ffe080"))

static func _clock(img: Image) -> void:
	# 鎖
	for k in range(5):
		px(img, [Vector2i(19 + k * 2, 5 - (k % 2)), Vector2i(20 + k * 2, 4 + (k % 2))], Color("c8a050"))
	# 竜頭と輪
	fill(img, RING(16, 5, 2.6, 1.2), Color("d8a84a"), "flat")
	fill(img, R(14, 7, 18, 10), Color("d8a84a"))
	# 金の縁と文字盤
	fill(img, E(16, 19, 11, 11), Color("d8a84a"))
	fill(img, E(16, 19, 8, 8), Color("f0e8d0"), "rim", Color("8a6a2a"))
	# 目盛り
	for k in range(12):
		var d := Vector2.from_angle(deg_to_rad(30.0 * k))
		var p := Vector2(16, 19) + d * 6.2
		px(img, [Vector2i(floori(p.x), floori(p.y))], Color("6a5a40") if k % 3 != 0 else Color("2a2218"))
	# 針
	fill(img, L(Vector2(16, 19), Vector2(16, 13.5), 1.3), Color("2a2218"), "flat")
	fill(img, L(Vector2(16, 19), Vector2(20.5, 21.5), 1.1), Color("2a2218"), "flat")
	px(img, [Vector2i(15, 18), Vector2i(16, 18)], Color("b01c2c"))
	px(img, [Vector2i(10, 12), Vector2i(9, 13), Vector2i(11, 11)], Color("fff0b8"))

# --- 5つの味方の得物 -----------------------------------------------------------------
static func _sword(img: Image) -> void:
	# 刃
	fill(img, P([Vector2(16, 1.5), Vector2(19, 5), Vector2(19, 21), Vector2(13, 21), Vector2(13, 5)]), Color("c8d0dc"))
	fill(img, R(15, 5, 17, 20), Color("eef2f8"), "flat")
	# 鍔・柄・柄頭
	fill(img, U([R(8, 21, 24, 24), E(8.5, 22.5, 1.8, 1.8), E(23.5, 22.5, 1.8, 1.8)]), Color("d8a84a"))
	fill(img, R(14, 24, 18, 29), Color("8a2a2a"))
	px(img, [Vector2i(14, 25), Vector2i(15, 26), Vector2i(14, 27), Vector2i(15, 28)], Color("5a1818"))
	fill(img, E(16, 29.8, 2.2, 1.8), Color("d8a84a"))
	px(img, [Vector2i(15, 6), Vector2i(15, 7)], Color("ffffff"))

static func _bell(img: Image) -> void:
	# 音のきらめき
	px(img, [Vector2i(5, 7), Vector2i(4, 8), Vector2i(6, 8), Vector2i(5, 9), Vector2i(26, 5), Vector2i(27, 6), Vector2i(25, 6), Vector2i(26, 7)], Color("c4e0ff"))
	# 押す所
	fill(img, R(15, 7, 17, 11), Color("8a90a0"), "flat")
	fill(img, E(16, 7, 2.2, 1.8), Color("c8d0dc"))
	# 銀の半球
	fill(img, AND(E(16, 22, 10.5, 11), R(0, 0, 32, 23)), Color("c0c8d4"))
	px(img, [Vector2i(10, 15), Vector2i(11, 14), Vector2i(12, 13), Vector2i(9, 17)], Color("ffffff"))
	# 台
	fill(img, U([R(4, 23, 28, 26), R(6, 26, 26, 28)]), Color("3a4050"))
	fill(img, R(5, 23, 27, 24), Color("6a7080"), "flat")

static func _staff(img: Image) -> void:
	# 柄
	fill(img, L(Vector2(16, 31), Vector2(16, 17), 2.6), Color("8a5a30"))
	# 葉の飾り
	fill(img, P([Vector2(15, 19), Vector2(8, 17), Vector2(6, 13), Vector2(12, 15)]), Color("6aa84a"))
	fill(img, P([Vector2(17, 19), Vector2(24, 17), Vector2(26, 13), Vector2(20, 15)]), Color("6aa84a"))
	# 金の輪と紫の玉
	fill(img, RING(16, 10.5, 7, 4.4), Color("e8b84a"))
	fill(img, E(16, 10.5, 3.6, 3.6), Color("a060e0"))
	px(img, [Vector2i(15, 9), Vector2i(14, 10)], Color("e8c8ff"))
	# 癒しの光の粒
	px(img, [Vector2i(5, 5), Vector2i(26, 4), Vector2i(27, 22), Vector2i(4, 24)], Color("fff2bc"))
	px(img, [Vector2i(24, 26), Vector2i(23, 27), Vector2i(25, 27), Vector2i(24, 28)], Color("fff2bc"))

static func _kasa(img: Image) -> void:
	# 笠（平たい円錐）
	var hat := U([P([Vector2(1.5, 21), Vector2(16, 7), Vector2(30.5, 21)]), E(16, 21, 14.5, 2.4)])
	fill(img, hat, Color("d8b878"))
	# 編み目（頂点から放射）
	for t in [-0.8, -0.45, -0.15, 0.15, 0.45, 0.8]:
		var end := Vector2(16 + t * 15.0, 21.5)
		fill(img, AND(hat, L(Vector2(16, 8), end, 0.7)), Color("a88a50"), "flat")
	px(img, [Vector2i(15, 8), Vector2i(16, 8)], Color("6a5430"))
	# 顎ひも
	fill(img, U([L(Vector2(9, 22), Vector2(14, 28.5), 0.9), L(Vector2(23, 22), Vector2(18, 28.5), 0.9)]), Color("2a2a20"), "flat")
	px(img, [Vector2i(10, 13), Vector2i(11, 12), Vector2i(12, 11)], Color("f8e0a8"))

static func _hammer(img: Image) -> void:
	# 柄（斜め）
	fill(img, RR(Vector2(13, 19), 22.0, 3.2, -55.0), Color("8a5a30"))
	for k in [0.25, 0.45]:
		var c: Vector2 = Vector2(13, 19) + Vector2.RIGHT.rotated(deg_to_rad(-55.0)) * (-22.0 * k)
		fill(img, RR(c, 1.4, 4.0, -55.0), Color("4a3020"), "flat")
	# 鉄の頭
	fill(img, RR(Vector2(20.5, 9), 18.0, 9.0, 35.0), Color("8a9098"))
	fill(img, RR(Vector2(20.5, 9), 18.0, 2.2, 35.0), Color("a8aeb6"), "flat")
	for p in [Vector2(14.5, 5), Vector2(26.5, 13)]:
		px(img, [Vector2i(floori(p.x), floori(p.y))], Color("e0e4ea"))
	px(img, [Vector2i(16, 4), Vector2i(17, 3)], Color("f0f2f6"))
