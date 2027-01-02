class_name RBMDesktop
extends RefCounted
## パソコンとカセットの世界（2026-12-21 ユーザー決定）の共通の見た目。
##
## ホーム・アカウント・BGM・設定 = パソコンの画面（灰色の窓・青緑のデスクトップ）、
## ボス作成 = カセットを作る（紙の台・厚みのある樹脂のボタン）、挑戦 = ゲーム屋の棚。
## 見本は承認された試作（C:\src\tools\claude-mc\cassette_world_1221\pages の 640×360 の絵）。
## ゲームの 1280×720 では試作の 1 ドットを 2px で描く（K = 2）。字は PixelMplus12 の 24px（試作の 12）と
## PixelMplus10 の 20px（試作の 10）、大きな見出しは PixelMplus12 の 48px（試作の 24）。どれも字のドットの整数倍。
## 表示だけの部品。戦闘・保存・乱数には触れない。

const K := 2

## 画面の中で手前に出す順（z_index）。0 でない値は、その部品が出ている間だけ付ける（付けたままにすると、後から上に重ねた
## ガイドなどより手前に描かれてしまう。2026-12-24）。確かめる窓（ExitOverlay）は z_index でなく、別の層で一番手前に出す。
const Z_SHEET_DIM := 4   # 設定の紙の後ろの暗い幕
const Z_SHEET := 5       # 設定の紙とその中身
const Z_GUIDE := 30      # ガイド（紙・行動が入る演出 20 より手前）

# ---- ボス作成・挑戦（紙と樹脂。試作の CI・CP・CL・CG・RD・BL・YL・GN）
const INK := Color("2e2620")
const PAPER := Color("f5edda")
const PAPER_LINE := Color("cdbf9f")
const PAPER_EDGE := Color("b8a987")
const PAPER_HI := Color("fffaf0")
const PAPER_RULE := Color("e0d4b8")
const PAPER_CELL := Color("e8dcc0")
const FIELD := Color("fffdf4")
const GRAY := Color("75695a")
const RED := Color("c23b2e")
const BLUE := Color("2f6f9c")
const YELLOW := Color("f0c23c")
const GREEN := Color("4d8a4a")
# ---- パソコンの窓（試作の PF・PH・PD・PX・PT）
const PF := Color("cfc8b8")
const PH := Color("f3eee2")
const PD := Color("8d8577")
const PX := Color("2e2a26")
const PT := Color("8e3b2f")
# ---- デスクトップの地
const GROUND := Color("3f6468")
const GROUND_A := Color("4d7679")
const GROUND_B := Color("345659")
const ON_GROUND := Color("d5ecdf")
const ON_GROUND_SHADOW := Color("143a2e")
# ---- カセットのラベルの帯（SIMPLE = 青、HARDCORE = 赤）
const MODE_COLORS := {
	"SIMPLE": [Color("2f6f9c"), Color("4f93bf"), Color("1d4a6b")],
	"HARDCORE": [Color("b5342a"), Color("d8584a"), Color("741c16")],
}
## 樹脂のボタンの色 [面, 上の光, 下の厚み, 字]
const BUTTON_KINDS := {
	"main": [Color("f0c23c"), Color("ffe38a"), Color("b98a14"), INK],
	"sub": [Color("fffaf0"), Color("ffffff"), Color("b8a987"), INK],
	"red": [Color("c9473a"), Color("e88474"), Color("80231a"), Color("ffffff")],
	"dark": [Color("4a4450"), Color("6d6675"), Color("2a2530"), Color("fff6e0")],
	"blue": [Color("3b7ba6"), Color("6fa9cf"), Color("1f4c6b"), Color("ffffff")],
	"green": [Color("4d8a4a"), Color("7fb57a"), Color("2c5a2b"), Color("ffffff")],
	"off": [Color("d9cfb9"), Color("e4dbc7"), Color("bfb297"), Color("9c907a")],
}
## 属性の色（試作の AT）
const ELEMENT_COLORS := {"炎": Color("e2542c"), "氷": Color("4aa6dc"), "雷": Color("e8b52a"), "風": Color("55b06a"), "無": Color("8b8b95")}
const ELEMENT_ICONS := {"炎": "flame", "氷": "ice", "雷": "bolt", "風": "wind", "無": "none"}

const FONT_REGULAR_PATH := "res://assets_bossmaker/fonts/PixelMplus12-Regular.ttf"
const FONT_BOLD_PATH := "res://assets_bossmaker/fonts/PixelMplus12-Bold.ttf"
const FONT_SMALL_PATH := "res://assets_bossmaker/fonts/PixelMplus10-Regular.ttf"
## 中国語の小さい字は12ドットの形（日本語は10ドット）。下の端が詰まる所で、この分だけ上に置く。
static func small_lift() -> int:
	return 1 if TranslationServer.get_locale().begins_with("zh") else 0

## 上下の2行を詰めて置く時の行の間（px）。中国語の小さい字は日本語より背が高く、同じ詰め方だと上の行にくっつくので、その分だけ空ける。
static func tight(px: int) -> int:
	return px + 3 * small_lift()

## 中国語の画面の字（同じ大きさのドット文字。漢字 = Fusion Pixel の簡体字、英数字 = 今と同じ）。2027-01-01
const ZH_FONTS := {FONT_REGULAR_PATH: "res://assets_bossmaker/fonts/MCPixel12zh-Regular.ttf", FONT_BOLD_PATH: "res://assets_bossmaker/fonts/MCPixel12zh-Bold.ttf",
	FONT_SMALL_PATH: "res://assets_bossmaker/fonts/MCPixel10zh-Regular.ttf"}
const SIZE := 24
const SIZE_SMALL := 20
const SIZE_MID := 36
const SIZE_BIG := 48

const Glyphs := preload("res://src/bossmaker/desktop/rbm_desktop_glyphs.gd")

static var _fonts: Dictionary = {}
static var _boxes: Dictionary = {}
static var _textures: Dictionary = {}

# =============================================================================
# 字
# =============================================================================

static func font_regular() -> Font:
	return _font(FONT_REGULAR_PATH)

static func font_bold() -> Font:
	return _font(FONT_BOLD_PATH)

static func font_small() -> Font:
	return _font(FONT_SMALL_PATH)

## 字の間を空けた字体（試作の letter-spacing）。
static func spaced(base: Font, spacing_px: int) -> Font:
	var key := "%s|%d" % [base.resource_path, spacing_px]
	if not _fonts.has(key):
		var v := FontVariation.new()
		v.base_font = base
		v.spacing_glyph = spacing_px
		_fonts[key] = v
	return _fonts[key] as Font

## 今の言語の字体の場所
static func font_path(path: String) -> String:
	return str(ZH_FONTS.get(path, path)) if TranslationServer.get_locale().begins_with("zh") else path

## その字体の、今の言語のもの。替わるのは日本語・英語と中国語で違う3つの字体だけで、ほかの字体はそのまま返す
static func current_font(f: Font) -> Font:
	if f is FontVariation:
		var base := (f as FontVariation).base_font
		var now := current_font(base)
		return f if now == base else spaced(now, (f as FontVariation).spacing_glyph)
	if f != null:
		for at: String in ZH_FONTS:
			if f.resource_path == at or f.resource_path == ZH_FONTS[at]:
				return _font(at)
	return f

## 使い回すテーマの字体を、今の言語のものに替える
static func refresh_theme_fonts(t: Theme) -> void:
	if t.has_default_font() and current_font(t.default_font) != t.default_font:
		t.default_font = current_font(t.default_font)
	for type in t.get_font_type_list():
		for item in t.get_font_list(type):
			var f := t.get_font(item, type)
			if current_font(f) != f:
				t.set_font(item, type, current_font(f))

## ゲームの中で言語を変えた時、作り直さない部品（ホーム・設定・会員証・ガイドなど）の字体を、今の言語のものに付け替える（2027-01-02）。
## その言語の名前を、その言語の字体で出す所（meta "own_font"。設定の「简体中文」）は替えない
static func refresh_fonts(root: Node) -> void:
	var themes := {}
	var parts: Array[Node] = root.find_children("*", "Control", true, false)
	if root is Control:
		parts.append(root)
	for c: Control in parts:
		if c.theme != null:
			themes[c.theme] = true
		if c.has_meta("own_font"):
			continue
		for item in ["font", "normal_font", "bold_font"]:
			if c.has_theme_font_override(item):
				var f := c.get_theme_font(item)
				if current_font(f) != f:
					c.add_theme_font_override(item, current_font(f))
	for t: Theme in themes:
		refresh_theme_fonts(t)

## 漢字の言語（日本語・中国語）か。字の幅と並びは日本語の画面と同じ作りを使う
static func wide_script() -> bool:
	var l := TranslationServer.get_locale()
	return l.begins_with("ja") or l.begins_with("zh")

## 中国語の字体に無い字（≦ など）は PixelMplus で出す。日本語・英語の字体には予備を付けない: 予備の字体の背の高さの分、
## どの文の行も高くなって窓からはみ出す（2027-01-02 に試した）。中国語の名前などの無い字は、今までどおり PC の字体で出る。
static func _font(at: String) -> Font:
	var path := font_path(at)
	if not _fonts.has(path):
		var font := load(path) as Font
		if path != at:
			font.fallbacks = [load(at) as Font]
		_fonts[path] = font
	return _fonts[path] as Font

## 試作の TW（半角 6・全角 12、試作のドット）。中国語は、太い字の全角が 13 ドットなので、字体で測る（12 で数えると端が切れる）。
static func text_width(text: String, bold: bool = false) -> int:
	if TranslationServer.get_locale().begins_with("zh"):
		return ceili((font_bold() if bold else font_regular()).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x / K)
	var n := 0
	for ch in text:
		n += 6 if ch.unicode_at(0) < 256 else 12
	return n

## 小さい字（10・20px）で書いた時の幅（試作のドット）。
static func small_width(text: String) -> float:
	return font_small().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE_SMALL).x / K

## 字の大きさ（試作の s）から、使う字体とゲームの px を選ぶ。試作の T() と同じ決め方: 12 の倍数は PixelMplus12、それ以外は PixelMplus10。
static func font_for(size_mock: int, bold: bool) -> Font:
	if size_mock % 12 == 0 or size_mock == 18:
		return font_bold() if bold or size_mock == 18 else font_regular()
	return font_small()

## ゲームの px で書く時の字体。PixelMplus12 は 12 の倍数（24・36・48）、PixelMplus10 は 10 の倍数（20）でないと、
## 線の太さがそろわず字がガタガタになる（2026-12-23）。字体と大きさは必ずこれでそろえる。20px に太い字は無い。
static func font_at(px: int, bold: bool = false) -> Font:
	if px % 12 != 0:
		return font_small()
	return font_bold() if bold else font_regular()

## 字を描く（試作の T()）。x・y は試作のドット、y は字の行の上。width を渡すと align でそろえる。
## shadow は右下へ sd ドットずらした影、outline は 1 ドットの縁取り。
static func draw_text(ci: CanvasItem, x: float, y: float, text: String, size_mock: int = 12, color: Color = INK, bold: bool = false,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, shadow: Color = Color(0, 0, 0, 0), sd: int = 1,
		outline: Color = Color(0, 0, 0, 0), line_height: float = -1.0, spacing_mock: int = 0) -> void:
	var font := font_for(size_mock, bold)
	if spacing_mock != 0:
		font = spaced(font, spacing_mock * K)
	var px := size_mock * K
	var lh := (line_height if line_height > 0.0 else float(size_mock)) * K
	var lines := text.split("\n")
	for li in range(lines.size()):
		var line: String = lines[li]
		var asc := font.get_ascent(px)
		var desc := font.get_descent(px)
		var top := y * K + li * lh
		var base := Vector2(x * K, top + (lh - (asc + desc)) * 0.5 + asc).round()
		var w := width * K if width > 0.0 else -1.0
		if outline.a > 0.0:
			for oy in [-1, 0, 1]:
				for ox in [-1, 0, 1]:
					if ox != 0 or oy != 0:
						ci.draw_string(font, base + Vector2(ox, oy) * K, line, align, w, px, outline)
		if shadow.a > 0.0:
			ci.draw_string(font, base + Vector2(sd, sd) * K, line, align, w, px, shadow)
		ci.draw_string(font, base, line, align, w, px, color)

## 点の字（試作の D、5×7）。k は 1 点の大きさ（試作のドット）。描いた幅（試作のドット）を返す。
static func draw_dots(ci: CanvasItem, x: float, y: float, text: String, color: Color, k: int = 1, shadow: Color = Color(0, 0, 0, 0)) -> float:
	var cx := x
	for ch in text:
		var rows: Array = Glyphs.GLYPHS.get(ch, Glyphs.GLYPHS[" "])
		for j in range(rows.size()):
			var row: String = rows[j]
			for i in range(row.length()):
				if row[i] == "#":
					if shadow.a > 0.0:
						rect(ci, cx + (i + 1) * k, y + (j + 1) * k, k, k, shadow)
					rect(ci, cx + i * k, y + j * k, k, k, color)
		cx += (String(rows[0]).length() + 1) * k
	return cx - x - k

static func dots_width(text: String, k: int = 1) -> float:
	var n := 0
	for ch in text:
		var rows: Array = Glyphs.GLYPHS.get(ch, Glyphs.GLYPHS[" "])
		n += (String(rows[0]).length() + 1) * k
	return n - k

## 小さな印（試作の I）。c2・c3 は "+"・"." の色（無ければ c）。
static func draw_icon(ci: CanvasItem, name: String, x: float, y: float, c: Color, k: int = 1, c2: Color = Color(0, 0, 0, 0), c3: Color = Color(0, 0, 0, 0), shadow: Color = Color(0, 0, 0, 0)) -> void:
	var rows: Array = Glyphs.ICONS.get(name, [])
	var second := c2 if c2.a > 0.0 else c
	var third := c3 if c3.a > 0.0 else second
	for pass_i in ([0, 1] if shadow.a > 0.0 else [1]):
		for j in range(rows.size()):
			var row: String = rows[j]
			for i in range(row.length()):
				var q := row[i]
				if q == " ":
					continue
				var col := c if q == "#" else (second if q == "+" else third)
				if pass_i == 0:
					rect(ci, x + i * k + k, y + j * k + k, k, k, shadow)
				else:
					rect(ci, x + i * k, y + j * k, k, k, col)

static func icon_size(name: String) -> Vector2:
	var rows: Array = Glyphs.ICONS.get(name, [])
	var w := 0
	for row in rows:
		w = maxi(w, String(row).length())
	return Vector2(w, rows.size())

## 小さな印を絵にする（ボタンの icon などに使う。2倍の大きさ）。
static func icon_texture(name: String, c: Color, c2: Color = Color(0, 0, 0, 0), c3: Color = Color(0, 0, 0, 0)) -> Texture2D:
	var key := "icon|%s|%s|%s|%s" % [name, c.to_html(), c2.to_html(), c3.to_html()]
	if _textures.has(key):
		return _textures[key]
	var rows: Array = Glyphs.ICONS.get(name, [])
	var size := icon_size(name)
	var p := Pix.new(int(size.x), int(size.y))
	var second := c2 if c2.a > 0.0 else c
	var third := c3 if c3.a > 0.0 else second
	for j in range(rows.size()):
		var row: String = rows[j]
		for i in range(row.length()):
			var q := row[i]
			if q != " ":
				p.r(i, j, 1, 1, c if q == "#" else (second if q == "+" else third))
	var tex := ImageTexture.create_from_image(p.scaled())
	tex.set_meta("icon_name", name)
	_textures[key] = tex
	return tex

# =============================================================================
# CanvasItem に試作のドットで描く（R・O・RB・bev・disc）
# =============================================================================

static func rect(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color) -> void:
	if w <= 0.0 or h <= 0.0:
		return
	ci.draw_rect(Rect2(roundf(x) * K, roundf(y) * K, roundf(w) * K, roundf(h) * K), c)

static func outline_rect(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color, t: float = 1.0) -> void:
	rect(ci, x, y, w, t, c)
	rect(ci, x, y + h - t, w, t, c)
	rect(ci, x, y, t, h, c)
	rect(ci, x + w - t, y, t, h, c)

## 角を k ドット落とした四角（試作の RB）。
static func round_rect(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color, k: int = 1) -> void:
	for i in range(k):
		rect(ci, x + k - i, y + i, w - 2 * (k - i), 1, c)
		rect(ci, x + k - i, y + h - 1 - i, w - 2 * (k - i), 1, c)
	rect(ci, x, y + k, w, h - 2 * k, c)

static func bevel(ci: CanvasItem, x: float, y: float, w: float, h: float, fill: Color, hi: Color, lo: Color, t: float = 1.0) -> void:
	rect(ci, x, y, w, h, fill)
	rect(ci, x, y, w, t, hi)
	rect(ci, x, y, t, h, hi)
	rect(ci, x, y + h - t, w, t, lo)
	rect(ci, x + w - t, y, t, h, lo)

static func ellipse(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for yy in range(-int(ry), int(ry) + 1):
		var w := roundf(rx * sqrt(maxf(0.0, 1.0 - (yy * yy) / ((ry + 0.3) * (ry + 0.3)))))
		rect(ci, roundf(cx - w), roundf(cy + yy), 2 * w + 1, 1, c)

static func disc(ci: CanvasItem, cx: float, cy: float, r: float, c: Color) -> void:
	ellipse(ci, cx, cy, r, r, c)

## 紙の台（試作の pp）。bar を渡すと左に色の短い帯と見出し。
static func paper(ci: CanvasItem, x: float, y: float, w: float, h: float, title: String = "", bar: Color = Color(0, 0, 0, 0), fill: Color = PAPER) -> void:
	round_rect(ci, x + 3, y + 4, w, h, Color(0, 0, 0, 0.3), 2)
	round_rect(ci, x, y, w, h, fill, 2)
	rect(ci, x + 2, y + h - 1, w - 4, 1, PAPER_EDGE)
	rect(ci, x + 2, y, w - 4, 1, PAPER_HI)
	if title != "":
		if bar.a > 0.0:
			rect(ci, x, y + 6, 4, 14, bar)
		draw_text(ci, x + 10, y + 7, title, 12, INK, true)

## くぼんだ白い欄（試作の pin）。
static func inset(ci: CanvasItem, x: float, y: float, w: float, h: float, fill: Color = FIELD) -> void:
	rect(ci, x, y, w, h, fill)
	rect(ci, x, y, w, 1, PD)
	rect(ci, x, y, 1, h, PD)
	rect(ci, x, y + h - 1, w, 1, PH)
	rect(ci, x + w - 1, y, 1, h, PH)
	rect(ci, x + 1, y + 1, w - 2, 1, PX)
	rect(ci, x + 1, y + 1, 1, h - 2, PX)

## パソコンの窓（試作の pwin）。on = 手前の窓（赤茶の見出し）。
static func window(ci: CanvasItem, x: float, y: float, w: float, h: float, title: String, on: bool = true) -> void:
	rect(ci, x + 3, y + 3, w, h, Color(0, 0, 0, 0.35))
	rect(ci, x, y, w, h, PX)
	bevel(ci, x + 1, y + 1, w - 2, h - 2, PF, PH, PD)
	var head := PT if on else Color("a39b8c")
	rect(ci, x + 3, y + 3, w - 6, 13, head)
	if on:
		for j in range(5):
			rect(ci, x + 16, y + 5 + j * 2, w - 34, 1, Color("a9513f"))
	var tw := text_width(title, true)
	rect(ci, x + w / 2.0 - tw / 2.0 - 5, y + 3, tw + 10, 13, head)
	draw_text(ci, x + w / 2.0 - tw / 2.0, y + 4, title, 12, Color("fff1dc") if on else Color("e6e0d2"), true)
	bevel(ci, x + 5, y + 5, 9, 9, PF, PH, PD)
	rect(ci, x + 8, y + 8, 3, 3, PX)

## 属性の丸い印（試作の el）。on で色つき。x・y は左上（直径 28 ドットの丸の外側）。
## 日本語以外では漢字の代わりに短い英語の名前を小さく書く（全部の名前はツールチップに出る）。
const ELEMENT_SEAL_WORDS := {"炎": "Fire", "氷": "Ice", "雷": "Bolt", "風": "Wind", "無": "None"}

static func element_seal(ci: CanvasItem, x: float, y: float, element: String, on: bool) -> void:
	var latin := not wide_script()
	var word: String = str(ELEMENT_SEAL_WORDS.get(element, element)) if latin else str(TranslationServer.translate(element))
	var word_x := x + 13.0 - word.length() * 2.0 if latin else x + 7.0
	var word_y := y + 14.0 if latin else y + 13.0
	var word_size := 8 if latin else 12
	var c: Color = ELEMENT_COLORS.get(element, ELEMENT_COLORS["無"])
	var icon: String = ELEMENT_ICONS.get(element, "none")
	if on:
		disc(ci, x + 15, y + 14, 14, Color(0, 0, 0, 0.25))
		disc(ci, x + 13, y + 12, 14, Color.WHITE)
		disc(ci, x + 13, y + 12, 12, c)
		draw_icon(ci, icon, x + 9, y + 3, Color.WHITE)
		draw_text(ci, word_x, word_y, word, word_size, Color.WHITE, not latin)
	else:
		disc(ci, x + 13, y + 12, 14, Color("d8ccb0"))
		disc(ci, x + 13, y + 12, 12, Color("efe6d0"))
		draw_icon(ci, icon, x + 9, y + 3, Color("b5a88b"))
		draw_text(ci, word_x, word_y, word, word_size, Color("a39679"))

## 属性の小さな印（試作の A）。炎は3色。
static func element_icon(ci: CanvasItem, element: String, x: float, y: float, override: Color = Color(0, 0, 0, 0)) -> void:
	match element:
		"炎":
			if override.a > 0.0:
				draw_icon(ci, "flame", x, y, override)
			else:
				draw_icon(ci, "flame", x, y, Color("e2542c"), 1, Color("f6b53c"), Color("fff2a8"))
		_:
			draw_icon(ci, ELEMENT_ICONS.get(element, "none"), x, y, override if override.a > 0.0 else ELEMENT_COLORS.get(element, ELEMENT_COLORS["無"]))

## 青緑のデスクトップの地（試作の ground）。
static func ground(ci: CanvasItem, size: Vector2) -> void:
	ci.draw_texture_rect(ground_texture(), Rect2(Vector2.ZERO, size), true)

static func ground_texture() -> Texture2D:
	if _textures.has("ground"):
		return _textures["ground"]
	var p := Pix.new(16, 16)
	p.r(0, 0, 16, 16, GROUND)
	for yy in [0, 8]:
		var x0 := 0 if yy == 0 else 8
		p.r(x0 + 3, yy + 2, 2, 1, GROUND_A)
		p.r(x0 + 3, yy + 5, 2, 1, GROUND_B)
		p.r(x0 + 2, yy + 3, 1, 2, GROUND_A)
		p.r(x0 + 5, yy + 3, 1, 2, GROUND_B)
	var tex := ImageTexture.create_from_image(p.scaled())
	_textures["ground"] = tex
	return tex

# =============================================================================
# 部品の見た目（StyleBoxTexture、試作の絵を 2 倍にした 9 分割）
# =============================================================================

## 試作のドットで描く小さな絵。scaled() で 2 倍にする。
class Pix:
	var img: Image
	func _init(w: int, h: int) -> void:
		img = Image.create(maxi(1, w), maxi(1, h), false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
	func r(x: int, y: int, w: int, h: int, c: Color) -> void:
		if w <= 0 or h <= 0:
			return
		if c.a >= 1.0:
			img.fill_rect(Rect2i(x, y, w, h), c)
			return
		for yy in range(maxi(0, y), mini(img.get_height(), y + h)):
			for xx in range(maxi(0, x), mini(img.get_width(), x + w)):
				var under := img.get_pixel(xx, yy)
				img.set_pixel(xx, yy, under.blend(c))
	func rb(x: int, y: int, w: int, h: int, c: Color, k: int = 1) -> void:
		for i in range(k):
			r(x + k - i, y + i, w - 2 * (k - i), 1, c)
			r(x + k - i, y + h - 1 - i, w - 2 * (k - i), 1, c)
		r(x, y + k, w, h - 2 * k, c)
	func scaled() -> Image:
		var out := img.duplicate() as Image
		out.resize(img.get_width() * K, img.get_height() * K, Image.INTERPOLATE_NEAREST)
		return out

## margins・expand は試作のドット [左, 上, 右, 下]、pad はゲームの px。
static func _texture_box(p: Pix, margins: Array, pad: Array, expand: Array = [0, 0, 0, 0]) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = ImageTexture.create_from_image(p.scaled())
	for side in range(4):
		s.set_texture_margin(side, float(margins[side]) * K)
		s.set_content_margin(side, float(pad[side]))
		s.set_expand_margin(side, float(expand[side]) * K)
	return s

## 紙の台（試作の pp）。影は枠の外（右 3・下 4 ドット）へはみ出して描く。
static func paper_box(pad: float = 16.0, fill: Color = PAPER) -> StyleBoxTexture:
	var key := "paper|%s|%s" % [pad, fill.to_html()]
	if _boxes.has(key):
		return _boxes[key]
	var p := Pix.new(19, 20)
	p.rb(3, 4, 16, 16, Color(0, 0, 0, 0.3), 2)
	p.rb(0, 0, 16, 16, fill, 2)
	p.r(2, 15, 12, 1, PAPER_EDGE)
	p.r(2, 0, 12, 1, PAPER_HI)
	var s := _texture_box(p, [3, 3, 6, 7], [pad, pad, pad, pad], [0, 0, 3, 4])
	_boxes[key] = s
	return s

## 影の無い紙（台の中の小さな札など）。
static func card_box(fill: Color = PAPER, edge: Color = PAPER_LINE, pad: float = 8.0) -> StyleBoxTexture:
	var key := "card|%s|%s|%s" % [fill.to_html(), edge.to_html(), pad]
	if _boxes.has(key):
		return _boxes[key]
	var p := Pix.new(8, 8)
	p.rb(0, 0, 8, 8, edge, 1)
	p.rb(1, 1, 6, 6, fill, 1)
	var s := _texture_box(p, [2, 2, 2, 2], [pad, pad * 0.75, pad, pad * 0.75])
	_boxes[key] = s
	return s

## 厚みのある樹脂のボタン（試作の cb）。state: normal / hover / pressed / disabled。
static func button_box(kind: String, state: String = "normal", pad_h: float = 16.0) -> StyleBoxTexture:
	var key := "btn|%s|%s|%s" % [kind, state, pad_h]
	if _boxes.has(key):
		return _boxes[key]
	var c: Array = BUTTON_KINDS.get("off" if state == "disabled" else kind, BUTTON_KINDS["sub"])
	var face: Color = c[0]
	var hi: Color = c[1]
	if state == "hover":
		face = face.lightened(0.12)
		hi = hi.lightened(0.12)
	var p := Pix.new(16, 14)
	p.rb(0, 0, 16, 14, INK, 2)
	var pad_top := 1 * K + 3
	var pad_bottom := 3 * K + 3
	if state == "pressed":
		p.rb(1, 1, 14, 12, c[2], 1)
		p.rb(1, 3, 14, 10, face, 1)
		pad_top += 2 * K
		pad_bottom -= 2 * K
	else:
		p.rb(1, 1, 14, 12, c[2], 1)
		p.rb(1, 1, 14, 10, face, 1)
		p.r(2, 1, 12, 1, hi)
	var s := _texture_box(p, [3, 3, 3, 5], [pad_h, pad_top, pad_h, pad_bottom])
	_boxes[key] = s
	return s

## キーボードの選択中の枠（ボタンの外側に青い 1 ドットの線）。c は、暗い木の棚など青が見えにくい所だけ変える。
static func focus_box(c: Color = BLUE) -> StyleBoxTexture:
	var key := "focus|" + c.to_html()
	if _boxes.has(key):
		return _boxes[key]
	var p := Pix.new(6, 6)
	p.r(0, 0, 6, 1, c)
	p.r(0, 5, 6, 1, c)
	p.r(0, 0, 1, 6, c)
	p.r(5, 0, 1, 6, c)
	var s := _texture_box(p, [2, 2, 2, 2], [0, 0, 0, 0], [2, 2, 2, 2])
	s.draw_center = false
	_boxes[key] = s
	return s

## 同じ枠を部品の内側に出す（すき間なく並ぶ一覧の行など。外側に出すと、欄の端で切れたり次の行の下に隠れたりする）。
static func focus_box_inside(c: Color = BLUE) -> StyleBoxFlat:
	var key := "focus_inside|" + c.to_html()
	if _boxes.has(key):
		return _boxes[key]
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = c
	s.set_border_width_all(K)
	s.anti_aliasing = false
	_boxes[key] = s
	return s

## くぼんだ白い欄（試作の pin）。入力欄・数の欄・一覧の地。
static func inset_box(fill: Color = FIELD, pad_h: float = 12.0, pad_v: float = 6.0) -> StyleBoxTexture:
	var key := "inset|%s|%s|%s" % [fill.to_html(), pad_h, pad_v]
	if _boxes.has(key):
		return _boxes[key]
	var p := Pix.new(8, 8)
	p.r(0, 0, 8, 8, fill)
	p.r(0, 0, 8, 1, PD)
	p.r(0, 0, 1, 8, PD)
	p.r(0, 7, 8, 1, PH)
	p.r(7, 0, 1, 8, PH)
	p.r(1, 1, 6, 1, PX)
	p.r(1, 1, 1, 6, PX)
	var s := _texture_box(p, [2, 2, 1, 1], [pad_h, pad_v, pad_h, pad_v])
	_boxes[key] = s
	return s

## 押しこみ式の小さなボタン（試作の seg）。on で色つき。
static func seg_box(on: bool, color: Color = BLUE, pad_h: float = 12.0) -> StyleBoxTexture:
	var key := "seg|%s|%s|%s" % [on, color.to_html(), pad_h]
	if _boxes.has(key):
		return _boxes[key]
	var p := Pix.new(8, 10)
	p.r(0, 0, 8, 10, INK)
	p.r(1, 1, 6, 8, color if on else PAPER_HI)
	if on:
		p.r(1, 1, 6, 2, Color(0, 0, 0, 0.25))
	else:
		p.r(1, 7, 6, 2, Color("d3c7ab"))
	var s := _texture_box(p, [2, 3, 2, 3], [pad_h, 4.0 + (2.0 if on else 0.0), pad_h, 4.0 + (0.0 if on else 2.0)])
	_boxes[key] = s
	return s

## パソコンの窓の小さなボタン（試作の pbtn）。
static func pc_button_box(state: String = "normal", pad_h: float = 16.0) -> StyleBoxTexture:
	var key := "pcbtn|%s|%s" % [state, pad_h]
	if _boxes.has(key):
		return _boxes[key]
	var p := Pix.new(10, 10)
	p.r(0, 0, 10, 10, PX)
	var on := state == "pressed"
	var fill := Color("b9b1a0") if on else (PF.lightened(0.08) if state == "hover" else PF)
	p.r(1, 1, 8, 8, fill)
	p.r(1, 1, 8, 1, PD if on else PH)
	p.r(1, 1, 1, 8, PD if on else PH)
	p.r(1, 8, 8, 1, PH if on else PD)
	p.r(8, 1, 1, 8, PH if on else PD)
	var s := _texture_box(p, [2, 2, 2, 2], [pad_h, 6.0 + (2.0 if on else 0.0), pad_h, 6.0 - (2.0 if on else 0.0)])
	_boxes[key] = s
	return s

## 細い線（試作の R(…,1,'#e0d4b8') の区切り）。
static func rule_box(color: Color = PAPER_RULE, vertical: bool = false) -> StyleBoxLine:
	var s := StyleBoxLine.new()
	s.color = color
	s.thickness = K
	s.vertical = vertical
	return s

# =============================================================================
# ボタンの見た目を付ける
# =============================================================================

## 樹脂のボタンにする。kind: main（黄）・sub（白）・red・dark・blue・green。
static func style_button(b: Button, kind: String = "sub", font_px: int = SIZE, pad_h: float = 16.0) -> void:
	b.theme_type_variation = ""
	b.add_theme_stylebox_override("normal", button_box(kind, "normal", pad_h))
	b.add_theme_stylebox_override("hover", button_box(kind, "hover", pad_h))
	b.add_theme_stylebox_override("pressed", button_box(kind, "pressed", pad_h))
	b.add_theme_stylebox_override("hover_pressed", button_box(kind, "pressed", pad_h))
	b.add_theme_stylebox_override("disabled", button_box(kind, "disabled", pad_h))
	b.add_theme_stylebox_override("focus", focus_box())
	var c: Array = BUTTON_KINDS.get(kind, BUTTON_KINDS["sub"])
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, c[3])
	b.add_theme_color_override("font_disabled_color", BUTTON_KINDS["off"][3])
	for key in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(key, c[3])
	b.add_theme_color_override("icon_disabled_color", BUTTON_KINDS["off"][3])
	b.add_theme_font_override("font", font_at(font_px, kind != "off"))  # 試作の cb は、白いボタンも太い字
	b.add_theme_font_size_override("font_size", font_px)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if b.has_meta("icon_beside_text"):
		_hide_own_icon(b)

## 押しこみ式のボタン（切り替え）にする。押されている間は色つき。
static func style_seg(b: Button, color: Color = BLUE, font_px: int = SIZE, pad_h: float = 12.0) -> void:
	b.theme_type_variation = ""
	b.add_theme_stylebox_override("normal", seg_box(false, color, pad_h))
	b.add_theme_stylebox_override("hover", seg_box(false, color, pad_h))
	b.add_theme_stylebox_override("pressed", seg_box(true, color, pad_h))
	b.add_theme_stylebox_override("hover_pressed", seg_box(true, color, pad_h))
	b.add_theme_stylebox_override("disabled", seg_box(false, color, pad_h))
	b.add_theme_stylebox_override("focus", focus_box())
	for key in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(key, INK)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", BUTTON_KINDS["off"][3])
	b.add_theme_font_size_override("font_size", font_px)
	seg_font(b)
	var follow := seg_font.bind(b).unbind(1)
	if not b.has_meta("seg_font"):
		b.set_meta("seg_font", true)
		b.toggled.connect(follow)

## 押されている札は太い字、ほかは細い字（試作 07・09・11）。
static func seg_font(b: Button) -> void:
	b.add_theme_font_override("font", font_at(b.get_theme_font_size("font_size"), b.button_pressed))

## パソコンの窓のボタンにする（ホーム・設定・終了の確認など）。
static func style_pc_button(b: Button, font_px: int = SIZE, default_button: bool = false) -> void:
	b.theme_type_variation = ""
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, pc_button_box(state))
	b.add_theme_stylebox_override("hover_pressed", pc_button_box("pressed"))
	b.add_theme_stylebox_override("focus", focus_box())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, PX)
	b.add_theme_color_override("font_disabled_color", PD)
	b.add_theme_font_override("font", font_at(font_px, default_button))
	b.add_theme_font_size_override("font_size", font_px)

## 絵（矢印・再生）を字のすぐ横に置く（試作のボタン。Godot のボタンはそのままだと絵が端に離れる）。
## 字の位置は Button が絵の分を空けて決めた所のまま。元の絵は透明にして、同じ絵を字の横に描く。
## この後で icon_*_color を付け直すと、元の絵も出て印が2つ重なる（絵の色は icon_texture() で決める）。
static func icon_beside_text(b: Button) -> void:
	_hide_own_icon(b)
	_hide_own_icon_later.call_deferred(b.get_instance_id())  # この後で色を決める所があっても、二重に出さない
	if b.has_meta("icon_beside_text"):
		return
	b.set_meta("icon_beside_text", true)
	if not b.has_theme_constant_override("h_separation"):
		b.add_theme_constant_override("h_separation", 12)
	b.draw.connect(_draw_icon_beside_text.bind(b))

## 呼ばれる時にはボタンが消えていることがある（画面を閉じた直後など）ので、番号で受けて確かめる。
static func _hide_own_icon_later(id: int) -> void:
	var b := instance_from_id(id) as Button
	if b != null:
		_hide_own_icon(b)

static func _hide_own_icon(b: Button) -> void:
	for key in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color", "icon_disabled_color"]:
		b.add_theme_color_override(key, Color(1, 1, 1, 0))

static func _draw_icon_beside_text(b: Button) -> void:
	if b.icon == null:
		return
	var state: String = ["normal", "pressed", "hover", "disabled", "hover_pressed"][b.get_draw_mode()]
	var box := b.get_theme_stylebox(state)
	var left := box.get_margin(SIDE_LEFT)
	var top := box.get_margin(SIDE_TOP)
	var area := Vector2(b.size.x - left - box.get_margin(SIDE_RIGHT), b.size.y - top - box.get_margin(SIDE_BOTTOM))
	var tw := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
	var icon_size_px := b.icon.get_size()
	var group := icon_size_px.x + b.get_theme_constant("h_separation") + tw
	var x := left + maxf(0.0, (area.x - group) * 0.5)
	if b.icon_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		x = left + area.x - maxf(0.0, (area.x - group) * 0.5) - icon_size_px.x
	# 押せない時は、印も字と同じ色にする（試作の cb の off。白い印を透かすと、ほとんど見えない）
	var shown := b.icon
	if b.disabled and b.icon.has_meta("icon_name"):
		shown = icon_texture(str(b.icon.get_meta("icon_name")), b.get_theme_color("font_disabled_color"))
	b.draw_texture(shown, Vector2(x, top + (area.y - icon_size_px.y) * 0.5).round())

# =============================================================================
# 重ねて開いた画面とキーボード
# =============================================================================

static var _guard_clock := 0
## 演出の間だけ選択を預かっている部品の印（rbm_encounter_overlay.gd の板）。
const FOCUS_BLOCKER := "focus_blocker"

## 上に窓・紙（front）を重ねて出している間、その後ろ（top の中の、front でない部品）をキーボードで選べなくする。
## 何もしないと、Tab や矢印で後ろに隠れたボタン（「終了」など）へ移り、見えないまま押せてしまう。
## skip: 後ろにあっても選べるままにする部品（隠れていない上の帯など）。
## shown: 「出ている」を表す部品（紙の後ろの暗い幕など）。省くと front。
## 出した時に選んでいる物が無くなれば front の中の最初のボタンへ、閉じた時は前に選んでいた部品へ戻す（枠は出さない）。
static func guard_focus(front: Control, top: Control, skip: Array = [], shown: Control = null) -> void:
	var sign_node := shown if shown != null else front
	var update := _update_guard.bind(front, top, skip, sign_node)
	sign_node.visibility_changed.connect(update)
	sign_node.tree_exited.connect(update)
	_update_guard(front, top, skip, sign_node)

static func _update_guard(front: Variant, top: Variant, skip: Array, sign_node: Variant) -> void:
	if not is_instance_valid(front) or not is_instance_valid(top) or not is_instance_valid(sign_node):
		return
	var open: bool = sign_node.is_visible_in_tree()
	if open == front.has_meta("focus_guard"):
		return
	var id: int = front.get_instance_id()
	var back: WeakRef = null
	if open:
		_guard_clock += 1
		var owner: Control = front.get_viewport().gui_get_focus_owner()
		if owner != null and not front.is_ancestor_of(owner):
			back = weakref(owner)
		var held: Array = []
		var node: Node = front
		while node != top and node.get_parent() != null:
			for other in node.get_parent().get_children():
				if other is Control and other != node and other != sign_node and not skip.has(other):
					held.append(weakref(other))
			node = node.get_parent()
		front.set_meta("focus_guard", {"at": _guard_clock, "held": held, "back": back})
		for ref in held:
			_hold_focus(ref.get_ref(), id, _guard_clock)
	else:
		var guard: Dictionary = front.get_meta("focus_guard")
		front.remove_meta("focus_guard")
		back = guard["back"]
		for ref in guard["held"]:
			_hold_focus(ref.get_ref(), id, 0)
	_apply_focus_hold(front)
	_settle_focus.call_deferred(id, open, back)

## node を後ろに隠した印（at > 0）を付ける・外す。
static func _hold_focus(node: Variant, id: int, at: int) -> void:
	if not is_instance_valid(node):
		return
	var holders: Dictionary = node.get_meta("focus_holders", {})
	if at > 0:
		holders[id] = at
	else:
		holders.erase(id)
	node.set_meta("focus_holders", holders)
	_apply_focus_hold(node)

## 自分より後に開いた物に隠されている間だけ、選べなくする（後から上に重ねて開いた窓は、前の窓に隠された印が付いていても選べる）。
static func _apply_focus_hold(node: Control) -> void:
	var own := int((node.get_meta("focus_guard", {}) as Dictionary).get("at", 0))
	var covered := false
	for at in (node.get_meta("focus_holders", {}) as Dictionary).values():
		covered = covered or int(at) > own
	node.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if covered else Control.FOCUS_BEHAVIOR_INHERITED

## 一覧を作り直す前に呼び、作り直した後で戻り値を呼ぶ。選んでいたボタンと同じ名前の新しいボタンへ、選択を戻す
## （同じボタンが無くなった時は、その場所に一番近いボタンへ）。何もしないと、キーボードで押すたびに選択が消える。
static func keep_focus(root: Control) -> Callable:
	var owner: Control = root.get_viewport().gui_get_focus_owner() if root.is_inside_tree() else null
	if not (owner is BaseButton) or not root.is_ancestor_of(owner):
		return func() -> void: pass
	return _refocus.bind(weakref(root), String(owner.name), owner.get_global_rect().get_center(), owner.has_focus(true))

static func _refocus(root_ref: WeakRef, wanted: String, spot: Vector2, shown: bool, settled := false) -> void:
	var root := root_ref.get_ref() as Control
	if root == null or not root.is_inside_tree() or root.get_viewport().gui_get_focus_owner() != null:
		return
	var same := root.find_child(wanted, true, false) as BaseButton
	if _can_focus(same):
		same.grab_focus(not shown)
		return
	if not settled:
		# 新しいボタンの場所は、並べ終わる次のコマで決まる
		root.get_tree().process_frame.connect(_refocus.bind(root_ref, wanted, spot, shown, true), CONNECT_ONE_SHOT)
		return
	var nearest: BaseButton = null
	for b in root.find_children("*", "BaseButton", true, false):
		if _can_focus(b) and (nearest == null or b.get_global_rect().get_center().distance_squared_to(spot) < nearest.get_global_rect().get_center().distance_squared_to(spot)):
			nearest = b
	if nearest != null:
		nearest.grab_focus(not shown)

static func _can_focus(b: BaseButton) -> bool:
	return b != null and b.is_visible_in_tree() and not b.disabled and b.get_focus_mode_with_override() == Control.FOCUS_ALL

static func _settle_focus(id: int, open: bool, back: WeakRef) -> void:
	var front := instance_from_id(id) as Control
	if front == null or not front.is_inside_tree():
		return
	var owner := front.get_viewport().gui_get_focus_owner()
	# 登場・勝利の演出の「入力を止める板」は、誰かが選んだ物ではない。演出の途中で窓の × を押すと、確認の窓を矢印や Esc で
	# 動かせなかったので、開いた窓が受け取る（閉じたら板へ戻る。2027-01-02）
	if owner != null and not (open and owner.has_meta(FOCUS_BLOCKER)):
		return  # 開いた画面・閉じた画面が、自分で選んだ物がある
	var target: Control = null
	if open and front.has_meta("focus_guard"):
		target = front.find_next_valid_focus()
		var seen := {}
		while target != null and front.is_ancestor_of(target) and not (target is BaseButton):
			seen[target] = true
			target = target.find_next_valid_focus()  # 入力欄に置くと、打ち込みが始まってしまう
			if seen.has(target):
				target = null  # ひと回りした（選べるボタンが1つも無い）。止めないと終わらない
		if target != null and not front.is_ancestor_of(target):
			target = null
	elif not open and back != null:
		target = back.get_ref() as Control
	if target != null and target.is_visible_in_tree() and target.get_focus_mode_with_override() == Control.FOCUS_ALL:
		target.grab_focus(true)

## 名前の入った1行を幅 room（px、小さな字）に入れる。入らない時は、文の終わり（人数・日付）ではなく名前の方を「…」で短くする。
## make は名前を受け取って1行を返す。
static func fit_name(make: Callable, full_name: String, room: float) -> String:
	var shown := full_name
	while true:
		var text: String = make.call(shown)
		var plain := shown.trim_suffix("…")
		if plain.length() <= 1 or font_small().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE_SMALL).x <= room:
			return text
		shown = plain.left(plain.length() - 1) + "…"
	return ""

## 1行の札・ボタンが字に要る大きさ。get_combined_minimum_size() は、まだ画面に入っていない部品では、付けた字体でなく
## 既定の字体で測る（足りない幅のまま置いて、となりの札に重なる）ので、並べる時の幅は字体から直接測る。
static func text_size(c: Control) -> Vector2:
	var box := c.get_theme_stylebox("normal")
	var s := c.get_theme_font("font").get_string_size(str(c.get("text")), HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size"))
	if c is Button and (c as Button).icon != null:
		s.x += (c as Button).icon.get_width() + c.get_theme_constant("h_separation")
	return (s + (box.get_minimum_size() if box != null else Vector2.ZERO)).ceil()

## 紙の世界の Theme の外にある入力欄（棚の検索・アカウント名など）で、選んだ字と「×」（消す）が見えるようにする（既定は白）。
static func style_selection(edit: LineEdit) -> void:
	edit.add_theme_color_override("selection_color", Color(BLUE, 0.35))
	edit.add_theme_color_override("font_selected_color", INK)
	edit.add_theme_color_override("clear_button_color", PD)
	edit.add_theme_color_override("clear_button_color_pressed", PX)

## 幅（試作のドット）に収まる文。長ければ終わりを「…」にする（draw_text の width は、入らない分を黙って切る）。
static func fit_text(text: String, width: float, size_mock: int = 12, bold: bool = false) -> String:
	var font := font_for(size_mock, bold)
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_mock * K).x <= width * K:
		return text
	var out := text
	while out.length() > 1 and font.get_string_size(out + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, size_mock * K).x > width * K:
		out = out.left(out.length() - 1)
	return out.strip_edges(false, true) + "…"

## 折り返す欄に入れる文を、文の終わり（「。」・英語の「. 」）で先に改行する。1文でも入らない時は「、」で分ける。
## 幅（画面の px）に1行で入る段落はそのまま。自動の折り返しだけだと「ります。」「later.」だけの行が残るため（2026-12-23）。
static func break_sentences(text: String, width: float, px: int = SIZE, bold: bool = false) -> String:
	var font := font_at(px, bold)
	var fits := func(s: String) -> bool: return font.get_string_size(s.strip_edges(false, true), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= width
	var lines := PackedStringArray()
	for paragraph in text.split("\n"):
		if fits.call(paragraph):
			lines.append(paragraph)
			continue
		var line := ""
		for sentence in cut_after(paragraph, ["。", ". "]):
			if fits.call(line + sentence):
				line += sentence
				continue
			for piece in ([sentence] if fits.call(sentence) else Array(cut_after(sentence, ["、"]))):
				# 新しい文は必ず次の行から。入らない1文の中だけ、「、」の切れ目を入るだけつなぐ
				if not line.is_empty() and (piece == sentence or sentence.begins_with(piece) or not fits.call(line + piece)):
					lines.append(line.strip_edges(false, true))
					line = ""
				line += piece
		if not line.is_empty():
			lines.append(line.strip_edges(false, true))
	return "\n".join(lines)

static func cut_after(text: String, ends: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var start := 0
	for i in text.length():
		for e in ends:
			if i >= start and text.substr(i, (e as String).length()) == e:
				out.append(text.substr(start, i + (e as String).length() - start))
				start = i + (e as String).length()
	if start < text.length():
		out.append(text.substr(start))
	return out

## 字の見た目（Label）。small = PixelMplus10 の 20px。
static func style_label(l: Label, color: Color = INK, bold: bool = false, small: bool = false, font_px: int = -1) -> void:
	var px := font_px if font_px > 0 else (SIZE_SMALL if small else SIZE)
	l.add_theme_font_override("font", font_at(px, bold))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)

# =============================================================================
# 画面全体の Theme（ボス作成の紙の世界）
# =============================================================================

const VARIATION_SECONDARY_BUTTON := "SecondaryButton"
const VARIATION_SECTION_LABEL := "SectionLabel"
const VARIATION_SMALL_LABEL := "SmallLabel"

## ボス作成の各 STEP・保存・一覧で使う Theme。字は PixelMplus、色は紙と墨。
static func build_paper_theme() -> Theme:
	if _boxes.has("paper_theme"):
		refresh_theme_fonts(_boxes["paper_theme"])
		return _boxes["paper_theme"]
	var t := Theme.new()
	t.default_font = font_regular()
	t.default_font_size = SIZE
	# ボタン（白い樹脂）。主な行動は style_button(b, "main") で黄にする。
	for state in ["normal", "hover", "pressed", "disabled"]:
		t.set_stylebox(state, "Button", button_box("sub", state))
	t.set_stylebox("hover_pressed", "Button", button_box("sub", "pressed"))
	t.set_stylebox("focus", "Button", focus_box())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(key, "Button", INK)
		t.set_color(key.replace("font_", "icon_").replace("icon_color", "icon_normal_color"), "Button", INK)
	t.set_color("font_disabled_color", "Button", BUTTON_KINDS["off"][3])
	t.set_font_size("font_size", "Button", SIZE)
	t.set_type_variation(VARIATION_SECONDARY_BUTTON, "Button")
	# 字
	t.set_color("font_color", "Label", INK)
	t.set_font_size("font_size", "Label", SIZE)
	t.set_type_variation(VARIATION_SECTION_LABEL, "Label")
	t.set_font("font", VARIATION_SECTION_LABEL, font_bold())
	t.set_color("font_color", VARIATION_SECTION_LABEL, INK)
	t.set_font_size("font_size", VARIATION_SECTION_LABEL, SIZE)
	t.set_type_variation(VARIATION_SMALL_LABEL, "Label")
	t.set_font("font", VARIATION_SMALL_LABEL, font_small())
	t.set_color("font_color", VARIATION_SMALL_LABEL, GRAY)
	t.set_font_size("font_size", VARIATION_SMALL_LABEL, SIZE_SMALL)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font_size("normal_font_size", "RichTextLabel", SIZE_SMALL)
	t.set_font("normal_font", "RichTextLabel", font_small())
	# 台
	t.set_stylebox("panel", "PanelContainer", paper_box(16.0))
	t.set_stylebox("panel", "Panel", paper_box(0.0))
	# 入力欄
	for type in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", type, inset_box())
		t.set_stylebox("focus", type, inset_box())
		t.set_stylebox("read_only", type, inset_box(PAPER_CELL))
		t.set_color("font_color", type, INK)
		t.set_color("font_placeholder_color", type, Color("a39679"))
		t.set_color("caret_color", type, INK)
		t.set_color("selection_color", type, Color(BLUE, 0.35))
		t.set_color("font_selected_color", type, INK)  # 決めないと白い字になり、選んだ字が読めない
		t.set_color("font_readonly_color", type, GRAY)
		t.set_color("font_uneditable_color", type, GRAY)
		t.set_color("clear_button_color", type, PD)
		t.set_color("clear_button_color_pressed", type, PX)
		t.set_font_size("font_size", type, SIZE)
	# 選ぶ欄
	for state in ["normal", "hover", "pressed", "disabled"]:
		t.set_stylebox(state, "OptionButton", button_box("sub", state, 12.0))
	t.set_stylebox("focus", "OptionButton", focus_box())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(key, "OptionButton", INK)
	t.set_color("font_disabled_color", "OptionButton", BUTTON_KINDS["off"][3])
	t.set_icon("arrow", "OptionButton", icon_texture("Dn", INK))
	t.set_font_size("font_size", "OptionButton", SIZE)
	var popup := card_box(FIELD, INK, 6.0)
	t.set_stylebox("panel", "PopupMenu", popup)
	t.set_stylebox("hover", "PopupMenu", card_box(Color("f3d27a"), Color("f3d27a"), 4.0))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_color("font_hover_color", "PopupMenu", INK)
	t.set_color("font_disabled_color", "PopupMenu", Color("a39679"))
	t.set_font_size("font_size", "PopupMenu", SIZE)
	t.set_font("font", "PopupMenu", font_regular())
	for mark in ["", "radio_"]:
		for state in ["", "_disabled"]:
			t.set_icon(mark + "checked" + state, "PopupMenu", check_texture(true, state != ""))
			t.set_icon(mark + "unchecked" + state, "PopupMenu", check_texture(false, state != ""))
	# 数の欄
	# 矢印は、乗せた時・押した時・端まで来た時の絵も全部決める（決めないと Godot の白い絵に替わり、白い欄の上で消えて見える）
	for pair in [["up", "Up"], ["down", "Dn"]]:
		for state in ["", "_hover", "_pressed"]:
			t.set_icon(pair[0] + state, "SpinBox", icon_texture(pair[1], INK))
		t.set_icon(pair[0] + "_disabled", "SpinBox", icon_texture(pair[1], Color("c4b998")))
	for part in ["up", "down"]:
		t.set_stylebox(part + "_background", "SpinBox", seg_box(false, BLUE, 4.0))
		t.set_stylebox(part + "_background_hovered", "SpinBox", seg_box(false, BLUE, 4.0))
		t.set_stylebox(part + "_background_pressed", "SpinBox", seg_box(true, BLUE, 4.0))
		t.set_stylebox(part + "_background_disabled", "SpinBox", seg_box(false, BLUE, 4.0))
	# 印をつける欄
	for type in ["CheckBox", "CheckButton"]:
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			t.set_color(key, type, INK)
		t.set_color("font_disabled_color", type, Color("a39679"))
		t.set_font_size("font_size", type, SIZE)
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 4
		empty.content_margin_right = 4
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			t.set_stylebox(state, type, empty)
		t.set_stylebox("focus", type, focus_box())
	t.set_icon("unchecked", "CheckBox", check_texture(false))
	t.set_icon("checked", "CheckBox", check_texture(true))
	t.set_icon("unchecked_disabled", "CheckBox", check_texture(false, true))
	t.set_icon("checked_disabled", "CheckBox", check_texture(true, true))
	t.set_icon("radio_unchecked", "CheckBox", check_texture(false))
	t.set_icon("radio_checked", "CheckBox", check_texture(true))
	# 横の棒（能力の目盛り）
	t.set_stylebox("slider", "HSlider", inset_box(Color("e8dcc0"), 0.0, 6.0))
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("d8584a")
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", grabber_texture(false))
	t.set_icon("grabber_highlight", "HSlider", grabber_texture(true))
	t.set_icon("grabber_disabled", "HSlider", grabber_texture(false))
	# 区切り・巻き取り
	t.set_stylebox("separator", "HSeparator", rule_box())
	t.set_stylebox("separator", "VSeparator", rule_box(PAPER_RULE, true))
	t.set_constant("separation", "HSeparator", 6)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color("e2d6bb")
	bar.content_margin_left = 6
	bar.content_margin_right = 6
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color("a39679")
	var grab_hi := StyleBoxFlat.new()
	grab_hi.bg_color = GRAY
	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, bar)
		t.set_stylebox("grabber", type, grab)
		t.set_stylebox("grabber_highlight", type, grab_hi)
		t.set_stylebox("grabber_pressed", type, grab_hi)
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_stylebox("panel", "TooltipPanel", card_box(FIELD, INK, 8.0))
	_boxes["paper_theme"] = t
	return t

## 印をつける欄（試作の ck: 12×12 の箱に赤い印）。
static func check_texture(on: bool, disabled: bool = false) -> Texture2D:
	var key := "check|%s|%s" % [on, disabled]
	if _textures.has(key):
		return _textures[key]
	var p := Pix.new(12, 12)
	p.r(0, 0, 12, 12, INK if not disabled else Color("a39679"))
	p.r(1, 1, 10, 10, FIELD if not disabled else PAPER_CELL)
	if on:
		var rows: Array = Glyphs.ICONS["ok"]
		for dx in [2, 3]:
			for j in range(rows.size()):
				var row: String = rows[j]
				for i in range(row.length()):
					if row[i] == "#" and dx + i < 11:
						p.r(dx + i, 2 + j, 1, 1, RED if not disabled else Color("a39679"))
	var tex := ImageTexture.create_from_image(p.scaled())
	_textures[key] = tex
	return tex

## 棚・一覧のスクロールの棒（2026-12-21 試作 18: 点の溝・樹脂のつまみ・上下の矢印の箱、幅 20px）。
static func style_scrollbar(bar: ScrollBar) -> void:
	if not _boxes.has("sb_track"):
		var t := Pix.new(10, 2)
		t.r(0, 0, 10, 2, Color("e3ddcf"))
		for i in range(5):
			t.r(i * 2, 1, 1, 1, PD)
		var track := _texture_box(t, [1, 0, 1, 0], [10, 0, 10, 0])
		track.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		_boxes["sb_track"] = track
		for hot in [false, true]:
			_boxes["sb_grab|%s" % hot] = ScrollGrabBox.new(hot)
		for dir in ["Up", "Dn"]:
			var a := Pix.new(10, 10)
			a.r(0, 0, 10, 10, PH)
			a.r(1, 1, 8, 8, PF)
			a.r(9, 0, 1, 10, PD)
			a.r(0, 9, 10, 1, PD)
			for j in range(4):
				a.r(4 - j, 3 + j if dir == "Up" else 6 - j, 2 + 2 * j, 1, PX)
			_textures["sb_" + dir] = ImageTexture.create_from_image(a.scaled())
	bar.add_theme_stylebox_override("scroll", _boxes["sb_track"])
	bar.add_theme_stylebox_override("scroll_focus", _boxes["sb_track"])
	bar.add_theme_stylebox_override("grabber", _boxes["sb_grab|false"])
	bar.add_theme_stylebox_override("grabber_highlight", _boxes["sb_grab|true"])
	bar.add_theme_stylebox_override("grabber_pressed", _boxes["sb_grab|true"])
	var up: Texture2D = _textures["sb_Up"]
	var dn: Texture2D = _textures["sb_Dn"]
	for suffix in ["", "_highlight", "_pressed"]:
		bar.add_theme_icon_override("decrement" + suffix, up)
		bar.add_theme_icon_override("increment" + suffix, dn)
	bar.custom_minimum_size.x = 20

## スクロールの棒のつまみ（試作 18: 左と上が明るく、右と下が暗い板。真ん中に細い線が3本）。
## 絵を伸ばす StyleBoxTexture だと、3本の線まで縦に伸びて太いかたまりになるので、ここで描く。
class ScrollGrabBox extends StyleBox:
	var fill := PF
	func _init(hot: bool = false) -> void:
		fill = Color("dfd9cb") if hot else PF
		content_margin_top = 12.0  # つまみの一番短い長さ（上下の合計）
		content_margin_bottom = 12.0
	func _draw(ci: RID, rect: Rect2) -> void:
		var u := float(K)
		var at := (rect.position / u).round() * u
		var r := Rect2(at, (rect.end / u).round() * u - at)
		RenderingServer.canvas_item_add_rect(ci, r, fill)
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position, Vector2(r.size.x, u)), PH)
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position, Vector2(u, r.size.y)), PH)
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.end.x - u, r.position.y, u, r.size.y), PD)
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x, r.end.y - u, r.size.x, u), PD)
		var mid := r.position + (r.size / 2.0 / u).floor() * u
		for i in [-2, 0, 2]:
			RenderingServer.canvas_item_add_rect(ci, Rect2(mid.x - 2.0 * u, mid.y + i * u, 4.0 * u, u), PD)

## 目盛りのつまみ（樹脂の小さな板）。
static func grabber_texture(hot: bool) -> Texture2D:
	var key := "grab|%s" % hot
	if _textures.has(key):
		return _textures[key]
	var p := Pix.new(8, 14)
	p.rb(0, 0, 8, 14, INK, 1)
	p.rb(1, 1, 6, 12, Color("b8a987"), 1)
	p.rb(1, 1, 6, 10, Color("ffffff") if hot else PAPER_HI, 1)
	p.r(3, 4, 2, 1, Color("b8a987"))
	p.r(3, 6, 2, 1, Color("b8a987"))
	var tex := ImageTexture.create_from_image(p.scaled())
	_textures[key] = tex
	return tex

## 部品を作り直す必要がある時（言語の切り替えなど）に使う。今は字体の入れ替えが無いので何もしない。
static func clear_cache() -> void:
	_boxes.clear()
	_textures.clear()

# =============================================================================
# 点の字の字体（数の欄・時計などで Label・LineEdit にも使えるように）
# =============================================================================

## 試作の点の字（5×7）を Godot の字体にしたもの。数字・英字・記号だけを持ち、それ以外（日本語）は PixelMplus12 で描く。
## 1 点 = 2px で描く時は font_size 16（8 段 × 2）。点の字の行の高さは 8（上 7 点 + 下 1）。
static func dot_font() -> Font:
	if _fonts.has("dots"):
		return _fonts["dots"]
	var keys: Array = Glyphs.GLYPHS.keys()
	var atlas_w := 0
	for ch in keys:
		atlas_w += String((Glyphs.GLYPHS[ch] as Array)[0]).length() + 1
	var img := Image.create(atlas_w, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var f := FontFile.new()
	f.fixed_size = 8
	f.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	var cache_size := Vector2i(8, 0)
	f.set_cache_ascent(0, 8, 7.0)
	f.set_cache_descent(0, 8, 1.0)
	var x := 0
	var placements: Array = []
	for ch in keys:
		var rows: Array = Glyphs.GLYPHS[ch]
		var w := String(rows[0]).length()
		for j in range(rows.size()):
			var row: String = rows[j]
			for i in range(row.length()):
				if row[i] == "#":
					img.set_pixel(x + i, j, Color.WHITE)
		placements.append([ch, x, w])
		x += w + 1
	f.set_texture_image(0, cache_size, 0, img)
	for p in placements:
		var code := String(p[0]).unicode_at(0)
		f.set_glyph_advance(0, 8, code, Vector2(int(p[2]) + 1, 0))
		f.set_glyph_offset(0, cache_size, code, Vector2(0, -7))
		f.set_glyph_size(0, cache_size, code, Vector2(int(p[2]), 7))
		f.set_glyph_uv_rect(0, cache_size, code, Rect2(int(p[1]), 0, int(p[2]), 7))
		f.set_glyph_texture_idx(0, cache_size, code, 0)
	f.fallbacks = [font_regular()]
	_fonts["dots"] = f
	return f

## 点の字の大きさ（1 点 = 2px）。
const DOT_SIZE := 16
