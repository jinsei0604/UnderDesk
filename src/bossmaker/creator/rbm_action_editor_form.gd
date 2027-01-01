class_name RBMActionEditorForm
extends VBoxContainer

## Creator UI再設計 §9 — 「行動作成フォーム」共通コンポーネント。
## 旧RBMCreatorStep3Skillsのスキル編集フォーム（名前/種類/対象/属性/威力・
## 回復・強化の各フィールド＋即時プレビュー）を、そのまま独立した再利用可能な
## 部品として切り出したもの。呼び出し元（通常行動/指定行動/ADVANCED固定行動/
## ADVANCEDランダム候補、いずれも新STEP3「行動」画面の中）はすべてこの同じ
## フォームを開き、保存結果（新しいskill_id、または既存skill_idの更新）を
## savedシグナルで受け取るだけでよい——各画面が個別にフィールド構築コードを
## 複製しない。
##
## §26「使う場所で作る」の実装そのもの: 呼び出し元は「既存スキルから選ぶ」
## UIを一切持たず、常にこのフォームで「その場で新しい行動」を作る（編集時
## だけ既存skill_idの中身を書き換える）。draft.skills自体の形・skill_id方式・
## MAX_SKILLS判定はRBMCreatorDraft側から一切変更していない——ここは純粋な
## UI部品化。

signal saved(skill_id: String)
signal cancelled()
## 種類ドロップダウンの選択が変わるたびに発行する——覚醒を選択している間
## だけ「使用回数」UIを隠す、確定ボタンの文言を切り替える等、呼び出し元
## (rbm_creator_step4_action_patterns.gd)側の反応が必要なため公開する。
signal type_changed(type_id: String)

const ATTACK := "attack"
const SELF_HEAL := "self_heal"
const ATK_SELF_BUFF := "atk_self_buff"
## 覚醒（Awakening）——draft.skillsへ保存される他の3種とは異なり、
## draft.awakeningという独立したフィールドへ保存される（呼び出し元
## ＝rbm_creator_step4_action_patterns.gdがcurrent_action_data()の結果を
## 見て振り分ける、このフォーム自身はdraft.set_awakening()を呼ばない）。
## この型はset_awakening_type_available(true)を呼んだ呼び出し元でのみ選択可
## ——それ以外（性能編集/ランダム候補作成）では常に選択不可のまま
## （既存の3型の動作には一切影響しない）。
const AWAKENING := "awakening"
## 値は表示用文字列——キー(ATTACK等の内部定数)は翻訳対象ではない。
## add_item()側でtr()を適用する。
const TYPE_LABELS := {ATTACK: "攻撃", SELF_HEAL: "自己回復", ATK_SELF_BUFF: "ATK自己強化", AWAKENING: "覚醒"}
const TYPE_IDS := [ATTACK, SELF_HEAL, ATK_SELF_BUFF, AWAKENING]

## 横幅は表示領域に合わせて伸縮する(EXPAND_FILL)ための下限——旧320pxの固定最小幅は
## STEP3の中央エリア(左右余白込みで約400px)を押し広げ、横スクロールを生んでいた。
const SLIDER_MIN_SIZE := Vector2(96.0, 28.0)
const NAME_EDIT_MIN_SIZE := Vector2(160.0, 32.0)
const STAT_SPIN_MIN_SIZE_LARGE := Vector2(170.0, 32.0)
const STAT_SPIN_MIN_SIZE_DEFAULT := Vector2(120.0, 32.0)

var draft: RBMCreatorDraft
var _editing_skill_id: String = ""  # "" while creating a NEW action

var _actions_row: Control

var _title_label: Label
var _name_row: HBoxContainer
var _name_edit: LineEdit
var _type_option: OptionButton

var _attack_fields: Control
var _attack_target_option: OptionButton
var _attack_attribute_option: OptionButton
var _attack_multiplier_slider: HSlider
var _attack_multiplier_spin: SpinBox
var _attack_preview_label: Label

var _self_heal_fields: Control
var _self_heal_mode_option: OptionButton
var _self_heal_fixed_slider: HSlider
var _self_heal_fixed_spin: SpinBox
var _self_heal_fixed_preview_label: Label
var _self_heal_percent_slider: HSlider
var _self_heal_percent_spin: SpinBox
var _self_heal_percent_preview_label: Label

var _atk_buff_fields: Control
var _atk_buff_multiplier_slider: HSlider
var _atk_buff_multiplier_spin: SpinBox
var _atk_buff_preview_label: Label
var _atk_buff_duration_spin: SpinBox

## 覚醒: 自己強化/HP回復は「追加したものだけ発動する」——ON/OFFトグルでは
## なく、既存Creatorと同じ「＋追加する」ボタン方式(_awakening_has_buff/
## _awakening_has_heal)。ウィジェット自体は標準ATK自己強化/自己回復の入力欄
## と別インスタンスだが、計算(draft.buffed_atk_preview()/resolved_heal_
## amount()等)は完全に同じ関数を再利用する——覚醒専用の別計算は持たない。
var _awakening_fields: Control
var _awakening_has_buff := false
var _awakening_add_buff_button: Button
var _awakening_buff_block: Control
var _awakening_buff_multiplier_slider: HSlider
var _awakening_buff_multiplier_spin: SpinBox
var _awakening_buff_preview_label: Label
var _awakening_buff_duration_spin: SpinBox
var _awakening_remove_buff_button: Button

var _awakening_has_heal := false
var _awakening_add_heal_button: Button
var _awakening_heal_block: Control
var _awakening_heal_mode_option: OptionButton
var _awakening_heal_fixed_slider: HSlider
var _awakening_heal_fixed_spin: SpinBox
var _awakening_heal_fixed_preview_label: Label
var _awakening_heal_percent_slider: HSlider
var _awakening_heal_percent_spin: SpinBox
var _awakening_heal_percent_preview_label: Label
var _awakening_remove_heal_button: Button

var _syncing := false

## show_save_cancel_buttons: HARDCORE Creator新STEP3の「新しく攻撃を作る」
## 画面（§6）は、性能・発動条件・使用回数を1画面へまとめ、確定ボタンを
## 「攻撃を追加」1つだけにする必要がある——このフォーム自身の保存/
## キャンセルボタン行を非表示にし、呼び出し元がcurrent_action_data()経由で
## フィールド値を読み取ってから、条件・使用回数と一緒に独自のタイミングで
## draft.add_skill()/update_skill()を呼ぶ（savedシグナルは発行されない、
## 呼び出し元が自分で処理を完結させる設計）。既存の呼び出し元（SIMPLE
## 「行動」画面/ランダム攻撃内の「新しく攻撃を作る」）はfalseを渡さず、
## 引き続きこのフォーム自身の保存ボタン→savedシグナルの流れをそのまま使う
## ——このパラメータ追加はそれらの既存動作に一切影響しない。
func setup(p_draft: RBMCreatorDraft, show_save_cancel_buttons: bool = true) -> void:
	draft = p_draft
	_build_ui()
	_actions_row.visible = show_save_cancel_buttons
	visible = false

## show_save_cancel_buttons==falseで使う呼び出し元向けの公開ラッパー——
## 現在のフォーム入力内容をそのままskillデータ辞書として返す
## （_editor_action_data()と同一、保存ボタンを介さず値だけ読み取りたい
## 場合に使う）。
func current_action_data() -> Dictionary:
	return _editor_action_data()

## 上の見出し（「行動を作る」など）を出すか。外側の紙が帯の見出しを持つ時は隠す。
func set_title_visible(is_visible: bool) -> void:
	_title_label.visible = is_visible

## HARDCORE Creator新STEP3が、同じ1つのフォームインスタンスを文脈
## （新規作成/性能編集/ランダム候補新規作成）に応じて保存ボタン付き・
## 無しの両方で使い回すための動的切替（setup()時の固定値だけでは足りない
## ——1つのフォームを複数の画面から共有再利用する設計のため）。
func set_save_cancel_buttons_visible(is_visible: bool) -> void:
	_actions_row.visible = is_visible

func _build_ui() -> void:
	var column := VBoxContainer.new()
	column.name = "ActionEditorFormColumn"
	add_child(column)

	_title_label = Label.new()
	_title_label.name = "ActionEditorFormTitleLabel"
	column.add_child(_title_label)

	_name_row = HBoxContainer.new()
	column.add_child(_name_row)
	var name_caption := Label.new()
	name_caption.text = tr("行動名")
	_name_row.add_child(name_caption)
	_name_edit = LineEdit.new()
	_name_edit.name = "ActionNameEdit"
	_name_edit.max_length = RBMCreatorDraft.MAX_SKILL_NAME_LENGTH
	_name_edit.custom_minimum_size = NAME_EDIT_MIN_SIZE
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_row.add_child(_name_edit)

	var type_row := HBoxContainer.new()
	column.add_child(type_row)
	var type_caption := Label.new()
	type_caption.text = tr("種類")
	type_row.add_child(type_caption)
	_type_option = OptionButton.new()
	_type_option.name = "ActionTypeOption"
	_type_option.add_item(tr(TYPE_LABELS[ATTACK]), 0)
	_type_option.add_item(tr(TYPE_LABELS[SELF_HEAL]), 1)
	_type_option.add_item(tr(TYPE_LABELS[ATK_SELF_BUFF]), 2)
	_type_option.add_item(tr(TYPE_LABELS[AWAKENING]), 3)
	# 覚醒は既定で選択不可——set_awakening_type_available(true)を明示的に
	# 呼んだ呼び出し元(新規の「攻撃を追加する」フロー限定)でのみ選択可能に
	# なる。性能編集/ランダム候補作成では一切呼ばれないため、既存の3型の
	# 動作には影響しない。
	_type_option.set_item_disabled(3, true)
	_type_option.item_selected.connect(_on_type_selected)
	type_row.add_child(_type_option)

	_build_attack_fields(column)
	_build_self_heal_fields(column)
	_build_atk_buff_fields(column)
	_build_awakening_fields(column)
	# 構築直後は_awakening_has_buff/_awakening_has_heal共にfalseのため、
	# ここで一度だけ折りたたみ状態へ揃えておく(Controlの既定visible=trueの
	# ままだと、open_for_new()からその場で「覚醒」へ切り替えた直後に
	# 両ブロックが開いた状態で見えてしまうため)。
	_refresh_awakening_toggle_visibility()

	_apply_desktop_layout(column)

	_actions_row = HBoxContainer.new()
	column.add_child(_actions_row)
	var save_button := Button.new()
	save_button.name = "SaveActionButton"
	save_button.text = tr("保存")
	save_button.pressed.connect(_on_save_pressed)
	_actions_row.add_child(save_button)
	var cancel_button := Button.new()
	cancel_button.name = "CancelActionButton"
	cancel_button.text = tr("キャンセル")
	cancel_button.theme_type_variation = RBMUiTheme.VARIATION_SECONDARY_BUTTON
	cancel_button.pressed.connect(_on_cancel_pressed)
	_actions_row.add_child(cancel_button)
	_actions_row.add_theme_constant_override("separation", 16)
	RBMDesktop.style_button(save_button, "main")
	RBMDesktop.style_button(cancel_button, "sub")
	RBMDesktopControls.mark(_actions_row)

## 2026-12-21「パソコンとカセットの世界」（試作 07・09）: 紙の設定の見た目。元の入力（OptionButton・つまみ）は
## 隠して残し、押して選ぶ札・丸いシール・％の数字の欄を表に出す（値はこれまでどおり元の入力が持つ）。
func _apply_desktop_layout(column: VBoxContainer) -> void:
	column.add_theme_constant_override("separation", 14)
	RBMDesktop.style_label(_title_label, RBMDesktop.INK, true)
	for row in column.find_children("*", "HBoxContainer", true, false):
		var hb := row as HBoxContainer
		hb.add_theme_constant_override("separation", 12)
		if hb.get_child_count() > 0 and hb.get_child(0) is Label:
			RBMDesktopControls.row_caption(hb.get_child(0) as Label)
	for slider in column.find_children("*", "HSlider", true, false):
		(slider as Control).visible = false
	for spin in column.find_children("*", "SpinBox", true, false):
		RBMCreatorStep2Stats.style_dot_spin(spin as SpinBox)
		(spin as Control).custom_minimum_size = Vector2(150, 44)
	_name_edit.custom_minimum_size.y = 44
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 種類・対象・回復の方式は横並びの札、属性は丸いシール
	_mirror_with(_type_option, RBMDesktopControls.OptionSegments.new(_type_option, RBMDesktop.RED, RBMDesktop.SIZE, 16.0, {}, [TYPE_IDS.find(ATTACK), TYPE_IDS.find(ATK_SELF_BUFF), TYPE_IDS.find(SELF_HEAL)]), "ActionTypeSegments")
	_mirror_with(_attack_target_option, RBMDesktopControls.OptionSegments.new(_attack_target_option, RBMDesktop.RED), "AttackTargetSegments")
	_mirror_with(_attack_attribute_option, RBMDesktopControls.OptionSeals.new(_attack_attribute_option, RBMDefinitionLoader.VALID_ATTRIBUTES), "AttackAttributeSeals")
	_mirror_with(_self_heal_mode_option, RBMDesktopControls.OptionSegments.new(_self_heal_mode_option, RBMDesktop.RED), "SelfHealModeSegments")
	_mirror_with(_awakening_heal_mode_option, RBMDesktopControls.OptionSegments.new(_awakening_heal_mode_option, RBMDesktopControls.SEG_PURPLE, RBMDesktop.SIZE if TranslationServer.get_locale().begins_with("ja") else RBMDesktop.SIZE_SMALL, 14.0, {tr("最大HP割合"): tr("最大HPの割合"), tr("固定値"): tr("決まった量")}, [1, 0]), "AwakeningHealModeSegments")
	# ATK倍率は％の数字（1.0＝100%）、右に基準ダメージ
	var percent := RBMDesktopControls.percent_mirror(_attack_multiplier_spin, "AttackMultiplierPercentSpin")
	RBMCreatorStep2Stats.style_dot_spin(percent)
	percent.custom_minimum_size = Vector2(176, 44)
	RBMDesktopControls.unit(percent, "%")
	_mirror_with(_attack_multiplier_spin, percent, "")
	_attack_preview_label.reparent(_attack_multiplier_spin.get_parent())
	RBMDesktop.style_label(_attack_preview_label, RBMDesktop.RED, true)
	_attack_preview_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 強化の倍率は「倍」
	RBMDesktopControls.unit(_atk_buff_multiplier_spin, tr("倍"))
	RBMDesktopControls.unit(_self_heal_percent_spin, "%")
	for preview in [_self_heal_fixed_preview_label, _self_heal_percent_preview_label, _atk_buff_preview_label,
			_awakening_buff_preview_label, _awakening_heal_fixed_preview_label, _awakening_heal_percent_preview_label]:
		RBMDesktop.style_label(preview as Label, RBMDesktop.GRAY, false, true)
	for b in [_awakening_add_buff_button, _awakening_add_heal_button]:
		RBMDesktop.style_button(b as Button, "sub")
	for b in [_awakening_remove_buff_button, _awakening_remove_heal_button]:
		RBMDesktop.style_button(b as Button, "sub", RBMDesktop.SIZE_SMALL)
		(b as Control).size_flags_horizontal = Control.SIZE_SHRINK_END
	_name_edit.add_theme_font_override("font", RBMDesktop.font_regular())
	_name_edit.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	# 覚醒: 「自己強化」「HP回復」の小見出し（左に紫の線）。全体の見出し「覚醒の設定」は外側の帯が持つので隠す
	(_awakening_fields.get_node("AwakeningHeading") as Control).visible = false
	for pair in [[_awakening_buff_block, tr("自己強化"), "AwakeningBuffHeading"], [_awakening_heal_block, tr("HP回復"), "AwakeningHealHeading"]]:
		var heading := Label.new()
		heading.name = pair[2]
		heading.text = pair[1]
		RBMCreatorStep4ActionPatterns._condition_heading(heading)
		(pair[0] as Control).add_child(heading)
		(pair[0] as Control).move_child(heading, 0)
	_arrange_awakening()
	RBMDesktopControls.mark(column)

## 覚醒の紙（試作 09）: 「ATK [1.5倍] 続くターン [3] ×」「[最大HPの割合|決まった量] [20%] ×」を1行ずつにする。
func _arrange_awakening() -> void:
	_awakening_fields.add_theme_constant_override("separation", 10)
	for block in [_awakening_buff_block, _awakening_heal_block]:
		(block as BoxContainer).add_theme_constant_override("separation", 6)
	for spin in [_awakening_buff_multiplier_spin, _awakening_buff_duration_spin, _awakening_heal_fixed_spin, _awakening_heal_percent_spin]:
		RBMCreatorStep2Stats.style_dot_spin(spin as SpinBox, true)
		(spin as Control).custom_minimum_size = Vector2(128, 42)
	RBMDesktopControls.unit(_awakening_buff_multiplier_spin, tr("倍"))
	RBMDesktopControls.unit(_awakening_heal_percent_spin, "%")
	var buff_row := _awakening_row(_awakening_buff_block, "AwakeningBuffRow", _awakening_buff_preview_label)
	var old_rows: Array = [_awakening_buff_multiplier_spin.get_parent(), _awakening_buff_duration_spin.get_parent(), _awakening_heal_mode_option.get_parent(), _awakening_heal_fixed_spin.get_parent(), _awakening_heal_percent_spin.get_parent()]
	_awakening_word(buff_row, "ATK")
	_awakening_buff_multiplier_spin.reparent(buff_row, false)
	_awakening_word(buff_row, tr("続くターン"))
	_awakening_buff_duration_spin.reparent(buff_row, false)
	_awakening_remove(buff_row, _awakening_remove_buff_button)
	var heal_row := _awakening_row(_awakening_heal_block, "AwakeningHealRow", _awakening_heal_fixed_preview_label)
	(_awakening_heal_block.find_child("AwakeningHealModeSegments", true, false) as Control).reparent(heal_row, false)
	_awakening_heal_fixed_spin.reparent(heal_row, false)
	_awakening_heal_percent_spin.reparent(heal_row, false)
	_awakening_remove(heal_row, _awakening_remove_heal_button)
	for row in old_rows:
		(row as Control).visible = false
	# 強化後ATK 225（数字は赤）
	var after := HBoxContainer.new()
	after.name = "AwakeningBuffAfterRow"
	after.add_theme_constant_override("separation", 14)
	_awakening_buff_block.add_child(after)
	_awakening_buff_block.move_child(after, buff_row.get_index() + 1)
	var after_caption := Label.new()
	after_caption.text = tr("強化後ATK")
	RBMDesktop.style_label(after_caption, RBMDesktop.GRAY, false, true)
	after.add_child(after_caption)
	_awakening_buff_preview_label.reparent(after, false)
	RBMDesktop.style_label(_awakening_buff_preview_label, RBMDesktop.RED, false, true)

func _awakening_row(block: Control, node_name: String, before: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = node_name
	row.add_theme_constant_override("separation", 10)
	block.add_child(row)
	block.move_child(row, before.get_index())
	return row

func _awakening_word(row: HBoxContainer, text: String) -> void:
	var word := Label.new()
	word.text = text
	word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RBMDesktop.style_label(word, RBMDesktop.INK, false)
	row.add_child(word)

## 行の右の端の「×」（その効果を外す）。
func _awakening_remove(row: HBoxContainer, button: Button) -> void:
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(space)
	button.reparent(row, false)
	RBMDesktopControls.cross_button(button)

## 元の入力 source を隠し、同じ行の source の場所に表の部品 shown を入れる。
func _mirror_with(source: Control, shown: Control, node_name: String) -> void:
	if not node_name.is_empty():
		shown.name = node_name
	var parent := source.get_parent()
	parent.add_child(shown)
	parent.move_child(shown, source.get_index())
	source.visible = false

## 回復の方式で、使う方の数字の行だけを出す（使わない方は隠す。値は元のまま）。
func _show_heal_rows(fixed_spin: SpinBox, fixed_preview: Label, percent_spin: SpinBox, percent_preview: Label, percent_mode: bool) -> void:
	if fixed_spin.get_parent() == percent_spin.get_parent():  # 覚醒: 同じ行に並ぶので、数字の欄だけを入れ替える
		fixed_spin.visible = not percent_mode
		percent_spin.visible = percent_mode
	else:
		fixed_spin.get_parent().visible = not percent_mode
		percent_spin.get_parent().visible = percent_mode
	fixed_preview.visible = not percent_mode
	percent_preview.visible = percent_mode

func _build_attack_fields(parent: Control) -> void:
	_attack_fields = VBoxContainer.new()
	_attack_fields.name = "AttackFields"
	parent.add_child(_attack_fields)

	var target_row := HBoxContainer.new()
	_attack_fields.add_child(target_row)
	var target_caption := Label.new()
	target_caption.text = tr("対象")
	target_row.add_child(target_caption)
	_attack_target_option = OptionButton.new()
	_attack_target_option.name = "AttackTargetOption"
	_attack_target_option.add_item(tr("単体"), 0)
	_attack_target_option.add_item(tr("全体"), 1)
	_attack_target_option.item_selected.connect(func(_i): _refresh_attack_preview())
	target_row.add_child(_attack_target_option)

	var attribute_row := HBoxContainer.new()
	_attack_fields.add_child(attribute_row)
	var attribute_caption := Label.new()
	attribute_caption.text = tr("属性")
	attribute_row.add_child(attribute_caption)
	_attack_attribute_option = OptionButton.new()
	_attack_attribute_option.name = "AttackAttributeOption"
	for i in range(RBMDefinitionLoader.VALID_ATTRIBUTES.size()):
		var attribute_id := str(RBMDefinitionLoader.VALID_ATTRIBUTES[i])
		_attack_attribute_option.add_item(tr(str(RBMDefinitionLoader.ATTRIBUTE_LABELS.get(attribute_id, attribute_id))), i)
	_attack_attribute_option.item_selected.connect(func(_i): _refresh_attack_preview())
	attribute_row.add_child(_attack_attribute_option)

	var mult_row := HBoxContainer.new()
	_attack_fields.add_child(mult_row)
	var mult_caption := Label.new()
	mult_caption.text = tr("ATK倍率")
	mult_row.add_child(mult_caption)
	_attack_multiplier_slider = HSlider.new()
	_attack_multiplier_slider.name = "AttackMultiplierSlider"
	_attack_multiplier_slider.min_value = 0.0
	_attack_multiplier_slider.max_value = 100.0
	_attack_multiplier_slider.step = 0.01
	_attack_multiplier_slider.custom_minimum_size = SLIDER_MIN_SIZE
	_attack_multiplier_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mult_row.add_child(_attack_multiplier_slider)
	_attack_multiplier_spin = SpinBox.new()
	_attack_multiplier_spin.name = "AttackMultiplierSpin"
	_attack_multiplier_spin.min_value = 0.0
	_attack_multiplier_spin.max_value = 100.0
	_attack_multiplier_spin.step = 0.01
	_attack_multiplier_spin.custom_minimum_size = STAT_SPIN_MIN_SIZE_DEFAULT
	mult_row.add_child(_attack_multiplier_spin)
	_attack_multiplier_slider.value_changed.connect(_on_paired_value_changed.bind(_attack_multiplier_spin, "attack"))
	_attack_multiplier_spin.value_changed.connect(_on_paired_value_changed.bind(_attack_multiplier_slider, "attack"))

	_attack_preview_label = Label.new()
	_attack_preview_label.name = "AttackPreviewLabel"
	_attack_fields.add_child(_attack_preview_label)

func _build_self_heal_fields(parent: Control) -> void:
	_self_heal_fields = VBoxContainer.new()
	_self_heal_fields.name = "SelfHealFields"
	parent.add_child(_self_heal_fields)

	var mode_row := HBoxContainer.new()
	_self_heal_fields.add_child(mode_row)
	var mode_caption := Label.new()
	mode_caption.text = tr("回復方式")
	mode_row.add_child(mode_caption)
	_self_heal_mode_option = OptionButton.new()
	_self_heal_mode_option.name = "SelfHealModeOption"
	_self_heal_mode_option.add_item(tr("固定値"), 0)
	_self_heal_mode_option.add_item(tr("最大HP割合"), 1)
	_self_heal_mode_option.item_selected.connect(_on_heal_mode_selected)
	mode_row.add_child(_self_heal_mode_option)

	var fixed_row := HBoxContainer.new()
	_self_heal_fields.add_child(fixed_row)
	var fixed_caption := Label.new()
	fixed_caption.text = tr("固定回復量")
	fixed_row.add_child(fixed_caption)
	_self_heal_fixed_slider = HSlider.new()
	_self_heal_fixed_slider.name = "SelfHealFixedSlider"
	_self_heal_fixed_slider.min_value = 0
	_self_heal_fixed_slider.max_value = RBMCreatorDraft.HEAL_FIXED_MAX  # 回復量の上限 99,999（2026-10-17）
	_self_heal_fixed_slider.step = 1
	_self_heal_fixed_slider.custom_minimum_size = SLIDER_MIN_SIZE
	_self_heal_fixed_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fixed_row.add_child(_self_heal_fixed_slider)
	_self_heal_fixed_spin = SpinBox.new()
	_self_heal_fixed_spin.name = "SelfHealFixedSpin"
	_self_heal_fixed_spin.min_value = 0
	_self_heal_fixed_spin.max_value = RBMCreatorDraft.HEAL_FIXED_MAX
	_self_heal_fixed_spin.step = 1
	_self_heal_fixed_spin.custom_minimum_size = STAT_SPIN_MIN_SIZE_LARGE
	fixed_row.add_child(_self_heal_fixed_spin)
	_self_heal_fixed_slider.value_changed.connect(_on_paired_value_changed.bind(_self_heal_fixed_spin, "self_heal"))
	_self_heal_fixed_spin.value_changed.connect(_on_paired_value_changed.bind(_self_heal_fixed_slider, "self_heal"))
	_self_heal_fixed_preview_label = Label.new()
	_self_heal_fixed_preview_label.name = "SelfHealFixedPreviewLabel"
	_self_heal_fields.add_child(_self_heal_fixed_preview_label)

	var percent_row := HBoxContainer.new()
	_self_heal_fields.add_child(percent_row)
	var percent_caption := Label.new()
	percent_caption.text = tr("回復割合(%)")
	percent_row.add_child(percent_caption)
	_self_heal_percent_slider = HSlider.new()
	_self_heal_percent_slider.name = "SelfHealPercentSlider"
	_self_heal_percent_slider.min_value = 0.0
	_self_heal_percent_slider.max_value = 100.0
	_self_heal_percent_slider.step = 0.1
	_self_heal_percent_slider.custom_minimum_size = SLIDER_MIN_SIZE
	_self_heal_percent_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	percent_row.add_child(_self_heal_percent_slider)
	_self_heal_percent_spin = SpinBox.new()
	_self_heal_percent_spin.name = "SelfHealPercentSpin"
	_self_heal_percent_spin.min_value = 0.0
	_self_heal_percent_spin.max_value = 100.0
	_self_heal_percent_spin.step = 0.1
	_self_heal_percent_spin.custom_minimum_size = STAT_SPIN_MIN_SIZE_DEFAULT
	percent_row.add_child(_self_heal_percent_spin)
	_self_heal_percent_slider.value_changed.connect(_on_paired_value_changed.bind(_self_heal_percent_spin, "self_heal"))
	_self_heal_percent_spin.value_changed.connect(_on_paired_value_changed.bind(_self_heal_percent_slider, "self_heal"))
	_self_heal_percent_preview_label = Label.new()
	_self_heal_percent_preview_label.name = "SelfHealPercentPreviewLabel"
	_self_heal_fields.add_child(_self_heal_percent_preview_label)

func _build_atk_buff_fields(parent: Control) -> void:
	_atk_buff_fields = VBoxContainer.new()
	_atk_buff_fields.name = "AtkBuffFields"
	parent.add_child(_atk_buff_fields)

	var mult_row := HBoxContainer.new()
	_atk_buff_fields.add_child(mult_row)
	var mult_caption := Label.new()
	mult_caption.text = tr("強化倍率")
	mult_row.add_child(mult_caption)
	_atk_buff_multiplier_slider = HSlider.new()
	_atk_buff_multiplier_slider.name = "AtkBuffMultiplierSlider"
	_atk_buff_multiplier_slider.min_value = 1.0
	_atk_buff_multiplier_slider.max_value = 100.0
	_atk_buff_multiplier_slider.step = 0.01
	_atk_buff_multiplier_slider.custom_minimum_size = SLIDER_MIN_SIZE
	_atk_buff_multiplier_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mult_row.add_child(_atk_buff_multiplier_slider)
	_atk_buff_multiplier_spin = SpinBox.new()
	_atk_buff_multiplier_spin.name = "AtkBuffMultiplierSpin"
	_atk_buff_multiplier_spin.min_value = 1.0
	_atk_buff_multiplier_spin.max_value = 100.0
	_atk_buff_multiplier_spin.step = 0.01
	_atk_buff_multiplier_spin.custom_minimum_size = STAT_SPIN_MIN_SIZE_DEFAULT
	mult_row.add_child(_atk_buff_multiplier_spin)
	_atk_buff_multiplier_slider.value_changed.connect(_on_paired_value_changed.bind(_atk_buff_multiplier_spin, "atk_buff"))
	_atk_buff_multiplier_spin.value_changed.connect(_on_paired_value_changed.bind(_atk_buff_multiplier_slider, "atk_buff"))
	_atk_buff_preview_label = Label.new()
	_atk_buff_preview_label.name = "AtkBuffPreviewLabel"
	_atk_buff_fields.add_child(_atk_buff_preview_label)

	var duration_row := HBoxContainer.new()
	_atk_buff_fields.add_child(duration_row)
	var duration_caption := Label.new()
	duration_caption.text = tr("持続ターン")
	duration_row.add_child(duration_caption)
	_atk_buff_duration_spin = SpinBox.new()
	_atk_buff_duration_spin.name = "AtkBuffDurationSpin"
	_atk_buff_duration_spin.min_value = 1
	_atk_buff_duration_spin.max_value = 99
	_atk_buff_duration_spin.step = 1
	duration_row.add_child(_atk_buff_duration_spin)

## 覚醒専用設定——「＋自己強化を追加する」「＋HP回復を追加する」の
## 追加/削除トグル方式(ON/OFFトグルは使わない、ユーザー確定仕様)。
## 発動条件は既存の条件ブロック(呼び出し元rbm_creator_step4_action_
## patterns.gd側の_condition_uses_block)をそのまま再利用するため、
## このフォーム自身には条件UIを持たない。
func _build_awakening_fields(parent: Control) -> void:
	_awakening_fields = VBoxContainer.new()
	_awakening_fields.name = "AwakeningFields"
	parent.add_child(_awakening_fields)

	var heading := Label.new()
	heading.name = "AwakeningHeading"
	heading.text = tr("覚醒の設定")
	_awakening_fields.add_child(heading)

	_awakening_add_buff_button = Button.new()
	_awakening_add_buff_button.name = "AwakeningAddBuffButton"
	_awakening_add_buff_button.text = tr("＋ 自己強化を追加する")
	_awakening_add_buff_button.pressed.connect(_on_awakening_add_buff_pressed)
	_awakening_fields.add_child(_awakening_add_buff_button)

	_awakening_buff_block = VBoxContainer.new()
	_awakening_buff_block.name = "AwakeningBuffBlock"
	_awakening_fields.add_child(_awakening_buff_block)

	var buff_mult_row := HBoxContainer.new()
	_awakening_buff_block.add_child(buff_mult_row)
	var buff_mult_caption := Label.new()
	buff_mult_caption.text = tr("強化倍率")
	buff_mult_row.add_child(buff_mult_caption)
	_awakening_buff_multiplier_slider = HSlider.new()
	_awakening_buff_multiplier_slider.name = "AwakeningBuffMultiplierSlider"
	_awakening_buff_multiplier_slider.min_value = 1.0
	_awakening_buff_multiplier_slider.max_value = 100.0
	_awakening_buff_multiplier_slider.step = 0.01
	_awakening_buff_multiplier_slider.custom_minimum_size = SLIDER_MIN_SIZE
	_awakening_buff_multiplier_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buff_mult_row.add_child(_awakening_buff_multiplier_slider)
	_awakening_buff_multiplier_spin = SpinBox.new()
	_awakening_buff_multiplier_spin.name = "AwakeningBuffMultiplierSpin"
	_awakening_buff_multiplier_spin.min_value = 1.0
	_awakening_buff_multiplier_spin.max_value = 100.0
	_awakening_buff_multiplier_spin.step = 0.01
	_awakening_buff_multiplier_spin.custom_minimum_size = STAT_SPIN_MIN_SIZE_DEFAULT
	buff_mult_row.add_child(_awakening_buff_multiplier_spin)
	_awakening_buff_multiplier_slider.value_changed.connect(_on_paired_value_changed.bind(_awakening_buff_multiplier_spin, "awakening_buff"))
	_awakening_buff_multiplier_spin.value_changed.connect(_on_paired_value_changed.bind(_awakening_buff_multiplier_slider, "awakening_buff"))
	_awakening_buff_preview_label = Label.new()
	_awakening_buff_preview_label.name = "AwakeningBuffPreviewLabel"
	_awakening_buff_block.add_child(_awakening_buff_preview_label)

	var buff_duration_row := HBoxContainer.new()
	_awakening_buff_block.add_child(buff_duration_row)
	var buff_duration_caption := Label.new()
	buff_duration_caption.text = tr("持続ターン")
	buff_duration_row.add_child(buff_duration_caption)
	_awakening_buff_duration_spin = SpinBox.new()
	_awakening_buff_duration_spin.name = "AwakeningBuffDurationSpin"
	_awakening_buff_duration_spin.min_value = 1
	_awakening_buff_duration_spin.max_value = 99
	_awakening_buff_duration_spin.step = 1
	buff_duration_row.add_child(_awakening_buff_duration_spin)

	_awakening_remove_buff_button = Button.new()
	_awakening_remove_buff_button.name = "AwakeningRemoveBuffButton"
	_awakening_remove_buff_button.text = tr("この自己強化を削除")
	_awakening_remove_buff_button.theme_type_variation = RBMUiTheme.VARIATION_SECONDARY_BUTTON
	_awakening_remove_buff_button.pressed.connect(_on_awakening_remove_buff_pressed)
	_awakening_buff_block.add_child(_awakening_remove_buff_button)

	_awakening_add_heal_button = Button.new()
	_awakening_add_heal_button.name = "AwakeningAddHealButton"
	_awakening_add_heal_button.text = tr("＋ HP回復を追加する")
	_awakening_add_heal_button.pressed.connect(_on_awakening_add_heal_pressed)
	_awakening_fields.add_child(_awakening_add_heal_button)

	_awakening_heal_block = VBoxContainer.new()
	_awakening_heal_block.name = "AwakeningHealBlock"
	_awakening_fields.add_child(_awakening_heal_block)

	var heal_mode_row := HBoxContainer.new()
	_awakening_heal_block.add_child(heal_mode_row)
	var heal_mode_caption := Label.new()
	heal_mode_caption.text = tr("回復方式")
	heal_mode_row.add_child(heal_mode_caption)
	_awakening_heal_mode_option = OptionButton.new()
	_awakening_heal_mode_option.name = "AwakeningHealModeOption"
	_awakening_heal_mode_option.add_item(tr("固定値"), 0)
	_awakening_heal_mode_option.add_item(tr("最大HP割合"), 1)
	_awakening_heal_mode_option.item_selected.connect(_on_awakening_heal_mode_selected)
	heal_mode_row.add_child(_awakening_heal_mode_option)

	var heal_fixed_row := HBoxContainer.new()
	_awakening_heal_block.add_child(heal_fixed_row)
	var heal_fixed_caption := Label.new()
	heal_fixed_caption.text = tr("固定回復量")
	heal_fixed_row.add_child(heal_fixed_caption)
	_awakening_heal_fixed_slider = HSlider.new()
	_awakening_heal_fixed_slider.name = "AwakeningHealFixedSlider"
	_awakening_heal_fixed_slider.min_value = 0
	_awakening_heal_fixed_slider.max_value = RBMCreatorDraft.HEAL_FIXED_MAX  # 回復量の上限 99,999（2026-10-17）
	_awakening_heal_fixed_slider.step = 1
	_awakening_heal_fixed_slider.custom_minimum_size = SLIDER_MIN_SIZE
	_awakening_heal_fixed_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heal_fixed_row.add_child(_awakening_heal_fixed_slider)
	_awakening_heal_fixed_spin = SpinBox.new()
	_awakening_heal_fixed_spin.name = "AwakeningHealFixedSpin"
	_awakening_heal_fixed_spin.min_value = 0
	_awakening_heal_fixed_spin.max_value = RBMCreatorDraft.HEAL_FIXED_MAX
	_awakening_heal_fixed_spin.step = 1
	_awakening_heal_fixed_spin.custom_minimum_size = STAT_SPIN_MIN_SIZE_LARGE
	heal_fixed_row.add_child(_awakening_heal_fixed_spin)
	_awakening_heal_fixed_slider.value_changed.connect(_on_paired_value_changed.bind(_awakening_heal_fixed_spin, "awakening_heal"))
	_awakening_heal_fixed_spin.value_changed.connect(_on_paired_value_changed.bind(_awakening_heal_fixed_slider, "awakening_heal"))
	_awakening_heal_fixed_preview_label = Label.new()
	_awakening_heal_fixed_preview_label.name = "AwakeningHealFixedPreviewLabel"
	_awakening_heal_block.add_child(_awakening_heal_fixed_preview_label)

	var heal_percent_row := HBoxContainer.new()
	_awakening_heal_block.add_child(heal_percent_row)
	var heal_percent_caption := Label.new()
	heal_percent_caption.text = tr("回復割合(%)")
	heal_percent_row.add_child(heal_percent_caption)
	_awakening_heal_percent_slider = HSlider.new()
	_awakening_heal_percent_slider.name = "AwakeningHealPercentSlider"
	_awakening_heal_percent_slider.min_value = 0.0
	_awakening_heal_percent_slider.max_value = 100.0
	_awakening_heal_percent_slider.step = 0.1
	_awakening_heal_percent_slider.custom_minimum_size = SLIDER_MIN_SIZE
	_awakening_heal_percent_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heal_percent_row.add_child(_awakening_heal_percent_slider)
	_awakening_heal_percent_spin = SpinBox.new()
	_awakening_heal_percent_spin.name = "AwakeningHealPercentSpin"
	_awakening_heal_percent_spin.min_value = 0.0
	_awakening_heal_percent_spin.max_value = 100.0
	_awakening_heal_percent_spin.step = 0.1
	_awakening_heal_percent_spin.custom_minimum_size = STAT_SPIN_MIN_SIZE_DEFAULT
	heal_percent_row.add_child(_awakening_heal_percent_spin)
	_awakening_heal_percent_slider.value_changed.connect(_on_paired_value_changed.bind(_awakening_heal_percent_spin, "awakening_heal"))
	_awakening_heal_percent_spin.value_changed.connect(_on_paired_value_changed.bind(_awakening_heal_percent_slider, "awakening_heal"))
	_awakening_heal_percent_preview_label = Label.new()
	_awakening_heal_percent_preview_label.name = "AwakeningHealPercentPreviewLabel"
	_awakening_heal_block.add_child(_awakening_heal_percent_preview_label)

	_awakening_remove_heal_button = Button.new()
	_awakening_remove_heal_button.name = "AwakeningRemoveHealButton"
	_awakening_remove_heal_button.text = tr("このHP回復を削除")
	_awakening_remove_heal_button.theme_type_variation = RBMUiTheme.VARIATION_SECONDARY_BUTTON
	_awakening_remove_heal_button.pressed.connect(_on_awakening_remove_heal_pressed)
	_awakening_heal_block.add_child(_awakening_remove_heal_button)

func _on_awakening_add_buff_pressed() -> void:
	_awakening_has_buff = true
	_refresh_awakening_toggle_visibility()
	_refresh_awakening_previews()

func _on_awakening_remove_buff_pressed() -> void:
	_awakening_has_buff = false
	_refresh_awakening_toggle_visibility()

func _on_awakening_add_heal_pressed() -> void:
	_awakening_has_heal = true
	_refresh_awakening_toggle_visibility()
	_refresh_awakening_previews()

func _on_awakening_remove_heal_pressed() -> void:
	_awakening_has_heal = false
	_refresh_awakening_toggle_visibility()

func _refresh_awakening_toggle_visibility() -> void:
	_awakening_add_buff_button.visible = not _awakening_has_buff
	_awakening_buff_block.visible = _awakening_has_buff
	_awakening_add_heal_button.visible = not _awakening_has_heal
	_awakening_heal_block.visible = _awakening_has_heal

func _on_awakening_heal_mode_selected(index: int) -> void:
	var percent_mode := index == 1
	_awakening_heal_fixed_slider.editable = not percent_mode
	_awakening_heal_fixed_spin.editable = not percent_mode
	_awakening_heal_percent_slider.editable = percent_mode
	_awakening_heal_percent_spin.editable = percent_mode
	_show_heal_rows(_awakening_heal_fixed_spin, _awakening_heal_fixed_preview_label, _awakening_heal_percent_spin, _awakening_heal_percent_preview_label, percent_mode)

func _on_paired_value_changed(v: float, paired: Range, preview_key: String) -> void:
	if _syncing:
		return
	_syncing = true
	paired.value = v
	_syncing = false
	match preview_key:
		"attack":
			_refresh_attack_preview()
		"self_heal":
			_refresh_self_heal_preview()
		"atk_buff":
			_refresh_atk_buff_preview()
		"awakening_buff", "awakening_heal":
			_refresh_awakening_previews()

# ---------------------------------------------------------------------------
# open / close
# ---------------------------------------------------------------------------

## §5〜§10「その場で作る」——常にここから開始する。draft.can_add_skill()が
## falseの場合は呼び出し元が「＋作る」ボタン自体を無効化しておくべきだが、
## 念のためここでも二重に防御する（無条件で作成しない）。
func open_for_new(title: String = "") -> void:
	if not draft.can_add_skill():
		return
	_editing_skill_id = ""
	# 覚醒編集セッション(lock_to_awakening_type())からの持ち越しを解除する
	# ——新規作成は常に4種類すべてから自由に選べる状態で始まる。
	for i in range(3):
		_type_option.set_item_disabled(i, false)
	_type_option.get_parent().visible = true
	# GDScriptのデフォルト引数値は定数式に限られるためtr()を直接は書けない
	# ——空文字を「未指定」の目印にし、ここで初めてtr()を評価する。
	_title_label.text = title if not title.is_empty() else tr("行動を作る")
	_load_from_skill({"name": "", "type": ATTACK, "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	visible = true

func open_for_editing(skill_id: String, title: String = "") -> void:
	var skill := draft.find_skill(skill_id)
	if skill.is_empty():
		return
	_editing_skill_id = skill_id
	_type_option.get_parent().visible = true
	_title_label.text = title if not title.is_empty() else tr("行動を編集")
	_load_from_skill(skill)
	visible = true

## 覚醒の型を種類一覧で選択可能にするかどうか。既定は不可(_build_ui()参照)
## ——呼び出し元が新規の「攻撃を追加する」フロー限定でtrueを渡す。性能編集/
## ランダム候補作成の既存呼び出し元は一切呼ばないため、常に不可のまま
## （既存の3型の動作に一切影響しない）。
func set_awakening_type_available(available: bool) -> void:
	_type_option.set_item_disabled(TYPE_IDS.find(AWAKENING), not available)

## 覚醒専用のオープン処理——draft.skillsを経由しない（覚醒はskill_idを持たず
## draft.awakeningという独立フィールドへ保存されるため、open_for_new()/
## open_for_editing()とは別の専用エントリポイントを持つ）。呼び出し元は
## current_action_data()の結果({"type":"awakening","buff":...,"heal":...})
## を見て、自分でdraft.set_awakening()を呼ぶこと——このフォーム自身は
## draft.awakeningへ一切書き込まない（常にshow_save_cancel_buttons=falseの
## 文脈でのみ使う想定、他の3型のようなsavedシグナル発行は行わない）。
## `awakening`は新規作成なら{}、編集なら現在のdraft.awakeningをそのまま渡す。
func open_for_awakening(awakening: Dictionary, title: String = "") -> void:
	_editing_skill_id = ""
	_title_label.text = title if not title.is_empty() else tr("覚醒の設定")
	set_awakening_type_available(true)
	_type_option.select(TYPE_IDS.find(AWAKENING))
	lock_to_awakening_type()
	_name_edit.text = ""
	var buff: Dictionary = awakening.get("buff", {})
	_awakening_has_buff = not buff.is_empty()
	_awakening_buff_multiplier_spin.value = float(buff.get("buff_multiplier", 1.0))
	_awakening_buff_duration_spin.value = float(buff.get("duration_turns", 1))
	var heal: Dictionary = awakening.get("heal", {})
	_awakening_has_heal = not heal.is_empty()
	_awakening_heal_mode_option.select(0 if str(heal.get("heal_mode", "fixed")) == "fixed" else 1)
	_awakening_heal_fixed_spin.value = float(heal.get("heal_fixed_amount", 0))
	_awakening_heal_percent_spin.value = float(heal.get("heal_percent", 0.0))
	_on_awakening_heal_mode_selected(_awakening_heal_mode_option.selected)
	_refresh_awakening_toggle_visibility()
	_on_type_selected(_type_option.selected)
	_refresh_awakening_previews()
	visible = true

func _load_from_skill(skill: Dictionary) -> void:
	var action_name := str(skill.get("name", ""))
	# 上限ができる前に保存した長い名前は、そのまま出す（開いただけで短くしない）
	_name_edit.max_length = maxi(RBMCreatorDraft.MAX_SKILL_NAME_LENGTH, action_name.length())
	_name_edit.text = action_name
	# 空のままなら「無名」（英語 Nameless）になることを、入力欄の薄い文字で見せる（開いた時の言語で）
	_name_edit.placeholder_text = RBMCreatorDraft.default_name()
	var type_id := str(skill.get("type", ATTACK))
	_type_option.select(TYPE_IDS.find(type_id))
	_attack_target_option.select(0 if str(skill.get("target", "single")) == "single" else 1)
	var attribute_index: int = RBMDefinitionLoader.VALID_ATTRIBUTES.find(str(skill.get("attribute", "NEUTRAL")))
	_attack_attribute_option.select(maxi(0, attribute_index))
	_attack_multiplier_spin.value = float(skill.get("atk_multiplier", 1.0))
	_self_heal_mode_option.select(0 if str(skill.get("heal_mode", "fixed")) == "fixed" else 1)
	_self_heal_fixed_spin.value = float(skill.get("heal_fixed_amount", 0))
	_self_heal_percent_spin.value = float(skill.get("heal_percent", 0.0))
	_atk_buff_multiplier_spin.value = float(skill.get("buff_multiplier", 1.0))
	_atk_buff_duration_spin.value = float(skill.get("duration_turns", 1))
	_on_type_selected(_type_option.selected)
	_on_heal_mode_selected(_self_heal_mode_option.selected)
	_refresh_all_previews()

func _on_type_selected(index: int) -> void:
	var type_id: String = TYPE_IDS[index]
	_name_row.visible = type_id != AWAKENING
	_attack_fields.visible = type_id == ATTACK
	_self_heal_fields.visible = type_id == SELF_HEAL
	_atk_buff_fields.visible = type_id == ATK_SELF_BUFF
	_awakening_fields.visible = type_id == AWAKENING
	type_changed.emit(type_id)

## 覚醒の編集セッション中、他の3型へ誤って切り替わらないようにする
## （新規作成フローでは呼ばない——そちらは種類選択自体が自由でよい）。
func lock_to_awakening_type() -> void:
	for i in range(3):
		_type_option.set_item_disabled(i, true)
	_type_option.get_parent().visible = false  # 覚醒しか選べないので「種類」の行は出さない

func _on_heal_mode_selected(index: int) -> void:
	var percent_mode := index == 1
	_self_heal_fixed_slider.editable = not percent_mode
	_self_heal_fixed_spin.editable = not percent_mode
	_self_heal_percent_slider.editable = percent_mode
	_self_heal_percent_spin.editable = percent_mode
	_show_heal_rows(_self_heal_fixed_spin, _self_heal_fixed_preview_label, _self_heal_percent_spin, _self_heal_percent_preview_label, percent_mode)

func _on_cancel_pressed() -> void:
	visible = false
	cancelled.emit()

## 新規作成時はdraft.add_skill()を呼び新しいskill_idを発行、編集時は
## draft.update_skill()でskill_idを変えずに中身だけ更新する——どちらも
## RBMCreatorDraft側の既存APIをそのまま使うだけで、保存形式・Clear Check・
## MAX_SKILLS判定は無改修。
func _on_save_pressed() -> void:
	var data := _editor_action_data()
	if _editing_skill_id.is_empty():
		var new_id := draft.add_skill(data)
		if new_id.is_empty():
			return  # MAX_SKILLS上限（呼び出し元のボタン無効化をすり抜けた場合の防御）
		visible = false
		saved.emit(new_id)
	else:
		draft.update_skill(_editing_skill_id, data)
		visible = false
		saved.emit(_editing_skill_id)

func _editor_action_data() -> Dictionary:
	var type_id: String = TYPE_IDS[_type_option.selected]
	# 名前を空（空白だけを含む）のままにしたら「無名」（英語 Nameless）にする（2026-12-08 ユーザー「わざわざつけるのだるい人がいる」）
	var action_name := _name_edit.text if not _name_edit.text.strip_edges().is_empty() else RBMCreatorDraft.default_name()
	var data := {"name": action_name, "type": type_id}
	match type_id:
		ATTACK:
			data["target"] = "single" if _attack_target_option.selected == 0 else "all"
			data["attribute"] = str(RBMDefinitionLoader.VALID_ATTRIBUTES[_attack_attribute_option.selected])
			data["atk_multiplier"] = _attack_multiplier_spin.value
		SELF_HEAL:
			data["heal_mode"] = "fixed" if _self_heal_mode_option.selected == 0 else "percent"
			data["heal_fixed_amount"] = mini(int(_self_heal_fixed_spin.value), RBMCreatorDraft.HEAL_FIXED_MAX)
			data["heal_percent"] = _self_heal_percent_spin.value
		ATK_SELF_BUFF:
			data["buff_multiplier"] = _atk_buff_multiplier_spin.value
			data["duration_turns"] = int(_atk_buff_duration_spin.value)
		AWAKENING:
			if _awakening_has_buff:
				data["buff"] = {"buff_multiplier": _awakening_buff_multiplier_spin.value, "duration_turns": int(_awakening_buff_duration_spin.value)}
			else:
				data["buff"] = {}
			if _awakening_has_heal:
				data["heal"] = {
					"heal_mode": "fixed" if _awakening_heal_mode_option.selected == 0 else "percent",
					"heal_fixed_amount": mini(int(_awakening_heal_fixed_spin.value), RBMCreatorDraft.HEAL_FIXED_MAX),
					"heal_percent": _awakening_heal_percent_spin.value,
				}
			else:
				data["heal"] = {}
	return data

# ---------------------------------------------------------------------------
# live previews
# ---------------------------------------------------------------------------

func _refresh_all_previews() -> void:
	_refresh_attack_preview()
	_refresh_self_heal_preview()
	_refresh_atk_buff_preview()

func _refresh_attack_preview() -> void:
	var skill := {"atk_multiplier": _attack_multiplier_spin.value}
	_attack_preview_label.text = tr("基準ダメージ: %d") % draft.baseline_attack_damage(skill)

func _refresh_self_heal_preview() -> void:
	var fixed_skill := {"heal_mode": "fixed", "heal_fixed_amount": int(_self_heal_fixed_spin.value)}
	_self_heal_fixed_preview_label.text = tr("最大HPの%.1f%%相当") % draft.heal_percent_of_current_max_hp(fixed_skill)
	var percent_skill := {"heal_mode": "percent", "heal_percent": _self_heal_percent_spin.value}
	_self_heal_percent_preview_label.text = tr("%d HP回復") % draft.resolved_heal_amount(percent_skill)

func _refresh_atk_buff_preview() -> void:
	var skill := {"buff_multiplier": _atk_buff_multiplier_spin.value}
	_atk_buff_preview_label.text = tr("強化後ATK: %d") % draft.buffed_atk_preview(skill)

## 覚醒の自己強化/HP回復プレビュー——draft.buffed_atk_preview()/resolved_
## heal_amount()等、標準ATK自己強化/自己回復と全く同じ計算関数を再利用する。
func _refresh_awakening_previews() -> void:
	var buff_skill := {"buff_multiplier": _awakening_buff_multiplier_spin.value}
	_awakening_buff_preview_label.text = str(draft.buffed_atk_preview(buff_skill))
	var fixed_skill := {"heal_mode": "fixed", "heal_fixed_amount": int(_awakening_heal_fixed_spin.value)}
	_awakening_heal_fixed_preview_label.text = tr("%d を回復（最大HPの%.1f%%）") % [int(_awakening_heal_fixed_spin.value), draft.heal_percent_of_current_max_hp(fixed_skill)]
	var percent_skill := {"heal_mode": "percent", "heal_percent": _awakening_heal_percent_spin.value}
	_awakening_heal_percent_preview_label.text = tr("最大HPの%s%%（%d）を回復") % [RBMCreatorStep4Actions.percent_text(_awakening_heal_percent_spin.value).trim_suffix("%"), draft.resolved_heal_amount(percent_skill)]

