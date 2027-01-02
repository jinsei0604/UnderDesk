class_name RBMOnlineBossCard
extends Button

## 挑戦の棚の1本（2026-12-21 ユーザー決定「挑戦画面 案A ゲーム屋の棚」の試作 01_棚、cassette_world_1221/pages/p12.js の shelves()）。
## カセット（RBMCassette の 50）と、その下の値札（ボス名・挑戦した人の数・クリア率）。人気・高難度は左上に順位の丸（1〜3 は金・銀・銅）、
## 挑戦した人が多くクリア率がとても低いボスは値札に「難関」。新着は挑戦した人の数の代わりに公開日。
## 選んでいる時は黄色の枠。押すと pressed が出るだけ（くわしい画面を開く・挑戦の開始は一覧の画面が行う）。
## 寸法は試作のドット（×2 = ゲームの px）。このボタンの左上 = カセットの左上 - (5, 6)。

const S := preload("res://src/bossmaker/challenge/rbm_challenge_list_style.gd")
const K := RBMDesktop.K
const Heart := preload("res://src/bossmaker/social/rbm_heart.gd")
## いいねの数（2027-01-01）: カセットの下の空いた所の右。1つも付いていないボスには出さない。
const LIKES := Rect2(40, 82, 66, 13)
## ボタンの大きさ（試作のドット。高さは棚の段の間隔 SHELF_STEP = 134 と同じで、上下のカセットと重ならない）
const SIZE := Vector2(126 * K, 134 * K)
## カセットの左上（ボタンの中）
const CART := Vector2(5, 6)
## 値札（カセットの左上から）
const TAG := Rect2(1, 104, 114, 27)
## 「難関」とする目安: 挑戦した人がこの数以上で、クリア率が HARD_RATE 以下（サーバーの難関ボス討伐の認定の条件のうち、
## 一覧で分かる2つ。結果の回数は一覧に入っていない）。
const HARD_CHALLENGERS := 10
const HARD_RATE := 0.05
const LOW_RATE := 0.10
const RANK_COLORS := [Color("f0c23c"), Color("c9ced6"), Color("d08a4a")]
const MUTED := Color("75695a")
const TAG_FILL := Color("fffaf0")

var boss_id := ""
var _selected := false
var _mode := "SIMPLE"
var _rank := 0
var _hard := false
## 指を置いた時に浮く高さ（ドット、承認された動画 01）。見た目だけで、押せる場所は変わらない。
const HOVER_LIFT := 4.0
const LIFT_TIME := 5.0 / 60.0
var _lift := 0.0:
	set(v):
		_lift = v
		offset_transform_visual_only = true
		offset_transform_enabled = v != 0.0
		offset_transform_position = Vector2(0.0, -roundf(v)) * K
var _lift_tween: Tween

## boss: list-bosses 等の1行（id/boss_name/author_name/published_at/creator_mode/appearance_id/unique_challengers/unique_clearers）。
## rank: 人気・高難度の順位（それ以外は 0 = 出さない）。
func setup(boss: Dictionary, category: String, rank: int) -> void:
	boss_id = str(boss.get("id", ""))
	_rank = rank
	_mode = "HARDCORE" if str(boss.get("creator_mode", "")) == RBMCreatorDraft.CREATOR_MODE_ADVANCED else "SIMPLE"
	text = ""
	custom_minimum_size = SIZE
	size = SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_ALL
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	# 棚は暗い木なので枠は明るい色。上の段の値札の字と、となりのカセットに重ならない所に出す
	var focus := RBMDesktop.focus_box(TAG_FILL).duplicate() as StyleBoxTexture
	focus.expand_margin_left = 0
	focus.expand_margin_right = 0
	focus.expand_margin_top = -4 * K
	focus.expand_margin_bottom = 4 * K
	add_theme_stylebox_override("focus", focus)
	_build(boss, category)
	mouse_entered.connect(func(): _raise(HOVER_LIFT))
	mouse_exited.connect(func(): _raise(0.0))
	button_down.connect(func(): _press(HOVER_LIFT - 3.0))
	button_up.connect(func(): _press(HOVER_LIFT))

func _raise(to: float) -> void:
	if not RBMDeskFx.enabled() or not is_inside_tree():
		return
	if _lift_tween != null:
		_lift_tween.kill()
	_lift_tween = create_tween()
	_lift_tween.tween_property(self, "_lift", to, LIFT_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func _press(to: float) -> void:
	if RBMDeskFx.enabled() and is_hovered():
		if _lift_tween != null:
			_lift_tween.kill()
		_lift = to

func set_selected(selected: bool) -> void:
	_selected = selected
	queue_redraw()

func is_selected() -> bool:
	return _selected

## 手に取る・裏返す動き（RBMPickUpFx・RBMShelfFlipFx）が使う: カセットの中心（棚の画面の中のドット。指を置いて浮いている分も入れる）と、
## ラベルの中身 [ボスの絵の ID, 名前, モード]。
func cassette_center() -> Vector2:
	return position / K + CART + RBMCassetteTurn.CENTER[50] - Vector2(0.0, _lift)

func cassette_label() -> Array:
	var cart := get_node("Cassette") as RBMCassette
	return [cart.boss_id, cart.boss_name, _mode]

func rank() -> int:
	return _rank

## 棚の10か所のうち、何番目に置いてあるか（左上 = 0）
func shelf_slot() -> int:
	return clampi(roundi((position.x / K - 5.0) / 126.0) + roundi((position.y / K - 80.0) / 134.0) * 5, 0, 9)

## 値札の中心（ボタンの中のドット）
static func tag_center() -> Vector2:
	return CART + TAG.get_center()

## 裏返る間は、選んだ印（黄色の枠）を出さない
var hide_selection := false:
	set(v):
		if v != hide_selection:
			hide_selection = v
			queue_redraw()

func _build(boss: Dictionary, category: String) -> void:
	var cart := RBMCassette.new().setup(RBMVisualAssets.boss_asset(str(boss.get("appearance_id", ""))), str(boss.get("boss_name", "")), _mode, 50)
	cart.name = "Cassette"
	cart.position = CART * K
	add_child(cart)

	var x := (CART.x + TAG.position.x) * K
	var name_label := _label("NameLabel", str(boss.get("boss_name", "")), Rect2(x + 4 * K, (CART.y + TAG.position.y + 2 - RBMDesktop.small_lift()) * K, (TAG.size.x - 8) * K, 14 * K), RBMDesktop.font_bold(), RBMDesktop.SIZE, RBMDesktop.INK)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	# 数値が無い応答（更新前のサーバー）や挑戦者0人では「—」にして、0人・0% と誤って見せない。
	var has_counts := boss.has("unique_challengers")
	var challengers := int(boss.get("unique_challengers", 0))
	var rate := -1.0
	if has_counts and boss.has("unique_clearers") and challengers > 0:
		rate = float(boss["unique_clearers"]) / float(challengers)
	_hard = rate >= 0.0 and challengers >= HARD_CHALLENGERS and rate <= HARD_RATE
	show_likes(int(boss.get("likes", 0)), bool(boss.get("liked", false)))
	var line_y := (CART.y + TAG.position.y + 16 - RBMDesktop.small_lift()) * K
	var line_w := (TAG.size.x - 8) * K
	var left_text := tr("挑戦 %s") % ((str(challengers) if challengers <= 99999 else "99999+") if has_counts else "--")
	var clear_text := tr("クリア %s") % ("%.1f%%" % (rate * 100.0) if rate >= 0.0 else "--")
	# 人数が大きくて2つが重なる時は、クリア率の小数を出さない（くわしい画面には出る）
	if rate >= 0.0 and category != RBMOnlineBossListView.CATEGORY_NEW and _small_width(left_text) + _small_width(clear_text) + 12.0 > line_w:
		clear_text = tr("クリア %s") % ("%d%%" % floori(rate * 100.0))
	var left := _label("ChallengersValue", left_text, Rect2(x + 4 * K, line_y, line_w, 11 * K), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, MUTED)
	if category == RBMOnlineBossListView.CATEGORY_NEW:
		# 新着: 挑戦した人の数の代わりに公開日（新しく公開された順に並ぶ）
		left.visible = false
		var date := S.local_published_date_text(str(boss.get("published_at", "")))
		# 値札の幅に入るよう、年を省いた月/日（同じ年の新着なので）
		_label("DateLabel", date.substr(date.find("/") + 1) if date.count("/") == 2 else date, Rect2(x + 4 * K, line_y, line_w, 11 * K), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, MUTED)
	var clear := _label("ClearRateValue", clear_text, Rect2(x + 4 * K, line_y, line_w, 11 * K), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, RBMDesktop.RED if rate >= 0.0 and rate < LOW_RATE else MUTED)
	clear.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# 順位の丸は1〜3位だけ（試作 01 の棚）
	if _rank > 0 and _rank <= 3:
		# 順位の丸（試作の rankb）と、その上の点の字の順位
		var disc := _RankDisc.new()
		disc.name = "RankDisc"
		disc.rank = _rank
		disc.size = SIZE
		add_child(disc)
		var badge := _label("RankBadge", str(_rank), Rect2((CART.x + 1) * K, (CART.y - 1) * K, 19 * K, 18 * K), RBMDesktop.dot_font(), RBMDesktop.DOT_SIZE, RBMDesktop.INK)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _hard:
		var hw := hard_tag_width()
		var lift := RBMDesktop.small_lift()  # 中国語は下の行が1ドット上にあるので、札も上げて1ドット低くする
		var hard := _label("HardTag", tr("難関"), Rect2((CART.x + 114 - hw) * K, (CART.y + 107 - lift) * K, hw * K, (15 - lift) * K), RBMDesktop.font_small(), RBMDesktop.SIZE_SMALL, RBMDesktop.INK)
		hard.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hard.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.size.x = (114 - hw - TAG.position.x - 6) * K

## カセットの右下のハートと数（0 なら出さない）。mine = 自分も付けている。
func show_likes(likes: int, mine: bool) -> void:
	var heart := get_node_or_null("LikeMark") as _LikeMark
	if heart == null:
		if likes <= 0:
			return
		heart = _LikeMark.new()
		heart.name = "LikeMark"
		heart.position = (CART + LIKES.position) * K
		heart.size = LIKES.size * K
		add_child(heart)
	heart.visible = likes > 0
	heart.count = str(likes) if likes <= 99999 else "99999+"
	heart.mine = mine
	heart.queue_redraw()

## 「難関」の札の幅（ドット）。英語の「Brutal」は字が端につくので、字に合わせて広げる
static func hard_tag_width() -> float:
	return maxf(30.0, ceilf(_small_width(str(TranslationServer.translate("難関"))) / K) + 4.0)

static func _small_width(text: String) -> float:
	return RBMDesktop.font_small().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x

func _label(node_name: String, value: String, rect: Rect2, font: Font, font_px: int, color: Color) -> Label:
	var l := Label.new()
	l.name = node_name
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.position = rect.position
	l.size = rect.size
	l.text = value
	add_child(l)
	l.size = rect.size
	return l

func _draw() -> void:
	var c := CART
	if _selected and not hide_selection:
		RBMDesktop.round_rect(self, c.x - 4, c.y - 5, 124, 108, RBMDesktop.YELLOW, 3)
	# 値札（上の細い線はモードの色）
	var t := Rect2(c + TAG.position, TAG.size)
	RBMDesktop.round_rect(self, t.position.x, t.position.y, t.size.x, t.size.y, TAG_FILL, 1)
	RBMDesktop.rect(self, t.position.x, t.position.y, t.size.x, 2, (RBMDesktop.MODE_COLORS[_mode] as Array)[0])
	if _hard:
		var hw := hard_tag_width()
		var lift := RBMDesktop.small_lift()
		RBMDesktop.round_rect(self, c.x + 114 - hw, c.y + 107 - lift, hw, 15 - lift, RBMDesktop.YELLOW, 1)
	if has_focus(true):
		draw_style_box(get_theme_stylebox("focus"), Rect2(Vector2.ZERO, size))  # 選んだ印（黄色）に隠れないよう、上にも描く

## カセットに貼った小さなハートのシールと、いいねの数（右そろえ）。自分が付けたボスは数が赤い。
class _LikeMark:
	extends Control
	var count := ""
	var mine := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		var w := ceilf(RBMOnlineBossCard._small_width(count) / K)
		var x := size.x / K - w
		draw_string(RBMDesktop.font_small(), Vector2(x, 10.5) * K, count, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL, Color("b52b40") if mine else Color("4b453c"))
		Heart.draw(self, Vector2(x - 8, 6.5), 9, "sticker", Vector2.ONE, 1.0)

## 順位の丸（試作の rankb）。1〜3 は金・銀・銅、4 からは灰色。カセットの上に重ねるので子の部品にする。
class _RankDisc:
	extends Control
	var rank := 1
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		var center := CART + Vector2(10, 8)
		var fill: Color = RANK_COLORS[rank - 1] if rank <= 3 else Color("8d8577")
		RBMDesktop.disc(self, center.x, center.y, 10, RBMDesktop.INK)
		RBMDesktop.disc(self, center.x, center.y, 9, fill)
