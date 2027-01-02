extends GutTest

## ボス作成の各画面の「ガイド」（2026-12-09、ユーザー「ボス作成の1ページずつガイドを出してほしい。指定行動はどんな設定が
## できるのか、パーティー側のステータス編集は何ができるのかとか」「各画面にガイドボタン＋ページ追加。文字は普通にガイドだけ」）。
## 上の帯の「ガイド」を押すと、今の画面（STEP と、その中で開いている設定の画面）のページでガイドを開く。ページはホームの
## ガイドと同じ物（RBMDemoGuide）。体験版は SIMPLE だけ。
## 保存は一時のフォルダ（本物の保存には触れない）。通信・Steam は使わない。

const TEST_DIR := "user://bossmaker_test_creator_guide_2026_12_09"

func before_each() -> void:
	RBMEdition.set_demo_for_testing(false)
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR + "/stages")
	TranslationServer.set_locale("ja")

func after_each() -> void:
	TranslationServer.set_locale("ja")
	RBMEdition.reset_for_testing()
	_remove_recursive(TEST_DIR)
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	await get_tree().process_frame

func _remove_recursive(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for d in DirAccess.get_directories_at(path):
		_remove_recursive(path.path_join(d))
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)

func _start(advanced: bool = false) -> RBMCreatorMain:
	var entry := RBMCreatorEntry.new()
	entry.size = Vector2(1280, 720)
	add_child_autofree(entry)
	await get_tree().process_frame
	entry.enter_create()
	await get_tree().process_frame
	if advanced:
		entry._on_choose_advanced_mode_pressed()
	else:
		entry._on_choose_simple_mode_pressed()
	await get_tree().process_frame
	return entry.main

## 見本のボス: 覚醒できる外見（竜）・技3つ・指定行動1つ（SIMPLE）／ターン3つと追加の行動1つ（HARDCORE）・パーティ4人。
func _sample(main: RBMCreatorMain) -> void:
	var d := main.draft
	d.appearance_id = "appearance_dragon"
	var bite := d.add_skill({"name": "かみつき", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	var breath := d.add_skill({"name": "ほのおのいき", "type": "attack", "target": "all", "attribute": "FIRE", "atk_multiplier": 0.7})
	if d.creator_mode == RBMCreatorDraft.CREATOR_MODE_SIMPLE:
		d.normal_action_percentages[bite] = 60.0
		d.normal_action_percentages[breath] = 40.0
		d.normal_actions_enabled = true
		d.add_scripted_action(3, breath, "replace")
	else:
		d.add_turn_action({"mode": "fixed", "entries": [{"skill_id": bite}]})
		d.add_turn_action({"mode": "random", "entries": [{"skill_id": bite, "weight": 50.0}, {"skill_id": breath, "weight": 50.0}]})
		d.add_scripted_action(1, breath, "turn_start_interrupt")
	for c in ["hero", "butler", "healer", "samurai"]:
		d.add_party_character(c)
	main.on_skills_changed()
	main.on_party_changed()

func _guide_button(main: RBMCreatorMain) -> Button:
	return main.find_child("CreatorGuideButton", true, false) as Button

## 「ガイド」を押して、開いたガイドのページの image の名前を返す（押した後のガイドは開いたまま）。
func _press_guide(main: RBMCreatorMain) -> String:
	_guide_button(main).pressed.emit()
	await get_tree().process_frame
	var guide := main.find_child("CreatorGuide", true, false) as RBMDemoGuide
	assert_not_null(guide, "the guide opens inside the creator")
	assert_true(guide.visible)
	return str(RBMDemoGuide.pages()[guide.current_page()]["image"])

func _close_guide(main: RBMCreatorMain) -> void:
	(main.find_child("CreatorGuide", true, false) as RBMDemoGuide).close_guide()
	await get_tree().process_frame

# --- ボタン ---------------------------------------------------------------------

func test_every_step_has_a_guide_button_in_the_top_bar_labeled_guide_in_both_languages() -> void:
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		var main := await _start()
		var b := _guide_button(main)
		assert_not_null(b)
		assert_eq(b.text, {"ja": "ガイド", "en": "Guide", "zh": "指南"}[locale], "plain text, no mark (user decision)")
		assert_true(main._header.is_ancestor_of(b), "the button is in the top bar")
		for step in range(1, main.step_count() + 1):
			main.go_to_step(step)
			await get_tree().process_frame
			assert_true(b.is_visible_in_tree(), "%s STEP%d shows the guide button" % [locale, step])
			# 押せる大きさで、文字が収まり、帯の中・左の画面の名前と右のボスの名前に重ならない（2026-12-21: 上のメニューの1つ）
			var r := b.get_global_rect()
			var bar := main._header.get_global_rect()
			assert_lte(b.get_combined_minimum_size().x, r.size.x + 0.5, "the label fits")
			assert_gte(r.size.y, 28.0)
			assert_true(bar.encloses(r), "%s STEP%d: inside the top bar" % [locale, step])
			assert_lte(r.end.x, bar.end.x - 260.0, "left of the boss name and the clock")
			assert_false(main._header.title_label.is_visible_in_tree(), "the old heading is replaced by the menu bar")
			var menu := b.get_parent() as RBMDesktopParts.Bar
			assert_not_null(menu)
			var title_end := menu.get_global_rect().position.x + 22 * RBMDesktop.K + RBMDesktop.font_bold().get_string_size(menu.title, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x
			assert_lt(title_end, r.position.x, "%s STEP%d: clear of the title text" % [locale, step])

func test_the_guide_button_hides_with_the_top_bar_on_test_battle_and_save_screens() -> void:
	var main := await _start()
	main._show_only(main._save_view)
	assert_false(_guide_button(main).is_visible_in_tree(), "only on the STEP screens")
	main._show_only(main._steps_root)
	assert_true(_guide_button(main).is_visible_in_tree())

# --- 開くページ ------------------------------------------------------------------

func test_simple_steps_open_their_own_pages() -> void:
	var main := await _start()
	_sample(main)
	var expected := ["make_step1", "make_step2", "make_step3", "make_step4", "make_step5"]
	for step in range(1, 6):
		main.go_to_step(step)
		await get_tree().process_frame
		assert_eq(await _press_guide(main), expected[step - 1], "STEP%d" % step)
		await _close_guide(main)
		assert_eq(main.current_step, step, "closing the guide stays on the STEP")

func test_simple_action_screens_open_the_action_scripted_and_awakening_pages() -> void:
	var main := await _start()
	_sample(main)
	main.go_to_step(3)
	await get_tree().process_frame
	var step3 := main._step_views[2] as RBMCreatorStep4
	var simple := step3._simple_view
	# 通常行動を作る
	simple._kind = RBMCreatorStep4Actions.KIND_NORMAL
	simple._open_editor_for_new()
	assert_eq(await _press_guide(main), "make_action_new")
	await _close_guide(main)
	simple._on_editor_cancel_pressed()
	# 指定行動の設定
	simple._on_edit_scripted_pressed(0)
	assert_eq(await _press_guide(main), "make_scripted")
	await _close_guide(main)
	simple._on_editor_cancel_pressed()
	# 覚醒（SIMPLE から開いても HARDCORE と同じ画面）: 効果のページ、条件の入力欄を開いていれば条件のページ
	step3._on_simple_awakening_requested()
	await get_tree().process_frame
	assert_eq(await _press_guide(main), "make_awakening")
	await _close_guide(main)
	step3._advanced_view._on_add_condition_pressed()
	assert_eq(await _press_guide(main), "make_awakening_condition")
	await _close_guide(main)
	step3._advanced_view._on_entry_cancel_pressed()
	await get_tree().process_frame
	assert_eq(await _press_guide(main), "make_step3", "back on the list")

func test_status_edit_opens_the_page_for_its_tab() -> void:
	var main := await _start()
	_sample(main)
	main.go_to_step(main.party_step())
	await get_tree().process_frame
	var party := main._step_views[3] as RBMCreatorStep5Party
	party.select_character("hero")
	party.open_status_sheet()
	# 2026-12-21（試作 14）: 「強さ」から開く
	assert_eq(await _press_guide(main), "make_status_stats")
	await _close_guide(main)
	party._on_tab_selected(RBMCreatorStep5Party.TAB_SKILLS)
	assert_eq(await _press_guide(main), "make_status_skills")
	await _close_guide(main)
	# 2026-12-29: 「技の強さ」のタブと「全員」
	party._on_tab_selected(RBMCreatorStep5Party.TAB_SKILL_POWER)
	assert_eq(await _press_guide(main), "make_status_skill_perf")
	await _close_guide(main)
	assert_true(party.is_status_sheet_open(), "closing the guide keeps the status sheet open")
	main.draft.add_party_character("healer")
	party.refresh()
	(party.find_child("StatusEditAll", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq(await _press_guide(main), "make_status_stats")
	await _close_guide(main)

func test_hardcore_screens_open_the_hardcore_pages() -> void:
	var main := await _start(true)
	_sample(main)
	var step3 := main._step_views[2] as RBMCreatorStep4
	var adv := step3._advanced_view
	main.go_to_step(3)
	await get_tree().process_frame
	assert_eq(await _press_guide(main), "hard_turns")
	await _close_guide(main)
	adv._open_turn(1)
	assert_eq(await _press_guide(main), "hard_turn_setting")
	await _close_guide(main)
	adv._on_turn_cancel_pressed()
	adv._open_extra(0)
	assert_eq(await _press_guide(main), "hard_extra")
	await _close_guide(main)
	adv._on_entry_cancel_pressed()
	adv._on_add_awakening_pressed()
	assert_eq(await _press_guide(main), "make_awakening", "the awakening page is shared with SIMPLE")
	await _close_guide(main)
	adv._on_entry_cancel_pressed()
	main.go_to_step(4)
	await get_tree().process_frame
	assert_eq(await _press_guide(main), "hard_victory")
	await _close_guide(main)
	main.go_to_step(5)
	await get_tree().process_frame
	assert_eq(await _press_guide(main), "make_step4", "HARDCORE party is the same page as SIMPLE")
	await _close_guide(main)
	main.go_to_step(6)
	await get_tree().process_frame
	assert_eq(await _press_guide(main), "make_step5")

## どの画面の「ガイド」も、今の版のガイドにあるページを開く（体験版は SIMPLE だけ。HARDCORE のページは製品版だけ）。
func test_every_page_the_creator_opens_exists_in_that_edition() -> void:
	var simple_ids := ["make_step1", "make_step2", "make_step3", "make_action_new", "make_scripted", "make_awakened_actions", "make_awakening",
		"make_awakening_condition", "make_step4", "make_status_skills", "make_status_stats", "make_step5"]
	var hard_ids := ["hard_turns", "hard_turn_setting", "hard_extra", "hard_victory"]
	for demo in [true, false]:
		RBMEdition.set_demo_for_testing(demo)
		for id in simple_ids:
			assert_gte(RBMDemoGuide.page_index_of(id), 0, "%s has %s" % ["demo" if demo else "full", id])
		for id in hard_ids:
			assert_eq(RBMDemoGuide.page_index_of(id) >= 0, not demo, "%s: %s" % ["demo" if demo else "full", id])
		# ステータス編集の3ページ目（スキルの性能）は2ページ目の次（性能調整のタブから「次へ」で見られる）
		assert_eq(RBMDemoGuide.page_index_of("make_status_skill_perf"), RBMDemoGuide.page_index_of("make_status_stats") + 1)
		assert_eq(RBMDemoGuide.page_index_of("make_step5_settings"), RBMDemoGuide.page_index_of("make_step5") + 1)

func test_the_trial_creator_opens_simple_pages() -> void:
	RBMEdition.set_demo_for_testing(true)
	var main := await _start()
	_sample(main)
	main.go_to_step(3)
	await get_tree().process_frame
	assert_eq(await _press_guide(main), "make_step3")
	var guide := main.find_child("CreatorGuide", true, false) as RBMDemoGuide
	assert_not_null(guide.find_child("DemoGuideSection_trial", true, false), "the trial's own guide")
	assert_null(guide.find_child("DemoGuideSection_hard", true, false))

func test_an_unknown_page_opens_the_first_making_page() -> void:
	var guide := RBMDemoGuide.new()
	guide.size = Vector2(1280, 720)
	add_child_autofree(guide)
	guide.open_guide_at("no_such_page")
	assert_eq(guide.current_page(), RBMDemoGuide.first_page_of("make"))
	guide.open_guide_at("make_scripted")
	assert_eq(str(RBMDemoGuide.pages()[guide.current_page()]["image"]), "make_scripted")
	guide.close_guide()

# --- 閉じる ----------------------------------------------------------------------

func test_escape_closes_the_guide_and_does_not_go_back_a_step() -> void:
	var main := await _start()
	_sample(main)
	main.go_to_step(3)
	await get_tree().process_frame
	await _press_guide(main)
	var guide := main.find_child("CreatorGuide", true, false) as RBMDemoGuide
	# 本物の入力と同じ経路で Esc を送る（test_rbm_quality_pass_2026_10_18 と同じ）
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	get_viewport().push_input(esc)
	await get_tree().process_frame
	assert_false(guide.visible, "Esc closes the guide")
	assert_eq(main.current_step, 3, "the same Esc does not also go back a STEP")

func test_the_guide_is_drawn_above_the_creator_and_not_restyled() -> void:
	var main := await _start()
	await _press_guide(main)
	var guide := main.find_child("CreatorGuide", true, false) as RBMDemoGuide
	assert_eq(guide.get_index(), main.get_child_count() - 1, "on top of every creator screen")
	assert_true(guide.has_meta("world_skip"), "keeps the guide's own colors")
	assert_eq(guide.get_global_rect(), Rect2(Vector2.ZERO, Vector2(1280, 720)), "covers the whole screen")
	assert_eq(str(guide.name), "CreatorGuide", "not confused with the home guide (DemoGuide) by name")

## 画面を移るたびに、ボス作成の見た目の置き換え（RBMDesktopCreator.walk）がもう一度走る。ガイドの字はその対象にしない
## （2026-12-24: 2回目に開いた時から、題とページの番号が、太い黒い字になっていた。2026-12-30 から題と番号は紙に描くので、
## 中の見出しと文・下のボタンの字を比べる）。
func test_the_guide_looks_the_same_every_time_it_is_opened() -> void:
	for advanced in [false, true]:
		var main := await _start(advanced)
		_sample(main)
		await _press_guide(main)
		var guide := main.find_child("CreatorGuide", true, false) as RBMDemoGuide
		var first := _looks(guide)
		await _close_guide(main)
		for step in range(1, main.step_count() + 1):
			main.go_to_step(step)
			await get_tree().process_frame
			await get_tree().process_frame
			await _press_guide(main)
			guide.turn_to(RBMDemoGuide.page_index_of("make_step1"))
			assert_eq(_looks(guide), first, "STEP%d advanced=%s" % [step, advanced])
			await _close_guide(main)

func _looks(guide: RBMDemoGuide) -> Dictionary:
	var out := {}
	var parts: Array = guide.find_children("DemoGuide*Button", "Button", true, false) + guide.find_children("*", "Label", true, false)
	assert_gt(parts.size(), 5, "headings, sentences and buttons")
	for c: Control in parts:
		out[str(guide.get_path_to(c)).get_file() + " " + str(c.get("text"))] = [c.get_theme_color("font_color").to_html(), c.get_theme_font("font").get_font_name(), c.get_theme_font("font").get_font_style(), c.get_theme_font_size("font_size")]
	return out

func test_closing_the_window_with_unsaved_changes_closes_the_guide_and_shows_the_confirmation() -> void:
	var main := await _start()
	main.draft.hp = main.draft.hp + 1
	await _press_guide(main)
	assert_true(main.request_window_close(), "unsaved changes stop the window from closing")
	assert_false(main.is_guide_open(), "the guide does not hide the confirmation")
	assert_true(main._exit_confirm_panel.visible)
