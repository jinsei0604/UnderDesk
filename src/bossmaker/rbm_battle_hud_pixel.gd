class_name RBMBattleHudPixel
extends RefCounted
## 戦闘画面の HUD の見た目「C ドット絵の窓」（2026-12-16 ユーザーが採用。デスクトップの 戦闘画面UI改善案_2026-12-16）。表示専用。
## 考え方（ユーザー）: 戦闘の前は未来的な「ボス戦を作る場所」、戦闘に入ったら「自分の作ったゲームの中に入る」。だから戦闘の中だけ
## 昔の RPG の青い窓とドットの字にする。挑戦の戦闘とクリアチェックの戦闘で使い、テストバトル（作っている途中）は今の見た目
## （rbm_battle_hud_style.gd）のまま。戦闘の後の結果の画面も今のまま（ゲームから出て戻ってきた区切り）。
##
## ドットの決まり: 1ドット = 論理座標の2px（U）。1280×720 で2倍、1920×1080 で3倍になり、どの大きさでもドットの太さがそろう。
## 字: 日本語と名前は PixelMplus12（12ドット）を 24px、小さい所は PixelMplus10（10ドット）を 20px（どちらも字のドットの整数倍）。
## 数字・英大文字の見出し（HP 6,100/7,000・TURN 2・ACTIVE など）は、ここで作る 5×7 のドットの字（digits()）を 16px。
## 字体の規約: PixelMplus は M+ FONT LICENSE（無料・商用可・改変可・配布可。licenses/LICENSES.txt に載せた）。
## 見本の撮影: C:\src\tools\claude-mc\battle_style_1216（skins.gd の C）。

const U := 2.0
const WIN_TOP := Color("2c3fa0")
const WIN_BOTTOM := Color("0b123d")
const WHITE := Color("f4f6ff")
const LIGHT := Color("a6b0dc")
const DARK := Color("04061a")
const YELLOW := Color("ffe25a")
const DIM := Color("6f79a8")
const HP_HI := Color("ffb39a")
const HP := Color("e04434")
const SP_HI := Color("c8ecff")
const SP := Color("3a8ee8")
const SP_CAPTION := Color("9fd8ff")
const TRAIL := Color("d9c04d")
const TRACK := Color("1a1a2e")
const AWAKENED_HI := Color("ffb6f2")
const AWAKENED := Color("c23ab0")
const AWAKENED_TEXT := Color("ffd6f1")
const HIDDEN_HI := Color("c3c9d4")
const HIDDEN := Color("6b7480")
const BOSS_TEXT := Color("ffb3a8")

const JP_SIZE := 24
const SMALL_SIZE := 20
const DIGIT_SIZE := 16
const FONT_BOLD := "res://assets_bossmaker/fonts/PixelMplus12-Bold.ttf"
const FONT_REGULAR := "res://assets_bossmaker/fonts/PixelMplus12-Regular.ttf"
const FONT_SMALL := "res://assets_bossmaker/fonts/PixelMplus10-Regular.ttf"

## 5×7 のドットの字（数字・英大文字・記号）。見本の skins.gd の BM と同じ形に、足りない字を足した。
const GLYPHS := {
	"0": [" ### ", "#   #", "#  ##", "# # #", "##  #", "#   #", " ### "], "1": ["  #  ", " ##  ", "  #  ", "  #  ", "  #  ", "  #  ", " ### "],
	"2": [" ### ", "#   #", "    #", "   # ", "  #  ", " #   ", "#####"], "3": ["#####", "   # ", "  #  ", "   # ", "    #", "#   #", " ### "],
	"4": ["   # ", "  ## ", " # # ", "#  # ", "#####", "   # ", "   # "], "5": ["#####", "#    ", "#### ", "    #", "    #", "#   #", " ### "],
	"6": ["  ## ", " #   ", "#    ", "#### ", "#   #", "#   #", " ### "], "7": ["#####", "    #", "   # ", "  #  ", " #   ", " #   ", " #   "],
	"8": [" ### ", "#   #", "#   #", " ### ", "#   #", "#   #", " ### "], "9": [" ### ", "#   #", "#   #", " ####", "    #", "   # ", " ##  "],
	"A": [" ### ", "#   #", "#   #", "#####", "#   #", "#   #", "#   #"], "B": ["#### ", "#   #", "#   #", "#### ", "#   #", "#   #", "#### "],
	"C": [" ### ", "#   #", "#    ", "#    ", "#    ", "#   #", " ### "], "D": ["#### ", "#   #", "#   #", "#   #", "#   #", "#   #", "#### "],
	"E": ["#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#####"], "F": ["#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#    "],
	"G": [" ### ", "#   #", "#    ", "# ###", "#   #", "#   #", " ####"], "H": ["#   #", "#   #", "#   #", "#####", "#   #", "#   #", "#   #"],
	"I": ["###", " # ", " # ", " # ", " # ", " # ", "###"], "J": ["  ###", "   # ", "   # ", "   # ", "   # ", "#  # ", " ##  "],
	"K": ["#   #", "#  # ", "# #  ", "##   ", "# #  ", "#  # ", "#   #"], "L": ["#    ", "#    ", "#    ", "#    ", "#    ", "#    ", "#####"],
	"M": ["#   #", "## ##", "# # #", "# # #", "#   #", "#   #", "#   #"], "N": ["#   #", "##  #", "# # #", "#  ##", "#   #", "#   #", "#   #"],
	"O": [" ### ", "#   #", "#   #", "#   #", "#   #", "#   #", " ### "], "P": ["#### ", "#   #", "#   #", "#### ", "#    ", "#    ", "#    "],
	"Q": [" ### ", "#   #", "#   #", "#   #", "# # #", "#  # ", " ## #"], "R": ["#### ", "#   #", "#   #", "#### ", "# #  ", "#  # ", "#   #"],
	"S": [" ####", "#    ", "#    ", " ### ", "    #", "    #", "#### "], "T": ["#####", "  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "  #  "],
	"U": ["#   #", "#   #", "#   #", "#   #", "#   #", "#   #", " ### "], "V": ["#   #", "#   #", "#   #", "#   #", "#   #", " # # ", "  #  "],
	"W": ["#   #", "#   #", "#   #", "# # #", "# # #", "## ##", "#   #"], "X": ["#   #", "#   #", " # # ", "  #  ", " # # ", "#   #", "#   #"],
	"Y": ["#   #", "#   #", " # # ", "  #  ", "  #  ", "  #  ", "  #  "], "Z": ["#####", "    #", "   # ", "  #  ", " #   ", "#    ", "#####"],
	"x": ["     ", "     ", "#   #", " # # ", "  #  ", " # # ", "#   #"],
	"/": ["    #", "    #", "   # ", "  #  ", " #   ", "#    ", "#    "], ",": ["  ", "  ", "  ", "  ", "  ", "##", " #"],
	".": ["  ", "  ", "  ", "  ", "  ", "##", "##"], ":": ["  ", "##", "##", "  ", "##", "##", "  "],
	"-": ["    ", "    ", "    ", "####", "    ", "    ", "    "], "+": ["     ", "  #  ", "  #  ", "#####", "  #  ", "  #  ", "     "],
	"?": [" ### ", "#   #", "    #", "   # ", "  #  ", "     ", "  #  "], "!": ["#", "#", "#", "#", "#", " ", "#"],
	"%": ["##   ", "##  #", "   # ", "  #  ", " #   ", "#  ##", "   ##"], "(": ["  #", " # ", "#  ", "#  ", "#  ", " # ", "  #"],
	")": ["#  ", " # ", "  #", "  #", "  #", " # ", "#  "], "▶": ["#   ", "##  ", "### ", "####", "### ", "##  ", "#   "],
	"≡": ["     ", "#####", "     ", "#####", "     ", "#####", "     "], "×": ["     ", "#   #", " # # ", "  #  ", " # # ", "#   #", "     "],
	" ": ["  ", "  ", "  ", "  ", "  ", "  ", "  "],
}

static var _fonts: Dictionary = {}
static var _digits: FontFile
static var _styles: Dictionary = {}
static var _icons: Dictionary = {}
static var _theme: Theme

# ---------------------------------------------------------------------------
# 字

## 名前・コマンド・見出し（PixelMplus12 の太字、24px）。
static func jp() -> Font:
	return _load(FONT_BOLD)

## 右上のボタンなど（PixelMplus12 の普通の太さ、24px）。
static func jp_regular() -> Font:
	return _load(FONT_REGULAR)

## 小さい所（PixelMplus10、20px）。技の一覧・ログ・詳細の窓・長くて入らない名前。
static func small() -> Font:
	return _load(FONT_SMALL)

static func _load(at: String) -> Font:
	var path := RBMDesktop.font_path(at)
	if not _fonts.has(path):
		_fonts[path] = load(path)
	return _fonts[path]

## 5×7 のドットの字（16px で2倍）。数字・英大文字・一部の記号だけ（ほかの字は無い。can_digits() で確かめてから使う）。
static func digits() -> FontFile:
	if _digits != null:
		return _digits
	var keys := GLYPHS.keys()
	var width := 0
	for ch in keys:
		width += (GLYPHS[ch][0] as String).length() + 1
	var image := Image.create(width, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	var font := FontFile.new()
	font.fixed_size = 8
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	font.allow_system_fallback = false
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	var cache := Vector2i(8, 0)
	font.set_cache_ascent(0, 8, 7.0)
	font.set_cache_descent(0, 8, 1.0)
	var x := 0
	for ch in keys:
		var rows: Array = GLYPHS[ch]
		var w := (rows[0] as String).length()
		for y in rows.size():
			var row: String = rows[y]
			for i in w:
				if row[i] == "#":
					image.set_pixel(x + i, y, Color.WHITE)
		var code := (ch as String).unicode_at(0)
		font.set_glyph_advance(0, 8, code, Vector2(w + 1, 0))
		font.set_glyph_offset(0, cache, code, Vector2(0, -7))
		font.set_glyph_size(0, cache, code, Vector2(w, 7))
		font.set_glyph_uv_rect(0, cache, code, Rect2(x, 0, w, 7))
		font.set_glyph_texture_idx(0, cache, code, 0)
		x += w + 1
	font.set_texture_image(0, cache, 0, image)
	_digits = font
	return _digits

## この文字がドットの字（digits()）だけで書けるか。
static func can_digits(text: String) -> bool:
	if text.is_empty():
		return false
	for ch in text:
		if not GLYPHS.has(ch):
			return false
	return true

## 文字の色・大きさ・字体と、右下へ1ドットの濃い影（どの字もこの影で読みやすくする）。同じ指定なら何もしない。
static func label(l: Label, font: Font, font_size: int, color: Color) -> void:
	var key := str(["px", font_size, color, font])
	if l.get_meta("hud_style", "") == key:
		return
	l.set_meta("hud_style", key)
	l.begin_bulk_theme_override()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", DARK)
	l.add_theme_constant_override("shadow_offset_x", int(U))
	l.add_theme_constant_override("shadow_offset_y", int(U))
	l.add_theme_constant_override("shadow_outline_size", 0)
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_constant_override("line_spacing", 2)
	l.end_bulk_theme_override()

## ドットの字で書ける見出しはドットの字（英語は大文字にする）、書けない時（日本語）は PixelMplus。
static func caption_font(text: String) -> Array:
	if can_digits(text.to_upper()):
		return [digits(), DIGIT_SIZE, text.to_upper()]
	return [jp_regular(), JP_SIZE, text]

## 長い名前は 24px（12ドット）→ 20px（10ドット）→「…」の順で、幅に収める。
static func fit(l: Label, width: float, color: Color, bold := true) -> void:
	var big := jp() if bold else jp_regular()
	if big.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, JP_SIZE).x <= width:
		label(l, big, JP_SIZE, color)
	else:
		label(l, small(), SMALL_SIZE, color)

## 1ドットの濃い影つきで文字を書く（部品の draw の中から）。
static func draw_text(ci: CanvasItem, font: Font, at: Vector2, text: String, font_size: int, color: Color) -> void:
	ci.draw_string(font, at + Vector2(U, U), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, DARK)
	ci.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

static func text_width(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x

## 数を3桁ごとに区切る。
static func commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

# ---------------------------------------------------------------------------
# 窓・行・額

static func snap(r: Rect2) -> Rect2:
	var p := (r.position / U).round() * U
	var e := (r.end / U).round() * U
	return Rect2(p, e - p)

## 窓を作る四角（[場所, 色]）。どれも重ならないように、縁は縁の所だけを塗る（2026-12-17 修正。前は「濃い線・白・薄い青・青」の
## 四角を重ねて塗っていたので、HUD が薄れて消える間・現れる間に下の白が透けて、窓が白っぽく見えた）。
static func window_parts(rect: Rect2, alpha := 0.93) -> Array:
	var r := snap(rect)
	var parts: Array = []
	_ring(parts, r.grow(U), DARK, true)
	_ring(parts, r, WHITE, true)
	_ring(parts, r.grow(-U), LIGHT, false)
	var inner := r.grow(-U * 2.0)
	if inner.size.x <= 0.0 or inner.size.y <= U:
		return parts
	# 段の数は窓の高さに合わせる（小さな窓は7段、大きな窓（ログ・詳細）も1段が約5ドット）。一番下の1ドットは影
	var bands := maxi(7, int(inner.size.y / (U * 5.0)))
	for k in bands:
		var y0 := inner.position.y + floorf(inner.size.y * k / bands / U) * U
		var y1 := inner.position.y + floorf(inner.size.y * (k + 1) / bands / U) * U if k < bands - 1 else inner.end.y - U
		var c := LIGHT.lerp(WIN_TOP.lerp(WIN_BOTTOM, float(k) / (bands - 1)), alpha)
		if y1 > y0:
			parts.append([Rect2(inner.position.x, y0, inner.size.x, y1 - y0), c])
		if k == bands - 1:
			parts.append([Rect2(inner.position.x, inner.end.y - U, inner.size.x, U), c.lerp(Color(0, 0, 0, 1), 0.35)])
	return parts

## 1ドットの縁。cut_corners: 内側の角も1ドット欠ける（欠けた所も縁の色で埋める）。
static func _ring(parts: Array, o: Rect2, color: Color, cut_corners: bool) -> void:
	if o.size.x < U * 2.0 or o.size.y < U * 2.0:
		return
	var w := Vector2(o.size.x - U * 2.0, U)
	var h := Vector2(U, o.size.y - U * 2.0)
	parts.append([Rect2(Vector2(o.position.x + U, o.position.y), w), color])
	parts.append([Rect2(Vector2(o.position.x + U, o.end.y - U), w), color])
	parts.append([Rect2(Vector2(o.position.x, o.position.y + U), h), color])
	parts.append([Rect2(Vector2(o.end.x - U, o.position.y + U), h), color])
	if cut_corners and o.size.x >= U * 4.0 and o.size.y >= U * 4.0:
		for x in [o.position.x + U, o.end.x - U * 2.0]:
			for y in [o.position.y + U, o.end.y - U * 2.0]:
				parts.append([Rect2(x, y, U, U), color])

## 青い窓（外の濃い線・白い縁・薄い縁・上から下へ7段の青）。
static func draw_window(ci: RID, rect: Rect2, alpha := 0.93) -> void:
	for part in window_parts(rect, alpha):
		RenderingServer.canvas_item_add_rect(ci, part[0], part[1])

## 窓の StyleBox（ボタン・札・詳細の窓・メニュー）。
class WindowBox extends StyleBox:
	var alpha := 0.93
	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		RBMBattleHudPixel.draw_window(to_canvas_item, rect, alpha)

## 選んでいる行（白く薄い地と黄色い1ドットの線）。左の inset は ▶ の場所として空ける。
class RowBox extends StyleBox:
	var fill := Color(1, 1, 1, 0.12)
	var edge := YELLOW
	var inset := 0.0
	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		var r := RBMBattleHudPixel.snap(Rect2(rect.position + Vector2(inset, 0), rect.size - Vector2(inset, 0)))
		RenderingServer.canvas_item_add_rect(to_canvas_item, r, fill)
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(r.position, Vector2(r.size.x, U)), edge)
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(r.position.x, r.end.y - U, r.size.x, U), edge)
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(r.position, Vector2(U, r.size.y)), edge)
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(r.end.x - U, r.position.y, U, r.size.y), edge)

## 顔の額（外の濃い線・白か黄色の1ドットの縁・中の地。上の帯は少し明るく）。中身の余白は2ドット。
class FaceBox extends StyleBox:
	var edge := WHITE
	var fill := Color("1a2050")
	var top_band := Color(0, 0, 0, 0)
	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		var r := RBMBattleHudPixel.snap(rect)
		# 重ねて塗らない（薄れて消える間に下の色が透けないように。window_parts と同じ）
		for ring in [[r, DARK], [r.grow(-U), edge]]:
			var o: Rect2 = ring[0]
			for side in [Rect2(o.position, Vector2(o.size.x, U)), Rect2(o.position.x, o.end.y - U, o.size.x, U), Rect2(o.position.x, o.position.y + U, U, o.size.y - U * 2.0), Rect2(o.end.x - U, o.position.y + U, U, o.size.y - U * 2.0)]:
				RenderingServer.canvas_item_add_rect(to_canvas_item, side, ring[1])
		var inner := r.grow(-U * 2.0)
		RenderingServer.canvas_item_add_rect(to_canvas_item, inner, fill)
		if top_band.a > 0.0:
			RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(inner.position, Vector2(inner.size.x, roundf(inner.size.y * 0.32 / U) * U)), top_band)

static func window_box(margin := Vector4(12, 6, 12, 6), alpha := 0.93) -> StyleBox:
	var key := "win" + str([margin, alpha])
	if not _styles.has(key):
		var box := WindowBox.new()
		box.alpha = alpha
		_margins(box, margin)
		_styles[key] = box
	return _styles[key]

static func row_box(margin: Vector4, inset := 0.0, strong := false) -> StyleBox:
	var key := "row" + str([margin, inset, strong])
	if not _styles.has(key):
		var box := RowBox.new()
		box.inset = inset
		if strong:
			box.fill = Color(1, 1, 1, 0.2)
		_margins(box, margin)
		_styles[key] = box
	return _styles[key]

static func empty_box(margin: Vector4) -> StyleBox:
	var key := "empty" + str(margin)
	if not _styles.has(key):
		var box := StyleBoxEmpty.new()
		_margins(box, margin)
		_styles[key] = box
	return _styles[key]

static func face_box(edge: Color, fill := Color("1a2050"), top_band := Color(0, 0, 0, 0), margin := Vector4(U * 2.0, U * 2.0, U * 2.0, U * 2.0)) -> StyleBox:
	var key := "face" + str([edge, fill, top_band, margin])
	if not _styles.has(key):
		var box := FaceBox.new()
		box.edge = edge
		box.fill = fill
		box.top_band = top_band
		_margins(box, margin)
		_styles[key] = box
	return _styles[key]

## 小さな札（覚醒 残りN など）: 額と同じ作りで、余白は字に合わせる。
static func tag_box(edge: Color, fill: Color) -> StyleBox:
	return face_box(edge, fill, Color(0, 0, 0, 0), Vector4(U * 4.0, U, U * 3.0, U))

## 技の説明の欄（上に点線、中は窓の地のまま）。
class DetailBox extends StyleBox:
	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		var x := rect.position.x
		var y := roundf(rect.position.y / U) * U
		while x < rect.end.x:
			RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(x, y, U, U), LIGHT)
			x += U * 2.0

static func detail_box() -> StyleBox:
	if not _styles.has("detail"):
		var box := DetailBox.new()
		_margins(box, Vector4(U * 4.0, U * 6.0, U * 4.0, U * 2.0))
		_styles["detail"] = box
	return _styles["detail"]

static func _margins(box: StyleBox, m: Vector4) -> void:
	box.content_margin_left = m.x
	box.content_margin_top = m.y
	box.content_margin_right = m.z
	box.content_margin_bottom = m.w

## 窓の部品に付ける印: 窓の濃い線は欄の外へ1ドット出る（window_parts）。画面全体を覆う演出が、線まで一緒に隠すために読む
## （rbm_musha_ink_director.gd の _collect_hud_rects）。Panel とボタンでない札にも付ける（付けないと、覆われずに残る）。
const EDGE_META := "hud_edge"

## 窓の Panel（ボスの欄・行動順・味方の欄・コマンドの欄・メニューの欄）。朽ちた機械武者の全体攻撃の墨の黒に沈む画面が Panel とボタンから
## UI欄の範囲を集めるので Panel にしてある（rbm_musha_ink_director.gd の _collect_hud_rects）。accent はコマンドを選べる時。
class WindowPanel extends Panel:
	var accent := false:
		set(value):
			if accent != value:
				accent = value
				queue_redraw()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_meta(EDGE_META, U)
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	func _draw() -> void:
		RBMBattleHudPixel.draw_window(get_canvas_item(), Rect2(Vector2.ZERO, size))

static func panel(parent: Control, rect: Rect2, node_name: String) -> WindowPanel:
	var p := WindowPanel.new()
	p.name = node_name
	parent.add_child(p)
	p.position = rect.position
	p.size = rect.size
	return p

## 窓の見出し（ドットの字、薄い色）。
static func caption(parent: Control, text: String, at: Vector2, node_name: String) -> Label:
	var l := Label.new()
	l.name = node_name
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label(l, digits(), DIGIT_SIZE, LIGHT)
	parent.add_child(l)
	l.position = at
	return l

## ボタン。kind: "row"（コマンド・技・対象・メニューの中: ふだんは字だけ、乗せた・選んだ時は黄色い枠と左の ▶）、
## "window"（右上の速さ・LOG・メニュー、詳細の窓の閉じる: ふだんから小さな窓）。
static func button(b: Button, kind: String, font: Font, font_size: int, margin: Vector4, inset := 0.0) -> void:
	var key := str(["px", kind, font_size, margin, inset, font])
	if b.get_meta("hud_style", "") == key:
		return
	b.set_meta("hud_style", key)
	b.set_meta("px_kind", kind)
	b.begin_bulk_theme_override()
	if kind == "window":
		b.set_meta(EDGE_META, U)
		var win := window_box(margin)
		b.add_theme_stylebox_override("normal", win)
		b.add_theme_stylebox_override("disabled", win)
		var lit := _lit_window(margin)
		b.add_theme_stylebox_override("hover", lit)
		b.add_theme_stylebox_override("pressed", lit)
		b.add_theme_stylebox_override("hover_pressed", lit)
		b.add_theme_stylebox_override("focus", _focus_outline())
	else:
		var plain := empty_box(margin)
		b.add_theme_stylebox_override("normal", plain)
		b.add_theme_stylebox_override("disabled", plain)
		var lit := row_box(margin, inset)
		b.add_theme_stylebox_override("hover", lit)
		b.add_theme_stylebox_override("hover_pressed", row_box(margin, inset, true))
		b.add_theme_stylebox_override("pressed", row_box(margin, inset, true))
		b.add_theme_stylebox_override("focus", _focus_row(inset))
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", font_size)
	# 字は Button に描かせず（透明）、影つきで自分で描く（Button には字の影の設定が無い）。大きさの計算は Button のまま。
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(k, Color(0, 0, 0, 0))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
	b.add_theme_constant_override("outline_size", 0)
	for k in ["icon_normal_color", "icon_focus_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.4))
	b.end_bulk_theme_override()
	if not b.has_meta("px_text"):
		b.set_meta("px_text", true)
		b.draw.connect(_draw_button_text.bind(b))
	b.queue_redraw()

## ボタンの字（1ドットの影つき）。位置は Button の決まり（左の余白・アイコン・間・揃え・上下の中央）に合わせる。
## 字の色: 押せない時は薄く。meta "px_text_color" があればその色（戦闘の速さの 2x など）。
## meta "px_show" があれば、text の代わりにその字を描く（残りの字は行の中の別の場所に出す時。SP が足りない技の行）。
static func _draw_button_text(b: Button) -> void:
	var text := str(b.get_meta("px_show", b.text))
	if text.is_empty():
		return
	var font := b.get_theme_font("font")
	var font_size := b.get_theme_font_size("font_size")
	var style := b.get_theme_stylebox("normal")
	var icon_w := 0.0
	if b.icon != null:
		icon_w = b.icon.get_width() + b.get_theme_constant("h_separation")
	var inner := Rect2(Vector2(style.content_margin_left, style.content_margin_top), b.size - Vector2(style.content_margin_left + style.content_margin_right, style.content_margin_top + style.content_margin_bottom))
	var width := maxf(1.0, inner.size.x - icon_w)
	var key := str([text, font, font_size, width, b.autowrap_mode, b.text_overrun_behavior])
	var cached: Array = b.get_meta("px_text_cache", [])
	var shaped: RefCounted
	if cached.size() == 2 and cached[0] == key:
		shaped = cached[1]
	elif b.autowrap_mode != TextServer.AUTOWRAP_OFF:
		var para := TextParagraph.new()
		para.add_string(text, font, font_size)
		para.width = width
		para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		shaped = para
		b.set_meta("px_text_cache", [key, para])
	else:
		var line := TextLine.new()
		line.add_string(text, font, font_size)
		if b.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
			line.width = width
			line.text_overrun_behavior = b.text_overrun_behavior
		shaped = line
		b.set_meta("px_text_cache", [key, line])
	var size: Vector2 = shaped.get_size()
	# 字の前に付ける小さな絵（meta "px_icon"。メニューの ≡ など）。字と一緒に1つのかたまりとして揃える（Button の icon は
	# 左の端に付くので、真ん中揃えの時に字と離れる）。
	var px_icon: Texture2D = b.get_meta("px_icon") if b.has_meta("px_icon") else null
	var lead := 0.0
	if px_icon != null:
		lead = px_icon.get_width() + U * 3.0
	var x := inner.position.x + icon_w + lead
	if b.alignment == HORIZONTAL_ALIGNMENT_CENTER:
		x = inner.position.x + (inner.size.x - icon_w - lead - size.x) * 0.5 + icon_w + lead
	elif b.alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		x = inner.end.x - size.x
	var at := Vector2(roundf(x / U) * U, roundf((inner.position.y + (inner.size.y - size.y) * 0.5) / U) * U)
	var color: Color = DIM if b.disabled else b.get_meta("px_text_color", WHITE)
	if px_icon != null:
		var ip := Vector2(at.x - lead, roundf((inner.position.y + (inner.size.y - px_icon.get_height()) * 0.5) / U) * U)
		b.draw_texture(px_icon, ip, Color(1, 1, 1, 0.4) if b.disabled else Color.WHITE)
	shaped.draw(b.get_canvas_item(), at + Vector2(U, U), DARK)
	shaped.draw(b.get_canvas_item(), at, color)

static func _lit_window(margin: Vector4) -> StyleBox:
	var key := "litwin" + str(margin)
	if not _styles.has(key):
		var box := LitWindowBox.new()
		_margins(box, margin)
		_styles[key] = box
	return _styles[key]

## 乗せた・押した時の窓（中を少し明るく、縁を黄色に）。
class LitWindowBox extends StyleBox:
	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		RBMBattleHudPixel.draw_window(to_canvas_item, rect)
		var r := RBMBattleHudPixel.snap(rect)
		RenderingServer.canvas_item_add_rect(to_canvas_item, r.grow(-U * 2.0), Color(1, 1, 1, 0.1))
		for side in [Rect2(r.position, Vector2(r.size.x, U)), Rect2(r.position.x, r.end.y - U, r.size.x, U), Rect2(r.position, Vector2(U, r.size.y)), Rect2(r.end.x - U, r.position.y, U, r.size.y)]:
			RenderingServer.canvas_item_add_rect(to_canvas_item, side, YELLOW)

## キーボード・パッドで選んでいる時（窓のボタン）: 外側に1ドットの黄色い線。
static func _focus_outline() -> StyleBox:
	if not _styles.has("focus_outline"):
		var box := OutlineBox.new()
		_styles["focus_outline"] = box
	return _styles["focus_outline"]

class OutlineBox extends StyleBox:
	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		var r := RBMBattleHudPixel.snap(rect).grow(U * 2.0)
		for side in [Rect2(r.position, Vector2(r.size.x, U)), Rect2(r.position.x, r.end.y - U, r.size.x, U), Rect2(r.position, Vector2(U, r.size.y)), Rect2(r.end.x - U, r.position.y, U, r.size.y)]:
			RenderingServer.canvas_item_add_rect(to_canvas_item, side, YELLOW)

## キーボード・パッドで選んでいる時（行のボタン）: 乗せた時と同じ黄色い枠（▶ は draw_cursor で足す）。
static func _focus_row(inset: float) -> StyleBox:
	var key := "focusrow" + str(inset)
	if not _styles.has(key):
		var box := RowBox.new()
		box.inset = inset
		box.fill = Color(1, 1, 1, 0.0)
		_styles[key] = box
	return _styles[key]

## 右向きの ▶（濃い影つき）。p は左の先の中心。
static func draw_cursor(ci: CanvasItem, p: Vector2, color := WHITE) -> void:
	var at := (p / U).round() * U
	for y in range(-4, 5):
		var w := 5 - absi(y)
		ci.draw_rect(Rect2(at.x - U, at.y + y * U, (w + 1) * U, U), DARK)
	for y in range(-4, 5):
		var w := 5 - absi(y)
		ci.draw_rect(Rect2(at.x, at.y + y * U, maxi(1, w - 1) * U, U), color)

## 下向きの ▼（行動を選んでいる味方の頭の上）。p は下の先。
static func draw_down_cursor(ci: CanvasItem, p: Vector2, color := YELLOW) -> void:
	var at := (p / U).round() * U
	for y in range(0, 5):
		var w := 4 - y
		ci.draw_rect(Rect2(at.x - (w + 1) * U, at.y - (y + 1) * U, (w * 2 + 3) * U, U * 2.0), DARK)
	for y in range(0, 5):
		var w := 4 - y
		ci.draw_rect(Rect2(at.x - w * U, at.y - (y + 1) * U - U, (w * 2 + 1) * U, U), color)

## 点線（横）。
static func draw_dots(ci: CanvasItem, from: Vector2, length: float, color := LIGHT) -> void:
	var x := 0.0
	while x < length:
		ci.draw_rect(Rect2(from.x + x, from.y, U, U), color)
		x += U * 2.0

## 点線（縦）。
static func draw_vdots(ci: CanvasItem, from: Vector2, length: float, color := LIGHT) -> void:
	var y := 0.0
	while y < length:
		ci.draw_rect(Rect2(from.x, from.y + y, U, U), color)
		y += U * 2.0

## 区切りのあるバー（3ドットの塊と1ドットのすき間）。ratio は今の量、trail は減った分の残り（黄色）。
## 塊の数で決まるバーの幅（塊 n 個 = 4n-1 ドット）。width 以下で一番広い幅。
static func bar_width(width: float) -> float:
	return maxf(1.0, floorf((width + U) / (U * 4.0))) * U * 4.0 - U

static func draw_bar(ci: CanvasItem, rect: Rect2, ratio: float, trail: float, hi: Color, lo: Color) -> void:
	var r := snap(rect)
	var seg := U * 3.0
	var step := U * 4.0
	var n := maxi(1, int((r.size.x + U) / step))
	# 下地は塊の並びと同じ幅（右の端に半端な下地を残さない）
	r.size.x = n * step - U
	ci.draw_rect(r.grow(U), DARK)
	ci.draw_rect(r, TRACK)
	for k in n:
		var x := r.position.x + k * step
		var t := float(k + 1) / n
		var filled := t <= ratio + 0.0001 or (k == 0 and ratio > 0.0)
		var color: Color
		if filled:
			color = lo
		elif t <= trail + 0.0001:
			color = TRAIL
		else:
			continue
		ci.draw_rect(Rect2(x, r.position.y, seg, r.size.y), color)
		if filled:
			ci.draw_rect(Rect2(x, r.position.y, seg, U), hi)

# ---------------------------------------------------------------------------
# 絵

## 属性の印（5ドットの四角に影と光。10px）。
static func attribute_mark(attribute: String) -> Texture2D:
	var color: Color = RBMPartyRosterKit.attribute_color(attribute) if not attribute.is_empty() else LIGHT
	var key := "mark" + color.to_html()
	if not _icons.has(key):
		var img := Image.create(6, 6, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		img.fill_rect(Rect2i(1, 1, 5, 5), DARK)
		img.fill_rect(Rect2i(0, 0, 5, 5), color)
		img.fill_rect(Rect2i(1, 1, 2, 1), color.lightened(0.6))
		img.resize(12, 12, Image.INTERPOLATE_NEAREST)
		_icons[key] = ImageTexture.create_from_image(img)
	return _icons[key]

const ICON_ART := {
	"attack": [".........kk", "........kwk", ".......kwgk", "......kwgk.", ".....kwgk..", ".k..kwgk...", ".kykwgk....", "..kygk.....", ".kbkyk.....", "kbk.kk.....", "kk........."],
	"skill": [".....k.....", "....kyk....", "....kyk....", "...kywyk...", ".kkywwwykk.", "kyywwwwwyyk", ".kkywwwykk.", "...kywyk...", "....kyk....", "....kyk....", ".....k....."],
	"defend": ["kkkkkkkkkkk", "kyyyyyyyyyk", "kyllsysssyk", "kyllsysssyk", "kyyyyyyyyyk", "kyllsysssyk", ".kylsyssyk.", ".kylsyssyk.", "..kysysyk..", "...kyyyk...", "....kkk...."],
	"back": ["...........", "....k......", "...kwk.....", "..kwwkkkkk.", ".kwwwwwwwwk", "kwwwwwwwwwk", ".kwwwwwwwwk", "..kwwkkkkk.", "...kwk.....", "....k......", "..........."],
	"restart": ["...kkkkk...", "..kwwwwwk..", ".kwkkkkkwk.", "kwk.....kwk", "kwk.....kk.", "kwk..kkkkkk", "kwk...kwwk.", ".kwk...kwk.", "..kwkkkkwk.", "...kwwwwk..", "....kkkk..."],
	"menu_small": ["wwwwww", "......", "......", "wwwwww", "......", "......", "wwwwww"],
	"menu": ["...........", "kkkkkkkkkkk", "kwwwwwwwwwk", "kkkkkkkkkkk", "kwwwwwwwwwk", "kkkkkkkkkkk", "kwwwwwwwwwk", "kkkkkkkkkkk", "...........", "...........", "..........."],
}
const ICON_COLORS := {
	"k": Color("04061a"), "w": Color("f4f6ff"), "g": Color("a6b0dc"), "y": Color("ffd75a"), "b": Color("7a4a24"),
	"l": Color("dfe8f8"), "s": Color("8ea6c8"),
}

## コマンドの小さな絵（11ドット、22px）。
static func icon(kind: String) -> ImageTexture:
	if _icons.has(kind):
		return _icons[kind]
	var rows: Array = ICON_ART.get(kind, ICON_ART["back"])
	var w := (rows[0] as String).length()
	# 影（右下へ1ドット）を入れる分だけ大きく作る
	var img := Image.create(w + 1, rows.size() + 1, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var shadow := kind == "menu_small"
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if ICON_COLORS.has(row[x]):
				if shadow:
					img.set_pixel(x + 1, y + 1, DARK)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if ICON_COLORS.has(row[x]):
				img.set_pixel(x, y, ICON_COLORS[row[x]])
	if not shadow:
		img.crop(w, rows.size())
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	_icons[kind] = ImageTexture.create_from_image(img)
	return _icons[kind]

# ---------------------------------------------------------------------------
# 詳細の窓・ログの窓の中身（ラベル・区切り・スクロールの棒）の見た目

static func theme() -> Theme:
	if _theme != null:
		RBMDesktop.refresh_theme_fonts(_theme)
		return _theme
	var t := Theme.new()
	t.default_font = small()
	t.default_font_size = SMALL_SIZE
	t.set_color("font_color", "Label", WHITE)
	t.set_color("font_shadow_color", "Label", DARK)
	t.set_constant("shadow_offset_x", "Label", int(U))
	t.set_constant("shadow_offset_y", "Label", int(U))
	t.set_constant("line_spacing", "Label", 2)
	t.set_font_size("font_size", "Label", SMALL_SIZE)
	t.set_font("font", "Label", small())
	var sep := DotsBox.new()
	t.set_stylebox("separator", "HSeparator", sep)
	t.set_constant("separation", "HSeparator", 12)
	_scroll_theme(t, "VScrollBar")
	_scroll_theme(t, "HScrollBar")
	_theme = t
	return _theme

class DotsBox extends StyleBox:
	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		var y := roundf(rect.get_center().y / U) * U
		var x := rect.position.x
		while x < rect.end.x:
			RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(x, y, U, U), LIGHT)
			x += U * 2.0

static func _scroll_theme(t: Theme, type: String) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(DARK, 0.6)
	track.content_margin_left = 4
	track.content_margin_right = 4
	var grab := StyleBoxFlat.new()
	grab.bg_color = LIGHT
	grab.border_color = DARK
	grab.set_border_width_all(int(U))
	var grab_lit := grab.duplicate() as StyleBoxFlat
	grab_lit.bg_color = WHITE
	t.set_stylebox("scroll", type, track)
	t.set_stylebox("scroll_focus", type, track)
	t.set_stylebox("grabber", type, grab)
	t.set_stylebox("grabber_highlight", type, grab_lit)
	t.set_stylebox("grabber_pressed", type, grab_lit)

## スクロールの棒（メニューの REWIND の列など、テーマの外にある物）。
static func style_scrollbar(bar: ScrollBar) -> void:
	if bar == null:
		return
	var t := theme()
	var type := "VScrollBar" if bar is VScrollBar else "HScrollBar"
	for k in ["scroll", "scroll_focus", "grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(k, t.get_stylebox(k, type))
