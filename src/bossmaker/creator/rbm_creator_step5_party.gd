class_name RBMCreatorStep5Party
extends Control

## STEP4「攻略パーティ」。
##
## 2026-10-17 UI 刷新（ユーザーが案C「RPG風の編成」を採用。プレビュー prototypes/step4_party_2026-10-17）:
##   上   = 戦場の床に並ぶパーティ（最大 MAX_PARTY_SIZE=4 の枠。空きは影の枠）。並んだキャラクターを押すと選べる。
##          2026-12-10 ユーザーの依頼: 編成に入っていない人を選んで「空き」を押すと編成に入る。編成の人を選んで
##          （仲間の札か並んだ人を押して）から別の位置を押すと、その位置へ移る（並んだ人とは入れ替え、空きなら最後へ）。
##          選んだ人をもう一度押すと移すのをやめる。STEP4 を開いた時の自動の選択では移さない（押して見るだけになる）。
##   中   = 5人の仲間の札（ドット絵・名前・役割。編成中は ✓、CUSTOM の印）。押すと下の人物の札が変わる。
##   下   = 人物の札（名前・属性・役割・説明・能力のバー・得意技・ほかの技）と「編成に入れる／編成から外す」
##          「ステータス編集」。
##   「ステータス編集」で、選んだキャラクターの[使用可能スキル]／[性能調整]を重ねて開く（中身・操作は以前と同じ:
##   使用可能スキルは「編集→決定／キャンセル」、性能調整は値の編集）。
##   「全員を標準に戻す」は舞台の見出しの右。
## 2026-10-29 ユーザー確定: 味方の能力・技・覚醒の調整は SIMPLE でも HARDCORE と同じに使える（モードで分けない）。
## 編成の仕様（候補5人から1〜4人、重複なし）・保存の形・draft の API は変えていない。
## 役割・説明・技の短い説明は RBMPartyRosterKit（マスターデータと戦闘の処理から決めた）。
##
## 以前の作り（2026-09-05、カード列＋「＋キャラクターを追加」の候補一覧＋選択キャラクター設定）から引き継いだもの:
##   §13/§17 使用可能スキル（旧 RBMCreatorStep6PartySkills から移設したロジック）、§15 CUSTOM の印
##   （draft.is_ally_customized()）、§16 全員を標準に戻す（draft.reset_all_ally_overrides()）。

const CONTENT_SIDE_MARGIN_PX := 0.0
const CONTENT_TOP_MARGIN_PX := 0.0
## 中身が下部の「戻る/次へ/作成を終了」の帯へ貼り付かないための余白。
const CONTENT_BOTTOM_MARGIN_PX := 8.0
## ステータス編集のタブ領域の最小の高さ。中身が長ければ内部で縦スクロールする。
const TAB_SCROLL_MIN_HEIGHT_PX := 160.0
## タブ領域のホイール1刻み（Godot の既定では約20pxしか動かず、長い性能調整を送りにくいため）。
const TAB_SCROLL_WHEEL_STEP_PX := 40.0
## 中央の欄の大きさがまだ決まっていない時（画面に出す前）に使う大きさ（1280×720 の本番の欄と同じ）。
const FALLBACK_AREA := Vector2(644, 503)
const GAP := 8.0

const TAB_SKILLS := "skills"
const TAB_PERFORMANCE := "performance"
const TAB_SKILL_POWER := "skill_power"

const K := preload("res://src/bossmaker/creator/rbm_party_roster_kit.gd")

var draft: RBMCreatorDraft
var main: Node

## 編成の画面（舞台・仲間の札・人物の札）。中身は refresh() のたびに作り直す。
var _canvas: Control
var _count_label: Label
var _reset_all_button: Button
## 人物の札の「編成に入れる」（見ているキャラクターが編成に入っていない時だけある）。
var _add_button: Button
var _status_button: Button

## 見ているキャラクター（5人のだれでも）。ステータス編集の対象は、この人が編成に入っている時だけ。
var _selected_character_id: String = ""
## 選んだ編成の人を、次に押した位置へ移す状態（2026-12-10）。仲間の札・並んだ人を押して選んだ時だけ入る。
var _move_armed := false
var _selected_tab: String = TAB_PERFORMANCE
## ステータス編集を開いているか。
var _status_sheet_open := false
## ステータス編集の左で「全員」を選んでいるか（4つの能力を全員同じ数値にする、2026-12-29）。
var _all_selected := false

## ステータス編集（重ねて開く）。中のタブ・技の一覧・操作ボタンの作りは以前のまま。
var _sheet_layer: Control
var _selected_empty_label: Label
var _selected_header_label: Label
var _tab_row: HBoxContainer
var _skills_tab_button: Button
var _performance_tab_button: Button
var _skill_power_tab_button: Button
var _all_hint: Label
var _tab_content: VBoxContainer
var _tab_scroll: ScrollContainer
## 使用可能スキルタブの操作ボタン行(編集 / 決定・キャンセル)。一覧のスクロールに入れず、タブ領域のすぐ下に常に出す。

## §13相当（旧RBMCreatorStep6PartySkillsから移設）——選択中の1人分のみ保持する。

func setup(p_draft: RBMCreatorDraft, p_main: Node) -> void:
	draft = p_draft
	main = p_main
	_build_ui()

func _build_ui() -> void:
	_canvas = Control.new()
	_canvas.name = "PartyStepCanvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.offset_left = CONTENT_SIDE_MARGIN_PX
	_canvas.offset_right = -CONTENT_SIDE_MARGIN_PX
	_canvas.offset_top = CONTENT_TOP_MARGIN_PX
	_canvas.offset_bottom = -CONTENT_BOTTOM_MARGIN_PX
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 紺＋水色の新しい見た目（RBMChallengeListStyle）。作成画面の共通の再配色（RBMWorldUi.walk）を受けない。
	# ステータス編集の中身（以前からの部品）は今までどおり共通の見た目にする。
	_canvas.set_meta("world_skip", true)
	_canvas.set_meta("desktop_skip", true)  # 紙のカードは自分で描く（RBMDesktopCreator.walk に置き換えさせない）
	add_child(_canvas)
	# 中央の欄の大きさが決まった・変わった時に作り直す（ウィンドウの大きさを変えた時など）。
	_canvas.resized.connect(func(): _rebuild_canvas())
	# この画面は別のボスを作る・開く時も使い回す（draft の中身だけが入れ替わる）。
	visibility_changed.connect(_on_visibility_changed)
	_build_status_sheet()
	refresh()

## STEP4 を開いた時（ほかの STEP・別のボスから来た時）は、重ねたステータス編集を閉じ、
## 編成に入っていない人を見ていれば編成の1人目を見せる。編成の中で選んでいた人はそのまま。
## 表示は直後の refresh()（RBMCreatorMain._refresh()）で作り直す。
func _on_visibility_changed() -> void:
	if not visible or draft == null:
		return
	_status_sheet_open = false
	_move_armed = false
	if not draft.party_character_ids.is_empty() and not draft.party_character_ids.has(_selected_character_id):
		_selected_character_id = draft.party_character_ids[0]

# ---------------------------------------------------------------------------
# ステータス編集（重ねて開く）
# ---------------------------------------------------------------------------

## 2026-12-21（「パソコンとカセットの世界」試作 14・15）: 画面の上に重ねる紙。上に青い帯、左に編成の人、
## 右に「強さ」「技の強さ」「使える技」のタブ（2026-12-29 に「技の強さ」を分け、能力のバーを横いっぱいにした）、下に「やめる」（開いた時の値へ戻して閉じる）と「決定」（そのまま閉じる）。
const SHEET_RECT := Rect2(20, 52, 1240, 600)
const TAB_AREA := Rect2(217, 112, 1007, 420)
const SKILL_TAB_AREA := Rect2(217, 164, 1007, 368)
const COL_NAME := 290.0
const COL_ATTR := 120.0
const COL_MAIN := 170.0
const COL_TURN := 160.0
const COL_SP := 160.0
## 英語は属性の言葉が長い（Lightning）ので、技の名前の列から幅をもらって属性の列を広げる。倍率から右の場所は変わらない。
const COL_ATTR_WIDER := 24.0
const STAT_FILL := {"hp": Color("c9543f"), "atk": Color("d98a2b"), "spd": Color("3f7fb5"), "max_sp": Color("7a52b0")}
const STAT_CAPTION := {"hp": "HP", "atk": "ATK", "spd": "SPD", "max_sp": "最大SP"}
const STAT_FIELDS: Array[String] = ["hp", "atk", "spd", "max_sp"]
## 能力のバーの下の数字。バーの上では全部同じ間隔に並べる（間は同じ割合で増える）。最後は入れられる上限。
const STAT_MARKS := {
	"hp": [1, 1000, 4000, 10000, 20000, 40000, 60000, 99999],
	"atk": [1, 100, 400, 1000, 2000, 4000, 6000, 9999],
	"spd": [1, 200, 400, 600, 800, 999],
	"max_sp": [1, 200, 400, 600, 800, 999],
}
## 手で動かしている間のきざみ（[この値まで, きざみ]）。数の欄では 1 ずつ入れられる。
const STAT_STEPS := {
	"hp": [[1000, 10], [4000, 50], [20000, 100], [99999, 500]],
	"atk": [[100, 1], [400, 5], [2000, 10], [9999, 50]],
	"spd": [[999, 5]],
	"max_sp": [[999, 5]],
}
const STAT_NAME_WIDTH := 118.0
const STAT_BAR_WIDTH := 640.0
const STAT_ROW_HEIGHT := 94.0

var _sheet: Panel
var _members_box: VBoxContainer
var _reset_character_button: Button
var _skills_hint: Label
var _bulk_row: HBoxContainer
var _snapshot_overrides: Dictionary = {}
var _snapshot_allowed: Dictionary = {}

func _build_status_sheet() -> void:
	_sheet_layer = Control.new()
	_sheet_layer.name = "StatusEditLayer"
	_sheet_layer.top_level = true
	_sheet_layer.position = Vector2.ZERO
	_sheet_layer.size = Vector2(1280, 720)
	_sheet_layer.z_index = RBMDesktop.Z_SHEET_DIM
	_sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet_layer.visible = false
	_sheet_layer.set_meta("world_skip", true)
	_sheet_layer.set_meta("desktop_skip", true)
	add_child(_sheet_layer)
	if main is Control:
		RBMDesktop.guard_focus(_sheet_layer, main)
	var dim := ColorRect.new()
	dim.name = "StatusEditDim"
	dim.color = Color(0.02, 0.07, 0.07, 0.55)
	dim.position = Vector2.ZERO
	dim.size = Vector2(1280, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet_layer.add_child(dim)
	_sheet = Panel.new()
	_sheet.name = "StatusEditSheet"
	_sheet.position = SHEET_RECT.position
	_sheet.size = SHEET_RECT.size
	_sheet.add_theme_stylebox_override("panel", RBMDesktop.paper_box(0.0))
	_sheet_layer.add_child(_sheet)

	var band := ColorRect.new()
	band.name = "StatusEditHeader"
	band.color = RBMDesktop.BLUE
	band.position = Vector2(4, 6)
	band.size = Vector2(SHEET_RECT.size.x - 8, 42)
	_sheet.add_child(band)
	_selected_header_label = _sheet_label(band, tr("ステータス編集"), Vector2(20, 8), Color.WHITE, true, RBMDesktop.SIZE, "SelectedCharacterHeaderLabel")
	_sheet_label(band, tr("このボスに挑む時の仲間の強さを変えます"), Vector2(RBMDesktop.text_size(_selected_header_label).x + 44, 11), Color.WHITE, false, RBMDesktop.SIZE_SMALL, "StatusEditSubtitle")

	_members_box = VBoxContainer.new()
	_members_box.name = "StatusEditMembers"
	_members_box.position = Vector2(13, 64)
	_members_box.size = Vector2(186, 420)
	_members_box.add_theme_constant_override("separation", 10)
	_sheet.add_child(_members_box)

	_selected_empty_label = _sheet_label(_sheet, tr("編成に入れると、ステータスを編集できます"), Vector2(217, 130), RBMDesktop.GRAY, false, RBMDesktop.SIZE, "SelectedCharacterEmptyLabel")

	_tab_row = HBoxContainer.new()
	_tab_row.name = "SelectedCharacterTabRow"
	_tab_row.position = Vector2(217, 63)
	_tab_row.add_theme_constant_override("separation", 0)
	_sheet.add_child(_tab_row)
	_performance_tab_button = _tab_button(tr("強さ"), "PerformanceTabButton", TAB_PERFORMANCE)
	_skill_power_tab_button = _tab_button(tr("技の強さ"), "SkillPowerTabButton", TAB_SKILL_POWER)
	_skills_tab_button = _tab_button(tr("使える技"), "SkillsTabButton", TAB_SKILLS)
	_all_hint = _sheet_label(_sheet, tr("全員を同じ数値にします"), Vector2(217, 71), RBMDesktop.INK, true, RBMDesktop.SIZE, "StatusEditAllHint")
	_all_hint.visible = false

	_reset_character_button = Button.new()
	_reset_character_button.name = "ResetAllyStatsButton"
	_reset_character_button.text = tr("標準値へ戻す")
	RBMDesktop.style_button(_reset_character_button, "sub")
	if not TranslationServer.get_locale().begins_with("ja"):
		RBMDesktop.style_button(_reset_character_button, "sub", RBMDesktop.SIZE, 6.0)
	_reset_character_button.position = Vector2(1015, 61)
	_reset_character_button.size = Vector2(209, 44)
	_reset_character_button.pressed.connect(func() -> void:
		if _all_selected:
			_on_reset_all_stats_pressed()
		else:
			_on_reset_character_pressed(_selected_character_id))
	_sheet.add_child(_reset_character_button)

	_skills_hint = _sheet_label(_sheet, tr("チェックを外した技は、この挑戦では使えません。"), Vector2(217, 124), RBMDesktop.GRAY, false, RBMDesktop.SIZE_SMALL, "SkillsTabHint")
	_bulk_row = HBoxContainer.new()
	_bulk_row.name = "SkillsBulkRow"
	_bulk_row.position = Vector2(803, 113)
	_bulk_row.add_theme_constant_override("separation", 12)
	_sheet.add_child(_bulk_row)

	var tab_scroll := ScrollContainer.new()
	tab_scroll.name = "SelectedCharacterTabScroll"
	tab_scroll.position = TAB_AREA.position
	tab_scroll.size = TAB_AREA.size
	tab_scroll.gui_input.connect(_on_tab_scroll_gui_input.bind(tab_scroll))
	tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	RBMDesktop.style_scrollbar(tab_scroll.get_v_scroll_bar())
	_sheet.add_child(tab_scroll)
	_tab_scroll = tab_scroll
	_tab_content = VBoxContainer.new()
	_tab_content.name = "SelectedCharacterTabContent"
	_tab_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_content.add_theme_constant_override("separation", 4)
	tab_scroll.add_child(_tab_content)

	var close := Button.new()
	close.name = "StatusEditCloseButton"
	close.text = tr("やめる")
	RBMDesktop.style_button(close, "sub")
	close.position = Vector2(23, 541)
	close.size = Vector2(157, 46)
	close.pressed.connect(cancel_status_sheet)
	_sheet.add_child(close)
	var confirm := Button.new()
	confirm.name = "StatusEditConfirmButton"
	confirm.text = tr("決定")
	RBMDesktop.style_button(confirm, "main")
	confirm.position = Vector2(983, 539)
	confirm.size = Vector2(237, 50)
	confirm.pressed.connect(close_status_sheet)
	_sheet.add_child(confirm)
	RBMDesktopControls.mark(_sheet_layer)

func _tab_button(text: String, node_name: String, tab: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.toggle_mode = true
	RBMDesktop.style_seg(b, RBMDesktop.BLUE, RBMDesktop.SIZE, 12.0)
	b.custom_minimum_size = Vector2(178, 40)
	b.pressed.connect(_on_tab_selected.bind(tab))
	_tab_row.add_child(b)
	return b

func _sheet_label(parent: Node, text: String, at: Vector2, color: Color, bold: bool, font_px: int, node_name: String = "") -> Label:
	var l := Label.new()
	if node_name != "":
		l.name = node_name
	l.text = text
	RBMDesktop.style_label(l, color, bold, false, font_px)
	l.position = at
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

## タブ領域のホイールをTAB_SCROLL_WHEEL_STEP_PXずつ動かす。端に着いて動かない時は受け取らない。
func _on_tab_scroll_gui_input(event: InputEvent, tab_scroll: ScrollContainer) -> void:
	var wheel := event as InputEventMouseButton
	if wheel == null or not wheel.pressed:
		return
	var direction := 0.0
	if wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		direction = 1.0
	elif wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
		direction = -1.0
	else:
		return
	var factor := wheel.factor if wheel.factor > 0.0 else 1.0
	var bar := tab_scroll.get_v_scroll_bar()
	var before := tab_scroll.scroll_vertical
	tab_scroll.scroll_vertical = int(clamp(before + direction * TAB_SCROLL_WHEEL_STEP_PX * factor, 0.0, max(0.0, bar.max_value - bar.page)))
	if tab_scroll.scroll_vertical != before:
		tab_scroll.accept_event()

## 「ステータス編集」: 見ているキャラクター（編成に入っている人）の強さ・使える技を開く。
## 開いた時の値を覚えておき、「やめる」（Esc）で戻す。値は変えた瞬間に draft へ入る（説明の行もすぐ合わせる）。
func open_status_sheet() -> void:
	if not draft.party_character_ids.has(_selected_character_id):
		return
	if not _status_sheet_open:
		_snapshot_overrides = draft.ally_overrides.duplicate(true)
		_snapshot_allowed = draft.ally_allowed_skill_ids.duplicate(true)
		_all_selected = false
	_status_sheet_open = true
	_move_armed = false
	refresh()

## 「決定」: 今の値のまま閉じる。
func close_status_sheet() -> void:
	_status_sheet_open = false
	_snapshot_overrides.clear()
	_snapshot_allowed.clear()
	refresh()

## 「やめる」: 開いた時の値へ戻して閉じる。
func cancel_status_sheet() -> void:
	if _status_sheet_open:
		draft.ally_overrides.clear()
		draft.ally_overrides.merge(_snapshot_overrides.duplicate(true))
		draft.ally_allowed_skill_ids.clear()
		draft.ally_allowed_skill_ids.merge(_snapshot_allowed.duplicate(true))
	close_status_sheet()

func is_status_sheet_open() -> bool:
	return _sheet_layer.visible

# ---------------------------------------------------------------------------
# パーティ追加/削除（既存API）
# ---------------------------------------------------------------------------

## 既存プログラム的API（テスト/呼び出し元向け）——「編成に入れる」「編成から外す」も同じ経路。
## add_party_character()/remove_party_character() 自体の重複禁止・上限判定は無改修。
func toggle_character(character_id: String) -> void:
	if draft.party_character_ids.has(character_id):
		draft.remove_party_character(character_id)
	else:
		draft.add_party_character(character_id)
	_move_armed = false
	refresh()
	main.on_party_changed()

## 人物の札の「編成に入れる」（見ているキャラクターを入れる）。4人そろっていれば何もしない。
func _on_add_pressed() -> void:
	if draft.party_character_ids.has(_selected_character_id) or draft.party_character_ids.size() >= RBMDefinitionLoader.MAX_PARTY_SIZE:
		return
	toggle_character(_selected_character_id)

func _on_remove_pressed(character_id: String) -> void:
	toggle_character(character_id)

# ---------------------------------------------------------------------------
# 並んだ位置を押す（2026-12-10）: 空きに入れる・選んだ人を移す
# ---------------------------------------------------------------------------

## 並んだ人を押した。選んでいる編成の人を移す状態なら入れ替え、そうでなければその人を選ぶ（次に押した位置へ移せる）。
## 選んでいる人をもう一度押すと、移す状態を切り替える。
func _on_formation_slot_pressed(index: int) -> void:
	if index < 0 or index >= draft.party_character_ids.size():
		return
	var id: String = draft.party_character_ids[index]
	if id == _selected_character_id:
		_move_armed = not _move_armed
		refresh()
		return
	if _move_armed and draft.party_character_ids.has(_selected_character_id):
		draft.swap_party_characters(_selected_character_id, id)
		_move_armed = false
		refresh()
		main.on_party_changed()
		return
	_move_armed = true
	select_character(id)

## 「空き」を押した。選んでいる人が編成に入っていなければ入れる（4人そろっていれば何もしない）。
## 編成の人なら最後へ移す（編成は前から詰めて並ぶので、空きの位置＝最後）。
func _on_empty_slot_pressed(_index: int) -> void:
	var id := _selected_character_id
	if not draft.party_character_ids.has(id):
		if draft.party_character_ids.size() >= RBMDefinitionLoader.MAX_PARTY_SIZE or not draft.add_party_character(id):
			return
	else:
		draft.move_party_character_to_end(id)
	_move_armed = false
	refresh()
	main.on_party_changed()

## 仲間の札を押した。編成の人なら、次に押した位置へ移せる。
func _on_bench_pressed(character_id: String) -> void:
	# 2026-12-21（試作の 13b「押すと空きに入ります」）: 控えの人は、空きがあれば押した時に入る。
	if not draft.party_character_ids.has(character_id) and draft.party_character_ids.size() < RBMDefinitionLoader.MAX_PARTY_SIZE:
		if draft.add_party_character(character_id):
			_selected_character_id = character_id
			_move_armed = false
			refresh()
			main.on_party_changed()
			return
	var armed := draft.party_character_ids.has(character_id)
	if character_id != _selected_character_id:
		_move_armed = armed
		select_character(character_id)
	elif _move_armed != armed:
		_move_armed = armed
		refresh()

func is_move_armed() -> bool:
	return _move_armed

# ---------------------------------------------------------------------------
# キャラクターを選ぶ（仲間の札・並んだキャラクター）
# ---------------------------------------------------------------------------

func select_character(character_id: String) -> void:
	if _selected_character_id == character_id:
		return
	_selected_character_id = character_id
	refresh()

func selected_character_id() -> String:
	return _selected_character_id

func _on_reset_all_overrides_pressed() -> void:
	draft.reset_all_ally_overrides()
	refresh()

func _on_tab_selected(tab: String) -> void:
	_selected_tab = tab
	refresh()

# ---------------------------------------------------------------------------
# refresh — 編成の画面とステータス編集
# ---------------------------------------------------------------------------

func refresh() -> void:
	if not K.IDS.has(_selected_character_id):
		_selected_character_id = draft.party_character_ids[0] if not draft.party_character_ids.is_empty() else str(K.IDS[0])
	# 編成から外れた人のステータス編集は閉じる（移す状態もやめる）。
	if not draft.party_character_ids.has(_selected_character_id):
		_move_armed = false
		_status_sheet_open = false
	var refocus := RBMDesktop.keep_focus(self)
	_rebuild_canvas()
	_refresh_selected_settings()
	refocus.call()

func _area() -> Vector2:
	return _canvas.size if _canvas.size.x > 1.0 and _canvas.size.y > 1.0 else FALLBACK_AREA

# ---------------------------------------------------------------------------
# 2026-12-21（パソコンとカセットの世界、試作の 13・13b）: 上に「攻略パーティ」の紙（4人のカード：絵・名前・属性・役割・能力）、
# 左下に「控え」（入っていない人）、右下に選んだ人の札（ステータス編集・編成から外す／編成に入れる・全員を標準に戻す）。
# 押した時の動き（選ぶ・移す・空きに入れる）は 2026-12-10 からのまま。控えの人は押すと空きに入る（空きがあれば）。
# ---------------------------------------------------------------------------

## 仲間ごとの絵の地の色（試作の PBG）。
const PORTRAIT_BG := {"hero": Color("f2c9b8"), "butler": Color("c3d8ee"), "healer": Color("f0e2a8"), "samurai": Color("cfe4bd"), "tank": Color("d8ccd8")}
const ROLE_INK := Color("c23b2e")
const LINK_BLUE := Color("2f5d8a")

func _rebuild_canvas() -> void:
	if _canvas == null or draft == null:
		return
	# queue_free()だけだと同じフレームで同じ名前の新しい部品が自動で改名されるため、先にツリーから外す。
	for child in _canvas.get_children():
		_canvas.remove_child(child)
		child.queue_free()
	_add_button = null
	_status_button = null
	var area := _area()
	var party_h := 352.0
	var bottom_y := party_h + 16.0
	var bottom_h := maxf(136.0, area.y - bottom_y)
	_build_stage(Rect2(0, 0, area.x, party_h))
	var bench_ids := _bench_ids()
	var bench_w := 264.0 if bench_ids.size() <= 1 else 32.0 + bench_ids.size() * 144.0 - 12.0
	bench_w = minf(bench_w, area.x - 240.0)
	_build_bench(Rect2(0, bottom_y, bench_w, bottom_h), bench_ids)
	_build_character_sheet(Rect2(bench_w + 16.0, bottom_y, area.x - bench_w - 16.0, bottom_h))

## 控えの人（編成に入っていない人、並びは IDS の順）。
func _bench_ids() -> Array[String]:
	var out: Array[String] = []
	for id in K.IDS:
		if not draft.party_character_ids.has(str(id)):
			out.append(str(id))
	return out

## 紙（試作の pp）を置く。見出しの帯の色 bar、見出し title。
func _paper(parent: Control, rect: Rect2, title: String, bar: Color, node_name: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = node_name
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", RBMDesktop.paper_box(0.0))
	parent.add_child(p)
	if title != "":
		var accent := ColorRect.new()
		accent.color = bar
		accent.position = rect.position + Vector2(0, 14)
		accent.size = Vector2(8, 28)
		accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(accent)
		_t(parent, title, Rect2(rect.position + Vector2(24, 12), Vector2(rect.size.x * 0.5, 32)), RBMDesktop.SIZE, RBMDesktop.INK, true)
	return p

## 字（ドットの字の大きさだけ使う）。
func _t(parent: Node, text: String, rect: Rect2, px: int, color: Color, bold: bool = false, node_name: String = "") -> Label:
	var l := Label.new()
	if node_name != "":
		l.name = node_name
	l.clip_text = true
	l.position = rect.position
	l.size = rect.size
	# 字は大きさを決めた後に入れる（先に入れると、既定の字体の文字の幅まで枠が広がったまま固まる）
	l.text = text
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", RBMDesktop.font_at(px, bold))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

## ドットの数（右寄せ）。
func _dots(parent: Node, text: String, right_x: float, y: float, color: Color, node_name: String = "") -> Label:
	var l := Label.new()
	if node_name != "":
		l.name = node_name
	l.text = text
	l.add_theme_font_override("font", RBMDesktop.dot_font())
	l.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.position = Vector2(right_x - 120, y)
	l.size = Vector2(120, 20)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

## 仲間の絵の四角（地の色・床の細かな点・影・仲間の絵）。
func _portrait(parent: Control, id: String, rect: Rect2, node_name: String = "") -> Control:
	var box := PortraitBox.new()
	box.color = PORTRAIT_BG.get(id, Color("d8ccd8"))
	box.position = rect.position
	box.size = rect.size
	box.clip_contents = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	K.sprite(box, id, Rect2(0, 4, rect.size.x, rect.size.y - 8), false, node_name)
	return box

class PortraitBox:
	extends Control
	var color := Color("d8ccd8")
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), color)
		var floor_top := size.y * 0.77
		var y := floor_top
		var row := 0
		while y < size.y:
			var x := float(row % 2) * 2.0
			while x < size.x:
				draw_rect(Rect2(x, y, 2, 2), Color(1, 1, 1, 0.55))
				x += 4.0
			y += 2.0
			row += 1

## 属性の印（試作の A）。
class ElementMark:
	extends Control
	var element := "無"
	func _init() -> void:
		custom_minimum_size = Vector2(22, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		RBMDesktop.element_icon(self, element, 1, 1)

func _element_label(id: String) -> String:
	var attr := str(draft.effective_character_def(id).get("attribute", "NEUTRAL"))
	return str(RBMDefinitionLoader.ATTRIBUTE_LABELS.get(attr, "無"))

func _element_mark(parent: Control, id: String, at: Vector2) -> ElementMark:
	var m := ElementMark.new()
	m.element = _element_label(id)
	m.position = at
	m.size = Vector2(22, 22)
	m.tooltip_text = tr(m.element)
	parent.add_child(m)
	# 属性の文字も残す（読み上げ・色だけに頼らない）。字は見せない。
	var hidden := Label.new()
	hidden.name = "AttributeText"
	hidden.text = tr(m.element)
	hidden.visible = false
	m.add_child(hidden)
	return m

## 上の紙: 4つの枠（入っている人はカード、空いている所は点線の「空き」）。
func _build_stage(rect: Rect2) -> void:
	var stage := Control.new()
	stage.name = "PartyFormationStage"
	stage.position = rect.position
	stage.size = rect.size
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(stage)
	_paper(stage, Rect2(Vector2.ZERO, rect.size), tr("攻略パーティ"), RBMDesktop.BLUE, "PartyPaper")
	var title := stage.get_child(stage.get_child_count() - 1) as Label
	title.name = "PartyStageTitle"
	var hint_x := 24.0 + RBMDesktop.font_bold().get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x + 24.0
	var hint_text := tr("移したい位置を押してください") if _move_armed else tr("挑戦する人はここで決めた仲間で戦います")
	var hint := _t(stage, hint_text, Rect2(hint_x, 14, rect.size.x - hint_x - 150, 28), RBMDesktop.SIZE_SMALL, RBMDesktop.BLUE if _move_armed else RBMDesktop.GRAY, false, "PartyMoveHint" if _move_armed else "PartyStageHint")
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_count_label = _t(stage, tr("%d / %d人") % [draft.party_character_ids.size(), RBMDefinitionLoader.MAX_PARTY_SIZE], Rect2(rect.size.x - 150, 12, 126, 32), RBMDesktop.SIZE, RBMDesktop.BLUE, true, "PartyCountLabel")
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var gap := 12.0
	var card_w := floorf((rect.size.x - 40.0 - gap * 3.0) / 4.0)
	var card_h := rect.size.y - 52.0 - 14.0
	var can_add := not draft.party_character_ids.has(_selected_character_id)
	for i in RBMDefinitionLoader.MAX_PARTY_SIZE:
		var cr := Rect2(20.0 + i * (card_w + gap), 52.0, card_w, card_h)
		if i < draft.party_character_ids.size():
			_build_party_card(stage, i, str(draft.party_character_ids[i]), cr)
		else:
			_build_empty_slot(stage, i, cr, can_add)

## 編成の人のカード（試作の pcard）。押すと選ぶ・移す（_on_formation_slot_pressed）。
func _build_party_card(stage: Control, i: int, id: String, r: Rect2) -> void:
	var focused := id == _selected_character_id
	var def := draft.effective_character_def(id)
	var hit := Button.new()
	hit.name = "FormationSlot_%d" % i
	hit.position = r.position
	hit.size = r.size
	hit.focus_mode = Control.FOCUS_ALL
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var face := RBMDesktop.card_box(Color("fffaf0"), RBMDesktop.PAPER_LINE, 0.0)
	hit.add_theme_stylebox_override("normal", face)
	hit.add_theme_stylebox_override("pressed", face)
	hit.add_theme_stylebox_override("hover", RBMDesktop.card_box(Color.WHITE, RBMDesktop.BLUE.lightened(0.3), 0.0))
	hit.add_theme_stylebox_override("hover_pressed", RBMDesktop.card_box(Color.WHITE, RBMDesktop.BLUE.lightened(0.3), 0.0))
	hit.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	hit.pressed.connect(_on_formation_slot_pressed.bind(i))
	RBMMenuUi.accessible_name(hit, K.name_of(id))
	stage.add_child(hit)
	# 選んでいる人は青い太い縁（移す状態の時ははっきり、選んでいるだけの時も見える）
	if focused:
		var frame := Panel.new()
		frame.name = "FormationSlotFrame_%d" % i
		var fb := StyleBoxFlat.new()
		fb.draw_center = false
		fb.border_color = RBMDesktop.BLUE
		fb.set_border_width_all(6)
		fb.set_corner_radius_all(4)
		frame.add_theme_stylebox_override("panel", fb)
		frame.position = r.position - Vector2(6, 6)
		frame.size = r.size + Vector2(12, 12)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(frame)
		if not _move_armed:
			frame.modulate.a = 0.75
	hit.self_modulate = Color(1, 1, 1, 1.0 if (focused and _move_armed) else (0.999 if focused else 1.0))
	var inner := r.size.x - 12.0
	_portrait(hit, id, Rect2(6, 6, inner, 148), "FormationSprite_%d" % i)
	if draft.is_ally_customized(id):
		_custom_badge(hit, id, Vector2(10, 10))
	_t(hit, K.name_of(id), Rect2(10, 158, inner - 34, 32), RBMDesktop.SIZE, RBMDesktop.INK, true, "FormationName_%d" % i)
	_element_mark(hit, id, Vector2(r.size.x - 32, 164))
	_t(hit, K.role_text(id), Rect2(10, 188, inner, 26), RBMDesktop.SIZE_SMALL, ROLE_INK, false, "FormationRole_%d" % i)
	var keys := ["hp", "atk", "spd"]
	for k in keys.size():
		var y := 214.0 + k * 22.0
		if y + 20.0 > r.size.y:
			break
		_t(hit, str(K.STAT_LABEL[keys[k]]), Rect2(10, y, 60, 22), RBMDesktop.SIZE_SMALL, RBMDesktop.GRAY)
		_dots(hit, str(int(def.get(keys[k], 0))), r.size.x - 12, y + 1, RBMDesktop.INK, "PartyCardStat_%s_%s" % [id, keys[k]])
	for c in hit.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

## 空き（点線の枠・丸い＋・「空き」）。控えの人を選んでいる時は「＋ 押して入れる」。押すと選んでいる人が入る（移る）。
func _build_empty_slot(stage: Control, i: int, r: Rect2, can_add: bool) -> void:
	var empty := DashedSlot.new()
	empty.name = "EmptySlot_%d" % i
	empty.position = r.position
	empty.size = r.size
	empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(empty)
	_t(empty, tr("空き"), Rect2(0, r.size.y * 0.5 + 8, r.size.x, 30), RBMDesktop.SIZE, RBMDesktop.GRAY, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub_text := tr("＋ 押して入れる") if can_add else tr("押すと控えから\n入れられます")
	var sub := _t(empty, sub_text, Rect2(4, r.size.y * 0.5 + 40, r.size.x - 8, 52), RBMDesktop.SIZE_SMALL, RBMDesktop.BLUE if can_add else RBMDesktop.GRAY, false, "EmptySlotAddHint_%d" % i if can_add else "EmptySlotHint_%d" % i)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	sub.clip_text = false
	var press := Button.new()
	press.name = "EmptySlotButton_%d" % i
	press.position = r.position
	press.size = r.size
	press.focus_mode = Control.FOCUS_ALL
	press.flat = true
	for state in ["normal", "pressed"]:
		press.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(RBMDesktop.BLUE, 0.08)
	press.add_theme_stylebox_override("hover", hover)
	press.add_theme_stylebox_override("hover_pressed", hover)
	press.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	press.pressed.connect(_on_empty_slot_pressed.bind(i))
	RBMMenuUi.accessible_name(press, tr("空き"))
	stage.add_child(press)

class DashedSlot:
	extends Control
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.98, 0.94, 0.45))
		var c := RBMDesktop.GRAY
		var x := 0.0
		while x < size.x:
			draw_rect(Rect2(x, 0, 6, 2), c)
			draw_rect(Rect2(x, size.y - 2, 6, 2), c)
			x += 12.0
		var y := 0.0
		while y < size.y:
			draw_rect(Rect2(0, y, 2, 6), c)
			draw_rect(Rect2(size.x - 2, y, 2, 6), c)
			y += 12.0
		var center := Vector2(size.x * 0.5, size.y * 0.5 - 28)
		draw_circle(center, 28, Color("fffaf0"))
		draw_arc(center, 28, 0, TAU, 48, c, 2)
		draw_rect(Rect2(center.x - 8, center.y - 2, 16, 4), c)
		draw_rect(Rect2(center.x - 2, center.y - 8, 4, 16), c)

func _custom_badge(parent: Control, id: String, at: Vector2) -> void:
	var custom := Label.new()
	custom.name = "CustomBadgeLabel_%s" % id
	custom.text = "CUSTOM"
	custom.position = at
	custom.add_theme_font_override("font", RBMDesktop.dot_font())
	custom.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE)
	custom.add_theme_color_override("font_color", Color("fff3dc"))
	var bg := StyleBoxFlat.new()
	bg.bg_color = RBMDesktop.INK
	bg.content_margin_left = 4
	bg.content_margin_right = 4
	custom.add_theme_stylebox_override("normal", bg)
	custom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(custom)

## 控え（試作の 13: 1人なら大きな札に「入れる」、2人以上なら小さな札を並べる 13b）。
## 札を押すとその人を選ぶ。空きがあればそのまま編成に入る（「押すと空きに入ります」）。
func _build_bench(rect: Rect2, ids: Array[String]) -> void:
	var bench := Control.new()
	bench.name = "PartyBench"
	bench.position = rect.position
	bench.size = rect.size
	bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(bench)
	_paper(bench, Rect2(Vector2.ZERO, rect.size), tr("控え"), RBMDesktop.GRAY, "BenchPaper")
	if ids.is_empty():
		return
	var room := draft.party_character_ids.size() < RBMDefinitionLoader.MAX_PARTY_SIZE
	if ids.size() == 1:
		var id := ids[0]
		var tile := _bench_button(bench, id, Rect2(16, 50, rect.size.x - 32, rect.size.y - 62))
		_portrait(tile, id, Rect2(0, 0, 96, tile.size.y), "Sprite")
		var nx := 102.0
		var name_w := tile.size.x - nx - 4.0
		var name_px := RBMDesktop.SIZE if RBMDesktop.font_bold().get_string_size(K.name_of(id), HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x <= name_w else RBMDesktop.SIZE_SMALL
		_t(tile, K.name_of(id), Rect2(nx, 6, name_w, 30), name_px, RBMDesktop.INK, true, "Name")
		_element_mark(tile, id, Vector2(nx, 40))
		# 「魔法攻撃役」（100px）が「魔法攻…」と切れないだけの幅を取る（2026-12-26）
		_t(tile, K.role_text(id), Rect2(nx + 24, 38, tile.size.x - nx - 26, 26), RBMDesktop.SIZE_SMALL, ROLE_INK, false, "Role")
		for c in tile.find_children("*", "Control", true, false):
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var put := Button.new()
		put.name = "BenchPutButton_%s" % id
		put.text = tr("入れる")
		put.position = rect.position * 0.0 + Vector2(16 + nx, rect.size.y - 12 - 30)
		put.size = Vector2(tile.size.x - nx, 30)
		RBMDesktop.style_button(put, "sub", RBMDesktop.SIZE_SMALL, 8.0)
		put.pressed.connect(_on_bench_put_pressed.bind(id))
		bench.add_child(put)
		return
	# 見出しの長さは言語で違う（英語の Bench は「控え」より長く、説明とくっついていた。2026-12-25）
	var note_x := maxf(84.0, 24.0 + RBMDesktop.font_bold().get_string_size(tr("控え"), HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x + 12.0)
	_t(bench, tr("押すと空きに入ります") if room else tr("押すと選べます"), Rect2(note_x, 14, rect.size.x - note_x - 12.0, 28), RBMDesktop.SIZE_SMALL, RBMDesktop.GRAY, false, "BenchNote")
	# 試作 13b: 絵・名前・属性だけの札。4枚までは幅 132、5枚（まだ1人も入れていない時）は全部が見える幅に縮め、属性は絵の角に置く。
	# 役割は札を選ぶと右の欄に出る（札では吹き出しに）
	var few := ids.size() <= 4
	var left := 16.0 if few else 12.0
	var gap := 12.0 if few else 5.0
	var widths := _bench_widths(ids, rect.size.x - left * 2.0 - gap * (ids.size() - 1))
	var x := left
	for i in ids.size():
		var id := ids[i]
		var w := widths[i]
		var tile := _bench_button(bench, id, Rect2(x, 52, w, rect.size.y - 64))
		x += w + gap
		tile.tooltip_text = "%s  %s" % [K.name_of(id), K.role_text(id)]
		_portrait(tile, id, Rect2(6, 6, w - 12, 66), "Sprite")
		# 名前の右に属性を置けない長さなら、属性は絵の角へ
		var beside := few and RBMDesktop.font_small().get_string_size(K.name_of(id), HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x <= 96.0
		_t(tile, K.name_of(id), Rect2(8, 76, 100, 26) if beside else Rect2(6 if few else 2, 76, w - (8 if few else 2), 26), RBMDesktop.SIZE_SMALL, RBMDesktop.INK, false, "Name")
		_element_mark(tile, id, Vector2(104, 78) if beside else Vector2(w - 30, 8))
		for c in tile.find_children("*", "Control", true, false):
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

## 控えの札の幅。同じ幅が基本で、名前が入らない札（「ハンマー使い」など）だけ広げ、残りで分ける
func _bench_widths(ids: Array[String], room: float) -> PackedFloat32Array:
	var even := minf(132.0, floorf(room / ids.size()))
	var widths := PackedFloat32Array()
	var wide := 0.0
	var narrow := 0
	for id in ids:
		var need := ceilf(RBMDesktop.font_small().get_string_size(K.name_of(id), HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x) + 6.0
		widths.append(need if need > even else 0.0)
		wide += widths[-1]
		narrow += 0 if need > even else 1
	for i in widths.size():
		if widths[i] == 0.0:
			widths[i] = minf(even, floorf((room - wide) / narrow))
	return widths

## 控えの札（押すとその人を選ぶ。空きがあれば入る）。名前は今までと同じ SelectCharacterButton_<id>。
func _bench_button(parent: Control, id: String, r: Rect2) -> Button:
	var b := Button.new()
	b.name = "SelectCharacterButton_%s" % id
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var focused := id == _selected_character_id
	var edge := RBMDesktop.BLUE if focused else RBMDesktop.PAPER_LINE
	b.add_theme_stylebox_override("normal", RBMDesktop.card_box(Color("fffaf0"), edge, 0.0))
	b.add_theme_stylebox_override("pressed", RBMDesktop.card_box(Color("fffaf0"), edge, 0.0))
	b.add_theme_stylebox_override("hover", RBMDesktop.card_box(Color.WHITE, RBMDesktop.BLUE.lightened(0.3), 0.0))
	b.add_theme_stylebox_override("hover_pressed", RBMDesktop.card_box(Color.WHITE, RBMDesktop.BLUE.lightened(0.3), 0.0))
	b.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	b.pressed.connect(_on_bench_pressed.bind(id))
	RBMMenuUi.accessible_name(b, K.name_of(id))
	parent.add_child(b)
	if draft.is_ally_customized(id):
		_custom_badge(b, id, Vector2(8, 8))
	return b

## 控えの「入れる」: 空きがあれば入れる。4人そろっていれば、選んでいる編成の人と入れ替える（同じ位置に入る）。
func _on_bench_put_pressed(id: String) -> void:
	if draft.party_character_ids.has(id):
		return
	if draft.party_character_ids.size() < RBMDefinitionLoader.MAX_PARTY_SIZE:
		draft.add_party_character(id)
	else:
		var out_id := _selected_character_id if draft.party_character_ids.has(_selected_character_id) else str(draft.party_character_ids[draft.party_character_ids.size() - 1])
		var index := draft.party_character_ids.find(out_id)
		draft.remove_party_character(out_id)
		if not draft.add_party_character(id):
			draft.add_party_character(out_id)
		else:
			# 外した人の位置へ（前の人と順に入れ替えて移す）
			var pos := draft.party_character_ids.size() - 1
			while pos > index:
				draft.swap_party_characters(id, str(draft.party_character_ids[pos - 1]))
				pos -= 1
	_selected_character_id = id
	_move_armed = false
	refresh()
	main.on_party_changed()

## 選んだ人の札（試作の pinfo）: 名前・属性・役割、ステータス編集・編成から外す（入っていない人は 編成に入れる）、全員を標準に戻す。
func _build_character_sheet(rect: Rect2) -> void:
	var id := _selected_character_id
	var p := Control.new()
	p.name = "CharacterSheet"
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(p)
	_paper(p, Rect2(Vector2.ZERO, rect.size), "", Color(0, 0, 0, 0), "CharacterSheetPaper")
	var name_w := RBMDesktop.font_bold().get_string_size(K.name_of(id), HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x
	var narrow := rect.size.x < 400.0
	var role_w := RBMDesktop.font_at(RBMDesktop.SIZE_SMALL, false).get_string_size(K.role_text(id), HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x
	# 狭い欄で「魔法攻撃役」まで入らない時は、左と間をつめる（2026-12-25）
	var tight := narrow and 20.0 + name_w + 12.0 + 30.0 + role_w > rect.size.x - 10.0
	var left := 12.0 if tight else 20.0
	_t(p, K.name_of(id), Rect2(left, 12, minf(name_w + 4, rect.size.x - left * 2.0), 32), RBMDesktop.SIZE, RBMDesktop.INK, true, "SheetName")
	var x := left + name_w + (6.0 if tight else 12.0)
	_element_mark(p, id, Vector2(x, 17))
	x += 26.0 if tight else 30.0
	_t(p, K.role_text(id), Rect2(x, 14, rect.size.x - x - (6.0 if tight else 10.0), 30), RBMDesktop.SIZE_SMALL, ROLE_INK, false, "SheetRole")
	var joined := draft.party_character_ids.has(id)
	var bw := (rect.size.x - 40.0 - 16.0) * 0.5 if not narrow else rect.size.x - 32.0
	var by := 58.0
	var main_button: Button
	if joined:
		_status_button = Button.new()
		_status_button.name = "StatusEditButton"
		_status_button.text = tr("ステータス編集")
		_status_button.icon = RBMDesktop.icon_texture("pen", RBMDesktop.INK, Color("e2a52c"), Color("e8c79a"))
		RBMDesktop.icon_beside_text(_status_button)
		RBMDesktop.style_button(_status_button, "main", RBMDesktop.SIZE if not narrow else RBMDesktop.SIZE_SMALL)
		_status_button.pressed.connect(open_status_sheet)
		main_button = Button.new()
		main_button.name = "RemoveCharacterButton_%s" % id
		main_button.text = tr("編成から外す")
		RBMDesktop.style_button(main_button, "sub", RBMDesktop.SIZE if not narrow else RBMDesktop.SIZE_SMALL)
		main_button.pressed.connect(_on_remove_pressed.bind(id))
	else:
		var full := draft.party_character_ids.size() >= RBMDefinitionLoader.MAX_PARTY_SIZE
		main_button = Button.new()
		main_button.name = "AddCharacterButton"
		main_button.text = tr("4人そろっています") if full else tr("編成に入れる")
		main_button.disabled = full
		RBMDesktop.style_button(main_button, "main", RBMDesktop.SIZE if not narrow else RBMDesktop.SIZE_SMALL)
		main_button.pressed.connect(_on_add_pressed)
		_add_button = main_button
		_status_button = Button.new()
		_status_button.name = "StatusEditButton"
		_status_button.text = tr("ステータス編集")
		_status_button.disabled = true
		_status_button.tooltip_text = tr("編成に入れると、ステータスを編集できます")
		RBMDesktop.style_button(_status_button, "sub", RBMDesktop.SIZE if not narrow else RBMDesktop.SIZE_SMALL)
	var first: Button = _status_button if joined else main_button
	var second: Button = main_button if joined else _status_button
	first.position = Vector2(20 if not narrow else 16, by)
	first.size = Vector2(bw, 40 if not narrow else 36)
	p.add_child(first)
	second.position = Vector2(20 + bw + 16, by) if not narrow else Vector2(16, by + 44)
	second.size = Vector2(bw, 40 if not narrow else 36)
	p.add_child(second)
	if not narrow:
		_reset_all_button = Button.new()
		_reset_all_button.name = "ResetAllAllyOverridesButton"
		_reset_all_button.text = tr("全員を標準に戻す")
		_reset_all_button.flat = true
		_reset_all_button.position = Vector2(16, by + 52)
		_reset_all_button.size = Vector2(0, 30)
		_reset_all_button.add_theme_font_override("font", RBMDesktop.font_small())
		_reset_all_button.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
		for key in ["font_color", "font_pressed_color", "font_focus_color"]:
			_reset_all_button.add_theme_color_override(key, LINK_BLUE)
		_reset_all_button.add_theme_color_override("font_hover_color", RBMDesktop.BLUE.lightened(0.2))
		_reset_all_button.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		_reset_all_button.pressed.connect(_on_reset_all_overrides_pressed)
		p.add_child(_reset_all_button)
		var underline := ColorRect.new()
		underline.color = LINK_BLUE
		underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_reset_all_button.add_child(underline)
		_reset_all_button.resized.connect(func():
			underline.position = Vector2(4, _reset_all_button.size.y - 4)
			underline.size = Vector2(maxf(0.0, _reset_all_button.size.x - 8), 2))
	else:
		_reset_all_button = null

# ---------------------------------------------------------------------------
# ステータス編集の中身（§12〜§17。タブ・使用可能スキル・性能調整の作りは以前のまま）
# ---------------------------------------------------------------------------

func _refresh_selected_settings() -> void:
	var has_selection := draft.party_character_ids.has(_selected_character_id)
	_sheet_layer.visible = _status_sheet_open and has_selection
	_selected_empty_label.visible = not has_selection
	_all_selected = _all_selected and _can_edit_all()
	_tab_row.visible = has_selection and not _all_selected
	_all_hint.visible = has_selection and _all_selected
	_reset_character_button.visible = has_selection
	for child in _tab_content.get_children():
		_tab_content.remove_child(child)
		child.queue_free()
	for child in _bulk_row.get_children():
		_bulk_row.remove_child(child)
		child.queue_free()
	if not _sheet_layer.visible:
		_skills_hint.visible = false
		return
	_rebuild_members()
	var master := draft.master_character_def(_selected_character_id)
	_reset_character_button.name = "ResetAllyStatsButton_%s" % ("all" if _all_selected else _selected_character_id)
	_reset_character_button.text = tr("全員を標準値へ") if _all_selected else tr("標準値へ戻す")
	_skills_tab_button.set_pressed_no_signal(_selected_tab == TAB_SKILLS)
	_skill_power_tab_button.set_pressed_no_signal(_selected_tab == TAB_SKILL_POWER)
	_performance_tab_button.set_pressed_no_signal(_selected_tab == TAB_PERFORMANCE)
	var skills_tab := _selected_tab == TAB_SKILLS and not _all_selected
	_skills_hint.visible = skills_tab
	var area := SKILL_TAB_AREA if skills_tab else TAB_AREA
	_tab_scroll.position = area.position
	_tab_scroll.size = area.size
	if _all_selected:
		_build_all_stats()
	elif skills_tab:
		_build_skills_tab(_selected_character_id, master)
	elif _selected_tab == TAB_SKILL_POWER:
		_build_skill_power_tab(_selected_character_id)
	else:
		_build_performance_tab(_selected_character_id)
	RBMDesktopControls.mark(_sheet_layer)

## 2人以上いる時だけ、左の一番上に「全員」を出す。
func _can_edit_all() -> bool:
	return draft.party_character_ids.size() >= 2

## 左の編成の人（顔・名前・標準／変更あり）。押すとその人を編集する。
func _rebuild_members() -> void:
	for child in _members_box.get_children():
		_members_box.remove_child(child)
		child.queue_free()
	if _can_edit_all():
		_build_all_card()
	for id in draft.party_character_ids:
		var card := MemberCard.new()
		card.name = "StatusEditMember_%s" % id
		card.custom_minimum_size = Vector2(182, MEMBER_CARD_HEIGHT)
		card.selected = id == _selected_character_id and not _all_selected
		card.focus_mode = Control.FOCUS_ALL
		card.pressed.connect(func() -> void:
			_selected_character_id = id
			_all_selected = false
			refresh())
		_members_box.add_child(card)
		var face := RBMBattleUiKit.build_portrait(id, 64, "StatusEditMemberFace_%s" % id)
		face.position = Vector2(8, 9)
		face.size = Vector2(64, 64)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(face)
		var name_label := _sheet_label(card, K.name_of(id), Vector2(82, 11), RBMDesktop.INK, true, RBMDesktop.SIZE, "StatusEditMemberName_%s" % id)
		var two_lines := RBMDesktop.text_size(name_label).x > MEMBER_NAME_WIDTH
		if two_lines:
			# 「ハンマー使い」は1行だと札の外（右の表の上）まで出るので、2行にする
			name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			name_label.add_theme_constant_override("line_spacing", -3)
			name_label.position = Vector2(82, 2)
			name_label.size = Vector2(MEMBER_NAME_WIDTH, 52)
		var status := _sheet_label(card, "", Vector2(82, 55 if two_lines else 46), RBMDesktop.GRAY, false, RBMDesktop.SIZE_SMALL, "StatusEditMemberState_%s" % id)
		_set_member_state(status, id)

## 左の一番上の「全員」（編成の人の小さな顔・「まとめて」）。
func _build_all_card() -> void:
	var card := MemberCard.new()
	card.name = "StatusEditAll"
	card.custom_minimum_size = Vector2(182, MEMBER_CARD_HEIGHT)
	card.selected = _all_selected
	card.focus_mode = Control.FOCUS_ALL
	card.pressed.connect(func() -> void:
		_all_selected = true
		refresh())
	_members_box.add_child(card)
	for i in range(draft.party_character_ids.size()):
		var face := RBMBattleUiKit.build_portrait(draft.party_character_ids[i], 32, "StatusEditAllFace_%d" % i)
		face.position = Vector2(8 + (i % 2) * 33, 8 + floorf(i / 2.0) * 33)
		face.size = Vector2(32, 32)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(face)
	_sheet_label(card, tr("全員"), Vector2(82, 11), RBMDesktop.INK, true, RBMDesktop.SIZE, "StatusEditAllName")
	_sheet_label(card, tr("まとめて"), Vector2(82, 46), RBMDesktop.BLUE, false, RBMDesktop.SIZE_SMALL, "StatusEditAllNote")

## 札（182px）の中で、顔の右の名前に使える幅。
const MEMBER_NAME_WIDTH := 98.0
## 札の高さ（「全員」と4人が「やめる」の上に収まる高さ）。
const MEMBER_CARD_HEIGHT := 82.0

func _set_member_state(label: Label, id: String) -> void:
	var changed := draft.is_ally_customized(id)
	label.text = tr("変更あり") if changed else tr("標準")
	label.add_theme_color_override("font_color", RBMDesktop.RED if changed else RBMDesktop.GRAY)

## 値を変えた時は、左の「標準／変更あり」と各技の「戻す」だけを合わせる（入力欄は作り直さない）。
func _refresh_change_marks(character_id: String) -> void:
	var label := _members_box.find_child("StatusEditMemberState_%s" % character_id, true, false) as Label
	if label != null:
		_set_member_state(label, character_id)
	var skills: Dictionary = (draft.ally_overrides.get(character_id, {}) as Dictionary).get("skills", {})
	for b in _tab_content.find_children("ResetAllySkillButton_%s_*" % character_id, "Button", true, false):
		var changed := skills.has(str((b as Button).get_meta("skill_id", "")))
		(b as Button).modulate.a = 1.0 if changed else 0.0
		(b as Button).mouse_filter = Control.MOUSE_FILTER_STOP if changed else Control.MOUSE_FILTER_IGNORE
		(b as Button).focus_mode = Control.FOCUS_ALL if changed else Control.FOCUS_NONE

class MemberCard:
	extends Button
	var selected := false
	func _init() -> void:
		var empty := StyleBoxEmpty.new()
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(s, empty)
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, RBMDesktop.BLUE if selected else RBMDesktop.PAPER_LINE)
		var inner := r.grow(-3.0 if selected else -2.0)
		var fill := Color("e3edf7") if selected else (Color("fffaf0") if is_hovered() else Color("f8f1e2"))
		draw_rect(inner, fill)

# --- 使える技（試作 15） ---------------------------------------------------

func _build_skills_tab(character_id: String, master: Dictionary) -> void:
	for pair in [[tr("すべてOFF"), "AllOffButton_%s" % character_id, false, 197.0], [tr("すべてON"), "AllOnButton_%s" % character_id, true, 209.0]]:
		var b := Button.new()
		b.text = pair[0]
		b.name = pair[1]
		RBMDesktop.style_button(b, "sub", RBMDesktop.SIZE)
		b.custom_minimum_size = Vector2(pair[3], 40)
		b.pressed.connect(set_all_for_character.bind(character_id, pair[2]))
		_bulk_row.add_child(b)
	var effective := draft.effective_character_def(character_id)
	for skill in master.get("skills", []):
		var skill_id := str(skill.get("id", ""))
		var effective_skill := K.skill_by_id(effective, skill_id)
		if effective_skill.is_empty():
			effective_skill = skill
		var allowed := draft.is_ally_skill_allowed(character_id, skill_id)
		var row := PanelContainer.new()
		row.name = "SkillAllowRow_%s" % skill_id
		var box := StyleBoxFlat.new()
		box.bg_color = Color("fffaf0") if allowed else RBMDesktop.PAPER_CELL
		box.border_color = RBMDesktop.PAPER_LINE
		box.set_border_width_all(2)
		box.content_margin_left = 20
		box.content_margin_right = 24
		box.content_margin_top = 6
		box.content_margin_bottom = 6
		row.add_theme_stylebox_override("panel", box)
		row.custom_minimum_size.y = 54
		_tab_content.add_child(row)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 16)
		row.add_child(line)
		var check := CheckButton.new()
		check.name = "SkillCheck_%s_%s" % [character_id, skill_id]
		check.button_pressed = allowed
		_style_check(check)
		check.toggled.connect(func(pressed: bool) -> void: set_skill_allowed(character_id, skill_id, pressed))
		check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(check)
		var ink := RBMDesktop.INK if allowed else RBMDesktop.GRAY
		var name_label := Label.new()
		name_label.name = "SkillAllowName_%s_%s" % [character_id, skill_id]
		name_label.clip_text = true
		name_label.text = K.skill_name(skill)
		RBMDesktop.style_label(name_label, ink, true)
		name_label.custom_minimum_size.x = 250
		name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(name_label)
		var desc := Label.new()
		desc.name = "SkillAllowDetail_%s_%s" % [character_id, skill_id]
		desc.clip_text = true
		desc.text = K.skill_effect(effective_skill)
		RBMDesktop.style_label(desc, RBMDesktop.GRAY, false, true)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(desc)
		var sp := Label.new()
		sp.name = "SkillAllowSp_%s_%s" % [character_id, skill_id]
		sp.text = K.sp_text(effective_skill)
		RBMDesktop.style_label(sp, ink, false, false, RBMDesktop.SIZE)
		sp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(sp)

static var _check_icons: Array[Texture2D] = []

## チェックの箱（墨の縁・白い中・赤いチェック）。PixelMplus に ✓ が無いので画素で作る。
static func _style_check(check: CheckButton) -> void:
	if _check_icons.is_empty():
		for on in [false, true]:
			var img := Image.create(28, 28, false, Image.FORMAT_RGBA8)
			img.fill(RBMDesktop.INK)
			img.fill_rect(Rect2i(2, 2, 24, 24), Color("fffdf6"))
			if on:
				for p in [[5, 12], [7, 14], [9, 16], [11, 18], [13, 16], [15, 14], [17, 12], [19, 10], [21, 8]]:
					img.fill_rect(Rect2i(p[0], p[1], 3, 3), RBMDesktop.RED)
			_check_icons.append(ImageTexture.create_from_image(img))
	for key in ["unchecked", "unchecked_disabled", "unchecked_mirrored", "unchecked_disabled_mirrored"]:
		check.add_theme_icon_override(key, _check_icons[0])
	for key in ["checked", "checked_disabled", "checked_mirrored", "checked_disabled_mirrored"]:
		check.add_theme_icon_override(key, _check_icons[1])
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		check.add_theme_stylebox_override(s, empty)
	check.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
	check.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

## 既存プログラム的API（テスト/呼び出し元向け）—— チェック・すべてON/OFF もこの経路（変えた瞬間に draft へ入る）。
func set_skill_allowed(character_id: String, skill_id: String, allowed: bool) -> void:
	draft.set_ally_skill_allowed(character_id, skill_id, allowed)
	refresh()

func set_all_for_character(character_id: String, allowed: bool) -> void:
	draft.set_all_ally_skills_allowed(character_id, allowed)
	refresh()

## 「標準値へ戻す」: この人の能力・技の値・使える技を標準へ。
func _on_reset_character_pressed(character_id: String) -> void:
	draft.reset_ally_character_stats(character_id)
	for skill_id in draft.all_master_skill_ids(character_id):
		draft.reset_ally_skill(character_id, str(skill_id))
	draft.set_all_ally_skills_allowed(character_id, true)
	refresh()

# --- 強さ（試作 14） -------------------------------------------------------

func _build_performance_tab(character_id: String) -> void:
	var master := draft.master_character_def(character_id)
	if master.is_empty():
		return
	_build_stat_override_editor(character_id, draft.effective_character_def(character_id))
	_refresh_change_marks(character_id)

# --- 技の強さ --------------------------------------------------------------

func _build_skill_power_tab(character_id: String) -> void:
	var master := draft.master_character_def(character_id)
	if master.is_empty():
		return
	var effective := draft.effective_character_def(character_id)
	_add_top_pad()
	var caption := HBoxContainer.new()
	caption.add_theme_constant_override("separation", 16)
	_tab_content.add_child(caption)
	var title := Label.new()
	title.text = tr("技の強さ")
	RBMDesktop.style_label(title, RBMDesktop.INK, true)
	caption.add_child(title)
	var sub := Label.new()
	sub.text = tr("倍率と、使うのに必要な SP")
	RBMDesktop.style_label(sub, RBMDesktop.GRAY, false, true)
	sub.size_flags_vertical = Control.SIZE_SHRINK_END
	caption.add_child(sub)
	var head := HBoxContainer.new()
	head.name = "SkillTableHeader"
	head.add_theme_constant_override("separation", 0)
	_tab_content.add_child(head)
	var wider := _attr_wider()
	for pair in [[tr("技"), COL_NAME - wider], [tr("属性"), COL_ATTR + wider], [tr("倍率"), COL_MAIN], [tr("ターン"), COL_TURN], [tr("消費SP"), COL_SP]]:
		var h := Label.new()
		h.text = pair[0]
		RBMDesktop.style_label(h, RBMDesktop.GRAY, false, true)
		h.custom_minimum_size.x = pair[1]
		if head.get_child_count() == 0:
			var pad := StyleBoxEmpty.new()
			pad.content_margin_left = 14  # 下の技の名前と左をそろえる（試作 14）
			h.add_theme_stylebox_override("normal", pad)
		head.add_child(h)
	var effective_by_id := {}
	for skill_variant in effective.get("skills", []):
		if skill_variant is Dictionary:
			effective_by_id[str((skill_variant as Dictionary).get("id", ""))] = skill_variant
	var i := 0
	for skill_variant in master.get("skills", []):
		var master_skill: Dictionary = skill_variant
		var skill_id := str(master_skill.get("id", ""))
		_add_skill_performance_card(character_id, master_skill, effective_by_id.get(skill_id, master_skill), i)
		i += 1
	_refresh_change_marks(character_id)

func _attr_wider() -> float:
	return 0.0 if TranslationServer.get_locale().begins_with("ja") else COL_ATTR_WIDER

## 技の1行（試作 14 の表）: 名前・属性・倍率・ターン・消費SP・（変えた時だけ）戻す。下の小さな行に今の値の説明。
func _add_skill_performance_card(character_id: String, skill: Dictionary, effective_skill: Dictionary, index: int = 0) -> void:
	var skill_id := str(skill.get("id", ""))
	var card := PanelContainer.new()
	card.name = "CharacterSkillCard_%s" % skill_id
	var box := StyleBoxFlat.new()
	box.bg_color = RBMDesktop.PAPER_CELL if index % 2 == 0 else Color(0, 0, 0, 0)
	box.content_margin_left = 14
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	card.add_theme_stylebox_override("panel", box)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	_tab_content.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	card.add_child(column)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 0)
	column.add_child(line)
	var name_label := Label.new()
	name_label.name = "SkillNameLabel_%s" % skill_id
	name_label.clip_text = true
	name_label.text = tr(str(skill.get("display_name", skill_id)))
	RBMDesktop.style_label(name_label, RBMDesktop.INK, true)
	name_label.custom_minimum_size.x = COL_NAME - _attr_wider() - 14
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(name_label)
	var attr_cell := HBoxContainer.new()
	attr_cell.custom_minimum_size.x = COL_ATTR + _attr_wider()
	attr_cell.add_theme_constant_override("separation", 4)
	line.add_child(attr_cell)
	if skill.has("attribute"):
		var attribute_id := str(skill.get("attribute", ""))
		var element := str(RBMDefinitionLoader.ATTRIBUTE_LABELS.get(attribute_id, attribute_id))
		var mark := ElementMark.new()
		mark.element = element
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		attr_cell.add_child(mark)
		var attr := Label.new()
		attr.name = "SkillAttributeLabel_%s" % skill_id
		attr.text = tr(element)
		RBMDesktop.style_label(attr, RBMDesktop.INK, false)
		attr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		attr_cell.add_child(attr)
	else:
		attr_cell.add_child(_dash())
	var fields := RBMDefinitionLoader.ally_skill_override_fields(skill)
	var main_field := ""
	for f in ["atk_multiplier", "buff_multiplier", "awakening_multiplier", "heal_amount", "sp_amount", "new_rate", "reduction_rate"]:
		if fields.has(f):
			main_field = f
			break
	var turn_field := "duration_turns" if fields.has("duration_turns") else ("awakening_turns" if fields.has("awakening_turns") else "")
	var sp_field := "awakening_sp_percent" if fields.has("awakening_sp_percent") else ("sp_cost" if fields.has("sp_cost") else "")
	for pair in [[main_field, COL_MAIN], [turn_field, COL_TURN], [sp_field, COL_SP]]:
		var cell := HBoxContainer.new()
		cell.custom_minimum_size.x = pair[1]
		line.add_child(cell)
		if str(pair[0]) == "":
			cell.add_child(_dash())
		else:
			_add_skill_override_spin(cell, character_id, skill, effective_skill, str(pair[0]))
	var reset := Button.new()
	reset.name = "ResetAllySkillButton_%s_%s" % [character_id, skill_id]
	reset.text = tr("戻す")
	reset.tooltip_text = tr("このスキルを標準値へ戻す")
	reset.set_meta("skill_id", skill_id)
	RBMDesktop.style_button(reset, "sub", RBMDesktop.SIZE_SMALL, 8.0)
	reset.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reset.pressed.connect(_on_reset_skill_pressed.bind(character_id, skill_id))
	line.add_child(reset)
	# 今の値の説明（基礎ダメージ・効果時間・消費SPなど）は、試作 14 の1行の表に合わせて行の上に指を置いた時に出す。
	# 値を変えた瞬間に作り直す（_refresh_skill_effect_lines）。
	var effect_lines := VBoxContainer.new()
	effect_lines.name = "SkillEffectLines_%s" % skill_id
	effect_lines.visible = false
	column.add_child(effect_lines)
	_add_skill_effect_lines(effect_lines, draft.effective_character_def(character_id), effective_skill, str(skill.get("effect", "")), skill_id)
	_apply_effect_tooltip(card, effect_lines)

func _apply_effect_tooltip(card: Control, holder: Node) -> void:
	var texts: PackedStringArray = []
	for child in holder.get_children():
		if child is Label and not (child as Label).text.is_empty():
			texts.append((child as Label).text)
	var tip := "\n".join(texts)
	card.tooltip_text = tip
	for node in card.find_children("SkillNameLabel_*", "Label", true, false):
		(node as Label).tooltip_text = tip
		(node as Label).mouse_filter = Control.MOUSE_FILTER_PASS

func _dash() -> Label:
	var l := Label.new()
	l.text = "—"
	RBMDesktop.style_label(l, RBMDesktop.GRAY, false)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

## 表の数の欄（ドットの数字、試作 14）。単位（%・倍・ターン）は数字の右に小さく出し、数字の幅を空ける。
func _cell_spin(spin: SpinBox, width: float, unit_text: String = "") -> void:
	RBMCreatorStep2Stats.style_dot_spin(spin)
	RBMDesktopControls.arrow_box(spin, 26)
	spin.add_theme_constant_override("field_and_buttons_separation", 4)
	spin.custom_minimum_size = Vector2(width, 36)
	spin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var edit := spin.get_line_edit()
	edit.add_theme_constant_override("minimum_character_width", 1)  # 既定の4文字分だと、単位の分だけ欄が広がって矢印に重なる
	if unit_text != "":
		RBMDesktopControls.unit(spin, unit_text)
	spin.value_changed.connect(_fit_cell_digits.bind(spin, width).unbind(1))
	edit.text_changed.connect(_fit_cell_digits.bind(spin, width).unbind(1))
	_fit_cell_digits(spin, width)

## 数字が欄に入る大きさにする（ふつうは 3px の点、桁が多い時は 2px の点）。
static func _fit_cell_digits(spin: SpinBox, width: float) -> void:
	var edit := spin.get_line_edit()
	var text := edit.text if edit.has_focus() else String.num(spin.value, step_decimals(spin.step))
	var room := width - 30.0 - edit.get_theme_stylebox("normal").get_minimum_size().x
	var big := RBMDesktop.DOT_SIZE * 3 / 2
	var fits := RBMDesktop.dot_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x <= room
	edit.add_theme_font_size_override("font_size", big if fits else RBMDesktop.DOT_SIZE)

## 2026-10-29 ユーザー指示: 能力・技・覚醒の値を変えた瞬間に、説明の行（「全能力：2.0倍」「効果時間」「消費SP」
## 「基礎ダメージ」など）も今の値（draft に入った値＝保存される値）へ合わせる。入力欄は作り直さない（入力中の
## フォーカスを外さない）。戦闘の計算は変えない（表示に使う計算は今までと同じ _add_skill_effect_lines）。
func _refresh_skill_effect_lines(character_id: String) -> void:
	if not is_instance_valid(_tab_content):
		return
	var effective := draft.effective_character_def(character_id)
	var master := draft.master_character_def(character_id)
	var effective_by_id := {}
	for skill_variant in effective.get("skills", []):
		if skill_variant is Dictionary:
			effective_by_id[str((skill_variant as Dictionary).get("id", ""))] = skill_variant
	for skill_variant in master.get("skills", []):
		var master_skill: Dictionary = skill_variant
		var skill_id := str(master_skill.get("id", ""))
		var holder := _tab_content.find_child("SkillEffectLines_%s" % skill_id, true, false)
		if holder == null:
			continue
		for child in holder.get_children():
			holder.remove_child(child)
			child.queue_free()
		_add_skill_effect_lines(holder, effective, effective_by_id.get(skill_id, master_skill), str(master_skill.get("effect", "")), skill_id)
		var card := _tab_content.find_child("CharacterSkillCard_%s" % skill_id, true, false) as Control
		if card != null:
			_apply_effect_tooltip(card, holder)

func _build_stat_override_editor(character_id: String, effective: Dictionary) -> void:
	var master := draft.master_character_def(character_id)
	var grid := _stat_grid()
	for field in STAT_FIELDS:
		var row := _build_stat_row(grid, character_id, field, tr("標準 %d") % int(master.get(field, 1)), int(effective[field]))
		(row["spin"] as SpinBox).value_changed.connect(_on_stat_override_changed.bind(character_id, field))

## タブと中身の間の余白。
func _add_top_pad() -> void:
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 8)
	_tab_content.add_child(pad)

func _stat_grid() -> VBoxContainer:
	_add_top_pad()
	var grid := VBoxContainer.new()
	grid.name = "AllyStatGrid"
	grid.add_theme_constant_override("separation", 4)
	_tab_content.add_child(grid)
	return grid

## 能力の1行: 名前と小さな説明・横いっぱいのバー・数の欄。バーと欄は同期する（値の持ち主は欄）。
func _build_stat_row(parent: Control, owner_id: String, field: String, note: String, value: int) -> Dictionary:
	var row := HBoxContainer.new()
	row.name = "AllyStatOverrideRow_%s_%s" % [owner_id, field]
	row.custom_minimum_size = Vector2(0, STAT_ROW_HEIGHT)
	row.add_theme_constant_override("separation", 20)
	parent.add_child(row)
	var names := VBoxContainer.new()
	names.custom_minimum_size.x = STAT_NAME_WIDTH
	names.add_theme_constant_override("separation", 0)
	row.add_child(names)
	var value_label := Label.new()
	value_label.name = "AllyStatOverrideLabel_%s_%s" % [owner_id, field]
	value_label.text = tr(str(STAT_CAPTION[field]))
	RBMDesktop.style_label(value_label, RBMDesktop.INK, true)
	names.add_child(value_label)
	var note_label := Label.new()
	note_label.name = "AllyStatOverrideNote_%s_%s" % [owner_id, field]
	note_label.text = note
	RBMDesktop.style_label(note_label, RBMDesktop.GRAY, false, true)
	names.add_child(note_label)
	var bar := MarkedStatBar.new()
	bar.name = "AllyStatOverrideBar_%s_%s" % [owner_id, field]
	bar.fill = STAT_FILL[field]
	bar.marks = STAT_MARKS[field]
	bar.steps = STAT_STEPS[field]
	bar.custom_minimum_size = Vector2(STAT_BAR_WIDTH, 76)
	bar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	bar.show_stat(value)
	row.add_child(bar)
	var spin := SpinBox.new()
	spin.name = "AllyStatOverrideSpin_%s_%s" % [owner_id, field]
	spin.min_value = 1.0
	# 前の版で作った 999 を超える最大SP は、変えるまでそのまま見せる（変えたら上限まで下げる）。
	var limit := RBMDefinitionLoader.ally_stat_override_max(field)
	spin.max_value = float(maxi(limit, value))
	spin.step = 1.0
	spin.value = float(value)
	_cell_spin(spin, 150)
	spin.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(spin)
	bar.stat_changed.connect(func(v: int) -> void: spin.value = float(v))
	spin.value_changed.connect(func(v: float) -> void:
		if v > float(limit):
			spin.max_value = float(limit)
		bar.show_stat(int(spin.value)))
	return {"spin": spin, "bar": bar, "note": note_label}

# --- 全員まとめて（2026-12-29） ---------------------------------------------

## 4つの能力を全員同じ数値にする。人によって違う間は、欄を「—」にして、入れた時に全員へ入れる。
func _build_all_stats() -> void:
	var grid := _stat_grid()
	for field in STAT_FIELDS:
		var values := _all_stat_values(field)
		var mixed: bool = values.min() != values.max()
		var row := _build_stat_row(grid, "all", field, "", int(values[0]))
		var spin: SpinBox = row["spin"]
		var bar: MarkedStatBar = row["bar"]
		var note: Label = row["note"]
		_set_all_note(note, mixed)
		bar.mixed = mixed
		var edit := spin.get_line_edit()
		var limit := RBMDefinitionLoader.ally_stat_override_max(field)
		var apply := func(wanted: int) -> void:
			var v := mini(wanted, limit)
			bar.mixed = false
			bar.show_stat(v)
			_set_all_note(note, false)
			_apply_stat_to_all(field, v)
		spin.value_changed.connect(func(v: float) -> void: apply.call(int(v)))
		if mixed:
			edit.set_deferred("text", "—")
			var typed := [""]
			edit.text_changed.connect(func(t: String) -> void: typed[0] = t.strip_edges())
			# 欄が隠して持っている値（1人目の値）と同じ数を入れても value_changed は出ないので、入れた時に確かめる。
			var commit := func() -> void:
				if not bar.mixed:
					return
				if str(typed[0]).is_valid_int():
					var v := clampi(int(typed[0]), 1, limit)
					edit.text = str(v)
					apply.call(v)
				else:
					edit.text = "—"
			# 欄を選んだら空にして、そのまま数を打てるようにする（SpinBox は選ばれた次のコマに持っている値を書くので、その後で）
			edit.focus_entered.connect(func() -> void:
				typed[0] = ""
				await get_tree().process_frame
				if is_instance_valid(edit) and bar.mixed and edit.has_focus() and str(typed[0]) == "":
					edit.text = "")
			edit.text_submitted.connect(func(_t: String) -> void: commit.call_deferred())
			edit.focus_exited.connect(func() -> void: commit.call_deferred())
			bar.stat_pressed.connect(func(v: int) -> void:
				if bar.mixed:
					edit.text = str(v)
					apply.call(v))

func _all_stat_values(field: String) -> Array:
	var out: Array = []
	for id in draft.party_character_ids:
		out.append(int(draft.effective_character_def(id).get(field, 1)))
	return out

func _set_all_note(note: Label, mixed: bool) -> void:
	note.text = tr("ばらばら") if mixed else tr("全員同じ")

func _apply_stat_to_all(field: String, value: int) -> void:
	for id in draft.party_character_ids:
		draft.set_ally_stat_override(id, field, value)
		_refresh_change_marks(id)

## 「全員を標準値へ」: 4つの能力だけを戻す（技の値・使える技は、この画面に出ていないので変えない）。
func _on_reset_all_stats_pressed() -> void:
	for id in draft.party_character_ids:
		draft.reset_ally_character_stats(id)
	refresh()

## 能力のバー: 下の数字（marks）を全部同じ間隔に並べ、右の端が入れられる上限。Range の値（0〜1）はつまみの位置で、
## 能力の値は stat。間の数字どうしは同じ割合で増える。
class MarkedStatBar:
	extends RBMCreatorStep2Stats.StatBar
	signal stat_changed(value: int)
	## 溝やつまみを押した時（値が変わらなくても出る）。
	signal stat_pressed(value: int)
	var marks: Array = [1, 100]
	var steps: Array = [[100, 1]]
	## 全員の値がそろっていない間は、中身の色を付けない。
	var mixed := false:
		set(v):
			mixed = v
			queue_redraw()
	var stat := 1
	## 数の欄の値を見せている間（つまみの位置からきざみにそろえ直さない）。
	var _showing := false

	func _init() -> void:
		super()
		min_value = 0.0
		max_value = 1.0
		step = 0.0
		scrollable = false

	func position_of(v: float) -> float:
		var n := marks.size() - 1
		for i in range(n):
			if v <= float(marks[i + 1]):
				return (float(i) + maxf(0.0, v - float(marks[i])) / (float(marks[i + 1]) - float(marks[i]))) / float(n)
		return 1.0

	func stat_at(t: float) -> int:
		var n := marks.size() - 1
		if t >= 1.0:
			return int(marks[n])
		var at := clampf(t, 0.0, 1.0) * float(n)
		var i := mini(int(at), n - 1)
		var raw := lerpf(float(marks[i]), float(marks[i + 1]), at - float(i))
		var unit := _unit_of(raw)
		return clampi(int(roundf(raw / unit)) * unit, int(marks[0]), int(marks[n]))

	func _unit_of(v: float) -> int:
		for s in steps:
			if v < float(s[0]):
				return int(s[1])
		return int(steps[-1][1])

	func show_stat(v: int) -> void:
		stat = v
		_showing = true
		set_value_no_signal(position_of(float(v)))
		_showing = false
		queue_redraw()

	func _value_changed(t: float) -> void:
		if _showing:
			return
		var v := stat_at(t)
		if v != stat:
			stat = v
			stat_changed.emit(v)
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		super(event)
		# キーの左右は、きざみ1つずつ
		for pair in [["ui_left", -1], ["ui_right", 1]]:
			if event.is_action_pressed(pair[0], true):
				var unit := _unit_of(float(stat) - (0.5 if pair[1] < 0 else 0.0))
				var v := clampi((int(floorf(float(stat) / unit)) + 1) * unit if pair[1] > 0 else (int(ceilf(float(stat) / unit)) - 1) * unit, int(marks[0]), int(marks[-1]))
				show_stat(v)
				stat_changed.emit(v)
				stat_pressed.emit(v)
				accept_event()
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			stat_pressed.emit(stat)

	func _draw() -> void:
		var w := size.x
		var t := position_of(float(stat))
		draw_rect(Rect2(0, 16, w, 20), RBMDesktop.INK)
		var inner := Rect2(2, 18, w - 4, 16)
		draw_rect(inner, Color("4a4450"))
		var fw := roundf(inner.size.x * t)
		if not mixed:
			draw_rect(Rect2(inner.position, Vector2(fw, inner.size.y)), fill)
			draw_rect(Rect2(inner.position, Vector2(fw, 4)), Color(1, 1, 1, 0.35))
		var font := RBMDesktop.dot_font()
		var last := marks.size() - 1
		for i in range(marks.size()):
			var cx := roundf(2 + (w - 6) * float(i) / float(last))
			draw_rect(Rect2(cx, 44, 2, 9), RBMDesktop.GRAY)
			var text := RBMBattleHudPixel.commas(int(marks[i]))
			var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.DOT_SIZE).x
			draw_string(font, Vector2(roundf(maxf(0.0, cx + 1 - tw / 2.0)), 71), text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.DOT_SIZE, RBMDesktop.RED if i == last else RBMDesktop.GRAY)
		var gx := clampf(roundf(inner.position.x + fw), 15, w - 15)
		draw_rect(Rect2(gx - 13, 0, 26, 52), RBMDesktop.INK)
		draw_rect(Rect2(gx - 15, 2, 30, 48), RBMDesktop.INK)
		var face := Rect2(gx - 13, 2, 26, 48)
		draw_rect(face, Color("f3eee2") if (has_focus() or is_hovered()) else Color("e8e2d4"))
		draw_rect(Rect2(face.position.x, face.end.y - 6, face.size.x, 6), Color("b8a987"))
		draw_rect(Rect2(gx - 1, face.position.y + 6, 2, 34), RBMDesktop.RED)

## 技の値の入力欄（表の1マス）。倍率・軽減率は % で見せる（元の値の欄は隠して、% の欄と同期する）。
func _add_skill_override_spin(parent: Control, character_id: String, master_skill: Dictionary, effective_skill: Dictionary, field: String) -> void:
	var skill_id := str(master_skill.get("id", ""))
	var spin := SpinBox.new()
	spin.name = "AllySkillOverrideSpin_%s_%s_%s" % [character_id, skill_id, field]
	spin.tooltip_text = tr(str(SKILL_FIELD_CAPTION.get(field, field)))
	if ["atk_multiplier", "buff_multiplier"].has(field):
		spin.min_value = 0.0
		spin.max_value = RBMDefinitionLoader.ALLY_OVERRIDE_MULTIPLIER_MAX
		spin.step = 0.01
		spin.allow_greater = false
	elif ["new_rate", "reduction_rate"].has(field):
		spin.min_value = 0.0
		spin.max_value = 1.0
		spin.step = 0.01
		spin.allow_greater = false
	elif field == "awakening_multiplier":
		spin.min_value = RBMDefinitionLoader.AWAKENING_MULTIPLIER_MIN
		spin.max_value = RBMDefinitionLoader.AWAKENING_MULTIPLIER_MAX
		spin.step = 0.1
		spin.allow_greater = false
	elif field == "awakening_turns" or field == "awakening_sp_percent":
		spin.min_value = 1.0 if field == "awakening_turns" else 0.0
		spin.max_value = float(RBMDefinitionLoader.AWAKENING_TURNS_MAX if field == "awakening_turns" else 100)
		spin.step = 1.0
		spin.allow_greater = false
	else:
		spin.min_value = 1.0 if field == "duration_turns" else 0.0
		spin.max_value = float(RBMDefinitionLoader.ALLY_OVERRIDE_INT_MAX)
		spin.step = 1.0
	spin.value = float(effective_skill[field])
	spin.value_changed.connect(_on_skill_override_changed.bind(character_id, skill_id, field))
	parent.add_child(spin)
	if field == "atk_multiplier" or field == "new_rate" or field == "reduction_rate":
		spin.visible = false
		var shown := RBMDesktopControls.percent_mirror(spin, "AllySkillOverridePercent_%s_%s_%s" % [character_id, skill_id, field])
		shown.tooltip_text = spin.tooltip_text
		_cell_spin(shown, 150, "%")
		parent.add_child(shown)
		return
	_cell_spin(spin, 150, _cell_unit(field, spin.value))
	if field == "duration_turns" or field == "awakening_turns":
		# 英語は、1 の時だけ「turn」（1 より大きい時は「turns」）
		spin.value_changed.connect(func(value: float) -> void:
			var unit := _cell_unit(field, value)
			if RBMDesktopControls.unit_text(spin) != unit:
				RBMDesktopControls.unit(spin, unit))

## 値の後ろに出す単位（英語の「1 turn」「2 turns」のように、値で変わる物がある）。
func _cell_unit(field: String, value: float) -> String:
	var unit := tr(str(SKILL_FIELD_SUFFIX.get(field, "")), "unit")
	return RBMPlural.fix("1 " + unit).trim_prefix("1 ") if value == 1.0 else unit

const SKILL_FIELD_CAPTION := {
	"atk_multiplier": "倍率", "heal_amount": "回復量", "sp_amount": "SP回復量",
	"sp_cost": "SP消費", "buff_multiplier": "強化倍率", "duration_turns": "効果時間",
	"new_rate": "防御軽減率", "reduction_rate": "被ダメージ軽減率",
	"awakening_multiplier": "覚醒倍率", "awakening_turns": "持続ターン", "awakening_sp_percent": "SP消費率(%)",
}
const SKILL_FIELD_SUFFIX := {"buff_multiplier": "倍", "awakening_multiplier": "倍", "awakening_sp_percent": "%", "heal_amount": "HP", "sp_amount": "SP", "duration_turns": "ターン", "awakening_turns": "ターン"}

func _on_stat_override_changed(value: float, character_id: String, field: String) -> void:
	draft.set_ally_stat_override(character_id, field, value)
	_refresh_skill_effect_lines(character_id)  # ATK・最大SP で変わる「基礎ダメージ」「消費SP」も合わせる
	_refresh_change_marks(character_id)

func _on_skill_override_changed(value: float, character_id: String, skill_id: String, field: String) -> void:
	draft.set_ally_skill_override(character_id, skill_id, field, value)
	_refresh_skill_effect_lines(character_id)
	_refresh_change_marks(character_id)

func _on_reset_skill_pressed(character_id: String, skill_id: String) -> void:
	draft.reset_ally_skill(character_id, skill_id)
	refresh()

func _add_skill_effect_lines(parent: Control, master: Dictionary, skill: Dictionary, effect: String, skill_id: String) -> void:
	match effect:
		"damage":
			var base_damage := RBMBattle.compute_damage_amount(float(master.get("atk", 0)), float(skill.get("atk_multiplier", 1.0)), 1.0, 1.0, 1.0)
			_add_info_label(parent, "SkillEffectLabel_%s" % skill_id, tr("基礎ダメージ：%d") % base_damage)
			_add_info_label(parent, "SkillEffectNoteLabel_%s" % skill_id, tr("属性補正・一時強化前"))
		"heal":
			_add_info_label(parent, "SkillEffectLabel_%s" % skill_id, tr("基本回復量：%d") % int(skill.get("heal_amount", 0)))
			_add_info_label(parent, "SkillEffectNoteLabel_%s" % skill_id, tr("対象の不足HPまで"))
		"sp_recover_single_no_self":
			_add_info_label(parent, "SkillEffectLabel_%s" % skill_id, tr("自分以外の味方単体のSPを%d回復") % int(skill.get("sp_amount", 0)))
		"sp_recover_all_no_self":
			_add_info_label(parent, "SkillEffectLabel_%s" % skill_id, tr("自分以外の味方全体のSPを%d回復") % int(skill.get("sp_amount", 0)))
		"buff_atk_self":
			_add_info_label(parent, "SkillEffectLabel_%s" % skill_id, tr("ATK：%s倍") % str(float(skill.get("buff_multiplier", 1.0))))
			_add_info_label(parent, "SkillDurationLabel_%s" % skill_id, RBMPlural.fix(tr("効果時間：%dターン") % int(skill.get("duration_turns", 1))))
		"buff_next_attack":
			_add_info_label(parent, "SkillEffectLabel_%s" % skill_id, tr("次の攻撃スキル：%s倍") % str(float(skill.get("buff_multiplier", 1.0))))
		"counter_stance":
			_add_info_label(parent, "SkillEffectLabel_%s" % skill_id, tr("攻撃を無効化して反撃（ATK倍率：%s倍）") % str(float(skill.get("atk_multiplier", 1.0))))
		"guard_redirect":
			_add_info_label(parent, "SkillEffectLabel_%s" % skill_id, tr("味方単体への攻撃をかばう"))
		"guard_boost":
			_add_info_label(parent, "SkillEffectLabel_%s" % skill_id, tr("防御時の軽減率：%d%%") % int(round(float(skill.get("new_rate", 0.0)) * 100.0)))
			_add_info_label(parent, "SkillDurationLabel_%s" % skill_id, RBMPlural.fix(tr("効果時間：%dターン") % int(skill.get("duration_turns", 1))))
		"party_damage_reduction":
			_add_info_label(parent, "SkillEffectLabel_%s" % skill_id, tr("パーティの被ダメージ軽減：%d%%") % int(round(float(skill.get("reduction_rate", 0.0)) * 100.0)))
			_add_info_label(parent, "SkillDurationLabel_%s" % skill_id, RBMPlural.fix(tr("効果時間：%dターン") % int(skill.get("duration_turns", 1))))
		"ally_awakening":
			var percent := int(skill.get("awakening_sp_percent", 0))
			var max_sp_value: Variant = master.get("max_sp", RBMConstants.NO_SP)
			var max_sp := int(max_sp_value) if max_sp_value != null else RBMConstants.NO_SP
			_add_info_label(parent, "SkillEffectLabel_%s" % skill_id, tr("全能力：%s倍") % str(float(skill.get("awakening_multiplier", 1.0))))
			_add_info_label(parent, "SkillDurationLabel_%s" % skill_id, RBMPlural.fix(tr("効果時間：%dターン（次の自分の行動から）") % int(skill.get("awakening_turns", 1))))
			_add_info_label(parent, "SkillSpCostLabel_%s" % skill_id, tr("消費SP：最大SPの%d%%（%d）") % [percent, RBMDataLoader.awakening_sp_cost(max_sp, percent)])

func _add_info_label(parent: Control, node_name: String, text: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	RBMDesktop.style_label(label, RBMDesktop.GRAY, false, true)
	label.set_meta("desktop_styles", true)
	parent.add_child(label)
	return label

## Esc（PX-13、2026-10-18）を、この STEP の中の画面が受け取ったら true（RBMCreatorMain が STEP を戻らない）。
## スキルの編集中ならキャンセル、「ステータス編集」を開いていれば閉じる。
func escape() -> bool:
	if _status_sheet_open:
		cancel_status_sheet()
		return true
	return false

## 画面の上の「ガイド」で開くページ（RBMDemoGuide の image の名前、2026-12-09）。「ステータス編集」を開いていれば、
## 今のタブのページ（性能調整は能力のページから。スキルの性能は次のページ）。
func guide_page_id() -> String:
	if _status_sheet_open:
		if _all_selected or _selected_tab == TAB_PERFORMANCE:
			return "make_status_stats"
		return "make_status_skill_perf" if _selected_tab == TAB_SKILL_POWER else "make_status_skills"
	return "make_step4"

func is_step_valid() -> bool:
	return draft.step5_is_valid()

func validation_message() -> String:
	if draft.party_character_ids.is_empty():
		return tr("パーティを1人以上選んでください")
	return ""
