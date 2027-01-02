extends GutTest

## RPG BOSS MAKER — Creator UI再設計 §10（実装指示書 §12〜§15）:
## STEP1（基本設定）/STEP2（能力）/新STEP4（攻略パーティ）/新STEP5（使用可能
## スキル）のカードUI化。
##
## 「入力フォームを常時見せる」のではなく「現在の完成状態をカードで見せ、
## 必要な時だけ編集する」——4画面とも、①通常表示はカードの要約のみ
## ②「編集」を押した時だけ入力コントロールを展開③決定でDraftへ反映④
## キャンセルで編集開始時点の値を維持、という共通パターンを実UIの実信号
## 経路（ボタン.pressed.emit()、テスト専用の直接API呼び出しではない）で
## 検証する。機能・保存形式・Battle仕様は一切変更していない——変更対象は
## Creator STEP1/2/4/5のUI構造のみ。
##
## test_rbm_realplay1/2/3_ui_polish.gdと同じ既存の確立済み手法（実際に
## RBMGameRootをインスタンス化し、Godot自身のレイアウト計算・実シグナル
## 経路を経た本物のControl.text/value/visibleだけを検証する）を踏襲する。
const TEST_DIR := "user://bossmaker_test_step10_card_ui/stages"
const HEADLESS_WINDOW_SIZE := Vector2(1280, 720)

func before_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR)

func after_each() -> void:
	_remove_recursive(TEST_DIR)
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	await get_tree().process_frame

func _remove_recursive(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if entry != "." and entry != "..":
			var full := path + "/" + entry
			if dir.current_is_dir():
				_remove_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)

func _btn(node: Node, button_name: String) -> Button:
	var found: Button = node.find_child(button_name, true, false)
	assert_not_null(found, "expected a real Button node named %s under %s" % [button_name, node])
	return found

func _label(node: Node, label_name: String) -> Label:
	var found := node.find_child(label_name, true, false) as Label
	assert_not_null(found, "expected a real Label node named %s under %s" % [label_name, node])
	return found

func _all_label_texts(node: Node) -> Array[String]:
	var texts: Array[String] = []
	for found in node.find_children("*", "Label", true, false):
		texts.append((found as Label).text)
	return texts

func _number_after_colon(text: String) -> int:
	return text.get_slice("：", 1).to_int()

func _make_root() -> RBMGameRoot:
	get_tree().root.size = Vector2i(HEADLESS_WINDOW_SIZE.x, HEADLESS_WINDOW_SIZE.y)
	var root := RBMGameRoot.new()
	add_child_autoqfree(root)
	await get_tree().process_frame
	await get_tree().process_frame
	return root

func _new_creator_main() -> RBMCreatorMain:
	var root := await _make_root()
	_btn(root, "CreateModeButton").pressed.emit()
	await get_tree().process_frame
	_btn(root.creator_entry, "NewBossButton").pressed.emit()
	await get_tree().process_frame
	_btn(root.creator_entry, "ChooseSimpleModeButton").pressed.emit()
	await get_tree().process_frame
	return root.creator_entry.main

# =============================================================================
# §12 STEP1 基本設定 — 必須UIテスト
# =============================================================================

func test_step1_initial_card_display_shows_placeholder_when_name_is_empty() -> void:
	var main := await _new_creator_main()
	var step1: RBMCreatorStep1Basic = main._step_views[0]
	assert_true(step1._name_normal_row.visible, "sanity: normal display must be showing on a fresh screen")
	assert_false(step1._name_edit_row.visible, "the input row must not be shown until 編集 is pressed")
	# 2026-12-08: 新しいボスは最初から「無名」（名前を付けなくても進める）
	assert_eq(step1._name_display_label.text, "無名")
	assert_eq(step1._edit_name_button.text, "編集")
	# 名前の無い古い保存データ（空の名前）は、今までどおり「まだ設定されていません」
	step1.set_boss_name("")
	assert_eq(step1._name_display_label.text, "まだ設定されていません")
	assert_eq(step1._edit_name_button.text, "名前を決める")

func test_step1_edit_name_button_opens_the_input_row() -> void:
	var main := await _new_creator_main()
	var step1: RBMCreatorStep1Basic = main._step_views[0]
	_btn(step1, "EditNameButton").pressed.emit()
	await get_tree().process_frame
	assert_true(step1._name_edit_row.visible, "入力欄はEditNameButtonを押した時だけ展開される")
	assert_false(step1._name_normal_row.visible)

func test_step1_confirm_name_commits_to_draft_and_returns_to_card_display() -> void:
	var main := await _new_creator_main()
	var step1: RBMCreatorStep1Basic = main._step_views[0]
	_btn(step1, "EditNameButton").pressed.emit()
	await get_tree().process_frame
	step1._name_edit.text = "黒炎竜ヴァルガス"
	_btn(step1, "ConfirmNameButton").pressed.emit()
	await get_tree().process_frame
	assert_eq(main.draft.boss_name, "黒炎竜ヴァルガス", "決定でDraftへ反映されること")
	assert_false(step1._name_edit_row.visible, "決定後は通常表示へ戻ること")
	assert_true(step1._name_normal_row.visible)
	assert_eq(step1._name_display_label.text, "黒炎竜ヴァルガス")
	assert_eq(step1._edit_name_button.text, "編集")

func test_step1_cancel_name_edit_discards_the_typed_text() -> void:
	var main := await _new_creator_main()
	var step1: RBMCreatorStep1Basic = main._step_views[0]
	step1.set_boss_name("初期名")
	_btn(step1, "EditNameButton").pressed.emit()
	await get_tree().process_frame
	step1._name_edit.text = "書き換え中の名前"
	_btn(step1, "CancelNameButton").pressed.emit()
	await get_tree().process_frame
	assert_eq(main.draft.boss_name, "初期名", "キャンセルでDraftは変更されないこと")
	assert_eq(step1._name_display_label.text, "初期名", "カード表示も元の値のままであること")
	assert_false(step1._name_edit_row.visible)

func test_step1_appearance_card_reflects_the_current_selection() -> void:
	var main := await _new_creator_main()
	var step1: RBMCreatorStep1Basic = main._step_views[0]
	assert_not_null(step1._appearance_preview_aspect, "将来のTextureRectを収めるAspectRatioContainerが存在すること")
	assert_not_null(step1._appearance_preview_surface, "プレビュー内容を差し替えるためのsurfaceが存在すること")
	assert_true(step1._appearance_preview_swatch.get_parent() == step1._appearance_preview_surface)
	assert_true(step1._appearance_preview_surface.get_parent() == step1._appearance_preview_aspect)
	# 2026-12-21（試作 03）: 15体のシールの一覧の右に、選んだボスの戦闘の姿（244×192）
	assert_true(step1._appearance_preview_aspect.custom_minimum_size.y >= 192.0, "横長の細い帯ではなく、立ち絵を表示できる十分な高さを確保すること")
	assert_eq(step1._seals.size(), RBMCreatorAppearanceCatalog.all().size(), "全部のボスのシールがあること")
	assert_eq(step1._appearance_preview_label.text, "（未選択）", "sanity: starts unselected")
	var aspect_before := step1._appearance_preview_aspect
	var surface_before := step1._appearance_preview_surface

	main.open_appearance_picker()
	await get_tree().process_frame
	main._appearance_picker.confirmed.emit("appearance_dragon")
	await get_tree().process_frame
	assert_eq(main.draft.appearance_id, "appearance_dragon")
	assert_eq(step1._appearance_preview_label.text, "大きな翼を持つ緑の竜", "選択結果の説明がカードへ反映されること")
	for id in step1._seals:
		assert_eq(step1._seals[id].selected, id == "appearance_dragon", "選んだボスのシールだけに枠が付くこと: %s" % id)
	assert_true(step1._appearance_preview_aspect == aspect_before, "外見変更後もプレビュー領域のAspect構造を作り直さないこと")
	assert_true(step1._appearance_preview_surface == surface_before, "外見変更後も将来の画像差し替え先surfaceを維持すること")
	assert_not_null(step1._appearance_preview_swatch.texture, "Selected appearance has real sprite artwork")
	assert_eq(step1._appearance_preview_swatch.texture.resource_path, RBMVisualAssets.frame_path("dragon", 0))

## 2026-12-08: 英語では見本（400）と「Change Appearance」・名前の入力中の行（360 の欄）が中央の枠より広く、カードが約77ドット
## 右へ出て BOSS PROFILE に重なっていた。日本語は今までの見た目（見本 400×300・カードの右端）のまま、英語も同じ右端に収まり、
## 名前の入力中もカードが広がらない（日本語も前は入力中に約57ドット広がっていた）。
## 2026-12-21（試作 03）: 左にカセットとプロフィール、右に名前と外見のカード。日本語でも英語でも、カードは左の欄に重ならず
## 画面の右に収まり、名前の入力中もカードが広がらない。
func test_step1_cards_keep_clear_of_the_boss_profile_in_both_languages() -> void:
	var rects := {}
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		var main := await _new_creator_main()
		var step1: RBMCreatorStep1Basic = main._step_views[0]
		for i in range(3):
			await get_tree().process_frame
		var name_card := step1.find_child("NameCard", true, false) as Control
		var profile_right := main._boss_profile_panel.get_global_rect().end.x
		var card_rect := name_card.get_global_rect()
		assert_eq(step1._appearance_card.get_global_rect().end.x, card_rect.end.x, "%s: both cards share the right edge" % locale)
		assert_eq(step1._appearance_card.get_global_rect().position.x, card_rect.position.x, "%s: both cards share the left edge" % locale)
		assert_gte(card_rect.position.x, profile_right + 16.0, "%s: the cards keep a gap after the cassette and the profile" % locale)
		assert_lte(card_rect.end.x, HEADLESS_WINDOW_SIZE.x - 16.0, "%s: the cards stay inside the screen" % locale)
		assert_gte(step1._appearance_preview_aspect.size.y, 190.0, "%s: the preview stays tall enough for the art" % locale)
		assert_lte(step1._appearance_button.get_global_rect().end.x, card_rect.end.x, "%s: the button stays on the card" % locale)
		_btn(step1, "EditNameButton").pressed.emit()
		for i in range(3):
			await get_tree().process_frame
		assert_eq(name_card.get_global_rect(), card_rect, "%s: typing a name does not change the card" % locale)
		assert_gte(step1._name_edit.size.x, 240.0, "%s: the name field keeps a usable width" % locale)
		rects[locale] = card_rect
	assert_eq(rects["en"], rects["ja"], "English uses the same frame as Japanese")
	TranslationServer.set_locale("ja")

func test_step1_appearance_change_button_opens_the_existing_picker() -> void:
	var main := await _new_creator_main()
	var step1: RBMCreatorStep1Basic = main._step_views[0]
	assert_eq(step1._appearance_button.text, "動きを見て選ぶ")
	_btn(step1, "AppearanceButton").pressed.emit()
	await get_tree().process_frame
	assert_true(main._appearance_picker.visible, "「変更」を押した時だけ既存の外見候補選択UIを開く")
	assert_false(main._steps_root.visible)
	main._appearance_picker.cancelled.emit()
	await get_tree().process_frame
	assert_true(main._steps_root.visible, "キャンセルでカード表示（STEP画面）へ戻ること")

# =============================================================================
# §13 STEP2 能力 — 必須UIテスト
# =============================================================================

func test_step2_current_stats_are_shown_in_the_editor() -> void:
	var main := await _new_creator_main()
	var step2: RBMCreatorStep2Stats = main._step_views[1]
	step2.set_hp(5000)
	step2.set_atk(180)
	step2.set_spd(120)
	step2.toggle_weak("FIRE")
	step2.toggle_resist("ICE")
	assert_true(step2._hp_spin.value == 5000.0)
	assert_true(step2._atk_spin.value == 180.0)
	assert_true(step2._spd_spin.value == 120.0)
	assert_true(step2._weak_buttons["FIRE"].button_pressed)
	assert_true(step2._resist_buttons["ICE"].button_pressed)

func test_step2_unset_attributes_are_unselected_in_editor() -> void:
	var main := await _new_creator_main()
	main.go_to_step(2)
	var step2: RBMCreatorStep2Stats = main._step_views[1]
	for attr in RBMDefinitionLoader.VALID_ATTRIBUTES:
		assert_false(step2._weak_buttons[attr].button_pressed)
		assert_false(step2._resist_buttons[attr].button_pressed)

func test_step2_stat_controls_are_available_without_edit_button() -> void:
	var main := await _new_creator_main()
	var step2: RBMCreatorStep2Stats = main._step_views[1]
	assert_null(step2.find_child("EditStatsButton", true, false))
	await get_tree().process_frame
	assert_true(step2._edit_panel.visible, "最初からSlider/SpinBox/属性ボタンが展開される")
	assert_null(step2.find_child("StatsNormalDisplay", true, false))

func test_step2_hp_atk_spd_and_attributes_apply_without_confirm() -> void:
	var main := await _new_creator_main()
	var step2: RBMCreatorStep2Stats = main._step_views[1]
	assert_null(step2.find_child("EditStatsButton", true, false))
	await get_tree().process_frame

	step2._hp_spin.value = 3000
	step2._atk_spin.value = 150
	step2._spd_spin.value = 80
	_btn(step2, "Weak_FIRE").pressed.emit()
	_btn(step2, "Resist_ICE").pressed.emit()
	await get_tree().process_frame
	# 変更時にDraftへ反映されること。
	assert_eq(main.draft.hp, 3000, "入力直後に反映")

	assert_null(step2.find_child("ConfirmStatsButton", true, false))
	await get_tree().process_frame
	assert_eq(main.draft.hp, 3000)
	assert_eq(main.draft.atk, 150)
	assert_eq(main.draft.spd, 80)
	assert_true(main.draft.weak_attributes.has("FIRE"))
	assert_true(main.draft.resist_attributes.has("ICE"))
	assert_true(step2._edit_panel.visible, "変更後も編集を継続できる")

func test_step2_navigation_retains_all_immediate_changes() -> void:
	var main := await _new_creator_main()
	var step2: RBMCreatorStep2Stats = main._step_views[1]
	step2.set_hp(999)
	step2.set_atk(88)
	step2.set_spd(11)
	step2.toggle_weak("WIND")

	assert_null(step2.find_child("EditStatsButton", true, false))
	await get_tree().process_frame
	step2._hp_spin.value = 88888
	step2._atk_spin.value = 1
	step2._spd_spin.value = 1
	_btn(step2, "Weak_WIND").pressed.emit()  # un-toggle it while editing
	_btn(step2, "Resist_LIGHTNING").pressed.emit()
	await get_tree().process_frame

	main.go_to_step(3)
	main.go_to_step(2)
	await get_tree().process_frame
	assert_eq(main.draft.hp, 88888, "工程を離れて戻っても即時反映値を保持")
	assert_eq(main.draft.atk, 1)
	assert_eq(main.draft.spd, 1)
	assert_false(main.draft.weak_attributes.has("WIND"))
	assert_true(main.draft.resist_attributes.has("LIGHTNING"))

# =============================================================================
# §14 新STEP4 攻略パーティ — 必須UIテスト
# =============================================================================

## 2026-12-21（パソコンとカセットの世界、試作 13・13b）: 上に編成の4つのカード（FormationSlot_%d、空きは EmptySlot_%d）、
## 左下に「控え」（編成に入っていない人だけ、SelectCharacterButton_%s）、右下に選んだ人の札（StatusEditButton
## 「ステータス編集」／RemoveCharacterButton_%s「編成から外す」）。控えの人は、空きがあれば押すだけで入る。
## 編成の仕様（1〜4人・重複なし）は変えていない。
func test_step4_members_stand_in_the_formation_and_the_others_wait_on_the_bench() -> void:
	var main := await _new_creator_main()
	main.go_to_step(main.party_step())
	await get_tree().process_frame
	var step4: RBMCreatorStep5Party = main._step_views[3]
	step4.toggle_character("hero")
	step4.toggle_character("butler")
	await get_tree().process_frame
	assert_not_null(step4.find_child("FormationSprite_0", true, false), "1人目が編成に並ぶこと")
	assert_not_null(step4.find_child("FormationSprite_1", true, false), "2人目が編成に並ぶこと")
	assert_null(step4.find_child("FormationSprite_2", true, false), "編成に入っていない枠には誰も立たないこと")
	assert_not_null(step4.find_child("EmptySlot_2", true, false), "空きの枠を示すこと")
	for id in RBMDefinitionLoader.KNOWN_ALLY_PATHS.keys():
		assert_eq(step4.find_child("SelectCharacterButton_%s" % id, true, false) == null, main.draft.party_character_ids.has(id), "%s: 控えにいるのは編成に入っていない人だけ" % id)
	assert_eq(_label(step4, "PartyCountLabel").text, "2 / 4人")

func test_step4_with_a_full_party_a_bench_tile_shows_that_character_without_changing_the_draft() -> void:
	var main := await _new_creator_main()
	main.go_to_step(main.party_step())
	await get_tree().process_frame
	var step4: RBMCreatorStep5Party = main._step_views[3]
	for id in ["hero", "healer", "samurai", "tank"]:
		step4.toggle_character(id)
	await get_tree().process_frame
	var before := main.draft.full_authoring_snapshot()
	_btn(step4, "SelectCharacterButton_butler").pressed.emit()
	await get_tree().process_frame
	assert_eq(_label(step4, "SheetName").text, "老執事")
	assert_true(_btn(step4, "AddCharacterButton").is_visible_in_tree())
	assert_true(_btn(step4, "StatusEditButton").disabled, "編成に入っていない人のステータス編集は押せないこと")
	assert_eq(main.draft.full_authoring_snapshot(), before, "選んで眺めるだけでDraftを変更しないこと")

func test_step4_a_bench_tile_adds_that_character_right_away_while_there_is_room() -> void:
	var main := await _new_creator_main()
	main.go_to_step(main.party_step())
	await get_tree().process_frame
	var step4: RBMCreatorStep5Party = main._step_views[3]
	# 誰も入っていない時の人物の札は勇者。「編成に入れる」でも入る
	assert_eq(_btn(step4, "AddCharacterButton").text, "編成に入れる")
	_btn(step4, "AddCharacterButton").pressed.emit()
	await get_tree().process_frame
	assert_eq(main.draft.party_character_ids, ["hero"], "「編成に入れる」でその場でDraftへ入ること")
	_btn(step4, "SelectCharacterButton_butler").pressed.emit()
	await get_tree().process_frame
	assert_eq(main.draft.party_character_ids, ["hero", "butler"], "控えの人を押すと空きへ入ること")
	assert_eq(step4.selected_character_id(), "butler")
	assert_null(step4.find_child("SelectCharacterButton_butler", true, false), "入った人は控えからいなくなること")
	assert_null(step4.find_child("AddCharacterButton", true, false), "入った人には「編成に入れる」を出さないこと")
	assert_not_null(step4.find_child("RemoveCharacterButton_butler", true, false), "入った人には「編成から外す」が出ること")
	assert_false(_btn(step4, "StatusEditButton").disabled, "入った人はステータス編集を押せること")
	assert_not_null(step4.find_child("FormationSprite_1", true, false), "編成に並ぶこと")

func test_step4_party_cap_blocks_a_fifth_member_and_says_why() -> void:
	var main := await _new_creator_main()
	main.go_to_step(main.party_step())
	await get_tree().process_frame
	var step4: RBMCreatorStep5Party = main._step_views[3]
	for id in ["hero", "butler", "healer", "samurai"]:
		_btn(step4, "SelectCharacterButton_%s" % id).pressed.emit()
		await get_tree().process_frame
	assert_eq(main.draft.party_character_ids.size(), RBMDefinitionLoader.MAX_PARTY_SIZE)
	_btn(step4, "SelectCharacterButton_tank").pressed.emit()
	await get_tree().process_frame
	var add := _btn(step4, "AddCharacterButton")
	assert_true(add.disabled, "4人そろったら5人目は入れられないこと")
	assert_eq(add.text, "4人そろっています", "押せない理由を文字で示すこと")
	add.pressed.emit()
	await get_tree().process_frame
	assert_false(main.draft.party_character_ids.has("tank"), "押せない状態で信号が来ても入らないこと（防御的ガード）")
	assert_eq(main.draft.party_character_ids.count("hero"), 1, "重複しないこと")

func test_step4_party_built_in_the_ui_round_trips_through_real_save_and_load() -> void:
	var main := await _new_creator_main()
	main.go_to_step(main.party_step())
	await get_tree().process_frame
	var step4: RBMCreatorStep5Party = main._step_views[3]
	main.draft.boss_name = "編成保存テスト"
	main.draft.hp = 100
	main.draft.atk = 10
	main.draft.spd = 10
	for id in ["hero", "butler"]:
		_btn(step4, "SelectCharacterButton_%s" % id).pressed.emit()
		await get_tree().process_frame
	var save_result := main.press_save_as_new()
	assert_true(bool(save_result.get("ok", false)), "画面で編成したDraftを実ファイル保存できること")
	var loaded := RBMLocalStageRepository.load_stage(str(save_result.get("stage_id", "")))
	assert_true(bool(loaded.get("ok", false)), "保存した実ファイルを読込できること")
	var loaded_draft := RBMCreatorDraft.new()
	loaded_draft.restore_from_saved_dict(loaded.get("draft_data", {}))
	assert_eq(loaded_draft.party_character_ids, ["hero", "butler"], "保存→読込後も編成した順のparty_character_idsを維持すること")

func test_step4_remove_button_removes_from_party() -> void:
	var main := await _new_creator_main()
	main.go_to_step(main.party_step())
	await get_tree().process_frame
	var step4: RBMCreatorStep5Party = main._step_views[3]
	step4.toggle_character("hero")
	await get_tree().process_frame
	_btn(step4, "FormationSlot_0").pressed.emit()
	await get_tree().process_frame
	assert_eq(_btn(step4, "RemoveCharacterButton_hero").text, "編成から外す")
	_btn(step4, "RemoveCharacterButton_hero").pressed.emit()
	await get_tree().process_frame
	assert_false(main.draft.party_character_ids.has("hero"), "「編成から外す」でDraftへ反映されること")
	assert_null(step4.find_child("FormationSprite_0", true, false), "編成から消えること")
	assert_not_null(step4.find_child("AddCharacterButton", true, false), "外した人には「編成に入れる」が戻ること")
	assert_not_null(step4.find_child("SelectCharacterButton_hero", true, false), "外した人は控えに戻ること")

func test_step4_a_character_cannot_appear_twice_in_the_party() -> void:
	var main := await _new_creator_main()
	var step4: RBMCreatorStep5Party = main._step_views[3]
	step4.toggle_character("hero")
	await get_tree().process_frame
	var before_count := main.draft.party_character_ids.size()
	main.draft.add_party_character("hero")  # attempt a duplicate add directly on the draft
	assert_eq(main.draft.party_character_ids.size(), before_count, "重複しないこと（既存のadd_party_character()自身の重複禁止仕様のまま）")
	assert_eq(main.draft.party_character_ids.count("hero"), 1)

## 編成のカードと人物の札は、マスターデータ（調整後の値）から役割・属性・能力を出す（得意技は 2026-12-21 にユーザーの指示で外した）。
func test_step4_cards_show_role_attribute_and_stats_from_real_data() -> void:
	var main := await _new_creator_main()
	main.go_to_step(main.party_step())
	await get_tree().process_frame
	var step4: RBMCreatorStep5Party = main._step_views[3]
	var expected := {"hero": ["攻撃役", "炎"], "butler": ["魔法攻撃役", "氷"], "healer": ["回復役", "雷"], "samurai": ["攻撃役", "風"], "tank": ["防御役", "無"]}
	for id in expected:
		var tile := _btn(step4, "SelectCharacterButton_%s" % id)
		assert_true(_all_label_texts(tile).has(str(expected[id][1])), "%s: 控えの札にも属性 %s" % [id, expected[id][1]])
		tile.pressed.emit()
		await get_tree().process_frame
		var card := _btn(step4, "FormationSlot_0")
		for view in [step4.find_child("CharacterSheet", true, false) as Control, card]:
			var texts := _all_label_texts(view)
			assert_true(texts.any(func(t: String): return t.begins_with(str(expected[id][0]))), "%s: 役割 %s を出すこと" % [id, expected[id][0]])
			assert_true(texts.has(str(expected[id][1])), "%s: 属性 %s を出すこと" % [id, expected[id][1]])
		var master := main.draft.master_character_def(id)
		for key in ["hp", "atk", "spd"]:
			assert_eq(_label(card, "PartyCardStat_%s_%s" % [id, key]).text, str(int(master.get(key, 0))), "%s: %s はマスターデータの値" % [id, key])
		_btn(step4, "RemoveCharacterButton_%s" % id).pressed.emit()
		await get_tree().process_frame

## ステータス編集を開く・閉じる。編成に入っていない人では開かない。
func test_step4_status_edit_opens_over_the_formation_and_closes() -> void:
	var main := await _new_creator_main()
	main.go_to_step(main.party_step())
	await get_tree().process_frame
	var step4: RBMCreatorStep5Party = main._step_views[3]
	step4.toggle_character("hero")
	step4.select_character("butler")
	await get_tree().process_frame
	step4.open_status_sheet()
	await get_tree().process_frame
	assert_false(step4.is_status_sheet_open(), "編成に入っていない人のステータス編集は開かないこと")
	_btn(step4, "FormationSlot_0").pressed.emit()
	_btn(step4, "StatusEditButton").pressed.emit()
	await get_tree().process_frame
	assert_true(step4.is_status_sheet_open(), "「ステータス編集」で開くこと")
	assert_true(_btn(step4, "SkillsTabButton").is_visible_in_tree())
	assert_true(_btn(step4, "PerformanceTabButton").is_visible_in_tree())
	assert_true(_btn(step4, "SkillPowerTabButton").is_visible_in_tree())
	_btn(step4, "StatusEditCloseButton").pressed.emit()
	await get_tree().process_frame
	assert_false(step4.is_status_sheet_open(), "「やめる」で閉じること")
	_btn(step4, "StatusEditButton").pressed.emit()
	await get_tree().process_frame
	_btn(step4, "StatusEditConfirmButton").pressed.emit()
	await get_tree().process_frame
	assert_false(step4.is_status_sheet_open(), "「決定」でも閉じること")

## STEP4 の画面は別のボスを作る・開く時も使い回す（draft の中身だけが入れ替わる）。STEP4 を開いた時は、
## 編成に入っていない人ではなく編成の1人目を見せ、前に開いたままのステータス編集は閉じておく。
func test_step4_opens_on_the_first_party_member_with_the_status_edit_closed() -> void:
	var main := await _new_creator_main()
	var step4: RBMCreatorStep5Party = main._step_views[3]
	# 画面を作った後で編成が入る（保存したボスを開いた時と同じ順）
	main.draft.add_party_character("healer")
	main.draft.add_party_character("tank")
	main.go_to_step(4)
	await get_tree().process_frame
	assert_eq(step4.selected_character_id(), "healer", "編成の1人目を見せること")
	assert_eq(_label(step4, "SheetName").text, "少女")
	# 編成の人を選んでステータス編集を開いたまま、ほかの STEP へ行って戻る
	_btn(step4, "FormationSlot_1").pressed.emit()
	await get_tree().process_frame
	_btn(step4, "StatusEditButton").pressed.emit()
	await get_tree().process_frame
	assert_true(step4.is_status_sheet_open())
	main.go_to_step(3)
	await get_tree().process_frame
	main.go_to_step(4)
	await get_tree().process_frame
	assert_false(step4.is_status_sheet_open(), "STEP4 に戻った時はステータス編集を閉じておくこと")
	assert_eq(step4.selected_character_id(), "tank", "編成の中で選んでいた人はそのまま")
	# 編成に入っていない人を眺めたまま離れ、別のボス（編成の違う下書き）を開いた時
	step4.select_character("butler")
	await get_tree().process_frame
	main.go_to_step(3)
	await get_tree().process_frame
	main.draft.remove_party_character("healer")
	main.draft.remove_party_character("tank")
	main.draft.add_party_character("samurai")
	main.go_to_step(4)
	await get_tree().process_frame
	assert_eq(step4.selected_character_id(), "samurai", "編成に入っていない人を見ていた時は編成の1人目に戻すこと")
	assert_eq(main.draft.party_character_ids, ["samurai"], "見る人を変えるだけで編成は変えないこと")

## 2026-12-10 ユーザーの依頼: 「編成に入れる」を押さなくても、選んだ味方は「空き」を押せば入る。
func test_step4_pressing_an_empty_slot_adds_the_selected_character() -> void:
	var main := await _new_creator_main()
	main.go_to_step(main.party_step())
	await get_tree().process_frame
	var step4: RBMCreatorStep5Party = main._step_views[3]
	step4.toggle_character("hero")
	step4.toggle_character("butler")
	await get_tree().process_frame
	# 控えの人は押すとすぐ入るので、選んだだけの状態は「編成から外す」の直後など
	step4.select_character("tank")
	await get_tree().process_frame
	assert_true(_label(step4, "EmptySlotAddHint_2").is_visible_in_tree(), "編成に入っていない人を選んでいる時は、空きに「押して入れる」を出すこと")
	assert_eq(_label(step4, "EmptySlotAddHint_2").text, "＋ 押して入れる")
	assert_null(step4.find_child("PartyMoveHint", true, false), "入っていない人では「移したい位置」の案内を出さないこと")
	_btn(step4, "EmptySlotButton_3").pressed.emit()
	await get_tree().process_frame
	assert_eq(main.draft.party_character_ids, ["hero", "butler", "tank"], "空きを押すとその場で入ること（前から詰めて並ぶ）")
	assert_eq(step4.selected_character_id(), "tank", "入れた人を選んだままにすること")
	assert_false(_btn(step4, "StatusEditButton").disabled, "入れた人はすぐステータス編集できること")
	assert_not_null(step4.find_child("RemoveCharacterButton_tank", true, false))
	assert_null(step4.find_child("EmptySlotAddHint_3", true, false), "入れた後（編成の人を選んでいる時）は「押して入れる」を出さないこと")
	assert_false(step4.is_move_armed(), "入れた直後は移す状態にしないこと")
	assert_eq(_label(step4, "PartyCountLabel").text, "3 / 4人")
	# 4人そろうと空きの枠（押す所）は無くなる
	step4.select_character("healer")
	await get_tree().process_frame
	_btn(step4, "EmptySlotButton_3").pressed.emit()
	await get_tree().process_frame
	assert_eq(main.draft.party_character_ids, ["hero", "butler", "tank", "healer"])
	assert_null(step4.find_child("EmptySlotButton_3", true, false), "4人そろったら空きの枠は無いこと")
	_btn(step4, "SelectCharacterButton_samurai").pressed.emit()
	await get_tree().process_frame
	step4._on_empty_slot_pressed(0)
	await get_tree().process_frame
	assert_eq(main.draft.party_character_ids.size(), RBMDefinitionLoader.MAX_PARTY_SIZE, "4人そろっていれば5人目は入らないこと（防御的ガード）")
	assert_false(main.draft.party_character_ids.has("samurai"))

## 2026-12-10 ユーザーの依頼: 編成の人を選んでから別の位置を押すと、その位置へ移る（並んだ人とは入れ替え）。
func test_step4_select_a_member_then_press_another_position_to_swap() -> void:
	var main := await _new_creator_main()
	main.go_to_step(main.party_step())
	await get_tree().process_frame
	var step4: RBMCreatorStep5Party = main._step_views[3]
	for id in ["hero", "butler", "healer"]:
		step4.toggle_character(id)
	await get_tree().process_frame
	# 並んだ人を押して選ぶ → 並んだ別の人を押す → 入れ替え
	_btn(step4, "FormationSlot_0").pressed.emit()
	await get_tree().process_frame
	assert_true(step4.is_move_armed(), "編成の人を選ぶと、次に押した位置へ移せること")
	assert_eq(_label(step4, "PartyMoveHint").text, "移したい位置を押してください", "移す時は見出しで次に押す所を示すこと")
	assert_eq(_btn(step4, "FormationSlot_0").self_modulate.a, 1.0, "移す人の枠ははっきり出すこと")
	_btn(step4, "FormationSlot_2").pressed.emit()
	await get_tree().process_frame
	assert_eq(main.draft.party_character_ids, ["healer", "butler", "hero"], "選んだ人と押した位置の人が入れ替わること")
	assert_eq(step4.selected_character_id(), "hero", "移した人を選んだままにすること")
	assert_false(step4.is_move_armed(), "入れ替えた後は移す状態をやめること（続けて押しても入れ替わらない）")
	assert_null(step4.find_child("PartyMoveHint", true, false))
	# 並んだ別の人を押す → その人を選ぶだけ（入れ替えない）
	_btn(step4, "FormationSlot_1").pressed.emit()
	await get_tree().process_frame
	assert_eq(main.draft.party_character_ids, ["healer", "butler", "hero"], "移す状態でない時は押した人を選ぶだけ")
	assert_eq(step4.selected_character_id(), "butler")
	assert_true(step4.is_move_armed(), "並んだ人を押して選ぶと、次に押した位置へ移せること")
	# 選んだ人をもう一度押す → 移すのをやめる
	_btn(step4, "FormationSlot_1").pressed.emit()
	await get_tree().process_frame
	assert_false(step4.is_move_armed(), "選んだ人をもう一度押すと移すのをやめること")
	_btn(step4, "FormationSlot_0").pressed.emit()
	await get_tree().process_frame
	assert_eq(main.draft.party_character_ids, ["healer", "butler", "hero"], "やめた後は押した人を選ぶだけ")
	assert_eq(step4.selected_character_id(), "healer")
	# 選んで（押して）から別の位置 → 入れ替え
	_btn(step4, "FormationSlot_1").pressed.emit()
	await get_tree().process_frame
	assert_eq(main.draft.party_character_ids, ["butler", "healer", "hero"], "並んだ人を押して選び、別の位置を押すと入れ替わること")
	# 編成の人を選んで空きを押す → 最後へ移る
	step4.select_character("hero")
	await get_tree().process_frame
	_btn(step4, "FormationSlot_0").pressed.emit()
	await get_tree().process_frame
	_btn(step4, "EmptySlotButton_3").pressed.emit()
	await get_tree().process_frame
	assert_eq(main.draft.party_character_ids, ["healer", "hero", "butler"], "編成の人を選んで空きを押すと最後へ移ること")
	assert_eq(main.draft.party_character_ids.size(), 3, "移しても顔ぶれ・人数は変わらないこと")
	assert_false(step4.is_move_armed())

## STEP4 を開いた時は編成の1人目を自動で見せるが、その状態で並んだ人を押しても入れ替えない（押した人を見るだけ）。
## 「編成から外す」「ステータス編集」の後も移す状態は残さない。
func test_step4_auto_selection_and_other_actions_do_not_move_anyone() -> void:
	var main := await _new_creator_main()
	var step4: RBMCreatorStep5Party = main._step_views[3]
	main.draft.add_party_character("healer")
	main.draft.add_party_character("tank")
	main.draft.add_party_character("samurai")
	main.go_to_step(4)
	await get_tree().process_frame
	assert_eq(step4.selected_character_id(), "healer")
	assert_false(step4.is_move_armed(), "開いた時の自動の選択では移す状態にしないこと")
	assert_null(step4.find_child("PartyMoveHint", true, false))
	_btn(step4, "FormationSlot_2").pressed.emit()
	await get_tree().process_frame
	assert_eq(main.draft.party_character_ids, ["healer", "tank", "samurai"], "開いてすぐ並んだ人を押しても入れ替えないこと")
	assert_eq(step4.selected_character_id(), "samurai")
	_btn(step4, "StatusEditButton").pressed.emit()
	await get_tree().process_frame
	assert_false(step4.is_move_armed(), "ステータス編集を開いたら移す状態をやめること")
	_btn(step4, "StatusEditCloseButton").pressed.emit()
	await get_tree().process_frame
	_btn(step4, "FormationSlot_0").pressed.emit()
	await get_tree().process_frame
	assert_eq(main.draft.party_character_ids, ["healer", "tank", "samurai"])
	assert_true(step4.is_move_armed())
	_btn(step4, "RemoveCharacterButton_healer").pressed.emit()
	await get_tree().process_frame
	assert_false(step4.is_move_armed(), "外した人は移せないこと")
	assert_eq(main.draft.party_character_ids, ["tank", "samurai"])

## 並べ替えた順は Draft の party_character_ids の順そのもの（保存の形は変えない）。下書きの入れ替え・最後へ移すは、
## 編成に入っていない人・同じ人・最後の人では何もしない。
func test_draft_swap_and_move_to_end_only_reorder_existing_members() -> void:
	var d := RBMCreatorDraft.new()
	for id in ["hero", "butler", "healer"]:
		d.add_party_character(id)
	assert_true(d.swap_party_characters("hero", "healer"))
	assert_eq(d.party_character_ids, ["healer", "butler", "hero"])
	assert_false(d.swap_party_characters("hero", "tank"), "編成に入っていない人とは入れ替えないこと")
	assert_false(d.swap_party_characters("hero", "hero"))
	assert_eq(d.party_character_ids, ["healer", "butler", "hero"])
	assert_true(d.move_party_character_to_end("healer"))
	assert_eq(d.party_character_ids, ["butler", "hero", "healer"])
	assert_false(d.move_party_character_to_end("healer"), "最後の人は動かさないこと")
	assert_false(d.move_party_character_to_end("tank"), "編成に入っていない人は動かさないこと")
	assert_eq(d.party_character_ids, ["butler", "hero", "healer"])

## Creator UI改修（STEP4統合、2026-09-05）: 旧「性能を見る」ボタン
## （ViewPerformanceButton_%s、全画面差し替えの_info_panel）は廃止され、
## カード自体をクリックして選択→下部「選択キャラクター設定」の[性能調整]
## タブへ切り替える方式になった（PerformanceTabButton、常時表示の
## SelectedCharacterTabContent）。
## 2026-10-29 ユーザー確定: SIMPLE でも味方の能力は表示だけでなく編集できる（HARDCORE と同じ編集欄）。
func test_step4_selected_card_opens_editable_performance_from_real_master_data() -> void:
	var main := await _new_creator_main()
	var step4: RBMCreatorStep5Party = main._step_views[3]
	step4.toggle_character("hero")
	await get_tree().process_frame
	assert_null(step4.find_child("ViewPerformanceButton_hero", true, false), "旧「性能を見る」ボタンは廃止されていること")
	step4.select_character("hero")
	await get_tree().process_frame
	_btn(step4, "StatusEditButton").pressed.emit()
	_btn(step4, "PerformanceTabButton").pressed.emit()
	await get_tree().process_frame

	var master := main.draft.master_character_def("hero")
	assert_true(step4.is_status_sheet_open(), "「ステータス編集」で開くこと（2026-10-17 案C）")
	assert_eq(step4._selected_header_label.text, "ステータス編集")
	assert_eq(_label(step4, "StatusEditMemberName_hero").text, "勇者", "左に編成の人が並ぶこと")
	assert_null(step4._tab_content.find_child("CharacterInfoStatsLabel", true, false), "表示だけのラベルではなく編集欄で値を出す")
	for field in ["hp", "atk", "spd", "max_sp"]:
		var spin := step4._tab_content.find_child("AllyStatOverrideSpin_hero_%s" % field, true, false) as SpinBox
		assert_not_null(spin, "SIMPLE でも %s を編集できる" % field)
		assert_eq(int(spin.value), int(master.get(field, 0)), "初期値は標準の値")
	assert_false(_all_label_texts(step4._tab_content).any(func(text: String): return text.contains("DEF")), "存在しないDEFを表示しないこと")
	assert_true(step4._tab_content.find_children("*", "CheckBox", true, false).is_empty(), "強さのタブに使用可能スキルのチェックは混ざらない")
	# 2026-12-29 ユーザーの決定: 技の値は「技の強さ」のタブに分けた
	_btn(step4, "SkillPowerTabButton").pressed.emit()
	await get_tree().process_frame
	assert_false(_all_label_texts(step4._tab_content).any(func(text: String): return text.contains("DEF")), "存在しないDEFを表示しないこと")
	assert_eq(step4._tab_content.find_children("CharacterSkillCard_*", "", true, false).size(), (master.get("skills", []) as Array).size(), "マスターが持つ全スキルだけを表示すること")

	for skill_variant in master.get("skills", []):
		var skill: Dictionary = skill_variant
		var skill_id := str(skill.get("id", ""))
		assert_eq(_label(step4, "SkillNameLabel_%s" % skill_id).text, str(skill.get("display_name", "")))
		assert_not_null(step4.find_child("SkillEffectLabel_%s" % skill_id, true, false), "実在するeffectの説明があること（指を置いた時の説明）")
		var card := step4.find_child("CharacterSkillCard_%s" % skill_id, true, false) as Control
		assert_true(card.tooltip_text.contains(_label(step4, "SkillEffectLabel_%s" % skill_id).text), "指を置くと説明が出ること")
		var attribute_label := step4.find_child("SkillAttributeLabel_%s" % skill_id, true, false) as Label
		if skill.has("attribute"):
			var attribute_id := str(skill.get("attribute", ""))
			assert_eq(attribute_label.text, str(RBMDefinitionLoader.ATTRIBUTE_LABELS.get(attribute_id, attribute_id)))
		else:
			assert_null(attribute_label, "マスターに属性がないスキルへ属性を発明しないこと")

	# 文字の入力欄は無い（数値の欄 SpinBox が中に持つ LineEdit だけ）。
	assert_true(step4._tab_content.find_children("*", "LineEdit", true, false).all(func(edit: Node) -> bool: return edit.get_parent() is SpinBox))
	assert_false(step4._tab_content.find_children("*", "SpinBox", true, false).is_empty(), "SIMPLE でも能力・技の値を編集できる（2026-10-29）")
	assert_true(step4._tab_content.find_children("*", "CheckBox", true, false).is_empty(), "性能のタブに使用可能スキルのチェックは混ざらない")

func test_step4_attack_base_damage_display_matches_real_neutral_unbuffed_battle_log() -> void:
	var main := await _new_creator_main()
	var step4: RBMCreatorStep5Party = main._step_views[3]
	step4.toggle_character("hero")
	await get_tree().process_frame
	step4.select_character("hero")
	step4.open_status_sheet()
	_btn(step4, "SkillPowerTabButton").pressed.emit()
	await get_tree().process_frame
	var effect_label := _label(step4, "SkillEffectLabel_hero_slash")
	var note_label := _label(step4, "SkillEffectNoteLabel_hero_slash")
	assert_true(effect_label.text.begins_with("基礎ダメージ："))
	assert_eq(note_label.text, "属性補正・一時強化前")
	var displayed_damage := _number_after_colon(effect_label.text)

	var hero_master := main.draft.master_character_def("hero")
	var neutral_boss := {"id": "preview_probe", "display_name": "検証ボス", "hp": 100000, "atk": 1, "spd": 1, "skills": [], "normal_action_candidates": []}
	var battle := RBMBattle.new([hero_master], neutral_boss, 1)
	var result := battle._resolve_ally_skill(battle.party[0], "hero_slash", -1)
	assert_eq(displayed_damage, int(result.get("amount", -1)), "性能表示値が同じキャラ・スキルの中立/無強化実Battleログと一致すること")

func test_step4_heal_base_amount_display_matches_real_battle_when_enough_hp_is_missing() -> void:
	var main := await _new_creator_main()
	var step4: RBMCreatorStep5Party = main._step_views[3]
	step4.toggle_character("healer")
	await get_tree().process_frame
	step4.select_character("healer")
	step4.open_status_sheet()
	_btn(step4, "SkillPowerTabButton").pressed.emit()
	await get_tree().process_frame
	var effect_label := _label(step4, "SkillEffectLabel_healer_heal_single")
	assert_true(effect_label.text.begins_with("基本回復量："))
	assert_eq(_label(step4, "SkillEffectNoteLabel_healer_heal_single").text, "対象の不足HPまで")
	var displayed_heal := _number_after_colon(effect_label.text)

	var healer_master := main.draft.master_character_def("healer")
	var hero_master := main.draft.master_character_def("hero")
	var neutral_boss := {"id": "heal_probe", "display_name": "検証ボス", "hp": 100000, "atk": 1, "spd": 1, "skills": [], "normal_action_candidates": []}
	var battle := RBMBattle.new([healer_master, hero_master], neutral_boss, 1)
	battle.party[1].hp = 1
	var result := battle._resolve_ally_skill(battle.party[0], "healer_heal_single", battle.party[1].id)
	assert_eq(displayed_heal, int(result.get("amount", -1)), "不足HPが十分ある時の実Battle回復ログと基本回復量が一致すること")

## Creator UI改修（STEP4統合、2026-09-05）: 「性能を見る→閉じる」という
## 独立した全画面フローが無くなったため、「選択→タブ切替→別カードを選択」
## という新しい流れでも、①内容が正しいキャラクターへ切り替わる②Draft
## そのものは一切変更されない、という既存契約を確認する。
func test_step4_performance_switches_character_shows_real_effects_and_never_changes_draft() -> void:
	var main := await _new_creator_main()
	var step4: RBMCreatorStep5Party = main._step_views[3]
	step4.toggle_character("hero")
	step4.toggle_character("tank")
	await get_tree().process_frame
	var authoring_before := main.draft.full_authoring_snapshot()
	var battle_before := main.draft.battle_content_snapshot()

	step4.select_character("hero")
	step4.open_status_sheet()
	_btn(step4, "SkillPowerTabButton").pressed.emit()
	await get_tree().process_frame
	assert_true(_label(step4, "SkillEffectLabel_hero_flame_wrap").text.contains("1.75倍"))
	assert_eq(_label(step4, "SkillDurationLabel_hero_flame_wrap").text, "効果時間：3ターン")

	# 2026-12-21（試作 14）: ステータス編集の左の札で、別の仲間へ切り替える
	_btn(step4, "StatusEditMember_tank").pressed.emit()
	await get_tree().process_frame
	assert_eq(step4.selected_character_id(), "tank", "別の仲間を選ぶと内容が正しいキャラクターへ切り替わること")
	assert_eq(_label(step4, "StatusEditMemberName_tank").text, "ハンマー使い")
	assert_null(step4.find_child("SkillEffectLabel_hero_flame_wrap", true, false), "前の仲間の技は残らないこと")
	assert_eq(_label(step4, "SkillEffectLabel_tank_guard_swap").text, "味方単体への攻撃をかばう")
	assert_eq(_label(step4, "SkillEffectLabel_tank_guard_boost").text, "防御時の軽減率：60%")
	assert_eq(_label(step4, "SkillDurationLabel_tank_guard_boost").text, "効果時間：1ターン")
	assert_eq(_label(step4, "SkillEffectLabel_tank_iron_wall").text, "パーティの被ダメージ軽減：10%")
	assert_eq(main.draft.full_authoring_snapshot(), authoring_before, "選択して眺めるだけでDraft全体を変更しないこと")
	assert_eq(main.draft.battle_content_snapshot(), battle_before, "選択して眺めるだけでbattle_content_snapshotも変更しないこと")

func test_step4_all_fixed_characters_show_every_real_skill_and_special_effect_data() -> void:
	var main := await _new_creator_main()
	var step4: RBMCreatorStep5Party = main._step_views[3]
	var expected_effect_fragments := {
		"butler_sp_gift": "SPを40回復",
		"healer_sp_all": "味方全体のSPを40回復",
		"samurai_iai": "次の攻撃スキル：2.5倍",
		"samurai_counter": "ATK倍率：3.0倍",
		"tank_guard_swap": "攻撃をかばう",
		"tank_guard_boost": "軽減率：60%",
		"tank_iron_wall": "被ダメージ軽減：10%",
	}
	for character_id in RBMDefinitionLoader.KNOWN_ALLY_PATHS.keys():
		step4.toggle_character(character_id)
		await get_tree().process_frame
		step4.select_character(character_id)
		step4.open_status_sheet()
		_btn(step4, "SkillPowerTabButton").pressed.emit()
		await get_tree().process_frame
		var master := main.draft.master_character_def(character_id)
		assert_eq(step4._tab_content.find_children("CharacterSkillCard_*", "", true, false).size(), (master.get("skills", []) as Array).size(), "%sの実スキルを全件表示すること" % character_id)
		for skill_variant in master.get("skills", []):
			var skill: Dictionary = skill_variant
			var skill_id := str(skill.get("id", ""))
			assert_eq(_label(step4, "SkillNameLabel_%s" % skill_id).text, str(skill.get("display_name", "")))
			assert_not_null(step4.find_child("SkillEffectLabel_%s" % skill_id, true, false), "%sの実effectに対応する説明を表示すること" % skill_id)
			if expected_effect_fragments.has(skill_id):
				assert_true(_label(step4, "SkillEffectLabel_%s" % skill_id).text.contains(str(expected_effect_fragments[skill_id])), "%sの実データ値を表示すること" % skill_id)
		step4.toggle_character(character_id)
		await get_tree().process_frame

## Creator UI改修（STEP4統合、2026-09-05）: 旧「閉じるボタンと重ならない」は
## 独立した「閉じる」概念自体が無くなったため、代わりに「タブ切替行
## （SelectedCharacterTabRow）はスクロール領域の外にあり、最下部までスクロール
## しても常に到達可能であること」を確認する（同じ意図——スクロール可能領域
## と常設の操作導線が重ならないこと）。
## STEP4と下部の帯の重なり修正（2026-10-05）: タブ領域は画面の残りの高さ（最小
## 160px）になり、性能調整のスキルカード1枚（SIMPLE約200px/HARDCORE約320px）は
## 表示領域より高くなりうる。そのため「最後のカード全体が一度に収まる」ことは
## 求めず、最後のカードまでスクロールで届き、最下部でその下端と最後の要素
## （HARDCOREでは最後の操作要素）まで見え、タブ領域が下部の帯（戻る/次へ/
## 作成を終了）に隠れないことを確かめる。
func test_step4_performance_skill_list_scrolls_to_last_skill_without_overlapping_tabs() -> void:
	for mode_button in ["ChooseSimpleModeButton", "ChooseAdvancedModeButton"]:
		var root := await _make_root()
		_btn(root, "CreateModeButton").pressed.emit()
		await get_tree().process_frame
		_btn(root.creator_entry, "NewBossButton").pressed.emit()
		await get_tree().process_frame
		_btn(root.creator_entry, mode_button).pressed.emit()
		await get_tree().process_frame
		var main: RBMCreatorMain = root.creator_entry.main
		main.go_to_step(main.party_step())
		await get_tree().process_frame
		var step4: RBMCreatorStep5Party = main._step_views[3]
		step4.toggle_character("hero")
		await get_tree().process_frame
		step4.select_character("hero")
		await get_tree().process_frame
		_btn(step4, "StatusEditButton").pressed.emit()
		_btn(step4, "SkillPowerTabButton").pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		var scroll: ScrollContainer = step4.find_child("SelectedCharacterTabScroll", true, false)
		var vbar := scroll.get_v_scroll_bar()
		# 2026-12-21（試作 14）: 技は1行ずつの表になり、紙に収まる。収まらない時だけ、表の中で縦にスクロールする。
		var needs_scroll: bool = vbar.max_value > vbar.page
		assert_eq(vbar.visible, needs_scroll, "%s: 収まらない時は縦スクロールのバーが出ること" % mode_button)
		# 最後の技は味方の覚醒（2026-10-24 に hero_burst_slash の後ろへ追加）。
		var last_card := step4._tab_content.find_child("CharacterSkillCard_hero_awakening", true, false) as Control
		assert_not_null(last_card, "最後の実スキルも一覧に存在すること")
		assert_true(step4._tab_row.is_visible_in_tree(), "タブ切替行はスクロール領域外で常に到達可能であること")
		assert_false(scroll.get_global_rect().intersects(step4._tab_row.get_global_rect()), "スクロール領域とタブ切替行が重ならないこと")
		# 2026-12-21（試作 14）: 画面いっぱいの紙の中。下の「やめる」「決定」に掛からないこと
		var footer_top: float = min(_btn(step4, "StatusEditCloseButton").get_global_rect().position.y, _btn(step4, "StatusEditConfirmButton").get_global_rect().position.y)
		assert_true(scroll.get_global_rect().end.y <= footer_top + 0.5, "%s: タブ領域は「やめる」「決定」より上で終わること" % mode_button)
		scroll.scroll_vertical = int(ceil(vbar.max_value))
		await get_tree().process_frame
		if needs_scroll:
			assert_gt(scroll.scroll_vertical, 0, "最下部へ実際にスクロールできること")
		var scroll_rect := scroll.get_global_rect()
		var last_rect := last_card.get_global_rect()
		assert_true(last_rect.end.y > scroll_rect.position.y + 0.5, "%s: 最下部スクロール後に最後のスキルが表示領域に入っていること" % mode_button)
		assert_true(last_rect.end.y <= scroll_rect.end.y + 0.5, "%s: 最下部スクロール後に最後のスキルの下端まで確認できること" % mode_button)
		var last_label: Control = null
		var last_operable: Control = null
		for node in last_card.find_children("*", "Control", true, false):
			var c := node as Control
			if not c.is_visible_in_tree() or c.size.y <= 0.0:
				continue
			if c is Label and (last_label == null or c.get_global_rect().end.y > last_label.get_global_rect().end.y):
				last_label = c
			if (c is BaseButton or c is Range) and (last_operable == null or c.get_global_rect().end.y > last_operable.get_global_rect().end.y):
				last_operable = c
		assert_not_null(last_label)
		assert_true(scroll_rect.encloses(last_label.get_global_rect()), "%s: 最後のカードの最後の表示まで表示領域内で確認できること" % mode_button)
		if mode_button == "ChooseAdvancedModeButton":
			assert_not_null(last_operable, "HARDCOREの性能調整カードには操作要素があること")
			assert_true(scroll_rect.encloses(last_operable.get_global_rect()), "HARDCORE: 最後の操作要素まで表示領域内で操作できること")
		root.queue_free()
		await get_tree().process_frame

# =============================================================================
# Creator UI改修（2026-09-05）§13/§17: 旧・独立STEP5「使用可能スキル」
# （RBMCreatorStep6PartySkills）はCreatorのナビゲーションから廃止され、
# ロジックは新STEP4（RBMCreatorStep5Party、main._step_views[3]）の
# 「ステータス編集」の[使える技]タブへ統合された（AllOnButton_%s/AllOffButton_%s/
# SkillCheck_%s_%s）。2026-12-21（試作 15）: タブを開けばすぐ ON/OFF でき、
# 変えた瞬間に Draft へ入る。画面の「やめる」で開いた時の値へ戻り、「決定」で確定する
# （人ごとの「編集」「決定」「キャンセル」は無い）。
# =============================================================================

func _first_ally_skill_id(main: RBMCreatorMain, character_id: String) -> String:
	var master := main.draft.master_character_def(character_id)
	var skills: Array = master.get("skills", [])
	assert_gt(skills.size(), 0, "sanity: %s master must have at least one skill" % character_id)
	return str((skills[0] as Dictionary).get("id", ""))

## 新モデルでは一度に「選択中の1人」のスキルタブしか表示されない——他の
## パーティメンバーの使用可能スキル編集導線が同時に混ざって表示されない
## ことを確認する（旧「パーティ外のキャラはカード表示しない」の後継）。
func test_step5_only_the_selected_characters_skills_tab_is_shown_at_once() -> void:
	var main := await _new_creator_main()
	var step4: RBMCreatorStep5Party = main._step_views[3]
	main.draft.add_party_character("hero")
	main.draft.add_party_character("butler")
	step4.refresh()
	await get_tree().process_frame
	step4.select_character("hero")
	step4.open_status_sheet()
	_btn(step4, "SkillsTabButton").pressed.emit()
	await get_tree().process_frame
	assert_not_null(step4.find_child("AllOnButton_hero", true, false), "選択中キャラの使える技が表示されること")
	assert_null(step4.find_child("AllOnButton_butler", true, false), "未選択の他キャラは同時に表示されないこと")

func test_step5_each_row_shows_whether_the_skill_is_allowed() -> void:
	var main := await _new_creator_main()
	var step4: RBMCreatorStep5Party = main._step_views[3]
	main.draft.add_party_character("hero")
	var skill_id := _first_ally_skill_id(main, "hero")
	main.draft.set_ally_skill_allowed("hero", skill_id, false)
	step4.refresh()
	step4.select_character("hero")
	step4.open_status_sheet()
	_btn(step4, "SkillsTabButton").pressed.emit()
	await get_tree().process_frame
	var check := step4.find_child("SkillCheck_hero_%s" % skill_id, true, false) as CheckButton
	assert_not_null(check)
	assert_false(check.button_pressed)
	var off_ink := _label(step4, "SkillAllowName_hero_%s" % skill_id).get_theme_color("font_color")

	main.draft.set_ally_skill_allowed("hero", skill_id, true)
	step4.refresh()
	await get_tree().process_frame
	check = step4.find_child("SkillCheck_hero_%s" % skill_id, true, false)
	assert_true(check.button_pressed)
	assert_ne(_label(step4, "SkillAllowName_hero_%s" % skill_id).get_theme_color("font_color"), off_ink, "使わない技の名前は薄い字")

func test_step5_checkboxes_are_for_the_selected_character_only() -> void:
	var main := await _new_creator_main()
	var step4: RBMCreatorStep5Party = main._step_views[3]
	main.draft.add_party_character("hero")
	main.draft.add_party_character("butler")
	step4.refresh()
	step4.select_character("hero")
	step4.open_status_sheet()
	_btn(step4, "SkillsTabButton").pressed.emit()
	await get_tree().process_frame
	var hero_skill_id := _first_ally_skill_id(main, "hero")
	var butler_skill_id := _first_ally_skill_id(main, "butler")
	assert_not_null(step4.find_child("SkillCheck_hero_%s" % hero_skill_id, true, false))
	assert_null(step4.find_child("SkillCheck_butler_%s" % butler_skill_id, true, false))

	_btn(step4, "StatusEditMember_butler").pressed.emit()
	await get_tree().process_frame
	assert_null(step4.find_child("SkillCheck_hero_%s" % hero_skill_id, true, false), "切り替えたら前の人の欄は残らないこと")
	assert_not_null(step4.find_child("SkillCheck_butler_%s" % butler_skill_id, true, false), "同じ[使える技]のまま、その人の欄になること")

func test_step5_toggle_and_confirm_commits_to_draft() -> void:
	var main := await _new_creator_main()
	var step4: RBMCreatorStep5Party = main._step_views[3]
	main.draft.add_party_character("hero")
	var skill_id := _first_ally_skill_id(main, "hero")
	main.draft.set_ally_skill_allowed("hero", skill_id, true)
	step4.refresh()
	step4.select_character("hero")
	step4.open_status_sheet()
	_btn(step4, "SkillsTabButton").pressed.emit()
	await get_tree().process_frame
	var check: CheckButton = step4.find_child("SkillCheck_hero_%s" % skill_id, true, false)
	assert_true(check.button_pressed, "sanity: starts allowed")
	check.button_pressed = false
	await get_tree().process_frame
	# 変更時にDraftへ反映されること。
	assert_false(main.draft.is_ally_skill_allowed("hero", skill_id))

	_btn(step4, "StatusEditConfirmButton").pressed.emit()
	await get_tree().process_frame
	assert_false(main.draft.is_ally_skill_allowed("hero", skill_id), "決定でDraftへ反映されること")

func test_step5_cancel_discards_staged_changes() -> void:
	var main := await _new_creator_main()
	var step4: RBMCreatorStep5Party = main._step_views[3]
	main.draft.add_party_character("hero")
	var skill_id := _first_ally_skill_id(main, "hero")
	main.draft.set_ally_skill_allowed("hero", skill_id, true)
	step4.refresh()
	step4.select_character("hero")
	step4.open_status_sheet()
	_btn(step4, "SkillsTabButton").pressed.emit()
	await get_tree().process_frame
	var check: CheckButton = step4.find_child("SkillCheck_hero_%s" % skill_id, true, false)
	check.button_pressed = false
	await get_tree().process_frame

	_btn(step4, "StatusEditCloseButton").pressed.emit()
	await get_tree().process_frame
	assert_true(main.draft.is_ally_skill_allowed("hero", skill_id), "キャンセルで編集開始時点の値（許可のまま）を維持すること")
