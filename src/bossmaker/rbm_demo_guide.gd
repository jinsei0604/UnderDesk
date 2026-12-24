class_name RBMDemoGuide
extends Control

## ガイド（2026-10-28 体験版のガイドとして作り、2026-12-08 から製品版にも置く。クラス名は前のまま）。ホーム・ボス作成・挑戦の
## 上の帯の「ガイド」と、体験版の初めての起動の歓迎画面（RBMDemoWelcome）の「はじめる」の後に出す。
## 2026-12-22: 見た目を「パソコンとカセットの世界」の試作 19（開いた本）に作り直した。1ページ＝見開きで、左右に見出し・文・
## 本物の画面の切り抜きを上から順に並べる。中身は RBMGuidePages。本の右の端の見出し札で、その部の最初のページへ飛べる。

signal closed

## 初めての起動で一度だけ自動で出したかを覚えるファイル（体験版の置き場の中）。
const SEEN_FILE := "demo_guide_seen.json"
const IMAGE_DIR := "res://assets_bossmaker/ui/guide_book/"
## 本の大きさ（試作の x60 y30 w520 h284 の2倍）と、左右のページの中身の範囲。
const BOOK := Rect2(120, 60, 1040, 568)
const LEFT_AREA := Rect2(148, 126, 464, 490)
const RIGHT_AREA := Rect2(672, 82, 464, 534)
const BAND := Rect2(120, 60, 518, 48)
const PAGE_COLOR := Color("fbf6e8")
const SPINE_COLOR := Color("d6cbb0")
const BAND_COLOR := Color("4f8f4f")
const HEAD_COLORS := {"red": Color("c23a2e"), "blue": Color("2f6ea5"), "green": Color("3f7d3d"), "purple": Color("79569a"), "ink": Color("2b2430")}
const TEXT_COLOR := Color("2b2430")
## 段と段のすきま（見出しの下・文の下・絵の下）。
const GAP_HEAD := 4.0
const GAP_TEXT := 12.0
const GAP_PIC := 14.0
## 見出しの前のすきま（ページの一番上の見出しには付けない）。
const GAP_BEFORE_HEAD := 10.0

## 部（本の右の端の見出し札。押すとその部の最初のページへ）: [id, 名前]
const DEMO_SECTIONS := [["play", "遊び方"], ["make", "ボスの作り方"], ["trial", "体験版でできること"]]
const PRODUCT_SECTIONS := [["play", "遊び方"], ["make", "SIMPLE の作り方"], ["hard", "HARDCORE の作り方"], ["online", "オンライン"]]

## 今の版（体験版／製品版）のページ。
static func pages() -> Array:
	return RBMGuidePages.DEMO if RBMEdition.is_demo() else RBMGuidePages.PRODUCT

static func sections() -> Array:
	return DEMO_SECTIONS if RBMEdition.is_demo() else PRODUCT_SECTIONS

var _page := 0
var _book: Control
var _title: Label
var _left: Control
var _right: Control
var _page_label: Label
var _prev: Button
var _next: Button
var _caption: Label
var _close: Button
## 見出し札（id → Button）と、作った時の部（[id, 名前]。版は起動中に変わらないが、テストで版を切り替えても崩れないように持っておく）
var _section_buttons := {}
var _sections: Array = []

## 帯の右の小さな文字（体験版は「体験版ガイド」、製品版は「ガイド」）。
static func caption_text() -> String:
	return TranslationServer.translate("体験版ガイド") if RBMEdition.is_demo() else TranslationServer.translate("ガイド")

static func seen_path() -> String:
	return RBMEdition.data_root() + "/" + SEEN_FILE

static func was_seen() -> bool:
	return FileAccess.file_exists(seen_path())

static func mark_seen() -> void:
	DirAccess.make_dir_recursive_absolute(RBMEdition.data_root())
	RBMLocalStageRepository._atomic_write(seen_path(), JSON.stringify({"seen": true}))

## 絵のファイル（今の言語のもの。無ければ日本語のもの）。
static func image_path(picture: String, locale: String) -> String:
	var lang := "en" if locale.begins_with("en") else "ja"
	var path := IMAGE_DIR + picture + "_" + lang + ".png"
	return path if ResourceLoader.exists(path) else IMAGE_DIR + picture + "_ja.png"

func _ready() -> void:
	name = "DemoGuide"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_meta("world_skip", true)
	set_meta("desktop_skip", true)  # 自分で見た目を持つ。ボス作成の画面の置き換え（RBMDesktopCreator.walk）に入られると、2回目から題が黒い字になる
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	theme = RBMDesktop.build_paper_theme()
	var dim := _Dim.new()
	dim.name = "DemoGuideDim"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_book = _Book.new()
	_book.name = "DemoGuidePanel"
	_book.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_book)
	# 見出し札は本の下に差し込まれて見えるように、本より後ろに置く
	_sections = sections()
	for s in _sections:
		var id := str(s[0])
		var b := _SectionTab.new()
		b.name = "DemoGuideSection_%s" % id
		b.pressed.connect(func(): _show_page(first_page_of(id)))
		add_child(b)
		move_child(b, _book.get_index())
		_section_buttons[id] = b
	_title = Label.new()
	_title.name = "DemoGuideTitle"
	RBMDesktop.style_label(_title, Color.WHITE, true)
	_title.position = BAND.position + Vector2(28, 0)
	_title.size = Vector2(370, BAND.size.y)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_title)
	_caption = _small("DemoGuideCaption")
	_page_label = _small("DemoGuidePage")
	_left = Control.new()
	_left.name = "DemoGuideLeft"
	_right = Control.new()
	_right.name = "DemoGuideRight"
	for pair in [[_left, LEFT_AREA], [_right, RIGHT_AREA]]:
		var c := pair[0] as Control
		c.position = (pair[1] as Rect2).position
		c.size = (pair[1] as Rect2).size
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_page_label.text = "0"
	_prev = _button("DemoGuidePrevButton", Rect2(148, 644, 132, 48), "sub", func(): _show_page(_page - 1), "L")
	_close = _button("DemoGuideCloseButton", Rect2(560, 644, 160, 48), "main", close_guide)
	_next = _button("DemoGuideNextButton", Rect2(1000, 644, 132, 48), "sub", func(): _show_page(_page + 1), "R")
	refresh_locale()

func _small(node_name: String) -> Label:
	var l := Label.new()
	l.name = node_name
	RBMDesktop.style_label(l, Color("d5ecd0"), false, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(l)
	return l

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
	_caption.text = caption_text()
	_prev.text = tr("前へ")
	_next.text = tr("次へ")
	_close.text = tr("とじる")
	var y := 96.0
	for s in _sections:
		var b: _SectionTab = _section_buttons[str(s[0])]
		b.set_words(tr(str(s[1])))
		b.position = Vector2(BOOK.end.x - 12, y)
		y += b.size.y + 8.0
	_show_page(_page)

func open_guide() -> void:
	_show_page(0)
	visible = true
	_next.grab_focus()

## ボス作成の各画面の「ガイド」（2026-12-09）: その画面のページを開く（前へ・次へで他のページも見られる）。
## 今の版に無いページなら、ボスの作り方の部の最初のページ。
func open_guide_at(image_key: String) -> void:
	var index := page_index_of(image_key)
	_show_page(index if index >= 0 else first_page_of("make"))
	visible = true
	_next.grab_focus()

func close_guide() -> void:
	visible = false
	mark_seen()
	closed.emit()

func current_page() -> int:
	return _page

func _show_page(index: int) -> void:
	var list := pages()
	_page = clampi(index, 0, list.size() - 1)
	var page: Dictionary = list[_page]
	_title.text = tr(str(page["title"]))
	_page_label.text = "%d/%d" % [_page + 1, list.size()]
	var pw := RBMDesktop.font_small().get_string_size(_page_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x
	var cw := RBMDesktop.font_small().get_string_size(_caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x
	_page_label.position = Vector2(BAND.end.x - 28 - pw, BAND.position.y)
	_page_label.size = Vector2(pw + 2, BAND.size.y)
	_caption.position = Vector2(_page_label.position.x - 10 - cw, BAND.position.y)
	_caption.size = Vector2(cw + 2, BAND.size.y)
	# 長い題の時は、題を切らずに「ガイド」の字のほうを引っこめる（ページの番号は残す）
	_caption.visible = _title.position.x + _title.get_minimum_size().x + 12.0 <= _caption.position.x
	_prev.disabled = _page == 0
	_next.disabled = _page == list.size() - 1
	for id in _section_buttons:
		(_section_buttons[id] as _SectionTab).current = str(id) == str(page.get("section", ""))
	_fill(_left, page["left"])
	_fill(_right, page["right"])

## 左右のページの中身を上から並べる。大きい字で入らない時（英語の長い文など）は、文だけ1段小さい字にする。
func _fill(area: Control, blocks: Array) -> void:
	for child in area.get_children():
		area.remove_child(child)
		child.queue_free()
	var size_px := RBMDesktop.SIZE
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
			l.text = tr(str(block["h"]))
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
			y += h + GAP_TEXT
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
			y += h + GAP_PIC
		else:
			var art := Drawing.new(str(block["d"]))
			art.name = "DemoGuideDrawing_%s" % str(block["d"])
			art.position = Vector2(0, y)
			area.add_child(art)
			y += art.size.y + GAP_PIC
	area.set_meta("used_height", maxf(0.0, y - GAP_TEXT))

## 並べた時の高さ（字の大きさを決めるのに使う）。
func _height_of(blocks: Array, width: float, size_px: int) -> float:
	var y := 0.0
	for block in blocks:
		if block.has("h"):
			y += 32.0 + GAP_HEAD + (GAP_BEFORE_HEAD if y > 0.0 else 0.0)
		elif block.has("t"):
			y += _text_height(wrapped(tr(str(block["t"])), width, size_px), width, size_px) + GAP_TEXT
		elif block.has("p"):
			var h := 0.0
			for picture in block["p"]:
				var t := load(image_path(str(picture), TranslationServer.get_locale())) as Texture2D
				h = maxf(h, t.get_height() if t != null else 0)
			y += h + GAP_PIC
		else:
			y += Drawing.size_of(str(block["d"])).y + GAP_PIC
	return y - GAP_TEXT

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

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_guide()

# =============================================================================
# 描く部品
# =============================================================================

## 本の後ろの暗くした画面（試作 19 の数字のまま。K=2）。見出し札は、これと本の間に入る。
class _Dim:
	extends Control
	func _draw() -> void:
		draw_rect(Rect2(0, 36, 1280, 684), Color(10 / 255.0, 22 / 255.0, 18 / 255.0, 0.62))
		draw_rect(Rect2(0, 644, 1280, 76), Color(10 / 255.0, 22 / 255.0, 18 / 255.0, 0.96))

## 開いた本。
class _Book:
	extends Control
	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		draw_rect(Rect2(BOOK.position + Vector2(10, 14), BOOK.size), Color(0, 0, 0, 0.4))
		draw_rect(BOOK, PAGE_COLOR)
		var mid := BOOK.position.x + BOOK.size.x / 2.0
		draw_rect(Rect2(mid - 2, BOOK.position.y, 4, BOOK.size.y), SPINE_COLOR)
		for i in range(1, 10):
			var c := Color(120 / 255.0, 100 / 255.0, 70 / 255.0, 0.16 - i * 0.016)
			draw_rect(Rect2(mid - 2 - i * 2, BOOK.position.y, 2, BOOK.size.y), c)
			draw_rect(Rect2(mid + i * 2, BOOK.position.y, 2, BOOK.size.y), c)
		draw_rect(BAND, BAND_COLOR)

## 本の右の端の見出し札（今の部は本と同じ紙の色、ほかは少し暗い）。
class _SectionTab:
	extends Button
	const W := 126.0
	var current := false:
		set(v):
			current = v
			_paper.queue_redraw()
			_recolor()
	## 札の紙。字の上に重ならないよう、自分の後ろに描く
	var _paper := Control.new()
	func _init() -> void:
		_paper.show_behind_parent = true
		_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_paper.draw.connect(_draw_paper)
		add_child(_paper)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		add_theme_font_override("font", RBMDesktop.font_small())
		add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
		add_theme_constant_override("line_spacing", 4)
		var box := StyleBoxEmpty.new()
		box.content_margin_left = 22
		box.content_margin_right = 2
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, box)
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		set_meta("desktop_styles", true)
		mouse_entered.connect(_paper.queue_redraw)
		mouse_exited.connect(_paper.queue_redraw)
		_recolor()
	func _recolor() -> void:
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			add_theme_color_override(key, TEXT_COLOR if current else Color("4c4436"))
	## 幅に入らない名前は、切れ目のよい所で2行にする（「HARDCORE の作り方」→「HARDCORE」「の作り方」）。
	func set_words(words: String) -> void:
		var font := RBMDesktop.font_small()
		var room := W - 24.0
		var lines := words
		if font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x > room:
			# 英語は単語ごとに詰める（長い名前は3行まで）
			lines = ""
			var line := ""
			for word in words.split(" "):
				var longer := word if line == "" else line + " " + word
				if line != "" and font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x > room:
					lines += line + "\n"
					longer = word
				line = longer
			lines += line
			for cut: String in [" の", "の", "で", " "]:
				var at := words.find(cut)
				if at <= 0:
					continue
				var second: int = at + (1 if cut == " の" or cut == " " else cut.length())
				var first := words.substr(0, second).strip_edges()
				var rest := words.substr(second).strip_edges()
				if font.get_string_size(first, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x <= room and font.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x <= room:
					lines = first + "\n" + rest
					break
		text = lines
		tooltip_text = words
		custom_minimum_size = Vector2(W, 44 + 22 * lines.count("\n"))
		size = custom_minimum_size
	func _draw_paper() -> void:
		var c := PAGE_COLOR if current else (Color("e4d9bd") if is_hovered() else Color("cfc3a4"))
		_paper.draw_rect(Rect2(6, 6, size.x - 6, size.y), Color(0, 0, 0, 0.35))
		_paper.draw_rect(Rect2(0, 0, size.x, size.y), c)
		_paper.draw_rect(Rect2(0, size.y - 2, size.x, 2), Color("a8997a"))
		if current:
			_paper.draw_rect(Rect2(size.x - 6, 0, 6, size.y - 2), BAND_COLOR)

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
			for row in [["かみつき", "攻撃 / 単体", "fang", ""], ["ほのおのいき", "攻撃 / 全体", "", "炎"]]:
				var chip := RBMDesktopBoard.Chip.new()
				chip.icon = row[2]
				chip.element = row[3]
				chip.position = Vector2(16, 16 + 66 * (get_child_count() / 3))
				chip.custom_minimum_size = Vector2(300, 48)
				chip.size = chip.custom_minimum_size
				add_child(chip)
				for word in [[row[0], true, 1.0, 30.0, Color("fff6dc")], [row[1], false, 25.0, 24.0, Color("b9bec8")]]:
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
