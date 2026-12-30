class_name RBMBossBookArt
extends RefCounted
## ボス図鑑（シール帳）の絵の部品: 帳面・シール・貼る枠・一覧（2026-12-30 ユーザー決定の案A。試作は claude-mc/boss_book_1230）。
## 寸法は 640×360 のドット（1ドット = RBMDesktop.K px）。シールの顔の絵は tools/make_boss_book_art.gd が作る。

const K := RBMDesktop.K
## シールの大きさと、その中の顔の絵の場所
const STICKER := Vector2(76, 68)
const FACE := Rect2(3, 3, 70, 48)
const FACES := preload("res://assets_bossmaker/ui/boss_book/faces.png")
## 顔の絵の並び（faces.png の左から）
const FACE_ORDER := ["slime", "wolf", "knight", "dragon", "ghost", "golem", "musha", "astronaut", "gentleman", "plush", "hero_boss", "lion", "flower", "lava", "clock"]
## 帳面の外側と、左右の頁
const BOOK := Rect2(40, 28, 560, 298)
const PAGE_L := Rect2(48, 36, 266, 282)
const PAGE_R := Rect2(326, 36, 266, 282)
## 貼る枠: 1頁に 3×3
const COLUMNS := 3
const PER_PAGE := 9
const PITCH := Vector2(84, 84)
const FIRST_L := Vector2(55, 65)
const FIRST_R := Vector2(341, 65)
const BROWN := Color("5a4022")
const LINE := Color("8f6c40")

## i 番目（0 から）の枠の左上。体験版（4体）は1頁に2つずつ、真ん中に置く。
static func slot(i: int, count: int) -> Vector2:
	if count <= 4:
		return Vector2((PAGE_L if i < 2 else PAGE_R).position.x + 43 + (i % 2) * 104, 140)
	return (FIRST_L if i < PER_PAGE else FIRST_R) + Vector2(i % COLUMNS, (i % PER_PAGE) / COLUMNS) * PITCH

## シールに書く名。日本語は全部の名、長くて入らない英語は短い名。
static func sticker_name(id: String) -> String:
	var full := RBMCreatorAppearanceCatalog.display_name(id)
	if RBMDesktop.font_small().get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x <= (STICKER.x - 4.0) * K:
		return full
	var short: Dictionary = RBMCreatorStep1Basic.AppearanceSeal.SHORT_NAMES if TranslationServer.get_locale().begins_with("ja") else RBMCreatorStep1Basic.AppearanceSeal.SHORT_NAMES_EN
	return str(short.get(id, full))

static func draw_sticker(c: CanvasItem, id: String, x: float, y: float, shadow := true, hot := false) -> void:
	if shadow:
		RBMDesktop.round_rect(c, x + (3 if hot else 1), y + (4 if hot else 2), STICKER.x, STICKER.y, Color(0.25, 0.14, 0.04, 0.32), 2)
	RBMDesktop.round_rect(c, x, y, STICKER.x, STICKER.y, Color("fffdf6") if hot else Color.WHITE, 2)
	var place := FACE_ORDER.find(RBMVisualAssets.boss_asset(id))
	if place >= 0:
		c.draw_texture_rect_region(FACES, Rect2((Vector2(x, y) + FACE.position) * K, FACE.size * K), Rect2(Vector2(place * FACE.size.x, 0) * K, FACE.size * K))
	RBMDesktop.draw_text(c, x, y + 54, sticker_name(id), 10, RBMDesktop.INK, false, HORIZONTAL_ALIGNMENT_CENTER, STICKER.x)
	if RBMCreatorAppearanceCatalog.supports_awakening(id):
		c.draw_texture(RBMCreatorStep1Basic.AppearanceSeal.star_texture(), Vector2(x + STICKER.x - 12, y) * K)

## 帯のような紙（端がぎざぎざ）
static func tape(c: CanvasItem, x: float, y: float, w: float, h: float, col: Color) -> void:
	RBMDesktop.rect(c, x, y, w, h, col)
	for i in int(h / 2.0):
		RBMDesktop.rect(c, x - (i % 2), y + i * 2, 1, 1, col)
		RBMDesktop.rect(c, x + w - 1 + (i % 2), y + i * 2, 1, 1, col)

## 真ん中の金具（side: 0 = 全部、1 = 右半分だけ、-1 = 左半分だけ）
static func draw_rings(c: CanvasItem, side := 0) -> void:
	var a := 320 if side > 0 else 306
	var b := 320 if side < 0 else 334
	for i in 5:
		var y := 60 + i * 56
		for e in [[306, 28, y, 9, Color("3b3b44"), 3], [307, 26, y + 1, 7, Color("b9bcc8"), 3], [310, 20, y + 2, 1, Color.WHITE, 0], [310, 20, y + 6, 1, Color("7d808e"), 0]]:
			for row in int(e[3]):
				# 角の丸み（RBMDesktop.round_rect と同じ形）
				var cut: int = maxi(0, e[5] - mini(row, e[3] - 1 - row))
				var from := maxi(a, e[0] + cut)
				var to := mini(b, e[0] + e[1] - cut)
				if to > from:
					RBMDesktop.rect(c, from, e[2] + row, to - from, 1, e[4])

## 緑の表紙と、左右の茶色の頁、真ん中の金具
class Album:
	extends Control
	## 真ん中の金具も描くか（めくる紙の写しには描かない）
	var rings := true
	func _init() -> void:
		name = "BossBookAlbum"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		size = Vector2(1280, 720)
	func _draw() -> void:
		RBMDesktop.round_rect(self, 44, 34, 556, 296, Color(0, 0, 0, 0.4), 3)
		RBMDesktop.round_rect(self, 40, 28, 560, 298, Color("1f4431"), 3)
		RBMDesktop.round_rect(self, 41, 29, 558, 295, Color("3f7d5a"), 3)
		RBMDesktop.rect(self, 43, 29, 554, 1, Color("7fc096"))
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for page: Rect2 in [PAGE_L, PAGE_R]:
			var left := page == PAGE_L
			var x := page.position.x
			for i in range(3, 0, -1):
				RBMDesktop.rect(self, x + (-i if left else i), 36 + i, 266, 282, Color("a27e4e") if i % 2 else Color("c39a66"))
			RBMDesktop.rect(self, x, 36, 266, 282, Color("d6b182"))
			for i in 260:
				RBMDesktop.rect(self, x + rng.randi_range(1, 262), 36 + rng.randi_range(1, 279), rng.randi_range(1, 3), 1, Color("c79f6d") if i % 3 else Color("e4c49a"))
			RBMDesktop.rect(self, x + (262 if left else 0), 36, 4, 282, Color(0.35, 0.22, 0.1, 0.18))
		for i in 5:
			for x in [307, 333]:
				RBMDesktop.disc(self, x, 64 + i * 56, 3, Color("4a3520"))
		if rings:
			RBMBossBookArt.draw_rings(self)

## 閉じた時の表紙（右半分の所に描く）。ホームの「図鑑」のアイコンと同じ形: 緑の表紙に、背の帯・題の紙・金の HAMAL の印
## （星座つき。2026-12-30 ユーザー「図鑑の表紙はHAMALのアイコンにしよう」）
class Cover:
	extends Control
	const MARK := preload("res://assets_bossmaker/ui/guide_book/book/mark_gold.png")
	## 印の絵の中の、羊の頭の真ん中（ドット）。ここを表紙の真ん中に合わせる
	const HEAD_X := 32.0
	func _init() -> void:
		name = "BossBookCover"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		size = Vector2(1280, 720)
	func _draw() -> void:
		var o := Vector2(320, 28)
		RBMDesktop.round_rect(self, o.x, o.y, 280, 298, Color("1f4431"), 3)
		RBMDesktop.round_rect(self, o.x + 1, o.y + 1, 278, 295, Color("3f7d5a"), 3)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in 420:
			RBMDesktop.rect(self, o.x + rng.randi_range(26, 274), o.y + rng.randi_range(3, 292), rng.randi_range(1, 3), 1, Color("38724f") if i % 3 else Color("478865"))
		RBMDesktop.rect(self, o.x + 3, o.y + 1, 274, 1, Color("7fc096"))
		RBMDesktop.rect(self, o.x + 278, o.y + 4, 1, 290, Color("2a5a40"))
		# 背の帯と、金具の留め
		RBMDesktop.rect(self, o.x + 1, o.y + 3, 21, 292, Color("2a5a40"))
		RBMDesktop.rect(self, o.x + 22, o.y + 1, 1, 296, Color("1f4431"))
		RBMDesktop.rect(self, o.x + 23, o.y + 2, 1, 294, Color("5b9a75"))
		for i in 5:
			RBMDesktop.disc(self, o.x + 11, 64 + i * 56, 4, Color("1a3828"))
			RBMDesktop.disc(self, o.x + 11, 64 + i * 56, 3, Color("b9bcc8"))
			RBMDesktop.rect(self, o.x + 9, 62 + i * 56, 3, 1, Color.WHITE)
		# 角の当て
		for i in 20:
			for low in [false, true]:
				RBMDesktop.rect(self, o.x + 279 - (20 - i), o.y + (295 - i if low else 1 + i), 20 - i, 1, Color("2a5a40"))
		# 題の紙
		RBMDesktop.rect(self, o.x + 77, o.y + 24, 150, 40, Color(0.05, 0.14, 0.09, 0.45))
		RBMDesktop.rect(self, o.x + 75, o.y + 21, 150, 40, Color("f6efdc"))
		for e in [[78, 24, 144, 1], [78, 57, 144, 1], [78, 24, 1, 34], [221, 24, 1, 34]]:
			RBMDesktop.rect(self, o.x + e[0], o.y + e[1], e[2], e[3], Color("b99a5c"))
		RBMDesktop.draw_text(self, o.x + 75, o.y + 29, tr("ボス図鑑"), 24, RBMDesktop.INK, true, HORIZONTAL_ALIGNMENT_CENTER, 150)
		# 印は起動時のロゴと同じ大きさ（絵の1画素 = 2ドット）。表紙に押したように、右下に影
		var place := Rect2(Vector2(o.x + 151 - HEAD_X * 2.0, o.y + 90) * K, MARK.get_size() * 2.0 * K)
		draw_texture_rect(MARK, Rect2(place.position + Vector2(K, K), place.size), false, Color(0.05, 0.16, 0.1, 0.7))
		draw_texture_rect(MARK, place, false)
		RBMDesktop.draw_text(self, o.x + 24, o.y + 254, "MAKERS & CHALLENGERS", 12, Color("e8c65a"), true, HORIZONTAL_ALIGNMENT_CENTER, 252)

## 1枚のシール（押すと、そのボスの頁へ）
class Sticker:
	extends Button
	var id := ""
	func _init(p_id := "") -> void:
		id = p_id
		name = "BossBookSticker_" + id.trim_prefix("appearance_")
		size = STICKER * K
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_meta("desktop_styles", true)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		for s in [mouse_entered, mouse_exited, button_down, button_up]:
			s.connect(queue_redraw)
	func _draw() -> void:
		var up := is_hovered() and not button_pressed
		RBMBossBookArt.draw_sticker(self, id, 0, -2 if up else 0, true, up)

## 一覧（見出し・枠・番号・貼ってあるシール）
class ListView:
	extends Control
	var opened: Array[String] = []
	## まだ貼っていないように見せるシール（貼る演出の間）
	var waiting := "":
		set(v):
			waiting = v
			for id in stickers:
				stickers[id].visible = id != waiting
			queue_redraw()
	var stickers := {}
	func _init() -> void:
		name = "BossBookList"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		size = Vector2(1280, 720)
	func setup(p_opened: Array[String]) -> void:
		opened = p_opened
		for id in stickers:
			remove_child(stickers[id])
			stickers[id].queue_free()
		stickers.clear()
		var all := RBMBossBookRecord.bosses()
		for i in all.size():
			if opened.has(all[i]):
				var s := Sticker.new(all[i])
				s.position = RBMBossBookArt.slot(i, all.size()) * K
				s.visible = all[i] != waiting
				stickers[all[i]] = s
				add_child(s)
		queue_redraw()
	func _draw() -> void:
		var all := RBMBossBookRecord.bosses()
		RBMBossBookArt.tape(self, 56, 42, 92, 18, Color("f6efdc"))
		_line(60, 45, 84, tr("ボス図鑑"), RBMDesktop.INK, true)
		var got := opened.size() - (1 if opened.has(waiting) else 0)
		_line(158, 45, 140, tr("シール　%d / %d") % [got, all.size()], BROWN, true)
		_line(341, 45, 244, tr("ボスを作って保存するとシールが貼られます"), BROWN)
		# 空いている枠（製品版は1頁9つ、後ろの3つは番号なし）
		for i in (4 if all.size() <= 4 else PER_PAGE * 2):
			var at := RBMBossBookArt.slot(i, all.size())
			var filled: bool = i < all.size() and opened.has(all[i]) and all[i] != waiting
			if not filled:
				_empty(at, i < all.size())
			if i < all.size():
				RBMDesktop.draw_dots(self, at.x + 1, at.y + 71, "%02d" % (i + 1), Color("6b4c28"))
				RBMDesktop.rect(self, at.x + 16, at.y + 74, STICKER.x - 17, 1, Color("6b4c28") if filled else Color("a88352"))
	func _empty(at: Vector2, numbered: bool) -> void:
		RBMDesktop.round_rect(self, at.x, at.y, STICKER.x, STICKER.y, Color("c59d6a"), 2)
		for d in range(2, int(STICKER.x) - 3, 6):
			RBMDesktop.rect(self, at.x + d, at.y, 3, 1, LINE)
			RBMDesktop.rect(self, at.x + d, at.y + STICKER.y - 1, 3, 1, LINE)
		for d in range(2, int(STICKER.y) - 3, 6):
			RBMDesktop.rect(self, at.x, at.y + d, 1, 3, LINE)
			RBMDesktop.rect(self, at.x + STICKER.x - 1, at.y + d, 1, 3, LINE)
		if numbered:
			RBMDesktop.draw_text(self, at.x, at.y + 22, "？", 24, LINE, true, HORIZONTAL_ALIGNMENT_CENTER, STICKER.x)
	## 1行（幅に入らない英語は小さい字）
	func _line(x: float, y: float, w: float, words: String, c: Color, bold := false) -> void:
		var small := RBMDesktop.font_for(12, bold).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x > w * K
		RBMDesktop.draw_text(self, x, y + (1 if small else 0), words, 10 if small else 12, c, bold)
