class_name RBMCreatorStep4Actions
extends Control

## SIMPLE「行動」画面（2026-10-17 作り直し: HARDCORE の「攻撃」画面
## （RBMCreatorStep4ActionPatterns）と同じ操作の流れにそろえた）。
##
## 流れ: 一覧（カード）→「＋ 通常行動を追加する」「＋ 指定行動を追加する」
## →（既存の行動から選ぶ／新しく行動を作る）→ 1つの設定画面（性能＋SIMPLE の設定）
## → 確定ボタンは1つ（「行動を追加」／「保存」）。編集・削除は一覧のカード全体を押して開く設定画面で行う。
## - 性能の入力は共通の RBMActionEditorForm（HARDCORE と同じ部品・同じ使い方: 新しく作る時は
##   フォーム自身の保存/キャンセルを隠して外側の確定ボタン1つ、既存の行動は「性能を編集」）。
## - 性能の1行の要約は RBMActionPatternSummary.skill_performance_line()（HARDCORE と共通）。
## - SIMPLE の設定: 通常行動は「使用率」、指定行動は「発動ターン」「発動タイミング」。
##   行動の発動条件・ターンごとの行動表・使用回数は HARDCORE だけ。
## - 指定行動のカード（2026-10-29 ユーザー確定）: 左に発動ターン、中央に行動名と性能、下に発動タイミング、右に矢印。
##   番号と↑↓の並べ替えは無い。一覧は発動の順（ターン → 開始時・代わり・終了時）に並べて見せるだけで、
##   draft.scripted_actions の並び（同じターン・タイミングの中の実行の順）は変えない。
## - ボスの覚醒（2026-10-29 ユーザー確定）: 一覧の「覚醒」から、HARDCORE と同じ覚醒の設定を開く
##   （awakening_requested → RBMCreatorStep4 が HARDCORE の画面の覚醒の設定だけを開く）。
## - データの形（draft.skills・normal_action_percentages・scripted_actions）・保存の形は変えない。
##   通常行動の一覧は normal_action_percentages のキー（＝通常行動として登録した行動）だけを表示する。
##   同じ行動を通常行動と指定行動の両方で使うこともできる（HARDCORE の「既存の攻撃から選ぶ」と同じ。
##   削除は「どこからも使われなくなった時だけ行動そのものを消す」既存の判定 remove_skill_if_unreferenced()）。
##
## 使用率（プレイ体験監査 PX-02）: 以前は作った通常行動が0%で登録され、ボスが一度も使わないまま
## 先へ進めた。今は、最初の通常行動は100%、2つ目からは「今の使用率が均等なら全部を均等に分け直す／
## そうでなければ残り（100%−合計）」を初期値にする。合計が100%でない時・全部0%の時は先へ進めない
## （RBMCreatorDraft.step4_is_valid()）。

const TIMING_LABELS := {
	"replace": "通常行動の代わりに使う",
	"turn_start_interrupt": "ターン開始時に追加で使う",
	"turn_end_interrupt": "ターン終了時に追加で使う",
}
const TIMING_ORDER := ["replace", "turn_start_interrupt", "turn_end_interrupt"]
## 一覧に並べる時の、同じターンの中の順（戦闘で起きる順: 開始時 → 通常行動の代わり → 終了時）。
const DISPLAY_TIMING_ORDER := ["turn_start_interrupt", "replace", "turn_end_interrupt"]

const PERCENT_SLIDER_MIN_SIZE := Vector2(320.0, 28.0)
## 使用率が均等かを見る時の許容差（均等にする計算は0.1%刻みなので、端数の差は0.1%）。
const EVEN_TOLERANCE := 0.11

## 注意・誤りの文字の色（HARDCORE の画面の ConditionErrorLabel と同じ色）。
const WARNING_COLOR := Color(1.0, 0.45, 0.4)

const KIND_NORMAL := "normal"
const KIND_SCRIPTED := "scripted"

var draft: RBMCreatorDraft
var main: Node

## 一覧の「覚醒」のカード・「＋ 覚醒を追加する」が押された（覚醒の設定は HARDCORE と同じ画面で開く）。
signal awakening_requested

var _scroll_container: ScrollContainer
var _board: RBMDesktopBoard.Board
var _sheet: PanelContainer
## 基板の表・裏（裏 = 覚醒した後の行動。RBMCreatorStep4 の札で裏返す）
var _side: RBMActionBoardSide
var _back: bool:
	get:
		return _side != null and _side.back
var _turn_hint: Label
var _total_dots: Label
var _scroll_content: VBoxContainer
var _all_views: Array[Control] = []

# --- list_view ---
var _list_view: VBoxContainer
var _normal_list: VBoxContainer
var _normal_capacity_notice: Label
var _add_normal_button: Button
var _equalize_button: Button
var _percentage_total_label: Label
var _scripted_list: VBoxContainer
var _scripted_capacity_notice: Label
var _add_scripted_button: Button
var _awakening_container: VBoxContainer
var _add_awakening_button: Button
var _awakening_unsupported_note: Label

# --- add_choice_view / pick_existing_view ---
var _add_choice_view: VBoxContainer
var _add_choice_title: Label
var _add_choice_pick_existing_button: Button
var _add_choice_create_new_button: Button
var _pick_existing_view: VBoxContainer
var _pick_existing_list: VBoxContainer

# --- editor_view（設定画面: 性能＋SIMPLE の設定＋確定ボタン1つ） ---
var _editor_view: VBoxContainer
var _editor_title: Label
var _performance_summary_row: HBoxContainer
var _performance_summary_label: Label
var _performance_summary_detail: Label
var _shared_skill_notice: Label
var _form_slot: MarginContainer
var _form: RBMActionEditorForm
var _normal_settings: VBoxContainer
var _editor_percent_slider: HSlider
var _editor_percent_spin: SpinBox
var _editor_percent_hint: Label
var _scripted_settings: VBoxContainer
var _scripted_turn_spin: SpinBox
var _scripted_timing_option: OptionButton
var _editor_actions_row: HBoxContainer
## 設定の紙の下の段（注意の文・やめる・追加する）。中身が長くてスクロールする時も見えるよう、スクロールの外に置く。
var _sheet_footer: MarginContainer
var _confirm_button: Button
var _delete_button: Button
var _editor_error_label: Label

# --- 状態 ---
var _kind := KIND_NORMAL
var _editor_skill_id := ""          # 既存の行動（選んだ／編集中）。新しく作る時は ""
var _editor_is_new_creation := false
var _editor_editing_existing := false  # 一覧のカードの「編集」から開いた
var _editor_scripted_index := -1     # 編集中の指定行動の位置
var _form_active := false
var _form_context := ""              # "" | "edit_performance"
var _has_original_snapshot := false
var _original_skill_snapshot: Dictionary = {}
var _default_percent := 0.0          # 新しい通常行動の使用率の初期値（作者が変えたかを見る）
var _syncing := false
## 2026-12-21（試作 07・08）: 設定の画面を開いている間の、画面全体を暗くする幕・帯の見出し・できあがりの札・使用率の分け方の帯
var _dim: Control
var _band_color := RBMDesktopControls.BAND_GREEN
var _preview_row: HBoxContainer
var _preview_chip: RBMDesktopBoard.Chip
var _preview_name: Label
var _preview_detail: Label
var _share_bar: ShareBar
var _turn_grid: RBMDesktopControls.TurnGrid
var _cancel_button: Button

func setup(p_draft: RBMCreatorDraft, p_main: Node) -> void:
	draft = p_draft
	main = p_main
	_build_ui()

## 今の面（表か裏）の行動。
func _percentages() -> Dictionary:
	return draft.percentages_of(_back)

func _scripted() -> Array[Dictionary]:
	return draft.scripted_of(_back)

## 基板を裏返す（RBMCreatorStep4 が呼ぶ）。
func set_back(on: bool) -> void:
	if on != _back and not _list_view.visible:
		_on_editor_cancel_pressed()  # 開いたままの設定は、前の面のもの
	_side.back = on
	_board.back = on
	if _list_view.visible:
		_scroll_container.scroll_vertical = 0
	refresh()

func _build_ui() -> void:
	# 2026-12-21（パソコンとカセットの世界、試作の 06）: 一覧は緑の基板の上。設定の画面（追加・選ぶ・設定）は紙の上。
	_board = RBMDesktopBoard.Board.new()
	add_child(_board)
	_sheet = PanelContainer.new()
	_sheet.name = "Step3SimpleSheet"
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.offset_right = -6
	_sheet.offset_bottom = -8
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_theme_stylebox_override("panel", RBMDesktop.paper_box(0.0))
	_sheet.set_meta("desktop_styles", true)
	_sheet.visible = false
	add_child(_sheet)
	_scroll_container = ScrollContainer.new()
	_scroll_container.name = "Step3SimpleScroll"
	_scroll_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	## 横スクロールは無し(縦のみ)。子コンテンツは表示幅へ収める。
	_scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll_container)

	var margin := MarginContainer.new()
	margin.name = "Step3SimpleScrollMargin"
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 18)
	_scroll_container.add_child(margin)

	_scroll_content = VBoxContainer.new()
	_scroll_content.name = "Step3SimpleScrollContent"
	_scroll_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(_scroll_content)

	_form = RBMActionEditorForm.new()
	_form.name = "ActionEditorForm"
	_form.setup(draft)
	_form.saved.connect(_on_form_saved)
	_form.cancelled.connect(_on_form_cancelled)

	_list_view = _build_list_view()
	_side = RBMActionBoardSide.new(draft, _list_view, {
		"NormalActionHeaderHint": [tr("毎ターンこの中からどれか1つを使う"), tr("覚醒したらこの中からどれか1つを使う")],
		"ScriptedActionHeaderHint": [tr("決めたターンに必ず使う"), tr("覚醒してから数えたターンに使う")],
		"AwakeningHeaderHint": [tr("条件を満たすと、姿と強さが変わる"), tr("条件を満たすとこの裏の行動に切り替わる")],
	}, _on_make_back_pressed, _on_copy_back_pressed)
	_add_choice_view = _build_add_choice_view()
	_pick_existing_view = _build_pick_existing_view()
	_editor_view = _build_editor_view()
	_all_views = [_list_view, _add_choice_view, _pick_existing_view, _editor_view]
	for view in _all_views:
		_scroll_content.add_child(view)
	_apply_sheet_layout()
	_show_only(_list_view)

func _show_only(view: Control) -> void:
	for v in _all_views:
		v.visible = (v == view)
	if is_instance_valid(_board):
		_board.visible = view == _list_view
		_sheet.visible = view != _list_view
		_lift_sheet(view != _list_view)
	if is_instance_valid(_scroll_container):
		_scroll_container.scroll_vertical = 0

func _new_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label

## 長い文でも横へはみ出さないよう、幅いっぱいで折り返すラベル（HARDCORE の画面と同じ扱い）。
func _wrap_label(parent: Control, text: String, node_name: String = "") -> Label:
	var label := _new_label(text)
	if not node_name.is_empty():
		label.name = node_name
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _section_header(parent: Control, text: String, node_name: String) -> Label:
	var header := Label.new()
	header.name = node_name
	header.theme_type_variation = RBMUiTheme.VARIATION_SECTION_LABEL
	header.text = text
	parent.add_child(header)
	return header

func _hint_label(parent: Control, text: String, node_name: String) -> Label:
	var hint := _wrap_label(parent, text, node_name)
	hint.theme_type_variation = RBMUiTheme.VARIATION_SMALL_LABEL
	return hint

# ---------------------------------------------------------------------------
# 設定の紙（2026-12-21「パソコンとカセットの世界」試作 07・08）
# ---------------------------------------------------------------------------

## 設定の紙を開いている時は、紙を少し大きくして（上はSTEPの札にかかる）帯の見出しを付け、画面全体を暗くする。
const SHEET_GROW := [-20.0, -24.0, 11.0, 11.0]

func _apply_sheet_layout() -> void:
	_dim = RBMDesktopControls.SheetDim.new().setup([_sheet, _scroll_container])
	_dim.name = "Step3SheetDim"
	(_dim as ColorRect).color = Color(0.02, 0.07, 0.07, 0.55)
	_dim.top_level = true
	_dim.position = Vector2.ZERO
	_dim.size = Vector2(1280, 720)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.z_index = RBMDesktop.Z_SHEET_DIM
	_dim.visible = false
	add_child(_dim)
	move_child(_dim, _sheet.get_index())
	if main is Control:
		RBMDesktop.guard_focus(self, main, [], _dim)
	RBMDesktop.style_scrollbar(_scroll_container.get_v_scroll_bar())
	_scroll_content.add_theme_constant_override("separation", 14)
	# 設定の紙は下まで使う（余った高さは下の操作の上に置いて、「やめる」「追加する」を紙の下の端にそろえる。試作 07・08）
	for node in [_scroll_content.get_parent(), _scroll_content, _editor_view]:
		(node as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	var top_gap := Control.new()
	top_gap.name = "ActionEditorTopGap"
	top_gap.custom_minimum_size.y = 2
	_editor_view.add_child(top_gap)
	_editor_view.move_child(top_gap, _editor_title.get_index() + 1)
	var bottom_gap := Control.new()
	bottom_gap.name = "ActionEditorBottomGap"
	bottom_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_editor_view.add_child(bottom_gap)
	_editor_view.move_child(bottom_gap, _editor_actions_row.get_index())
	for header in [_add_choice_title, _pick_existing_view.get_node("PickExistingTitle"), _editor_title]:
		RBMDesktopControls.band(header as Label, RBMDesktopControls.BAND_GREEN)
	# 追加の方法: 大きな2枚の札、既存から選ぶ: 行の一覧。「やめる」は紙の下の端
	for view in [_add_choice_view, _pick_existing_view]:
		(view as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	RBMDesktopControls.choice_cards(_add_choice_view as BoxContainer, _add_choice_pick_existing_button, _add_choice_create_new_button, _add_choice_view.get_node("AddChoiceCancelButton") as Button)
	RBMDesktopControls.sheet_cancel(_pick_existing_view as BoxContainer, _pick_existing_view.get_node("PickExistingCancelButton") as Button)
	# 設定: 性能の要約は濃いチップ、右に「性能を編集」
	_performance_summary_row.add_theme_constant_override("separation", 16)
	var chip := RBMDesktopBoard.Chip.new()
	chip.name = "PerformanceSummaryChip"
	chip.color = RBMDesktopBoard.CHIP_RED
	chip.icon = "star"
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_performance_summary_row.add_child(chip)
	_performance_summary_row.move_child(chip, 0)
	_performance_summary_detail = RBMDesktopBoard.summary_lines(chip, _performance_summary_label, "PerformanceSummaryDetail")
	var edit_performance := _performance_summary_row.get_node("EditPerformanceButton") as Button
	RBMDesktop.style_button(edit_performance, "sub")
	edit_performance.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_form.set_title_visible(false)
	RBMDesktop.style_label(_shared_skill_notice, RBMDesktop.GRAY, false, true)
	RBMDesktopControls.under_chip(_shared_skill_notice)
	# 使用率: 数字の欄と、ほかの行動との分け方の帯（つまみは隠す。値は数字の欄が持つ）
	_editor_percent_slider.visible = false
	var percent_row := _editor_percent_spin.get_parent() as HBoxContainer
	percent_row.add_theme_constant_override("separation", 12)  # 行動名などの行と同じ（数字の欄の左の端をそろえる）
	var percent_caption := _normal_settings.get_child(0) as Label
	percent_caption.text = tr("使用率")
	percent_caption.reparent(percent_row)
	percent_row.move_child(percent_caption, 0)
	RBMDesktopControls.row_caption(percent_caption)
	RBMCreatorStep2Stats.style_dot_spin(_editor_percent_spin)
	_editor_percent_spin.custom_minimum_size = Vector2(176, 44)
	RBMDesktopControls.unit(_editor_percent_spin, "%")
	_editor_percent_spin.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	percent_caption.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	percent_caption.custom_minimum_size.y = 44
	percent_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_share_bar = ShareBar.new()
	_share_bar.name = "UsageShareBar"
	_share_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	percent_row.add_child(_share_bar)
	RBMDesktop.style_label(_editor_percent_hint, RBMDesktop.GRAY, false, true)
	_editor_percent_spin.value_changed.connect(func(_v: float): _refresh_share_bar())
	# 指定行動: 使うターン（1〜11のマス＋数字の欄）と使い方（説明つきの丸い印の行）
	var turn_row := _scripted_turn_spin.get_parent() as HBoxContainer
	var turn_caption := turn_row.get_child(0) as Label
	turn_caption.text = tr("使うターン")
	var turn_head := HBoxContainer.new()
	turn_head.name = "ScriptedTurnHead"
	turn_head.add_theme_constant_override("separation", 16)
	_scripted_settings.add_child(turn_head)
	_scripted_settings.move_child(turn_head, 0)
	turn_caption.reparent(turn_head)
	RBMDesktop.style_label(turn_caption, RBMDesktop.INK, true)
	var turn_hint := Label.new()
	turn_hint.name = "ScriptedTurnHint"
	turn_hint.text = tr("マスを押すか、数字で決めます")
	RBMDesktop.style_label(turn_hint, RBMDesktop.GRAY, false, true)
	turn_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	turn_head.add_child(turn_hint)
	_turn_hint = turn_hint
	_turn_grid = RBMDesktopControls.TurnGrid.new(_scripted_turn_spin, 11, RBMDesktop.RED)
	_turn_grid.name = "ScriptedTurnGrid"
	turn_row.add_child(_turn_grid)
	turn_row.move_child(_turn_grid, 0)
	turn_row.add_theme_constant_override("separation", 12)
	RBMCreatorStep2Stats.style_dot_spin(_scripted_turn_spin)
	# マスの右に残る幅（紙の幅 790 − マス 634 − すき間 12）。欄の最小の幅が大きいままだと、欄が右の矢印の上に重なる
	_scripted_turn_spin.get_line_edit().add_theme_constant_override("minimum_character_width", 1)
	_scripted_turn_spin.custom_minimum_size = Vector2(142, 56)
	var timing_row := _scripted_timing_option.get_parent() as HBoxContainer
	var timing_caption := timing_row.get_child(0) as Label
	timing_caption.text = tr("使い方")
	RBMDesktop.style_label(timing_caption, RBMDesktop.INK, true)
	timing_caption.reparent(_scripted_settings)
	_scripted_settings.move_child(timing_caption, timing_row.get_index())
	var descriptions := [tr("この技だけを使います"), tr("通常行動の前に、もう1回動きます"), tr("通常行動の後に、もう1回動きます")]
	var radios := RBMDesktopControls.OptionRadioRows.new(_scripted_timing_option, descriptions, RBMDesktop.RED)
	radios.name = "ScriptedTimingRows"
	radios.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timing_row.add_child(radios)
	timing_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scripted_timing_option.visible = false
	_scripted_settings.add_theme_constant_override("separation", 14)
	# できあがり（新しく作る時だけ）: 今の入力で作られる行動のチップ
	_preview_row = HBoxContainer.new()
	_preview_row.name = "ActionPreviewRow"
	_preview_row.add_theme_constant_override("separation", 16)
	_editor_view.add_child(_preview_row)
	_editor_view.move_child(_preview_row, _editor_error_label.get_index())
	var preview_caption := Label.new()
	preview_caption.text = tr("できあがり")
	RBMDesktopControls.row_caption(preview_caption)
	preview_caption.add_theme_color_override("font_color", RBMDesktop.GRAY)
	preview_caption.add_theme_font_override("font", RBMDesktop.font_regular())
	_preview_row.add_child(preview_caption)
	_preview_chip = RBMDesktopBoard.Chip.new()
	_preview_chip.name = "ActionPreviewChip"
	_preview_chip.custom_minimum_size = Vector2(400, 60)
	_preview_row.add_child(_preview_chip)
	var preview_box := VBoxContainer.new()
	preview_box.add_theme_constant_override("separation", 0)
	_preview_chip.add_child(preview_box)
	_preview_name = _chip_name(preview_box, "", "ActionPreviewName")
	_preview_detail = _chip_detail(preview_box, "", "ActionPreviewDetail")
	# 下の操作: 左に「やめる」・削除、右に確定
	_editor_actions_row.add_theme_constant_override("separation", 16)
	_cancel_button = _editor_actions_row.get_node("ActionCancelButton") as Button
	_cancel_button.text = tr("やめる")
	RBMDesktop.style_button(_cancel_button, "sub")
	_cancel_button.custom_minimum_size = Vector2(144, 48)
	RBMDesktop.style_button(_delete_button, "red")
	_delete_button.custom_minimum_size.y = 48
	RBMDesktop.style_button(_confirm_button, "main")
	_confirm_button.custom_minimum_size = Vector2(188, 52)
	_confirm_button.icon = RBMDesktop.icon_texture("R", RBMDesktop.INK)
	_confirm_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	RBMDesktop.icon_beside_text(_confirm_button)
	var spacer := Control.new()
	spacer.name = "ActionEditorActionsSpacer"
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_editor_actions_row.add_child(spacer)
	_editor_actions_row.move_child(_cancel_button, 0)
	_editor_actions_row.move_child(_delete_button, 1)
	_editor_actions_row.move_child(spacer, 2)
	_editor_actions_row.move_child(_confirm_button, 3)
	RBMDesktop.style_label(_editor_error_label, RBMDesktop.RED, false, true)
	_build_sheet_footer()
	for node in [_dim, _add_choice_view, _pick_existing_view, _editor_view, _sheet_footer]:
		RBMDesktopControls.mark(node)

func _build_sheet_footer() -> void:
	_sheet_footer = MarginContainer.new()
	_sheet_footer.name = "Step3SheetFooter"
	_sheet_footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_sheet_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in [["left", 24], ["right", 32], ["top", 6], ["bottom", 14]]:
		_sheet_footer.add_theme_constant_override("margin_" + str(side[0]), int(side[1]))
	_sheet_footer.z_index = RBMDesktop.Z_SHEET
	_sheet_footer.visible = false
	add_child(_sheet_footer)
	var rows := VBoxContainer.new()
	rows.name = "Step3SheetFooterRows"
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 6)
	_sheet_footer.add_child(rows)
	_editor_error_label.reparent(rows, false)
	_editor_actions_row.reparent(rows, false)
	_sheet_footer.minimum_size_changed.connect(_layout_sheet_footer)
	_editor_actions_row.visibility_changed.connect(_layout_sheet_footer)

## 下の段を紙の下の端に置き、中身のスクロールはその上で切る（紙を閉じている時は何もしない）。
func _layout_sheet_footer() -> void:
	if not is_instance_valid(_sheet_footer) or not _dim.visible:
		return
	_sheet_footer.visible = _editor_view.visible and _editor_actions_row.visible
	_sheet_footer.offset_left = _scroll_container.offset_left
	_sheet_footer.offset_right = _scroll_container.offset_right
	_sheet_footer.offset_bottom = _sheet.offset_bottom - 4.0
	_sheet_footer.offset_top = _sheet_footer.offset_bottom - _sheet_footer.get_combined_minimum_size().y
	_scroll_container.offset_bottom = _sheet_footer.offset_top if _sheet_footer.visible else _sheet.offset_bottom - 4.0

func _lift_sheet(on: bool) -> void:
	_dim.visible = on
	for node in [_sheet, _scroll_container]:
		var c := node as Control
		# 中身も板の下の端で切る（板より 8 長く、次の見出しの字の上の端だけが板の下の影に出て見えていた。2026-12-27）
		var base := [0.0, 0.0, -6.0, -8.0] if c == _sheet else [0.0, 0.0, 0.0, -8.0]
		c.offset_left = base[0] + (SHEET_GROW[0] if on else 0.0)
		c.offset_top = base[1] + (SHEET_GROW[1] if on else 0.0)
		c.offset_right = base[2] + (SHEET_GROW[2] if on else 0.0)
		c.offset_bottom = base[3] + (SHEET_GROW[3] if on else 0.0)
		c.z_index = RBMDesktop.Z_SHEET if on else 0  # 一覧だけの時は手前に出さない（ガイドより手前に描かれてしまう）
	if is_instance_valid(_sheet_footer):
		_sheet_footer.visible = false
		_layout_sheet_footer()

func _kind_band() -> Color:
	if _kind == KIND_SCRIPTED:
		return RBMDesktopControls.BAND_RED
	return RBMDesktopControls.BAND_PURPLE if _back else RBMDesktopControls.BAND_GREEN

## 帯の見出しの色（新しく作る・通常行動＝緑（裏の行動は紫）、指定行動＝赤）。
func _set_band(color: Color) -> void:
	_band_color = color
	for header in [_add_choice_title, _pick_existing_view.get_node("PickExistingTitle"), _editor_title]:
		var box := (header as Label).get_theme_stylebox("normal") as StyleBoxFlat
		if box != null:
			box.bg_color = color
			box.border_color = color.lightened(0.18)

func _process(_delta: float) -> void:
	if _preview_row != null and _preview_row.is_visible_in_tree() and Engine.get_process_frames() % 6 == 0:
		_refresh_preview_chip()

## できあがりのチップ（名前と性能の要約。名前が空なら「無名」）。
func _refresh_preview_chip() -> void:
	var data := _form.current_action_data()
	var name_text := str(data.get("name", "")).strip_edges()
	_preview_name.text = name_text if not name_text.is_empty() else RBMCreatorDraft.default_name()
	_preview_detail.text = RBMActionPatternSummary.skill_performance_line_within(data, maxf(CHIP_DETAIL_WIDTH, _preview_detail.size.x))  # 威力が「…」で切れない長さで
	var icon := RBMDesktopBoard.skill_icon(data)
	var element := str(icon.get("element", ""))
	if element != _preview_chip.element or str(icon.get("icon", "sword")) != _preview_chip.icon:
		_preview_chip.element = element
		_preview_chip.icon = str(icon.get("icon", "sword"))
		_preview_chip.queue_redraw()

## 使用率の分け方の帯（ほかの通常行動＝緑・この行動＝橙）。
func _refresh_share_bar() -> void:
	if _share_bar == null:
		return
	var others: Array = []
	for id in _normal_skill_ids():
		if id == _editor_skill_id and _editor_editing_existing:
			continue
		others.append([str(draft.find_skill(id).get("name", "?")), float(_percentages().get(id, 0.0))])
	_share_bar.others = others
	_share_bar.value = float(_editor_percent_spin.value)
	_share_bar.queue_redraw()

class ShareBar:
	extends Control
	var others: Array = []
	var value := 0.0
	func _init() -> void:
		custom_minimum_size = Vector2(240, 56)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_meta("desktop_styles", true)
	func _draw() -> void:
		var other_total := 0.0
		for o in others:
			other_total += float(o[1])
		var total := other_total + value
		var bar := Rect2(0, 4, size.x, 22)
		draw_rect(bar, RBMDesktop.INK)
		draw_rect(bar.grow(-2), RBMDesktop.PAPER_CELL)
		if total <= 0.0:
			return
		var inner := bar.grow(-2)
		var x := inner.position.x
		var shades := [Color("9ccc5a"), Color("7fb64a")]
		for i in range(others.size()):
			var w := inner.size.x * float(others[i][1]) / total
			draw_rect(Rect2(x, inner.position.y, w, inner.size.y), shades[i % 2])
			x += w
		draw_rect(Rect2(x, inner.position.y, inner.position.x + inner.size.x - x, inner.size.y), Color("e8873a"))
		var f := RBMDesktop.font_regular()
		var fs := RBMDesktop.SIZE_SMALL
		var y := 30 + f.get_ascent(fs)
		var left := ""
		if others.size() == 1:
			left = "%s %s" % [str(others[0][0]), _num(float(others[0][1]))]
		elif others.size() > 1:
			left = TranslationServer.translate("ほかの行動 %s") % _num(other_total)
		if not left.is_empty():
			draw_string(f, Vector2(8, y), left, HORIZONTAL_ALIGNMENT_LEFT, maxf(40.0, x - 16.0), fs, RBMDesktop.GRAY)
		var mine := TranslationServer.translate("この技 %s") % _num(value)
		var mine_w := f.get_string_size(mine, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(clampf(x + 8.0, size.x * 0.5, size.x - mine_w - 4.0), y), mine, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, RBMDesktop.RED)
	func _num(v: float) -> String:
		return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v

# ---------------------------------------------------------------------------
# list_view（通常行動・指定行動の番号付きカード）
# ---------------------------------------------------------------------------

func _build_list_view() -> VBoxContainer:
	var view := VBoxContainer.new()
	view.name = "ListView"
	view.add_theme_constant_override("separation", 8)

	var normal_head := RBMDesktopBoard.title_row(view, tr("通常行動"), tr("毎ターンこの中からどれか1つを使う"), "NormalActionHeader")
	var total_caption := Label.new()
	total_caption.text = tr("合計")
	RBMDesktop.style_label(total_caption, RBMDesktopBoard.HINT, false, true)
	total_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	total_caption.set_meta("desktop_styles", true)
	normal_head.add_child(total_caption)
	_total_dots = Label.new()
	_total_dots.name = "NormalActionTotalDots"
	_total_dots.add_theme_font_override("font", RBMDesktop.dot_font())
	_total_dots.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE)
	_total_dots.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_total_dots.custom_minimum_size = Vector2(72, 0)
	_total_dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_total_dots.set_meta("desktop_styles", true)
	normal_head.add_child(_total_dots)
	_normal_list = VBoxContainer.new()
	_normal_list.name = "NormalActionList"
	_normal_list.add_theme_constant_override("separation", 14)
	view.add_child(_normal_list)
	_percentage_total_label = _wrap_label(view, "", "PercentageTotalLabel")
	RBMDesktop.style_label(_percentage_total_label, Color("ffd0a0"), false, true)
	_percentage_total_label.set_meta("desktop_styles", true)
	var add_row := HBoxContainer.new()
	add_row.name = "NormalActionAddRow"
	add_row.add_theme_constant_override("separation", 16)
	view.add_child(add_row)
	_add_normal_button = Button.new()
	_add_normal_button.name = "AddNormalActionButton"
	_add_normal_button.text = tr("＋ 通常行動を追加する")
	_add_normal_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_normal_button.custom_minimum_size = Vector2(0, 36)
	_add_normal_button.pressed.connect(_on_add_normal_pressed)
	RBMDesktop.style_button(_add_normal_button, "sub")
	_add_normal_button.set_meta("desktop_styles", true)
	add_row.add_child(_add_normal_button)
	_equalize_button = Button.new()
	_equalize_button.name = "EqualizeButton"
	_equalize_button.text = tr("均等にする")
	_equalize_button.custom_minimum_size = Vector2(184, 36)
	_equalize_button.theme_type_variation = RBMUiTheme.VARIATION_SECONDARY_BUTTON
	_equalize_button.pressed.connect(_on_equalize_pressed)
	RBMDesktop.style_button(_equalize_button, "sub")
	_equalize_button.set_meta("desktop_styles", true)
	add_row.add_child(_equalize_button)
	_normal_capacity_notice = _wrap_label(view, tr("これ以上ボスの行動を追加できません"), "NormalActionCapacityNotice")
	RBMDesktop.style_label(_normal_capacity_notice, RBMDesktopBoard.HINT, false, true)
	_normal_capacity_notice.set_meta("desktop_styles", true)
	_normal_capacity_notice.visible = false

	RBMDesktopBoard.rule(view)
	RBMDesktopBoard.title_row(view, tr("指定行動"), tr("決めたターンに必ず使う"), "ScriptedActionHeader")
	_scripted_list = VBoxContainer.new()
	_scripted_list.name = "ScriptedActionList"
	_scripted_list.add_theme_constant_override("separation", 14)
	view.add_child(_scripted_list)
	_add_scripted_button = Button.new()
	_add_scripted_button.name = "AddScriptedActionButton"
	_add_scripted_button.text = tr("＋ 指定行動を追加する")
	_add_scripted_button.custom_minimum_size = Vector2(0, 36)
	_add_scripted_button.pressed.connect(_on_add_scripted_pressed)
	RBMDesktop.style_button(_add_scripted_button, "sub")
	_add_scripted_button.set_meta("desktop_styles", true)
	view.add_child(_add_scripted_button)
	_scripted_capacity_notice = _wrap_label(view, tr("これ以上ボスの行動を追加できません"), "ScriptedActionCapacityNotice")
	RBMDesktop.style_label(_scripted_capacity_notice, RBMDesktopBoard.HINT, false, true)
	_scripted_capacity_notice.set_meta("desktop_styles", true)
	_scripted_capacity_notice.visible = false

	RBMDesktopBoard.rule(view)
	RBMDesktopBoard.title_row(view, tr("覚醒"), tr("条件を満たすと、姿と強さが変わる"), "AwakeningHeader")
	var awakening_row := HBoxContainer.new()
	awakening_row.name = "AwakeningRow"
	awakening_row.add_theme_constant_override("separation", 20)
	view.add_child(awakening_row)
	_awakening_container = VBoxContainer.new()
	_awakening_container.name = "AwakeningCard"
	_awakening_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	awakening_row.add_child(_awakening_container)
	_add_awakening_button = Button.new()
	_add_awakening_button.name = "AddAwakeningButton"
	_add_awakening_button.text = tr("＋ 覚醒を追加する")
	_add_awakening_button.custom_minimum_size = Vector2(320, 44)
	_add_awakening_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_add_awakening_button.pressed.connect(_on_awakening_pressed)
	RBMDesktop.style_button(_add_awakening_button, "main")
	_add_awakening_button.set_meta("desktop_styles", true)
	awakening_row.add_child(_add_awakening_button)
	_awakening_unsupported_note = _hint_label(view, tr("このボスの外見は覚醒に対応していません"), "AwakeningUnsupportedNote")
	RBMDesktop.style_label(_awakening_unsupported_note, RBMDesktopBoard.HINT, false, true)
	_awakening_unsupported_note.set_meta("desktop_styles", true)
	return view

func _normal_skill_ids() -> Array[String]:
	var out: Array[String] = []
	for skill in draft.skills:
		var skill_id := str(skill.get("skill_id", ""))
		if _percentages().has(skill_id):
			out.append(skill_id)
	return out

## remove_child()してからqueue_free()する（同じ名前の新しいノードが自動で改名されないように。
## rbm_creator_step5_party.gd・rbm_creator_step4_action_patterns.gd と同じ対策）。
func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

## 通常行動の行（2026-12-21 パソコンとカセットの世界、試作の 06）: 黒いチップ（名前と性能）・鉛筆（設定を開く）・
## 使用率のバーと数（矢印で 5% ずつ）・×（消す）。チップを押しても設定を開く（2026-10-28 からの操作はそのまま）。
func _rebuild_normal_list() -> void:
	_clear(_normal_list)
	var ids := _normal_skill_ids()
	for i in range(ids.size()):
		var skill_id := ids[i]
		var skill := draft.find_skill(skill_id)
		var line := HBoxContainer.new()
		line.name = "NormalActionLine_%s" % skill_id
		line.add_theme_constant_override("separation", 12)
		_normal_list.add_child(line)
		var card := _make_card(line, "NormalActionCard_%s" % skill_id, _on_edit_normal_pressed.bind(skill_id), skill)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var info := VBoxContainer.new()
		info.add_theme_constant_override("separation", RBMDesktop.tight(-2))
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		card.add_child(info)
		_chip_name(info, str(skill.get("name", "")), "NormalActionName_%s" % skill_id)
		_performance_detail(card, info, skill, "NormalActionDetail_%s" % skill_id)
		var pct := float(_percentages().get(skill_id, 0.0))
		if pct < 0.05:
			var zero_note := _chip_detail(info, tr("使用率が0%の行動は使われません"), "NormalActionZeroNote_%s" % skill_id)
			zero_note.add_theme_color_override("font_color", WARNING_COLOR)
		_finish_card(card)
		var edit := RBMDesktopBoard.edit_button("NormalActionEdit_%s" % skill_id)
		edit.pressed.connect(_on_edit_normal_pressed.bind(skill_id))
		line.add_child(edit)
		var usage := VBoxContainer.new()
		usage.add_theme_constant_override("separation", 2)
		usage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(usage)
		var usage_caption := Label.new()
		usage_caption.text = tr("使用率")
		RBMDesktop.style_label(usage_caption, RBMDesktopBoard.HINT, false, true)
		usage_caption.set_meta("desktop_styles", true)
		usage.add_child(usage_caption)
		var bar := RBMDesktopBoard.UsageBar.new()
		bar.name = "NormalActionUsage_%s" % skill_id
		bar.value = pct
		bar.fill = _usage_color(skill)
		usage.add_child(bar)
		var number_row := HBoxContainer.new()
		number_row.add_theme_constant_override("separation", 4)
		number_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(number_row)
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(100, 40)
		box.add_theme_stylebox_override("panel", RBMDesktop.inset_box(RBMDesktop.FIELD, 8.0, 0.0))
		box.set_meta("desktop_styles", true)
		number_row.add_child(box)
		var percent := Label.new()
		percent.name = "NormalActionPercent_%s" % skill_id
		percent.text = percent_text(pct)
		percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		percent.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		percent.add_theme_font_override("font", RBMDesktop.dot_font())
		percent.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE)
		percent.add_theme_color_override("font_color", WARNING_COLOR.darkened(0.3) if pct < 0.05 else RBMDesktop.INK)
		percent.set_meta("desktop_styles", true)
		box.add_child(percent)
		var arrows := VBoxContainer.new()
		arrows.add_theme_constant_override("separation", 0)
		number_row.add_child(arrows)
		for dir in [["Up", 5.0], ["Dn", -5.0]]:
			var arrow := Button.new()
			arrow.name = "NormalActionPercent%s_%s" % [dir[0], skill_id]
			arrow.custom_minimum_size = Vector2(30, 20)
			arrow.icon = RBMDesktop.icon_texture(str(dir[0]), RBMDesktop.INK)
			arrow.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			arrow.add_theme_stylebox_override("normal", RBMDesktop.inset_box(Color("fffaf0"), 0.0, 0.0))
			arrow.add_theme_stylebox_override("hover", RBMDesktop.inset_box(Color.WHITE, 0.0, 0.0))
			arrow.add_theme_stylebox_override("pressed", RBMDesktop.inset_box(RBMDesktop.PAPER_CELL, 0.0, 0.0))
			arrow.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
			arrow.tooltip_text = tr("使用率")
			arrow.set_meta("desktop_styles", true)
			arrow.pressed.connect(func(): set_percentage(skill_id, roundf((float(_percentages().get(skill_id, 0.0)) + float(dir[1])) / 5.0) * 5.0))
			arrows.add_child(arrow)
		var remove := RBMDesktopBoard.remove_button("NormalActionRemove_%s" % skill_id)
		remove.pressed.connect(_on_delete_normal_pressed.bind(skill_id))
		line.add_child(remove)

## 使用率の数（整数なら「60%」、半端なら「33.3%」）。
static func percent_text(value: float) -> String:
	if absf(value - roundf(value)) < 0.05:
		return "%d%%" % int(roundf(value))
	return "%.1f%%" % value

## 使用率のバーの色（属性の色。無属性・回復などは黄緑）。
func _usage_color(skill: Dictionary) -> Color:
	var icon := RBMDesktopBoard.skill_icon(skill)
	if icon.has("element"):
		return Color(RBMDesktop.ELEMENT_COLORS.get(str(icon["element"]), Color("a9cf6a"))).lightened(0.1)
	return Color("a9cf6a")

func _chip_name(parent: Control, text: String, node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_override("font", RBMDesktop.font_bold())
	label.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	label.add_theme_color_override("font_color", RBMDesktopBoard.CHIP_NAME)
	label.set_meta("desktop_styles", true)
	parent.add_child(label)
	return label

func _chip_detail(parent: Control, text: String, node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	RBMDesktop.style_label(label, RBMDesktopBoard.CHIP_TEXT, false, true)
	label.set_meta("desktop_styles", true)
	parent.add_child(label)
	return label

## 通常行動・指定行動のチップの、性能の1行に使える幅（一覧が長くてスクロールバーが出ている時の幅）。
const CHIP_DETAIL_WIDTH := 304.0

## 性能の1行（数が「…」で切れない長さで）。短くした時は、全部の文をチップのツールチップで読める。
func _performance_detail(card: Control, info: Control, skill: Dictionary, node_name: String) -> void:
	var full := RBMActionPatternSummary.skill_performance_line(skill)
	var shown := RBMActionPatternSummary.skill_performance_line_within(skill, CHIP_DETAIL_WIDTH)
	_chip_detail(info, shown, node_name)
	card.tooltip_text = "" if shown == full else full

## カード（通常行動・指定行動・覚醒で共通）: 基板に差したチップ。全体を押すと on_pressed を呼ぶ。
## 中身を入れ終わったら _finish_card()。
func _make_card(parent: Control, node_name: String, on_pressed: Callable, skill: Dictionary = {}, color: Color = RBMDesktopBoard.CHIP) -> PanelContainer:
	var card := RBMDesktopBoard.Chip.new()
	card.name = node_name
	card.color = color
	var icon := RBMDesktopBoard.skill_icon(skill)
	card.element = str(icon.get("element", ""))
	card.icon = str(icon.get("icon", "sword"))
	card.focus_mode = Control.FOCUS_ALL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(card)
	card.mouse_entered.connect(func(): card.hot = true)
	card.mouse_exited.connect(func(): card.hot = card.has_focus())
	card.focus_entered.connect(func(): card.hot = true)
	card.focus_exited.connect(func(): card.hot = false)
	card.gui_input.connect(_on_card_gui_input.bind(on_pressed))
	return card

## 子の入力を止め、押した操作をカードが受ける。
func _finish_card(card: Control) -> void:
	for child in card.find_children("*", "Control", true, false):
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

## カードを押した（離した）・キーボードで決定した時に設定画面を開く。
func _on_card_gui_input(event: InputEvent, on_pressed: Callable) -> void:
	var mouse := event as InputEventMouseButton
	var released := mouse != null and mouse.button_index == MOUSE_BUTTON_LEFT and not mouse.pressed
	if released or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		on_pressed.call()

## 指定行動の行（2026-12-21、試作の 06）: 赤いチップ（星の印・名前・性能）・鉛筆・紙の札（何ターン目・いつ使うか）・×。
## チップを押しても設定を開く。ノード名の番号は draft.scripted_actions の位置。
func _rebuild_scripted_list() -> void:
	_clear(_scripted_list)
	for i in _scripted_display_order():
		var entry: Dictionary = _scripted()[i]
		var skill := draft.find_skill(str(entry.get("skill_id", "")))
		var line := HBoxContainer.new()
		line.name = "ScriptedActionLine_%d" % i
		line.add_theme_constant_override("separation", 12)
		_scripted_list.add_child(line)
		var card := _make_card(line, "ScriptedActionCard_%d" % i, _on_edit_scripted_pressed.bind(i), {}, RBMDesktopBoard.CHIP_RED)
		card.icon = "star"
		card.icon_color = Color("ffd76a")
		card.element = ""
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var info := VBoxContainer.new()
		info.name = "ScriptedActionInfo_%d" % i
		info.add_theme_constant_override("separation", RBMDesktop.tight(-2))
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		card.add_child(info)
		_chip_name(info, str(skill.get("name", "?")), "ScriptedActionName_%d" % i)
		_performance_detail(card, info, skill, "ScriptedActionDetail_%d" % i)
		_finish_card(card)
		var edit := RBMDesktopBoard.edit_button("ScriptedActionEdit_%d" % i)
		edit.pressed.connect(_on_edit_scripted_pressed.bind(i))
		line.add_child(edit)
		var tag := PanelContainer.new()
		tag.name = "ScriptedActionTag_%d" % i
		tag.custom_minimum_size = Vector2(252, 0)  # 「ターン開始時に追加で使う」（240）が入る幅
		var tag_box := StyleBoxFlat.new()
		tag_box.bg_color = Color("f4ecd8")
		tag_box.set_corner_radius_all(2)
		tag_box.content_margin_top = 2
		tag_box.content_margin_bottom = 2
		tag.add_theme_stylebox_override("panel", tag_box)
		tag.set_meta("desktop_styles", true)
		line.add_child(tag)
		var tag_column := VBoxContainer.new()
		tag_column.add_theme_constant_override("separation", 1)  # これより詰めると、日本語で「3ターン目」と下の行が重なる
		tag_column.alignment = BoxContainer.ALIGNMENT_CENTER
		tag.add_child(tag_column)
		var turn_label := Label.new()
		turn_label.name = "ScriptedActionTurn_%d" % i
		turn_label.text = (tr("覚醒して%dターン目") if _back else tr("%dターン目")) % int(entry.get("turn", 1))
		turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		RBMDesktop.style_label(turn_label, RBMDesktop.RED, true)
		turn_label.set_meta("desktop_styles", true)
		tag_column.add_child(turn_label)
		var timing := Label.new()
		timing.name = "ScriptedActionTiming_%d" % i
		timing.text = tr(str(TIMING_LABELS.get(str(entry.get("timing", "")), "?")))
		timing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		timing.clip_text = true
		timing.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		RBMDesktop.style_label(timing, RBMDesktop.GRAY, false, true)
		timing.set_meta("desktop_styles", true)
		tag_column.add_child(timing)
		var remove := RBMDesktopBoard.remove_button("ScriptedActionRemove_%d" % i)
		remove.pressed.connect(remove_scripted_action.bind(i))
		line.add_child(remove)

## 一覧に見せる順（draft.scripted_actions の位置の並び）: 発動ターン → 同じターンの中は開始時・代わり・終了時（戦闘で
## 起きる順）。同じターン・タイミングの中は保存の並び（＝戦闘で実行する順）のまま。draft の並びは変えない。
func _scripted_display_order() -> Array[int]:
	var order: Array[int] = []
	for i in range(_scripted().size()):
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		var ka := _scripted_display_key(a)
		var kb := _scripted_display_key(b)
		return ka < kb if ka != kb else a < b)
	return order

func _scripted_display_key(index: int) -> int:
	var entry: Dictionary = _scripted()[index]
	return int(entry.get("turn", 1)) * 10 + DISPLAY_TIMING_ORDER.find(str(entry.get("timing", "")))

# ---------------------------------------------------------------------------
# 使用率
# ---------------------------------------------------------------------------

func set_percentage(skill_id: String, value: float) -> void:
	_percentages()[skill_id] = clampf(value, 0.0, 100.0)
	_sync_normal_actions_enabled_flag()
	refresh()

func _on_equalize_pressed() -> void:
	draft.equalize_normal_action_percentages_among_normal_actions(_back)
	_sync_normal_actions_enabled_flag()
	refresh()

## RBMCreatorDraft.step4_is_valid()/_normal_actions_for_definition()が見る normal_actions_enabled は、
## 「0%より大きい通常行動が1つでもあるか」から常にここで導出する（作者がON/OFFを直接触るUIは無い）。
func _sync_normal_actions_enabled_flag() -> void:
	draft.normal_actions_enabled = draft.normal_action_percentage_total() > 0.0

## 使用率がすべて同じ（「均等にする」の結果、または1つだけで100%）か。
func _is_evenly_distributed(ids: Array[String]) -> bool:
	if ids.is_empty():
		return true
	if absf(draft.normal_action_percentage_total(_back) - 100.0) >= 0.05:
		return false
	var first := float(_percentages().get(ids[0], 0.0))
	for skill_id in ids:
		if absf(float(_percentages().get(skill_id, 0.0)) - first) > EVEN_TOLERANCE:
			return false
	return true

## 新しい通常行動の使用率の初期値: 最初の1つは100%。今の使用率が均等なら、追加後も均等になる値。
## そうでなければ残り（100%−今の合計、0%未満にはしない）。
func default_percent_for_new_normal() -> float:
	var ids := _normal_skill_ids()
	if ids.is_empty():
		return 100.0
	if _is_evenly_distributed(ids):
		return snappedf(100.0 / float(ids.size() + 1), 0.1)
	return clampf(snappedf(100.0 - draft.normal_action_percentage_total(_back), 0.1), 0.0, 100.0)

# ---------------------------------------------------------------------------
# 追加: 「＋ 追加する」→ 方法を選ぶ（既存の行動から選ぶ／新しく行動を作る）
# ---------------------------------------------------------------------------

## 選べる既存の行動: 通常行動なら、まだ通常行動に入っていないもの。指定行動なら全部
## （同じ行動を別のターンにも使える）。
func _pickable_skill_ids(kind: String) -> Array[String]:
	var out: Array[String] = []
	for skill in draft.skills:
		var skill_id := str(skill.get("skill_id", ""))
		if kind == KIND_NORMAL and _percentages().has(skill_id):
			continue
		out.append(skill_id)
	return out

func _on_add_normal_pressed() -> void:
	_begin_add(KIND_NORMAL)

func _on_add_scripted_pressed() -> void:
	_begin_add(KIND_SCRIPTED)

## 裏の「＋ 覚醒後の行動を作る」: 空の一覧を出して、そのまま通常行動の追加へ（やめても一覧から指定行動などを足せる）。
func _on_make_back_pressed() -> void:
	_side.started = true
	refresh()
	_begin_add(KIND_NORMAL)

## 裏の「表の行動をコピーして始める」。
func _on_copy_back_pressed() -> void:
	if draft.copy_front_actions_to_back():
		main.on_skills_changed()
		refresh()

## まだ選べる既存の行動が無い時は、方法を選ぶ画面を飛ばして、新しく作る設定画面を開く。
func _begin_add(kind: String) -> void:
	_kind = kind
	var can_create := draft.can_add_skill()
	var can_pick := not _pickable_skill_ids(kind).is_empty()
	if not can_pick:
		if can_create:
			_open_editor_for_new()
		return
	_add_choice_title.text = tr("通常行動の追加方法を選んでください") if kind == KIND_NORMAL else tr("指定行動の追加方法を選んでください")
	_set_band(_kind_band())
	_add_choice_create_new_button.disabled = not can_create
	_show_only(_add_choice_view)

func _build_add_choice_view() -> VBoxContainer:
	var view := VBoxContainer.new()
	view.name = "AddChoiceView"
	_add_choice_title = _wrap_label(view, "", "AddChoiceTitle")
	_add_choice_pick_existing_button = Button.new()
	_add_choice_pick_existing_button.name = "AddChoicePickExistingButton"
	_add_choice_pick_existing_button.text = tr("既存の行動から選ぶ")
	_add_choice_pick_existing_button.pressed.connect(_on_add_choice_pick_existing_pressed)
	view.add_child(_add_choice_pick_existing_button)
	_add_choice_create_new_button = Button.new()
	_add_choice_create_new_button.name = "AddChoiceCreateNewButton"
	_add_choice_create_new_button.text = tr("新しく行動を作る")
	_add_choice_create_new_button.pressed.connect(_on_add_choice_create_new_pressed)
	view.add_child(_add_choice_create_new_button)
	var cancel := Button.new()
	cancel.name = "AddChoiceCancelButton"
	cancel.text = tr("キャンセル")
	cancel.theme_type_variation = RBMUiTheme.VARIATION_SECONDARY_BUTTON
	cancel.pressed.connect(func(): _show_only(_list_view))
	view.add_child(cancel)
	return view

func _on_add_choice_pick_existing_pressed() -> void:
	_rebuild_pick_existing_list()
	_show_only(_pick_existing_view)

func _on_add_choice_create_new_pressed() -> void:
	if draft.can_add_skill():
		_open_editor_for_new()

func _build_pick_existing_view() -> VBoxContainer:
	var view := VBoxContainer.new()
	view.name = "PickExistingView"
	_wrap_label(view, tr("既存の行動から選んでください"), "PickExistingTitle")
	_pick_existing_list = VBoxContainer.new()
	_pick_existing_list.name = "PickExistingList"
	view.add_child(_pick_existing_list)
	var cancel := Button.new()
	cancel.name = "PickExistingCancelButton"
	cancel.text = tr("キャンセル")
	cancel.theme_type_variation = RBMUiTheme.VARIATION_SECONDARY_BUTTON
	cancel.pressed.connect(func(): _show_only(_add_choice_view))
	view.add_child(cancel)
	return view

## HARDCORE の「既存の攻撃から選ぶ」と同じ行の作り（名前（性能の要約）＋「選択」）。
func _rebuild_pick_existing_list() -> void:
	_clear(_pick_existing_list)
	var ids := _pickable_skill_ids(_kind)
	for i in range(ids.size()):
		var skill := draft.find_skill(ids[i])
		var row := HBoxContainer.new()
		row.name = "SkillPickRow_%d" % i
		var label := Label.new()
		label.text = tr("%s（%s）") % [str(skill.get("name", "?")), RBMActionPatternSummary.skill_performance_line(skill)]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(label)
		var select_button := Button.new()
		select_button.name = "PickExistingSkillButton_%d" % i
		select_button.text = tr("選択")
		select_button.pressed.connect(_open_editor_for_existing_pick.bind(ids[i]))
		row.add_child(select_button)
		_pick_existing_list.add_child(row)

# ---------------------------------------------------------------------------
# editor_view（設定画面: 性能＋SIMPLE の設定、確定ボタンは1つ）
# ---------------------------------------------------------------------------

func _build_editor_view() -> VBoxContainer:
	var view := VBoxContainer.new()
	view.name = "ActionEditorView"
	_editor_title = _section_header(view, "", "ActionEditorTitle")

	_performance_summary_row = HBoxContainer.new()
	_performance_summary_row.name = "PerformanceSummaryRow"
	view.add_child(_performance_summary_row)
	_performance_summary_label = Label.new()
	_performance_summary_label.name = "PerformanceSummaryLabel"
	_performance_summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_performance_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_performance_summary_row.add_child(_performance_summary_label)
	var edit_performance := Button.new()
	edit_performance.name = "EditPerformanceButton"
	edit_performance.text = tr("性能を編集")
	edit_performance.pressed.connect(_on_edit_performance_pressed)
	_performance_summary_row.add_child(edit_performance)
	_shared_skill_notice = _hint_label(view, tr("この行動はほかの所でも使われています。性能を変えると、使っている所すべてに反映されます。"), "SharedSkillNotice")

	## フォームの差し込み場所（MarginContainer: 子の最小サイズを親へ伝える。HARDCORE の
	## _skill_slot_form_slot と同じ理由）。
	_form_slot = MarginContainer.new()
	_form_slot.name = "FormSlot"
	view.add_child(_form_slot)
	_form_slot.add_child(_form)

	# --- 通常行動: 使用率 ---
	_normal_settings = VBoxContainer.new()
	_normal_settings.name = "NormalSettingsBlock"
	view.add_child(_normal_settings)
	_normal_settings.add_child(_new_label(tr("■ 使用率")))
	var percent_row := HBoxContainer.new()
	_normal_settings.add_child(percent_row)
	_editor_percent_slider = HSlider.new()
	_editor_percent_slider.name = "EditorPercentSlider"
	_editor_percent_slider.min_value = 0.0
	_editor_percent_slider.max_value = 100.0
	_editor_percent_slider.step = 0.1
	_editor_percent_slider.custom_minimum_size = PERCENT_SLIDER_MIN_SIZE
	_editor_percent_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	percent_row.add_child(_editor_percent_slider)
	_editor_percent_spin = SpinBox.new()
	_editor_percent_spin.name = "EditorPercentSpin"
	_editor_percent_spin.min_value = 0.0
	_editor_percent_spin.max_value = 100.0
	_editor_percent_spin.step = 0.1
	_editor_percent_spin.suffix = "%"
	percent_row.add_child(_editor_percent_spin)
	_editor_percent_slider.value_changed.connect(_on_editor_percent_changed.bind(_editor_percent_spin))
	_editor_percent_spin.value_changed.connect(_on_editor_percent_changed.bind(_editor_percent_slider))
	_editor_percent_hint = _hint_label(_normal_settings, "", "EditorPercentHint")

	# --- 指定行動: 発動ターン・発動タイミング ---
	_scripted_settings = VBoxContainer.new()
	_scripted_settings.name = "ScriptedWhenPanel"
	view.add_child(_scripted_settings)
	var turn_row := HBoxContainer.new()
	_scripted_settings.add_child(turn_row)
	turn_row.add_child(_new_label(tr("発動ターン")))
	_scripted_turn_spin = SpinBox.new()
	_scripted_turn_spin.name = "ScriptedTurnSpin"
	_scripted_turn_spin.min_value = 1
	_scripted_turn_spin.max_value = 999999  # §4-5: no explicit max turn number
	_scripted_turn_spin.step = 1
	turn_row.add_child(_scripted_turn_spin)
	var timing_row := HBoxContainer.new()
	_scripted_settings.add_child(timing_row)
	timing_row.add_child(_new_label(tr("発動タイミング")))
	_scripted_timing_option = OptionButton.new()
	_scripted_timing_option.name = "ScriptedTimingOption"
	for timing in TIMING_ORDER:
		_scripted_timing_option.add_item(tr(str(TIMING_LABELS[timing])))
	timing_row.add_child(_scripted_timing_option)

	_editor_error_label = _wrap_label(view, "", "ActionEditorErrorLabel")
	_editor_error_label.add_theme_color_override("font_color", WARNING_COLOR)

	_editor_actions_row = HBoxContainer.new()
	_editor_actions_row.name = "ActionEditorActionsRow"
	view.add_child(_editor_actions_row)
	_confirm_button = Button.new()
	_confirm_button.name = "ActionConfirmButton"
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_editor_actions_row.add_child(_confirm_button)
	var cancel := Button.new()
	cancel.name = "ActionCancelButton"
	cancel.text = tr("キャンセル")
	cancel.theme_type_variation = RBMUiTheme.VARIATION_SECONDARY_BUTTON
	cancel.pressed.connect(_on_editor_cancel_pressed)
	_editor_actions_row.add_child(cancel)
	_delete_button = Button.new()
	_delete_button.name = "ActionDeleteButton"
	_delete_button.text = tr("この行動を削除")
	_delete_button.pressed.connect(_on_editor_delete_pressed)
	_editor_actions_row.add_child(_delete_button)
	return view

func _on_editor_percent_changed(v: float, paired: Range) -> void:
	if _syncing:
		return
	_syncing = true
	paired.value = v
	_syncing = false
	_refresh_editor_percent_hint()

func _refresh_editor_percent_hint() -> void:
	_refresh_share_bar()
	_editor_percent_hint.text = _editor_percent_hint_text()
	_editor_percent_hint.visible = not _editor_percent_hint.text.is_empty()  # 文が無い時は隙間を作らない

func _editor_percent_hint_text() -> String:
	if _editor_percent_spin.value < 0.05:
		return tr("使用率が0%の行動は使われません")
	if _editor_is_new_creation or not _editor_editing_existing:
		var ids := _normal_skill_ids()
		if not ids.is_empty() and _is_evenly_distributed(ids) and absf(_editor_percent_spin.value - _default_percent) < 0.05:
			return tr("追加すると、通常行動の使用率をすべて均等に分け直します")
	return ""

func _set_editor_error(text: String) -> void:
	_editor_error_label.text = text
	_editor_error_label.visible = not text.is_empty()

## 設定画面を開く共通の処理（種類ごとの設定の初期値・表示）。
func _open_editor(title: String, confirm_text: String, show_delete: bool) -> void:
	_editor_title.text = title
	_set_band(_kind_band())
	_turn_hint.text = tr("覚醒してから数えたターンで決めます") if _back else tr("マスを押すか、数字で決めます")
	_preview_row.visible = _editor_is_new_creation
	_form.set_title_visible(false)
	_confirm_button.text = confirm_text
	_delete_button.visible = show_delete
	_normal_settings.visible = _kind == KIND_NORMAL
	_scripted_settings.visible = _kind == KIND_SCRIPTED
	_set_editor_error("")
	_show_only(_editor_view)
	_refresh_editor_view()

func _set_editor_percent(value: float) -> void:
	_syncing = true
	_editor_percent_slider.value = value
	_editor_percent_spin.value = value
	_syncing = false
	_refresh_editor_percent_hint()

func _set_editor_when(turn: int, timing: String) -> void:
	_scripted_turn_spin.value = turn
	_scripted_timing_option.select(maxi(0, TIMING_ORDER.find(timing)))

func _reset_editor_state() -> void:
	_editor_skill_id = ""
	_editor_is_new_creation = false
	_editor_editing_existing = false
	_editor_scripted_index = -1
	_form_active = false
	_form_context = ""
	_has_original_snapshot = false
	_original_skill_snapshot = {}

## 新しく作る: 性能のフォームをその場で開く（フォーム自身の保存/キャンセルは隠し、確定は外側の1つ）。
func _open_editor_for_new() -> void:
	if not draft.can_add_skill():
		return
	_reset_editor_state()
	_editor_is_new_creation = true
	_form_active = true
	_form.open_for_new(tr("通常行動を作る") if _kind == KIND_NORMAL else tr("指定行動を作る"))
	_form.set_awakening_type_available(false)  # 行動の種類に覚醒は無い（ボスの覚醒は一覧の「覚醒」で設定する）
	_form.set_save_cancel_buttons_visible(false)
	_default_percent = default_percent_for_new_normal()
	_set_editor_percent(_default_percent)
	_set_editor_when(1, TIMING_ORDER[0])
	_open_editor(tr("行動を作る") if _kind == KIND_NORMAL else tr("指定行動を作る"), tr("追加する"), false)

## 既存の行動を選んだ: 性能は要約で見せ、「性能を編集」で開く（HARDCORE と同じ）。
func _open_editor_for_existing_pick(skill_id: String) -> void:
	_reset_editor_state()
	_editor_skill_id = skill_id
	_original_skill_snapshot = draft.find_skill(skill_id).duplicate(true)
	_has_original_snapshot = true
	_default_percent = default_percent_for_new_normal()
	_set_editor_percent(_default_percent)
	_set_editor_when(1, TIMING_ORDER[0])
	_open_editor(tr("通常行動の設定") if _kind == KIND_NORMAL else tr("指定行動の設定"), tr("追加する"), false)

func _on_edit_normal_pressed(skill_id: String) -> void:
	_kind = KIND_NORMAL
	_reset_editor_state()
	_editor_skill_id = skill_id
	_editor_editing_existing = true
	_original_skill_snapshot = draft.find_skill(skill_id).duplicate(true)
	_has_original_snapshot = true
	_set_editor_percent(float(_percentages().get(skill_id, 0.0)))
	_open_editor(tr("通常行動を編集"), tr("保存"), true)

func _on_edit_scripted_pressed(index: int) -> void:
	if index < 0 or index >= _scripted().size():
		return
	_kind = KIND_SCRIPTED
	_reset_editor_state()
	var entry: Dictionary = _scripted()[index]
	_editor_skill_id = str(entry.get("skill_id", ""))
	_editor_editing_existing = true
	_editor_scripted_index = index
	_original_skill_snapshot = draft.find_skill(_editor_skill_id).duplicate(true)
	_has_original_snapshot = true
	_set_editor_when(int(entry.get("turn", 1)), str(entry.get("timing", TIMING_ORDER[0])))
	_open_editor(tr("指定行動を編集"), tr("保存"), true)

func _on_edit_performance_pressed() -> void:
	if _editor_skill_id.is_empty():
		return
	_form_context = "edit_performance"
	_form_active = true
	_form.open_for_editing(_editor_skill_id, tr("行動の性能を編集"))
	_form.set_title_visible(true)
	_form.set_save_cancel_buttons_visible(true)
	_refresh_editor_view()

## 性能のフォーム（自身の保存/キャンセルを出している「性能を編集」の間）は、外側の確定ボタン行を隠す
## （入力中のまま外側の確定を押せないように。HARDCORE の _refresh_skill_slot_view() と同じ）。
func _refresh_editor_view() -> void:
	_form.visible = _form_active
	_performance_summary_row.visible = not _form_active
	if not _form_active:
		var skill := draft.find_skill(_editor_skill_id)
		_performance_summary_label.text = str(skill.get("name", "?"))
		_performance_summary_detail.text = RBMActionPatternSummary.skill_performance_line(skill)
		var chip := _performance_summary_row.get_node_or_null("PerformanceSummaryChip") as RBMDesktopBoard.Chip
		if chip != null:
			var icon := RBMDesktopBoard.skill_icon(skill)
			chip.color = RBMDesktopBoard.CHIP_RED if _kind == KIND_SCRIPTED else RBMDesktopBoard.CHIP
			chip.icon = "star" if _kind == KIND_SCRIPTED else str(icon.get("icon", "sword"))
			chip.element = "" if _kind == KIND_SCRIPTED else str(icon.get("element", ""))
			chip.icon_color = RBMDesktop.YELLOW if _kind == KIND_SCRIPTED else RBMDesktopBoard.CHIP_NAME
			chip.queue_redraw()
	_shared_skill_notice.visible = not _editor_skill_id.is_empty() and _skill_use_count(_editor_skill_id) > (1 if _editor_editing_existing else 0)
	_editor_actions_row.visible = not (_form_active and _form_context == "edit_performance")

## その行動を使っている所の数（通常行動・指定行動。表と裏を合わせて）。
func _skill_use_count(skill_id: String) -> int:
	var count := 0
	for back in [false, true]:
		if draft.percentages_of(back).has(skill_id):
			count += 1
		for entry in draft.scripted_of(back):
			if str(entry.get("skill_id", "")) == skill_id:
				count += 1
	return count

func _on_form_saved(skill_id: String) -> void:
	if _form_context == "edit_performance":
		_editor_skill_id = skill_id
		_form_active = false
		_form_context = ""
		main.on_skills_changed()
		_refresh_editor_view()

func _on_form_cancelled() -> void:
	if _form_context == "edit_performance":
		_form_active = false
		_form_context = ""
		_refresh_editor_view()

func _on_confirm_pressed() -> void:
	var skill_id := _editor_skill_id
	if _editor_is_new_creation:
		var data := _form.current_action_data()
		if str(data.get("name", "")).strip_edges().is_empty():
			_set_editor_error(tr("行動名を入力してください"))
			return
		skill_id = draft.add_skill(data)
		if skill_id.is_empty():
			return  # MAX_SKILLS 上限（ボタンの無効化をすり抜けた時の防御）
	if skill_id.is_empty():
		return
	# 新しく足した時は、チップが基板に差さる（2026-12-24、RBMChipInsertFx）。足す前の並びを覚えておく
	var before := {}
	if not _editor_editing_existing and RBMDeskFx.enabled() and is_visible_in_tree():
		before = RBMChipInsertFx.remember(_list_view, main._boss_profile_panel, ["NormalActionPercent_", "NormalActionUsage_", "NormalActionTotalDots", "BossProfileActionsLabel"])
	var kind := _kind
	var turn := int(_scripted_turn_spin.value)
	var timing: String = TIMING_ORDER[_scripted_timing_option.selected]
	if _kind == KIND_NORMAL:
		_commit_normal(skill_id)
	else:
		_commit_scripted(skill_id)
	_has_original_snapshot = false
	_close_editor()
	_sync_normal_actions_enabled_flag()
	main.on_skills_changed()
	refresh()
	if before.is_empty():
		return
	var card_name := "NormalActionCard_%s" % skill_id
	if kind == KIND_SCRIPTED:
		# 同じターン・使い方の中では最後に足される
		for i in range(_scripted().size()):
			var entry: Dictionary = _scripted()[i]
			if int(entry.get("turn", 1)) == turn and str(entry.get("timing", "")) == timing and str(entry.get("skill_id", "")) == skill_id:
				card_name = "ScriptedActionCard_%d" % i
	var card := (_normal_list if kind == KIND_NORMAL else _scripted_list).find_child(card_name, true, false) as Control
	if card != null:
		RBMChipInsertFx.play(main, before, _list_view, card.get_parent(), card, _board, main._boss_profile_panel.cassette)

func _commit_normal(skill_id: String) -> void:
	var value := float(_editor_percent_spin.value)
	if _editor_editing_existing:
		_percentages()[skill_id] = clampf(value, 0.0, 100.0)
		return
	var ids := _normal_skill_ids()
	var was_even := _is_evenly_distributed(ids)
	_percentages()[skill_id] = clampf(value, 0.0, 100.0)
	# 今の使用率が均等で、作者が初期値のまま追加したら、追加後も均等に分け直す
	if not ids.is_empty() and was_even and absf(value - _default_percent) < 0.05:
		draft.equalize_normal_action_percentages_among_normal_actions(_back)

## 編集で発動ターン・タイミングを変えた時は、元の指定行動をいったん外して入れ直す（add_scripted_action() の
## 「同じ(ターン,タイミング)を連続して並べる」既存の約束をそのまま使うため）。変えていなければ、その位置のまま
## 行動だけを入れ替える（↑↓の並べ替えが無いので、同じターン・タイミングの中の実行の順を編集で変えない）。
func _commit_scripted(skill_id: String) -> void:
	var turn := int(_scripted_turn_spin.value)
	var timing: String = TIMING_ORDER[_scripted_timing_option.selected]
	if _editor_scripted_index >= 0:
		var entry: Dictionary = _scripted()[_editor_scripted_index]
		if int(entry.get("turn", 1)) == turn and str(entry.get("timing", "")) == timing:
			entry["skill_id"] = skill_id
			return
		draft.remove_scripted_action(_editor_scripted_index, _back)
	draft.add_scripted_action(turn, skill_id, timing, _back)

## キャンセル: 「性能を編集」で変えた中身は、開いた時の内容へ戻す（HARDCORE と同じ）。
func _on_editor_cancel_pressed() -> void:
	if _has_original_snapshot and not _editor_skill_id.is_empty() and not draft.find_skill(_editor_skill_id).is_empty():
		draft.update_skill(_editor_skill_id, _original_skill_snapshot.duplicate(true))
		main.on_skills_changed()
	_close_editor()
	refresh()

func _on_editor_delete_pressed() -> void:
	if _kind == KIND_NORMAL:
		var skill_id := _editor_skill_id
		_has_original_snapshot = false
		_close_editor()
		_on_delete_normal_pressed(skill_id)
	else:
		var index := _editor_scripted_index
		_has_original_snapshot = false
		_close_editor()
		remove_scripted_action(index)

func _close_editor() -> void:
	_form.visible = false
	_reset_editor_state()
	_show_only(_list_view)

# ---------------------------------------------------------------------------
# 削除
# ---------------------------------------------------------------------------

## 削除は「どこからも使われなくなった時だけ行動そのものを消す」（draft.remove_skill_if_unreferenced()）。
## 先にこのエントリ自身の参照を外してから判定する。使用率が均等だった時は、残りを均等に分け直す。
func _on_delete_normal_pressed(skill_id: String) -> void:
	var was_even := _is_evenly_distributed(_normal_skill_ids())
	_percentages().erase(skill_id)
	draft.remove_skill_if_unreferenced(skill_id)
	if was_even and not _normal_skill_ids().is_empty():
		draft.equalize_normal_action_percentages_among_normal_actions(_back)
	_sync_normal_actions_enabled_flag()
	main.on_skills_changed()
	refresh()

func remove_scripted_action(index: int) -> void:
	if index < 0 or index >= _scripted().size():
		return
	var skill_id := str(_scripted()[index].get("skill_id", ""))
	draft.remove_scripted_action(index, _back)
	draft.remove_skill_if_unreferenced(skill_id)
	main.on_skills_changed()
	refresh()

# ---------------------------------------------------------------------------

## 一覧を作り直す（開いている画面は変えない。HARDCORE の refresh() と同じ）。
func refresh() -> void:
	_sync_normal_actions_enabled_flag()
	var refocus := RBMDesktop.keep_focus(self)
	_rebuild_normal_list()
	_rebuild_scripted_list()
	_rebuild_awakening_card()
	var can_create := draft.can_add_skill()
	_add_normal_button.disabled = not can_create and _pickable_skill_ids(KIND_NORMAL).is_empty()
	_add_scripted_button.disabled = not can_create and _pickable_skill_ids(KIND_SCRIPTED).is_empty()
	_normal_capacity_notice.visible = not can_create
	_scripted_capacity_notice.visible = not can_create
	var ids := _normal_skill_ids()
	_equalize_button.disabled = ids.size() < 2 and (ids.is_empty() or absf(draft.normal_action_percentage_total(_back) - 100.0) < 0.05)
	_percentage_total_label.visible = true
	var shown_total := draft.normal_action_percentage_total(_back) if not ids.is_empty() else 0.0
	_total_dots.text = percent_text(shown_total)
	_total_dots.add_theme_color_override("font_color", Color("ffe38a") if absf(shown_total - 100.0) < 0.05 else Color("ffb0a0"))
	if ids.is_empty():
		# 通常行動0件かつ指定行動0件の時だけ知らせる（is_step_valid() はこの時も真）。
		_percentage_total_label.text = tr("このボスは行動しません") if _scripted().is_empty() else ""
		if _back:
			_percentage_total_label.text = tr("ここが空のままなら表の通常行動を使います")
		_percentage_total_label.add_theme_color_override("font_color", RBMDesktopBoard.HINT if _back else Color("ffd0a0"))
		_percentage_total_label.visible = not _percentage_total_label.text.is_empty()
	else:
		var total := draft.normal_action_percentage_total(_back)
		if absf(total - 100.0) < 0.05:
			# 合計は見出しの右に出す（試作の 06）
			_percentage_total_label.text = tr("使用率の合計: 100.0%")
			_percentage_total_label.visible = false
		else:
			_percentage_total_label.add_theme_color_override("font_color", WARNING_COLOR)
			# 文字の「%」は、% 演算子の左側では必ず「%%」と書く（実行時の書式の失敗を防ぐ）
			_percentage_total_label.text = tr("使用率の合計を100%%にしてください（現在%.1f%%）") % total
	_side.apply()
	refocus.call()
	if _editor_view.visible:
		_refresh_editor_view()

## 覚醒のカード（HARDCORE と同じ内容）。覚醒に対応しない外見では追加できず、その理由を出す。
## まだ無い時は暗い緑の枠に「まだ入っていません」（試作の 06）。
func _rebuild_awakening_card() -> void:
	_clear(_awakening_container)
	var has_awakening := draft.has_awakening()
	_add_awakening_button.visible = not has_awakening
	_add_awakening_button.disabled = not draft.supports_awakening()
	_awakening_unsupported_note.visible = not has_awakening and not draft.supports_awakening()
	if not has_awakening:
		var empty := PanelContainer.new()
		empty.name = "AwakeningEmpty"
		var box := StyleBoxFlat.new()
		box.bg_color = RBMDesktopBoard.GREEN_DEEP
		box.border_color = RBMDesktopBoard.GREEN_LINE
		box.set_border_width_all(2)
		box.content_margin_left = 24
		box.content_margin_top = 6
		box.content_margin_bottom = 6
		empty.add_theme_stylebox_override("panel", box)
		empty.custom_minimum_size = Vector2(0, 44)
		empty.set_meta("desktop_styles", true)
		_awakening_container.add_child(empty)
		var text := Label.new()
		text.text = tr("まだ入っていません")
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		RBMDesktop.style_label(text, RBMDesktopBoard.HINT)
		text.set_meta("desktop_styles", true)
		empty.add_child(text)
		return
	var awakening := draft.awakening
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	_awakening_container.add_child(line)
	var card := _make_card(line, "AwakeningCardButton", _on_awakening_pressed, {}, RBMDesktopBoard.GREEN_DEEP)
	card.icon = "star"
	card.icon_color = Color("ffd76a")
	card.element = ""
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", RBMDesktop.tight(-2))
	card.add_child(info)
	var when := _chip_name(info, RBMActionPatternSummary.when_line(awakening.get("conditions", []), str(awakening.get("condition_logic", RBMActionPatternRules.DEFAULT_CONDITION_LOGIC)), draft), "AwakeningWhen")
	card.tooltip_text = when.text  # 長い条件2つ（英語）は「…」で切れるので、全部の文をツールチップで読める（HARDCORE の札と同じ）
	_chip_detail(info, RBMActionPatternSummary.awakening_buff_line(awakening), "AwakeningBuff")
	_chip_detail(info, RBMActionPatternSummary.awakening_heal_line(awakening), "AwakeningHeal").visible = not (awakening.get("heal", {}) as Dictionary).is_empty()
	_finish_card(card)
	var edit := RBMDesktopBoard.edit_button("AwakeningEdit")
	edit.pressed.connect(_on_awakening_pressed)
	line.add_child(edit)

func _on_awakening_pressed() -> void:
	if not draft.has_awakening() and not draft.supports_awakening():
		return
	awakening_requested.emit()

## Esc（PX-13、2026-10-18）を、この STEP の中の画面が受け取ったら true（RBMCreatorMain が STEP を戻らない）。
## 一覧から開いた画面なら1つ前へ戻る（追加の方法 → 一覧、既存から選ぶ → 追加の方法、設定 → キャンセル）。
## 性能の編集の欄（フォーム）を開いている時は何もしない（入力中の内容を Esc で失わないように）。
func escape() -> bool:
	if _list_view.visible:
		return false
	if _form_active:
		return true
	if _editor_view.visible:
		_on_editor_cancel_pressed()
	elif _pick_existing_view.visible:
		_show_only(_add_choice_view)
	else:
		_show_only(_list_view)
	return true

## 画面の上の「ガイド」で開くページ（RBMDemoGuide の image の名前、2026-12-09）。設定の画面を開いていれば
## 通常行動なら行動の作り方、指定行動なら指定行動のページ。
func guide_page_id() -> String:
	if _editor_view.visible or _add_choice_view.visible or _pick_existing_view.visible:
		return "make_scripted" if _kind == KIND_SCRIPTED else "make_action_new"
	return "make_awakened_actions" if _back else "make_step3"

func is_step_valid() -> bool:
	return draft.step4_is_valid()

func validation_message() -> String:
	var heal_problems := draft.heal_limit_problems()
	if not heal_problems.is_empty():
		return heal_problems[0]
	if draft.has_zero_percent_normal_actions_only():
		return tr("通常行動の使用率がすべて0%です。使用率を設定してください")
	if draft.normal_actions_enabled and absf(draft.normal_action_percentage_total() - 100.0) >= 0.05:
		return tr("使用率の合計を100%%にしてください（現在%.1f%%）") % draft.normal_action_percentage_total()
	return draft.awakened_actions_problem()
