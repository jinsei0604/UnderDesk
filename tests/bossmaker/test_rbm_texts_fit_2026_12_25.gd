extends GutTest

## 字が切れる・重なる所の回帰テスト（2026-12-25 の調べで見つけた物）。
##   保存したボス戦の札の日付（年が明けると、先月の物まで YYYY/MM/DD になって切れていた）/
##   一覧の数の字（英語で10本以上）/ 行動を作る紙の「できあがり」（英語で威力が「…」になっていた）/
##   攻略パーティの「控え」の見出しと説明（英語でくっついていた）。
## 保存先はテスト専用のフォルダ（実プレイヤーの保存データには触れない）。

const TEST_DIR := "user://bossmaker_test_texts_fit/stages"
const DAY := 86400

func before_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR)

func after_each() -> void:
	TranslationServer.set_locale("ja")
	if DirAccess.dir_exists_absolute(TEST_DIR):
		for file_name in DirAccess.get_files_at(TEST_DIR):
			DirAccess.remove_absolute(TEST_DIR.path_join(file_name))
		DirAccess.remove_absolute(TEST_DIR)
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	await get_tree().process_frame

func _text_width(label: Label) -> float:
	return label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x

func _assert_fits(label: Label, note: String) -> void:
	assert_false(label.text.is_empty(), note + ": 字がある")
	assert_lte(_text_width(label), label.size.x, "%s: 「%s」が切れない" % [note, label.text])

func test_dates_near_the_new_year_stay_short() -> void:
	var now := int(Time.get_unix_time_from_system())
	for days in [0, 1, 20, 200, 299]:
		assert_eq(RBMSavedBossCard.short_date_text(now - days * DAY).length(), 5, "%d日前は MM/DD（年をまたいでも）" % days)
	assert_eq(RBMSavedBossCard.short_date_text(now - 400 * DAY).length(), 10, "1年より前は YYYY/MM/DD")
	assert_eq(RBMSavedBossCard.short_date_text(0), "—")

func test_a_date_is_shortened_from_the_day_when_the_card_is_too_narrow() -> void:
	var full := RBMSavedBossCard.short_date_text(1_700_000_200)
	assert_eq(RBMSavedBossCard.date_text_within(1_700_000_200, 200.0), full)
	assert_eq(RBMSavedBossCard.date_text_within(1_700_000_200, 80.0), full.left(7), "年と月")
	assert_eq(RBMSavedBossCard.date_text_within(1_700_000_200, 50.0), full.left(4), "年だけ")
	assert_eq(RBMSavedBossCard.date_text_within(0, 5.0), "—")

func test_the_card_date_is_never_cut_and_never_touches_the_state() -> void:
	var now := int(Time.get_unix_time_from_system())
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		for status in ["draft", "playable", "clear_checked"]:
			for updated in [now, now - 100 * DAY, now - 800 * DAY]:
				var card := RBMSavedBossCard.new()
				add_child_autofree(card)
				card.setup_saved({"stage_id": "ABCD-1234", "boss_name": "確認", "appearance_id": "appearance_slime", "status": status, "updated_unix_time": updated, "creator_mode": "simple"})
				var date := card.get_node("UpdatedLabel") as Label
				var state := card.get_node("StatusLabel") as Label
				var note := "%s %s %s" % [locale, status, date.text]
				_assert_fits(date, note)
				var state_left := state.position.x + state.size.x - maxf(24.0, _text_width(state))
				assert_lte(date.position.x + _text_width(date) + 4.0, state_left, note + ": 右の状態の字に届かない")

func test_the_number_of_saved_bosses_fits_beside_the_search_fields() -> void:
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		var entry := RBMCreatorEntry.new()
		entry.size = Vector2(1280, 720)
		add_child_autofree(entry)
		await get_tree().process_frame
		var label := entry._list_count_label
		label.text = tr("%d本・更新が新しい順") % 99
		_assert_fits(label, locale)

func test_the_preview_of_a_new_action_shows_its_power_and_the_bench_note_keeps_its_distance() -> void:
	get_tree().root.size = Vector2i(1280, 720)
	TranslationServer.set_locale("en")
	var root := RBMGameRoot.new()
	add_child_autoqfree(root)
	await get_tree().process_frame
	await get_tree().process_frame
	root._show_only(root.creator_entry)
	root.creator_entry.enter_create()
	root.creator_entry._on_new_pressed()
	root.creator_entry._on_choose_simple_mode_pressed()
	var main: RBMCreatorMain = root.creator_entry.main
	main.draft.boss_name = "Fit"
	main.draft.add_party_character("hero")
	main._refresh()
	main.go_to_step(3)
	for i in 3: await get_tree().process_frame
	var actions: RBMCreatorStep4Actions = main._step_views[2]._simple_view
	actions._on_add_normal_pressed()
	for i in 4: await get_tree().process_frame
	actions._refresh_preview_chip()
	var detail := actions.find_child("ActionPreviewDetail", true, false) as Label
	assert_true(detail.is_visible_in_tree(), "できあがりのチップが出ている")
	_assert_fits(detail, "できあがり")
	assert_string_contains(detail.text, "100", "威力の数まで見える")
	main.go_to_step(main.party_step())
	for i in 3: await get_tree().process_frame
	var bench := main.find_child("PartyBench", true, false) as Control
	var note := bench.get_node("BenchNote") as Label
	_assert_fits(note, "控えの説明")
	for child in bench.get_children():
		if child is Label and child != note:
			var heading := child as Label
			assert_lte(heading.position.x + _text_width(heading) + 6.0, note.position.x, "見出し「%s」と説明が離れている" % heading.text)

## 選んだ人の札の「名前・属性・役割」。狭い欄（控えが並んでいる時）で「魔法攻撃役」が「魔法攻…」と切れていた。
func test_the_role_of_the_chosen_ally_is_never_cut() -> void:
	get_tree().root.size = Vector2i(1280, 720)
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		var root := RBMGameRoot.new()
		add_child_autoqfree(root)
		await get_tree().process_frame
		root._show_only(root.creator_entry)
		root.creator_entry.enter_create()
		root.creator_entry._on_new_pressed()
		root.creator_entry._on_choose_simple_mode_pressed()
		var main: RBMCreatorMain = root.creator_entry.main
		for id in ["butler", "healer", "samurai", "tank"]:
			main.draft.add_party_character(id)
			main._refresh()
			main.go_to_step(main.party_step())
			for i in 3: await get_tree().process_frame
			(main._step_views[3] as RBMCreatorStep5Party)._selected_character_id = id
			main._step_views[3].refresh()
			for i in 2: await get_tree().process_frame
			var sheet := main.find_children("CharacterSheet", "Control", true, false).back() as Control
			var who := sheet.get_node("SheetName") as Label
			var role := sheet.get_node("SheetRole") as Label
			_assert_fits(who, locale + " " + id)
			_assert_fits(role, locale + " " + id)
			assert_lte(who.position.x + _text_width(who) + 24.0, role.position.x, "名前と役割の間に属性の印が入る")
			assert_lte(role.position.x + _text_width(role), sheet.size.x - 6.0, "紙の右端に付かない")

## 控えが1人の時の大きな札（2026-12-26）。「魔法攻撃役」が「魔法攻…」と切れていた。
func test_the_name_and_role_of_the_last_ally_on_the_bench_are_never_cut() -> void:
	get_tree().root.size = Vector2i(1280, 720)
	const ALL := ["hero", "butler", "healer", "samurai", "tank"]
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		var root := RBMGameRoot.new()
		add_child_autoqfree(root)
		await get_tree().process_frame
		root._show_only(root.creator_entry)
		root.creator_entry.enter_create()
		root.creator_entry._on_new_pressed()
		root.creator_entry._on_choose_simple_mode_pressed()
		var main: RBMCreatorMain = root.creator_entry.main
		main.go_to_step(main.party_step())
		for left_out in ALL:
			for id in ALL:
				main.draft.remove_party_character(id)
			for id in ALL:
				if id != left_out:
					main.draft.add_party_character(id)
			main._step_views[3].refresh()
			for i in 3: await get_tree().process_frame
			var put := main.find_children("BenchPutButton_%s" % left_out, "Button", true, false).back() as Button
			assert_not_null(put, "sanity: 控えは1人")
			var tile := put.get_parent().find_children("Role", "Label", true, false).back().get_parent() as Control
			for label_name in ["Name", "Role"]:
				var label := tile.find_child(label_name, true, false) as Label
				_assert_fits(label, "%s %s %s" % [locale, left_out, label_name])
				assert_lte(label.position.x + _text_width(label), tile.size.x - 4.0, "%s %s: 札の右端に付かない" % [locale, label.text])

## 仕上げのページの「作った内容」（2026-12-26）。英語では「名前（外見）」がほとんど入らず「Nameless (Po…」と切れていた。
func test_the_review_shows_the_whole_boss_name() -> void:
	get_tree().root.size = Vector2i(1280, 720)
	for locale in ["ja", "en"]:
		TranslationServer.set_locale(locale)
		for mode in ["simple", "advanced"]:
			var root := RBMGameRoot.new()
			add_child_autoqfree(root)
			await get_tree().process_frame
			root._show_only(root.creator_entry)
			root.creator_entry.enter_create()
			root.creator_entry._on_new_pressed()
			if mode == "simple":
				root.creator_entry._on_choose_simple_mode_pressed()
			else:
				root.creator_entry._on_choose_advanced_mode_pressed()
			var main: RBMCreatorMain = root.creator_entry.main
			var both := 0
			for look in ["appearance_slime", "appearance_flower", "appearance_musha"]:
				for boss_name in ["", "Fit", "灰の王", "Ember King of Ash XIV".left(RBMCreatorDraft.MAX_BOSS_NAME_LENGTH)]:
					main.draft.appearance_id = look
					main.draft.boss_name = boss_name
					main.go_to_step(main.summary_step())
					for i in 3: await get_tree().process_frame
					var value := main.find_children("CreationStepValueLabel_1", "Label", true, false).back() as Label
					var note := "%s %s %s" % [locale, mode, look]
					_assert_fits(value, note)
					assert_true(value.text.begins_with(boss_name if boss_name != "" else RBMCreatorDraft.default_name()), note + ": 名前は必ず全部見える")
					if value.text.contains(RBMCreatorAppearanceCatalog.display_name(look)):
						both += 1
					main.go_to_step(1)
			assert_gt(both, 0, "%s %s: 入る時は外見も出す" % [locale, mode])
