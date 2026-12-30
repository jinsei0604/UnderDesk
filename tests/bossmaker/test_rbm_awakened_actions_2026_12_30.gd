extends GutTest

## 覚醒した後だけの行動（2026-12-30 ユーザー確定「案A 裏返す」）のテスト。
## - 戦闘: 裏に行動があれば、覚醒した後は裏だけを使う。ターンは覚醒してから数え、「覚醒した後の最初のボスの番」が1ターン目
## - 裏が空なら今までと何も変わらない（記録・照合・定義にも出ない）。裏に通常行動が無ければ表の通常行動を使う
## - 作成: 緑の基板の下の札で裏返す。覚醒の条件は裏の一番上。空の裏には「＋ 覚醒後の行動を作る」「表の行動をコピーして始める」
## - 左の札の「覚醒」は、覚醒を決めた・消したその場で変わる

const DEFEND := {"type": "defend"}
const ATTACK := {"type": "attack"}

func after_each() -> void:
	RBMEdition.reset_for_testing()
	RBMDeskFx.mode = ""
	await get_tree().process_frame

# ---------------------------------------------------------------------------
# 戦闘
# ---------------------------------------------------------------------------

const SKILL_IDS := ["front_a", "front_b", "front_start", "back_a", "back_b", "back_big", "back_start", "back_end"]

func _battle(extra: Dictionary, boss_spd := 1, seed_value := 1) -> RBMBattle:
	var skills := []
	for id in SKILL_IDS:
		skills.append({"id": id, "display_name": id, "effect": "damage", "target": "ally_random_single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	var def := {"id": "b", "display_name": "B", "hp": 100000, "atk": 1, "spd": boss_spd, "skills": skills,
		"normal_action_candidates": [{"skill_id": "front_a", "weight": 100.0}]}
	def.merge(extra, true)
	var allies: Array[Dictionary] = [RBMDataLoader.load_dict("res://data_bossmaker/allies/hero.json")]
	return RBMBattle.new(allies, def, seed_value)

func _scripted(turn: int, timing: String, skill_id: String) -> Dictionary:
	return {"turn": turn, "timing": timing, "skill_id": skill_id, "order": 0}

func _awakening(conditions: Array) -> Dictionary:
	return {"conditions": conditions, "condition_logic": "AND", "buff": {}, "heal_amount": 0}

func _at_turn(turn: int) -> Dictionary:
	return _awakening([{"type": "turn_at_least", "turn": turn}])

func _round(battle: RBMBattle, action := DEFEND) -> Array:
	var log: Array = []
	var start_turn := battle.current_turn
	while true:
		log.append_array(battle.advance_to_next_decision())
		if battle.battle_over or battle.current_turn != start_turn or not battle.is_waiting_for_ally_action():
			break
		log.append_array(battle.resolve_pending_ally_action(action))
	return log

func _boss(log: Array) -> Array:
	var out := []
	for entry in log:
		if str(entry.get("actor", "")) == "boss":
			out.append("awakening" if str(entry.get("action", "")) == "awakening" else str(entry.get("skill_id", entry.get("action", ""))))
	return out

## 今のターンから count ターン分の、ターンごとのボスの行動（1回の _round は次のターンの始めまで進むので、ログのターンで分ける）。
func _rounds(battle: RBMBattle, count: int, action := DEFEND) -> Array:
	var first := battle.current_turn
	var log := []
	for i in count:
		log.append_array(_round(battle, action))
	var out := []
	for i in count:
		out.append(_boss(log.filter(func(entry): return int(entry.get("turn", 0)) == maxi(first, 1) + i)))
	return out

func test_the_back_replaces_the_front_and_turns_count_from_the_awakening() -> void:
	var battle := _battle({
		"scripted_actions": [_scripted(3, "replace", "front_b"), _scripted(4, "turn_start_interrupt", "front_start")],
		"awakening": _at_turn(3),
		"awakened_actions": {"normal_action_candidates": [{"skill_id": "back_a", "weight": 100.0}], "scripted_actions": [_scripted(1, "replace", "back_big"), _scripted(2, "turn_end_interrupt", "back_end")], "turn_actions": []},
	})
	assert_eq(_rounds(battle, 5), [["front_a"], ["front_a"], ["awakening", "back_big"], ["back_a", "back_end"], ["back_a"]],
		"3ターン目に覚醒 → その番が「覚醒して1ターン目」。表の3・4ターン目の指定行動は使わない")

func test_awakening_after_the_boss_has_acted_starts_turn_one_on_the_next_round() -> void:
	var battle := _battle({
		"awakening": _awakening([{"type": "hp_at_most", "percent": 99.999}]),
		"awakened_actions": {"normal_action_candidates": [{"skill_id": "back_a", "weight": 100.0}], "scripted_actions": [_scripted(1, "replace", "back_big"), _scripted(1, "turn_start_interrupt", "back_start")], "turn_actions": []},
	}, 9999)
	assert_eq(_rounds(battle, 3, ATTACK), [["front_a", "awakening"], ["back_start", "back_big"], ["back_a"]],
		"ボスが動いた後に覚醒したら、次のターンが1ターン目")

func test_turn_start_action_of_awakened_turn_one_fires_right_after_awakening() -> void:
	var battle := _battle({
		"awakening": _at_turn(2),
		"awakened_actions": {"normal_action_candidates": [{"skill_id": "back_a", "weight": 100.0}], "scripted_actions": [_scripted(1, "turn_start_interrupt", "back_start")], "turn_actions": []},
	})
	assert_eq(_rounds(battle, 3), [["front_a"], ["awakening", "back_start", "back_a"], ["back_a"]], "1回だけ、覚醒した直後に使う")

func test_a_front_turn_start_action_left_over_is_dropped_when_it_awakens_the_boss() -> void:
	# 条件なしの覚醒は1ターン目の最初の行動の直後に起きる
	var battle := _battle({
		"scripted_actions": [_scripted(1, "turn_start_interrupt", "front_start"), _scripted(1, "turn_start_interrupt", "front_b")],
		"awakening": _awakening([]),
		"awakened_actions": {"normal_action_candidates": [{"skill_id": "back_a", "weight": 100.0}], "scripted_actions": [], "turn_actions": []},
	})
	assert_eq(_rounds(battle, 2), [["front_start", "awakening", "back_a"], ["back_a"]])

func test_back_with_only_scripted_actions_keeps_the_front_normal_actions() -> void:
	var battle := _battle({
		"scripted_actions": [_scripted(3, "replace", "front_b")],
		"awakening": _at_turn(2),
		"awakened_actions": {"normal_action_candidates": [], "scripted_actions": [_scripted(1, "replace", "back_big")], "turn_actions": []},
	})
	assert_eq(_rounds(battle, 4), [["front_a"], ["awakening", "back_big"], ["front_a"], ["front_a"]], "表の指定行動（3ターン目）は使わず、通常行動だけ表の物")

func test_hardcore_turn_list_on_the_back_starts_at_its_first_turn_and_loops() -> void:
	var fixed := func(id): return {"mode": "fixed", "entries": [{"skill_id": id}]}
	var battle := _battle({
		"normal_action_candidates": [],
		"turn_actions": [fixed.call("front_a"), fixed.call("front_b")],
		"awakening": _at_turn(4),
		"awakened_actions": {"normal_action_candidates": [], "scripted_actions": [], "turn_actions": [fixed.call("back_big"), fixed.call("back_a"),
			{"mode": "conditional", "entries": [{"skill_id": "back_b", "conditions": [{"type": "turn_at", "turn": 3}], "condition_logic": "AND"}], "else_skill_id": "back_a"}]},
	})
	assert_eq(_rounds(battle, 9), [["front_a"], ["front_b"], ["front_a"], ["awakening", "back_big"], ["back_a"], ["back_b"], ["back_big"], ["back_a"], ["back_a"]],
		"条件の「ターン」も覚醒してから数える（3ターン目だけ back_b、6ターン目は違う）")

func test_hardcore_front_turn_list_keeps_its_place_when_the_back_has_no_turns() -> void:
	var fixed := func(id): return {"mode": "fixed", "entries": [{"skill_id": id}]}
	var battle := _battle({
		"normal_action_candidates": [],
		"turn_actions": [fixed.call("front_a"), fixed.call("front_b"), fixed.call("front_start")],
		"awakening": _at_turn(2),
		"awakened_actions": {"normal_action_candidates": [], "scripted_actions": [_scripted(2, "turn_end_interrupt", "back_end")], "turn_actions": []},
	})
	assert_eq(_rounds(battle, 4), [["front_a"], ["awakening", "front_b"], ["front_start", "back_end"], ["front_a"]])

## 裏が空なら、同じ乱数で1つも変わらない（ログがまるごと同じ）。
func test_an_empty_back_changes_nothing() -> void:
	var extra := {"normal_action_candidates": [{"skill_id": "front_a", "weight": 50.0}, {"skill_id": "front_b", "weight": 50.0}],
		"scripted_actions": [_scripted(4, "replace", "front_start")], "awakening": _at_turn(2)}
	var with_empty := extra.duplicate(true)
	with_empty["awakened_actions"] = {}
	for seed_value in [1, 2, 3]:
		var a := _battle(extra, 1, seed_value)
		var b := _battle(with_empty, 1, seed_value)
		for i in 6:
			assert_eq(str(_round(a, ATTACK)), str(_round(b, ATTACK)), "seed %d round %d" % [seed_value, i])

func test_rewind_restores_the_awakened_turn_count() -> void:
	var battle := _battle({
		"awakening": _at_turn(2),
		"awakened_actions": {"normal_action_candidates": [{"skill_id": "back_a", "weight": 50.0}, {"skill_id": "back_b", "weight": 50.0}], "scripted_actions": [_scripted(2, "replace", "back_big")], "turn_actions": []},
	})
	var before := battle.snapshot()
	var first := _rounds(battle, 5)
	battle.restore(before)
	assert_false(battle.is_awakened)
	assert_eq(battle.awakened_turn_start, 0)
	assert_eq(_rounds(battle, 5), first, "最初まで戻しても同じ")
	battle.restore(before)
	_rounds(battle, 2)
	var middle := battle.snapshot()
	var rest := _rounds(battle, 3)
	assert_eq(rest[0], ["back_big"], "覚醒して2ターン目")
	battle.restore(middle)
	assert_eq(_rounds(battle, 3), rest, "覚醒した後の途中へ戻しても、数え方が続く")

# ---------------------------------------------------------------------------
# 下書き・保存・定義
# ---------------------------------------------------------------------------

func _draft(mode := RBMCreatorDraft.CREATOR_MODE_SIMPLE) -> RBMCreatorDraft:
	var d := RBMCreatorDraft.new()
	d.set_creator_mode(mode)
	d.boss_name = "裏の行動テスト"
	d.appearance_id = "appearance_dragon"
	d.hp = 1000
	d.atk = 1
	d.spd = 1
	d.add_party_character("hero")
	var hit := _skill(d, "かみつき")
	if mode == RBMCreatorDraft.CREATOR_MODE_SIMPLE:
		d.normal_action_percentages[hit] = 100.0
		d.normal_actions_enabled = true
	else:
		d.add_turn_action({"mode": "fixed", "entries": [{"skill_id": hit}]})
	return d

func _skill(d: RBMCreatorDraft, skill_name: String) -> String:
	return d.add_skill({"name": skill_name, "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})

func _half_hp() -> Dictionary:
	return {"conditions": [{"type": "hp_at_most", "percent": 50.0}], "condition_logic": "AND", "buff": {"buff_multiplier": 1.5, "duration_turns": 3}, "heal": {}}

func test_the_back_goes_through_save_definition_clear_check_and_battle() -> void:
	for mode in [RBMCreatorDraft.CREATOR_MODE_SIMPLE, RBMCreatorDraft.CREATOR_MODE_ADVANCED]:
		var simple: bool = mode == RBMCreatorDraft.CREATOR_MODE_SIMPLE
		var d := _draft(mode)
		d.set_awakening(_half_hp())
		var big := _skill(d, "巨大隕石")
		var claw := _skill(d, "雷鳴の爪")
		if simple:
			d.awakened_normal_action_percentages[claw] = 100.0
			d.add_scripted_action(1, big, "replace", true)
		else:
			d.add_turn_action({"mode": "fixed", "entries": [{"skill_id": big}]}, true)
			d.add_turn_action({"mode": "fixed", "entries": [{"skill_id": claw}]}, true)
		assert_eq(d.awakened_actions_problem(), "")
		var data: Dictionary = JSON.parse_string(JSON.stringify(d.to_saved_dict()))
		assert_true(RBMLocalStageRepository.validate_draft_shape_for_online(data), "%s: 公開の形の検査も通る" % mode)
		var r := RBMCreatorDraft.new()
		r.restore_from_saved_dict(data)
		assert_true(r.has_awakened_actions(), mode)
		assert_eq(JSON.stringify(r.to_saved_dict()), JSON.stringify(d.to_saved_dict()), "%s: 読み直しても同じ" % mode)
		d.record_clear_check_success()
		var kept: Dictionary = JSON.parse_string(JSON.stringify(d.clear_check_snapshot_for_save()))
		r.restore_clear_check_snapshot(kept)
		assert_true(r.is_clear_check_currently_valid(), "%s: 保存したクリアの記録と一致する" % mode)
		var start := RBMDefinitionLoader.start_battle(r.to_definition(), 3)
		assert_true(start.has("battle"), str(start.get("errors", [])))
		var battle: RBMBattle = start["battle"]
		var names := {}
		for s in battle.boss_def["skills"]:
			names[str(s["id"])] = str(s["display_name"])
		var said := func(log): return _boss(log).map(func(id): return names.get(id, id))
		assert_eq(said.call(_round(battle)), ["かみつき"], mode)
		battle.boss.hp = 400
		assert_eq(said.call(_round(battle)), ["awakening", "巨大隕石"], "%s: 覚醒して1ターン目に必ず大技" % mode)
		assert_eq(said.call(_round(battle)), ["雷鳴の爪"], mode)
		# 裏を変えると、クリアの記録は無効になる
		if simple:
			r.scripted_of(true)[0]["turn"] = 2
		else:
			r.move_turn_action(0, 1, true)
		assert_false(r.is_clear_check_currently_valid(), "%s: 裏の行動を変えたら、もう一度クリアチェックが要る" % mode)

func test_a_boss_without_a_back_saves_exactly_as_before() -> void:
	var d := _draft()
	d.set_awakening(_half_hp())
	for dict in [d.to_saved_dict(), d.battle_content_snapshot(), d.to_definition()["boss"], d.full_authoring_snapshot()]:
		assert_false((dict as Dictionary).has("awakened_actions"), "使っていないボスには新しい項目を書かない（古い記録・公開済みの照合がそのまま合う）")

## 覚醒が無い間は、裏の行動は残るが戦闘にも照合にも入らない（ステップの確認も止めない）。
func test_the_back_is_ignored_without_an_awakening() -> void:
	var d := _draft()
	var claw := _skill(d, "雷鳴の爪")
	d.awakened_normal_action_percentages[claw] = 30.0
	assert_eq(d.awakened_actions_problem(), "")
	assert_true(d.step4_is_valid())
	assert_false((d.to_definition()["boss"] as Dictionary).has("awakened_actions"))
	assert_false(d.battle_content_snapshot().has("awakened_actions"))
	assert_true(d.to_saved_dict().has("awakened_actions"), "保存では残る")
	d.set_awakening(_half_hp())
	assert_ne(d.awakened_actions_problem(), "", "覚醒を入れたら、合計30%は直すまで進めない")
	assert_false(d.step4_is_valid())
	d.awakened_normal_action_percentages[claw] = 100.0
	assert_true(d.step4_is_valid())

## 挑戦する人に見せる技: 裏だけの技には「（覚醒後）」、覚醒が無くて使われない裏の技は出さない。
func test_challengers_see_which_actions_are_only_used_after_awakening() -> void:
	var d := _draft()
	d.copy_front_actions_to_back()
	d.add_scripted_action(1, str(d.skills[0]["skill_id"]), "replace", true)  # 表でも使う技
	assert_eq(d.listed_skills().map(func(e): return e["name"]), ["かみつき"])
	d.set_awakening(_half_hp())
	assert_eq(d.listed_skills().map(func(e): return e["name"]), ["かみつき", tr("%s（覚醒後）") % "かみつき"])

func test_copy_makes_independent_actions_with_the_same_settings() -> void:
	for mode in [RBMCreatorDraft.CREATOR_MODE_SIMPLE, RBMCreatorDraft.CREATOR_MODE_ADVANCED]:
		var d := _draft(mode)
		var id := str(d.skills[0]["skill_id"])
		d.add_scripted_action(2, id, "turn_end_interrupt")
		assert_true(d.can_copy_front_actions_to_back())
		assert_true(d.copy_front_actions_to_back())
		assert_eq(d.skills.size(), 2, "同じ技を2か所で使っていても、写すのは1つ")
		var copied: Array = d.skill_ids_of(true)
		assert_eq(copied.size(), 1)
		assert_ne(copied[0], id)
		assert_eq(int(d.scripted_of(true)[0]["turn"]), 2)
		assert_eq(str(d.scripted_of(true)[0]["skill_id"]), copied[0])
		var changed := d.find_skill(copied[0]).duplicate(true)
		changed["name"] = "黒炎"
		d.update_skill(copied[0], changed)
		assert_eq(str(d.find_skill(id)["name"]), "かみつき", "裏を変えても表は変わらない")
		assert_false(d.copy_front_actions_to_back(), "もう入っている裏には写さない")

func test_copy_is_refused_when_it_would_pass_the_action_limit() -> void:
	var d := _draft()
	while d.skills.size() < RBMCreatorDraft.MAX_SKILLS:
		d.normal_action_percentages[_skill(d, "技%d" % d.skills.size())] = 0.0
	assert_true(d.has_front_actions_to_copy())
	assert_false(d.can_copy_front_actions_to_back())
	assert_false(d.copy_front_actions_to_back())
	assert_eq(d.skills.size(), RBMCreatorDraft.MAX_SKILLS)
	assert_false(d.has_awakened_actions())

func test_removing_an_action_also_removes_it_from_the_back() -> void:
	var d := _draft(RBMCreatorDraft.CREATOR_MODE_ADVANCED)
	d.set_awakening(_half_hp())
	var big := _skill(d, "巨大隕石")
	d.add_turn_action({"mode": "fixed", "entries": [{"skill_id": big}]}, true)
	d.add_scripted_action(1, big, "turn_start_interrupt", true)
	assert_true(d.is_boss_skill_referenced(big))
	d.remove_skill(big)
	assert_false(JSON.stringify(d.to_saved_dict()).contains(big), "どこにも残らない")
	assert_eq(d.awakened_actions_problem() == "", d.turns_of(true).is_empty(), "空のターンが残った時は知らせる")

func test_broken_back_data_is_refused_or_ignored_without_errors() -> void:
	var d := _draft()
	d.set_awakening(_half_hp())
	d.awakened_normal_action_percentages[_skill(d, "雷鳴の爪")] = 100.0
	var good: Dictionary = JSON.parse_string(JSON.stringify(d.to_saved_dict()))
	assert_true(RBMLocalStageRepository.validate_draft_shape_for_online(good))
	for bad in [5, "x", [], {"normal_action_percentages": []}, {"scripted_actions": {}}, {"turn_actions": "x"}, {"scripted_actions": [3]}, {"turn_actions": [null]}, {"normal_action_percentages": {"a": "b"}}]:
		var data := good.duplicate(true)
		data["awakened_actions"] = bad
		assert_false(RBMLocalStageRepository.validate_draft_shape_for_online(data), "形が違う: %s" % [bad])
		RBMCreatorDraft.new().restore_from_saved_dict(data)  # 落ちない
	var dangling := good.duplicate(true)
	dangling["awakened_actions"] = {"normal_action_percentages": {"missing": 100.0}, "scripted_actions": [], "turn_actions": []}
	var r := RBMCreatorDraft.new()
	r.restore_from_saved_dict(dangling)
	var start := RBMDefinitionLoader.start_battle(r.to_definition(), 1)
	assert_true(start.has("battle") or not (start.get("errors", []) as Array).is_empty(), "無い技を指していても落ちない")

# ---------------------------------------------------------------------------
# 作成画面
# ---------------------------------------------------------------------------

func _creator(mode := RBMCreatorDraft.CREATOR_MODE_SIMPLE) -> RBMCreatorMain:
	var creator := RBMCreatorMain.new()
	add_child_autoqfree(creator)
	creator.draft.set_creator_mode(mode)
	creator.draft.boss_name = "裏返すテスト"
	creator.draft.appearance_id = "appearance_dragon"
	var hit := _skill(creator.draft, "かみつき")
	if mode == RBMCreatorDraft.CREATOR_MODE_SIMPLE:
		creator.draft.normal_action_percentages[hit] = 100.0
		creator.draft.normal_actions_enabled = true
	else:
		creator.draft.add_turn_action({"mode": "fixed", "entries": [{"skill_id": hit}]})
	creator.on_skills_changed()
	creator.go_to_step(3)
	return creator

func _step(creator: RBMCreatorMain) -> RBMCreatorStep4:
	return creator._step_views[2]

func _shown(view: Control, node_name: String) -> bool:
	var node := view.find_child(node_name, true, false) as Control
	return node != null and node.is_visible_in_tree()

func _press(view: Control, button_name: String) -> void:
	var b := view.find_child(button_name, true, false) as Button
	assert_not_null(b, button_name)
	assert_true(b.is_visible_in_tree(), "%s が見えている" % button_name)
	assert_false(b.disabled, "%s が押せる" % button_name)
	b.pressed.emit()

func test_the_tag_flips_the_board_and_the_awakening_is_on_the_back() -> void:
	for mode in [RBMCreatorDraft.CREATOR_MODE_SIMPLE, RBMCreatorDraft.CREATOR_MODE_ADVANCED]:
		var creator := _creator(mode)
		var step := _step(creator)
		var view := step._current_view() as Control
		var cassette: RBMCassette = creator._boss_profile_panel.cassette
		await get_tree().process_frame
		assert_true(step._flip_tab.is_visible_in_tree())
		assert_false(_shown(view, "AwakeningHeader"), "%s: 表に覚醒の欄は無い" % mode)
		assert_false(view._board.back)
		_press(step, "FlipTab")
		assert_true(step.is_back(), mode)
		assert_true(view._board.back, "紫の基板")
		assert_true(step._flip_tab.front_side, "札は「表に戻す」になる")
		assert_true(cassette.awakened, "左のカセットは覚醒した姿")
		assert_true(_shown(view, "AwakeningHeader"))
		assert_true(_shown(view, "AddAwakeningButton"))
		assert_eq((view.find_child("AwakeningHeaderHint", true, false) as Label).text, tr("条件を満たすとこの裏の行動に切り替わる"))
		assert_true(_shown(view, "BackMakeButton") and _shown(view, "BackCopyButton"), "%s: 空の裏の2つのボタン" % mode)
		assert_false(_shown(view, "NormalActionHeader") or _shown(view, "NormalActionsHeader"), "空の裏には一覧の見出しを出さない")
		_press(step, "FlipTab")
		assert_false(step.is_back())
		assert_false(cassette.awakened)
		assert_false(_shown(view, "AwakeningHeader") or _shown(view, "BackMakeButton"))
		assert_true(_shown(view, "NormalActionHeader") or _shown(view, "NormalActionsHeader"))

func test_the_copy_button_fills_the_back_and_editing_it_leaves_the_front_alone() -> void:
	var creator := _creator()
	var step := _step(creator)
	var view := step._simple_view
	step.flip()
	_press(view, "BackCopyButton")
	assert_true(creator.draft.has_awakened_actions())
	assert_false(_shown(view, "BackMakeButton"))
	assert_true(_shown(view, "AddNormalActionButton") or _shown(view, "NormalActionHeader"))
	assert_true(_shown(view, "BackUnusedNote"), "覚醒を追加するまで使われないことを知らせる")
	var copied: String = creator.draft.skill_ids_of(true)[0]
	view.set_percentage(copied, 45.0)
	assert_eq(creator.draft.awakened_normal_action_percentages[copied], 45.0)
	assert_eq(creator.draft.normal_action_percentage_total(), 100.0, "表の使用率はそのまま")
	creator.draft.set_awakening(_half_hp())
	creator.on_skills_changed()
	assert_false(_shown(view, "BackUnusedNote"))
	assert_true(_shown(view, "AwakeningCardButton"))
	assert_true(view.validation_message().contains("45"), view.validation_message())
	view._on_delete_normal_pressed(copied)
	assert_false(creator.draft.has_awakened_actions())
	assert_true(_shown(view, "BackMakeButton"), "全部消したら、最初の案内に戻る")
	assert_eq(creator.draft.normal_action_percentages.size(), 1, "表の行動は消えない")

func test_the_make_button_opens_the_add_sheet_and_scripted_turns_count_from_awakening() -> void:
	var creator := _creator()
	var step := _step(creator)
	var view := step._simple_view
	step.flip()
	_press(view, "BackMakeButton")
	assert_true(view._add_choice_view.visible)
	assert_true(view.escape())
	assert_true(view._list_view.visible)
	assert_true(_shown(view, "NormalActionHeader") and _shown(view, "ScriptedActionHeader"), "やめても、一覧から足せる")
	assert_true(_shown(view, "PercentageTotalLabel"))
	assert_eq((view.find_child("PercentageTotalLabel", true, false) as Label).text, tr("ここが空のままなら表の通常行動を使います"))
	creator.draft.add_scripted_action(1, _skill(creator.draft, "巨大隕石"), "replace", true)
	creator.on_skills_changed()
	assert_eq((view.find_child("ScriptedActionTurn_0", true, false) as Label).text, tr("覚醒して%dターン目") % 1)
	assert_true(creator.draft.scripted_actions.is_empty())
	assert_eq(view.guide_page_id(), "make_awakened_actions")

func test_hardcore_back_adds_edits_and_moves_only_its_own_turns() -> void:
	var creator := _creator(RBMCreatorDraft.CREATOR_MODE_ADVANCED)
	var step := _step(creator)
	var view := step._advanced_view
	step.flip()
	_press(view, "BackMakeButton")
	assert_true(view._turn_view.visible)
	assert_eq(view._turn_title.text, tr("覚醒して%dターン目の設定") % 1)
	view._on_turn_cancel_pressed()
	assert_true(_shown(view, "AddTurnButton") and _shown(view, "AddExtraActionButton"))
	var a := _skill(creator.draft, "巨大隕石")
	var b := _skill(creator.draft, "黒炎")
	creator.draft.add_turn_action({"mode": "fixed", "entries": [{"skill_id": a}]}, true)
	creator.draft.add_turn_action({"mode": "fixed", "entries": [{"skill_id": b}]}, true)
	creator.on_skills_changed()
	view._open_turn(1)
	assert_eq(view._turn_title.text, tr("覚醒して%dターン目の設定") % 2)
	view._on_turn_delete_pressed()
	assert_eq(creator.draft.turns_of(true).size(), 1)
	assert_eq(creator.draft.turn_actions.size(), 1, "表のターンはそのまま")
	assert_true(creator.draft.find_skill(b).is_empty(), "使わなくなった技は消える")
	assert_eq(view.guide_page_id(), "make_awakened_actions")

## 左の札の「覚醒」は、覚醒を保存した時・消した時にその場で変わる（2026-12-30 の不具合の直し）。
func test_the_left_card_shows_the_awakening_at_once() -> void:
	for mode in [RBMCreatorDraft.CREATOR_MODE_SIMPLE, RBMCreatorDraft.CREATOR_MODE_ADVANCED]:
		var creator := _creator(mode)
		var step := _step(creator)
		step.flip()
		var panel: Control = creator._boss_profile_panel
		var words := func() -> String:
			return "\n".join(panel.find_children("*", "Label", true, false).map(func(l): return l.text))
		var none: String = words.call()
		_press(step._current_view(), "AddAwakeningButton")
		step._advanced_view._pending_conditions = [{"type": "hp_at_most", "percent": 50.0}]
		_press(step._advanced_view, "EntryConfirmButton")
		assert_true(creator.draft.has_awakening())
		assert_ne(words.call(), none, "%s: 保存したらすぐ変わる" % mode)
		assert_true(step.is_back() and creator._boss_profile_panel.cassette.awakened, "%s: 裏のまま" % mode)
		_press(step._current_view(), "AwakeningEdit" if mode == RBMCreatorDraft.CREATOR_MODE_SIMPLE else "AwakeningEditButton")
		_press(step._advanced_view, "EntryDeleteButton")
		assert_false(creator.draft.has_awakening())
		assert_eq(words.call(), none, "%s: 消したらすぐ戻る" % mode)

func test_leaving_the_step_turns_the_board_back_to_the_front() -> void:
	var creator := _creator()
	var step := _step(creator)
	step.flip()
	creator.go_to_step(2)
	assert_false(step.is_back())
	assert_false(creator._boss_profile_panel.cassette.awakened)
	creator.go_to_step(3)
	assert_false(step.is_back())
	step.flip()
	assert_true(step.escape(), "裏の Esc は、まず表へ戻る")
	assert_false(step.is_back())
	assert_false(step.escape())

func test_a_boss_that_cannot_awaken_sees_why_and_nothing_else() -> void:
	for mode in [RBMCreatorDraft.CREATOR_MODE_SIMPLE, RBMCreatorDraft.CREATOR_MODE_ADVANCED]:
		var creator := _creator(mode)
		creator.draft.appearance_id = "appearance_slime"
		creator.on_skills_changed()
		var step := _step(creator)
		step.flip()
		var view := step._current_view() as Control
		assert_true(_shown(view, "AwakeningUnsupportedNote"))
		assert_true((view.find_child("AddAwakeningButton", true, false) as Button).disabled)
		assert_false(_shown(view, "BackMakeButton"))
		assert_false(creator._boss_profile_panel.cassette.awakened)

## 裏返る動き: 途中で止めても必ず面が替わり、部品は元の描画の層に戻る。
func test_the_flip_animation_always_ends_on_the_new_side_and_cleans_up() -> void:
	var creator := _creator()
	var step := _step(creator)
	var mask := get_viewport().canvas_cull_mask
	RBMDeskFx.mode = "on"
	step.flip()
	var fx := creator.find_child("BoardFlipFx", true, false) as RBMBoardFlipFx
	assert_not_null(fx)
	assert_true(fx.blocks_input, "動いている間は押せない")
	fx.stop()
	assert_true(step.is_back(), "絵を取る前に終わっても、面は替わる")
	assert_true(creator._boss_profile_panel.cassette.awakened)
	step.flip()
	fx = creator.get_child(-1)
	assert_true(fx.is_playing())
	fx._drawn = true
	fx._step(6.0)
	assert_false(step.is_back())
	assert_true(creator._boss_profile_panel.cassette.awakened, "横を向くまでは前の姿のまま")
	assert_eq(get_viewport().canvas_cull_mask & RBMBoardFlipFx.LAYER, 0, "本物の基板は隠れている")
	fx.stop()
	assert_false(creator._boss_profile_panel.cassette.awakened)
	assert_eq(get_viewport().canvas_cull_mask, mask)
	assert_eq(step._views_root.visibility_layer, 1)
	for c in step._views_root.find_children("*", "CanvasItem", true, false):
		if (c as CanvasItem).visibility_layer != 1:
			fail_test("%s の描画の層が戻っていない" % c.name)
			break

func test_the_trial_can_use_the_back_too() -> void:
	RBMEdition.set_demo_for_testing(true)
	var creator := _creator()
	var step := _step(creator)
	step.flip()
	_press(step._simple_view, "BackCopyButton")
	assert_true(creator.draft.has_awakened_actions())

# ---- 本物のマウス（2026-12-30、実際の画面で札が押せなかった不具合）

func _hovered_at(screen: SubViewport, at: Vector2) -> String:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	screen.push_input(motion, true)
	var c := screen.gui_get_hovered_control()
	return str(c.name) if c != null else ""

func test_the_flip_tag_can_be_pressed_everywhere_it_can_be_seen() -> void:
	for mode in [RBMCreatorDraft.CREATOR_MODE_SIMPLE, RBMCreatorDraft.CREATOR_MODE_ADVANCED]:
		var main := _creator(mode)
		# GUT 自身の画面がマウスを取るので、作成画面だけの画面へ入れて調べる
		var screen := SubViewport.new()
		screen.size = Vector2i(1280, 720)
		add_child_autoqfree(screen)
		main.reparent(screen)
		main.go_to_step(3)
		var step4: RBMCreatorStep4 = main._step_views[2]
		await wait_process_frames(3)
		var rect := step4._flip_tab.get_global_rect()
		for p: Vector2 in [Vector2(8, 16), Vector2(rect.size.x - 8, 16), rect.size * 0.5, Vector2(20, rect.size.y - 6), Vector2(rect.size.x - 12, rect.size.y - 6)]:
			assert_eq(_hovered_at(screen, rect.position + p), "FlipTab", "%s %s" % [mode, p])
		assert_ne(_hovered_at(screen, rect.position + Vector2(rect.size.x * 0.5, 2)), "FlipTab", "基板の後ろに隠れた所は基板のもの")

func test_the_reason_for_not_moving_on_is_shown_above_the_flip_tag() -> void:
	var main := _creator()
	var step4: RBMCreatorStep4 = main._step_views[2]
	main.has_reached_summary = true
	main.on_skills_changed()
	await wait_process_frames(2)
	assert_false(step4._flip_tab.get_global_rect().intersects(main._return_to_summary_button.get_global_rect()), "「最終確認へ戻る」と札は重ならない")
	main.draft.percentages_of(false)[main.draft.percentages_of(false).keys()[0]] = 40.0
	assert_false(main.press_next())
	await wait_process_frames(2)
	assert_eq(main.current_step, 3)
	assert_true(step4._problem_plate.is_visible_in_tree())
	assert_eq(step4._problem_label.text, step4.validation_message())
	assert_eq(main._status_label.text, "", "同じ文を2か所に出さない")
	assert_true(step4._problem_plate.get_global_rect().end.y <= step4._flip_tab.get_global_rect().position.y + 12.0)
	main.draft.percentages_of(false)[main.draft.percentages_of(false).keys()[0]] = 100.0
	main.on_skills_changed()
	assert_false(step4._problem_plate.visible, "直したら消える")
	assert_true(main.press_next())
	assert_eq(main.current_step, 4)
	main.go_to_step(2)
	assert_eq(main._return_to_summary_button.get_index(), main._next_button.get_index() - 1, "ほかの STEP では「次へ」の隣")

func test_a_new_awakening_condition_starts_at_half_hp() -> void:
	for mode in [RBMCreatorDraft.CREATOR_MODE_SIMPLE, RBMCreatorDraft.CREATOR_MODE_ADVANCED]:
		var main := _creator(mode)
		var step4 := _step(main)
		step4.set_back(true)
		assert_false(main.draft.has_awakening(), "作り始めたボスに覚醒は入っていない")
		_press(step4._current_view(), "AddAwakeningButton")
		assert_true(step4._advanced_view._pending_conditions.is_empty(), "開いただけでは条件も入らない")
		step4._advanced_view._on_add_condition_pressed()
		assert_eq(step4._advanced_view._pending_conditions, [{"type": "hp_at_most", "percent": 50.0}])
		_press(step4._advanced_view, "EntryConfirmButton")
		assert_eq((main.draft.awakening["conditions"] as Array).map(func(c): return [c["type"], c["percent"]]), [["hp_at_most", 50.0]])
