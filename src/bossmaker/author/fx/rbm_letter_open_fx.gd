class_name RBMLetterOpenFx
extends RBMDeskFx
## 挑戦状が届く演出（2026-12-25 ユーザーが動画で「これでOK」と決めた物。試作 author_fx_1225/scenes/h5.gd と同じ時刻）:
##   ホームのアイコンから封筒が飛んでくる → 封蝋が割れる → 手紙が開いて、そのまま止まる（「クリックで次へ ▼」）
##   → クリックすると、手紙がたたまれ、視線がパソコンから机へ下りて、黒い箱が開く。手紙は選んだ1本の手紙に裏返る。
## 全部倒した時の最後の手紙も同じ動きで届く（play_last。こちらは挑戦状の画面の上に出て、クリックすると下へ去る）。
## - 手紙が開くまでのクリックは、手紙が開いた所まで進む。手紙が出ている時のクリックで次へ。その後のクリックは終わりまで進む。

## 手紙が開いて止まった
signal opened

const Stage := preload("res://src/bossmaker/author/fx/rbm_letter_stage.gd")
## ホームのアイコンの封筒（ドット）と、その絵の中の場所
const ICON := Rect2(592, 94, 28, 20)
const ICON_ART := preload("res://assets_bossmaker/ui/desktop/home_icon_letter.png")
const ICON_PART := Rect2(2, 7, 28, 20)
## 手紙が開ききって、「クリックで次へ」が出るコマ
const READY := 108.0
## 箱の画面に触れるようになるコマ・終わるコマ（手紙をクリックしてから）
const LIVE := 78.0
const DONE := 108.0
## 最後の手紙が下へ去って、終わるコマ
const LEAVE := 20.0
const LAST_DARK := 0.82
const FRONT_AT := Vector2(36, 14)
const TILE := 16.0

var _view: RBMAuthorChallengeView
var _shot: RBMScreenShot
var _front: Texture2D
var _stage: RBMLetterStage
var _is_open := false
## 手紙をクリックしたコマ
var _next := INF
## これより前のクリックは受けるだけ（ダブルクリックの2回目で、読む前に手紙がしまわれないように）
var _hold := 0.0

## host = 挑戦状の入れ物、view = その画面（もう出してある物）、shot = 押した時のホームの写し
static func play(host: Control, view: RBMAuthorChallengeView, shot: RBMScreenShot) -> RBMLetterOpenFx:
	var fx := RBMLetterOpenFx.new()
	fx._view = view
	fx._shot = shot
	fx._front = Stage.art(Stage.worded("letter"))
	fx.start(host)
	return fx

## 最後の手紙（text = 箱を全部倒した時の文）
static func play_last(host: Control, text: String) -> RBMLetterOpenFx:
	var fx := RBMLetterOpenFx.new()
	var page := _letter_page(text)
	fx.add_child(page)
	fx._front = page.get_texture()
	fx.start(host)
	return fx

## 画面を開いた時に、裏で読んでおく絵
static func warm() -> void:
	Stage.warm(["env_back", "env_front", "env_flap", "env_inner", Stage.worded("env_addr"), Stage.worded("letter"), "letter_back", "letter_half", "wax", "wax_left", "wax_right",
		Stage.worded("lid"), "lock"])

## 手紙が開いて、クリックを待っているか
func is_waiting() -> bool:
	return is_playing() and _next == INF and frame >= READY

func _init() -> void:
	length = INF
	z_index = RBMDesktop.Z_GUIDE  # 選んでいるカセットより手前
	cues = [[3, "desk_env_fly"], [24, "desk_env_stop"], [33, "desk_wax_crack"], [36, "desk_wax_fall"], [40, "desk_flap"], [50, "desk_slide_letter"],
		[66, "desk_unfold0"], [74, "desk_unfold1"]]

func _begin() -> void:
	_stage = Stage.create(_draw_stage)
	add_child(_stage)

func skip() -> void:
	if frame < _hold:
		return
	if _next < INF:
		stop()
	elif frame < READY:
		jump(READY)
		_hold = READY + SKIP_FROM
	else:
		_go_on()

## 手紙をクリックした。
func _go_on() -> void:
	_next = frame
	_hold = frame + SKIP_FROM
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	sound("ui_confirm")
	if _shot == null:
		length = _next + LEAVE
		add_cue(_next + 3.0, "desk_card_move")
		return
	length = _next + DONE
	for cue: Array in [[4, "desk_turn_page"], [14, "desk_look_down"], [44, "desk_latch_gold"], [51, "desk_lid_up"], [58, "desk_turn_page"], [70, "desk_lid_rest"], [76, "desk_lay_letter"]]:
		add_cue(_next + cue[0], cue[1])

func _step(f: float) -> void:
	if f >= READY and not _is_open:
		_is_open = true
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		opened.emit()
	_stage.refresh()
	if _shot == null:
		return
	var j := f - _next
	# 箱の画面が下から上がってくる。上の帯は、着いてから出る
	shift(_view, Vector2(0, 480.0 - _down(j)))
	shift(_view.bar, Vector2(0, -18.0 + 18.0 * ou(p(j, 38, 47))))
	# 右の手紙は、裏返って表が出てきた所から本物
	var q := io(p(j, 57, 76))
	var side := cos(PI * (1.0 - q))
	var m := lerpf(1.0, 0.72, sin(PI * q))
	tint(_view.letter, Color(m, m, m, 1.0 if side > 0.0 and j >= 57.0 else 0.0))
	press_flat(_view.letter, Vector2(maxf(0.01, absf(side)), 1.0), RBMAuthorLetter.SIZE / 2.0, Vector2(0, -8.0 * sin(PI * q)))
	if j >= LIVE and blocks_input:
		# ここからは箱の画面が使える（残っているのは、カセットの上を走る光だけ）
		blocks_input = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE

static func _down(j: float) -> float:
	return 480.0 * io(p(j, 8, 36))

# --- ホーム（パソコンの画面）。最後の手紙では、暗い幕だけ ---------------------------------
func _paint(f: float) -> void:
	if _shot == null:
		box(self, 0, 0, 640, 360, Color(0.02, 0.012, 0.02, LAST_DARK * sm(p(f, 3, 22))))
		return
	var j := f - _next
	var d := roundf(_down(j))
	if d >= 480.0:
		return
	_shot.draw_part(self, Rect2(0, 0, 640, 360), 0, -d)
	if f < 3.0:
		return
	_ground(ICON.grow_individual(0, 0, 1, 1), d)  # 押している間のアイコンは、右下へ1ドットずれている
	box(self, 0, -d, 640, 360, Color(0.05, 0.03, 0.05, 0.74 * sm(p(f, 3, 22)) * (1.0 - 0.7 * p(j, 8, 30))))
	if d > 0.0:
		_draw_bezel(360.0 - d)
	if f < 24.0:
		# 初めの4分の1回転は、アイコンの絵のまま
		var turn := TAU * sm(p(f, 3, 22))
		if turn < PI / 2.0:
			var at := _fly_at(f)
			var size_now := ICON.size * lerpf(1.0, 248.0 / 28.0, ou(p(f, 3, 24))) * Vector2(cos(turn), 1.0)
			draw_texture_rect_region(ICON_ART, Rect2((at - size_now / 2.0).round() * K, size_now.round() * K), ICON_PART)

## 飛び立ったアイコンの跡（机の地に戻す）
func _ground(area: Rect2, up: float) -> void:
	var tile := RBMDesktop.ground_texture()
	var y := area.position.y
	while y < area.end.y:
		var h := minf(TILE - fposmod(y, TILE), area.end.y - y)
		var x := area.position.x
		while x < area.end.x:
			var w := minf(TILE - fposmod(x, TILE), area.end.x - x)
			draw_texture_rect_region(tile, Rect2(Vector2(x, y - up) * K, Vector2(w, h) * K), Rect2(Vector2(fposmod(x, TILE), fposmod(y, TILE)) * K, Vector2(w, h) * K))
			x += w
		y += h

## パソコンの画面の下の枠と、机の奥
func _draw_bezel(y: float) -> void:
	box(self, 0, y, 640, 8, Color("1c1a1e"))
	box(self, 0, y + 8, 640, 40, Color("c9c0ac"))
	box(self, 0, y + 8, 640, 2, Color("f1ead9"))
	box(self, 0, y + 44, 640, 4, Color("8f8673"))
	for i in 26:
		box(self, 40 + i * 9, y + 22, 5, 10, Color("9a907c"))
	box(self, 540, y + 24, 14, 6, Color("5f5a50"))
	box(self, 541, y + 25, 5, 4, Color("7fe08a"))
	box(self, 566, y + 20, 34, 14, Color("ded6c4"))
	box(self, 566, y + 33, 34, 2, Color("8f8673"))
	box(self, 0, y + 48, 640, 72, Color("0c0705"))
	for j in 24:
		box(self, 0, y + 72 + j * 2, 640, 2, Color(0.09, 0.055, 0.035).lerp(Color(0.115, 0.07, 0.045), j / 24.0))

# --- 封筒・手紙・箱（640×360 の小さな画面） ----------------------------------------------
func _fly_at(k: float) -> Vector2:
	var q := ou(p(k, 3, 24))
	if _shot == null:
		return Vector2(320, lerpf(460.0, 200.0, q))
	return Vector2(lerpf(606.0, 320.0, q), lerpf(104.0, 200.0, q) - 34.0 * sin(PI * q))

func _draw_stage() -> void:
	var c := _stage.canvas
	var k := frame
	var j := frame - _next
	if not is_playing() or k < 3.0:
		return
	if k < 24.0:
		_draw_flying(c, k)
	elif k < 88.0:
		_draw_opening(c, k)
	elif j < 2.0 or _shot == null:
		_draw_letter(c, k, j)
	if j < 2.0 or _shot == null:
		return
	var y := roundf(480.0 - _down(j))
	if y < 360.0:
		_draw_box(c, y, j)
	if j < 38.0:
		_draw_folding(c, io(p(j, 2, 22)), io(p(j, 9, 37)))
	Stage.glint(c, p(j, 70, 108), 0.62)

## 手元へ来る（1回まわる）
func _draw_flying(c: CanvasItem, k: float) -> void:
	var a := TAU * sm(p(k, 3, 22))
	if _shot != null and a < PI / 2.0:
		return
	var z := lerpf(28.0 / 248.0, 1.0, ou(p(k, 3, 24)))
	var side := cos(a)
	c.draw_set_transform(_fly_at(k).round(), 0.10 * sin(a), Vector2(z * maxf(absf(side), 0.02), z))
	if side < 0.0:
		c.draw_texture(Stage.art(Stage.worded("env_addr")), Vector2(-124, -78))
	else:
		Stage.envelope(c, -124, -78, 0.0, Callable(), false)
		c.draw_texture(Stage.art("wax"), Vector2(-34, -26))
	c.draw_set_transform(Vector2.ZERO)

## 封蝋が割れ、ふたが開き、手紙が出て広がる
func _draw_opening(c: CanvasItem, k: float) -> void:
	var bob := -2.0 * exp(-(k - 24.0) / 4.0) * cos((k - 24.0) * 0.9)
	var y := 122.0 + bob + 330.0 * iq(p(k, 64, 84))
	var up := 124.0 * ou(p(k, 49, 64))
	var back := Stage.art("letter_back")
	if k < 80.0:
		Stage.envelope(c, 196.0, y, PI * sm(p(k, 40, 53)), func():
			if k >= 46.0 and k < 64.0:
				Stage.part(c, back, Rect2(0, 0, 216, 122), 212, y + 18.0 - up))
	if k >= 64.0:
		var area := lr(Rect2(-4, -106, 432, 243), Rect2(FRONT_AT, _front.get_size()), io(p(k, 66, 86)))
		Stage.unfold(c, area, sm(p(k, 64, 74)), sm(p(k, 73, 85)), back, _front)
	if k < 33.0:
		Stage.put(c, Stage.art("wax"), 286, 174 + bob)
	elif k < 36.0:
		Stage.put(c, Stage.art("wax_left"), 285, 174 + bob)
		Stage.put(c, Stage.art("wax_right"), 287, 174 + bob)
	else:
		var e := k - 36.0
		for i in 2:
			var to := -1.0 if i == 0 else 1.0
			Stage.spin(c, Stage.art("wax_left" if i == 0 else "wax_right"), Vector2(320.0 + to * (2.0 + e * 1.5), 208.0 - e * 1.2 + 0.17 * e * e), to * e * 0.045)
		for i in 9:
			Stage.box(c, 320.0 + (rnd(i, 3) - 0.5) * 5.0 * e, 206.0 - (1.0 + 2.2 * rnd(i, 4)) * e + 0.17 * e * e, 2 + i % 2, 2, Color("cf3a33") if i % 3 else Color("86131a"))

## 手紙は出したまま。クリックを待つ
func _draw_letter(c: CanvasItem, k: float, j: float) -> void:
	var down := roundf(380.0 * ii(p(j, 0, LEAVE))) if _shot == null else 0.0
	var at := FRONT_AT + Vector2(0, down + (1.0 if j >= 0.0 else 0.0))
	Stage.box(c, at.x + 8, 24 + down, _front.get_width(), _front.get_height(), Color(0, 0, 0, 0.42))
	Stage.put(c, _front, at.x, at.y)
	var a := p(k, READY, READY + 14.0) * (0.78 + 0.22 * cos((k - READY - 14.0) * TAU / 80.0))
	if j < 0.0 and a > 0.0:
		Stage.words(c, tr("クリックで次へ ▼"), 320, 341, Color(Stage.GOLD_TEXT, a), false, true)

## 黒い箱: まだ暗い中・ふた・留め具・裏向きの手紙（箱とカセットと手紙の表は、後ろの本物の画面）
func _draw_box(c: CanvasItem, y: float, j: float) -> void:
	var open := sm(p(j, 50, 74))
	if open < 1.0:
		for i in 40:
			Stage.box(c, 21, y + 66 + i * 7, 334, 7, Color(0.02, 0.01, 0.02, clampf(1.05 - open * 1.9 + (1.0 - i / 39.0) * 0.75, 0.0, 0.86)))
		Stage.lid(c, Stage.art(Stage.worded("lid")), 12, y + 26, open)
	var q := io(p(j, 57, 76))
	var side := cos(PI * (1.0 - q))
	if j >= 38.0 and side < 0.0:
		var w := roundf(maxf(1.0, 252.0 * absf(side)))
		var m := lerpf(1.0, 0.72, sin(PI * q))
		var up := sin(PI * q)
		Stage.box(c, 502.0 - w / 2.0 + 5, y + 34 - 10.0 * up, w, 318, Color(0, 0, 0, 0.42))
		c.draw_texture_rect(Stage.art("letter_half"), Rect2(roundf(502.0 - w / 2.0), roundf(y + 28 - 8.0 * up), w, 318), false, Color(m, m, m))
	if open < 1.0:
		var pop := ou(p(j, 43, 47))
		var th := open * PI * 0.5
		var tall := 46.0 * cos(th) * (1.0 - 0.30 * pop)
		var m := 1.0 - 0.45 * sin(th)
		if tall > 1.0:
			c.draw_texture_rect(Stage.art("lock"), Rect2(166, roundf(y + 26 + 322.0 * cos(th) - 34.0 * cos(th) - 5.0 * pop), 44, roundf(tall)), false, Color(m, m, m))

## たたまれていく手紙: q = 左半分が右へ閉じる、g = 机の右へ動く
func _draw_folding(c: CanvasItem, q: float, g: float) -> void:
	var x := lerpf(320.0, 376.0, g)
	var y := lerpf(14.0, 28.0, g) - 9.0 * sin(PI * g)
	var w := lerpf(284.0, 252.0, g)
	var h := lerpf(312.0, 318.0, g)
	var k := cos(PI * q)
	var up := 1.0 - g
	Stage.box(c, x + 5 + 5 * up, y + 7 + 6 * up, w, h, Color(0, 0, 0, 0.42))
	if k > 0.0:
		Stage.box(c, x - w * k + 5, y + 13, w * k, h, Color(0, 0, 0, 0.42 * (1.0 - q)))
	c.draw_texture_rect_region(_front, Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), Rect2(284, 0, 284, 312))
	if q <= 0.0:
		c.draw_texture_rect_region(_front, Rect2(roundf(x - w), roundf(y), roundf(w), roundf(h)), Rect2(0, 0, 284, 312))
		return
	var across := w * absf(k)
	var n := maxi(1, int(across))
	if k <= 0.0:
		Stage.box(c, x, y, minf(w, across + 10), h, Color(0.25, 0.15, 0.05, 0.22))
	var half := Stage.art("letter_half")
	for i in n:  # 手前へ起き上がる側ほど、少し大きく見える
		var u := (i + 0.5) / n
		var tall := h * (1.0 + 0.11 * sin(PI * q) * u)
		var m := lerpf(1.0, 0.76, sin(PI * q) * (0.4 + 0.6 * u))
		if k > 0.0:
			c.draw_texture_rect_region(_front, Rect2(roundf(x) - 1 - i, y - (tall - h) / 2.0, 1, tall), Rect2(284.0 - u * 284.0, 0, 1, 312), Color(m, m, m))
		else:
			c.draw_texture_rect_region(half, Rect2(roundf(x) + i, y - (tall - h) / 2.0, 1, tall), Rect2(u * 252.0, 0, 1, 318), Color(m, m, m))

# --- 最後の手紙の紙 ---------------------------------------------------------------
const PAGE := Vector2(568, 312)
const PAGE_ROOM := 492.0
const PAGE_LINE := 32

static func _letter_page(text: String) -> SubViewport:
	var view := SubViewport.new()
	view.size = Vector2i(PAGE)
	view.disable_3d = true
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sheet := TextureRect.new()
	sheet.texture = Stage.art("letter_sheet")
	view.add_child(sheet)
	var ink := Control.new()
	ink.size = PAGE
	ink.draw.connect(func():
		var dark := Color("2c1c12")
		Stage.words(ink, _tr("挑戦者へ"), 34, 32, Color("5a4632"), false, false, 24)
		var lines := RBMAuthorLetter.lines(text, RBMDesktop.font_bold(), 24, PAGE_ROOM)
		var y := 154.0 - lines.size() * PAGE_LINE / 2.0
		for l in lines:
			Stage.words(ink, l, PAGE.x / 2.0, y, dark, true, true, 24)
			y += PAGE_LINE
		var from := _tr("HAMALより")
		Stage.words(ink, from, 476.0 - RBMDesktop.font_regular().get_string_size(from, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x, 259, dark, false, false, 24))
	view.add_child(ink)
	return view

static func _tr(ja: String) -> String:
	return str(TranslationServer.translate(ja))
