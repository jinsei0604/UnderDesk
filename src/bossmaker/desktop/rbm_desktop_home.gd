class_name RBMDesktopHome
extends Control
## ホーム（2026-12-21 ユーザー決定「パソコンとカセットの世界」のホーム案A）。パソコンのデスクトップの上に、
## 挑戦・ボス作成の2つの窓、下におしらせ・つづきの窓、右にアイコンの列（アカウント・挑戦状・図鑑・BGM・設定・言語・終了）。
## 寸法は試作（640×360 のドット、MC_決定版\06_パソコンとカセットの世界\5_ホーム・アカウント・BGM\01_ホーム.png）と同じ。
## 押す所は今までの部品のまま: 2つの窓＝RBMHomeMonitorPanel（desktop_style）、右の列＝RBMHomeCornerButton と
## QuitGameButton（RBMDesktopHome.style_icon_button で絵を付ける）、帯の「ガイド」。この Control は絵と字を描き、
## つづきの行（HomeContinueButton）だけを持つ。

signal continue_pressed(stage_id: String)

const K := RBMDesktop.K
const CHALLENGE_WINDOW := Rect2(14, 30, 272, 258)
const CREATE_WINDOW := Rect2(298, 30, 272, 258)
const NEWS_WINDOW := Rect2(14, 300, 272, 50)
const CONTINUE_WINDOW := Rect2(298, 300, 272, 50)
## 右の列の1つ（試作の dic: 32×32 の絵の下に字）。x は列の左、幅 60 ドット。
const ICON_LEFT := 576.0
const ICON_WIDTH := 60.0
const ICON_HEIGHT := 48.0
## 体験版は6つ（2026-12-30 に「図鑑」を足した）
const ICON_TOPS := {"account": 34.0, "book": 87.0, "bgm": 140.0, "gear": 193.0, "lang": 246.0, "power": 300.0}
## 挑戦状のアイコンがある時（製品版、2026-12-24）: 7つを同じ間で並べる
const ICON_TOPS_WITH_LETTER := {"account": 22.0, "letter": 70.0, "book": 118.0, "bgm": 166.0, "gear": 214.0, "lang": 262.0, "power": 310.0}
const ART_DIR := "res://assets_bossmaker/ui/desktop/"
const RED_BUTTON := Color("c9473a")
const RED_HI := Color("e0796a")
const RED_LO := Color("5f2218")
const RED_TEXT := Color("fff1dc")
const DESC := Color("6b6355")

## 手前の窓（見出しが赤茶）。マウスを乗せた窓が手前になる。ふだんは挑戦。
var active := "challenge":
	set(v):
		if active != v:
			active = v
			queue_redraw()
var hover := "":
	set(v):
		if hover != v:
			hover = v
			queue_redraw()
var pressed_window := "":
	set(v):
		if pressed_window != v:
			pressed_window = v
			queue_redraw()
## おしらせの文（RBMHomeNews が入れる）
var news_text := "":
	set(v):
		news_text = v
		queue_redraw()
## つづき（RBMHomeNews.continue_entry()。空ならまだ無い）
var continue_entry: Dictionary = {}:
	set(v):
		continue_entry = v
		_refresh_continue()

var _challenge_art: Texture2D
var _create_art: Texture2D
var _continue_button: Button
var _continue_face: Texture2D

func _init() -> void:
	name = "DesktopHome"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_meta("desktop_skip", true)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_challenge_art = load(ART_DIR + "home_challenge_art.png") as Texture2D
	_create_art = load(ART_DIR + "home_create_art.png") as Texture2D
	_continue_button = Button.new()
	_continue_button.name = "HomeContinueButton"
	_continue_button.flat = true
	_continue_button.focus_mode = Control.FOCUS_ALL
	_continue_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var r := Rect2(CONTINUE_WINDOW.position + Vector2(4, 18), Vector2(CONTINUE_WINDOW.size.x - 8, 28))
	_continue_button.position = r.position * K
	_continue_button.size = r.size * K
	var empty := StyleBoxEmpty.new()
	var hover_box := StyleBoxFlat.new()
	hover_box.bg_color = Color(RBMDesktop.PH, 0.7)
	for state in ["normal", "disabled"]:
		_continue_button.add_theme_stylebox_override(state, empty)
	for state in ["hover", "pressed", "hover_pressed"]:
		_continue_button.add_theme_stylebox_override(state, hover_box)
	_continue_button.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		_continue_button.add_theme_color_override(key, Color(0, 0, 0, 0))
	_continue_button.pressed.connect(func():
		if not continue_entry.is_empty():
			continue_pressed.emit(str(continue_entry.get("stage_id", ""))))
	_continue_button.mouse_entered.connect(queue_redraw)
	_continue_button.mouse_exited.connect(queue_redraw)
	add_child(_continue_button)
	_refresh_continue()

## 挑戦・ボス作成の窓の、押す所（ゲームの px）。
static func window_rect(which: String) -> Rect2:
	var m := CHALLENGE_WINDOW if which == "challenge" else CREATE_WINDOW
	return Rect2(m.position * K, m.size * K)

## 右の列のボタンの場所（ゲームの px）。
static func icon_rect(kind: String) -> Rect2:
	var tops := ICON_TOPS_WITH_LETTER if RBMAuthorChallenges.is_available() else ICON_TOPS
	return Rect2(Vector2(ICON_LEFT, float(tops[kind])) * K, Vector2(ICON_WIDTH, ICON_HEIGHT) * K)

func _refresh_continue() -> void:
	_continue_face = null
	if not continue_entry.is_empty():
		var asset := RBMVisualAssets.boss_asset(str(continue_entry.get("appearance_id", "")))
		_continue_face = RBMAvatar.texture(asset) if RBMAvatar.is_known(asset) else null
	if is_instance_valid(_continue_button):
		_continue_button.disabled = continue_entry.is_empty()
		_continue_button.mouse_default_cursor_shape = Control.CURSOR_ARROW if continue_entry.is_empty() else Control.CURSOR_POINTING_HAND
		_continue_button.tooltip_text = continue_text()
	queue_redraw()

## つづきの行の文（「翠の竜王　12/18 に直したところから」）。room（px）を渡すと、日付が残るように名前の方を短くして入れる。
func continue_text(room: float = INF) -> String:
	if continue_entry.is_empty():
		return tr("作りかけのカセットはありません")
	var unix := int(continue_entry.get("updated_unix_time", 0))
	var name_text := str(continue_entry.get("boss_name", "")).strip_edges()
	if name_text.is_empty():
		name_text = tr("無名")
	if unix <= 0:
		return RBMDesktop.fit_name(func(shown: String) -> String: return tr("%s　のつづきから") % shown, name_text, room)
	var d := Time.get_datetime_dict_from_unix_time(unix + _utc_offset_seconds())
	return RBMDesktop.fit_name(func(shown: String) -> String: return tr("%s　%d/%d に直したところから") % [shown, int(d.month), int(d.day)], name_text, room)

static func _utc_offset_seconds() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_continue()

# -----------------------------------------------------------------------------
# 描く
# -----------------------------------------------------------------------------

func _draw() -> void:
	_draw_main_window("challenge", CHALLENGE_WINDOW, tr("挑戦"), tr("みんなのカセットで遊ぶ"), tr("挑戦する"), _challenge_art)
	_draw_main_window("create", CREATE_WINDOW, tr("ボス作成"), tr("カセットを作って公開する"), tr("作成する"), _create_art)
	# おしらせ
	RBMDesktop.window(self, NEWS_WINDOW.position.x, NEWS_WINDOW.position.y, NEWS_WINDOW.size.x, NEWS_WINDOW.size.y, tr("おしらせ"), false)
	fit_line(self, NEWS_WINDOW.position.x + 12, NEWS_WINDOW.position.y + 24, NEWS_WINDOW.size.x - 24, news_text, RBMDesktop.PX)
	# つづき
	var cw := CONTINUE_WINDOW
	RBMDesktop.window(self, cw.position.x, cw.position.y, cw.size.x, cw.size.y, tr("つづき"), false)
	var text_x := cw.position.x + 12
	if _continue_face != null:
		var face := Rect2(Vector2(cw.position.x + 8, cw.position.y + 21) * K, Vector2(24, 22) * K)
		RBMDesktop.rect(self, cw.position.x + 7, cw.position.y + 20, 26, 24, RBMDesktop.PX)
		draw_texture_rect(_continue_face, face, false)
		text_x = cw.position.x + 40
	var empty := continue_entry.is_empty()
	var right := cw.position.x + cw.size.x - (22 if not empty else 12)
	fit_line(self, text_x, cw.position.y + 24, right - text_x, continue_text((right - text_x) * RBMDesktop.K), DESC if empty else RBMDesktop.PX)
	if not empty:
		RBMDesktop.draw_icon(self, "R", cw.position.x + cw.size.x - 16, cw.position.y + 26, RBMDesktop.PT)

func _draw_main_window(which: String, w: Rect2, title: String, desc: String, button_text: String, art: Texture2D) -> void:
	var x := w.position.x
	var y := w.position.y
	RBMDesktop.window(self, x, y, w.size.x, w.size.y, title, active == which)
	RBMDesktop.inset(self, x + 8, y + 20, 256, 168)
	if art != null:
		draw_texture_rect(art, Rect2(Vector2(x + 10, y + 22) * K, Vector2(252, 164) * K), false)
	# 大きな名前と短い説明（英語で入らない時は説明を小さく、それでも入らなければ名前も小さく）
	var title_size := 24
	var desc_size := 12
	var room := w.size.x - 24
	var tw := _measure(title, title_size, true)
	var dw := _measure(desc, desc_size, false)
	if tw + 8 + dw > room:
		desc_size = 10
		dw = _measure(desc, desc_size, false)
	if tw + 8 + dw > room:
		title_size = 18
		tw = _measure(title, title_size, true)
	RBMDesktop.draw_text(self, x + 12, y + 194 + (24 - title_size) / 2.0, title, title_size, RBMDesktop.PX, true)
	RBMDesktop.draw_text(self, x + 12 + tw + 8, y + 199 + (12 - desc_size) / 2.0, desc, desc_size, DESC)
	# 押すボタン（挑戦は赤、ボス作成は灰色）
	var red := which == "challenge"
	var bx := x + 10
	var by := y + 226
	var bw := 252.0
	var bh := 22.0
	var lit := hover == which
	var down := pressed_window == which
	var fill: Color = RED_BUTTON if red else RBMDesktop.PF
	var hi: Color = RED_HI if red else RBMDesktop.PH
	var lo: Color = RED_LO if red else RBMDesktop.PD
	if lit:
		fill = fill.lightened(0.12)
	RBMDesktop.rect(self, bx - 1, by - 1, bw + 2, bh + 2, RBMDesktop.PX)
	if down:
		RBMDesktop.bevel(self, bx, by, bw, bh, fill.darkened(0.08), lo, hi, 2)
	else:
		RBMDesktop.bevel(self, bx, by, bw, bh, fill, hi, lo, 2)
	var text_color: Color = RED_TEXT if red else RBMDesktop.PX
	var btw := _measure(button_text, 12, true)
	var shift := 1.0 if down else 0.0
	RBMDesktop.draw_text(self, bx + (bw - btw) / 2.0 - 7 + shift, by + (bh - 12) / 2.0 + shift, button_text, 12, text_color, true)
	RBMDesktop.draw_icon(self, "R", bx + (bw + btw) / 2.0 + shift, by + (bh - 9) / 2.0 + shift, text_color)

## 字の幅（試作のドット）。
static func _measure(text: String, size_mock: int, bold: bool) -> float:
	var font := RBMDesktop.font_for(size_mock, bold)
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_mock * K).x / K

## 1行に収める（入らなければ 10 の大きさ、それでも入らなければ末尾を「…」）。
static func fit_line(ci: CanvasItem, x: float, y: float, width: float, text: String, color: Color) -> void:
	if text.is_empty():
		return
	var size_mock := 12
	if _measure(text, 12, false) > width:
		size_mock = 10
	var shown := text
	while shown.length() > 1 and _measure(shown, size_mock, false) > width:
		shown = shown.substr(0, shown.length() - 2) + "…"
	RBMDesktop.draw_text(ci, x, y + (12 - size_mock) / 2.0, shown, size_mock, color)

# -----------------------------------------------------------------------------
# 右の列のアイコン（今あるボタンに絵を付ける）
# -----------------------------------------------------------------------------

## ボタン（RBMHomeCornerButton・QuitGameButton）を右の列の1つにする: 枠と字を消して、上に絵と字を描く子を付ける。
static func style_icon_button(b: Button, kind: String) -> void:
	var r := icon_rect(kind)
	b.set_anchors_preset(Control.PRESET_TOP_LEFT)
	b.grow_horizontal = Control.GROW_DIRECTION_END
	b.grow_vertical = Control.GROW_DIRECTION_END
	b.custom_minimum_size = Vector2.ZERO
	b.position = r.position
	b.size = r.size
	b.offset_left = r.position.x
	b.offset_top = r.position.y
	b.offset_right = r.end.x
	b.offset_bottom = r.end.y
	b.icon = null
	b.clip_text = true
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("desktop_styles", true)
	b.begin_bulk_theme_override()
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(state, empty)
	b.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color", "font_outline_color"]:
		b.add_theme_color_override(key, Color(0, 0, 0, 0))
	b.end_bulk_theme_override()
	if b is RBMHomeCornerButton:
		(b as RBMHomeCornerButton).desktop_look = true
	var old := b.get_node_or_null("DesktopIcon")
	if old != null:
		old.queue_free()
	var art := IconArt.new()
	art.kind = kind
	b.add_child(art)

## 右の列の1つの絵と字（試作の dic）。親のボタンの状態（乗せた・押した・フォーカス）で字の下に赤茶の帯。
class IconArt:
	extends Control
	var kind := ""
	var _tex: Texture2D
	var _button: Button

	func _init() -> void:
		name = "DesktopIcon"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_tex = load(ART_DIR + "home_icon_%s.png" % ("account" if kind == "account" else kind)) as Texture2D
		_button = get_parent() as Button
		for s in [_button.mouse_entered, _button.mouse_exited, _button.focus_entered, _button.focus_exited, _button.button_down, _button.button_up]:
			s.connect(queue_redraw)
		_button.item_rect_changed.connect(queue_redraw)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSLATION_CHANGED:
			queue_redraw()

	func _draw() -> void:
		if _button == null:
			return
		var mode := _button.get_draw_mode()
		var on := mode == BaseButton.DRAW_HOVER or mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED or _button.has_focus(true)
		var down := mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED
		var w := size.x / K
		var shift := 1.0 if down else 0.0
		if _tex != null:
			draw_texture_rect(_tex, Rect2(Vector2((w - 32) / 2.0 + shift, 0 + shift) * K, Vector2(32, 32) * K), false)
		if kind == "lang":
			# 地球の右下の「あ」（試作 T(x+20,y+18,'あ',{b:true,c:'#fff',ol:PX})）
			RBMDesktop.draw_text(self, (w - 32) / 2.0 + 20 + shift, 18 + shift, "あ", 12, Color.WHITE, true, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
				Color(0, 0, 0, 0), 1, RBMDesktop.PX)
		var text := _button.atr(_button.text)
		var font := RBMDesktop.font_for(12, true)
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12 * K).x / K
		var size_mock := 12
		if tw > w + 2:
			size_mock = 10
			tw = RBMDesktop.font_for(10, true).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10 * K).x / K
		var bw := tw + 6
		if on:
			RBMDesktop.rect(self, w / 2.0 - bw / 2.0, 33, bw, 14, RBMDesktop.PT)
		RBMDesktop.draw_text(self, w / 2.0 - tw / 2.0, 34 + (12 - size_mock) / 2.0, text, size_mock, Color.WHITE, true,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, Color(0, 0, 0, 0), 1, Color(0, 0, 0, 0) if on else Color("2c4a4d"))
