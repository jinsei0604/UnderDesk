class_name RBMDesktopCreator
extends RefCounted
## ボス作成（STEP1〜5）を「カセットを作る」の見た目にする（2026-12-21 ユーザー決定、試作 cassette_world_1221 の 03〜16）。
##
## 画面の骨組み: 上の帯（ボス作成｜ガイド 作成を終了 … ボス名（モード）｜時計）、工程の札、左に作っているカセットと中身の札、
## 右に各工程の紙の台、下に「戻る」（白）と「次へ」（黄）。地は青緑のデスクトップ。
## 各工程の中の部品は、今までの紺の見た目（StyleBoxFlat・色の上書き）を紙・墨・樹脂へ置き換える（walk）。
## 表示だけを変える。draft・保存・戦闘には触れない。ノードの名前は変えない（テストと操作の道具が名前で探す）。

const WorldUi = preload("res://src/bossmaker/rbm_world_ui.gd")
const SIDE := 32.0

## 初めて画面を作った時に1回だけ。
static func install(main: RBMCreatorMain) -> void:
	if main.has_meta("desktop_layout"):
		return
	main.set_meta("desktop_layout", true)
	var ground := RBMDesktopParts.Ground.new()
	main.add_child(ground)
	main.move_child(ground, 0)

	var column := main._header.get_parent() as VBoxContainer
	column.offset_left = 0
	column.offset_right = 0
	column.offset_top = 0
	column.offset_bottom = 0
	column.add_theme_constant_override("separation", 0)

	# 上の帯と工程の札（今までの見出しの行は隠す。文字は今までどおり更新される）
	var header: RBMCreatorUiKit.HeaderBar = main._header
	header.custom_minimum_size.y = 96
	header.self_modulate = Color(1, 1, 1, 0)
	var header_row := header.get_node_or_null("HeaderRow") as Control
	if header_row != null:
		header_row.visible = false
	var bar := RBMDesktopParts.Bar.new()
	bar.title = TranslationServer.translate("ボス作成")
	header.add_child(bar)
	main._guide_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	main._guide_button.custom_minimum_size = Vector2.ZERO
	bar.add_menu(main._guide_button)
	main._exit_button.text = TranslationServer.translate("作成を終了")
	main._exit_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var exit_row := main._exit_button.get_parent() as Control
	bar.add_menu(main._exit_button)
	if exit_row != null:
		exit_row.visible = false
	var tabs := RBMDesktopParts.StepTabs.new()
	tabs.on_select = main.go_to_step
	tabs.position = Vector2(0, 44)
	tabs.size = Vector2(1280, 44)
	header.add_child(tabs)
	header.set_meta("desktop_bar", bar)
	header.set_meta("desktop_tabs", tabs)

	# 左にカセット、右に工程の台
	var frame := main._step_frame
	frame.offset_left = SIDE
	frame.offset_right = -SIDE
	frame.offset_top = 0
	frame.add_theme_constant_override("separation", 32)
	main._step_nav_column.visible = false
	frame.move_child(main._boss_profile_panel, 0)

	# 下の送り: [戻る] 注意の文 … [最終確認へ戻る] [次へ]
	var nav := main._nav_row
	nav.custom_minimum_size.y = 60
	nav.mouse_filter = Control.MOUSE_FILTER_IGNORE  # すき間は、下に見えている物（「行動」の裏返す札）を押せるように
	nav.add_theme_constant_override("separation", 16)
	for child in nav.get_children():
		if child is Control and not (child is Button):
			child.queue_free()
	var left_pad := Control.new()
	left_pad.custom_minimum_size = Vector2(SIDE - 16.0, 0)
	nav.add_child(left_pad)
	nav.move_child(left_pad, 0)
	nav.move_child(main._back_button, 1)
	main._status_label.reparent(nav)
	nav.move_child(main._status_label, 2)
	main._status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main._status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main._status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	RBMDesktop.style_label(main._status_label, Color("ffe3a0"), false, true)
	nav.move_child(main._return_to_summary_button, nav.get_child_count() - 1)
	nav.move_child(main._next_button, nav.get_child_count() - 1)
	var right_pad := Control.new()
	right_pad.custom_minimum_size = Vector2(SIDE - 16.0, 0)
	nav.add_child(right_pad)
	var bottom_pad := Control.new()
	bottom_pad.name = "DesktopNavBottomPad"
	bottom_pad.custom_minimum_size = Vector2(0, 14)
	column.add_child(bottom_pad)
	column.move_child(bottom_pad, nav.get_index() + 1)
	main._nav_row.visibility_changed.connect(func(): bottom_pad.visible = main._nav_row.visible)

	_style_nav_button(main._back_button, "sub", "L", false, Vector2(148, 48))
	_style_nav_button(main._return_to_summary_button, "sub", "", false, Vector2(0, 48))
	_style_nav_button(main._next_button, "main", "R", true, Vector2(236, 56))
	main._back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	main._return_to_summary_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	main._next_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	_install_exit_dialog(main)

static func _style_nav_button(b: Button, kind: String, icon: String, icon_right: bool, min_size: Vector2) -> void:
	RBMDesktop.style_button(b, kind)
	b.custom_minimum_size = min_size
	var c: Array = RBMDesktop.BUTTON_KINDS[kind]
	b.icon = RBMDesktop.icon_texture(icon, c[3]) if icon != "" else null
	b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT if icon_right else HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("h_separation", 12)
	if icon != "":
		RBMDesktop.icon_beside_text(b)
	b.set_meta("desktop_styles", true)
	b.set_meta("world_semantic", true)

## 「変更内容を保存しますか？」の窓と、後ろの暗い幕。窓の×は、設定の紙・テストバトル・クリアチェックの登場の途中でも押せるので、
## 別の層（EXIT_DIALOG_LAYER）に置いて、どの画面より手前に描き、先に押した所を受け取る（2026-12-24: 画面の後ろに隠れて、
## ×を押しても何も起きないように見えた）。Esc は「キャンセル」。後ろの戦闘などより先に受け取る。
class ExitOverlay:
	extends Control
	const Escape = preload("res://src/bossmaker/rbm_escape.gd")
	var main: RBMCreatorMain
	func _input(event: InputEvent) -> void:
		if Escape.pressed(self, event):
			Escape.consume(self)
			main._on_exit_confirm_cancel_pressed()

## 登場・勝利の演出（40）や戦闘の入り（41）より手前。
const EXIT_DIALOG_LAYER := 100

## 「変更内容を保存しますか？」: 画面の真ん中のパソコンの窓（暗くした画面の上）。
static func _install_exit_dialog(main: RBMCreatorMain) -> void:
	var p: PanelContainer = main._exit_confirm_panel
	var layer := CanvasLayer.new()
	layer.name = "DesktopExitDialogLayer"
	layer.layer = EXIT_DIALOG_LAYER
	main.add_child(layer)
	var overlay := ExitOverlay.new()
	overlay.name = "DesktopExitDialogOverlay"
	overlay.main = main
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(10 / 255.0, 22 / 255.0, 18 / 255.0, 0.62)
	shade.set_meta("desktop_styles", true)  # walk() の置き換え（紺→紙）で白い膜にならないように
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.reparent(overlay)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.offset_left = -330
	p.offset_top = -130
	p.offset_right = 330
	p.offset_bottom = 130
	p.add_theme_stylebox_override("panel", RBMDesktop.paper_box(28.0))
	p.set_meta("desktop_styles", true)
	var col: VBoxContainer = p.find_child("ExitConfirmColumn", true, false)
	col.add_theme_constant_override("separation", 20)
	var title := Label.new()
	title.name = "DesktopExitDialogTitle"
	title.text = TranslationServer.translate("変更内容を保存しますか？")
	RBMDesktop.style_label(title, RBMDesktop.INK, true)
	col.add_child(title)
	col.move_child(title, 0)
	var message := p.find_child("ExitConfirmLabel", true, false) as Label
	if message != null:
		RBMDesktop.style_label(message, RBMDesktop.INK, false, true)
		message.set_meta("desktop_styles", true)
	var save := p.find_child("ExitConfirmSaveButton", true, false) as Button
	var row := save.get_parent() as HBoxContainer
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	for b in row.get_children():
		if b is Button:
			b.size_flags_vertical = Control.SIZE_SHRINK_END
			RBMDesktop.style_button(b, "main" if b == save else ("red" if "Discard" in str(b.name) else "sub"))
			b.custom_minimum_size = Vector2(0, 48)
			b.set_meta("desktop_styles", true)
			b.set_meta("world_semantic", true)
	# 「キャンセル」「保存せず終了」「保存する」の順（右が主な行動）
	var cancel := p.find_child("ExitConfirmCancelButton", true, false) as Button
	if cancel != null:
		row.move_child(cancel, 0)
	row.move_child(save, row.get_child_count() - 1)
	overlay.visible = p.visible
	p.visibility_changed.connect(func(): overlay.visible = p.visible)
	# 別の層は、親の画面を隠しても隠れない。ボス作成を離れたら一緒に隠す
	main.visibility_changed.connect(func(): layer.visible = main.is_visible_in_tree())
	# 窓が出ている間、Tab・矢印・決定で後ろの画面のボタンを押せないようにする
	RBMDesktop.guard_focus(overlay, main)

## 右上の「ボスの名前（モード）」。名前を決めたその場でも呼ばれる（2026-12-23）。
static func refresh_title(main: RBMCreatorMain) -> void:
	if not main._header.has_meta("desktop_bar"):
		return
	var bar := main._header.get_meta("desktop_bar") as RBMDesktopParts.Bar
	var hard := main.draft.creator_mode == RBMCreatorDraft.CREATOR_MODE_ADVANCED
	var boss_name := str(main.draft.boss_name).strip_edges()
	if boss_name == "":
		boss_name = RBMCreatorDraft.default_name()
	bar.title = TranslationServer.translate("ボス作成")
	bar.file_text = "%s%s" % [boss_name, TranslationServer.translate("（HARDCORE）") if hard else TranslationServer.translate("（SIMPLE）")]

## 毎回の _refresh() の後（遅らせて呼ぶ）。
static func refresh(main: RBMCreatorMain) -> void:
	var header: RBMCreatorUiKit.HeaderBar = main._header
	var tabs := header.get_meta("desktop_tabs") as RBMDesktopParts.StepTabs
	var hard := main.draft.creator_mode == RBMCreatorDraft.CREATOR_MODE_ADVANCED
	refresh_title(main)
	var names: Array = []
	for step_name in main.step_names():
		names.append(TranslationServer.translate(step_name))
	tabs.set_steps(names, main.current_step, hard)
	main._step_nav_column.visible = false
	walk(main)

# =============================================================================
# 今までの紺の見た目を紙・墨・樹脂へ置き換える
# =============================================================================

## 画面の中の部品を1回ずつ置き換える（置き換えた部品には desktop_styles の印を付ける）。
## テストバトル・クリアチェック・外見選択（world_gold_zone）は自分の見た目を持つので入らない。
static func walk(node: Node) -> void:
	if node.has_meta("world_gold_zone") or node.has_meta("desktop_skip"):
		return
	if node is Control:
		var c: Control = node
		c.set_meta("world_styles", true)
		c.set_meta("world_semantic", true)
		if not c.has_meta("desktop_styles"):
			c.set_meta("desktop_styles", true)
			c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_convert(c)
	for child in node.get_children():
		walk(child)

static func _convert(c: Control) -> void:
	if c is Button:
		_convert_button(c)
	else:
		var paths: Array = WorldUi._theme_override_paths(c)
		for path in paths[0]:
			var style = c.get(path)
			if style is StyleBoxFlat:
				c.set(path, paper_style(style))
		for path in paths[1]:
			var col = c.get(path)
			if col is Color:
				c.set(path, ink(col, str(path)))
	if c is ColorRect:
		(c as ColorRect).color = rect_color((c as ColorRect).color, c.size)
	_convert_font(c)

## ボタン: 名前で役割を決める（Confirm・Save・Add は黄、Remove・Delete は赤、それ以外は白）。切り替えのボタンは押しこみ式。
static func _convert_button(b: Button) -> void:
	if b is CheckBox or b is CheckButton:
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			if b.has_theme_color_override(key):
				b.add_theme_color_override(key, RBMDesktop.INK)
		return
	if b is OptionButton:
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.remove_theme_stylebox_override(state)
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.remove_theme_color_override(key)
		return
	if b.flat and not b.toggle_mode:
		# 字だけのボタン（リンクのような物）は墨の字に
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			if b.has_theme_color_override(key):
				b.add_theme_color_override(key, RBMDesktop.BLUE if key == "font_hover_color" else RBMDesktop.INK)
		return
	var key := str(b.name)
	var font_px := RBMDesktop.SIZE
	if b.has_theme_font_size_override("font_size"):
		font_px = RBMDesktop.SIZE_SMALL if b.get_theme_font_size("font_size") < 15 else RBMDesktop.SIZE
	if b.toggle_mode:
		RBMDesktop.style_seg(b, RBMDesktop.BLUE, font_px)
		return
	var kind := "sub"
	if key.begins_with("Remove") or key.begins_with("Delete") or "Discard" in key:
		kind = "red"
	elif key.begins_with("Confirm") or key.begins_with("Save") or key == "NextButton":
		kind = "main"
	RBMDesktop.style_button(b, kind, font_px, 12.0)
	if b.icon != null:
		var c: Array = RBMDesktop.BUTTON_KINDS[kind]
		b.add_theme_color_override("icon_normal_color", c[3])

## 字の大きさ: 15px 以上は PixelMplus12 の 24px、それより小さいものは PixelMplus10 の 20px。
static func _convert_font(c: Control) -> void:
	if not (c is Label or c is Button or c is LineEdit or c is TextEdit or c is RichTextLabel or c is SpinBox):
		return
	if c is RichTextLabel:
		var r := c as RichTextLabel
		if r.has_theme_font_size_override("normal_font_size"):
			var px := r.get_theme_font_size("normal_font_size")
			r.add_theme_font_size_override("normal_font_size", RBMDesktop.SIZE_SMALL if px < 15 else RBMDesktop.SIZE)
			r.add_theme_font_override("normal_font", RBMDesktop.font_small() if px < 15 else RBMDesktop.font_regular())
		return
	if not c.has_theme_font_size_override("font_size"):
		if c.has_theme_font_override("font"):
			c.add_theme_font_override("font", RBMDesktop.font_regular())
		return
	var size := c.get_theme_font_size("font_size")
	if size >= 26:
		c.add_theme_font_override("font", RBMDesktop.font_bold())
		c.add_theme_font_size_override("font_size", RBMDesktop.SIZE_MID if size < 40 else RBMDesktop.SIZE_BIG)
	elif size >= 19:
		c.add_theme_font_override("font", RBMDesktop.font_bold())
		c.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	elif size >= 15:
		c.add_theme_font_override("font", RBMDesktop.font_regular())
		c.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	else:
		c.add_theme_font_override("font", RBMDesktop.font_small())
		c.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)

## 字や線の色: 明るい字は墨、中くらいは灰、水色の強調は青、赤は赤、金は濃い金。
static func ink(c: Color, path: String = "") -> Color:
	if c.a < 0.05:
		return c
	var l := c.get_luminance()
	# もう暗い色（墨・紙の世界の字）はそのまま。今までの紺の画面の字は明るい色だった。
	if l <= 0.3:
		return c
	if c.s > 0.45 and c.v > 0.5:
		var h := c.h * 360.0
		if h >= 165.0 and h <= 210.0:
			return Color(RBMDesktop.BLUE, c.a)
		if h < 20.0 or h > 340.0:
			return Color(RBMDesktop.RED, c.a)
		if h >= 30.0 and h <= 60.0:
			return Color("a8741a", c.a)
		if h >= 80.0 and h <= 160.0:
			return Color(RBMDesktop.GREEN, c.a)
		return Color(c.darkened(0.35), c.a)
	if "disabled" in path:
		return Color("a39679", c.a)
	if l > 0.72:
		return Color(RBMDesktop.INK, c.a)
	if l > 0.38:
		return Color(RBMDesktop.GRAY, c.a)
	return Color("a39679", c.a)

## 台・枠の色: 暗い地は白い紙、少し明るい地は薄茶の紙、明るい水色の枠は青。
static func paper_fill(c: Color) -> Color:
	if c.a < 0.05:
		return c
	if c.s > 0.45 and c.v > 0.5:
		return Color(ink(c).lightened(0.75), 1.0)
	var l := c.get_luminance()
	if l < 0.08:
		return RBMDesktop.FIELD
	if l < 0.2:
		return RBMDesktop.PAPER_CELL.lightened(0.35)
	return RBMDesktop.PAPER_CELL

static func paper_edge(c: Color) -> Color:
	if c.a < 0.05:
		return c
	if c.s > 0.45 and c.v > 0.5:
		return ink(c)
	return RBMDesktop.PAPER_LINE

## 紺の StyleBoxFlat を、紙の色の StyleBoxFlat にする（形と余白はそのまま、角は丸めない）。
static func paper_style(old: StyleBoxFlat) -> StyleBox:
	var s := old.duplicate() as StyleBoxFlat
	s.bg_color = paper_fill(old.bg_color)
	s.border_color = paper_edge(old.border_color)
	s.shadow_size = 0
	s.anti_aliasing = false
	s.set_corner_radius_all(0)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		if old.get_border_width(side) > 0:
			s.set_border_width(side, maxi(2, old.get_border_width(side)))
	return s

## 色の四角: 細い線は紙の線、太い物は紙のセル、水色は青。
static func rect_color(c: Color, size: Vector2) -> Color:
	if c.a < 0.05:
		return c
	if c.s > 0.45 and c.v > 0.5:
		return Color(ink(c), c.a)
	if minf(size.x, size.y) <= 3.0:
		return Color(RBMDesktop.PAPER_RULE, c.a)
	return Color(paper_fill(c), c.a)
