class_name RBMBossBookFx
extends RBMDeskFx
## ボス図鑑の動き（2026-12-30 ユーザーの依頼「図鑑開くときとページめくったときにも演出つけてほしい」）。動きはガイドの本（RBMGuideBookFx、動画で承認済み）と
## 同じ: 閉じたシール帳が下から出て、表紙が左へめくれて開く・頁がしなってめくれる。頁は真ん中の金具にとまっている（金具より高く持ち上がった所だけ、紙が金具を隠す）。
## 見開きは写し（SubViewport）を細い帯に分けて曲げて描く。めくる時の本物の頁は、もう後ろに出ている。
## 開く間の操作はここで止める（クリック・決定・戻るで終わりまで進む）。めくる間は止めない: 押したらすぐ着いて、その操作は頁に届く。

const Art := preload("res://src/bossmaker/boss_book/rbm_boss_book_art.gd")
const CX := 320.0
## 頁の内側の端は、とじ目から HOLE だけ離れている
const HOLE := 6.0
const PW := 266.0
const PT := 36.0
const PH := 282.0
## 表紙（半分）
const CW := 280.0
const CT := 28.0
const CH := 298.0
## 金具の高さと、とじ目からの幅
const RING_HIGH := 12.0
const RING_WIDE := 15.0
const TURN := 20.0
const GAP := 4.0
const RISE := 14.0
const SWING := 26.0
## 写しが描き上がるのを待つコマ（めくる時は、2枚目の写しも待つ）
const READY_AT := 2.0

var opening := false
## 開く時の、後ろの暗さ（0〜1）
var on_dim: Callable
var _back := false
## 見開きの写し。null の所は、1コマに1枚ずつ _make(番号) で作る（同じコマに全部作ると、押した瞬間に止まる）
var _shots: Array = []
var _make: Callable

## 頁をめくる。shots = めくる前の見開き・途中に見える見開き・めくった先の見開き
static func turn(shots: Array, make: Callable, back: bool) -> RBMBossBookFx:
	var fx := RBMBossBookFx.new()
	fx._shots = shots
	fx._make = make
	fx._back = back
	fx.blocks_input = false
	fx.length = READY_AT + TURN + GAP * (shots.size() - 2)
	fx.cues = [[0, "desk_turn_page", -2.0]]
	return fx

## 図鑑を開く。make(0) = 開いた見開きの写し、make(1) = 表紙の写し
static func open_book(make: Callable, dim: Callable) -> RBMBossBookFx:
	var fx := RBMBossBookFx.new()
	fx.opening = true
	fx._shots = [null, null]
	fx._make = make
	fx.on_dim = dim
	fx.length = READY_AT + RISE + SWING + 4.0
	fx.cues = [[READY_AT + RISE + 1.0, "desk_turn_page", -2.0], [READY_AT + RISE + SWING - 5.0, "desk_set_down", -10.0]]
	return fx

func _end() -> void:
	_free_shots()
	if opening:
		on_dim.call(1.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_free_shots()

func _free_shots() -> void:
	for shot in _shots:
		if is_instance_valid(shot) and not shot.is_queued_for_deletion():
			shot.queue_free()

func _step(f: float) -> void:
	var missing := _shots.find(null)
	if missing >= 0 and (opening or f >= 1.0):
		_shots[missing] = _make.call(missing)
	if opening:
		on_dim.call(p(f, READY_AT, READY_AT + RISE))

func _paint(f: float) -> void:
	if opening:
		_paint_book(f - READY_AT)
	else:
		_paint_turn(f - READY_AT)

## i 枚目の写しの絵（まだ無い時は null）
func _page(i: int) -> Texture2D:
	return _shots[i].get_texture() if _shots[i] != null else null

## 写しの縦長の帯（src、ドット）を、x から幅 dw・上 top・下 bottom に引きのばして描く
func _strip(tex: Texture2D, src: Rect2, x: float, dw: float, top: float, bottom: float, light := 1.0) -> void:
	if tex == null:
		return
	var k := Vector2(tex.get_size()) / Vector2(640, 360)
	draw_texture_rect_region(tex, Rect2(x * K, top * K, dw * K, (bottom - top) * K), Rect2(src.position * k, src.size * k), Color(light, light, light))

# --- 頁をめくる -------------------------------------------------------------------
## めくれる途中の紙1枚の形。t = 0（めくる前）→ 1（着いた）。帯ごとの [始まりの x, 終わりの x, 高さ, 角度, 紙の上の始まり]（とじ目から）
static func _sheet(t: float) -> Array:
	var out: Array = []
	var n := 44
	var du := PW / n
	var at := Vector2.from_angle(_angle(t, 0.0)) * HOLE
	for i in n:
		var a := _angle(t, (i + 0.5) / n)
		var to := at + Vector2.from_angle(a) * du
		out.append([at.x, to.x, (at.y + to.y) / 2.0, a, i * du])
		at = to
	return out

## 紙のとじ目から u（0〜1）の所の傾き。とじ目の側が先に起き、外の端は遅れてついてくる
static func _angle(t: float, u: float) -> float:
	return PI * sm(clampf(t * 1.45 - (1.0 - u) * 0.45, 0.0, 1.0))

## 紙1枚のうち、want の側（1 = 右、-1 = 左）にある帯だけを描く。front = めくる前に見えていた見開き、behind = めくった先の見開き。
## over を渡すと、金具の上にかぶさっている所だけ（金具を描いた後に、もう一度描く）。over = もう紙で隠した縦の列（下の紙が上の紙より手前に出ないように、紙どうしで使い回す）
func _paint_sheet(parts: Array, dir: float, front: Texture2D, behind: Texture2D, want: float, over = null) -> void:
	var du := PW / parts.size()
	for q: Array in parts:
		var x0 := roundf(CX + minf(q[0] * dir, q[1] * dir))
		var x1 := roundf(CX + maxf(q[0] * dir, q[1] * dir))
		if x1 - x0 < 1.0 or (1.0 if (x0 + x1) / 2.0 >= CX else -1.0) != want:
			continue
		var a := x0
		var b := x1
		if over != null:
			a = maxf(x0, CX - RING_WIDE)
			b = minf(x1, CX + RING_WIDE)
			var columns := range(int(a), int(b))
			if columns.is_empty() or (q[2] < RING_HIGH and not columns.any(func(c: int) -> bool: return over.has(c))):
				continue
			for column in columns:
				over[column] = true
		var up: float = q[2] * 0.06
		var face: bool = cos(q[3]) > 0.0
		var side := dir if face else -dir
		var from: float = CX + HOLE + q[4] if side > 0.0 else CX - HOLE - q[4] - du
		var per := du / (x1 - x0)
		_strip(front if face else behind, Rect2(from + (a - x0) * per, PT, (b - a) * per, PH), a, b - a, PT - up, PT + PH - up * 0.35, 1.0 - (0.20 if face else 0.12) * sin(q[3]))

func _paint_turn(t: float) -> void:
	var dir := -1.0 if _back else 1.0
	var sheets := _shots.size() - 1
	# 着く側は、最後の紙が着くまで前の頁のまま
	_flat(_page(0), -dir)
	if t < 0.0:
		_flat(_page(0), dir)
		Art.draw_rings(self)
		return
	var all: Array = []
	for i in sheets:
		all.append(_sheet(clampf((t - GAP * i) / TURN, 0.0, 1.0)))
	for i in sheets:
		_paint_shadow(all[i], clampf((t - GAP * i) / TURN, 0.0, 1.0), dir)
	for over in [null, {}]:
		for i in range(sheets - 1, -1, -1):
			_paint_sheet(all[i], dir, _page(i), _page(i + 1), dir, over)
		for i in sheets:
			_paint_sheet(all[i], dir, _page(i), _page(i + 1), -dir, over)
		if over == null:
			Art.draw_rings(self)

## 平らに置いてある頁（side: 1 = 右、-1 = 左）
func _flat(tex: Texture2D, side: float) -> void:
	var x := CX + HOLE if side > 0.0 else CX - HOLE - PW
	_strip(tex, Rect2(x, PT, PW, PH), x, PW, PT, PT + PH)

## 紙が頁に落とす影
func _paint_shadow(parts: Array, q: float, dir: float) -> void:
	if q <= 0.0 or q >= 1.0:
		return
	var ahead := 0.0
	var behind := 0.0
	for s: Array in parts:
		ahead = maxf(ahead, s[1])
		behind = maxf(behind, -s[1])
	for j in 5:
		if q < 0.95:
			_shade(ahead + 4.0 + j * 5.0, dir)
		if behind > 1.0:
			_shade(behind + 4.0 + j * 5.0, -dir)

func _shade(reach: float, side: float) -> void:
	var w := roundf(minf(HOLE + PW, reach))
	RBMDesktop.rect(self, CX if side > 0.0 else CX - w, PT + 2, w, PH - 2, Color(0.12, 0.07, 0.02, 0.05))

# --- 開く -----------------------------------------------------------------------
func _paint_book(t: float) -> void:
	if _shots[1] == null:
		return
	var open := sm(p(t, RISE, RISE + SWING))
	var drop := pow(1.0 - p(t, 0.0, RISE), 2.4) * 340.0
	# 閉じている間は本が真ん中に来るように、背を左へ
	draw_set_transform(Vector2(roundf(-CW / 2.0 * (1.0 - open)), roundf(drop)) * K)
	var thick := roundf(5.0 * (1.0 - open))
	var a := PI * open
	# 右半分（表紙の後ろ・紙の束・右の頁。影つき）
	_strip(_page(0), Rect2(CX, CT, CW + 4, CH + 4), CX, CW + 4, CT, CT + CH + 4)
	Art.draw_rings(self, 1)
	# 左へ開いた表紙の影
	if cos(a) < 0.0:
		RBMDesktop.rect(self, CX + cos(a) * CW + 4, CT + CH, -cos(a) * CW - 4, 4, Color(0, 0, 0, 0.4))
	# 表紙。裏には左の頁
	var n := 40
	var du := CW / n
	for i in n:
		var u := i * du
		var x0 := roundf(CX + minf(cos(a) * u, cos(a) * (u + du)))
		var x1 := roundf(CX + maxf(cos(a) * u, cos(a) * (u + du)))
		if x1 - x0 < 1.0:
			continue
		var up := sin(a) * (u + du * 0.5) * 0.075 + thick
		var light := 1.0 - 0.28 * sin(a)
		var front := cos(a) > 0.0
		_strip(_page(1) if front else _page(0), Rect2(CX + u if front else CX - u - du, CT, du, CH), x0, x1 - x0, CT - up, CT + CH - up * 0.45 - thick * 0.55, light)
	if cos(a) < 0.0:
		Art.draw_rings(self, -1)
	# 閉じた本の厚み（下に見える紙の束）
	for j in int(thick):
		RBMDesktop.rect(self, CX + 3, CT + CH - 1 - j, CW - 6, 1, Color("d6b182") if j % 2 else Color("a27e4e"))
	draw_set_transform(Vector2.ZERO)
