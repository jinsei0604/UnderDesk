class_name RBMCreatorStep4ActionPatterns
extends Control

## RPG BOSS MAKER — HARDCORE Creator STEP3「行動」画面（2026-10-28 作り直し、ユーザー確定仕様・案A）。
##
## 「通常行動」は戦闘のターン番号ごとの設定表（RBMCreatorDraft.turn_actions）。N ターン目には N 番目の
## 設定を使い、最後の次は1ターン目へ戻る。各ターンの決め方は「確定」「使用率で抽選」「条件で分岐」の
## どれか1つ（条件と使用率は同じターンで組み合わせない）。使用回数の制限は無い。
## 画面は3段: ① 一覧（通常行動のターンのカード・ターン開始/終了時に追加する行動・覚醒、見出しごとに
## 仕切り線） → ② ターンの設定（ターンのカードを押す） → ③ 行動の詳細（行動のカードを押す。性能の編集・
## 削除・条件・使用率はここ）。カードは SIMPLE の通常行動のカードと同じ見た目（テーマの Button の枠）。
## 使用率は「使用率で抽選」の候補だけに出し、確定・条件で決まる行動には出さない（100% も出さない）。
##
## 旧方式（action_sequence、順番に回して飛ばす）の編集画面は廃止した。旧方式のデータはテスト用のため
## 変換しない（ユーザー確定）。戦闘・読み込みは互換のため RBMBattle / RBMDefinitionLoader に残っている。
##
## 画面遷移は「複数のビューを1つの ScrollContent へ並べ、_show_only() で1つだけ見せる」方式のまま。
## 性能のフォーム(_form)と条件の入力欄(_condition_block)は reparent() で詳細画面の差し込み場所へ移して使う。

var draft: RBMCreatorDraft
var main: Node

## SIMPLE の行動画面から覚醒だけを開いた時（2026-10-29 ユーザー確定: ボスの覚醒は SIMPLE でも HARDCORE と同じ設定）、
## 覚醒の画面を閉じたら一覧へは戻らずにこれを出す（RBMCreatorStep4 が SIMPLE の画面へ戻す）。
signal awakening_only_closed

const WARNING_COLOR := Color(1.0, 0.45, 0.4)
## 使用率のスライダーの最小の大きさ。この画面は左右に80pxずつ余白があり SIMPLE より中央の欄が狭いので、
## 1280×720 でも数値の入力欄と並んで欄に収まる幅にする（幅いっぱいには広がる）。
const PERCENT_SLIDER_MIN_SIZE := Vector2(200.0, 28.0)
## 条件の入力欄の見出しの幅（「キャラクター」が収まる幅）と、数値の欄の最小の大きさ。
const CONDITION_LABEL_WIDTH := 120.0
const CONDITION_SPIN_MIN_SIZE := Vector2(140.0, 0.0)
## ターン開始・終了時に追加する行動のタイミング（SIMPLE の指定行動と同じ値。HARDCORE では
## 「通常行動の代わり」は使わない——それはターンごとの通常行動が受け持つ）。
const EXTRA_TIMINGS := ["turn_start_interrupt", "turn_end_interrupt"]
const EXTRA_TIMING_LABELS := {"turn_start_interrupt": "ターン開始時に追加で使う", "turn_end_interrupt": "ターン終了時に追加で使う"}

## 詳細画面（③）を何のために開いているか。
const CONTEXT_TURN_ENTRY := "turn_entry"  # ターンの候補・条件の行（_entry_index、-1 は追加）
const CONTEXT_TURN_ELSE := "turn_else"    # 条件で分岐の「それ以外」
const CONTEXT_EXTRA := "extra"            # ターン開始・終了時に追加する行動（_entry_index は scripted_actions の位置、-1 は追加）
const CONTEXT_AWAKENING := "awakening"
## 覚醒の条件を足した時の、ボスHPの最初の数字（2026-12-30 ユーザー確定。0% のままだと一度も覚醒しない）。
const AWAKENING_START_PERCENT := 50.0

# ---------------------------------------------------------------------------
# 画面骨格
# ---------------------------------------------------------------------------

var _scroll_container: ScrollContainer
var _scroll_content: VBoxContainer
var _all_views: Array[Control] = []

var _list_view: VBoxContainer
var _turn_view: VBoxContainer
var _add_choice_view: VBoxContainer
var _pick_existing_view: VBoxContainer
var _entry_view: VBoxContainer

# --- ① 一覧 ---
var _turn_list: VBoxContainer
var _turn_loop_note: Label
var _add_turn_button: Button
var _extra_list: VBoxContainer
var _add_extra_button: Button
var _awakening_container: VBoxContainer
var _add_awakening_button: Button
var _awakening_unsupported_note: Label

# --- ② ターンの設定 ---
var _turn_title: Label
var _turn_mode_buttons := {}  # mode -> Button
var _turn_entry_list: VBoxContainer
var _turn_total_label: Label
var _add_turn_entry_button: Button
var _equalize_turn_button: Button
var _turn_problem_label: Label
var _turn_delete_button: Button

# --- 追加の方法・既存の行動から選ぶ ---
var _add_choice_title: Label
var _add_choice_pick_existing_button: Button
var _pick_existing_list: VBoxContainer

# --- ③ 行動の詳細 ---
var _entry_title: Label
var _performance_summary_row: HBoxContainer
var _performance_summary_label: Label
var _performance_summary_detail: Label
var _shared_skill_notice: Label
var _form_slot: MarginContainer
var _condition_slot: MarginContainer
var _weight_block: VBoxContainer
var _weight_slider: HSlider
var _weight_spin: SpinBox
var _extra_block: VBoxContainer
var _extra_turn_spin: SpinBox
var _extra_timing_option: OptionButton
var _else_note: Label
var _entry_error_label: Label
var _entry_actions_row: HBoxContainer
## 紙の下の段（スクロールしない）と、画面ごとの中身の置き場。
var _sheet_footer: MarginContainer
var _footer_slots := {}
var _entry_confirm_button: Button
var _entry_delete_button: Button
var _syncing_weight := false

# --- 共有: 性能のフォーム ---
var _form: RBMActionEditorForm
## "" | "edit_performance"（③で「性能を編集」を開いている。フォーム自身の保存/キャンセルを使う）
var _form_context: String = ""

# --- 共有: 条件の入力欄（条件で分岐の行・覚醒） ---
var _condition_block: VBoxContainer
var _condition_list: VBoxContainer
var _condition_logic_option: OptionButton
var _add_condition_button: Button
var _condition_editor: VBoxContainer
var _condition_category_option: OptionButton
var _condition_compare_row: HBoxContainer
var _condition_compare_label: Label
var _condition_compare_option: OptionButton
var _condition_percent_row: HBoxContainer
var _condition_percent_spin: SpinBox
var _condition_turn_row: HBoxContainer
var _condition_turn_spin: SpinBox
var _condition_n_row: HBoxContainer
var _condition_n_spin: SpinBox
var _condition_count_row: HBoxContainer
var _condition_count_spin: SpinBox
var _condition_character_row: HBoxContainer
var _condition_character_option: OptionButton
var _condition_error_label: Label
var _pending_conditions: Array = []
var _pending_condition_logic: String = RBMActionPatternRules.DEFAULT_CONDITION_LOGIC
## 条件の入力欄が今まさに編集している条件の位置（-1 は閉じている）。入力は即時にこの条件へ反映する。
var _editing_condition_index: int = -1

# --- 状態 ---
## ② で編集中のターン（保存で初めて draft へ書く）。_turn_index は -1 なら新しいターン。
var _turn_index: int = -1
var _pending_turn: Dictionary = {}
## ②/③ を開いた時点の draft.skills（キャンセルで元へ戻す。途中で作った行動・性能の変更も戻る）。
var _skills_snapshot: Array[Dictionary] = []
var _skills_snapshot_taken := false
## ③ の状態
var _entry_context: String = ""
var _entry_index: int = -1
var _entry_skill_id: String = ""
var _entry_is_new_creation := false
## ③ を「追加」で開いた時、どの追加の方法から来たか（キャンセルで戻る先）。
var _add_target_context: String = ""
## SIMPLE から覚醒だけを開いているか（open_awakening_only()）。
var _awakening_only := false
## 2026-12-21（試作 09「覚醒を編集」）: 覚醒の設定の紙（左に覚醒後の姿・右に条件と内容・下に流れ）と、SIMPLE から開いた時の暗い幕
var _dim: Control
var _entry_columns: HBoxContainer
var _entry_right: VBoxContainer
var _awakening_art_box: VBoxContainer
var _awakening_art: AwakenedArt
var _awakening_flow: HFlowContainer
var _flow_key := ""
## ターンの並べ替えで動かしているカードと、動かし始めた位置。
var _board: RBMDesktopBoard.Board
var _sheet: PanelContainer
## 基板の表・裏（裏 = 覚醒した後の行動。RBMCreatorStep4 の札で裏返す）
var _side: RBMActionBoardSide
var _back: bool:
	get:
		return _side != null and _side.back
var _back_turn_note: Label
var _drag_card: PanelContainer = null
var _drag_from := -1
const DRAG_SCROLL_EDGE := 48.0
const DRAG_SCROLL_STEP := 12

func setup(p_draft: RBMCreatorDraft, p_main: Node) -> void:
	draft = p_draft
	main = p_main
	_build_ui()

## 今の面（表か裏）の行動。
func _turns() -> Array[Dictionary]:
	return draft.turns_of(_back)

func _scripted() -> Array[Dictionary]:
	return draft.scripted_of(_back)

## 基板を裏返す（RBMCreatorStep4 が呼ぶ）。
func set_back(on: bool) -> void:
	if on != _back and not _list_view.visible:
		_restore_skills_snapshot()  # 開いたままの設定は、前の面のもの
		_close_entry_to_list()
	_side.back = on
	_board.back = on
	if _list_view.visible:
		_scroll_container.scroll_vertical = 0
	refresh()

func _build_ui() -> void:
	# 2026-12-21（パソコンとカセットの世界、試作の 10・11）: 一覧は緑の基板の上。ターンの設定などは紙の上。
	_board = RBMDesktopBoard.Board.new()
	add_child(_board)
	_sheet = PanelContainer.new()
	_sheet.name = "Step3AdvancedSheet"
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.offset_right = -6
	_sheet.offset_bottom = -8
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_theme_stylebox_override("panel", RBMDesktop.paper_box(0.0))
	_sheet.set_meta("desktop_styles", true)
	_sheet.visible = false
	add_child(_sheet)
	_scroll_container = ScrollContainer.new()
	_scroll_container.name = "Step3AdvancedScroll"
	_scroll_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	## 横スクロールは無し(縦のみ)。子は表示幅へ収める(EXPAND_FILL/折り返し)。
	_scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll_container)

	var margin := MarginContainer.new()
	margin.name = "Step3AdvancedScrollMargin"
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 18)
	_scroll_container.add_child(margin)

	_scroll_content = VBoxContainer.new()
	_scroll_content.name = "Step3AdvancedScrollContent"
	_scroll_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(_scroll_content)

	_form = RBMActionEditorForm.new()
	_form.name = "SharedActionEditorForm"
	_form.setup(draft)
	_form.saved.connect(_on_form_saved)
	_form.cancelled.connect(_on_form_cancelled)
	_form.type_changed.connect(_on_form_type_changed)
	_condition_block = _build_condition_block()

	_list_view = _build_list_view()
	_side = RBMActionBoardSide.new(draft, _list_view, {
		"NormalActionsHeaderHint": [tr("1ターンずつ順番に使う"), tr("覚醒したら1ターン目から始まる")],
		"AwakeningHeaderHint": [tr("条件を満たすと、姿と強さが変わる"), tr("条件を満たすとこの裏の行動に切り替わる")],
	}, _on_make_back_pressed, _on_copy_back_pressed)
	_turn_view = _build_turn_view()
	_add_choice_view = _build_add_choice_view()
	_pick_existing_view = _build_pick_existing_view()
	_entry_view = _build_entry_view()
	_all_views = [_list_view, _turn_view, _add_choice_view, _pick_existing_view, _entry_view]
	for view in _all_views:
		_scroll_content.add_child(view)
		(view as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_sheet_footer()
	_form_slot.add_child(_form)
	_condition_slot.add_child(_condition_block)
	_form.visible = false
	_apply_entry_sheet_layout()
	_show_only(_list_view)

func _show_only(view: Control) -> void:
	for v in _all_views:
		v.visible = (v == view)
	if is_instance_valid(_board):
		_board.visible = view == _list_view
		_sheet.visible = view != _list_view
	if is_instance_valid(_sheet_footer):
		_sheet_footer.visible = _footer_slots.has(view)
		for v in _footer_slots:
			(_footer_slots[v] as Control).visible = v == view
	if is_instance_valid(_dim):
		_lift_sheet(view != _list_view)
	_scroll_container.scroll_vertical = 0

# ---------------------------------------------------------------------------
# 覚醒の設定の紙（2026-12-21「パソコンとカセットの世界」試作 09）
# ---------------------------------------------------------------------------

## 設定の紙（ターン・行動・覚醒）を開いている間は、紙を少し大きくして画面全体を暗くする（試作 07〜11）。
const SHEET_GROW := [-20.0, -24.0, 11.0, 11.0]
## 紙の下の段（やめる・保存）の高さ。
const FOOTER_HEIGHT := 68.0

func _apply_entry_sheet_layout() -> void:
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
	# 左に覚醒後の姿、右に条件・内容（覚醒の時だけ左を出す。ほかの行動では右だけ＝今までどおり）
	_entry_columns = HBoxContainer.new()
	_entry_columns.name = "EntryColumns"
	_entry_columns.add_theme_constant_override("separation", 24)
	_entry_view.add_child(_entry_columns)
	_entry_view.move_child(_entry_columns, _form_slot.get_index())
	_awakening_art_box = VBoxContainer.new()
	_awakening_art_box.name = "AwakeningArtBox"
	_awakening_art_box.add_theme_constant_override("separation", 6)
	_entry_columns.add_child(_awakening_art_box)
	_awakening_art = AwakenedArt.new()
	_awakening_art.name = "AwakeningArt"
	_awakening_art.custom_minimum_size = Vector2(264, 232)
	_awakening_art_box.add_child(_awakening_art)
	var caption := Label.new()
	caption.name = "AwakeningArtCaption"
	caption.text = tr("覚醒すると、この姿になる")
	RBMDesktop.style_label(caption, RBMDesktop.GRAY, false, true)
	_awakening_art_box.add_child(caption)
	_entry_right = VBoxContainer.new()
	_entry_right.name = "EntryRightColumn"
	_entry_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entry_right.add_theme_constant_override("separation", 12)
	_entry_columns.add_child(_entry_right)
	_form_slot.reparent(_entry_right)
	_condition_slot.reparent(_entry_right)
	# 流れ（覚醒の時だけ）: 条件 ▶ 姿が変わる ▶ 自己強化 ▶ HP回復
	_awakening_flow = HFlowContainer.new()
	_awakening_flow.name = "AwakeningFlowRow"
	_awakening_flow.add_theme_constant_override("h_separation", 10)
	_awakening_flow.add_theme_constant_override("v_separation", 6)
	_entry_view.add_child(_awakening_flow)
	_entry_view.move_child(_awakening_flow, _entry_columns.get_index() + 1)
	_awakening_line = ColorRect.new()
	_awakening_line.name = "AwakeningFlowLine"
	_awakening_line.color = Color("cbbd9d")
	_awakening_line.custom_minimum_size.y = 2
	_awakening_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_entry_view.add_child(_awakening_line)
	_entry_view.move_child(_awakening_line, _awakening_flow.get_index())
	# 条件: 見出しは紫の線、種類と比べ方は横並びの札
	var heading := _condition_block.get_child(0) as Label
	heading.name = "ConditionHeading"
	_condition_heading(heading)
	_arrange_condition_editor(heading)
	_arrange_entry_rows()
	# 下の操作: 左に「やめる」・削除、右に確定（試作 08・09 と同じ並び）
	var cancel := _entry_actions_row.get_node("EntryCancelButton") as Button
	cancel.text = tr("やめる")
	RBMDesktop.style_button(cancel, "sub")
	cancel.custom_minimum_size = Vector2(144, 48)
	RBMDesktop.style_button(_entry_delete_button, "red")
	_entry_delete_button.custom_minimum_size.y = 48
	RBMDesktop.style_button(_entry_confirm_button, "main")
	_entry_confirm_button.custom_minimum_size = Vector2(188, 52)
	_entry_actions_row.add_theme_constant_override("separation", 16)
	var spacer := Control.new()
	spacer.name = "EntryActionsSpacer"
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entry_actions_row.add_child(spacer)
	_entry_actions_row.move_child(cancel, 0)
	_entry_actions_row.move_child(_entry_delete_button, 1)
	_entry_actions_row.move_child(spacer, 2)
	_entry_actions_row.move_child(_entry_confirm_button, 3)
	for node in [_dim, _entry_columns, _awakening_flow, _entry_actions_row, _sheet_footer, heading]:
		RBMDesktopControls.mark(node)
	for node in [_condition_category_option.get_parent(), _condition_compare_option.get_parent()]:
		RBMDesktopControls.mark(node)

## 下の段（やめる・削除・保存）は、中身が長くてスクロールする時も紙の下の端にずっと見えるように、スクロールの外に置く。
func _build_sheet_footer() -> void:
	_sheet_footer = MarginContainer.new()
	_sheet_footer.name = "Step3AdvancedSheetFooter"
	_sheet_footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_sheet_footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sheet_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet_footer.add_theme_constant_override("margin_left", 24)
	_sheet_footer.add_theme_constant_override("margin_right", 32)
	_sheet_footer.add_theme_constant_override("margin_top", 6)
	_sheet_footer.add_theme_constant_override("margin_bottom", 14)
	_sheet_footer.z_index = RBMDesktop.Z_SHEET
	_sheet_footer.visible = false
	add_child(_sheet_footer)
	for pair in [[_turn_view, _turn_view.get_node("TurnActionsRow")], [_entry_view, _entry_actions_row]]:
		var slot := MarginContainer.new()
		slot.name = str((pair[1] as Node).name) + "Slot"
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sheet_footer.add_child(slot)
		(pair[1] as Control).reparent(slot, false)
		_footer_slots[pair[0]] = slot

func _mirror_option(option: OptionButton, node_name: String, short_labels: Dictionary = {}, font_px: int = RBMDesktop.SIZE_SMALL, pad_h: float = 12.0) -> void:
	var seg := RBMDesktopControls.OptionSegments.new(option, RBMDesktopControls.SEG_PURPLE, font_px, pad_h, short_labels)
	seg.name = node_name
	var parent := option.get_parent()
	parent.add_child(seg)
	parent.move_child(seg, option.get_index())
	option.visible = false

## 「覚醒する条件」などの小見出し（左に紫の縦線）。
## 条件（試作 09・11）: 種類の札 → 「ボスHPが [50%] [以下|以上] なら」の1行。右の端の「×」で外す。
## ほかの条件は上に1行ずつ（「直す」でその条件を開く）。条件が1つでもある時、足すのは見出しの右の青い字。
func _arrange_condition_editor(heading: Label) -> void:
	var ja := RBMDesktop.wide_script()
	_condition_block.add_theme_constant_override("separation", 6)
	_condition_editor.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	head.name = "ConditionHeadRow"
	_condition_block.add_child(head)
	_condition_block.move_child(head, 0)
	heading.reparent(head, false)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_condition_link = Button.new()
	_add_condition_link.name = "AddConditionLink"
	_add_condition_link.text = tr("＋ 条件を足す")
	_add_condition_link.pressed.connect(_on_add_condition_pressed)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		_add_condition_link.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_add_condition_link.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	for key in ["font_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		_add_condition_link.add_theme_color_override(key, RBMDesktop.BLUE)
	_add_condition_link.add_theme_color_override("font_hover_color", RBMDesktop.BLUE.lightened(0.25))
	_add_condition_link.add_theme_font_override("font", RBMDesktop.font_small())
	_add_condition_link.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
	head.add_child(_add_condition_link)
	RBMDesktop.style_button(_add_condition_button, "sub")
	RBMDesktopControls.mark(_add_condition_button)
	_mirror_option(_condition_logic_option, "ConditionLogicSegments")
	# 編集中の条件: 札と文の右に「×」
	var editing := HBoxContainer.new()
	editing.name = "ConditionEditingRow"
	editing.add_theme_constant_override("separation", 6)
	_condition_block.add_child(editing)
	_condition_block.move_child(editing, _condition_editor.get_index())
	_condition_editor.reparent(editing, false)
	_condition_editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_remove_editing_button = Button.new()
	_remove_editing_button.name = "RemoveEditingConditionButton"
	_remove_editing_button.text = tr("この条件を削除")
	_remove_editing_button.pressed.connect(func(): _remove_condition(_editing_condition_index))
	editing.add_child(_remove_editing_button)
	RBMDesktopControls.cross_button(_remove_editing_button)
	_remove_editing_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_remove_editing_button.visible = false
	var seg_px := RBMDesktop.SIZE if ja else RBMDesktop.SIZE_SMALL
	_mirror_option(_condition_category_option, "ConditionCategorySegments", {tr("攻略側生存人数"): tr("生存人数"), tr("特定キャラクターの状態"): tr("仲間の状態")}, seg_px, 12.0 if ja else 10.0)
	_mirror_option(_condition_compare_option, "ConditionCompareSegments", {}, seg_px, 12.0 if ja else 10.0)
	((_condition_category_option.get_parent() as Control).get_child(0) as Control).visible = false
	_condition_compare_label.visible = false
	# 値の欄と比べ方を1行の文にする（入らない時は次の行へ）
	var sentence := HFlowContainer.new()
	sentence.name = "ConditionSentence"
	sentence.add_theme_constant_override("h_separation", 10)
	sentence.add_theme_constant_override("v_separation", 6)
	_condition_editor.add_child(sentence)
	var words := {_condition_percent_row: ["ボスHPが", "%"], _condition_turn_row: ["", "ターン目"], _condition_n_row: ["", "ターン"], _condition_count_row: ["生き残りが", "人"], _condition_character_row: ["", "が"]}
	for row in [_condition_percent_row, _condition_turn_row, _condition_n_row, _condition_count_row, _condition_character_row]:
		var hb := row as HBoxContainer
		hb.reparent(sentence, false)
		hb.add_theme_constant_override("separation", 10)
		var lead := hb.get_child(0) as Label
		lead.custom_minimum_size.x = 0
		lead.text = tr(words[row][0]) if words[row][0] != "" else ""
		lead.visible = words[row][0] != ""
		RBMDesktop.style_label(lead, RBMDesktop.INK)
		var spin := hb.get_child(1) as SpinBox
		if spin != null:
			RBMCreatorStep2Stats.style_dot_spin(spin, true)
			spin.custom_minimum_size = Vector2(118, 42)
		if row == _condition_percent_row:
			RBMDesktopControls.unit(spin, "%")
		elif ja or row in [_condition_turn_row, _condition_n_row]:
			var unit := Label.new()
			unit.text = tr(words[row][1])
			unit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			RBMDesktop.style_label(unit, RBMDesktop.INK)
			hb.add_child(unit)
			if not ja:
				hb.move_child(unit, 1)
	_condition_character_option.custom_minimum_size = Vector2(170, 42)
	_condition_compare_row.reparent(sentence, false)
	_condition_tail = Label.new()
	_condition_tail.name = "ConditionTail"
	_condition_tail.custom_minimum_size.y = 42
	_condition_tail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_condition_tail.visible = ja  # 日本語の文の終わり（なら・になったら）。英語は文の形が違うので出さない
	RBMDesktop.style_label(_condition_tail, RBMDesktop.INK)
	sentence.add_child(_condition_tail)
	RBMDesktopControls.mark(_condition_block)

var _awakening_line: ColorRect
var _add_condition_link: Button
var _remove_editing_button: Button
var _condition_tail: Label

## 行動の詳細の行（SIMPLE の設定の紙＝試作 07・08 と同じ見た目）: 性能は濃いチップ、使用率・発動ターンは数字の欄、発動タイミングは札。
func _arrange_entry_rows() -> void:
	_entry_view.add_theme_constant_override("separation", 10)
	_performance_summary_row.add_theme_constant_override("separation", 16)
	_performance_chip = RBMDesktopBoard.Chip.new()
	_performance_chip.name = "EntryPerformanceChip"
	_performance_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_performance_summary_row.add_child(_performance_chip)
	_performance_summary_row.move_child(_performance_chip, 0)
	_performance_summary_detail = RBMDesktopBoard.summary_lines(_performance_chip, _performance_summary_label, "EntryPerformanceDetail")
	RBMDesktopControls.under_chip(_shared_skill_notice)
	var edit := _performance_summary_row.get_node("EntryEditPerformanceButton") as Button
	RBMDesktop.style_button(edit, "sub")
	edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# 使用率
	var weight_row := _weight_spin.get_parent() as HBoxContainer
	weight_row.add_theme_constant_override("separation", 12)
	_weight_slider.visible = false
	var weight_caption := _weight_block.get_child(0) as Label
	weight_caption.text = tr("使用率")
	weight_caption.reparent(weight_row, false)
	weight_row.move_child(weight_caption, 0)
	RBMDesktopControls.row_caption(weight_caption)
	RBMCreatorStep2Stats.style_dot_spin(_weight_spin)
	_weight_spin.custom_minimum_size = Vector2(176, 44)
	RBMDesktopControls.unit(_weight_spin, "%")
	# ターンの始め・終わりに足す行動
	_extra_block.add_theme_constant_override("separation", 12)
	for row in _extra_block.get_children():
		(row as HBoxContainer).add_theme_constant_override("separation", 12)
		RBMDesktopControls.row_caption((row as HBoxContainer).get_child(0) as Label)
	RBMCreatorStep2Stats.style_dot_spin(_extra_turn_spin)
	_extra_turn_spin.custom_minimum_size = Vector2(150, 44)
	_mirror_option(_extra_timing_option, "ExtraTimingSegments", {}, RBMDesktop.SIZE if RBMDesktop.wide_script() else RBMDesktop.SIZE_SMALL)
	(_extra_block.find_child("ExtraTimingSegments", true, false) as RBMDesktopControls.OptionSegments).set_color(RBMDesktop.RED)
	for node in [_performance_summary_row, _weight_block, _extra_block]:
		RBMDesktopControls.mark(node)

var _performance_chip: RBMDesktopBoard.Chip

static func _condition_heading(label: Label) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.border_color = RBMDesktopControls.SEG_PURPLE
	box.border_width_left = 6
	box.content_margin_left = 14
	label.add_theme_stylebox_override("normal", box)
	RBMDesktop.style_label(label, RBMDesktop.INK, true)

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
	if on:
		# 中身は紙の下の端（下の段がある時はその上）で切る。紙の外へはみ出して見えないように。
		_sheet_footer.offset_left = _scroll_container.offset_left
		_sheet_footer.offset_right = _scroll_container.offset_right
		_sheet_footer.offset_bottom = _sheet.offset_bottom - 4.0
		_sheet_footer.offset_top = _sheet_footer.offset_bottom - FOOTER_HEIGHT
		_scroll_container.offset_bottom = _sheet_footer.offset_top if _sheet_footer.visible else _sheet.offset_bottom - 4.0
		_scroll_container.offset_right = _sheet.offset_right  # つまみも紙の中に
	var margin := _scroll_content.get_parent() as MarginContainer
	margin.add_theme_constant_override("margin_right", 26 if on else 32)

## 行動の設定の帯の色（表の行動＝緑、裏＝覚醒した後の行動＝紫）。
func _action_band() -> Color:
	return RBMDesktopControls.BAND_PURPLE if _back else RBMDesktopControls.BAND_GREEN

func _set_band_color(title: Label, color: Color) -> void:
	var box := title.get_theme_stylebox("normal") as StyleBoxFlat
	if box != null:
		box.bg_color = color
		box.border_color = color.lightened(0.18)

## 覚醒の紙の並び: 覚醒の時は左に姿・右は条件が先。ほかの行動では姿を隠し、内容（フォーム）が先。
func _arrange_entry_for(awakening: bool) -> void:
	_awakening_art_box.visible = awakening
	_awakening_flow.visible = awakening
	_awakening_line.visible = awakening
	_entry_right.move_child(_condition_slot, 0 if awakening else 1)
	(_condition_block.get_node("ConditionHeadRow/ConditionHeading") as Label).text = tr("覚醒する条件") if awakening else tr("条件")
	_set_band_color(_entry_title, RBMDesktopControls.BAND_PURPLE if awakening else _action_band())
	var accent := RBMDesktopControls.SEG_PURPLE if awakening else RBMDesktopControls.SEG_GREEN
	for seg_name in ["ConditionCategorySegments", "ConditionCompareSegments", "ConditionLogicSegments"]:
		(_condition_block.find_child(seg_name, true, false) as RBMDesktopControls.OptionSegments).set_color(accent)
	((_condition_block.get_node("ConditionHeadRow/ConditionHeading") as Label).get_theme_stylebox("normal") as StyleBoxFlat).border_color = accent
	if awakening:
		_awakening_art.boss = RBMVisualAssets.boss_asset(str(draft.appearance_id))
		_flow_key = ""
		_refresh_awakening_flow()

func _process(_delta: float) -> void:
	if _awakening_flow != null and _awakening_flow.is_visible_in_tree() and Engine.get_process_frames() % 10 == 0:
		_refresh_awakening_flow()

## 流れ（今の入力の覚醒が、どの順に起きるか）。入力が変わった時だけ作り直す。
func _refresh_awakening_flow() -> void:
	var data := _form.current_action_data()
	var awakening := {"buff": data.get("buff", {}), "heal": data.get("heal", {})}
	var steps: Array = []
	var when := RBMActionPatternSummary.conditions_text(_pending_conditions, _pending_condition_logic, draft) if not _pending_conditions.is_empty() else tr("条件なし")
	steps.append([when, false])
	steps.append([tr("姿が変わる"), true])
	if not (awakening["buff"] as Dictionary).is_empty():
		var buff: Dictionary = awakening["buff"]
		steps.append([RBMPlural.fix(tr("ATK%s倍（%dターン）") % [String.num(float(buff.get("buff_multiplier", 1.0)), 2), int(buff.get("duration_turns", 1))]), false])
	if not (awakening["heal"] as Dictionary).is_empty():
		steps.append([tr("HP%d回復") % draft.resolved_heal_amount(awakening["heal"]), false])
	var key := str(steps)
	if key == _flow_key:
		return
	_flow_key = key
	for child in _awakening_flow.get_children():
		_awakening_flow.remove_child(child)
		child.queue_free()
	var caption := Label.new()
	caption.text = tr("流れ")
	RBMDesktop.style_label(caption, RBMDesktop.INK, true)
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_awakening_flow.add_child(caption)
	for i in range(steps.size()):
		var step := HBoxContainer.new()  # 矢印と札は一緒に次の行へ送る
		step.add_theme_constant_override("separation", 10)
		_awakening_flow.add_child(step)
		if i > 0:
			var arrow := TextureRect.new()
			arrow.texture = RBMDesktop.icon_texture("R", RBMDesktop.GRAY)
			arrow.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			step.add_child(arrow)
		var chip := Label.new()
		chip.name = "AwakeningFlowStep_%d" % i
		chip.text = str(steps[i][0])
		var strong := bool(steps[i][1])
		RBMDesktop.style_label(chip, Color.WHITE if strong else RBMDesktop.INK, strong, true)
		var box := StyleBoxFlat.new()
		box.bg_color = RBMDesktopControls.BAND_PURPLE if strong else RBMDesktop.PAPER_CELL
		box.content_margin_left = 10
		box.content_margin_right = 10
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		chip.add_theme_stylebox_override("normal", box)
		chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		step.add_child(chip)
	RBMDesktopControls.mark(_awakening_flow)

## 覚醒後の姿（その姿が無いボスは今の姿）を、そのボスの背景の上に描く。
class AwakenedArt:
	extends Control
	var boss := "":
		set(v):
			if boss == v:
				return
			boss = v
			_bg = RBMCassette._load(RBMCassette.BG_DIR + boss + "/background.png") if boss != "" else null
			var path := RBMCassette.CART_DIR + "boss/boss_%s_aw.png" % boss
			if boss == "" or not ResourceLoader.exists(path):
				path = RBMCassette.CART_DIR + "boss/boss_%s.png" % boss
			_sprite = RBMCassette._load(path) if boss != "" else null
			queue_redraw()
	var _bg: Texture2D
	var _sprite: Texture2D
	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		resized.connect(queue_redraw)
	func _draw() -> void:
		var box := Rect2(Vector2.ZERO, size)
		draw_rect(box, RBMDesktop.INK)
		var inner := box.grow(-3)
		if _bg != null:
			var src_h := float(_bg.get_height()) * 0.8
			var src_w := minf(float(_bg.get_width()), src_h * inner.size.x / inner.size.y)
			src_h = src_w * inner.size.y / inner.size.x
			draw_texture_rect_region(_bg, inner, Rect2((_bg.get_width() - src_w) * 0.5, (_bg.get_height() - src_h) * 0.5, src_w, src_h))
		else:
			draw_rect(inner, Color("3f6468"))
		if _sprite != null:
			var k := maxf(1.0, floorf(minf(inner.size.y * 0.8 / float(_sprite.get_height()), inner.size.x * 0.9 / float(_sprite.get_width()))))
			var sz := Vector2(_sprite.get_width(), _sprite.get_height()) * k
			var at := Vector2(inner.position.x + (inner.size.x - sz.x) / 2.0, inner.end.y - sz.y - 6.0)
			if at.y < inner.position.y + 4.0:
				# 枠より背の高い絵（ぬいぐるみ・番人など）は縮めず、顔を見せて足もとを枠で切る
				at.y = inner.position.y + 4.0
				draw_texture_rect_region(_sprite, Rect2(at, Vector2(sz.x, inner.end.y - at.y)), Rect2(0, 0, _sprite.get_width(), (inner.end.y - at.y) / k))
			else:
				draw_texture_rect(_sprite, Rect2(at, sz), false)

# ---------------------------------------------------------------------------
# 小さな部品
# ---------------------------------------------------------------------------

func _new_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label

## 長い文でも横へはみ出さないよう、幅いっぱいで折り返すラベル。
func _wrap_label(parent: Control, text: String, node_name: String = "") -> Label:
	var label := _new_label(text)
	if not node_name.is_empty():
		label.name = node_name
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _hint_label(parent: Control, text: String, node_name: String) -> Label:
	var hint := _wrap_label(parent, text, node_name)
	hint.theme_type_variation = RBMUiTheme.VARIATION_SMALL_LABEL
	return hint

func _warning_label(parent: Control, node_name: String) -> Label:
	var label := _wrap_label(parent, "", node_name)
	label.add_theme_color_override("font_color", WARNING_COLOR)
	label.visible = false
	return label

func _section_header(parent: Control, text: String, node_name: String) -> Label:
	var header := Label.new()
	header.name = node_name
	header.theme_type_variation = RBMUiTheme.VARIATION_SECTION_LABEL
	header.text = text
	parent.add_child(header)
	return header

func _button(parent: Control, text: String, node_name: String, on_pressed: Callable, secondary: bool = false) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	if secondary:
		b.theme_type_variation = RBMUiTheme.VARIATION_SECONDARY_BUTTON
	b.pressed.connect(on_pressed)
	parent.add_child(b)
	return b

func _new_spin(min_value: float, max_value: float, step: float) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = min_value
	spin.max_value = max_value
	spin.step = step
	return spin

func _labeled_spin_row(parent: Node, label_text: String, min_value: float, max_value: float, step: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.add_child(_new_label(label_text))
	row.add_child(_new_spin(min_value, max_value, step))
	return row

func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

## 条件で仲間を選ぶ欄に出す名前（勇者・ハンマー使い など、戦闘画面と同じ短い名前）。
## 「無属性・ハンマー使い」は欄の幅に入らず「無属性・ハ」で切れていた（2027-01-02）。
func _character_display_name(character_id: String) -> String:
	var master := RBMDataLoader.load_dict(str(RBMDefinitionLoader.KNOWN_ALLY_PATHS[character_id]))
	return RBMPartyRosterKit.card_name(character_id, str(master.get("display_name", character_id)))

func _skill_name(skill_id: String) -> String:
	var skill := draft.find_skill(skill_id)
	return str(skill.get("name", "")) if not skill.is_empty() else tr("（未設定）")

## カード: 全体を押すと on_pressed を呼ぶ（SIMPLE の通常行動のカードと同じ見た目・操作）。
## 中身は返した VBox へ入れ、入れ終わったら _finish_card() で子の入力を止める（押した操作をカードが受ける）。
func _make_card(parent: Control, node_name: String, on_pressed: Callable) -> VBoxContainer:
	var card := PanelContainer.new()
	card.name = node_name
	card.focus_mode = Control.FOCUS_ALL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(card)
	_style_card(card, "normal")
	card.mouse_entered.connect(func(): _style_card(card, "hover"))
	card.mouse_exited.connect(func(): _style_card(card, "focus" if card.has_focus() else "normal"))
	card.focus_entered.connect(func(): _style_card(card, "focus"))
	card.focus_exited.connect(func(): _style_card(card, "normal"))
	card.gui_input.connect(_on_card_gui_input.bind(on_pressed))
	var body := VBoxContainer.new()
	body.name = node_name + "Body"
	card.add_child(body)
	return body

func _finish_card(body: Control) -> void:
	var card := body.get_parent() as Control
	for child in card.find_children("*", "Control", true, false):
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

func _style_card(card: PanelContainer, state: String) -> void:
	if not is_instance_valid(card):
		return
	if card == _drag_card:
		state = "hover"  # 動かしている間は浮いた見た目のまま
	if card.has_meta("board_card"):
		# 基板の上のターンの行: ふだんは何も描かず、乗せた時・動かしている時だけ薄く明るく
		var box := StyleBoxFlat.new()
		box.bg_color = Color(1, 1, 1, 0.0 if state == "normal" else 0.08)
		box.set_corner_radius_all(4)
		box.set_content_margin_all(2)
		card.add_theme_stylebox_override("panel", box)
		return
	card.add_theme_stylebox_override("panel", card.get_theme_stylebox(state if state != "focus" else "hover", "Button"))

func _on_card_gui_input(event: InputEvent, on_pressed: Callable) -> void:
	var mouse := event as InputEventMouseButton
	var released := mouse != null and mouse.button_index == MOUSE_BUTTON_LEFT and not mouse.pressed
	if released or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		on_pressed.call()

## 名前（左）と使用率（右、無ければ出さない）の1行。
func _name_row(parent: Control, text: String, percent_text: String, node_name: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = node_name + "Row"
	parent.add_child(row)
	var name_label := _wrap_label(row, text, node_name)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not percent_text.is_empty():
		var percent := _new_label(percent_text)
		percent.name = node_name + "Percent"
		percent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(percent)
	return row

func _usage_text(weight: float) -> String:
	return tr("使用率 %s") % RBMCreatorStep4Actions.percent_text(weight)

# ---------------------------------------------------------------------------
# ① 一覧（通常行動・ターン開始/終了時に追加する行動・覚醒。見出しごとに仕切り線）
# ---------------------------------------------------------------------------

func _build_list_view() -> VBoxContainer:
	var view := VBoxContainer.new()
	view.name = "ListView"
	view.add_theme_constant_override("separation", 6)
	RBMDesktopBoard.title_row(view, tr("通常行動"), tr("1ターンずつ順番に使う"), "NormalActionsHeader")
	var turns_row := HBoxContainer.new()
	turns_row.name = "TurnListRow"
	turns_row.add_theme_constant_override("separation", 6)
	view.add_child(turns_row)
	var bracket := LoopBracket.new()
	bracket.name = "TurnLoopBracket"
	turns_row.add_child(bracket)
	_turn_list = VBoxContainer.new()
	_turn_list.name = "TurnList"
	_turn_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_turn_list.add_theme_constant_override("separation", 8)
	turns_row.add_child(_turn_list)
	var loop_row := HBoxContainer.new()
	loop_row.name = "TurnLoopRow"
	loop_row.add_theme_constant_override("separation", 6)
	view.add_child(loop_row)
	var corner := LoopBracket.new()
	corner.corner = true
	loop_row.add_child(corner)
	_turn_loop_note = Label.new()
	_turn_loop_note.name = "TurnLoopNote"
	_turn_loop_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_turn_loop_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_turn_loop_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	RBMDesktop.style_label(_turn_loop_note, LOOP_COLOR, false, true)
	_turn_loop_note.set_meta("desktop_styles", true)
	loop_row.add_child(_turn_loop_note)
	_add_turn_button = _board_button(loop_row, tr("＋ ターンを追加する"), "AddTurnButton", _on_add_turn_pressed, "sub", 300.0)

	RBMDesktopBoard.rule(view)
	(view.get_child(view.get_child_count() - 1) as Control).name = "ExtraActionsSeparator"
	RBMDesktopBoard.title_row(view, tr("ターン開始・終了時に追加する行動"), "", "ExtraActionsHeader")
	var extra_row := HBoxContainer.new()
	extra_row.name = "ExtraActionRow"
	extra_row.add_theme_constant_override("separation", 24)
	view.add_child(extra_row)
	_extra_list = VBoxContainer.new()
	_extra_list.name = "ExtraActionList"
	_extra_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_extra_list.add_theme_constant_override("separation", 8)
	extra_row.add_child(_extra_list)
	_add_extra_button = _board_button(extra_row, tr("＋ 追加する"), "AddExtraActionButton", _on_add_extra_pressed, "sub", 300.0)
	_add_extra_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	RBMDesktopBoard.rule(view)
	(view.get_child(view.get_child_count() - 1) as Control).name = "AwakeningSeparator"
	RBMDesktopBoard.title_row(view, tr("覚醒"), tr("条件を満たすと、姿と強さが変わる"), "AwakeningHeader")
	var awakening_row := HBoxContainer.new()
	awakening_row.name = "AwakeningRow"
	awakening_row.add_theme_constant_override("separation", 24)
	view.add_child(awakening_row)
	_awakening_container = VBoxContainer.new()
	_awakening_container.name = "AwakeningCard"
	_awakening_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	awakening_row.add_child(_awakening_container)
	_add_awakening_button = _board_button(awakening_row, tr("＋ 覚醒を追加する"), "AddAwakeningButton", _on_add_awakening_pressed, "main", 300.0)
	_awakening_edit_button = _board_button(awakening_row, tr("覚醒を編集"), "AwakeningEditButton", _open_awakening, "sub", 300.0)
	_awakening_edit_button.icon = RBMDesktop.icon_texture("pen", RBMDesktop.INK)
	RBMDesktop.icon_beside_text(_awakening_edit_button)
	_awakening_unsupported_note = Label.new()
	_awakening_unsupported_note.name = "AwakeningUnsupportedNote"
	_awakening_unsupported_note.text = tr("このボスの外見は覚醒に対応していません")
	_awakening_unsupported_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	RBMDesktop.style_label(_awakening_unsupported_note, RBMDesktopBoard.HINT, false, true)
	_awakening_unsupported_note.set_meta("desktop_styles", true)
	view.add_child(_awakening_unsupported_note)
	return view

const LOOP_COLOR := Color("f0c23c")
const USAGE_TAG := Color("1e5a36")
const CONDITION_TAG := Color("f0c23c")
## 条件の札の幅の下限と、札の中の1行の幅の上限（これより長い条件は折り返す。右の行動の名前が読める幅を残す）。
const CONDITION_TAG_MIN := 184.0
const CONDITION_TAG_ROOM := 228.0
const AWAKENING_CHIP := Color("43246a")
const TURN_TAG := Color("f4ecd8")
var _awakening_edit_button: Button

## 基板の上のボタン（白か黄、高さ40）。
func _board_button(parent: Control, text: String, node_name: String, on_pressed: Callable, kind: String, width: float) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.custom_minimum_size = Vector2(width, 38)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RBMDesktop.style_button(b, kind, RBMDesktop.SIZE, 12.0)
	b.add_theme_font_override("font", RBMDesktop.font_bold())
	b.set_meta("desktop_styles", true)
	b.pressed.connect(on_pressed)
	parent.add_child(b)
	return b

## 1ターン目から最後のターンへ伸び、最初に戻ることを示す黄色い線（試作の 10）。corner は下の「└」。
class LoopBracket:
	extends Control
	var corner := false
	func _init() -> void:
		custom_minimum_size = Vector2(14, 0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var c := Color("f0c23c")
		if corner:
			draw_rect(Rect2(4, 0, 2, size.y * 0.5), c)
			draw_rect(Rect2(4, size.y * 0.5 - 2, size.x - 4, 2), c)
			return
		if size.y < 8:
			return
		draw_rect(Rect2(4, 26, 2, size.y - 26), c)
		draw_rect(Rect2(4, 26, 4, 2), c)
		draw_colored_polygon(PackedVector2Array([Vector2(8, 20), Vector2(14, 27), Vector2(8, 34)]), c)

func refresh() -> void:
	var refocus := RBMDesktop.keep_focus(self)
	_rebuild_turn_list()
	_rebuild_extra_list()
	_rebuild_awakening_card()
	_side.apply()
	refocus.call()

func _rebuild_turn_list() -> void:
	_end_turn_drag()
	_clear(_turn_list)
	for i in range(_turns().size()):
		var turn: Dictionary = _turns()[i]
		var card := PanelContainer.new()
		card.name = "TurnCard_%d" % i
		card.set_meta("board_card", true)
		card.set_meta("desktop_styles", true)
		card.focus_mode = Control.FOCUS_ALL
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		_turn_list.add_child(card)
		_style_card(card, "normal")
		card.mouse_entered.connect(func(): _style_card(card, "hover"))
		card.mouse_exited.connect(func(): _style_card(card, "focus" if card.has_focus() else "normal"))
		card.focus_entered.connect(func(): _style_card(card, "focus"))
		card.focus_exited.connect(func(): _style_card(card, "normal"))
		card.gui_input.connect(_on_card_gui_input.bind(_open_turn.bind(i)))
		var row := HBoxContainer.new()
		row.name = "TurnCardRow_%d" % i
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)
		# 左の札（何ターン目）
		var tag := PanelContainer.new()
		tag.name = "TurnCardTag_%d" % i
		tag.custom_minimum_size = Vector2(100, 0)
		tag.add_theme_stylebox_override("panel", _flat_box(TURN_TAG, 4))
		tag.set_meta("desktop_styles", true)
		row.add_child(tag)
		var title := Label.new()
		title.name = "TurnCardTitle_%d" % i
		title.text = tr("%dターン目") % (i + 1)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		RBMDesktop.style_label(title, RBMDesktop.RED, false)
		title.set_meta("desktop_styles", true)
		tag.add_child(title)
		var body := VBoxContainer.new()
		body.name = "TurnCardInfo_%d" % i
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation", 4)
		row.add_child(body)
		_fill_turn_summary(body, turn, "TurnCard_%d" % i)
		var problem := draft.turn_action_problem(turn)
		if not problem.is_empty():
			var warn := Label.new()
			warn.name = "TurnCardProblem_%d" % i
			warn.text = problem
			warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			RBMDesktop.style_label(warn, Color("ffd0a0"), false, true)
			warn.set_meta("desktop_styles", true)
			body.add_child(warn)
		var edit := RBMDesktopBoard.edit_button("TurnCardEdit_%d" % i)
		edit.pressed.connect(_open_turn.bind(i))
		row.add_child(edit)
		## 並べ替えのつまみ（四方向矢印）。長押ししてから動かすと、挿入型で並べ替える。
		var handle := RBMTurnMoveHandle.new()
		handle.name = "TurnMoveHandle_%d" % i
		handle.set_meta("desktop_styles", true)
		handle.flat = true
		handle.custom_minimum_size = Vector2(32, 40)
		row.add_child(handle)
		card.set_meta("turn_title", title)
		for child in card.find_children("*", "Control", true, false):
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		edit.mouse_filter = Control.MOUSE_FILTER_STOP
		handle.mouse_filter = Control.MOUSE_FILTER_STOP  # 子の入力を止めた後、つまみと鉛筆だけ戻す
		handle.drag_started.connect(_on_turn_drag_started.bind(card))
		handle.drag_moved.connect(_on_turn_drag_moved.bind(card))
		handle.drag_ended.connect(_on_turn_drag_ended.bind(card))
	_fit_condition_tags()
	var count := _turns().size()
	_turn_loop_note.text = tr("%dターン目の次は1ターン目に戻ります") % count
	## 行動が0件でも完成できる（2026-10-29）。何も無い時だけ、ボスが行動しないことを知らせる（SIMPLE と同じ）。
	if count == 0:
		_turn_loop_note.text = tr("このボスは行動しません") if _scripted().is_empty() else ""
		if _back:
			_turn_loop_note.text = tr("ここが空のままなら表の通常行動を使います")
	_turn_loop_note.visible = true  # 「ターンを追加する」と同じ行なので、空でも行は残す
	_add_turn_button.disabled = not draft.can_add_turn_action(_back)
	var bracket := _list_view.find_child("TurnLoopBracket", true, false) as Control
	if bracket != null:
		bracket.visible = count > 1
		var corner := (_turn_loop_note.get_parent() as Control).get_child(0) as Control
		corner.visible = count > 1

func _flat_box(color: Color, radius: int = 4, pad_h: float = 10.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.content_margin_left = pad_h
	box.content_margin_right = pad_h
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	return box

## 基板のチップ1枚（左に印、名前、右に性能）。node_name は名前の Label の名前（テストが読む）。
func _fit_turn_mode_hint() -> void:
	var need := RBMDesktop.font_small().get_string_size(_turn_mode_hint.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x
	_turn_mode_hint.self_modulate.a = 1.0 if need <= _turn_mode_hint.size.x else 0.0

## 札の中の技の名前を優先する: 名前が全部入る幅を先に取り、残りに性能を書く。残りが狭ければ性能は出さない
## （「ほのお…」のように名前が切れると、どの技か分からない）。性能は札のツールチップでも読める。
static func fit_chip_line(line: Control, name_label: Label, detail: Label, name_w: float) -> void:
	if detail.has_meta("keep_width"):
		# 追加する行動の「何ターン目のはじめ／終わり」は、名前が長くても必ず全部見せる
		var keep := float(detail.get_meta("keep_width"))
		name_label.size_flags_stretch_ratio = maxf(1.0, line.size.x - 12.0 - keep)
		detail.size_flags_stretch_ratio = keep
		return
	var rest := line.size.x - name_w - 12.0
	detail.visible = rest >= 84.0
	# 全部は入らない時は「…」で切らず、属性（左の絵で分かる）・対象の順に省いて、入る形で出す
	for text in detail.get_meta("shorter", []):
		detail.text = text
		if RBMDesktop.font_small().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x <= rest:
			break
	name_label.size_flags_stretch_ratio = maxf(1.0, minf(name_w, line.size.x))
	detail.size_flags_stretch_ratio = maxf(1.0, rest)

func _board_chip(parent: Control, skill_id: String, node_name: String, color: Color = RBMDesktopBoard.CHIP, icon_override: String = "") -> RBMDesktopBoard.Chip:
	var skill := draft.find_skill(skill_id)
	var chip := RBMDesktopBoard.Chip.new()
	chip.name = node_name + "Chip"
	chip.color = color
	chip.plain = true
	var icon := RBMDesktopBoard.skill_icon(skill)
	chip.element = "" if icon_override != "" else str(icon.get("element", ""))
	chip.icon = icon_override if icon_override != "" else str(icon.get("icon", "sword"))
	if icon_override == "star":
		chip.icon_color = Color("ffd76a")
	chip.custom_minimum_size = Vector2(0, 40)
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(chip)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	chip.add_child(line)
	var name_label := Label.new()
	name_label.name = node_name
	name_label.text = _skill_name(skill_id)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 名前と性能は、それぞれの字の幅の割合で分ける（両方入る時は切れない。入らない時だけ両方を少しずつ「…」で切る）。
	# 最小の幅を大きく取ると、長い名前と条件の札が重なった行で一覧が右へはみ出す（2026-12-22）。
	var name_w := minf(320.0, RBMDesktop.font_bold().get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x + 4.0)
	name_label.custom_minimum_size.x = minf(72.0, name_w)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_stretch_ratio = name_w
	name_label.tooltip_text = name_label.text
	name_label.add_theme_font_override("font", RBMDesktop.font_bold())
	name_label.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	name_label.add_theme_color_override("font_color", RBMDesktopBoard.CHIP_NAME)
	name_label.set_meta("desktop_styles", true)
	line.add_child(name_label)
	if not skill.is_empty():
		var detail := Label.new()
		detail.name = node_name + "Detail"
		detail.text = board_detail_line(skill)
		if str(skill.get("type", "")) == "attack":
			detail.set_meta("shorter", [detail.text, board_detail_line(skill, 1), board_detail_line(skill, 2)])
		else:
			detail.set_meta("shorter", RBMActionPatternSummary.skill_performance_variants(skill))
		detail.tooltip_text = RBMActionPatternSummary.skill_performance_line(skill)
		detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		detail.clip_text = true
		detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail.size_flags_stretch_ratio = maxf(1.0, RBMDesktop.font_small().get_string_size(detail.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x + 4.0)
		RBMDesktop.style_label(detail, RBMDesktopBoard.CHIP_TEXT, false, true)
		detail.set_meta("desktop_styles", true)
		line.add_child(detail)
		line.resized.connect(fit_chip_line.bind(line, name_label, detail, name_w))
	return chip

## チップの右の短い性能（試作の 10「単体・風・威力180」）。攻撃以外は今までの1行。
## shorter: 1＝属性を省く、2＝威力だけ（狭い所）。
static func board_detail_line(skill: Dictionary, shorter: int = 0) -> String:
	if str(skill.get("type", "")) != "attack":
		return RBMActionPatternSummary.skill_performance_line(skill)
	var target_label: String = TranslationServer.translate("単体") if str(skill.get("target", "single")) == "single" else TranslationServer.translate("全体")
	var attribute_id := str(skill.get("attribute", "NEUTRAL"))
	var power := int(round(float(skill.get("atk_multiplier", 1.0)) * 100.0))
	if shorter == 1:
		return TranslationServer.translate("%s・威力%d") % [target_label, power]
	if shorter == 2:
		return TranslationServer.translate("威力%d") % power
	return TranslationServer.translate("%s・%s・威力%d") % [target_label, TranslationServer.translate(str(RBMDefinitionLoader.ATTRIBUTE_LABELS.get(attribute_id, attribute_id))), power]

## 左の小さな札（使用率・条件）。
func _board_tag(parent: Control, text: String, node_name: String, fill: Color, ink: Color, width: float) -> Label:
	var tag := PanelContainer.new()
	tag.name = node_name + "Tag"
	tag.custom_minimum_size = Vector2(width, 40)
	tag.add_theme_stylebox_override("panel", _flat_box(fill, 3, 12.0))
	tag.set_meta("desktop_styles", true)
	parent.add_child(tag)
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	RBMDesktop.style_label(label, ink, false, true)
	label.set_meta("desktop_styles", true)
	tag.add_child(label)
	return label

## 条件の札は、条件が「…」で切れないように中の文に合わせて広げる。一覧の中は全部同じ幅にして ▶ の位置をそろえ、
## それでも長い条件（「攻略側の生存人数が4人以下」や2つ以上の条件）は札の中で折り返して全部見せる（2026-12-27）。
func _fit_condition_tags() -> void:
	var width := CONDITION_TAG_MIN
	var labels := _turn_list.find_children("*When", "Label", true, false)
	for label: Label in labels:
		label.text = condition_lines(label.text, CONDITION_TAG_ROOM)
		label.clip_text = false
		label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		for line in label.text.split("\n"):
			width = maxf(width, _small_width(line) + 24.0)
	for label: Label in labels:
		(label.get_parent() as Control).custom_minimum_size.x = width

static func _small_width(text: String) -> float:
	return ceilf(RBMDesktop.font_small().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x)

## room に入らない条件を、言葉の切れ目（空白の後・「…が」の後）で折り返す。入る条件はそのまま。
static func condition_lines(text: String, room: float) -> String:
	if _small_width(text) <= room:
		return text
	var lines := PackedStringArray()
	var line := ""
	for word in text.replace(" ", " \n").replace("が", "が\n").split("\n", false):
		# 1つの言葉だけで入らない時（長い行動名）は、字の間でも折り返す
		var pieces: Array = [word] if _small_width(word.strip_edges()) <= room else Array(word.split(""))
		for piece: String in pieces:
			if line != "" and _small_width((line + piece).strip_edges()) > room:
				lines.append(line.strip_edges())
				line = ""
			line += piece
	if line.strip_edges() != "":
		lines.append(line.strip_edges())
	return "\n".join(lines)

func _arrow_mark(parent: Control) -> void:
	var arrow := TextureRect.new()
	arrow.texture = RBMDesktop.icon_texture("R", LOOP_COLOR)
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arrow.set_meta("desktop_styles", true)
	parent.add_child(arrow)

# --- ターンの並べ替え（2026-10-29 ユーザー指示: 挿入型ドラッグ＆ドロップ） ---
## 動かしているカードをポインターの位置の順番へ入れ（move_child）、ほかのカードは VBox が自動で詰める。
## 動かしている間もターン番号を位置どおりに付け直す。離した時に draft の順番を1回だけ変える。

func _on_turn_drag_started(card: PanelContainer) -> void:
	_drag_card = card
	_drag_from = card.get_index()
	_style_card(card, "hover")

func _on_turn_drag_moved(global_pos: Vector2, card: PanelContainer) -> void:
	if card != _drag_card:
		return
	## 端の近くでは一覧をスクロールする（長い一覧でも先頭・末尾へ運べる）。
	var scroll_rect := _scroll_container.get_global_rect()
	if global_pos.y < scroll_rect.position.y + DRAG_SCROLL_EDGE:
		_scroll_container.scroll_vertical -= DRAG_SCROLL_STEP
	elif global_pos.y > scroll_rect.end.y - DRAG_SCROLL_EDGE:
		_scroll_container.scroll_vertical += DRAG_SCROLL_STEP
	## ポインターより上にある（中心が上の）ほかのカードの数＝入れる位置。
	var target := 0
	for child in _turn_list.get_children():
		if child == card:
			continue
		var rect := (child as Control).get_global_rect()
		if global_pos.y > rect.position.y + rect.size.y * 0.5:
			target += 1
	if target != card.get_index():
		_turn_list.move_child(card, target)
		_renumber_turn_cards()

func _on_turn_drag_ended(_global_pos: Vector2, card: PanelContainer) -> void:
	if card != _drag_card:
		return
	var from := _drag_from
	var to := card.get_index()
	_drag_card = null
	if draft.move_turn_action(from, to, _back):
		refresh()
	else:
		_style_card(card, "normal")

## ドラッグの途中で一覧を作り直す時は、並べ替えを取り消す（draft はまだ変えていない）。
func _end_turn_drag() -> void:
	_drag_card = null
	_drag_from = -1

func _renumber_turn_cards() -> void:
	for child in _turn_list.get_children():
		var title := (child as Control).get_meta("turn_title", null) as Label
		if title != null:
			title.text = tr("%dターン目") % (child.get_index() + 1)

## 一覧のターンのカードの中身。確定・条件の行動には使用率を出さず、使用率で抽選する候補だけに出す。
## 一覧のターンの中身（試作の 10）。確定はチップ1枚、抽選はチップ＋使用率の札、条件は黄色い札 ▶ チップ。
## 確定・条件の行動には使用率を出さず、使用率で抽選する候補だけに出す。
func _fill_turn_summary(body: Control, turn: Dictionary, prefix: String) -> void:
	var entries: Array = turn.get("entries", [])
	match str(turn.get("mode", "")):
		RBMActionPatternRules.TURN_MODE_RANDOM:
			for j in range(entries.size()):
				var entry: Dictionary = entries[j]
				var line := HBoxContainer.new()
				line.add_theme_constant_override("separation", 12)
				body.add_child(line)
				_board_chip(line, str(entry.get("skill_id", "")), "%sEntry_%d" % [prefix, j])
				_board_tag(line, _usage_text(float(entry.get("weight", 0.0))), "%sEntry_%dPercent" % [prefix, j], USAGE_TAG, Color("ffe38a"), 140.0)
		RBMActionPatternRules.TURN_MODE_CONDITIONAL:
			for j in range(entries.size()):
				var entry: Dictionary = entries[j]
				var when := RBMActionPatternSummary.conditions_text(entry.get("conditions", []), str(entry.get("condition_logic", RBMActionPatternRules.DEFAULT_CONDITION_LOGIC)), draft)
				var line := HBoxContainer.new()
				line.add_theme_constant_override("separation", 8)
				body.add_child(line)
				_board_tag(line, when if not when.is_empty() else tr("（条件なし）"), "%sEntry_%dWhen" % [prefix, j], CONDITION_TAG, RBMDesktop.INK, CONDITION_TAG_MIN)
				_arrow_mark(line)
				_board_chip(line, str(entry.get("skill_id", "")), "%sEntry_%d" % [prefix, j], Color("6b2019"), "star")
			var else_line := HBoxContainer.new()
			else_line.add_theme_constant_override("separation", 8)
			body.add_child(else_line)
			_board_tag(else_line, tr("それ以外"), "%sElseWhen" % prefix, CONDITION_TAG, RBMDesktop.INK, CONDITION_TAG_MIN)
			_arrow_mark(else_line)
			_board_chip(else_line, str(turn.get("else_skill_id", "")), "%sElse" % prefix)
		_:
			var skill_id := "" if entries.is_empty() else str((entries[0] as Dictionary).get("skill_id", ""))
			_board_chip(body, skill_id, "%sEntry_0" % prefix)

func _rebuild_extra_list() -> void:
	_clear(_extra_list)
	for i in range(_scripted().size()):
		var entry: Dictionary = _scripted()[i]
		var timing := str(entry.get("timing", ""))
		if not EXTRA_TIMINGS.has(timing):
			continue  # HARDCORE では「通常行動の代わり」は使わない（作る経路が無い）。
		var skill_id := str(entry.get("skill_id", ""))
		var chip := _board_chip(_extra_list, skill_id, "ExtraActionName_%d" % i)
		chip.name = "ExtraActionCard_%d" % i
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.focus_mode = Control.FOCUS_ALL
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		chip.mouse_entered.connect(func(): chip.hot = true)
		chip.mouse_exited.connect(func(): chip.hot = chip.has_focus())
		chip.focus_entered.connect(func(): chip.hot = true)
		chip.focus_exited.connect(func(): chip.hot = false)
		chip.gui_input.connect(_on_card_gui_input.bind(_open_extra.bind(i)))
		# 性能の代わりに「何ターン目のはじめ／終わり」（試作の 10「5ターン目の終わり」）
		var detail := chip.find_child("ExtraActionName_%dDetail" % i, true, false) as Label
		if detail == null:
			detail = Label.new()
			detail.name = "ExtraActionName_%dDetail" % i
			RBMDesktop.style_label(detail, RBMDesktopBoard.CHIP_TEXT, false, true)
			detail.set_meta("desktop_styles", true)
			(chip.get_child(0) as Control).add_child(detail)
		detail.text = (tr("覚醒して%dターン目の%s") if _back else tr("%dターン目の%s")) % [int(entry.get("turn", 1)), tr("はじめ") if timing == "turn_start_interrupt" else tr("終わり")]
		detail.set_meta("keep_width", RBMDesktop.text_size(detail).x + 4.0)
		detail.tooltip_text = RBMActionPatternSummary.skill_performance_line(draft.find_skill(skill_id))
		for child in chip.find_children("*", "Control", true, false):
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_extra_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if _extra_list.get_child_count() > 0 else Control.SIZE_SHRINK_CENTER

func _rebuild_awakening_card() -> void:
	_clear(_awakening_container)
	var has_awakening := draft.has_awakening()
	_add_awakening_button.visible = not has_awakening
	_awakening_edit_button.visible = has_awakening
	## 覚醒は「この外見が覚醒に対応している」時だけ追加できる（選んでからエラーにしない）。
	_add_awakening_button.disabled = not draft.supports_awakening()
	_awakening_unsupported_note.visible = not has_awakening and not draft.supports_awakening()
	if not has_awakening:
		var empty := PanelContainer.new()
		empty.name = "AwakeningEmpty"
		var box := _flat_box(RBMDesktopBoard.GREEN_DEEP, 3, 16.0)
		box.border_color = RBMDesktopBoard.GREEN_LINE
		box.set_border_width_all(2)
		empty.add_theme_stylebox_override("panel", box)
		empty.custom_minimum_size = Vector2(0, 40)
		empty.set_meta("desktop_styles", true)
		_awakening_container.add_child(empty)
		var none := Label.new()
		none.text = tr("まだ入っていません")
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		RBMDesktop.style_label(none, Color("cfe8d6"), false)
		none.set_meta("desktop_styles", true)
		empty.add_child(none)
		return
	var awakening := draft.awakening
	var chip := RBMDesktopBoard.Chip.new()
	chip.name = "AwakeningCardButton"
	chip.color = AWAKENING_CHIP
	chip.plain = true
	chip.icon = "skull"
	chip.icon_color = Color("e7cdf5")
	chip.custom_minimum_size = Vector2(0, 40)
	chip.focus_mode = Control.FOCUS_ALL
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chip.mouse_entered.connect(func(): chip.hot = true)
	chip.mouse_exited.connect(func(): chip.hot = chip.has_focus())
	chip.focus_entered.connect(func(): chip.hot = true)
	chip.focus_exited.connect(func(): chip.hot = false)
	chip.gui_input.connect(_on_card_gui_input.bind(_open_awakening))
	_awakening_container.add_child(chip)
	# 条件の1行の下に、自己強化と HP回復（SIMPLE のカードと同じ並び。横に並べると、条件が「条件：」しか読めない幅になる）
	var line := VBoxContainer.new()
	line.add_theme_constant_override("separation", RBMDesktop.tight(-2))
	chip.add_child(line)
	var when := Label.new()
	when.name = "AwakeningWhen"
	when.text = RBMActionPatternSummary.when_line(awakening.get("conditions", []), str(awakening.get("condition_logic", RBMActionPatternRules.DEFAULT_CONDITION_LOGIC)), draft)
	when.clip_text = true
	chip.tooltip_text = when.text
	when.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	when.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	when.add_theme_font_override("font", RBMDesktop.font_bold())
	when.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	when.add_theme_color_override("font_color", RBMDesktopBoard.CHIP_NAME)
	when.set_meta("desktop_styles", true)
	line.add_child(when)
	for pair in [["AwakeningBuff", RBMActionPatternSummary.awakening_buff_line(awakening)], ["AwakeningHeal", RBMActionPatternSummary.awakening_heal_line(awakening)]]:
		var l := Label.new()
		l.name = str(pair[0])
		l.text = str(pair[1])
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		RBMDesktop.style_label(l, RBMDesktopBoard.CHIP_TEXT, false, true)
		l.set_meta("desktop_styles", true)
		l.visible = not l.text.is_empty() and (pair[0] != "AwakeningHeal" or not (awakening.get("heal", {}) as Dictionary).is_empty())
		line.add_child(l)
	for child in chip.find_children("*", "Control", true, false):
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

# ---------------------------------------------------------------------------
# ② ターンの設定
# ---------------------------------------------------------------------------

func _build_turn_view() -> VBoxContainer:
	var view := VBoxContainer.new()
	view.name = "TurnView"
	view.add_theme_constant_override("separation", 10)
	_turn_title = _section_header(view, "", "TurnViewTitle")
	band_title(_turn_title)
	var mode_row := HBoxContainer.new()
	mode_row.name = "TurnModeRow"
	mode_row.add_theme_constant_override("separation", 0)
	view.add_child(mode_row)
	var mode_label := Label.new()
	mode_label.text = tr("決め方")
	mode_label.custom_minimum_size.x = maxf(108.0, RBMDesktop.font_bold().get_string_size(mode_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x + 14.0)
	RBMDesktop.style_label(mode_label, RBMDesktop.INK, true)
	mode_label.set_meta("desktop_styles", true)
	mode_row.add_child(mode_label)
	var group := ButtonGroup.new()
	for mode in RBMActionPatternRules.TURN_MODES:
		var b := _button(mode_row, tr(str(RBMActionPatternRules.TURN_MODE_LABELS[mode])), "TurnModeButton_%s" % mode, _on_turn_mode_pressed.bind(mode))
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(0, 40)
		RBMDesktop.style_seg(b, RBMDesktop.GREEN)
		b.set_meta("desktop_styles", true)
		_turn_mode_buttons[mode] = b
	_turn_mode_hint = Label.new()
	_turn_mode_hint.name = "TurnModeHint"
	_turn_mode_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_turn_mode_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_turn_mode_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_turn_mode_hint.clip_text = true
	_turn_mode_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	RBMDesktop.style_label(_turn_mode_hint, RBMDesktop.GRAY, false, true)
	_turn_mode_hint.set_meta("desktop_styles", true)
	mode_row.add_child(_turn_mode_hint)
	# 英語など、決め方の札の右に説明が入らない時は、途中で切らずに隠す（下の説明の文がある）
	mode_row.add_theme_constant_override("separation", 0)
	_turn_mode_hint.resized.connect(_fit_turn_mode_hint)
	_turn_entry_list = VBoxContainer.new()
	_turn_entry_list.name = "TurnEntryList"
	_turn_entry_list.add_theme_constant_override("separation", 8)
	view.add_child(_turn_entry_list)
	var add_row := HBoxContainer.new()
	add_row.name = "TurnAddRow"
	add_row.add_theme_constant_override("separation", 12)
	view.add_child(add_row)
	_add_turn_entry_button = _button(add_row, "", "AddTurnEntryButton", _on_add_turn_entry_pressed)
	_add_turn_entry_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_turn_entry_button.custom_minimum_size = Vector2(0, 40)
	RBMDesktop.style_button(_add_turn_entry_button, "sub")
	_add_turn_entry_button.set_meta("desktop_styles", true)
	_equalize_turn_button = _button(add_row, tr("均等にする"), "EqualizeTurnButton", _on_equalize_turn_pressed, true)
	_equalize_turn_button.custom_minimum_size = Vector2(184, 40)
	RBMDesktop.style_button(_equalize_turn_button, "sub")
	_equalize_turn_button.set_meta("desktop_styles", true)
	# 合計（使用率で抽選の時だけ。試作の 11b）
	_turn_total_row = PanelContainer.new()
	_turn_total_row.name = "TurnTotalRow"
	_turn_total_row.add_theme_stylebox_override("panel", _flat_box(Color("dcebdd"), 2, 16.0))
	_turn_total_row.set_meta("desktop_styles", true)
	view.add_child(_turn_total_row)
	var total_line := HBoxContainer.new()
	total_line.add_theme_constant_override("separation", 24)
	_turn_total_row.add_child(total_line)
	var total_title := Label.new()
	total_title.text = tr("合計")
	RBMDesktop.style_label(total_title, RBMDesktop.INK, true)
	total_title.set_meta("desktop_styles", true)
	total_line.add_child(total_title)
	var total_hint := Label.new()
	total_hint.text = tr("合計が100%になると保存できます")
	total_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	total_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	total_hint.clip_text = true
	RBMDesktop.style_label(total_hint, RBMDesktop.GRAY, false, true)
	total_hint.set_meta("desktop_styles", true)
	total_line.add_child(total_hint)
	_turn_total_label = Label.new()
	_turn_total_label.name = "TurnTotalLabel"
	_turn_total_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_turn_total_label.add_theme_font_override("font", RBMDesktop.dot_font())
	_turn_total_label.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE * 2)
	_turn_total_label.set_meta("desktop_styles", true)
	total_line.add_child(_turn_total_label)
	_turn_mode_note = Label.new()
	_turn_mode_note.name = "TurnModeNote"
	_turn_mode_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	RBMDesktop.style_label(_turn_mode_note, RBMDesktop.GRAY, false, true)
	_turn_mode_note.set_meta("desktop_styles", true)
	view.add_child(_turn_mode_note)
	_turn_problem_label = _warning_label(view, "TurnProblemLabel")
	_turn_problem_label.add_theme_color_override("font_color", RBMDesktop.RED)
	_turn_problem_label.set_meta("desktop_styles", true)
	var actions := HBoxContainer.new()
	actions.name = "TurnActionsRow"
	actions.add_theme_constant_override("separation", 16)
	view.add_child(actions)
	var cancel := _button(actions, tr("やめる"), "TurnCancelButton", _on_turn_cancel_pressed, true)
	cancel.custom_minimum_size = Vector2(144, 44)
	RBMDesktop.style_button(cancel, "sub")
	cancel.set_meta("desktop_styles", true)
	_turn_delete_button = _button(actions, tr("このターンを削除"), "TurnDeleteButton", _on_turn_delete_pressed)
	_turn_delete_button.custom_minimum_size = Vector2(240, 44)
	RBMDesktop.style_button(_turn_delete_button, "red")
	_turn_delete_button.set_meta("desktop_styles", true)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	var confirm := _button(actions, tr("保存"), "TurnConfirmButton", _on_turn_confirm_pressed)
	confirm.custom_minimum_size = Vector2(184, 44)
	RBMDesktop.style_button(confirm, "main")
	confirm.set_meta("desktop_styles", true)
	actions.move_child(confirm, actions.get_child_count() - 1)
	return view

var _turn_mode_hint: Label
var _turn_mode_note: Label
var _turn_total_row: PanelContainer

## 紙の画面の見出しを緑の帯にする（試作の 11「3ターン目の設定」）。帯は紙の端まで伸ばして描く。
static func band_title(label: Label) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("4f8f4f")
	box.border_color = Color("6fae6a")
	box.border_width_top = 2
	box.expand_margin_left = 24
	box.expand_margin_right = 26
	box.expand_margin_top = 14
	box.content_margin_top = 2
	box.content_margin_bottom = 10
	label.add_theme_stylebox_override("normal", box)
	label.add_theme_font_override("font", RBMDesktop.font_bold())
	label.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.theme_type_variation = ""
	label.set_meta("desktop_styles", true)

## 紙の上の行動のカード（試作の 11: 左上に黄色い札「候補 1」「条件 1」「それ以外」）。返り値は札の右の中身を入れる縦の箱。
func _sheet_card(node_name: String, tag_text: String, on_pressed: Callable) -> VBoxContainer:
	var card := PanelContainer.new()
	card.name = node_name
	card.focus_mode = Control.FOCUS_ALL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var normal := RBMDesktop.card_box(Color("fffaf0"), RBMDesktop.PAPER_LINE, 0.0)
	var hot := RBMDesktop.card_box(Color.WHITE, RBMDesktop.GREEN, 0.0)
	card.add_theme_stylebox_override("panel", normal)
	card.mouse_entered.connect(func(): card.add_theme_stylebox_override("panel", hot))
	card.mouse_exited.connect(func(): card.add_theme_stylebox_override("panel", hot if card.has_focus() else normal))
	card.focus_entered.connect(func(): card.add_theme_stylebox_override("panel", hot))
	card.focus_exited.connect(func(): card.add_theme_stylebox_override("panel", normal))
	card.gui_input.connect(_on_card_gui_input.bind(on_pressed))
	card.set_meta("desktop_styles", true)
	_turn_entry_list.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)
	var tag_pad := MarginContainer.new()
	tag_pad.add_theme_constant_override("margin_left", 12)
	tag_pad.add_theme_constant_override("margin_top", 12)
	tag_pad.add_theme_constant_override("margin_bottom", 8)
	row.add_child(tag_pad)
	var tag_box := VBoxContainer.new()
	tag_box.custom_minimum_size.x = 88
	tag_pad.add_child(tag_box)
	var tag := Label.new()
	tag.name = node_name + "Tag"
	tag.text = tag_text
	tag.add_theme_stylebox_override("normal", _flat_box(Color("f0c23c"), 0, 10.0))
	RBMDesktop.style_label(tag, RBMDesktop.INK, false)
	tag.set_meta("desktop_styles", true)
	tag_box.add_child(tag)
	var body := VBoxContainer.new()
	body.name = node_name + "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	pad.add_theme_constant_override("margin_right", 16)
	row.add_child(pad)
	pad.add_child(body)
	return body

## カードの右の白いボタン（「直す」「行動を選ぶ」）。
func _sheet_card_button(parent: Control, text: String, node_name: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.custom_minimum_size = Vector2(172, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RBMDesktop.style_button(b, "sub")
	b.set_meta("desktop_styles", true)
	b.pressed.connect(on_pressed)
	parent.add_child(b)
	return b

## カードの中の入力を止め、押した操作をカードが受ける（ボタン・つまみだけは残す）。
func _finish_sheet_card(body: Control) -> void:
	var card := body.get_parent().get_parent().get_parent() as Control
	for child in card.find_children("*", "Control", true, false):
		if child is Button or child is Range:
			continue
		if (child as Control).get_parent() is SpinBox:
			continue
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

func _take_skills_snapshot() -> void:
	_skills_snapshot = draft.skills.duplicate(true)
	_skills_snapshot_taken = true

## キャンセル: ②/③ を開いた時点の行動の一覧へ戻す（途中で作った行動・性能の変更を残さない）。
func _restore_skills_snapshot() -> void:
	if not _skills_snapshot_taken:
		return
	draft.skills = _skills_snapshot.duplicate(true)
	_skills_snapshot_taken = false
	main.on_skills_changed()

## 裏の「＋ 覚醒後の行動を作る」: 空の一覧を出して、そのまま1ターン目の設定へ（やめても一覧からほかの行動を足せる）。
func _on_make_back_pressed() -> void:
	_side.started = true
	refresh()
	_on_add_turn_pressed()

## 裏の「表の行動をコピーして始める」。
func _on_copy_back_pressed() -> void:
	if draft.copy_front_actions_to_back():
		main.on_skills_changed()
		refresh()

func _on_add_turn_pressed() -> void:
	if not draft.can_add_turn_action(_back):
		return
	_turn_index = -1
	_pending_turn = {"mode": RBMActionPatternRules.TURN_MODE_FIXED, "entries": []}
	_take_skills_snapshot()
	_show_turn_view()

func _open_turn(index: int) -> void:
	if index < 0 or index >= _turns().size():
		return
	_turn_index = index
	_pending_turn = _turns()[index].duplicate(true)
	_take_skills_snapshot()
	_show_turn_view()

func _show_turn_view() -> void:
	var number := (_turn_index if _turn_index >= 0 else _turns().size()) + 1
	_turn_title.text = (tr("覚醒して%dターン目の設定") if _back else tr("%dターン目の設定")) % number
	_set_band_color(_turn_title, _action_band())
	_turn_delete_button.visible = _turn_index >= 0
	_show_only(_turn_view)
	_rebuild_turn_view()

func _pending_mode() -> String:
	return str(_pending_turn.get("mode", RBMActionPatternRules.TURN_MODE_FIXED))

func _pending_entries() -> Array:
	if not _pending_turn.has("entries"):
		_pending_turn["entries"] = []
	return _pending_turn["entries"]

func _rebuild_turn_view() -> void:
	var mode := _pending_mode()
	for m in _turn_mode_buttons.keys():
		(_turn_mode_buttons[m] as Button).set_pressed_no_signal(m == mode)
	_clear(_turn_entry_list)
	var entries := _pending_entries()
	match mode:
		RBMActionPatternRules.TURN_MODE_RANDOM:
			for j in range(entries.size()):
				var entry: Dictionary = entries[j]
				var skill_id := str(entry.get("skill_id", ""))
				var body := _sheet_card("TurnEntryCard_%d" % j, tr("候補 %d") % (j + 1), _open_turn_entry.bind(j))
				var line := HBoxContainer.new()
				line.add_theme_constant_override("separation", 16)
				body.add_child(line)
				var chip := _board_chip(line, skill_id, "TurnEntryName_%d" % j)
				chip.size_flags_stretch_ratio = 2.6
				_weight_controls(line, j, float(entry.get("weight", 0.0)))
				_finish_sheet_card(body)
			_turn_mode_hint.text = tr("候補から割合で1つ選びます")
			_turn_mode_note.text = tr("候補は2つ以上にします。\n同じターンで、条件と使用率は組み合わせません。")
			_add_turn_entry_button.text = tr("＋ 候補を追加する")
			_update_turn_total()
		RBMActionPatternRules.TURN_MODE_CONDITIONAL:
			for j in range(entries.size()):
				var entry: Dictionary = entries[j]
				var skill_id := str(entry.get("skill_id", ""))
				var body := _sheet_card("TurnEntryCard_%d" % j, tr("条件 %d") % (j + 1), _open_turn_entry.bind(j))
				var head := HBoxContainer.new()
				body.add_child(head)
				var when := RBMActionPatternSummary.conditions_text(entry.get("conditions", []), str(entry.get("condition_logic", RBMActionPatternRules.DEFAULT_CONDITION_LOGIC)), draft, true)
				var when_label := Label.new()
				when_label.name = "TurnEntryWhen_%d" % j
				when_label.text = tr("%sなら") % when if not when.is_empty() else tr("（条件なし）")
				when_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				when_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				when_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				RBMDesktop.style_label(when_label, RBMDesktop.INK, false)
				when_label.set_meta("desktop_styles", true)
				head.add_child(when_label)
				_sheet_card_button(head, tr("直す"), "TurnEntryEditButton_%d" % j, _open_turn_entry.bind(j))
				_board_chip(body, skill_id, "TurnEntryName_%d" % j, Color("6b2019"), "star")
				_finish_sheet_card(body)
			var else_id := str(_pending_turn.get("else_skill_id", ""))
			var else_body := _sheet_card("TurnElseCard", tr("それ以外"), _open_turn_else)
			var else_hint := Label.new()
			else_hint.text = tr("どの条件も満たさない時に使います")
			RBMDesktop.style_label(else_hint, RBMDesktop.GRAY, false, true)
			else_hint.set_meta("desktop_styles", true)
			else_body.add_child(else_hint)
			var else_line := HBoxContainer.new()
			else_line.add_theme_constant_override("separation", 16)
			else_body.add_child(else_line)
			_board_chip(else_line, else_id, "TurnElseName")
			_sheet_card_button(else_line, tr("行動を選ぶ"), "TurnElseChooseButton", _open_turn_else)
			_finish_sheet_card(else_body)
			_turn_mode_hint.text = tr("上の条件から順に見ます")
			_turn_mode_note.text = tr("行動は「すでにある行動」から選ぶか、その場で新しく作れます。")
			_add_turn_entry_button.text = tr("＋ 条件を追加する")
		_:
			if not entries.is_empty():
				var skill_id := str((entries[0] as Dictionary).get("skill_id", ""))
				var body := _sheet_card("TurnEntryCard_0", tr("行動"), _open_turn_entry.bind(0))
				var line := HBoxContainer.new()
				line.add_theme_constant_override("separation", 16)
				body.add_child(line)
				_board_chip(line, skill_id, "TurnEntryName_0")
				_sheet_card_button(line, tr("行動を選ぶ"), "TurnEntryChooseButton_0", _open_turn_entry.bind(0))
				_finish_sheet_card(body)
			_turn_mode_hint.text = tr("このターンは毎回この行動を使います")
			_turn_mode_note.text = tr("行動は「すでにある行動」から選ぶか、その場で新しく作れます。")
			_add_turn_entry_button.text = tr("＋ 行動を設定する")
	_turn_total_row.visible = mode == RBMActionPatternRules.TURN_MODE_RANDOM
	_turn_total_label.visible = _turn_total_row.visible
	_equalize_turn_button.visible = mode == RBMActionPatternRules.TURN_MODE_RANDOM
	var full := entries.size() >= RBMActionPatternRules.MAX_TURN_ENTRIES
	_add_turn_entry_button.visible = not (mode == RBMActionPatternRules.TURN_MODE_FIXED and not entries.is_empty())
	_add_turn_entry_button.disabled = full
	_turn_problem_label.visible = false

## 候補の使用率（つまみと数）。その場で変えられる（試作の 11b）。つまみは5ずつ、数は0.1ずつ。
func _weight_controls(parent: Control, index: int, weight: float) -> void:
	var bar := RBMCreatorStep2Stats.StatBar.new()
	bar.name = "TurnEntryWeightSlider_%d" % index
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.step = 0.1
	bar.drag_step = 5
	bar.fill = Color("4d9a55")
	bar.custom_minimum_size = Vector2(120, 52)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.value = weight
	parent.add_child(bar)
	var spin := SpinBox.new()
	spin.name = "TurnEntryWeightSpin_%d" % index
	spin.min_value = 0.0
	spin.max_value = 100.0
	spin.step = 0.1
	spin.suffix = "%"
	spin.custom_minimum_size = Vector2(130, 40)
	spin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spin.value = weight
	RBMCreatorStep2Stats.style_dot_spin(spin, true)  # 試作 11b: 小さい数字で、技の札に場所をあける
	RBMDesktopControls.unit(spin, "%")
	parent.add_child(spin)
	var syncing := [false]
	bar.value_changed.connect(func(v: float):
		if syncing[0]:
			return
		syncing[0] = true
		spin.value = v
		syncing[0] = false
		_set_pending_weight(index, v))
	spin.value_changed.connect(func(v: float):
		if syncing[0]:
			return
		syncing[0] = true
		bar.value = v
		syncing[0] = false
		_set_pending_weight(index, v))

func _set_pending_weight(index: int, value: float) -> void:
	var entries := _pending_entries()
	if index < 0 or index >= entries.size():
		return
	(entries[index] as Dictionary)["weight"] = snappedf(value, 0.1)
	_update_turn_total()

func _update_turn_total() -> void:
	var total := 0.0
	for entry in _pending_entries():
		total += float((entry as Dictionary).get("weight", 0.0))
	_turn_total_label.text = RBMCreatorStep4Actions.percent_text(total)
	_turn_total_label.add_theme_color_override("font_color", RBMDesktop.GREEN if absf(total - 100.0) < 0.05 else RBMDesktop.RED)

## 決め方を切り替える。候補はそのまま残す（確定は先頭の1つだけを使う）。使用率で抽選へ切り替えた時、
## 使用率の無い候補があれば均等に分け直す。
func _on_turn_mode_pressed(mode: String) -> void:
	_pending_turn["mode"] = mode
	if mode == RBMActionPatternRules.TURN_MODE_RANDOM:
		var missing := false
		for entry in _pending_entries():
			if not (entry as Dictionary).has("weight"):
				missing = true
		if missing:
			_equalize_pending_weights()
	_rebuild_turn_view()

func _equalize_pending_weights() -> void:
	var entries := _pending_entries()
	if entries.is_empty():
		return
	## SIMPLE の「均等にする」と同じく、小数第1位で分けて余りを先頭へ寄せる（合計をちょうど100にする）。
	var share := floorf(1000.0 / entries.size()) / 10.0
	for entry in entries:
		(entry as Dictionary)["weight"] = share
	(entries[0] as Dictionary)["weight"] = snappedf(100.0 - share * (entries.size() - 1), 0.1)

func _on_equalize_turn_pressed() -> void:
	_equalize_pending_weights()
	_rebuild_turn_view()

func _on_add_turn_entry_pressed() -> void:
	_open_add_choice(CONTEXT_TURN_ENTRY)

func _on_turn_confirm_pressed() -> void:
	var turn := RBMCreatorDraft.normalized_turn_action(_pending_turn)
	var problem := draft.turn_action_problem(turn)
	if not problem.is_empty():
		_turn_problem_label.text = problem
		_turn_problem_label.visible = true
		return
	var before := _before_adding() if _turn_index < 0 else {}
	var old_ids: Array[String] = []
	if _turn_index >= 0:
		old_ids = RBMCreatorDraft.turn_action_skill_ids(_turns()[_turn_index])
		draft.update_turn_action(_turn_index, turn, _back)
	else:
		draft.add_turn_action(turn, _back)
	## 決め方を切り替えて外れた行動・作ったが使わなかった行動を片付ける（ほかで使っていれば残る）。
	for skill_id in old_ids + _snapshot_new_skill_ids():
		draft.remove_skill_if_unreferenced(skill_id)
	_skills_snapshot_taken = false
	main.on_skills_changed()
	_show_only(_list_view)
	refresh()
	if not before.is_empty():
		_play_added(before, _turn_list.get_child(_turn_list.get_child_count() - 1))

## 足した行が基板に差さる動き（2026-12-24、RBMChipInsertFx）。足す前に並びを覚える。画面の無い環境では空。
func _before_adding() -> Dictionary:
	if not RBMDeskFx.enabled() or not is_visible_in_tree():
		return {}
	return RBMChipInsertFx.remember(_list_view, main._boss_profile_panel, ["TurnLoopNote", "BossProfileActionsLabel"])

func _play_added(before: Dictionary, row: Control) -> void:
	RBMChipInsertFx.play(main, before, _list_view, row, row, _board, main._boss_profile_panel.cassette)

## ②/③ を開いてから新しく作った行動の id。
func _snapshot_new_skill_ids() -> Array[String]:
	var before := {}
	for skill in _skills_snapshot:
		before[str(skill.get("skill_id", ""))] = true
	var out: Array[String] = []
	for skill in draft.skills:
		var sid := str(skill.get("skill_id", ""))
		if not before.has(sid):
			out.append(sid)
	return out

func _on_turn_cancel_pressed() -> void:
	_restore_skills_snapshot()
	_show_only(_list_view)
	refresh()

func _on_turn_delete_pressed() -> void:
	if _turn_index < 0:
		return
	var old_ids := RBMCreatorDraft.turn_action_skill_ids(_turns()[_turn_index])
	_restore_skills_snapshot()
	draft.remove_turn_action(_turn_index, _back)
	for skill_id in old_ids:
		draft.remove_skill_if_unreferenced(skill_id)
	main.on_skills_changed()
	_show_only(_list_view)
	refresh()

# ---------------------------------------------------------------------------
# 追加の方法（既存の行動から選ぶ / 新しく行動を作る）
# ---------------------------------------------------------------------------

func _build_add_choice_view() -> VBoxContainer:
	var view := VBoxContainer.new()
	view.name = "AddChoiceView"
	_add_choice_title = _section_header(view, tr("行動の追加方法を選んでください"), "AddChoiceTitle")
	band_title(_add_choice_title)
	_add_choice_pick_existing_button = _button(view, tr("既存の行動から選ぶ"), "AddChoicePickExistingButton", _on_add_choice_pick_existing_pressed)
	var create := _button(view, tr("新しく行動を作る"), "AddChoiceCreateNewButton", _on_add_choice_create_new_pressed)
	var cancel := _button(view, tr("キャンセル"), "AddChoiceCancelButton", _on_add_choice_cancel_pressed, true)
	RBMDesktopControls.choice_cards(view, _add_choice_pick_existing_button, create, cancel)
	return view

func _open_add_choice(target_context: String) -> void:
	_add_target_context = target_context
	_add_choice_pick_existing_button.disabled = draft.skills.is_empty()
	_show_only(_add_choice_view)

func _on_add_choice_pick_existing_pressed() -> void:
	_rebuild_pick_existing_list()
	_show_only(_pick_existing_view)

func _on_add_choice_create_new_pressed() -> void:
	if not draft.can_add_skill():
		return
	_open_entry_for_new_creation()

func _on_add_choice_cancel_pressed() -> void:
	_back_from_entry()

func _build_pick_existing_view() -> VBoxContainer:
	var view := VBoxContainer.new()
	view.name = "PickExistingView"
	band_title(_section_header(view, tr("既存の行動から選んでください"), "PickExistingTitle"))
	_pick_existing_list = VBoxContainer.new()
	_pick_existing_list.name = "PickExistingList"
	view.add_child(_pick_existing_list)
	RBMDesktopControls.sheet_cancel(view, _button(view, tr("キャンセル"), "PickExistingCancelButton", func(): _show_only(_add_choice_view), true))
	return view

## 使用率で抽選する候補には、同じターンに既にある行動を出さない（同じ行動を2回並べても意味が無い）。
func _rebuild_pick_existing_list() -> void:
	_clear(_pick_existing_list)
	var excluded := {}
	if _add_target_context == CONTEXT_TURN_ENTRY and _pending_mode() == RBMActionPatternRules.TURN_MODE_RANDOM:
		for entry in _pending_entries():
			excluded[str((entry as Dictionary).get("skill_id", ""))] = true
	var shown := 0
	for i in range(draft.skills.size()):
		var skill: Dictionary = draft.skills[i]
		var skill_id := str(skill.get("skill_id", ""))
		if excluded.has(skill_id):
			continue
		var body := _make_card(_pick_existing_list, "PickExistingSkillCard_%d" % i, _on_pick_existing_selected.bind(skill_id))
		_name_row(body, str(skill.get("name", "")), "", "PickExistingSkillName_%d" % i)
		_hint_label(body, RBMActionPatternSummary.skill_performance_line(skill), "PickExistingSkillDetail_%d" % i)
		_finish_card(body)
		shown += 1
	if shown == 0:
		_hint_label(_pick_existing_list, tr("選べる行動がありません"), "PickExistingEmpty")

func _on_pick_existing_selected(skill_id: String) -> void:
	_entry_context = _add_target_context
	_entry_index = -1
	_entry_skill_id = skill_id
	_entry_is_new_creation = false
	_open_entry_view([], RBMActionPatternRules.DEFAULT_CONDITION_LOGIC)

# ---------------------------------------------------------------------------
# ③ 行動の詳細（性能・条件・使用率・ターン開始/終了・削除）
# ---------------------------------------------------------------------------

func _build_entry_view() -> VBoxContainer:
	var view := VBoxContainer.new()
	view.name = "EntryView"
	_entry_title = _section_header(view, "", "EntryViewTitle")
	band_title(_entry_title)
	_performance_summary_row = HBoxContainer.new()
	_performance_summary_row.name = "EntryPerformanceRow"
	view.add_child(_performance_summary_row)
	_performance_summary_label = _wrap_label(_performance_summary_row, "", "EntryPerformanceLabel")
	_button(_performance_summary_row, tr("性能を編集"), "EntryEditPerformanceButton", _on_edit_performance_pressed)
	_shared_skill_notice = _hint_label(view, tr("この行動はほかの所でも使われています。性能を変えると、使っている所すべてに反映されます。"), "SharedSkillNotice")
	## 差し込み場所は MarginContainer（子の最小サイズを親へ伝える。素の Control だと高さ0になり重なる）。
	_form_slot = MarginContainer.new()
	_form_slot.name = "EntryFormSlot"
	view.add_child(_form_slot)
	_condition_slot = MarginContainer.new()
	_condition_slot.name = "EntryConditionSlot"
	view.add_child(_condition_slot)

	_weight_block = VBoxContainer.new()
	_weight_block.name = "EntryWeightBlock"
	view.add_child(_weight_block)
	_weight_block.add_child(_new_label(tr("■ 使用率")))
	var weight_row := HBoxContainer.new()
	_weight_block.add_child(weight_row)
	_weight_slider = HSlider.new()
	_weight_slider.name = "EntryWeightSlider"
	_weight_slider.min_value = 0.0
	_weight_slider.max_value = 100.0
	_weight_slider.step = 0.1
	_weight_slider.custom_minimum_size = PERCENT_SLIDER_MIN_SIZE
	_weight_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weight_row.add_child(_weight_slider)
	_weight_spin = SpinBox.new()
	_weight_spin.name = "EntryWeightSpin"
	_weight_spin.min_value = 0.0
	_weight_spin.max_value = 100.0
	_weight_spin.step = 0.1
	_weight_spin.suffix = "%"
	weight_row.add_child(_weight_spin)
	_weight_slider.value_changed.connect(_on_weight_changed.bind(_weight_spin))
	_weight_spin.value_changed.connect(_on_weight_changed.bind(_weight_slider))

	_extra_block = VBoxContainer.new()
	_extra_block.name = "EntryExtraBlock"
	view.add_child(_extra_block)
	# 2026-10-29 ユーザー指示: SIMPLE の指定行動と同じ「発動ターン」「発動タイミング」（「■ いつ使う？」は無くした）。
	var turn_row := HBoxContainer.new()
	_extra_block.add_child(turn_row)
	turn_row.add_child(_new_label(tr("発動ターン")))
	_extra_turn_spin = _new_spin(1, 999999, 1)
	_extra_turn_spin.name = "ExtraTurnSpin"
	turn_row.add_child(_extra_turn_spin)
	var timing_row := HBoxContainer.new()
	_extra_block.add_child(timing_row)
	timing_row.add_child(_new_label(tr("発動タイミング")))
	_extra_timing_option = OptionButton.new()
	_extra_timing_option.name = "ExtraTimingOption"
	for timing in EXTRA_TIMINGS:
		_extra_timing_option.add_item(tr(str(EXTRA_TIMING_LABELS[timing])))
	timing_row.add_child(_extra_timing_option)

	_else_note = _hint_label(view, tr("どの条件も満たさない時に使います"), "EntryElseNote")
	_back_turn_note = _hint_label(view, tr("ターンは覚醒してから数えます"), "EntryBackTurnNote")
	_entry_error_label = _warning_label(view, "EntryErrorLabel")
	_entry_actions_row = HBoxContainer.new()
	_entry_actions_row.name = "EntryActionsRow"
	view.add_child(_entry_actions_row)
	_entry_confirm_button = _button(_entry_actions_row, tr("保存"), "EntryConfirmButton", _on_entry_confirm_pressed)
	_button(_entry_actions_row, tr("キャンセル"), "EntryCancelButton", _on_entry_cancel_pressed, true)
	_entry_delete_button = _button(_entry_actions_row, tr("この行動を削除"), "EntryDeleteButton", _on_entry_delete_pressed)
	return view

func _on_weight_changed(value: float, paired: Range) -> void:
	if _syncing_weight:
		return
	_syncing_weight = true
	paired.value = value
	_syncing_weight = false

func _open_turn_entry(index: int) -> void:
	var entries := _pending_entries()
	if index < 0 or index >= entries.size():
		return
	var entry: Dictionary = entries[index]
	_entry_context = CONTEXT_TURN_ENTRY
	_entry_index = index
	_entry_skill_id = str(entry.get("skill_id", ""))
	_entry_is_new_creation = false
	_open_entry_view(entry.get("conditions", []), str(entry.get("condition_logic", RBMActionPatternRules.DEFAULT_CONDITION_LOGIC)))

func _open_turn_else() -> void:
	var else_id := str(_pending_turn.get("else_skill_id", ""))
	if else_id.is_empty():
		_open_add_choice(CONTEXT_TURN_ELSE)
		return
	_entry_context = CONTEXT_TURN_ELSE
	_entry_index = -1
	_entry_skill_id = else_id
	_entry_is_new_creation = false
	_open_entry_view([], RBMActionPatternRules.DEFAULT_CONDITION_LOGIC)

func _on_add_extra_pressed() -> void:
	_take_skills_snapshot()
	_open_add_choice(CONTEXT_EXTRA)

func _open_extra(index: int) -> void:
	if index < 0 or index >= _scripted().size():
		return
	_take_skills_snapshot()
	_entry_context = CONTEXT_EXTRA
	_entry_index = index
	_entry_skill_id = str(_scripted()[index].get("skill_id", ""))
	_entry_is_new_creation = false
	_open_entry_view([], RBMActionPatternRules.DEFAULT_CONDITION_LOGIC)

func _on_add_awakening_pressed() -> void:
	if not draft.supports_awakening() or draft.has_awakening():
		return
	_open_awakening()

## SIMPLE の行動画面から覚醒の設定だけを開く（条件の2段階の選択・覚醒の入力欄は HARDCORE と同じもの）。
## 保存・キャンセル・削除で閉じると awakening_only_closed を出す（この画面の一覧へは戻らない）。
func open_awakening_only() -> void:
	if not draft.supports_awakening() and not draft.has_awakening():
		return
	_awakening_only = true
	_open_awakening()

func is_awakening_only_open() -> bool:
	return _awakening_only

func _open_awakening() -> void:
	_take_skills_snapshot()
	_entry_context = CONTEXT_AWAKENING
	_entry_index = -1
	_entry_skill_id = ""
	_entry_is_new_creation = false
	var awakening := draft.awakening
	_open_entry_view(awakening.get("conditions", []), str(awakening.get("condition_logic", RBMActionPatternRules.DEFAULT_CONDITION_LOGIC)))

func _open_entry_for_new_creation() -> void:
	_entry_context = _add_target_context
	_entry_index = -1
	_entry_skill_id = ""
	_entry_is_new_creation = true
	_open_entry_view([], RBMActionPatternRules.DEFAULT_CONDITION_LOGIC)

## ③ を開く。何を見せるかは _entry_context と、使用率で抽選・条件で分岐のどちらのターンかで決まる。
func _open_entry_view(conditions: Array, condition_logic: String) -> void:
	_form_context = ""
	var mode := _pending_mode()
	var is_turn := _entry_context == CONTEXT_TURN_ENTRY
	var number := (_turn_index if _turn_index >= 0 else _turns().size()) + 1
	match _entry_context:
		CONTEXT_TURN_ENTRY:
			match mode:
				RBMActionPatternRules.TURN_MODE_RANDOM:
					_entry_title.text = tr("%dターン目の候補") % number
				RBMActionPatternRules.TURN_MODE_CONDITIONAL:
					_entry_title.text = tr("%dターン目・条件 %d") % [number, (_entry_index if _entry_index >= 0 else _pending_entries().size()) + 1]
				_:
					_entry_title.text = tr("%dターン目の行動") % number
		CONTEXT_TURN_ELSE:
			_entry_title.text = tr("%dターン目・それ以外") % number
		CONTEXT_EXTRA:
			_entry_title.text = tr("ターン開始・終了時に追加する行動")
		CONTEXT_AWAKENING:
			_entry_title.text = tr("覚醒を編集") if draft.has_awakening() else tr("覚醒を追加")
	var uses_conditions := (is_turn and mode == RBMActionPatternRules.TURN_MODE_CONDITIONAL) or _entry_context == CONTEXT_AWAKENING
	_pending_conditions = (conditions as Array).duplicate(true)
	_pending_condition_logic = condition_logic
	_close_condition_editor()  # 行動・覚醒とも同じ4カテゴリ（2026-10-29）。前の画面の入力欄の紐付けは外す。
	_condition_block.visible = uses_conditions
	_refresh_condition_block()
	if uses_conditions and not _pending_conditions.is_empty():
		_edit_condition(0)  # 開いたらすぐ直せる（試作 09・11）

	_weight_block.visible = is_turn and mode == RBMActionPatternRules.TURN_MODE_RANDOM
	if _weight_block.visible:
		var weight := _default_new_weight()
		if _entry_index >= 0:
			weight = float((_pending_entries()[_entry_index] as Dictionary).get("weight", 0.0))
		_weight_spin.value = weight
		_weight_slider.value = weight
	_extra_block.visible = _entry_context == CONTEXT_EXTRA
	if _extra_block.visible:
		var entry: Dictionary = _scripted()[_entry_index] if _entry_index >= 0 else {}
		_extra_turn_spin.value = int(entry.get("turn", 1))
		_extra_timing_option.select(maxi(0, EXTRA_TIMINGS.find(str(entry.get("timing", EXTRA_TIMINGS[0])))))
	_else_note.visible = _entry_context == CONTEXT_TURN_ELSE
	_back_turn_note.visible = _back and (_entry_context == CONTEXT_EXTRA or (is_turn and mode == RBMActionPatternRules.TURN_MODE_CONDITIONAL))

	var is_existing := _entry_index >= 0 or (_entry_context == CONTEXT_TURN_ELSE and not str(_pending_turn.get("else_skill_id", "")).is_empty()) or (_entry_context == CONTEXT_AWAKENING and draft.has_awakening())
	_entry_confirm_button.text = tr("保存") if is_existing else tr("追加")
	_entry_delete_button.visible = is_existing
	_entry_delete_button.text = tr("覚醒を削除") if _entry_context == CONTEXT_AWAKENING else tr("この行動を削除")
	_entry_error_label.visible = false

	if _entry_context == CONTEXT_AWAKENING:
		_form.open_for_awakening(draft.awakening, tr("覚醒を追加") if not draft.has_awakening() else tr("覚醒を編集"))
		_form.set_save_cancel_buttons_visible(false)
		_form.visible = true
	elif _entry_is_new_creation:
		_form.open_for_new(tr("行動を作る"))
		_form.set_awakening_type_available(false)
		_form.set_save_cancel_buttons_visible(false)
		_form.visible = true
	else:
		_form.visible = false
	_arrange_entry_for(_entry_context == CONTEXT_AWAKENING)
	if _entry_context == CONTEXT_AWAKENING or _entry_is_new_creation:
		_form.set_title_visible(false)
	_show_only(_entry_view)
	_refresh_entry_view()

## 使用率で抽選する候補を新しく追加する時の初期値: 残りの使用率（合計100から今の合計を引いた分）。
func _default_new_weight() -> float:
	var total := 0.0
	for entry in _pending_entries():
		total += float((entry as Dictionary).get("weight", 0.0))
	return clampf(snappedf(100.0 - total, 0.1), 0.0, 100.0)

func _refresh_entry_view() -> void:
	var form_open := _form.visible
	_performance_summary_row.visible = not form_open and not _entry_skill_id.is_empty()
	if _performance_summary_row.visible:
		var skill := draft.find_skill(_entry_skill_id)
		_performance_summary_label.text = str(skill.get("name", ""))
		_performance_summary_detail.text = RBMActionPatternSummary.skill_performance_line(skill)
		var icon := RBMDesktopBoard.skill_icon(skill)
		_performance_chip.element = str(icon.get("element", ""))
		_performance_chip.icon = str(icon.get("icon", "sword"))
	_shared_skill_notice.visible = _performance_summary_row.visible and _is_skill_shared(_entry_skill_id)
	## 「性能を編集」のフォームが自分の保存/キャンセルを持つ間は、外側の行を隠す（未保存の入力のまま外側で閉じない）。
	_entry_actions_row.visible = _form_context != "edit_performance"

## この行動が、いま編集している所以外でも使われているか（性能の変更が他にも反映されることを知らせる）。
func _is_skill_shared(skill_id: String) -> bool:
	var uses := 0
	for back in [false, true]:
		for turn in draft.turns_of(back):
			for entry in turn.get("entries", []):
				if str((entry as Dictionary).get("skill_id", "")) == skill_id:
					uses += 1
			if str(turn.get("else_skill_id", "")) == skill_id:
				uses += 1
		for entry in draft.scripted_of(back):
			if str(entry.get("skill_id", "")) == skill_id:
				uses += 1
	return uses > 1

func _on_edit_performance_pressed() -> void:
	_form_context = "edit_performance"
	_form.open_for_editing(_entry_skill_id, tr("行動の性能を編集"))
	_form.set_title_visible(true)
	_form.set_save_cancel_buttons_visible(true)
	_form.visible = true
	_refresh_entry_view()

func _on_form_saved(_skill_id: String) -> void:
	if _form_context != "edit_performance":
		return
	_form_context = ""
	_form.visible = false
	main.on_skills_changed()
	_refresh_entry_view()

func _on_form_cancelled() -> void:
	if _form_context != "edit_performance":
		return
	_form_context = ""
	_form.visible = false
	_refresh_entry_view()

## フォームの種類の切り替え（覚醒は選べないようにしているので、ここでは何もしない）。
func _on_form_type_changed(_type_id: String) -> void:
	pass

func _on_entry_confirm_pressed() -> void:
	## 通常は「性能を編集」の間は外側の行を隠すので来ないが、万一来ても入力中の内容（行動名など）を捨てない。
	if _form_context == "edit_performance" and not _entry_skill_id.is_empty():
		draft.update_skill(_entry_skill_id, _form.current_action_data())
		_form_context = ""
		_form.visible = false
		main.on_skills_changed()
	if _condition_block.visible:
		_refresh_condition_error()
		if not draft.conditions_problem(_pending_conditions).is_empty():
			return
		if _pending_conditions.is_empty() and _entry_context == CONTEXT_TURN_ENTRY:
			_entry_error_label.text = tr("条件を1つ以上つけてください")
			_entry_error_label.visible = true
			return
	if _entry_context == CONTEXT_AWAKENING:
		var form_data := _form.current_action_data()
		draft.set_awakening({
			"conditions": _pending_conditions,
			"condition_logic": _pending_condition_logic,
			"buff": form_data.get("buff", {}),
			"heal": form_data.get("heal", {}),
		})
		_skills_snapshot_taken = false
		_close_entry_to_list()
		main.on_skills_changed()  # 左の札の「覚醒」も変える
		return
	var skill_id := _entry_skill_id
	if _entry_is_new_creation:
		skill_id = draft.add_skill(_form.current_action_data())
		if skill_id.is_empty():
			return  # 行動の数の上限（ボタンの無効化をすり抜けた場合の防御）
		_entry_is_new_creation = false
		main.on_skills_changed()
	match _entry_context:
		CONTEXT_TURN_ENTRY:
			var entry := {"skill_id": skill_id}
			match _pending_mode():
				RBMActionPatternRules.TURN_MODE_RANDOM:
					entry["weight"] = snappedf(_weight_spin.value, 0.1)
				RBMActionPatternRules.TURN_MODE_CONDITIONAL:
					entry["conditions"] = _pending_conditions.duplicate(true)
					entry["condition_logic"] = _pending_condition_logic
			var entries := _pending_entries()
			if _entry_index >= 0:
				entries[_entry_index] = entry
			elif _pending_mode() == RBMActionPatternRules.TURN_MODE_FIXED:
				entries.clear()
				entries.append(entry)
			else:
				entries.append(entry)
			_back_to_turn_view()
		CONTEXT_TURN_ELSE:
			_pending_turn["else_skill_id"] = skill_id
			_back_to_turn_view()
		CONTEXT_EXTRA:
			var turn := int(_extra_turn_spin.value)
			var timing: String = EXTRA_TIMINGS[maxi(0, _extra_timing_option.selected)]
			var old_skill_id := ""
			var before := _before_adding() if _entry_index < 0 else {}
			if _entry_index >= 0:
				old_skill_id = str(_scripted()[_entry_index].get("skill_id", ""))
				draft.remove_scripted_action(_entry_index, _back)
			draft.add_scripted_action(turn, skill_id, timing, _back)
			if not old_skill_id.is_empty() and old_skill_id != skill_id:
				draft.remove_skill_if_unreferenced(old_skill_id)
			_skills_snapshot_taken = false
			main.on_skills_changed()
			_close_entry_to_list()
			if not before.is_empty():
				# 同じターン・使い方の中では最後に足される
				var added := -1
				for i in range(_scripted().size()):
					var extra: Dictionary = _scripted()[i]
					if int(extra.get("turn", 1)) == turn and str(extra.get("timing", "")) == timing and str(extra.get("skill_id", "")) == skill_id:
						added = i
				var row := _extra_list.find_child("ExtraActionCard_%d" % added, true, false) as Control
				if row != null:
					_play_added(before, row)

func _on_entry_cancel_pressed() -> void:
	_back_from_entry()

## ③・追加の方法のキャンセルの戻り先: ターンの中なら②、それ以外は①（行動の一覧を開いた時点へ戻す）。
func _back_from_entry() -> void:
	if _turn_view_is_open():
		_back_to_turn_view()
		return
	_restore_skills_snapshot()
	_close_entry_to_list()

## ②を開いている途中か（③・追加の方法が②から開かれたか）。
func _turn_view_is_open() -> bool:
	return _entry_context in [CONTEXT_TURN_ENTRY, CONTEXT_TURN_ELSE] or _add_target_context in [CONTEXT_TURN_ENTRY, CONTEXT_TURN_ELSE]

func _on_entry_delete_pressed() -> void:
	match _entry_context:
		CONTEXT_TURN_ENTRY:
			var entries := _pending_entries()
			if _entry_index >= 0 and _entry_index < entries.size():
				entries.remove_at(_entry_index)
			_back_to_turn_view()
		CONTEXT_TURN_ELSE:
			_pending_turn["else_skill_id"] = ""
			_back_to_turn_view()
		CONTEXT_EXTRA:
			if _entry_index >= 0:
				var skill_id := str(_scripted()[_entry_index].get("skill_id", ""))
				_restore_skills_snapshot()
				draft.remove_scripted_action(_entry_index, _back)
				draft.remove_skill_if_unreferenced(skill_id)
				main.on_skills_changed()
			_close_entry_to_list()
		CONTEXT_AWAKENING:
			_restore_skills_snapshot()
			draft.remove_awakening()
			_close_entry_to_list()
			main.on_skills_changed()  # 左の札の「覚醒」も変える

func _back_to_turn_view() -> void:
	_close_condition_editor()
	_form.visible = false
	_form_context = ""
	_entry_context = ""
	_add_target_context = ""
	_show_only(_turn_view)
	_rebuild_turn_view()

func _close_entry_to_list() -> void:
	_close_condition_editor()
	_form.visible = false
	_form_context = ""
	_entry_context = ""
	_add_target_context = ""
	_show_only(_list_view)
	if _awakening_only:
		_awakening_only = false
		awakening_only_closed.emit()
		return
	refresh()

# ---------------------------------------------------------------------------
# 共有: 条件の入力欄（条件で分岐の行・覚醒）
# ---------------------------------------------------------------------------

func _build_condition_block() -> VBoxContainer:
	var block := VBoxContainer.new()
	block.name = "ConditionBlock"
	block.add_child(_new_label(tr("■ 条件")))
	_condition_list = VBoxContainer.new()
	_condition_list.name = "ConditionList"
	block.add_child(_condition_list)
	_condition_error_label = _warning_label(block, "ConditionErrorLabel")
	_condition_logic_option = OptionButton.new()
	_condition_logic_option.name = "ConditionLogicOption"
	for logic in RBMActionPatternRules.CONDITION_LOGIC_TYPES:
		_condition_logic_option.add_item(tr(str(RBMActionPatternRules.CONDITION_LOGIC_LABELS.get(logic, logic))))
	_condition_logic_option.item_selected.connect(_on_condition_logic_selected)
	block.add_child(_condition_logic_option)
	_add_condition_button = _button(block, tr("＋ 条件をつける"), "AddConditionButton", _on_add_condition_pressed)
	_condition_editor = VBoxContainer.new()
	_condition_editor.name = "ConditionEditor"
	_condition_editor.visible = false
	block.add_child(_condition_editor)
	_build_condition_editor()
	return block

func _build_condition_editor() -> void:
	## 2026-10-29 ユーザー確定: 長い1つのプルダウンをやめ、2段階で選ぶ。
	## 第1段階: カテゴリ（ボスHP・ターン・攻略側生存人数・特定キャラクターの状態）
	## 第2段階: そのカテゴリの比較方法（以下/以上、ちょうど/以降/まで/ごと、…）と、必要な値だけ。
	var category_row := HBoxContainer.new()
	category_row.name = "ConditionCategoryRow"
	_condition_editor.add_child(category_row)
	category_row.add_child(_new_label(tr("条件")))
	_condition_category_option = OptionButton.new()
	_condition_category_option.name = "ConditionCategoryOption"
	for category in RBMActionPatternRules.CONDITION_CATEGORIES:
		_condition_category_option.add_item(tr(str(category["label"])))
	_condition_category_option.item_selected.connect(_on_condition_category_selected)
	category_row.add_child(_condition_category_option)

	_condition_compare_row = HBoxContainer.new()
	_condition_compare_row.name = "ConditionCompareRow"
	_condition_editor.add_child(_condition_compare_row)
	_condition_compare_label = _new_label(tr("比較方法"))
	_condition_compare_row.add_child(_condition_compare_label)
	_condition_compare_option = OptionButton.new()
	_condition_compare_option.name = "ConditionCompareOption"
	_condition_compare_option.item_selected.connect(_on_condition_compare_selected)
	_condition_compare_row.add_child(_condition_compare_option)

	_condition_percent_row = _labeled_spin_row(_condition_editor, tr("数値"), 0.0, 100.0, 1.0)
	_condition_percent_spin = _condition_percent_row.get_child(1)
	_condition_percent_spin.suffix = "%"
	_condition_turn_row = _labeled_spin_row(_condition_editor, tr("ターン数"), 1.0, 999999.0, 1.0)
	_condition_turn_spin = _condition_turn_row.get_child(1)
	_condition_n_row = _labeled_spin_row(_condition_editor, tr("ターン数"), 1.0, 999999.0, 1.0)
	_condition_n_spin = _condition_n_row.get_child(1)
	_condition_count_row = _labeled_spin_row(_condition_editor, tr("人数"), 0.0, 4.0, 1.0)
	_condition_count_spin = _condition_count_row.get_child(1)

	## キャラクターは攻略パーティで選べるキャラクターの一覧（今までの「特定キャラクター」の条件と同じ選び方）。
	_condition_character_row = HBoxContainer.new()
	_condition_character_row.name = "ConditionCharacterRow"
	_condition_editor.add_child(_condition_character_row)
	_condition_character_row.add_child(_new_label(tr("キャラクター")))
	_condition_character_option = OptionButton.new()
	_condition_character_option.name = "ConditionCharacterOption"
	for character_id in RBMDefinitionLoader.KNOWN_ALLY_PATHS.keys():
		_condition_character_option.add_item(_character_display_name(character_id))
	_condition_character_row.add_child(_condition_character_option)

	## 見出しの幅をそろえて、入力欄の左端を縦に並べる。数値の欄は「%」まで見える幅にする。
	for row in [category_row, _condition_compare_row, _condition_percent_row, _condition_turn_row, _condition_n_row, _condition_count_row, _condition_character_row]:
		((row as HBoxContainer).get_child(0) as Control).custom_minimum_size = Vector2(CONDITION_LABEL_WIDTH, 0.0)
	for spin in [_condition_percent_spin, _condition_turn_spin, _condition_n_spin, _condition_count_spin]:
		(spin as SpinBox).custom_minimum_size = CONDITION_SPIN_MIN_SIZE
	## 長いキャラクター名で入力欄の幅が広がらないよう、選択中の文字だけ出して省略する。
	for option in [_condition_category_option, _condition_compare_option, _condition_character_option]:
		(option as OptionButton).fit_to_longest_item = false
		(option as OptionButton).clip_text = true
		(option as OptionButton).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## 入力は変えた瞬間に、紐付いている条件へ反映する（外側の保存/キャンセルだけが確定/破棄）。
	for spin in [_condition_percent_spin, _condition_turn_spin, _condition_n_spin, _condition_count_spin]:
		(spin as SpinBox).value_changed.connect(_on_condition_editor_value_changed)
	_condition_character_option.item_selected.connect(_on_condition_editor_value_changed)
	_fill_compare_options(0)

func _refresh_condition_block() -> void:
	_condition_logic_option.select(RBMActionPatternRules.CONDITION_LOGIC_TYPES.find(_pending_condition_logic))
	_rebuild_condition_list()

func _rebuild_condition_list() -> void:
	_clear(_condition_list)
	for i in range(_pending_conditions.size()):
		var condition: Dictionary = _pending_conditions[i]
		var row := HBoxContainer.new()
		row.name = "ConditionRow_%d" % i
		row.add_theme_constant_override("separation", 10)
		_condition_list.add_child(row)
		## 新しく選べない旧条件（保存済みのデータ）も、そのまま表示して残す（消すのは作者が「削除」を押した時だけ）。
		var text := _wrap_label(row, RBMActionPatternSummary.condition_line(condition, draft))
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		RBMDesktop.style_label(text, RBMDesktop.INK)
		if int(RBMActionPatternRules.condition_category_position(str(condition.get("type", "")))[0]) >= 0:
			var edit := _button(row, tr("直す"), "EditConditionButton_%d" % i, _edit_condition.bind(i), true)
			RBMDesktop.style_button(edit, "sub", RBMDesktop.SIZE_SMALL)
		RBMDesktopControls.cross_button(_button(row, tr("削除"), "RemoveConditionButton_%d" % i, _remove_condition.bind(i), true))
		RBMDesktopControls.mark(row)
		row.visible = i != _editing_condition_index  # 編集中の条件は、下の札と文そのものが内容
	_condition_logic_option.get_parent().get_node("ConditionLogicSegments").visible = _pending_conditions.size() > 1
	_add_condition_button.visible = _pending_conditions.is_empty()
	_add_condition_link.visible = not _pending_conditions.is_empty()
	_condition_list.visible = _pending_conditions.size() > (1 if _editing_condition_index >= 0 else 0)
	_remove_editing_button.visible = _condition_editor.visible
	_refresh_condition_error()

## 一覧の条件を、下の札と文で直せるようにする（値を入力欄へ入れ、その条件へ紐付ける）。
func _edit_condition(index: int) -> void:
	if index < 0 or index >= _pending_conditions.size():
		return
	var condition: Dictionary = _pending_conditions[index]
	var position := RBMActionPatternRules.condition_category_position(str(condition.get("type", "")))
	if int(position[0]) < 0:
		return
	_editing_condition_index = -1
	_condition_category_option.select(int(position[0]))
	_fill_compare_options(int(position[0]))
	_condition_compare_option.select(int(position[1]))
	_condition_percent_spin.set_value_no_signal(float(condition.get("percent", _condition_percent_spin.min_value)))
	_condition_turn_spin.set_value_no_signal(float(condition.get("turn", _condition_turn_spin.min_value)))
	_condition_n_spin.set_value_no_signal(float(condition.get("n", _condition_n_spin.min_value)))
	_condition_count_spin.set_value_no_signal(float(condition.get("count", _condition_count_spin.min_value)))
	var character_index := RBMDefinitionLoader.KNOWN_ALLY_PATHS.keys().find(str(condition.get("character_id", "")))
	if character_index >= 0:
		_condition_character_option.select(character_index)
	_refresh_condition_editor_visibility()
	_editing_condition_index = index
	_condition_editor.visible = true
	_rebuild_condition_list()

## 未入力・不正値の条件が残っている間、その理由を条件の一覧の下に出す（保存も同じ判定で止まる）。
func _refresh_condition_error() -> void:
	var problem := draft.conditions_problem(_pending_conditions)
	_condition_error_label.text = problem
	_condition_error_label.visible = not problem.is_empty()

func _on_condition_logic_selected(_index: int) -> void:
	_pending_condition_logic = RBMActionPatternRules.CONDITION_LOGIC_TYPES[_condition_logic_option.selected]

## 「＋ 条件をつける」: 押した時点で新しい条件を作り、入力欄をその条件へ紐付ける（最初はボスHP・以下）。
func _on_add_condition_pressed() -> void:
	_editing_condition_index = -1
	_condition_category_option.select(0)
	_fill_compare_options(0)
	for spin in [_condition_percent_spin, _condition_turn_spin, _condition_n_spin, _condition_count_spin]:
		(spin as SpinBox).set_value_no_signal((spin as SpinBox).min_value)
	if _entry_context == CONTEXT_AWAKENING:
		_condition_percent_spin.set_value_no_signal(AWAKENING_START_PERCENT)
	if _condition_character_option.item_count > 0:
		_condition_character_option.select(0)
	_refresh_condition_editor_visibility()
	_pending_conditions.append(_build_condition_from_editor())
	_editing_condition_index = _pending_conditions.size() - 1
	_condition_editor.visible = true
	_entry_error_label.visible = false
	_rebuild_condition_list()

## 第2段階の比較方法を、選んだカテゴリのものに入れ替える（最初の比較方法を選んだ状態にする）。
func _fill_compare_options(category_index: int) -> void:
	var category: Dictionary = RBMActionPatternRules.CONDITION_CATEGORIES[category_index]
	_condition_compare_option.clear()
	for label in category["compare_labels"]:
		_condition_compare_option.add_item(tr(str(label)))
	_condition_compare_option.select(0)
	_condition_compare_label.text = tr("状態") if str(category["id"]) == "character" else tr("比較方法")

func _on_condition_category_selected(index: int) -> void:
	_fill_compare_options(index)
	_refresh_condition_editor_visibility()
	_sync_editing_condition()

func _on_condition_compare_selected(_index: int) -> void:
	_refresh_condition_editor_visibility()
	_sync_editing_condition()

## 条件の種類を、2段階の選び方（カテゴリ→比較方法）で選ぶ（人が選ぶのと同じく選んだ通知も出す）。
func _select_condition_type(condition_type: String) -> void:
	var position := RBMActionPatternRules.condition_category_position(condition_type)
	if int(position[0]) < 0:
		return
	_condition_category_option.select(int(position[0]))
	_condition_category_option.item_selected.emit(int(position[0]))
	_condition_compare_option.select(int(position[1]))
	_condition_compare_option.item_selected.emit(int(position[1]))

func _selected_condition_type() -> String:
	var category_index := _condition_category_option.selected
	if category_index < 0 or category_index >= RBMActionPatternRules.CONDITION_CATEGORIES.size():
		return ""
	var types: Array = RBMActionPatternRules.CONDITION_CATEGORIES[category_index]["types"]
	var compare_index := _condition_compare_option.selected
	return str(types[compare_index]) if compare_index >= 0 and compare_index < types.size() else ""

func _on_condition_editor_value_changed(_value: Variant) -> void:
	_sync_editing_condition()

func _sync_editing_condition() -> void:
	if _editing_condition_index < 0 or _editing_condition_index >= _pending_conditions.size():
		return
	_pending_conditions[_editing_condition_index] = _build_condition_from_editor()
	_rebuild_condition_list()

func _close_condition_editor() -> void:
	_editing_condition_index = -1
	_condition_editor.visible = false
	if _remove_editing_button != null:
		_remove_editing_button.visible = false

## 選んだ比較方法に要る値の欄だけを出す。特定キャラクターの状態は「キャラクター → 状態」の順に並べる。
func _refresh_condition_editor_visibility() -> void:
	var condition_type := _selected_condition_type()
	_condition_percent_row.visible = condition_type in ["hp_at_most", "hp_at_least"]
	_condition_turn_row.visible = condition_type in ["turn_at", "turn_at_least", "turn_at_most"]
	_condition_n_row.visible = condition_type == "turn_every_n"
	_condition_count_row.visible = condition_type in ["allies_at_most", "allies_at_least", "allies_exactly"]
	var is_character := condition_type in ["character_alive", "character_downed"]
	_condition_character_row.visible = is_character
	if _condition_tail != null:
		if TranslationServer.get_locale().begins_with("ja"):
			(_condition_percent_row.get_child(0) as Label).text = "HPが" if _entry_context == CONTEXT_AWAKENING else "ボスHPが"
		_condition_tail.text = tr("になったら") if _entry_context == CONTEXT_AWAKENING and condition_type in ["hp_at_most", "hp_at_least"] else tr("なら")

## 入力欄の今の値から条件を作る。必須の値が選べない時も捨てずに返し、保存時に conditions_problem() で止める。
func _build_condition_from_editor() -> Dictionary:
	var condition_type := _selected_condition_type()
	if condition_type.is_empty():
		return {}
	var condition := {"type": condition_type}
	match condition_type:
		"hp_at_most", "hp_at_least":
			condition["percent"] = _condition_percent_spin.value
		"turn_at", "turn_at_least", "turn_at_most":
			condition["turn"] = int(_condition_turn_spin.value)
		"turn_every_n":
			condition["n"] = int(_condition_n_spin.value)
		"allies_at_most", "allies_at_least", "allies_exactly":
			condition["count"] = int(_condition_count_spin.value)
		"character_alive", "character_downed":
			var character_ids: Array = RBMDefinitionLoader.KNOWN_ALLY_PATHS.keys()
			var character_index := _condition_character_option.selected
			if character_index >= 0 and character_index < character_ids.size():
				condition["character_id"] = str(character_ids[character_index])
	return condition

func _remove_condition(index: int) -> void:
	if index < 0 or index >= _pending_conditions.size():
		return
	_pending_conditions.remove_at(index)
	if index == _editing_condition_index:
		_close_condition_editor()
	elif index < _editing_condition_index:
		_editing_condition_index -= 1
	_rebuild_condition_list()

# ---------------------------------------------------------------------------

## Esc（PX-13）: 一覧以外を開いている時は Esc で何もしない（STEP も戻らない。閉じる時は各画面のキャンセルで）。
func escape() -> bool:
	return not _list_view.visible

## 画面の上の「ガイド」で開くページ（RBMDemoGuide の image の名前、2026-12-09）。覚醒（SIMPLE から開いた時も）は
## 条件の入力欄を開いていれば条件のページ、ターンの始め・終わりの行動はそのページ、新しく作る行動は行動の作り方。
func guide_page_id() -> String:
	if _entry_view.visible:
		match _entry_context:
			CONTEXT_AWAKENING:
				return "make_awakening_condition" if _condition_editor.visible else "make_awakening"
			CONTEXT_EXTRA:
				return "hard_extra"
		return "make_action_new" if _entry_is_new_creation else "hard_turn_setting"
	if _add_choice_view.visible or _pick_existing_view.visible:
		return "hard_extra" if _add_target_context == CONTEXT_EXTRA else "hard_turn_setting"
	if _turn_view.visible:
		return "hard_turn_setting"
	return "make_awakened_actions" if _back else "hard_turns"

func is_step_valid() -> bool:
	return draft.step4_advanced_is_valid()

func validation_message() -> String:
	var heal_problems := draft.heal_limit_problems()
	if not heal_problems.is_empty():
		return heal_problems[0]
	for i in range(draft.turn_actions.size()):
		var problem := draft.turn_action_problem(draft.turn_actions[i])
		if not problem.is_empty():
			return tr("%dターン目：%s") % [i + 1, problem]
	if not draft.awakened_actions_problem().is_empty():
		return draft.awakened_actions_problem()
	if not is_step_valid():
		return tr("行動の設定に不備があります")
	return ""
