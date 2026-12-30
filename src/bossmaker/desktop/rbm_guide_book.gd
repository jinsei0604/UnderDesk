class_name RBMGuideBook
extends RefCounted
## ガイドの本（RBMDemoGuide）の部品: 布の表紙・紙の束・見開きの紙・見出しの札・もくじの行（2026-12-30 ユーザーが動画で決めた「本の形のガイド」。
## 試作は claude-mc/welcome_1230）。寸法は 640×360 のドット。絵は assets_bossmaker/ui/guide_book/book/、動きは RBMGuideBookFx。

const DIR := "res://assets_bossmaker/ui/guide_book/book/"
## 本の真ん中（のど）の x、頁の幅、頁の上の y、頁の高さ
const CX := 320.0
const PW := 264.0
const PT := 42.0
const PH := 280.0
const PAPER := Color("fbf6e8")
## 部の色（題・見出しの札）
const TAB := {"index": Color("b9791a"), "play": Color("c23a2e"), "make": Color("3f7d3d"), "hard": Color("33293a"), "trial": Color("2f6ea5")}

## 本の絵。描いた後も使えるように持っておく（どこも持っていない絵は、描いた直後に消えて白い四角になる）
static var _pics := {}
static func pic(name_of: String) -> Texture2D:
	if not _pics.has(name_of):
		_pics[name_of] = load(DIR + name_of + ".png")
	return _pics[name_of]

## ガイドの言葉（日本語をキーに訳す）。ほかの画面と同じ言葉で、本の中だけ訳が違う物は、翻訳の表の context「guide」。
static func say(words: String) -> String:
	var own := TranslationServer.translate(words, "guide")
	return own if own != words else TranslationServer.translate(words)

## 見開きの番号（もくじ = 0）から、紙に書く頁の番号（見開き1つで2頁。もくじの次の頁が 2）
static func page_number(spread: int, right := false) -> int:
	return spread * 2 + (1 if right else 0)

## 左右の紙の束（読んだ分だけ左が厚くなる）。1枚ずつずらして重ねる
static func draw_stack(c: CanvasItem, spread: int, last: int, right: bool) -> void:
	var read := roundi(5.0 * spread / maxf(1.0, last))
	for i in range(6 - read if right else 1 + read, 0, -1):
		var x := CX + i if right else CX - PW - i
		c.draw_texture_rect(pic("sheet_%s_%s" % ["a" if i % 2 == 0 else "b", "r" if right else "l"]), Rect2(x * 2.0, (PT + ceilf(i * 0.5)) * 2.0, PW * 2.0, PH * 2.0), false)

## 本の後ろの暗くした画面
class Dim:
	extends Control
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		draw_rect(Rect2(0, 36, 1280, 684), Color(8 / 255.0, 18 / 255.0, 15 / 255.0, 0.86))

## 布の表紙と、左右の紙の束
class Cover:
	extends Control
	var spread := 0
	var last := 1
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_texture_rect(RBMGuideBook.pic("cover_open"), Rect2(0, 0, 1280, 720), false)
		RBMGuideBook.draw_stack(self, spread, last, false)
		RBMGuideBook.draw_stack(self, spread, last, true)

## 見開きの紙と、題・飾りの線・頁の番号（中身は子の左右の枠）
class Spread:
	extends Control
	var index := 0
	var title := ""
	var color := Color.RED
	## もくじの下に置く HAMAL の印と飾り文字の、真ん中の x と上の y（もくじのほかは置かない）
	var plate_at := Vector2.ZERO
	var left: Control
	var right: Control
	func _init() -> void:
		name = "DemoGuideSpread"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		draw_texture_rect(RBMGuideBook.pic("page_l"), Rect2((CX - PW) * 2, PT * 2, PW * 2, PH * 2), false)
		draw_texture_rect(RBMGuideBook.pic("page_r"), Rect2(CX * 2, PT * 2, PW * 2, PH * 2), false)
		# 題（左の頁の上の真ん中）と飾りの線
		var mid := 188.0
		RBMDesktop.draw_text(self, mid - RBMDesktop.font_at(24, true).get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x / 4.0, 52, title, 12, color, true)
		RBMDesktop.rect(self, 72, 70, 232, 1, color)
		RBMDesktop.rect(self, 72, 72, 232, 1, Color(color, 0.35))
		for i in 4:
			RBMDesktop.rect(self, mid - 3 + i, 71 - i, 7 - i * 2, 1 + i * 2, color)
		RBMDesktop.rect(self, mid, 70, 1, 3, PAPER)
		if plate_at != Vector2.ZERO:
			var plate := RBMGuideBook.pic("hamal_plate")
			draw_texture_rect(plate, Rect2((plate_at - Vector2(roundf(plate.get_width() / 2.0), 0)) * 2.0, plate.get_size() * 2.0), false)
		if index == 0:
			return
		for side in [false, true]:
			var n := str(RBMGuideBook.page_number(index, side))
			var x := 556.0 if side else 84.0
			var w := RBMDesktop.dots_width(n)
			RBMDesktop.draw_dots(self, x - floorf(w / 2.0), 305, n, Color("7d6c50"))
			for d in [-1.0, 1.0]:
				RBMDesktop.rect(self, x + d * (w / 2.0 + 7.0) - 3.0, 308, 6, 1, Color("b9a47c"))

## 見出しの札（本の上から出ている。押すとその部の最初の頁へ）
class Sticker:
	extends Button
	var words := ""
	var color := Color.RED
	var at := Vector2.ZERO
	var _wait := -1.0
	var _up := 0.0
	var current := false:
		set(v):
			current = v
			fit()
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_meta("desktop_styles", true)
		set_meta("rbm_audio_bound", true)  # 音は紙をめくる音だけ（押した音を重ねない）
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		for s in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			s.connect(fit)
		set_process(false)
	func fit() -> void:
		size = Vector2(ceilf((RBMDesktop.font_at(24, true).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 40.0) / 2.0) * 2.0, 52 if current else 48)
		position = (at + Vector2(0, _up - (2.0 if is_hovered() and not current else 0.0))).round() * 2.0
		queue_redraw()
	## 本が開いた後に、紙の後ろからすっと出る
	func pop(wait_frames: float) -> void:
		_wait = wait_frames
		_up = 24.0
		set_process(true)
		fit()
	func _process(delta: float) -> void:
		var step := minf(delta, 0.05) * 60.0
		_wait -= step
		if _wait >= 0.0:
			return
		_up *= pow(0.6, step)
		if _up < 0.7:
			_up = 0.0
			set_process(false)
		fit()
	func _draw() -> void:
		var w := size.x / 2.0
		var h := 28.0
		if _up > 0.0:
			h = 22.0 - roundf(_up)
		elif not current:
			h = 24.0
		if h < 3.0:
			return
		var hot := is_hovered() or has_focus(true)
		# 今の部は色で塗り、ほかは白い紙に色の字
		RBMDesktop.rect(self, 1, 0, w - 2, h, color.darkened(0.45))
		RBMDesktop.rect(self, 0, 1, w, h - 1, color.darkened(0.45))
		RBMDesktop.rect(self, 1, 1, w - 2, h - 1, color)
		if current:
			RBMDesktop.rect(self, 2, 2, w - 4, 1, color.lightened(0.35))
			RBMDesktop.rect(self, 1, h - 2, w - 2, 2, color.darkened(0.2))
		else:
			RBMDesktop.rect(self, 3, 3, w - 6, h - 3, Color("fff3c4") if hot else PAPER)
		if h >= 18.0:
			RBMDesktop.draw_text(self, 10, 6, words, 12, Color.WHITE if current else color, true)
		if has_focus(true):
			RBMDesktop.outline_rect(self, 3, 3, w - 6, h - 5, Color.WHITE if current else RBMDesktop.BLUE)

## もくじの見出し（テレビ・カセットの絵つき。絵が無い物は色の帯）
class Head:
	extends Control
	var words := ""
	var icon := ""
	var color := Color.RED
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var x := 10.0
		if icon != "":
			x = 42.0
			var t := RBMGuideBook.pic(icon)
			draw_texture_rect(t, Rect2(Vector2(0, -14) if icon == "icon_tv" else Vector2(4, -16), t.get_size() * 2.0), false)
		else:
			RBMDesktop.rect(self, 0, 3, 4, 14, color)
		RBMDesktop.draw_text(self, x, 4, words, 12, color, true)
		RBMDesktop.rect(self, x, 19, size.x / 2.0 - x, 1, color)

## もくじの1行。乗せると黄色くなり、押すとその頁へ飛ぶ
class IndexRow:
	extends Button
	var words := ""
	var number := 0
	var color := Color.RED
	## 名前と番号の間に点を並べるか（2列に並べる時は並べない）
	var dots := true
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_meta("desktop_styles", true)
		set_meta("rbm_audio_bound", true)  # 音は紙をめくる音だけ（押した音を重ねない）
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		var w := size.x / 2.0
		var h := size.y / 2.0
		var hot := is_hovered()
		var y := roundf(h / 2.0 - 6.0)
		if hot:
			RBMDesktop.rect(self, 0, 1, w, h - 2, Color("ffe08a"))
			RBMDesktop.rect(self, 0, 1, 3, h - 2, color)
		RBMDesktop.draw_text(self, 10, y, words, 12, color if hot else Color("2b2430"), hot)
		var n := str(number)
		var nx := w - (12.0 if dots else 2.0) - RBMDesktop.text_width(n)
		RBMDesktop.draw_text(self, nx, y, n, 12, color if hot else Color("2f6ea5"), true)
		if hot and dots:
			RBMDesktop.draw_icon(self, "R", w - 8.0, y + 2, color)
		elif dots:
			var x := ceilf((18.0 + RBMDesktop.text_width(words)) / 6.0) * 6.0
			while x < nx - 8.0:
				RBMDesktop.rect(self, x, y + 9, 2, 1, Color("c9bb98"))
				x += 6.0
