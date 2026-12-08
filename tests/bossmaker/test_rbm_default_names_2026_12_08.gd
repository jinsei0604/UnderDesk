extends GutTest

## 名前を付けなかった時のボス名・行動名（2026-12-08、ユーザー「わざわざつけるのだるい人がいると思う」）。
## 日本語「無名」・英語「Nameless」（RBMCreatorDraft.default_name()、翻訳の文脈 default_name）。
## アカウントの名前の「無名」は英語 Anonymous のまま（ユーザー確定）。
## 新しいボスは最初から「無名」で、名前を付けなくても次の STEP へ進める。名前・行動名を空のまま決めたら「無名」。
## 保存は一時のフォルダ（本物の保存には触れない）。通信・Steam は使わない。

const TEST_DIR := "user://bossmaker_test_default_names_2026_12_08"

func before_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR + "/stages")
	TranslationServer.set_locale("ja")

func after_each() -> void:
	TranslationServer.set_locale("ja")
	_remove_recursive(TEST_DIR)
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	await get_tree().process_frame

func _remove_recursive(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name != "." and name != "..":
			var full := path + "/" + name
			if dir.current_is_dir():
				_remove_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		name = dir.get_next()
	DirAccess.remove_absolute(path)

func _btn(root: Node, node_name: String) -> Button:
	return root.find_child(node_name, true, false) as Button

func _new_creator_entry() -> RBMCreatorEntry:
	var entry := RBMCreatorEntry.new()
	entry.size = Vector2(1280, 720)
	add_child_autofree(entry)
	await get_tree().process_frame
	entry.enter_create()
	await get_tree().process_frame
	return entry

func _start(entry: RBMCreatorEntry, advanced: bool = false) -> RBMCreatorMain:
	if advanced:
		entry._on_choose_advanced_mode_pressed()
	else:
		entry._on_choose_simple_mode_pressed()
	await get_tree().process_frame
	return entry.main

func _simple_actions_step(main: RBMCreatorMain) -> RBMCreatorStep4Actions:
	# 行動の STEP（RBMCreatorStep4）の中の SIMPLE 用の画面
	for view in main._step_views:
		if view is RBMCreatorStep4:
			return (view as RBMCreatorStep4)._simple_view
	return null

# --- 言葉 -------------------------------------------------------------------------

func test_the_default_name_follows_the_language() -> void:
	assert_eq(RBMCreatorDraft.default_name(), "無名")
	TranslationServer.set_locale("en")
	assert_eq(RBMCreatorDraft.default_name(), "Nameless")
	assert_eq(TranslationServer.translate("無名"), "Anonymous", "the account name keeps Anonymous")

# --- ボス名 -----------------------------------------------------------------------

func test_a_new_boss_starts_nameless_and_can_go_on_without_naming() -> void:
	var entry := await _new_creator_entry()
	var main := await _start(entry)
	assert_eq(main.draft.boss_name, "無名")
	assert_false(main.has_unsaved_changes(), "the default name is part of the starting point, not an unsaved change")
	var step1: RBMCreatorStep1Basic = main._step_views[0]
	assert_eq(step1._name_display_label.text, "無名")
	assert_true(main.press_next(), "no need to type a name to go to the next STEP")
	assert_false((step1.find_child("NameRequiredLabel", true, false) as Label).visible)

func test_hardcore_bosses_start_nameless_too() -> void:
	var entry := await _new_creator_entry()
	var main := await _start(entry, true)
	if not RBMEdition.allows_creator_mode(RBMCreatorDraft.CREATOR_MODE_ADVANCED):
		pass_test("HARDCORE is not offered in this edition")
		return
	assert_eq(main.draft.creator_mode, RBMCreatorDraft.CREATOR_MODE_ADVANCED)
	assert_eq(main.draft.boss_name, "無名")

func test_a_new_boss_in_english_is_named_nameless() -> void:
	TranslationServer.set_locale("en")
	var entry := await _new_creator_entry()
	var main := await _start(entry)
	assert_eq(main.draft.boss_name, "Nameless")

func test_a_blank_boss_name_becomes_nameless() -> void:
	var entry := await _new_creator_entry()
	var main := await _start(entry)
	var step1: RBMCreatorStep1Basic = main._step_views[0]
	_btn(step1, "EditNameButton").pressed.emit()
	await get_tree().process_frame
	assert_eq(step1._name_edit.placeholder_text, "無名", "the field shows what a blank name becomes")
	step1._name_edit.text = "紅蓮の竜王"
	_btn(step1, "ConfirmNameButton").pressed.emit()
	assert_eq(main.draft.boss_name, "紅蓮の竜王", "a typed name is kept")
	_btn(step1, "EditNameButton").pressed.emit()
	await get_tree().process_frame
	step1._name_edit.text = "   "
	_btn(step1, "ConfirmNameButton").pressed.emit()
	assert_eq(main.draft.boss_name, "無名", "blank (or only spaces) becomes the default name")
	assert_true(main.press_next())

func test_an_old_saved_boss_without_a_name_still_asks_for_one() -> void:
	var entry := await _new_creator_entry()
	var main := await _start(entry)
	var step1: RBMCreatorStep1Basic = main._step_views[0]
	step1.set_boss_name("")
	assert_false(main.press_next(), "an empty name (old saved data) still cannot go on")
	assert_true((step1.find_child("NameRequiredLabel", true, false) as Label).visible)

# --- 行動名 -----------------------------------------------------------------------

func test_a_blank_action_name_becomes_nameless_in_the_form() -> void:
	var draft := RBMCreatorDraft.new()
	var form := RBMActionEditorForm.new()
	add_child_autofree(form)
	form.setup(draft)
	form.open_for_new()
	assert_eq(form._name_edit.text, "", "the field starts empty so a name can be typed right away")
	assert_eq(form._name_edit.placeholder_text, "無名", "and shows what a blank name becomes")
	assert_eq(str(form.current_action_data().get("name", "")), "無名", "HARDCORE adds the skill from this data")
	form._on_save_pressed()
	assert_eq(str(draft.skills[0].get("name", "")), "無名")
	form.open_for_new()
	form._name_edit.text = "炎獄斬"
	form._on_save_pressed()
	assert_eq(str(draft.skills[1].get("name", "")), "炎獄斬", "a typed name is kept")
	form.open_for_editing(str(draft.skills[1].get("skill_id", "")))
	form._name_edit.text = ""
	form._on_save_pressed()
	assert_eq(str(draft.skills[1].get("name", "")), "無名", "clearing the name while editing also gives the default name")

func test_a_blank_action_name_is_nameless_in_english() -> void:
	TranslationServer.set_locale("en")
	var draft := RBMCreatorDraft.new()
	var form := RBMActionEditorForm.new()
	add_child_autofree(form)
	form.setup(draft)
	form.open_for_new()
	assert_eq(form._name_edit.placeholder_text, "Nameless")
	form._on_save_pressed()
	assert_eq(str(draft.skills[0].get("name", "")), "Nameless")

func test_simple_adds_an_action_without_a_name() -> void:
	var entry := await _new_creator_entry()
	var main := await _start(entry)
	var step := _simple_actions_step(main)
	assert_not_null(step, "the SIMPLE action step exists")
	step._on_add_normal_pressed()
	await get_tree().process_frame
	assert_true(step._form_active, "the new action form is open")
	step._on_confirm_pressed()
	assert_eq(main.draft.skills.size(), 1, "added without typing a name (before: 行動名を入力してください)")
	assert_eq(str(main.draft.skills[0].get("name", "")), "無名")
