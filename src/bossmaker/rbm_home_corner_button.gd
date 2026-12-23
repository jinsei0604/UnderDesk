class_name RBMHomeCornerButton
extends Button
## ホーム右上のボタン（右から 言語・設定・BGM・アカウント）。
## 2026-12-07 ユーザーが案B を選んだ（「ボタンが簡素すぎる」→ 3 案から。試作 prototypes/home_buttons_2026-12-07/）:
## ドットのアイコン（上）と文字（下）のタイル、角に水色のかぎ（ホームのカードの枠と同じ形）。
## 色はホームの「挑戦する」と同じ紺と水色（RBMBattleHudStyle）。乗せると水色に光る。キーボード・パッドで選んだ時は白い枠。
## 大きさ: 試作の 84×64 は「余白がありすぎる」、120×100 は「でかすぎる」→ その間の 100×80（2026-12-07）。

const STYLE := preload("res://src/bossmaker/rbm_battle_hud_style.gd")
## 1 つの大きさ（論理の px。1280×720 の画面の上）
const SIZE := Vector2(100.0, 80.0)
## ボタンの間と、画面の端からの距離
const GAP := 8.0
const MARGIN := 16.0
## アイコンの大きさ（論理の px）。形は 22 の升目の上で決め、この大きさの升目で描き直す
const ICON_PX := 30
const FONT_SIZE := 15
## 角のかぎの長さと太さ
const ARM := 8.0
const ARM_WIDTH := 2.0

## アイコンの上の端・文字の帯（アイコンの下から下の端の少し上まで）の真ん中
const ICON_TOP := 10.0
const TEXT_TOP := 44.0
const TEXT_BOTTOM := 72.0

static var _icons := {}

## アイコンの種類（person・note・gear・globe）
var icon_kind := ""
## 2026-12-21 パソコンの世界のホーム: 絵と字は子の RBMDesktopHome.IconArt が描く（ここでは何も描かない）。
var desktop_look := false:
	set(v):
		desktop_look = v
		queue_redraw()
var _icon_tex: Texture2D

## slot: 右から何番目か（0 が一番右）
## アイコンと文字はこのボタンの _draw で、決まった場所に描く（Button の並べ方に任せると、文字の種類で高さが変わり
## タイルの高さが揃わなかった）。text はそのまま持つ（言語の切り替え・読み上げ・テストはこれを使う）。
## Button が描く文字は透明にし、clip_text で最小の大きさに文字の幅を入れない。
static func create(node_name: String, kind: String, slot: int) -> RBMHomeCornerButton:
	var b := RBMHomeCornerButton.new()
	b.name = node_name
	b.icon_kind = kind
	b._icon_tex = icon_texture(kind)
	b.clip_text = true
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = SIZE
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var right := -MARGIN - (SIZE.x + GAP) * slot
	b.offset_left = right - SIZE.x
	b.offset_right = right
	b.offset_top = MARGIN
	b.offset_bottom = MARGIN + SIZE.y
	b._apply_style()
	return b

func _apply_style() -> void:
	var m := Vector4(4, 4, 4, 4)
	var cyan := STYLE.CYAN
	begin_bulk_theme_override()
	add_theme_stylebox_override("normal", STYLE._box(Color(0.04, 0.08, 0.13, 0.88), Color(cyan, 0.18), 1, -1, m, 2))
	add_theme_stylebox_override("hover", STYLE._box(Color(cyan, 0.14), Color(cyan, 0.85), 1, -1, m, 2))
	add_theme_stylebox_override("pressed", STYLE._box(Color(cyan, 0.22), cyan, 1, -1, m, 2))
	add_theme_stylebox_override("hover_pressed", STYLE._box(Color(cyan, 0.22), cyan, 1, -1, m, 2))
	add_theme_stylebox_override("disabled", STYLE._box(Color(0.03, 0.05, 0.08, 0.7), Color(cyan, 0.08), 1, -1, m, 2))
	add_theme_stylebox_override("focus", STYLE._focus_ring())
	# Button が描く文字は透明（文字は _draw で描く）
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color", "font_outline_color"]:
		add_theme_color_override(key, Color(0, 0, 0, 0))
	add_theme_constant_override("outline_size", 0)
	add_theme_font_size_override("font_size", FONT_SIZE)
	end_bulk_theme_override()

## 角の水色のかぎ・アイコン・文字（乗せた時・押した時はかぎとアイコンが明るく）
func _draw() -> void:
	if desktop_look:
		return
	var mode := get_draw_mode()
	var lit := mode == DRAW_HOVER or mode == DRAW_PRESSED or mode == DRAW_HOVER_PRESSED
	var off := mode == DRAW_DISABLED
	var col := Color(STYLE.CYAN, 0.95 if lit else 0.55)
	var w := size.x
	var h := size.y
	var a := ARM
	var t := ARM_WIDTH
	for r in [Rect2(0, 0, a, t), Rect2(0, 0, t, a), Rect2(w - a, 0, a, t), Rect2(w - t, 0, t, a),
			Rect2(0, h - t, a, t), Rect2(0, h - a, t, a), Rect2(w - a, h - t, a, t), Rect2(w - t, h - a, t, a)]:
		draw_rect(r, col)
	if _icon_tex != null:
		var icon_col := Color(STYLE.MUTED, 0.35) if off else (STYLE.CYAN if lit else Color(STYLE.CYAN, 0.9))
		var isz := _icon_tex.get_size()
		draw_texture(_icon_tex, Vector2(roundf((w - isz.x) / 2.0), ICON_TOP), icon_col)
	var font := get_theme_font("font")
	var fs := get_theme_font_size("font_size")
	if font != null and not text.is_empty():
		var shown := atr(text)  # Button 自身が描く時と同じ訳し方
		var line_h := font.get_height(fs)
		var baseline := roundf(TEXT_TOP + (TEXT_BOTTOM - TEXT_TOP - line_h) / 2.0 + font.get_ascent(fs))
		var text_col := Color(STYLE.MUTED, 0.5) if off else STYLE.TEXT
		draw_string(font, Vector2(2, baseline), shown, HORIZONTAL_ALIGNMENT_CENTER, w - 4, fs, text_col)

## ドットのアイコン（白。色はボタンの icon_*_color で付ける）。種類ごとに 1 回だけ作る。
## 形は 22 の升目の上の式で決め、ICON_PX の升目の各ドットの真ん中がその形の中かで塗る。
static func icon_texture(kind: String) -> ImageTexture:
	if _icons.has(kind):
		return _icons[kind]
	var n := ICON_PX
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var k := 22.0 / n
	for y in n:
		for x in n:
			if _icon_has(kind, (x + 0.5) * k, (y + 0.5) * k):
				img.set_pixel(x, y, Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	_icons[kind] = tex
	return tex

## 22 の升目の上の点 (u, v) が、アイコンの形の中か
static func _icon_has(kind: String, u: float, v: float) -> bool:
	match kind:
		"person":
			# 頭（丸）と、肩から下（上の角を丸めた台形）
			if Vector2(u - 11.0, v - 7.0).length() <= 4.6:
				return true
			if v >= 13.0 and v < 21.0:
				var half := 6.0 if v < 14.0 else (7.0 if v < 15.0 else 8.0)
				return absf(u - 11.0) < half
			return false
		"note":
			# 2 つの八分音符をつないだ形（玉・棒・斜めの梁）
			if u >= 7.0 and u < 9.0 and v >= 5.0 and v < 17.0:
				return true
			if u >= 17.0 and u < 19.0 and v >= 3.0 and v < 15.0:
				return true
			if u >= 7.0 and u < 18.0:
				var top := 4.0 - floorf((u - 7.0) / 5.0)
				if v >= top and v < top + 3.0:
					return true
			for c: Vector2 in [Vector2(5.5, 17.0), Vector2(15.5, 15.0)]:
				var ex := (u - c.x) / 3.4
				var ey := (v - c.y) / 2.6
				if ex * ex + ey * ey <= 1.0:
					return true
			return false
		"gear":
			# 8 つの歯の歯車（真ん中に穴）
			var dx := u - 11.0
			var dy := v - 11.0
			var r := sqrt(dx * dx + dy * dy)
			var tooth := fmod(atan2(dy, dx) + TAU + PI / 8.0, PI / 4.0) < PI / 8.0
			return r <= (10.0 if tooth else 7.6) and r > 3.2
		"globe":
			# 地球（外の輪・縦の楕円・横の線 3 本）
			var dx := u - 11.0
			var dy := v - 11.0
			var r := sqrt(dx * dx + dy * dy)
			if r > 9.6:
				return false
			var ex := absf(dx) / 4.2
			var e := sqrt(ex * ex + (dy / 9.6) * (dy / 9.6))
			return r > 7.8 or absf(e - 1.0) < 0.17 or absf(dx) < 1.0 or absf(dy) < 0.9 or absf(absf(dy) - 5.2) < 0.75
	return false
