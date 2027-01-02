class_name RBMTitleAwardFx
extends RBMDeskFx
## 称号を手に入れた時（2026-12-25 ユーザーが動画で決めた「黒と金の会員証」。試作 author_fx_1225/scenes/s4.gd と同じ時刻）:
##   暗くなって、いまの会員証が上がってくる → 「称号「…」を手に入れた」→ あとで／会員証につける
##   → つける: 金の箔をおす板が下りて、黒と金の会員証に変わり、そのままアカウントのページになる。
##   → あとで: 会員証は下へしまわれて、挑戦状の画面へ戻る。
## 会員証は本物のアカウントのページ（page_source が作る）の部品で、演出の間はほかの部品を隠しておく。称号の保存は wear が行う。
## 演出を出さない環境では、選ぶ所から始まり、選ぶとすぐ終わる。

const Stage := preload("res://src/bossmaker/author/fx/rbm_letter_stage.gd")
const DARK := Color(0.02, 0.012, 0.02)
## 会員証が止まる所（ドット）と、アカウントのページでの場所
const REST := Vector2(44, 84)
const HOME := Vector2(46, 52)
const ASK := 46.0
## 「つける」を押してからのコマ: 板が着く・板が上がる・ページへ動く・ページが見える・触れるようになる・終わり
const HIT := 28.0
const LIFT := 54.0
const MOVE := Vector2(168, 196)
const PAGE_IN := Vector2(180, 210)
const DONE := 284.0
const PUT_AWAY := 26.0
const Z_BACK := 40

var title_id := ""
## 表の挑戦状の称号（銀）か
var silver := false
## 選んだ後のアカウントのページ（「つける」を選んだ時だけ。この演出の後も残る）
var page: RBMAccountPage
var _view: Control
var _page_source: Callable
var _wear: Callable
var _title := ""
var _before: RBMAccountPage
var _dark_from := 0.0
var _back: RBMLetterStage
var _front: RBMLetterStage
var _later: Button
var _take: Button
## 選んだコマと、つけるか
var _chosen := INF
var _wearing := false

## view = 後ろの画面（ページが出たら隠す）、page_source = アカウントのページを作る関数、wear = 称号をつける関数（id を渡す）、
## dark = もう暗くなっている時（最後の手紙の後）
static func play(host: Control, view: Control, p_title_id: String, language: String, page_source: Callable, wear: Callable, dark := false) -> RBMTitleAwardFx:
	var fx := RBMTitleAwardFx.new()
	fx._view = view
	fx.title_id = p_title_id
	fx.silver = RBMAuthorChallenges.is_silver(p_title_id)
	fx._title = RBMAuthorChallenges.title(p_title_id, language)
	fx._page_source = page_source
	fx._wear = wear
	fx._dark_from = 1.0 if dark else 0.0
	fx.start(host)
	return fx

static func shaders() -> Array:
	return [RBMBlackCard.MetalText.SHADER, RBMBlackCard.SHINE]

static func warm() -> void:
	Stage.warm(["press", "card_frame", "title_box", "press_silver", "card_frame_front", "front_title_box"])

func is_waiting() -> bool:
	return is_playing() and _chosen == INF and frame >= ASK

func _init() -> void:
	length = INF
	cues = [[6, "desk_title_card_up"], [32, "desk_lay_letter"]]

func _begin() -> void:
	_back = _stage(_draw_back, Z_BACK)
	_front = _stage(_draw_front, Z_BACK + 2)
	_before = _make_page()
	_later = _button("AwardLaterButton", tr("あとで"), Rect2(196, 292, 96, 22))
	_later.pressed.connect(_choose.bind(false))
	_take = _button("AwardWearButton", tr("会員証につける"), Rect2(308, 292, 132, 22))
	RBMBlackCard.style_main_button(_take)
	_take.pressed.connect(_choose.bind(true))
	_later.focus_neighbor_right = _later.get_path_to(_take)
	_take.focus_neighbor_left = _take.get_path_to(_later)
	RBMDesktop.guard_focus(self, get_parent() as Control)
	if not enabled():
		_time = ASK / FPS
		_fired.fill(true)

func _stage(paint: Callable, z: int) -> RBMLetterStage:
	var s := Stage.create(paint)
	s.z_index = z
	add_child(s)
	return s

func _button(node_name: String, text: String, r: Rect2) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.position = r.position * K
	b.size = r.size * K
	b.z_index = Z_BACK + 3
	b.visible = false
	RBMBlackCard.style_button(b)
	add_child(b)
	return b

## 会員証だけが見えるアカウントのページ（この演出のすぐ後ろに置く）。
func _make_page() -> RBMAccountPage:
	var made := _page_source.call() as RBMAccountPage
	get_parent().add_child(made)
	get_parent().move_child(made, get_index())
	made.open()
	made.show_card_only(true)
	made.profile_card().z_index = Z_BACK + 1
	return made

func _choose(wear: bool) -> void:
	if _chosen < INF or not is_playing():
		return
	_wearing = wear
	_chosen = frame
	_later.visible = false
	_take.visible = false
	if wear:
		_wear.call(title_id)
		page = _make_page()
		page.visible = false
	if not enabled():
		stop()
		return
	if not wear:
		length = _chosen + PUT_AWAY
		add_cue(_chosen + 4.0, "desk_card_move")
		return
	length = _chosen + DONE
	for cue: Array in [[8, "desk_press_down", 0.0], [HIT, "desk_press_hit", 0.7], [LIFT, "desk_press_up", 0.0], [86, "desk_shimmer", 0.0], [MOVE.x, "desk_card_move", 0.0],
			[MOVE.y, "desk_plate_set", 0.0], [234, "desk_shimmer", 0.0]]:
		add_cue(_chosen + cue[0], cue[1], cue[2])

## 会員証が上がりきるまでのクリックは、上がりきった所まで。選んだ後のクリックは終わりまで進む。
func skip() -> void:
	if _chosen < INF:
		if frame - _chosen >= SKIP_FROM:
			stop()
	elif frame < ASK:
		jump(ASK)

func _input(event: InputEvent) -> void:
	if not is_waiting():
		super(event)
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_choose(false)

func _step(f: float) -> void:
	var j := f - _chosen
	if f >= ASK and _chosen == INF and not _take.visible:
		_later.visible = true
		_take.visible = true
		_take.grab_focus(true)
	var pressed := _wearing and j >= HIT
	if _wearing and is_instance_valid(page):
		page.visible = pressed
	if is_instance_valid(_before):
		_before.visible = not pressed
	var shown := page if pressed else _before
	if is_instance_valid(shown):
		shift(shown.profile_card(), _card_at(f, j) - HOME)
	if pressed:
		var card := page.profile_card() as RBMBlackCard
		if card != null:
			card.shine_at((j - 82.0) / 54.0 if j < MOVE.x else (j - 230.0) / 50.0)
		if j >= PAGE_IN.x:
			page.show_card_only(false)
			_view.visible = false
		if j >= PAGE_IN.y and blocks_input:
			blocks_input = false
			mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.refresh()
	_front.refresh()

func _end() -> void:
	visible = false # 後ろの画面を選べる状態に戻してから、終わりを知らせる（RBMDesktop.guard_focus）
	if is_instance_valid(_before):
		_before.queue_free()
		_before.visible = false
	if not _wearing or not is_instance_valid(page):
		return
	page.visible = true
	page.show_card_only(false)
	_view.visible = false
	var card := page.profile_card()
	card.z_index = 0
	if card is RBMBlackCard:
		(card as RBMBlackCard).shine_at(0.0)

## 会員証の左上（ドット）
func _card_at(f: float, j: float) -> Vector2:
	if j < 0.0:
		return Vector2(REST.x, lerpf(380.0, REST.y, ou(p(f, 6, 32))))
	if not _wearing:
		return Vector2(REST.x, lerpf(REST.y, 380.0, ii(p(j, 0, 22))))
	return REST.lerp(HOME, io(p(j, MOVE.x, MOVE.y))) + Vector2(0, _shake(j))

static func _shake(j: float) -> float:
	return 3.0 * exp(-(j - HIT) / 3.0) * cos((j - HIT) * 1.5) if j >= HIT and j < HIT + 14.0 else 0.0

# --- 会員証の後ろ ----------------------------------------------------------------
func _draw_back() -> void:
	if not is_playing():
		return
	var c := _back.canvas
	var j := frame - _chosen
	var dark := maxf(_dark_from, sm(p(frame, 0, 18)))
	if j >= 0.0:
		dark *= 1.0 - sm(p(j, PAGE_IN.x, PAGE_IN.y) if _wearing else p(j, 6, 24))
	Stage.box(c, 0, 0, 640, 360, Color(DARK, ceilf(0.82 * dark * 14.0) / 14.0))
	var at := _card_at(frame, j)
	var go := io(p(j, MOVE.x, MOVE.y)) if _wearing else 0.0
	Stage.box(c, at.x + 5, at.y + 7, RBMBlackCard.SIZE.x, RBMBlackCard.SIZE.y, Color(0, 0, 0, 0.4 * (1.0 - go)))
	if _wearing and j >= 64.0 and j < 170.0:
		# うっすら光る輪
		var k := 0.6 * sm(p(j, 64, 90)) * (1.0 - p(j, 150, 170))
		for i in 5:
			var r := 380.0 * (1.0 - i * 0.16)
			Stage.oval(c, 320, 175, r, r, Color(Color("8fb4ff") if silver else Color(1.0, 0.72, 0.3), 0.055 * k), 48)

# --- 会員証の手前 ----------------------------------------------------------------
func _draw_front() -> void:
	if not is_playing():
		return
	var c := _front.canvas
	var j := frame - _chosen
	var out := 1.0 - p(j, 2, 10)
	if frame >= 32.0 and out > 0.0:
		Stage.words(c, tr("称号「%s」を手に入れました") % _title, 320, 44, Color(Color("dfe9f8") if silver else Color(0.97, 0.80, 0.42), p(frame, 32, 40) * out), true, true)
		Stage.words(c, RBMAuthorChallenges.title_proof(title_id), 320, 62, Color(Color("a9b6cc") if silver else Color(0.85, 0.78, 0.66), p(frame, 36, 44) * out), false, true)
	if not _wearing or j < 8.0:
		return
	var at := _card_at(frame, j)
	var hot := 1.0 - p(j, 56, 112)
	if j >= HIT and hot > 0.0:
		Stage.box(c, at.x, at.y, RBMBlackCard.SIZE.x, RBMBlackCard.SIZE.y, Color(1.0, 0.42, 0.10, 0.34 * hot))
	if j < 76.0:
		_draw_plate(c, j)
	if j >= HIT and j < 112.0:
		_draw_steam(c, j - HIT)

## 箔をおす板
func _draw_plate(c: CanvasItem, j: float) -> void:
	var k := iq(p(j, 8, HIT))
	var up := io(p(j, LIFT, 76))
	var size_now := Vector2(589, 218) * (lerpf(1.16, 1.0, k) + 0.12 * up)
	var mid := Vector2(320.5, lerpf(-240.0, 66.0, k) + _shake(j) - 330.0 * up + 109.0)
	var gap := (1.0 - k) + up
	Stage.box(c, mid.x - size_now.x / 2.0 + 10 + 30 * gap, mid.y - size_now.y / 2.0 + 12 + 40 * gap, size_now.x, size_now.y, Color(0, 0, 0, 0.35))
	c.draw_texture_rect(Stage.art("press_silver" if silver else "press"), Rect2((mid - size_now / 2.0).round(), size_now.round()), false)
	if j >= HIT and j < 62.0:  # 熱で縁が光る
		var h := p(j, HIT, HIT + 4) * (1.0 - p(j, 50, 62))
		for i in 3:
			c.draw_rect(Rect2(mid - size_now / 2.0 - Vector2(i, i) * 2.0, size_now + Vector2(i, i) * 4.0), Color(1.0, 0.62 - 0.14 * i, 0.20, h * (0.9 - 0.28 * i)), false, 2.0)

## 湯気
func _draw_steam(c: CanvasItem, e: float) -> void:
	for i in 46:
		var born := 3.0 * rnd(i, 1) if i < 26 else 24.0 + 6.0 * rnd(i, 1)
		var a := (e - born) / (34.0 + 20.0 * rnd(i, 2))
		if a <= 0.0 or a >= 1.0:
			continue
		var side := i % 4
		var u := rnd(i, 3)
		var q := Vector2(26.0 + 589.0 * u, 66 if side == 0 else 284) if side < 2 else Vector2(26 if side == 2 else 615, 66.0 + 218.0 * u)
		var way := Vector2(0, -1.0 if side == 0 else 0.6) if side < 2 else Vector2(-1.0 if side == 2 else 1.0, -0.2)
		q += way * 60.0 * ou(a) + Vector2(0, -34.0 * a * a)
		var r := 5.0 + 13.0 * a
		Stage.oval(c, roundf(q.x), roundf(q.y), r, r * 0.8, Color(0.86, 0.80, 0.74, 0.24 * (1.0 - a)), 14)
