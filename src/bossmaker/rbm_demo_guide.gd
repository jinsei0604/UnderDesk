class_name RBMDemoGuide
extends Control

## ガイド（2026-10-28 体験版のガイドとして作り、2026-12-08 から製品版にも置く。クラス名は前のまま）。ホーム・ボス作成・挑戦の
## 上の帯の「ガイド」を押した時だけ開く（2026-12-30 ユーザー決定: 初めての起動でも自分からは開かない）。
## 2026-12-30: 本物の本の形に作り直した（ユーザーが動画で決めた）。下から出て表紙がめくれて開き、もくじから各ページへ飛べる。
## 見出しの札は本の上。1ページ＝見開きで、左右に見出し・文・本物の画面の切り抜きを上から順に並べる。
## 中身は RBMGuidePages、本の部品は RBMGuideBook、動きは RBMGuideBookFx（出さない環境＝自動テストではすぐ切り替わる）。

signal closed

const Book := preload("res://src/bossmaker/desktop/rbm_guide_book.gd")
const IMAGE_DIR := "res://assets_bossmaker/ui/guide_book/"
## 見開きの紙と、左右のページの中身の範囲（もくじは、右も左と同じ高さから始める）。
const BOOK := Rect2((Book.CX - Book.PW) * 2.0, Book.PT * 2.0, Book.PW * 4.0, Book.PH * 2.0)
const LEFT_AREA := Rect2(144, 160, 464, 460)
const RIGHT_AREA := Rect2(672, 104, 464, 516)
const HEAD_COLORS := {"red": Color("c23a2e"), "blue": Color("2f6ea5"), "green": Color("3f7d3d"), "purple": Color("79569a"), "ink": Color("2b2430")}
const TEXT_COLOR := Color("2b2430")
## 段と段のすきま（見出しの下・文の下・絵の下）。1ページに入らない時は、文と絵の下を TIGHTER ずつ詰める。
const GAP_HEAD := 4.0
const GAP_TEXT := 12.0
const GAP_PIC := 14.0
const TIGHTER := 5.0
## 見出しの前のすきま（ページの一番上の見出しには付けない）。
const GAP_BEFORE_HEAD := 10.0

## 今の版（体験版／製品版）のページ（0 = もくじ）。
static func pages() -> Array:
	return RBMGuidePages.DEMO if RBMEdition.is_demo() else RBMGuidePages.PRODUCT

## 部（本の上の見出しの札）: [id, 名前]
static func sections() -> Array:
	return RBMGuidePages.DEMO_SECTIONS if RBMEdition.is_demo() else RBMGuidePages.PRODUCT_SECTIONS

var _page := 0
var _dim: Control
var _cover: RBMGuideBook.Cover
var _spread: RBMGuideBook.Spread
var _prev: Button
var _next: Button
var _close: Button
## 見出しの札（id → Button）と、作った時の部（[id, 名前]。版は起動中に変わらないが、テストで版を切り替えても崩れないように持っておく）
var _section_buttons := {}
var _sections: Array = []
var _fx: RBMGuideBookFx
## ページの文と絵の下を詰める分（_fill が決める）
var _squeeze := 0.0

## 絵のファイル（今の言語のもの。無ければ日本語のもの）。
static func image_path(picture: String, locale: String) -> String:
	var lang := "ja" if locale.begins_with("ja") else ("zh" if locale.begins_with("zh") and ResourceLoader.exists(IMAGE_DIR + picture + "_zh.png") else "en")
	var path := IMAGE_DIR + picture + "_" + lang + ".png"
	return path if ResourceLoader.exists(path) else IMAGE_DIR + picture + "_ja.png"

func _ready() -> void:
	name = "DemoGuide"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_meta("world_skip", true)
	set_meta("desktop_skip", true)  # 自分で見た目を持つ。ボス作成の画面の置き換え（RBMDesktopCreator.walk）に入られると、2回目から字の色が変わる
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	theme = RBMDesktop.build_paper_theme()
	_dim = RBMGuideBook.Dim.new()
	_dim.name = "DemoGuideDim"
	add_child(_dim)
	_cover = RBMGuideBook.Cover.new()
	_cover.name = "DemoGuidePanel"
	add_child(_cover)
	_sections = sections()
	for s in _sections:
		var id := str(s[0])
		var b := RBMGuideBook.Sticker.new()
		b.name = "DemoGuideSection_%s" % id
		b.color = Book.TAB[id]
		b.pressed.connect(func(): turn_to(first_page_of(id)))
		add_child(b)
		_section_buttons[id] = b
	_prev = _button("DemoGuidePrevButton", Rect2(112, 662, 148, 46), "sub", func(): turn_to(_page - 1), "L")
	_close = _button("DemoGuideCloseButton", Rect2(560, 662, 160, 46), "main", close_guide)
	_next = _button("DemoGuideNextButton", Rect2(1020, 662, 148, 46), "sub", func(): turn_to(_page + 1), "R")
	refresh_locale()

func _button(node_name: String, rect: Rect2, kind: String, on_pressed: Callable, arrow: String = "") -> Button:
	var b := Button.new()
	if arrow != "":
		b.icon = RBMDesktop.icon_texture(arrow, RBMDesktop.INK)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if arrow == "L" else HORIZONTAL_ALIGNMENT_RIGHT
		RBMDesktop.icon_beside_text(b)
	b.name = node_name
	RBMDesktop.style_button(b, kind)
	b.position = rect.position
	b.size = rect.size
	b.focus_mode = Control.FOCUS_ALL
	b.set_meta("rbm_audio_bound", true)  # 音は紙をめくる音・本を置く音だけ（押した音を重ねない）
	b.pressed.connect(on_pressed)
	add_child(b)
	return b

## その部の最初のページの番号。
static func first_page_of(section_id: String) -> int:
	var list := pages()
	for i in range(list.size()):
		if str(list[i].get("section", "")) == section_id:
			return i
	return 0

## そのページ（image の名前で指す）が今の版のページの何番目か。無ければ -1。
static func page_index_of(image_key: String) -> int:
	var list := pages()
	for i in range(list.size()):
		if str(list[i]["image"]) == image_key:
			return i
	return -1

## ホームの言語の切り替えの後に RBMGameRoot が呼ぶ。固定の文字も、開いているページも今の言語で出し直す（2026-11-05）。
func refresh_locale() -> void:
	if not is_instance_valid(_next):
		return
	_prev.text = tr("前へ")
	_next.text = tr("次へ", "page")
	_close.text = tr("とじる")
	var x := 70.0
	for s in _sections:
		var b: RBMGuideBook.Sticker = _section_buttons[str(s[0])]
		b.words = Book.say(str(s[1]))
		b.at = Vector2(x, 20)
		b.fit()
		x += b.size.x / 2.0 + 8.0
	_show_page(_page)

# =============================================================================
# 開く・閉じる・めくる
# =============================================================================

## 表紙から開く（もくじ）。
func open_guide() -> void:
	open_at(0)

## ボス作成の各画面の「ガイド」（2026-12-09）: その画面のページを開く（前へ・次へで他のページも見られる）。
## 今の版に無いページなら、ボスの作り方の部の最初のページ。
func open_guide_at(image_key: String) -> void:
	var index := page_index_of(image_key)
	open_at(index if index >= 0 else first_page_of("make"))

func open_at(index: int) -> void:
	_finish_fx()
	_show_page(index)
	if visible:
		return
	visible = true
	if not RBMDeskFx.enabled():
		_next.grab_focus()
		return
	_show_parts(false)
	_fx = RBMGuideBookFx.book(true, null, func(_i): return _snap(_page), _dim, _page, pages().size() - 1)
	_fx.finished.connect(_on_opened)
	_fx.start(self)

func _on_opened() -> void:
	_fx = null
	_show_parts(true)
	var wait := 0.0
	for id in _section_buttons:
		(_section_buttons[id] as RBMGuideBook.Sticker).pop(wait)
		wait += 4.0
	_next.grab_focus()

## 閉じる。at_once = 動きを出さずにすぐ閉じる（ガイドの下に確認の窓を出す時）。
func close_guide(at_once := false) -> void:
	if not visible or (_is_closing() and not at_once):
		return
	_finish_fx()
	if at_once or not RBMDeskFx.enabled():
		_on_closed()
		return
	# 開いている見開きを、そのまま写しに使う（もう一度作らない。次に開く時に作り直す）
	_fx = RBMGuideBookFx.book(false, _snap(_page, _spread), Callable(), _dim, _page, pages().size() - 1)
	_fx.finished.connect(_on_closed)
	_fx.start(self)
	_show_parts(false)

func _is_closing() -> bool:
	return is_instance_valid(_fx) and _fx.kind == "close"

func _on_closed() -> void:
	_fx = null
	if not visible:
		return
	visible = false
	_show_parts(true)
	closed.emit()

func _show_parts(on: bool) -> void:
	for part in [_cover, _spread, _prev, _next, _close] + _section_buttons.values():
		if is_instance_valid(part):
			(part as Control).visible = on

func _finish_fx() -> void:
	if is_instance_valid(_fx):
		_fx.stop()
	_fx = null

func current_page() -> int:
	return _page

## 紙をめくってそのページへ（遠いページへ飛ぶ時は紙が3枚めくれる）。めくっている途中なら、その紙はすぐ着く。
func turn_to(index: int) -> void:
	var to := clampi(index, 0, pages().size() - 1)
	if to == _page:
		return
	_finish_fx()
	var focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var shown := focus != null and focus.has_focus(true)
	if visible and RBMDeskFx.enabled():
		var from := _page
		var sheets := 1 if absi(to - from) == 1 else 3
		# めくる前の見開きは、そのまま写しに使う。残りは1コマに1枚ずつ作る
		var shots: Array = [_snap(from, _spread)]
		shots.resize(sheets + 1)
		_show_page(to)
		_fx = RBMGuideBookFx.turn(shots, func(i): return _snap(roundi(lerpf(from, to, float(i) / sheets))), to < from)
		_fx.start(self)
	else:
		_show_page(to)
	# もくじの行を押した時は、選んでいた行が無くなる
	if focus is RBMGuideBook.IndexRow and is_ancestor_of(_next):
		(_next if not _next.disabled else _prev).grab_focus(not shown)

## 見開き1つだけの写し（めくる紙の表と裏・開く本の中に使う）。shown = 今出ている見開き（あれば作らずに移して使う）。
func _snap(index: int, shown: RBMGuideBook.Spread = null) -> SubViewport:
	var view := SubViewport.new()
	view.name = "GuidePageShot"
	view.size = Vector2i(get_viewport().get_texture().get_size())
	view.size_2d_override = Vector2i(1280, 720)
	view.size_2d_override_stretch = true
	view.disable_3d = true
	view.transparent_bg = true
	view.gui_disable_input = true
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var paper := Control.new()
	paper.size = Vector2(1280, 720)
	paper.theme = theme
	view.add_child(paper)
	add_child(view)
	if shown != null:
		_spread = null
		shown.reparent(paper, false)
		shown.visible = true
	else:
		paper.add_child(_make_spread(index))
	return view

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_guide()

# =============================================================================
# ページの中身
# =============================================================================

func _show_page(index: int) -> void:
	var list := pages()
	_page = clampi(index, 0, list.size() - 1)
	if is_instance_valid(_spread):
		remove_child(_spread)
		_spread.queue_free()
	_spread = _make_spread(_page)
	add_child(_spread)
	move_child(_spread, _cover.get_index() + 1)
	_cover.spread = _page
	_cover.last = list.size() - 1
	_cover.queue_redraw()
	_prev.disabled = _page == 0
	_next.disabled = _page == list.size() - 1
	for id in _section_buttons:
		# 今の部の札は紙の手前、ほかは紙の後ろから出ている
		var b: RBMGuideBook.Sticker = _section_buttons[id]
		b.current = str(id) == str(list[_page].get("section", ""))
		move_child(b, _cover.get_index() + 1)
	for id in _section_buttons:
		if (_section_buttons[id] as RBMGuideBook.Sticker).current:
			move_child(_section_buttons[id], _spread.get_index() + 1)

## 見開き1つ（紙・題・中身・頁の番号）。
func _make_spread(index: int) -> RBMGuideBook.Spread:
	var page: Dictionary = pages()[index]
	var spread := RBMGuideBook.Spread.new()
	spread.index = index
	spread.color = Book.TAB[str(page["section"])]
	spread.title = Book.say(str(page["title"]))
	spread.left = Control.new()
	spread.left.name = "DemoGuideLeft"
	spread.right = Control.new()
	spread.right.name = "DemoGuideRight"
	for pair in [[spread.left, LEFT_AREA], [spread.right, RIGHT_AREA]]:
		var area := pair[0] as Control
		area.position = (pair[1] as Rect2).position
		area.size = (pair[1] as Rect2).size
		area.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spread.add_child(area)
	if page.has("index_left"):
		spread.right.position.y = LEFT_AREA.position.y
		spread.right.size.y = LEFT_AREA.size.y
		spread.plate_at = page["plate_at"]
		_fill_index(spread.left, page["index_left"])
		_fill_index(spread.right, page["index_right"])
	else:
		_fill(spread.left, page["left"])
		_fill(spread.right, page["right"])
	return spread

## もくじの片側。groups = [{"head": 見出し, "tab": 部の色, "icon": 絵, "two": 2列に並べるか, "rows": [[言葉, 開くページ, 右の頁か], …]}, …]
func _fill_index(area: Control, groups: Array) -> void:
	var y := 0.0
	for g in groups:
		var rows: Array = g["rows"]
		var color: Color = Book.TAB[g["tab"]]
		var two: bool = g.get("two", false)
		var head := RBMGuideBook.Head.new()
		head.name = "GuideIndexHead_%s" % g["tab"]
		head.words = Book.say(str(g["head"]))
		head.color = color
		head.icon = str(g.get("icon", ""))
		head.position = Vector2(0, y)
		head.size = Vector2(area.size.x, 40)
		area.add_child(head)
		var many := rows.size() > 7
		y += 42.0 if two else (50.0 if many else 54.0)
		var step := 29.0 if two or many else 38.0
		for i in rows.size():
			var to := page_index_of(str(rows[i][1]))
			var row := RBMGuideBook.IndexRow.new()
			row.name = "GuideIndex_%s_%d" % [g["tab"], i]
			row.words = Book.say(str(rows[i][0]))
			row.number = Book.page_number(to, rows[i].size() > 2)
			row.color = color
			row.dots = not two
			row.position = Vector2((i % 2) * 240.0 if two else 0.0, y)
			row.size = Vector2(224.0 if two else area.size.x, step)
			row.pressed.connect(turn_to.bind(to))
			area.add_child(row)
			if not two or i % 2 == 1:
				y += step
		y += 6.0 if many else 14.0

## 左右のページの中身を上から並べる。入らない時は、まず段と段のすきまを詰め、それでも入らなければ文だけ1段小さい字にする。
func _fill(area: Control, blocks: Array) -> void:
	var size_px := RBMDesktop.SIZE
	_squeeze = 0.0
	if _height_of(blocks, area.size.x, size_px) > area.size.y - 14.0:
		_squeeze = TIGHTER
	if _height_of(blocks, area.size.x, size_px) > area.size.y:
		size_px = RBMDesktop.SIZE_SMALL
	var y := 0.0
	var n := 0
	for block in blocks:
		n += 1
		if block.has("h"):
			if n > 1:
				y += GAP_BEFORE_HEAD
			var l := Label.new()
			l.name = "DemoGuideHead%d" % n
			l.text = Book.say(str(block["h"]))
			RBMDesktop.style_label(l, HEAD_COLORS.get(str(block.get("c", "ink")), TEXT_COLOR), true)
			l.position = Vector2(0, y)
			l.size = Vector2(area.size.x, 32)
			area.add_child(l)
			y += 32.0 + GAP_HEAD
		elif block.has("t"):
			var l := Label.new()
			l.name = "DemoGuideText%d" % n
			l.text = wrapped(tr(str(block["t"])), area.size.x, size_px)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			RBMDesktop.style_label(l, TEXT_COLOR, false, size_px == RBMDesktop.SIZE_SMALL)
			l.add_theme_constant_override("line_spacing", _line_spacing(size_px))
			l.position = Vector2(0, y)
			l.custom_minimum_size.x = area.size.x
			area.add_child(l)
			var h := _text_height(l.text, area.size.x, size_px)
			l.size = Vector2(area.size.x, h)
			y += h + GAP_TEXT - _squeeze
		elif block.has("p"):
			var h := 0.0
			var x := 0.0
			for picture in block["p"]:
				var pic := _Picture.new()
				pic.name = "DemoGuidePicture_%s" % str(picture)
				pic.texture = load(image_path(str(picture), TranslationServer.get_locale()))
				pic.size = pic.texture.get_size()
				pic.position = Vector2(x, y)
				area.add_child(pic)
				x += pic.size.x + 16.0
				h = maxf(h, pic.size.y)
			y += h + GAP_PIC - _squeeze
		else:
			var art := Drawing.new(str(block["d"]))
			art.name = "DemoGuideDrawing_%s" % str(block["d"])
			art.position = Vector2(0, y)
			area.add_child(art)
			y += art.size.y + GAP_PIC - _squeeze
	area.set_meta("used_height", maxf(0.0, y - GAP_TEXT + _squeeze))

## 並べた時の高さ（字の大きさを決めるのに使う）。
func _height_of(blocks: Array, width: float, size_px: int) -> float:
	var y := 0.0
	for block in blocks:
		if block.has("h"):
			y += 32.0 + GAP_HEAD + (GAP_BEFORE_HEAD if y > 0.0 else 0.0)
		elif block.has("t"):
			y += _text_height(wrapped(tr(str(block["t"])), width, size_px), width, size_px) + GAP_TEXT - _squeeze
		elif block.has("p"):
			var h := 0.0
			for picture in block["p"]:
				var t := load(image_path(str(picture), TranslationServer.get_locale())) as Texture2D
				h = maxf(h, t.get_height() if t != null else 0)
			y += h + GAP_PIC - _squeeze
		else:
			y += Drawing.size_of(str(block["d"])).y + GAP_PIC - _squeeze
	return y - GAP_TEXT + _squeeze

## 日本語の文を、言葉の途中で切らないように改行を入れて返す（英語は単語で折り返すので、そのまま）。
## 切ってよい所は、「、」「。」などの後と、ひらがなから漢字・カタカナ・英数字・かぎかっこへ変わる所（「使い方」の「方」の前は除く）。
static func wrapped(text: String, width: float, size_px: int) -> String:
	var japanese := false
	for i in range(text.length()):
		if _char_kind(text[i]) == "hira":
			japanese = true
			break
	if not japanese:
		return text
	var font := RBMDesktop.font_regular() if size_px == RBMDesktop.SIZE else RBMDesktop.font_small()
	var out := ""
	var line := ""
	var part := ""
	for i in range(text.length() + 1):
		if i == text.length() or (i > 0 and _can_break(text, i)):
			if line != "" and font.get_string_size(line + part, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > width:
				out += line + "\n"
				line = ""
			line += part
			part = ""
		if i < text.length():
			part += text[i]
	return out + line

static func _can_break(text: String, i: int) -> bool:
	var before := text[i - 1]
	var after := text[i]
	if after in "、。」）・！？ー%" or before in "「（":
		return false
	if before in "、。」！？・":
		return true
	return _char_kind(before) == "hira" and _char_kind(after) != "hira" and not after in "方替以"

static func _char_kind(c: String) -> String:
	var code := c.unicode_at(0)
	return "hira" if code >= 0x3041 and code <= 0x3096 else "other"

static func _line_spacing(size_px: int) -> int:
	return 8 if size_px == RBMDesktop.SIZE else 6

static func _text_height(text: String, width: float, size_px: int) -> float:
	var font := RBMDesktop.font_regular() if size_px == RBMDesktop.SIZE else RBMDesktop.font_small()
	var one := font.get_height(size_px)
	if text.contains("\n"):  # wrapped() が改行を入れた日本語。入れた行がそのまま行になる
		var lines := 0
		for line in text.split("\n"):
			lines += maxi(1, ceili(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x / width))
		return lines * one + (lines - 1) * _line_spacing(size_px)
	var size := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, size_px, -1,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
	var rows := maxi(1, roundi(size.y / one))
	return rows * one + (rows - 1) * _line_spacing(size_px)

# =============================================================================
# 描く部品
# =============================================================================

## 本に貼った絵（本物の画面の切り抜き。同じ大きさ・細い枠）。
class _Picture:
	extends TextureRect
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), Color("bfb08c"), false, 2.0)

## その場で描く絵: actions（通常行動と使用率）・turns（ターンのマス）・change（覚醒の前と後）・seals（属性のシール）・play（挑戦するボタン）。
class Drawing:
	extends Control
	const SIZES := {"actions": Vector2(464, 144), "turns": Vector2(452, 72), "change": Vector2(452, 140), "seals": Vector2(452, 60), "play": Vector2(452, 60)}
	var kind := ""
	static func size_of(p_kind: String) -> Vector2:
		return SIZES.get(p_kind, Vector2(452, 60))
	func _init(p_kind: String) -> void:
		kind = p_kind
		size = size_of(kind)
		custom_minimum_size = size
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if kind == "actions":
			var more := 4.0 * RBMDesktop.small_lift()  # 中国語の小さい字は背が高く、同じ並べ方だと2行がくっつく
			for row in [["かみつき", "攻撃 / 単体", "fang", ""], ["ほのおのいき", "攻撃 / 全体", "", "炎"]]:
				var chip := RBMDesktopBoard.Chip.new()
				chip.icon = row[2]
				chip.element = row[3]
				chip.position = Vector2(16, 16 + 66 * (get_child_count() / 3))
				chip.custom_minimum_size = Vector2(300, 48 + more * 1.5)
				chip.size = chip.custom_minimum_size
				add_child(chip)
				for word in [[row[0], true, 1.0, 30.0, Color("fff6dc")], [row[1], false, 25.0 + more, 24.0, Color("b9bec8")]]:
					var l := Label.new()
					RBMDesktop.style_label(l, word[4], bool(word[1]), not bool(word[1]))
					l.position = chip.position + Vector2(62, float(word[2]))
					l.size = Vector2(232, float(word[3]))
					l.text = tr(str(word[0]))
					l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
					add_child(l)
		elif kind == "play":
			var b := Button.new()
			RBMDesktop.style_button(b, "red")
			b.text = tr("このカセットで挑戦する")
			b.icon = RBMDesktop.icon_texture("R", Color.WHITE)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			b.size = Vector2(452, 56)
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.focus_mode = Control.FOCUS_NONE
			add_child(b)
	## 部品の大きさ（Chip は作った時の最小の高さが 60 なので、木に入ってから試作の高さに直す）
	func _ready() -> void:
		for c in get_children():
			if c is RBMDesktopBoard.Chip:
				(c as Control).size = Vector2(300, 48)
	func _draw() -> void:
		match kind:
			"actions":
				RBMDesktop.rect(self, 0, 0, 232, 72, Color("2f7a4a"))
				var rng := RandomNumberGenerator.new()
				rng.seed = 5
				for i in range(160):
					RBMDesktop.rect(self, rng.randi_range(0, 229), rng.randi_range(0, 71), 2, 1, Color("2b7044") if i % 2 == 0 else Color("358351"))
				RBMDesktop.draw_dots(self, 216 - RBMDesktop.dots_width("60%", 2), 13, "60%", Color("ffe38a"), 2)
				RBMDesktop.draw_dots(self, 216 - RBMDesktop.dots_width("40%", 2), 46, "40%", Color("ffe38a"), 2)
			"turns":
				for i in range(6):
					var x := i * 38.0
					RBMDesktop.rect(self, x, 0, 36, 36, Color("c23a2e") if i == 2 else Color("ebe1c8"))
					RBMDesktop.outline_rect(self, x, 0, 36, 36, TEXT_COLOR if i == 2 else Color("c9bb98"))
					var s := str(i + 1)
					RBMDesktop.draw_dots(self, x + 18 - RBMDesktop.dots_width(s, 2) / 2.0, 6, s, Color.WHITE if i == 2 else Color("7c7262"), 2)
					if i == 2:
						RBMDesktop.draw_icon(self, "star", x + 14, 24, Color("ffd76a"))
			"seals":
				var x := 0.0
				for element in ["炎", "氷", "雷", "風", "無"]:
					RBMDesktop.element_seal(self, x, 1, element, element == "氷")
					x += 34.0
			"change":
				draw_rect(Rect2(Vector2.ZERO, size), Color("17101f"))
				var inner := Rect2(Vector2.ZERO, size).grow(-4)
				var bg := RBMCassette._load(RBMCassette.BG_DIR + "dragon/background.png")
				if bg != null:
					draw_texture_rect_region(bg, inner, Rect2(180, 110, inner.size.x / 2.0, inner.size.y / 2.0))
				for pair in [["boss_dragon", 108.0], ["boss_dragon_aw", 336.0]]:
					var sprite := RBMCassette._load(RBMCassette.CART_DIR + "boss/%s.png" % pair[0])
					if sprite == null:
						continue
					var sz := sprite.get_size() * 2.0
					var at := Vector2(roundf(float(pair[1]) - sz.x / 2.0), inner.end.y - sz.y)
					var shown := Rect2(at, sz).intersection(inner)
					draw_texture_rect_region(sprite, shown, Rect2((shown.position - at) / 2.0, shown.size / 2.0))
				RBMDesktop.draw_icon(self, "R", 110, 27, Color("ffe38a"), 2)
