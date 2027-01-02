extends Control
## 挑戦状の「名簿」（2027-01-01 ユーザーの依頼「倒した人の順番ランキングと倒したターン数も表示できるページ」）。手紙を裏返した面。
## その挑戦状を倒した人（倒した順・ターンが少ない順）と、その箱の15通をぜんぶ倒した人を出す。表示だけ（記録を集める所は使う側）。

const RecordBoard := preload("res://src/bossmaker/social/rbm_record_board.gd")
const K := RBMDesktop.K
const SIZE := Vector2(252, 318)
const ART := "res://assets_bossmaker/ui/author/"

## 中身をもらう関数: (挑戦状の id の並び。2つ以上なら、その全部を倒した人) -> RBMRecordBoard の data の形
var source: Callable
var entry: Dictionary = {}
## 「15通ぜんぶ」を出しているか
var whole_box := false
var board: RecordBoard
var _paper: TextureRect
var _tabs: Array[Button] = []

func _init() -> void:
	name = "AuthorLedger"
	size = SIZE * K
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shadow := ColorRect.new()
	shadow.position = Vector2(5, 6) * K
	shadow.size = SIZE * K
	shadow.color = Color(0, 0, 0, 0.45)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.show_behind_parent = true
	add_child(shadow)
	_paper = TextureRect.new()
	_paper.texture = load(ART + "paper.png")
	_paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paper.size = SIZE * K
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.show_behind_parent = true
	add_child(_paper)
	for i in 2:
		var b := Button.new()
		b.name = "LedgerOne" if i == 0 else "LedgerAll"
		b.toggle_mode = true
		RBMDesktop.style_seg(b, Color("7a5a24"), RBMDesktop.SIZE_SMALL, 10.0)
		b.pressed.connect(_choose.bind(i == 1))
		add_child(b)
		_tabs.append(b)
	board = RecordBoard.new()
	board.name = "LedgerBoard"
	board.colors = {"ink": Color("2c2118"), "muted": Color("625338"), "rule": Color("d8c69c"), "mine": Color("fff3c4"), "mine_edge": Color("c99526"), "accent": Color("7a5a24"), "cell": Color("eadbb4")}
	board.position = Vector2(16, 62) * K
	add_child(board)

func show_entry(e: Dictionary) -> void:
	entry = e
	_paper.modulate = RBMAuthorLetter.FRONT_PAPER if str(e.get("side", "back")) == "front" else Color.WHITE
	_refresh()

func _choose(all: bool) -> void:
	whole_box = all
	_refresh()

## 今出している名簿の挑戦状の id。
func shown_ids() -> Array:
	return RBMAuthorChallenges.box(str(entry.box)).get("ids", []) if whole_box and not str(entry.box).is_empty() else [str(entry.id)]

## 新しい名簿が届いた時に、今の面を書き直す。
func refresh() -> void:
	if visible and not entry.is_empty():
		_refresh()

func _refresh() -> void:
	var front := str(entry.get("side", "back")) == "front"
	var x := 16.0
	for i in 2:
		var b := _tabs[i]
		b.text = tr("この挑戦状") if i == 0 else (tr("表の十五通すべて") if front else tr("裏の十五通すべて"))
		b.set_pressed_no_signal(whole_box == (i == 1))
		RBMDesktop.seg_font(b)
		b.position = Vector2(x, 40) * K
		b.size = Vector2(ceilf(RBMDesktop.text_size(b).x / K) + 4, 17) * K
		x += b.size.x / K - 1
	# 倒した挑戦状なのに自分の行が無いのは、まだ届いていない時だけ
	var beaten := not whole_box and bool(entry.get("cleared", false))
	board.no_mine_text = tr("あなたの記録は まだ届いていません") if beaten else (tr("すべて倒すと ここにあなたの記録がのります") if whole_box else "")
	board.setup(source.call(shown_ids()) if source.is_valid() else {"state": "failed"}, 220, 8, true)
	queue_redraw()

func _draw() -> void:
	if entry.is_empty():
		return
	var ink := Color("2c2118")
	RBMDesktop.draw_text(self, 16, 11, tr("名簿"), 24, ink, true)
	var x := 24.0 + RBMDesktop.text_width(tr("名簿"), true) * 2.0
	var front := str(entry.get("side", "back")) == "front"
	RBMDesktop.draw_text(self, x, 11, tr("倒した人だけが名前を残せます"), 10, Color("6f5426"))
	var shown: String = (tr("表の挑戦状") if front else tr("裏の挑戦状")) if whole_box else str(entry.name)
	RBMDesktop.draw_text(self, x, 23, RBMDesktop.fit_text(shown, 236.0 - x, 12), 12, ink, true)
