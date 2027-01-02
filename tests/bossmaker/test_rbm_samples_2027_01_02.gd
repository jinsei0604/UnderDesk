extends GutTest
## 見本から作る（2027-01-01 のユーザーの決定）: 6体の見本（体験版は4体だけ）が、そのまま遊べて、勝てて、写した後は自分のボスになること。
const Samples := preload("res://src/bossmaker/creator/samples/rbm_sample_bosses.gd")
const Picker := preload("res://src/bossmaker/creator/samples/rbm_sample_picker.gd")
const TEST_DIR := "user://test_rbm_samples/stages"

func before_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR)

func after_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	RBMEdition.reset_for_testing()
	TranslationServer.set_locale("ja")

func test_every_sample_is_ready_to_play() -> void:
	assert_eq(Samples.LIST.size(), 6)
	for info: Dictionary in Samples.LIST:
		var d := Samples.draft(info.id)
		assert_true(d.is_playable(), info.id)
		assert_eq(d.boss_name, info.name)
		assert_eq(d.appearance_id, "appearance_" + str(info.boss))
		assert_true(bool(RBMDefinitionLoader.resolve(d.to_definition()).ok), info.id)
		assert_eq(d.online_boss_id(), "", "まだ公開していないボス")
		assert_eq(info.notes.size(), 3, "右の紙の3行")

## 見本は難しくない: 攻撃と防御だけの単純な手でも、何回かに1回は勝てる。
func test_samples_can_be_won_without_special_tricks() -> void:
	for info: Dictionary in Samples.LIST:
		var wins := 0
		for seed_value in 12:
			var s := RBMChallengeSession.new(Samples.draft(info.id).to_definition(), seed_value)
			for i in 400:
				if s.battle.battle_over:
					break
				if s.is_waiting_for_ally_action():
					s.resolve_ally_action({"type": "attack"})
				else:
					s.advance()
			if s.battle.battle_over and s.battle.winner == "ally":
				wins += 1
		assert_gt(wins, 0, "%s は「たたかう」だけでも勝てることがある" % info.id)

func test_the_trial_shows_only_its_own_bosses() -> void:
	RBMEdition.set_demo_for_testing(true)
	assert_eq(Samples.shown().map(func(s): return s.id), ["first", "charge", "heal", "awaken"])

func test_every_word_has_english_and_chinese() -> void:
	for locale in ["en", "zh"]:
		TranslationServer.set_locale(locale)
		for info: Dictionary in Samples.LIST:
			for w: String in [info.title, info.name] + info.notes:
				assert_ne(str(TranslationServer.translate(w)), w, "%s: %s" % [locale, w])
			var d := Samples.draft(info.id)
			assert_ne(d.boss_name, info.name, locale)

func test_choosing_a_sample_opens_it_as_a_new_boss() -> void:
	var entry := RBMCreatorEntry.new()
	entry.size = Vector2(1280, 720)
	add_child_autofree(entry)
	await wait_process_frames(2)
	entry.enter_create()
	var open := entry.find_child("SampleStripButton", true, false) as Button
	assert_not_null(open, "ボス作成の入口にボタンがある")
	open.pressed.emit()
	await wait_process_frames(2)
	var picker := entry.find_child("SamplePicker", true, false) as Picker
	assert_true(picker.is_visible_in_tree())
	picker.select("awaken")
	(picker.find_child("SampleStartButton", true, false) as Button).pressed.emit()
	await wait_process_frames(3)
	assert_true(entry.main.visible)
	var draft: RBMCreatorDraft = entry.main.draft
	assert_eq(draft.boss_name, "眠れる古竜")
	assert_true(draft.has_awakening())
	assert_eq(RBMLocalStageRepository.stage_count(), 0, "保存するまでは、保存したボスに入らない")

## 見本の文は、どの言語でも置き場所に収まる（英語の説明が紙の右へはみ出していた）。名前は、自分で付ける時と同じ長さまで
func test_words_fit_their_places_in_every_language() -> void:
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		for info: Dictionary in Samples.LIST:
			assert_between(Samples.draft(info.id).boss_name.length(), 1, RBMCreatorDraft.MAX_BOSS_NAME_LENGTH, "%s: %s" % [locale, info.name])
			for n: String in info.notes:
				var text := str(TranslationServer.translate(n))
				assert_eq(RBMDesktop.fit_text(text, Picker.PAPER.size.x - 40, 12), text, locale)
			assert_lte(RBMDesktop.text_width(str(TranslationServer.translate(info.title)), true), 114, "%s: 値札の幅 %s" % [locale, info.title])
			# 中身の行: 札 + 技の名前 + 右端の「覚醒後」が重ならない
			var d := Samples.draft(info.id)
			for s: Dictionary in d.skills:
				var mark := RBMDesktop.small_width(str(TranslationServer.translate("覚醒後"))) + 4.0 if d.awakened_normal_action_percentages.has(s["skill_id"]) else 0.0
				assert_lte(54.0 + RBMDesktop.text_width(str(s["name"])) + mark, Picker.PAPER.size.x - 12.0, "%s: %s" % [locale, s["name"]])
