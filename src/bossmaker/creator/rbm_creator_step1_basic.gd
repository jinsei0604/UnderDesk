class_name RBMCreatorStep1Basic
extends Control

const VisualAssets = preload("res://src/bossmaker/visuals/rbm_visual_assets.gd")

## Phase 1 Step 4 §1 — STEP 1: ボス名 + 外見選択.
##
## §12（カードUI具体仕様）: 「入力フォームを常時見せる」のではなく「現在の
## 完成状態をカードで見せ、必要な時だけ編集する」——ボス名カード・外見カード
## の2枚を常時表示し、名前入力欄は「編集」を押した時だけカード内へ展開する
## （決定/キャンセルで通常表示へ戻る）。外見選択は既存のRBMCreatorAppearance
## Picker（フルスクリーン切替、confirmed/cancelledシグナル済み）をそのまま
## 再利用——「変更」ボタンで開き、決定/キャンセルでカード表示へ戻る動作は
## 元から満たされていたため、このファイル側の変更は不要だった。
## ボス名の保存形式・文字数制限・validation自体は無改修。

var draft: RBMCreatorDraft
var main: Node  # RBMCreatorMain, kept as Node to avoid a hard cyclic type dependency

var _name_edit: LineEdit
var _char_count_label: Label
var _appearance_button: Button
var _appearance_preview_label: Label
var _appearance_preview_aspect: AspectRatioContainer
var _appearance_card: PanelContainer
var _appearance_info_column: VBoxContainer
var _appearance_preview_surface: Control

var _name_display_label: Label
var _edit_name_button: Button
var _name_normal_row: Control
var _name_edit_row: Control
var _appearance_preview_swatch: TextureRect
var _editing_name := false
## 名前が空のまま「次へ」を押した時の一言（PX-09、2026-10-18）。名前を決めると消える。
var _name_required_label: Label
var _name_count_label: Label
var _seal_grid: GridContainer
var _seals: Dictionary = {}  # appearance_id -> AppearanceSeal
var _awakening_note: HBoxContainer

## 2026-12-08: 360 の固定幅だと、入力中の行（欄＋文字数＋決定＋キャンセル）が中央の枠より広く、カードが右へ広がっていた
## （日本語で約57・英語で約77ドット。英語は BOSS PROFILE に重なった）。欄を残りの幅いっぱいに広げ、最小はこの幅にする
## （中央の枠の中で、日本語なら全角20文字＝約320ドットが入る幅になる）。
const BOSS_NAME_EDIT_FLOOR_SIZE := Vector2(240.0, 32.0)

func setup(p_draft: RBMCreatorDraft, p_main: Node) -> void:
	draft = p_draft
	main = p_main
	_build_ui()

## 2026-12-21（パソコンとカセットの世界、試作の 03 STEP1）: 上に「ボスの名前」の紙（ラベルに印刷されます・文字数）、
## 下に「ボスの外見」の紙（左に15体のシール、右に選んだボスの絵・説明・覚醒の印・「動きを見て選ぶ」）。
## シールを押すとすぐ外見が決まり、左のカセットのラベルに貼られる。「動きを見て選ぶ」は今までの外見選択（動画つき）を開く。
func _build_ui() -> void:
	var column := VBoxContainer.new()
	column.name = "Step1Column"
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_right = -6
	column.add_theme_constant_override("separation", 16)
	add_child(column)

	_build_name_card(column)
	_build_appearance_card(column)
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			_name_required_label.visible = false)

## 見出しの行（左に色の短い帯、太字の見出し、小さな灰色の説明、右に小さな数）。
static func paper_heading(parent: Control, title: String, hint: String, bar: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "PaperHeading"
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	var accent := ColorRect.new()
	accent.color = bar
	accent.custom_minimum_size = Vector2(8, 28)
	accent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(accent)
	var label := Label.new()
	label.text = title
	RBMDesktop.style_label(label, RBMDesktop.INK, true)
	row.add_child(label)
	var sub := Label.new()
	sub.name = "PaperHeadingHint"
	sub.text = hint
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	RBMDesktop.style_label(sub, RBMDesktop.GRAY, false, true)
	row.add_child(sub)
	for c in row.get_children():
		c.set_meta("desktop_styles", true)
	return row

func _build_name_card(parent: Control) -> void:
	var card := PanelContainer.new()
	card.name = "NameCard"
	card.add_theme_stylebox_override("panel", RBMDesktop.paper_box(0.0))
	card.set_meta("desktop_styles", true)
	parent.add_child(card)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 0)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 14)
	card.add_child(margin)
	var card_column := VBoxContainer.new()
	card_column.add_theme_constant_override("separation", 8)
	margin.add_child(card_column)

	var heading := paper_heading(card_column, tr("ボスの名前"), tr("ラベルに印刷されます"), RBMDesktop.RED)
	_name_count_label = Label.new()
	_name_count_label.name = "NameCountLabel"
	_name_count_label.add_theme_font_override("font", RBMDesktop.dot_font())
	_name_count_label.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE)
	_name_count_label.add_theme_color_override("font_color", RBMDesktop.GRAY)
	_name_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_count_label.set_meta("desktop_styles", true)
	heading.add_child(_name_count_label)

	var body := MarginContainer.new()
	body.add_theme_constant_override("margin_left", 20)
	card_column.add_child(body)
	var rows := VBoxContainer.new()
	body.add_child(rows)

	_name_normal_row = HBoxContainer.new()
	_name_normal_row.name = "NameNormalRow"
	_name_normal_row.add_theme_constant_override("separation", 20)
	rows.add_child(_name_normal_row)
	var shown := PanelContainer.new()
	shown.name = "NameDisplayField"
	shown.add_theme_stylebox_override("panel", RBMDesktop.inset_box(RBMDesktop.FIELD, 14.0, 2.0))
	shown.set_meta("desktop_styles", true)
	shown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shown.custom_minimum_size = Vector2(0, 56)
	shown.mouse_filter = Control.MOUSE_FILTER_STOP
	shown.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_on_edit_name_pressed())
	_name_normal_row.add_child(shown)
	_name_display_label = Label.new()
	_name_display_label.name = "NameDisplayLabel"
	_name_display_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_display_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_display_label.clip_text = true
	_name_display_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_display_label.set_meta("desktop_styles", true)
	shown.add_child(_name_display_label)
	_edit_name_button = Button.new()
	_edit_name_button.name = "EditNameButton"
	_edit_name_button.pressed.connect(_on_edit_name_pressed)
	_edit_name_button.custom_minimum_size = Vector2(176, 48)
	_edit_name_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RBMDesktop.style_button(_edit_name_button, "sub")
	_edit_name_button.set_meta("desktop_styles", true)
	_name_normal_row.add_child(_edit_name_button)

	_name_edit_row = HBoxContainer.new()
	_name_edit_row.name = "NameEditRow"
	_name_edit_row.visible = false
	_name_edit_row.add_theme_constant_override("separation", 12)
	rows.add_child(_name_edit_row)
	# 入力欄: へこんだ枠は表示の欄（NameDisplayField）と同じ高さの板に描き、LineEdit はその中（48px の字の LineEdit は
	# 枠より8px高くなり、入力を始めた瞬間に下の紙が動いてしまうため）。
	var edit_field := PanelContainer.new()
	edit_field.name = "NameEditField"
	edit_field.custom_minimum_size = Vector2(BOSS_NAME_EDIT_FLOOR_SIZE.x, 57)
	edit_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_field.add_theme_stylebox_override("panel", RBMDesktop.inset_box(RBMDesktop.FIELD, 0.0, 0.0))
	edit_field.set_meta("desktop_styles", true)
	_name_edit_row.add_child(edit_field)
	var edit_holder := Control.new()
	edit_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edit_field.add_child(edit_holder)
	_name_edit = LineEdit.new()
	_name_edit.name = "BossNameEdit"
	_name_edit.set_anchors_preset(Control.PRESET_FULL_RECT)
	_name_edit.offset_top = -4
	_name_edit.offset_bottom = 4
	_name_edit.max_length = RBMCreatorDraft.MAX_BOSS_NAME_LENGTH
	for state in ["normal", "focus", "read_only"]:
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 14
		empty.content_margin_right = 14
		_name_edit.add_theme_stylebox_override(state, empty)
	_name_edit.set_meta("desktop_styles", true)
	_name_edit.text_changed.connect(_on_name_edit_text_changed)
	_name_edit.text_submitted.connect(func(_text: String): _on_confirm_name_pressed())
	_name_edit.gui_input.connect(_on_name_edit_gui_input)
	edit_holder.add_child(_name_edit)
	_char_count_label = Label.new()
	_char_count_label.name = "CharCountLabel"
	_char_count_label.visible = false
	_name_edit_row.add_child(_char_count_label)
	var confirm_button := Button.new()
	confirm_button.name = "ConfirmNameButton"
	confirm_button.text = tr("決定")
	confirm_button.custom_minimum_size = Vector2(120, 48)
	confirm_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	confirm_button.pressed.connect(_on_confirm_name_pressed)
	RBMDesktop.style_button(confirm_button, "sub")
	confirm_button.set_meta("desktop_styles", true)
	_name_edit_row.add_child(confirm_button)
	var cancel_button := Button.new()
	cancel_button.name = "CancelNameButton"
	cancel_button.text = tr("キャンセル")
	cancel_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cancel_button.custom_minimum_size = Vector2(0, 48)
	cancel_button.theme_type_variation = RBMUiTheme.VARIATION_SECONDARY_BUTTON
	cancel_button.pressed.connect(_on_cancel_name_pressed)
	RBMDesktop.style_button(cancel_button, "sub", RBMDesktop.SIZE_SMALL)
	cancel_button.set_meta("desktop_styles", true)
	_name_edit_row.add_child(cancel_button)

	_name_required_label = Label.new()
	_name_required_label.name = "NameRequiredLabel"
	_name_required_label.text = tr("ボス名を入力してください")
	RBMDesktop.style_label(_name_required_label, RBMDesktop.RED, false, true)
	_name_required_label.set_meta("desktop_styles", true)
	_name_required_label.visible = false
	rows.add_child(_name_required_label)
	_update_name_font()

## 名前の字: 欄に入るなら 48px（試作の 24）、入らなければ 24px。
func _update_name_font() -> void:
	var text := _name_edit.text if _editing_name else draft.boss_name if draft != null else ""
	var big := RBMDesktop.text_width(text, true) * 2 <= 280
	for c in [_name_display_label, _name_edit]:
		c.add_theme_font_override("font", RBMDesktop.font_bold())
		c.add_theme_font_size_override("font_size", RBMDesktop.SIZE_BIG if big else RBMDesktop.SIZE)
		c.add_theme_color_override("font_color", RBMDesktop.INK)

func _build_appearance_card(parent: Control) -> void:
	var card := PanelContainer.new()
	card.name = "AppearanceCard"
	_appearance_card = card
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", RBMDesktop.paper_box(0.0))
	card.set_meta("desktop_styles", true)
	parent.add_child(card)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	card.add_child(margin)
	var card_column := VBoxContainer.new()
	card_column.add_theme_constant_override("separation", 8)
	margin.add_child(card_column)
	paper_heading(card_column, tr("ボスの外見"), tr("シールを選ぶと左のカセットに貼られます"), RBMDesktop.RED)

	var body := HBoxContainer.new()
	body.name = "AppearanceBody"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	card_column.add_child(body)
	var left_pad := Control.new()
	left_pad.custom_minimum_size = Vector2(0, 0)
	body.add_child(left_pad)

	var grid_bg := PanelContainer.new()
	grid_bg.name = "AppearanceSealSheet"
	var sheet := StyleBoxFlat.new()
	sheet.bg_color = Color("dfe9ec")
	sheet.content_margin_left = 10
	sheet.content_margin_right = 10
	sheet.content_margin_top = 8
	sheet.content_margin_bottom = 8
	grid_bg.add_theme_stylebox_override("panel", sheet)
	grid_bg.set_meta("desktop_styles", true)
	body.add_child(grid_bg)
	_seal_grid = GridContainer.new()
	_seal_grid.name = "AppearanceSealGrid"
	_seal_grid.columns = 5
	_seal_grid.add_theme_constant_override("h_separation", 10)
	_seal_grid.add_theme_constant_override("v_separation", 8)
	grid_bg.add_child(_seal_grid)
	for entry in RBMCreatorAppearanceCatalog.all():
		# 体験版は体験版のボスだけ（「動きを見て選ぶ」の一覧と同じ、RBMEdition）。製品版は全員。
		if not RBMEdition.allows_appearance(str(entry["id"])):
			continue
		var seal := AppearanceSeal.new()
		seal.appearance_id = str(entry["id"])
		seal.name = "AppearanceSeal_%s" % seal.appearance_id
		seal.pressed.connect(_on_seal_pressed.bind(seal.appearance_id))
		_seal_grid.add_child(seal)
		_seals[seal.appearance_id] = seal

	var info_column := VBoxContainer.new()
	info_column.name = "AppearanceInfoColumn"
	_appearance_info_column = info_column
	info_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_column.add_theme_constant_override("separation", 8)
	body.add_child(info_column)

	_appearance_preview_aspect = AspectRatioContainer.new()
	_appearance_preview_aspect.name = "AppearancePreviewAspect"
	_appearance_preview_aspect.custom_minimum_size = Vector2(244, 192)
	_appearance_preview_aspect.ratio = 244.0 / 192.0
	_appearance_preview_aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	info_column.add_child(_appearance_preview_aspect)
	_appearance_preview_surface = AppearanceStage.new()
	_appearance_preview_surface.name = "AppearancePreviewSurface"
	_appearance_preview_aspect.add_child(_appearance_preview_surface)
	_appearance_preview_swatch = TextureRect.new()
	_appearance_preview_swatch.name = "AppearancePreviewSwatch"
	_appearance_preview_swatch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_appearance_preview_swatch.offset_left = 4
	_appearance_preview_swatch.offset_top = 4
	_appearance_preview_swatch.offset_right = -4
	_appearance_preview_swatch.offset_bottom = -8
	_appearance_preview_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_appearance_preview_swatch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_appearance_preview_swatch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_appearance_preview_swatch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_appearance_preview_surface.add_child(_appearance_preview_swatch)
	var placeholder_center := CenterContainer.new()
	placeholder_center.name = "AppearancePreviewPlaceholderCenter"
	placeholder_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	placeholder_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_appearance_preview_surface.add_child(placeholder_center)
	var placeholder_label := Label.new()
	placeholder_label.name = "AppearancePreviewPlaceholderLabel"
	placeholder_label.text = tr("シールを選んでください")
	RBMDesktop.style_label(placeholder_label, Color("cfe8da"), false, true)
	placeholder_label.set_meta("desktop_styles", true)
	placeholder_center.add_child(placeholder_label)

	_appearance_preview_label = Label.new()
	_appearance_preview_label.name = "AppearancePreviewLabel"
	_appearance_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_appearance_preview_label.custom_minimum_size = Vector2(244, 0)
	RBMDesktop.style_label(_appearance_preview_label, RBMDesktop.INK, false, true)
	_appearance_preview_label.set_meta("desktop_styles", true)
	info_column.add_child(_appearance_preview_label)
	_awakening_note = HBoxContainer.new()
	_awakening_note.name = "AppearanceAwakeningNote"
	_awakening_note.add_theme_constant_override("separation", 6)
	info_column.add_child(_awakening_note)
	var star := TextureRect.new()
	star.texture = AppearanceSeal.star_texture()
	star.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	star.set_meta("desktop_styles", true)
	_awakening_note.add_child(star)
	var note := Label.new()
	note.text = tr("覚醒の姿がある")
	RBMDesktop.style_label(note, RBMDesktop.GRAY, false, true)
	note.set_meta("desktop_styles", true)
	_awakening_note.add_child(note)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_column.add_child(spacer)

	_appearance_button = Button.new()
	_appearance_button.name = "AppearanceButton"
	_appearance_button.text = tr("動きを見て選ぶ")
	_appearance_button.pressed.connect(_on_appearance_button_pressed)
	RBMDesktop.style_button(_appearance_button, "dark", RBMDesktop.SIZE, 4.0)  # 英語でも紙の幅（日本語と同じ）に収まる余白
	_appearance_button.icon = RBMDesktop.icon_texture("play", Color("fff6e0"))
	_appearance_button.add_theme_constant_override("h_separation", 8)  # 英語でも紙の幅に収まる間
	RBMDesktop.icon_beside_text(_appearance_button)
	_appearance_button.custom_minimum_size = Vector2(0, 52)
	_appearance_button.set_meta("desktop_styles", true)
	info_column.add_child(_appearance_button)

func _on_seal_pressed(appearance_id: String) -> void:
	if draft.appearance_id == appearance_id:
		return
	# 押したシールがはがれて、左のカセットに貼られる（2026-12-24、RBMSealPasteFx）。出せない時は、今までどおりすぐ替わる
	var shot := RBMScreenShot.take(main) if RBMDeskFx.enabled() and is_visible_in_tree() else null
	if shot == null:
		preload("res://src/bossmaker/rbm_audio.gd").cue(self, "ui_select")
	main._on_appearance_confirmed(appearance_id)
	if shot != null:
		var seal: Control = _seals[appearance_id]
		var fx := RBMSealPasteFx.play(main, main._boss_profile_panel.cassette, shot, _appearance_card, seal.get_global_rect().get_center() / RBMDesktop.K)
		fx.finished.connect(shot.queue_free)

## 外見のシール（試作の 03: 白い角丸の札に顔の切り出し、下に名前、覚醒の姿があれば右上に星、選んだ物は赤い縁）。
class AppearanceSeal:
	extends Button
	## 狭い札の短い名（試作の BS）。日本語の時だけ。英語は字の大きさで合わせる。
	const SHORT_NAMES := {"appearance_musha": "機械武者", "appearance_flower": "カラー", "appearance_lava": "番人", "appearance_clock": "給仕長"}
	const SHORT_NAMES_EN := {"appearance_musha": "Warrior", "appearance_gentleman": "Gentleman", "appearance_lion": "Beast", "appearance_flower": "Calla", "appearance_lava": "Warden", "appearance_clock": "Steward", "appearance_plush": "Teddy", "appearance_hero_boss": "Hero"}
	const SHORT_NAMES_ZH := {"appearance_musha": "机械武者", "appearance_flower": "马蹄莲", "appearance_lava": "守卫", "appearance_clock": "侍者长"}
	static func short_names() -> Dictionary:
		return {"ja": SHORT_NAMES, "zh": SHORT_NAMES_ZH}.get(TranslationServer.get_locale().left(2), SHORT_NAMES_EN)
	## 顔の後ろの戦闘背景（1体 42×32 を横に並べた1枚。それぞれの戦闘背景の (200, 90) から切り出した物、試作の face()）。
	const BACKGROUNDS := preload("res://assets_bossmaker/ui/cassette/face_backgrounds.png")
	const BACKGROUND_ORDER := ["slime", "wolf", "knight", "dragon", "ghost", "golem", "musha", "astronaut", "gentleman", "plush", "hero_boss", "lion", "flower", "lava", "clock"]
	var appearance_id := "":
		set(v):
			appearance_id = v
			awakens = RBMCreatorAppearanceCatalog.supports_awakening(v)
			queue_redraw()
	## 覚醒の姿があるボス（右上の星）。
	var awakens := false
	var selected := false:
		set(v):
			selected = v
			queue_redraw()
	## 小さい方（「動きを見て選ぶ」の一覧、試作 04）。
	var compact := false:
		set(v):
			compact = v
			custom_minimum_size = Vector2(92, 94) if v else Vector2(96, 100)
			queue_redraw()
	static var _star: Texture2D

	func _init() -> void:
		custom_minimum_size = Vector2(96, 100)
		focus_mode = Control.FOCUS_ALL
		flat = true
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_meta("desktop_styles", true)
		var empty := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, empty)
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	static func star_texture() -> Texture2D:
		if _star == null:
			var p := RBMDesktop.Pix.new(13, 13)
			for y in range(13):
				for x in range(13):
					var d := Vector2(x - 6, y - 6).length()
					if d <= 6.3:
						p.r(x, y, 1, 1, RBMDesktop.YELLOW)
			var rows: Array = RBMDesktop.Glyphs.ICONS["star"]
			for j in range(rows.size()):
				for i in range(String(rows[j]).length()):
					if String(rows[j])[i] == "#":
						p.r(2 + i, 2 + j, 1, 1, RBMDesktop.INK)
			_star = ImageTexture.create_from_image(p.scaled())
		return _star

	func _draw() -> void:
		var boss := RBMVisualAssets.boss_asset(appearance_id)
		var hot := is_hovered() or has_focus()
		var w := 46 if compact else 48
		var h := 47 if compact else 50
		if selected:
			RBMDesktop.round_rect(self, -2, -2, w + 4, h + 4, RBMDesktop.RED, 2)
		if not compact:
			RBMDesktop.round_rect(self, 2, 2, 46, 48, Color(60 / 255.0, 80 / 255.0, 90 / 255.0, 0.3), 2)
		RBMDesktop.round_rect(self, 0, 0, w, h, Color("fffdf6") if hot and not selected else Color.WHITE, 2)
		var face_rect := Rect2(3, 3, 40, 29) if compact else Rect2(3, 3, 42, 32)
		var place := BACKGROUND_ORDER.find(boss)
		if place >= 0:
			draw_texture_rect_region(BACKGROUNDS, Rect2(face_rect.position * 2, face_rect.size * 2), Rect2(Vector2(place * 42, 0), face_rect.size))
		var avatar := RBMAvatar.texture(boss) if boss != "" else null
		if avatar != null:
			var iw := avatar.get_width()
			var ih := avatar.get_height()
			var sw := float(iw)
			var sh := float(ih)
			if face_rect.size.x / face_rect.size.y > float(iw) / float(ih):
				sh = iw * face_rect.size.y / face_rect.size.x
			else:
				sw = ih * face_rect.size.x / face_rect.size.y
			draw_texture_rect_region(avatar, Rect2(face_rect.position * 2, face_rect.size * 2), Rect2((iw - sw) / 2.0, (ih - sh) / 2.0, sw, sh))
		# 5文字（試作で1ドットはみ出す名）も切らずに出す。英語の長い名は小さい字の幅で切る。
		RBMDesktop.draw_text(self, -2, 35 if compact else 38, shown_name(), 10, RBMDesktop.INK, false, HORIZONTAL_ALIGNMENT_CENTER, w + 4)
		if awakens:
			draw_texture(star_texture(), Vector2(w - 12, 0) * 2)

	## 札に出している名（狭いので短い名のことがある。全部の名はヒントに出る）。
	func shown_name() -> String:
		var full := RBMCreatorAppearanceCatalog.display_name(appearance_id)
		var short := short_names()
		return str(short.get(appearance_id, full))

## 選んだボスの絵の台（戦闘背景の一部の上にボス、試作の R(494,140,122,96,CI) と BG）。
class AppearanceStage:
	extends Control
	## 背景は boss を決めた時に読む（描く途中で初めて読んだ絵は、その回だけ白く出た）。
	var boss := "":
		set(v):
			if boss == v:
				return
			boss = v
			_bg = RBMCassette._load(RBMCassette.BG_DIR + boss + "/background.png") if boss != "" else null
			queue_redraw()
	var _bg: Texture2D
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_meta("desktop_styles", true)
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), RBMDesktop.INK)
		var inner := Rect2(Vector2(4, 4), size - Vector2(8, 8))
		var bg := _bg
		if bg != null:
			var k := bg.get_width() / 640.0
			var src_size := inner.size / 2.0 * k
			draw_texture_rect_region(bg, inner, Rect2(Vector2(250, 80) * k, src_size))
			RBMDesktop.ellipse(self, size.x / 4.0, size.y / 2.0 - 12, 44, 5, Color(0, 0, 0, 0.35))
		else:
			draw_rect(inner, Color("1d3a33"))


func _on_edit_name_pressed() -> void:
	_editing_name = true
	_name_edit.text = draft.boss_name
	# 空のまま決めると「無名」（英語 Nameless）になることを、入力欄の薄い文字で見せる（2026-12-08）
	_name_edit.placeholder_text = RBMCreatorDraft.default_name()
	refresh()
	# 開いたらすぐ打てるように、入力欄へフォーカス（PX-08、2026-10-18）
	_name_edit.caret_column = _name_edit.text.length()
	_name_edit.grab_focus.call_deferred()

## Esc で入力をやめる（決定前の名前に戻す）。
func _on_name_edit_gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_name_edit.accept_event()
		_on_cancel_name_pressed()

## §12-2: 編集中はドラフトへ書き込まない（文字数表示だけを実測テキストから
## 都度更新する）——「決定」を押すまでキャンセルで元へ戻せることの前提。
func _on_name_edit_text_changed(value: String) -> void:
	_char_count_label.text = "%d / %d" % [value.length(), RBMCreatorDraft.MAX_BOSS_NAME_LENGTH]
	_name_count_label.text = "%d/%d" % [value.length(), RBMCreatorDraft.MAX_BOSS_NAME_LENGTH]
	_update_name_font()

func _on_confirm_name_pressed() -> void:
	var typing := _name_edit.has_focus()
	_editing_name = false
	# 空（空白だけを含む）のまま決めたら「無名」（英語 Nameless）にする（2026-12-08、アカウント名と同じ考え方）
	set_boss_name(_name_edit.text if not _name_edit.text.strip_edges().is_empty() else RBMCreatorDraft.default_name())
	_return_focus_after_editing(typing)

func _on_cancel_name_pressed() -> void:
	var typing := _name_edit.has_focus()
	_editing_name = false
	refresh()
	_return_focus_after_editing(typing)

## キーボードで入力していた時は、閉じた後のフォーカスを「編集」ボタンへ戻す（フォーカスが行方不明にならないように）。
func _return_focus_after_editing(was_typing: bool) -> void:
	if was_typing and is_inside_tree():
		_edit_name_button.grab_focus.call_deferred()

## 「次へ」で進めなかった時に呼ばれる（RBMCreatorMain.press_next）。名前が空なら、名前の欄に一言を出す（PX-09）。
func show_invalid_reason() -> void:
	if not draft.boss_name.is_empty():
		return
	_name_required_label.visible = true
	preload("res://src/bossmaker/rbm_audio.gd").cue(self, "ui_error")
	if is_inside_tree() and not _editing_name:
		_edit_name_button.grab_focus.call_deferred()

## §12外の既存プログラム的API——テスト/呼び出し元がUIを経由せず直接ボス名を
## 設定するための経路（実機UIの「編集→決定」フローとは独立して常に即座に
## ドラフトへ反映する、既存の挙動をそのまま維持）。
func set_boss_name(value: String) -> void:
	# LineEdit.max_length already prevents typing past 20 chars through real
	# input, but this API is also used directly by tests/callers.
	draft.boss_name = value.substr(0, RBMCreatorDraft.MAX_BOSS_NAME_LENGTH)
	refresh()
	# 「ラベルに印刷されます」のとおり、決めたその場で左のカセットと右上の名前も変える
	# （2026-12-23: 次のページへ進むまで「無名」のままだった）
	if main != null and is_instance_valid(main._boss_profile_panel):
		main._boss_profile_panel.update(draft)
		RBMDesktopCreator.refresh_title(main)

func _on_appearance_button_pressed() -> void:
	main.open_appearance_picker()

func refresh() -> void:
	_name_normal_row.visible = not _editing_name
	_name_edit_row.visible = _editing_name
	if draft.boss_name.is_empty():
		_name_display_label.text = tr("まだ設定されていません")
		_edit_name_button.text = tr("名前を決める")
	else:
		_name_display_label.text = draft.boss_name
		_edit_name_button.text = tr("編集")
	if not _editing_name:
		_name_edit.text = draft.boss_name
		_char_count_label.text = "%d / %d" % [draft.boss_name.length(), RBMCreatorDraft.MAX_BOSS_NAME_LENGTH]
	if not draft.boss_name.is_empty():
		_name_required_label.visible = false

	_name_count_label.text = "%d/%d" % [(_name_edit.text if _editing_name else draft.boss_name).length(), RBMCreatorDraft.MAX_BOSS_NAME_LENGTH]
	_update_name_font()

	# 2026-12-21: 選んだボスの説明（外見選択の画面のプロフィールの1行目）と、覚醒の姿があるかの印。
	if draft.appearance_id.is_empty():
		_appearance_preview_label.text = tr("（未選択）")
		_appearance_preview_swatch.texture = null
	else:
		_appearance_preview_label.text = appearance_description(draft.appearance_id)
		_appearance_preview_swatch.texture = VisualAssets.texture(VisualAssets.boss_asset(draft.appearance_id), 0)
	_awakening_note.visible = RBMCreatorAppearanceCatalog.supports_awakening(draft.appearance_id)
	(_appearance_preview_surface as AppearanceStage).boss = VisualAssets.boss_asset(draft.appearance_id)
	_appearance_preview_surface.queue_redraw()
	for id in _seals:
		(_seals[id] as AppearanceSeal).selected = id == draft.appearance_id
	_appearance_preview_surface.get_node("AppearancePreviewPlaceholderCenter").visible = _appearance_preview_swatch.texture == null

## ボスの説明（例「大きな翼を持つ緑の竜」）。外見選択の画面と同じ文。
static func appearance_description(appearance_id: String) -> String:
	var features: Dictionary = RBMCreatorAppearancePicker.FEATURES.get(appearance_id, {})
	var lines: Array = features.get("normal", [])
	if lines.is_empty():
		return RBMCreatorAppearanceCatalog.display_name(appearance_id)
	return TranslationServer.translate(str(lines[0]))

## Esc（PX-13、2026-10-18）を、この STEP の中の画面が受け取ったら true（RBMCreatorMain が STEP を戻らない）。
## 名前の入力中ならキャンセルする。
func escape() -> bool:
	if not _editing_name:
		return false
	_on_cancel_name_pressed()
	return true

## 画面の上の「ガイド」で開くページ（RBMDemoGuide の image の名前、2026-12-09）。
func guide_page_id() -> String:
	return "make_step1"

func is_step_valid() -> bool:
	return draft.step1_is_valid()

## Creator本体UI最終調整（2026-09-05）: 「ボス名を入力してください」は
## ヘッダー直下の共有ステータス行（RBMCreatorMain._status_label）へ単独で
## 表示されていたが、STEP1が既に持つ「ボス名」セクション自体（「まだ設定
## されていません」＋「名前を決める」）と情報が重複し、刷新前のガイド
## 表示が残っているように見えるとの判断で削除した——「次へ」を無効化する
## is_step_valid()自体（draft.step1_is_valid()）は無改修のまま、名前未入力
## の間は引き続き次工程へ進めない。文字数超過（現状LineEdit側のmax_length
## で入力自体を防いでおり到達しないが、テスト等の直接API経由では起こり
## うる）のメッセージは今回の削除対象外のため無改修のまま維持する。
func validation_message() -> String:
	if draft.boss_name.is_empty():
		return ""
	return tr("ボス名は%d文字以内にしてください") % RBMCreatorDraft.MAX_BOSS_NAME_LENGTH

