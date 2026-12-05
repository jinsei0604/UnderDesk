extends RefCounted
## 月面の迷子の耐久勝利「迎えのロケット」のドット絵の元（2026-12-04 採用）。コードで描き、tools/make_survival_rocket.gd が
## assets_bossmaker/battle/astronaut/props/rocket_ride.png（扉の開き具合7段の横並び）へ書き出す。ゲームはその画像だけを読む。
## 1ドット = ステージの2px（宇宙飛行士の絵とほぼ同じ粗さ）。100×170 ドット。着地の脚の下端が画像の下端（= 地面）。
## 配色は宇宙飛行士に合わせる（クリーム色の機体・オレンジの差し色・スレート色の金属・紺のガラス・青緑のランプ）。光は左上から。
## 扉は宇宙飛行士が立って入れる大きさ（30×62 ドット = 60×124px。宇宙飛行士は約 55×116px）。

const W := 100
const H := 170
const CX := 50
const OUT := Color("1b1e2c")
const CREAM := [Color("fffaf0"), Color("f3ead8"), Color("ddd1bb"), Color("bcae97"), Color("8f8371"), Color("5e5547")]
const SLATE := [Color("a8b4c4"), Color("7d8ca0"), Color("59677c"), Color("3c4658"), Color("272e3c"), Color("1f2430")]
const ORANGE := [Color("ffd27a"), Color("f7a23a"), Color("d9741f"), Color("a24d14"), Color("6b2e0e"), Color("4a1f0a")]
const GLASS := [Color("0a1230"), Color("15306a"), Color("2a5fa8"), Color("6fb6e8"), Color("dff4ff")]
const TEAL := [Color("b8fbff"), Color("3fe0e6"), Color("1a8c9a")]
## 扉の開口（ドット）。上の角は丸い。
const DOOR := Rect2i(35, 88, 30, 62)
const PORT := Vector2(50.0, 69.0)

## {"closed": Image, "open": Image, "door": Image}。open は開口から中が見える（扉の板なし）、door は開口と同じ大きさの扉の板。
static func build() -> Dictionary:
	var closed := _hull()
	var open := closed.duplicate() as Image
	_door_panel(closed, Vector2i.ZERO)
	_interior(open)
	var door := Image.create(DOOR.size.x, DOOR.size.y, false, Image.FORMAT_RGBA8)
	_door_panel(door, -DOOR.position)
	return {"closed": closed, "open": open, "door": door}

## 機体の幅の半分（ドット）と素材。[hw, ramp, shift]
static func _profile(y: int) -> Array:
	if y < 4:
		return [0.0, SLATE, 0]
	if y < 10:
		return [1.0, SLATE, 0]
	if y < 50:
		var t := (float(y) - 10.0 + 0.5) / 40.0
		return [maxf(1.5, 27.0 * pow(sin(t * PI * 0.5), 0.72)), ORANGE, 0]
	if y < 55:
		return [28.5, SLATE, 0]
	if y < 150:
		return [27.0 + 1.6 * sin(PI * float(y - 55) / 95.0), CREAM, 0]
	if y < 156:
		return [lerpf(27.0, 22.0, float(y - 150) / 6.0), SLATE, 0]
	if y < 165:
		return [lerpf(9.5, 15.0, float(y - 156) / 9.0), SLATE, 1]
	return [0.0, SLATE, 0]

## 円筒の明暗の帯（u: 左端 -1 〜 右端 1）。左上から光。右の縁は照り返しで少し明るい。
static func _band(u: float) -> int:
	if u < -0.86:
		return 2
	if u < -0.64:
		return 1
	if u < -0.5:
		return 0
	if u < -0.38:
		return 1
	if u < 0.3:
		return 2
	if u < 0.66:
		return 3
	if u < 0.9:
		return 4
	return 3

static func _hull_color(x: int, y: int, shift: int = 0) -> Color:
	var pr := _profile(y)
	var hw: float = pr[0]
	var u := (float(x) + 0.5 - CX) / maxf(hw, 1.0)
	var ramp: Array = pr[1]
	return ramp[clampi(_band(u) + int(pr[2]) + shift, 0, ramp.size() - 1)]

static func _inside_hull(x: int, y: int) -> bool:
	var hw: float = _profile(y)[0]
	return hw > 0.0 and absf(float(x) + 0.5 - CX) < hw

static func _hull() -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var mask := {}
	# 羽（左右。機体より奥）
	for side in [-1, 1]:
		_fin(img, mask, side)
	# 機体
	for y in range(H):
		for x in range(W):
			if not _inside_hull(x, y):
				continue
			img.set_pixel(x, y, _hull_color(x, y))
			mask[Vector2i(x, y)] = true
	# アンテナの先のランプ
	for p in [Vector2i(49, 1), Vector2i(50, 1), Vector2i(48, 2), Vector2i(49, 2), Vector2i(50, 2), Vector2i(51, 2), Vector2i(48, 3), Vector2i(49, 3), Vector2i(50, 3), Vector2i(51, 3), Vector2i(49, 4), Vector2i(50, 4)]:
		img.set_pixel(p.x, p.y, TEAL[1])
		mask[p] = true
	img.set_pixel(49, 2, TEAL[0])
	img.set_pixel(51, 3, TEAL[2])
	img.set_pixel(50, 4, TEAL[2])
	# 機体の縁の線（羽と重なる所も機体の輪郭を出す）
	for y in range(5, 165):
		var hw: float = _profile(y)[0]
		var l := int(floor(CX - hw + 0.5))
		var r := int(ceil(CX + hw - 0.5)) - 1
		if y >= 10:
			img.set_pixel(l, y, OUT)
			img.set_pixel(r, y, OUT)
	# 部品の境目（先と輪・輪と胴・胴と裾・裾とノズル）
	for y in [49, 55, 150, 156]:
		_row(img, y, func(x): return OUT)
	# 輪の下に落ちる影・輪の鋲と青緑のランプ
	_row(img, 56, func(x): return _hull_color(x, 56, 1))
	for x in range(24, 77, 4):
		if _inside_hull(x, 52):
			img.set_pixel(x, 52, SLATE[0] if x < 44 else SLATE[1])
	for x in [36, 64]:
		img.set_pixel(x, 52, TEAL[1])
		img.set_pixel(x, 53, TEAL[2])
	# 先の細い継ぎ目
	_row(img, 30, func(x): return _hull_color(x, 30, 1))
	# 胴の帯（オレンジ）
	for y in range(83, 87):
		_row(img, y, func(x): return ORANGE[clampi(_band((float(x) + 0.5 - CX) / float(_profile(y)[0])), 0, 5)])
	# 胴の縦の継ぎ目と鋲
	for y in range(58, 148):
		for x in [29, 70]:
			if (y >= 82 and y <= 87):
				continue
			if y % 6 == 0:
				img.set_pixel(x, y, _hull_color(x, y, 2))
				img.set_pixel(x - 1, y - 1, _hull_color(x - 1, y - 1, -1))
	# 横の継ぎ目（胴の下の方）
	_row(img, 132, func(x): return _hull_color(x, 132, 1) if (x < 31 or x > 68) else Color(0, 0, 0, 0))
	# 丸窓
	_porthole(img)
	# 扉の枠（開口のまわりに金属の枠）
	_door_frame(img)
	# 扉の横の小さな青緑のランプ
	for p in [Vector2i(70, 94), Vector2i(71, 94), Vector2i(70, 95), Vector2i(71, 95)]:
		img.set_pixel(p.x, p.y, TEAL[1])
	img.set_pixel(70, 94, TEAL[0])
	for p in [Vector2i(69, 93), Vector2i(70, 93), Vector2i(71, 93), Vector2i(72, 93), Vector2i(69, 96), Vector2i(70, 96), Vector2i(71, 96), Vector2i(72, 96), Vector2i(69, 94), Vector2i(69, 95), Vector2i(72, 94), Vector2i(72, 95)]:
		img.set_pixel(p.x, p.y, OUT)
	# 裾の通気口
	for x in range(32, 69, 6):
		if _inside_hull(x, 152) and _inside_hull(x + 2, 152):
			for dx in range(3):
				img.set_pixel(x + dx, 152, SLATE[4])
				img.set_pixel(x + dx, 153, SLATE[5])
	# ノズルの中の熱（下の縁）
	for x in range(36, 64):
		if _inside_hull(x, 163):
			img.set_pixel(x, 163, ORANGE[3] if absf(x + 0.5 - CX) < 9 else SLATE[4])
			img.set_pixel(x, 164, ORANGE[4] if absf(x + 0.5 - CX) < 11 else SLATE[5])
	# 外の輪郭（1ドット）
	_outline(img, mask)
	return img

static func _row(img: Image, y: int, col: Callable) -> void:
	for x in range(W):
		if _inside_hull(x, y):
			var c: Color = col.call(x)
			if c.a > 0.0:
				img.set_pixel(x, y, c)

## 羽（side=-1 左、1 右）。後ろへ反った形。下の端に着地の脚。
static func _fin(img: Image, mask: Dictionary, side: int) -> void:
	var pts := PackedVector2Array([Vector2(24, 108), Vector2(14, 124), Vector2(7, 140), Vector2(4, 152), Vector2(4, 158), Vector2(12, 156), Vector2(20, 152), Vector2(25, 150)])
	if side > 0:
		for i in range(pts.size()):
			pts[i] = Vector2(W - pts[i].x, pts[i].y)
	for y in range(100, 166):
		for x0 in range(0, W):
			var c := Vector2(x0 + 0.5, y + 0.5)
			if not Geometry2D.is_point_in_polygon(c, pts):
				continue
			# 板の明暗: 前の縁が明るく、根元と後ろの縁が暗い。右の羽は全体に一段暗い。
			var lx := (c.x if side < 0 else W - c.x)
			var edge := _lead_dist(Vector2(lx, c.y))
			var k := 2
			if edge < 1.5:
				k = 0 if side < 0 else 1
			elif edge < 3.0:
				k = 1 if side < 0 else 2
			if lx > 21.0 or c.y > 153.0:
				k = 3
			if side > 0:
				k += 1
			var ramp: Array = ORANGE
			# 羽の先の帯（スレート）
			if c.y > 146.0 and c.y <= 153.0 and lx < 16.0:
				ramp = SLATE
			img.set_pixel(x0, y, ramp[clampi(k, 0, 5)])
			mask[Vector2i(x0, y)] = true
	# 着地の脚（支柱と足の板）
	for y in range(156, 169):
		for dx in range(2):
			var x := (8 + dx) if side < 0 else (W - 10 + dx)
			img.set_pixel(x, y, SLATE[1 + dx + (1 if side > 0 else 0)])
			mask[Vector2i(x, y)] = true
	for y in range(165, 169):
		for x in range(3, 15):
			var xx := x if side < 0 else W - 1 - x
			var k := 1 if y == 165 else (2 if y < 168 else 3)
			if side > 0:
				k += 1
			img.set_pixel(xx, y, SLATE[k])
			mask[Vector2i(xx, y)] = true

## 羽の前の縁（外側の上の辺）までの距離（左の羽の座標で）。
static func _lead_dist(p: Vector2) -> float:
	var segs := [[Vector2(24, 108), Vector2(14, 124)], [Vector2(14, 124), Vector2(7, 140)], [Vector2(7, 140), Vector2(4, 152)]]
	var best := 99.0
	for s in segs:
		var q := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
		best = minf(best, p.distance_to(q))
	return best

static func _porthole(img: Image) -> void:
	for y in range(56, 82):
		for x in range(36, 64):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(PORT)
			var v := (Vector2(x + 0.5, y + 0.5) - PORT)
			if d > 11.3:
				continue
			if d > 10.3:
				img.set_pixel(x, y, OUT)
			elif d > 7.8:
				# 金属の枠: 左上が明るい
				var l := -(v.x + v.y) / (d * 1.414)
				img.set_pixel(x, y, SLATE[0] if l > 0.55 else (SLATE[1] if l > -0.2 else (SLATE[2] if l > -0.7 else SLATE[3])))
			elif d > 6.8:
				img.set_pixel(x, y, OUT)
			else:
				# ガラス: 右下が暗く、左上に光の弧と照り
				var g := 1
				if v.x + v.y > 3.0:
					g = 0
				elif v.x + v.y < -4.0:
					g = 2
				var ang := atan2(v.y, v.x)
				if d > 3.6 and d < 5.6 and ang > -2.7 and ang < -1.7:
					g = 3
				img.set_pixel(x, y, GLASS[g])
	# 照り（左上の2ドット・右下の小さな映り込み）
	img.set_pixel(46, 65, GLASS[4])
	img.set_pixel(47, 65, GLASS[4])
	img.set_pixel(46, 66, GLASS[3])
	img.set_pixel(53, 73, GLASS[2])
	img.set_pixel(54, 72, GLASS[2])
	# 枠の鋲
	for k in range(8):
		var a := k * PI / 4.0 + PI / 8.0
		var p := (PORT + Vector2(cos(a), sin(a)) * 9.0 - Vector2(0.5, 0.5)).round()
		img.set_pixel(int(p.x), int(p.y), SLATE[0] if (cos(a) + sin(a)) < 0.0 else SLATE[2])

## 開口の形（上の角が丸い）。
static func _in_door(x: int, y: int) -> bool:
	if not DOOR.has_point(Vector2i(x, y)):
		return false
	var r := 5
	var top := DOOR.position.y
	if y < top + r:
		var lx := DOOR.position.x + r
		var rx := DOOR.end.x - 1 - r
		var cy := top + r
		if x < lx and Vector2(x + 0.5, y + 0.5).distance_to(Vector2(lx + 0.0, cy + 0.0)) > r:
			return false
		if x > rx and Vector2(x + 0.5, y + 0.5).distance_to(Vector2(rx + 1.0, cy + 0.0)) > r:
			return false
	return true

static func _door_frame(img: Image) -> void:
	for y in range(DOOR.position.y - 4, DOOR.end.y + 1):
		for x in range(DOOR.position.x - 4, DOOR.end.x + 4):
			if _in_door(x, y):
				continue
			# 開口からの距離（1 = 輪郭、2〜3 = 金属の枠）
			var n := 9
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					if _in_door(x + dx, y + dy):
						n = mini(n, maxi(absi(dx), absi(dy)))
			if n == 1:
				img.set_pixel(x, y, OUT)
			elif n <= 3:
				var u := (float(x) + 0.5 - CX) / 27.0
				var k := clampi(_band(u), 1, 4)
				if y < DOOR.position.y:
					k = maxi(0, k - 1)
				img.set_pixel(x, y, SLATE[k])
			elif n == 4:
				img.set_pixel(x, y, OUT)

## 扉の板（off: 画像の座標へのずれ。機体に描く時は 0、扉だけの画像は -DOOR.position）。
static func _door_panel(img: Image, off: Vector2i) -> void:
	for y in range(DOOR.position.y, DOOR.end.y):
		for x in range(DOOR.position.x, DOOR.end.x):
			if not _in_door(x, y):
				continue
			var u := (float(x) + 0.5 - CX) / 27.0
			var k := clampi(_band(u), 1, 4)
			var c: Color = CREAM[k]
			# 奥まっている: 上の2行と左の1列に影
			if y < DOOR.position.y + 2 or x == DOOR.position.x:
				c = CREAM[mini(k + 1, 5)]
			# 横の継ぎ目
			if y == 128:
				c = CREAM[mini(k + 1, 5)]
			# 下の注意の縞（オレンジと黒の斜め）
			if y >= DOOR.end.y - 7 and y < DOOR.end.y - 1:
				c = ORANGE[1 if u < 0.0 else 2] if ((x + y) / 3) % 2 == 0 else OUT
			if y == DOOR.end.y - 8 or y == DOOR.end.y - 1:
				c = OUT
			img.set_pixel(x + off.x, y + off.y, c)
	# 小窓
	var wc := Vector2(CX, 99)
	for y in range(93, 106):
		for x in range(43, 58):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(wc)
			if d > 4.6:
				continue
			var v := Vector2(x + 0.5, y + 0.5) - wc
			var c: Color = OUT if d > 3.4 else (GLASS[2] if v.x + v.y < -1.5 else GLASS[1])
			img.set_pixel(x + off.x, y + off.y, c)
	img.set_pixel(48 + off.x, 97 + off.y, GLASS[4])
	img.set_pixel(48 + off.x, 98 + off.y, GLASS[3])
	# 取っ手（右の板）
	for y in range(114, 126):
		img.set_pixel(57 + off.x, y + off.y, OUT)
		img.set_pixel(58 + off.x, y + off.y, SLATE[1])
		img.set_pixel(59 + off.x, y + off.y, SLATE[3])
		img.set_pixel(60 + off.x, y + off.y, OUT)
	for x in range(57, 61):
		img.set_pixel(x + off.x, 113 + off.y, OUT)
		img.set_pixel(x + off.x, 126 + off.y, OUT)

## 開いた扉の中（暗い室内・天井の灯り・床）。
static func _interior(img: Image) -> void:
	var base := Color("141826")
	var wall := Color("1d2334")
	var warm := [Color("2b2a33"), Color("3d3632"), Color("5a4a38")]
	for y in range(DOOR.position.y, DOOR.end.y):
		for x in range(DOOR.position.x, DOOR.end.x):
			if not _in_door(x, y):
				continue
			var c := base
			# 奥の壁の継ぎ目
			if (x - DOOR.position.x) % 8 == 3:
				c = wall
			# 天井の灯りから広がる光
			var dy := float(y - DOOR.position.y - 3)
			var spread := 3.0 + dy * 0.28
			var dx := absf(x + 0.5 - CX)
			if dy > 0.0 and dx < spread:
				c = warm[0] if dx > spread * 0.6 else (warm[1] if dx > spread * 0.25 else warm[2])
			# 床（下の6行）
			if y >= DOOR.end.y - 6:
				c = Color("3a3a44") if y == DOOR.end.y - 6 else Color("272a36")
			# 左の壁の厚み（開口の内側の縁）
			if x <= DOOR.position.x + 1:
				c = SLATE[3]
			img.set_pixel(x, y, c)
	# 天井の灯り
	for x in range(46, 54):
		img.set_pixel(x, DOOR.position.y + 2, Color("ffe3a0"))
		img.set_pixel(x, DOOR.position.y + 3, Color("c79a5a"))

static func _outline(img: Image, mask: Dictionary) -> void:
	var add: Array = []
	for y in range(H):
		for x in range(W):
			if mask.has(Vector2i(x, y)):
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if mask.has(Vector2i(x, y) + d):
					add.append(Vector2i(x, y))
					break
	for p in add:
		img.set_pixel(p.x, p.y, OUT)
