class_name RBMGuideBookFx
extends RBMDeskFx
## ガイドの本の動き（2026-12-30 ユーザーが動画で決めた）: 本が下から出て表紙がめくれて開く・閉じる・頁がしなってめくれる。
## 見開きは写し（SubViewport）を細い帯に分けて曲げて描く。めくる時の本物の頁は、もう後ろに出ている。
## 開く・閉じる間の操作はここで止める（クリック・決定・戻るで終わりまで進む）。めくる間は止めない: 押したらすぐ着いて、その操作は頁に届く。

const Book := preload("res://src/bossmaker/desktop/rbm_guide_book.gd")
const CX := Book.CX
const PW := Book.PW
const PT := Book.PT
const PH := Book.PH
const TURN := 20.0
const GAP := 4.0
const RISE := 14.0
const SWING := 26.0
## 写しが描き上がるのを待つコマ（めくる時は、2枚目の写しも待つ）
const READY_AT := 2.0

var kind := "turn"
var _back := false
## 見開きの写し。始めは null があってよい: 1コマに1枚ずつ _make(番号) で作る（同じコマに全部作ると、押した瞬間に止まる）
var _shots: Array = []
var _make: Callable
var _dim: Control
var _spread := 0
var _last := 1
var _shift := Vector2.ZERO

## 頁をめくる。shots = めくる前の見開き・途中に見える見開き・めくった先の見開き（1枚なら2つ、遠くへ飛ぶ時は4つ）
static func turn(shots: Array, make: Callable, back: bool) -> RBMGuideBookFx:
	var fx := RBMGuideBookFx.new()
	fx._shots = shots
	fx._make = make
	fx._back = back
	fx.blocks_input = false
	fx.length = READY_AT + TURN + GAP * (shots.size() - 2)
	fx.cues = [[0, "desk_turn_page", -2.0]]
	return fx

## 本を開く・閉じる。shot = 開いている見開きの写し（null なら次のコマに make で作る）、dim = 後ろの暗い幕
static func book(opening: bool, shot: SubViewport, make: Callable, dim: Control, spread: int, last: int) -> RBMGuideBookFx:
	var fx := RBMGuideBookFx.new()
	fx.kind = "open" if opening else "close"
	fx._shots = [shot]
	fx._make = make
	fx._dim = dim
	fx._spread = spread
	fx._last = last
	fx.length = READY_AT + (RISE + SWING + 4.0 if opening else 34.0)
	fx.cues = [[READY_AT + RISE + 1.0, "desk_turn_page", -2.0]] if opening else [[READY_AT + 15.0, "desk_set_down", -8.0]]
	return fx

func _end() -> void:
	for shot in _shots:
		if is_instance_valid(shot):
			shot.queue_free()
	if is_instance_valid(_dim):
		_dim.modulate.a = 1.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for shot in _shots:
			if is_instance_valid(shot) and not shot.is_queued_for_deletion():
				shot.queue_free()

func _step(f: float) -> void:
	if f >= 1.0:
		var missing := _shots.find(null)
		if missing >= 0:
			_shots[missing] = _make.call(missing)
	if is_instance_valid(_dim):
		var t := f - READY_AT
		_dim.modulate.a = clampf(t / RISE, 0.0, 1.0) if kind == "open" else 1.0 - clampf((t - 20.0) / 13.0, 0.0, 1.0)

func _paint(f: float) -> void:
	if kind == "turn":
		_paint_turn(f - READY_AT)
	else:
		_paint_book(f - READY_AT)

static func _smooth(q: float) -> float:
	return sm(clampf(q, 0.0, 1.0))

static func _scale_of(tex: Texture2D) -> Vector2:
	return Vector2.ONE if tex == null else Vector2(tex.get_size()) / Vector2(640, 360)

## i 枚目の写しの絵（まだ無い時は null）
func _page(i: int) -> Texture2D:
	return _shots[i].get_texture() if _shots[i] != null else null

## 写し・絵の縦長の帯（src、ドット）を、x から幅 dw・上 top・下 bottom に引きのばして描く
func _strip(tex: Texture2D, src: Rect2, x: float, dw: float, top: float, bottom: float, light := 1.0, k := Vector2.ONE) -> void:
	if tex == null:
		return
	draw_texture_rect_region(tex, Rect2(x * 2.0, top * 2.0, dw * 2.0, (bottom - top) * 2.0), Rect2(src.position * k, src.size * k), Color(light, light, light))

# --- 頁をめくる -------------------------------------------------------------------
## めくれる途中の紙1枚の形。t = 0（めくる前）→ 1（着いた）。帯ごとの [始まりの x, 終わりの x, 高さ, 角度, 紙の上の始まり]（のどから）
func _sheet(t: float) -> Array:
	var out: Array = []
	var n := 44
	var du := PW / n
	var at := Vector2.ZERO
	for i in n:
		var a := PI * _smooth(t * 1.45 - (1.0 - (i + 0.5) / n) * 0.45)
		var to := at + Vector2(cos(a), sin(a)) * du
		out.append([at.x, to.x, (at.y + to.y) / 2.0, a, i * du])
		at = to
	return out

## 紙1枚のうち、want の側（1 = 右、-1 = 左）にある帯だけを描く。front = めくる前に見えていた見開き、behind = めくった先の見開き
func _paint_sheet(parts: Array, dir: float, front: Texture2D, behind: Texture2D, want: float) -> void:
	var k := _scale_of(front)
	var du := PW / parts.size()
	for q: Array in parts:
		var x0 := roundf(CX + minf(q[0] * dir, q[1] * dir))
		var x1 := roundf(CX + maxf(q[0] * dir, q[1] * dir))
		if x1 - x0 < 1.0 or (1.0 if (x0 + x1) / 2.0 >= CX else -1.0) != want:
			continue
		var up: float = q[2] * 0.075
		var face: bool = cos(q[3]) > 0.0
		var side := dir if face else -dir
		var from: float = CX + q[4] if side > 0.0 else CX - q[4] - du
		_strip(front if face else behind, Rect2(from, PT, du, PH), x0, x1 - x0, PT - up, PT + PH - up * 0.35, 1.0 - (0.20 if face else 0.12) * sin(q[3]), k)

func _paint_turn(t: float) -> void:
	var before := _page(0)
	var k := _scale_of(before)
	var dir := -1.0 if _back else 1.0
	var sheets := _shots.size() - 1
	# 着く側は、最後の紙が着くまで前の頁のまま
	var land := CX if _back else CX - PW
	_strip(before, Rect2(land, PT, PW, PH), land, PW, PT, PT + PH, 1.0, k)
	if t < 0.0:
		var leave := CX - PW if _back else CX
		_strip(before, Rect2(leave, PT, PW, PH), leave, PW, PT, PT + PH, 1.0, k)
		return
	var all: Array = []
	for i in sheets:
		all.append(_sheet(clampf((t - GAP * i) / TURN, 0.0, 1.0)))
	for i in sheets:
		_paint_shadow(all[i], clampf((t - GAP * i) / TURN, 0.0, 1.0), dir)
	for i in range(sheets - 1, -1, -1):
		_paint_sheet(all[i], dir, _page(i), _page(i + 1), dir)
	for i in sheets:
		_paint_sheet(all[i], dir, _page(i), _page(i + 1), -dir)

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
	var w := roundf(minf(PW, reach))
	RBMDesktop.rect(self, CX if side > 0.0 else CX - w, PT + 4, w, PH - 10, Color(0.12, 0.07, 0.02, 0.045))

# --- 開く・閉じる -------------------------------------------------------------------
func _paint_book(t: float) -> void:
	var open := 0.0
	var drop := 0.0
	if kind == "open":
		open = _smooth((t - RISE) / SWING)
		drop = pow(1.0 - clampf(t / RISE, 0.0, 1.0), 2.4) * 340.0
	else:
		open = 1.0 - _smooth(t / 18.0)
		drop = pow(clampf((t - 20.0) / 13.0, 0.0, 1.0), 2.0) * 340.0
	# 閉じている間は本が真ん中に来るように、背を左へ
	_shift = Vector2(roundf(-138.0 * (1.0 - open)), roundf(drop)) * K
	draw_set_transform(_shift)
	var thick := roundf(5.0 * (1.0 - open))
	var cover := Book.pic("cover_open")
	var shot := _page(0)
	var k := _scale_of(shot)
	# 右半分: 表紙の後ろ・紙の束・右の頁
	_strip(cover, Rect2(CX - 13, 0, 640 - CX + 13, 360), CX - 13, 640 - CX + 13, 0, 360)
	Book.draw_stack(self, _spread, _last, true)
	_strip(shot, Rect2(CX, PT, PW, PH), CX, PW, PT, PT + PH, 1.0, k)
	if open <= 0.001:  # 閉じた本の厚み
		for j in int(thick):
			RBMDesktop.rect(self, CX - 2, 322 - j, 272, 1, Color("d9caa4") if j % 2 == 0 else Color("a08d64"))
	# 表紙（左へ開く）。裏には左の頁
	var a := PI * open
	var n := 40
	var du := 275.0 / n
	var front := Book.pic("cover_front")
	for i in n:
		var u := i * du
		var x0 := roundf(CX + minf(cos(a) * u, cos(a) * (u + du)))
		var x1 := roundf(CX + maxf(cos(a) * u, cos(a) * (u + du)))
		if x1 - x0 < 1.0:
			continue
		var up := sin(a) * (u + du * 0.5) * 0.085 + thick
		var top := 37.0 - up
		var bottom := 323.0 - up * 0.45 - thick * 0.55
		var light := 1.0 - 0.28 * sin(a)
		if cos(a) > 0.0:
			_strip(front, Rect2(u, 0, du, 286), x0, x1 - x0, top, bottom, light)
			continue
		_strip(cover, Rect2(CX - u - du, 37, du, 286), x0, x1 - x0, top, bottom, light)
		if u < PW:
			_strip(shot, Rect2(CX - u - du, PT, du, PH), x0, x1 - x0, lerpf(top, bottom, (PT - 37.0) / 286.0), lerpf(top, bottom, (PT + PH - 37.0) / 286.0), light, k)
	if cos(a) > 0.05:
		_paint_cover_words(a, thick)
	draw_set_transform(Vector2.ZERO)

## 表紙の字と印（表紙と同じ向きに縮む）
func _paint_cover_words(a: float, thick: float) -> void:
	var c := cos(a)
	var up := sin(a) * 137.0 * 0.085 + thick
	draw_set_transform(_shift + Vector2(CX + 151.0 * c, 0) * K, 0.0, Vector2(c, 1.0))
	_cover_line(tr("ガイドブック"), 24, 86 - up, Color("e8c66a"))
	RBMDesktop.rect(self, -74, 118 - up, 148, 1, Color("b98f3a"))
	RBMDesktop.rect(self, -74, 120 - up, 148, 1, Color("8d6a28"))
	var mark := Book.pic("mark_gold")
	draw_texture_rect(mark, Rect2(-mark.get_width(), (150 - up) * K, mark.get_width() * K, mark.get_height() * K), false)
	_cover_line("MAKERS & CHALLENGERS", 12, 272 - up, Color("d0a950"))
	draw_set_transform(_shift)

func _cover_line(words: String, px: int, y: float, color: Color) -> void:
	var w := RBMDesktop.font_at(px * 2, true).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px * 2).x / 2.0
	RBMDesktop.draw_text(self, -w / 2.0, y, words, px, color, true, HORIZONTAL_ALIGNMENT_LEFT, -1.0, Color("3a120e"), 1)
