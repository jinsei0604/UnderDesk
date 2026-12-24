extends GutTest
## 技の一覧（「スキル」を押すまで隠れている）を、行動の演出が終わって操作が戻るコマでは作らず、次のコマで作る（2026-12-11）。
## 3つの戦闘画面（TEST BATTLE・クリアチェック・挑戦）で:
## - 操作が戻る refresh() のコマでは技の一覧を作らない（予約だけ）。次のコマで作る。
## - 次のコマより先に「スキル」を押した時は、その場で作って開く。
## - 次のコマで作った一覧は、その場で作った一覧と同じ（名前・文字・押せるか・説明）。
## - 決着した後は作らない。登場の演出の間のロックは実GPUの検証（verify_encounter_gpu・verify_battle_ui_gpu）で確かめる。

const TEST_DIR := "user://bossmaker_test_skill_list_deferred/stages"

func before_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR)

func after_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	await get_tree().process_frame

func _definition() -> Dictionary:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = "技の一覧の確認"
	draft.hp = 99999
	draft.atk = 1
	draft.spd = 1
	draft.add_party_character("hero")
	draft.add_party_character("butler")
	return draft.to_definition()

func _new_main() -> RBMCreatorMain:
	var main := RBMCreatorMain.new()
	add_child_autofree(main)
	await get_tree().process_frame
	return main

func _views() -> Array:
	var definition := _definition()
	var main := await _new_main()
	assert_true(main._test_battle_view.start(definition, 1), "sanity")
	main._clear_check_view.open(main.draft)
	main._clear_check_view.start_battle(definition, 1)
	var challenge_view := RBMChallengeBattleView.new()
	add_child_autofree(challenge_view)
	await get_tree().process_frame
	challenge_view.start_battle(definition)
	await get_tree().process_frame
	return [main._test_battle_view, main._clear_check_view, challenge_view]

## 一覧の中身（部品の名前・文字・押せるか、説明の文字）
func _signature(view: Control) -> Array:
	var out: Array = []
	for c in view._skill_list_panel.get_children():
		if c is Button:
			out.append([str(c.name), (c as Button).text, (c as Button).disabled])
		elif c is Label:
			out.append([str(c.name), (c as Label).text])
	return out

func _skill_buttons(view: Control) -> int:
	var count := 0
	for c in view._skill_list_panel.get_children():
		if str(c.name).begins_with("SkillButton_"):
			count += 1
	return count

func test_the_skill_list_is_built_on_the_next_frame_after_control_returns() -> void:
	for view in await _views():
		var tag := str(view.get_script().get_global_name())
		view.act_defend(view.session.pending_ally_id())
		assert_true(view.session.is_waiting_for_ally_action(), "%s: sanity — 次の味方の番" % tag)
		assert_eq(view._main_command_row.get_child_count(), 3, "%s: 通常攻撃・スキル・防御はすぐ作る" % tag)
		assert_eq(view._skill_list_panel.get_child_count(), 0, "%s: 技の一覧は操作が戻るコマでは作らない" % tag)
		assert_true(view._skill_list_pending, "%s: 次のコマで作る予約がある" % tag)
		await get_tree().process_frame
		assert_false(view._skill_list_pending, "%s: 次のコマで作った" % tag)
		var unit: RBMUnit = view._unit_by_id(view.session.pending_ally_id())
		assert_eq(_skill_buttons(view), unit.skills.size(), "%s: 今の味方の技が全部ある" % tag)
		assert_not_null(view._skill_list_panel.find_child("SkillListBackButton", false, false), "%s: 戻るがある" % tag)
		assert_not_null(view._skill_detail_label, "%s: 説明がある" % tag)
		assert_false(view._skill_list_panel.visible, "%s: 一覧は隠れたまま（「スキル」を押すまで）" % tag)

func test_pressing_skill_before_the_next_frame_builds_and_opens_the_list_at_once() -> void:
	for view in await _views():
		var tag := str(view.get_script().get_global_name())
		view.act_defend(view.session.pending_ally_id())
		assert_eq(view._skill_list_panel.get_child_count(), 0, "%s: sanity — まだ作っていない" % tag)
		(view.find_child("OpenSkillListButton", true, false) as Button).pressed.emit()
		assert_true(view._skill_list_panel.visible, "%s: 開いた" % tag)
		assert_false(view._main_command_row.visible, "%s: コマンドの行は隠れる" % tag)
		var unit: RBMUnit = view._unit_by_id(view.session.pending_ally_id())
		assert_eq(_skill_buttons(view), unit.skills.size(), "%s: その場で作った" % tag)
		await get_tree().process_frame
		assert_eq(_skill_buttons(view), unit.skills.size(), "%s: 次のコマで二重に作らない" % tag)

func test_a_list_built_on_the_next_frame_matches_one_built_at_once() -> void:
	for view in await _views():
		var tag := str(view.get_script().get_global_name())
		view.act_defend(view.session.pending_ally_id())
		await get_tree().process_frame
		var deferred := _signature(view)
		view.refresh()
		RBMBattleUiKit.ensure_skill_list(view)
		var at_once := _signature(view)
		assert_gt(deferred.size(), 2, "%s: sanity" % tag)
		assert_eq(deferred, at_once, "%s: 次のコマで作っても、その場で作っても同じ" % tag)
		await get_tree().process_frame

## 隠れている間に作った技のボタンが文字の最小の幅のままだと、初めて開いた時に、技の名前が縦に折り返した高さで測られて、余白があるのに
## 説明の一番上の技の名前が省かれていた（2026-12-24。登場の後に初めて開いた時、日本語・英語とも）。
func test_the_hidden_list_already_has_the_width_of_the_window() -> void:
	for view in await _views():
		var tag := str(view.get_script().get_global_name())
		view.act_defend(view.session.pending_ally_id())
		await get_tree().process_frame
		var width: float = (view._world_battle.command_scroll as ScrollContainer).size.x
		assert_gt(width, 200.0, "%s: sanity" % tag)
		for c in view._skill_list_panel.get_children():
			if str(c.name).begins_with("SkillButton_"):
				assert_gte((c as Button).size.x, width, "%s: %s は開く前から窓の幅" % [tag, c.name])
		var unit: RBMUnit = view._unit_by_id(view.session.pending_ally_id())
		(view.find_child("OpenSkillListButton", true, false) as Button).pressed.emit()
		for i in range(6):
			await get_tree().process_frame
		var title := TranslationServer.translate(str(unit.skills[0].display_name))
		assert_true(RBMBattleUiKit.skill_detail_shown_text(view._skill_detail_label).begins_with(title), "%s: 開いた直後から、説明の一番上に技の名前がある" % tag)

func test_no_list_is_built_when_the_battle_is_not_waiting_for_an_ally() -> void:
	var views := await _views()
	var view: Control = views[0]
	view.refresh()
	view.session.battle.battle_over = true
	await get_tree().process_frame
	assert_eq(view._skill_list_panel.get_child_count(), 0, "決着した後は技の一覧を作らない")
