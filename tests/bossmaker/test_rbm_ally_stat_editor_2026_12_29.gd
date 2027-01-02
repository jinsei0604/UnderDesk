extends GutTest
## 2026-12-29 ユーザーの決定: 味方のステータス編集の作り直し。
## 能力は横いっぱいのバー（目盛りは全部同じ間隔、右の端が上限）。SPD と最大SP の上限は 999。
## 「全員」で編成の全員を同じ数値にできる。技の値は「技の強さ」のタブに分けた。

const FIELDS := ["hp", "atk", "spd", "max_sp"]

func before_each() -> void:
	RBMLocale.set_locale("ja")

func after_each() -> void:
	RBMLocale.set_locale("ja")

func _open(party: Array, mode: String = RBMCreatorDraft.CREATOR_MODE_SIMPLE, prepare: Callable = Callable()) -> RBMCreatorStep5Party:
	var main := RBMCreatorMain.new()
	main.size = Vector2(1280, 720)
	add_child_autofree(main)
	main.draft.set_creator_mode(mode)
	for id in party:
		main.draft.add_party_character(id)
	if prepare.is_valid():
		prepare.call(main.draft)
	main.go_to_step(main.party_step())
	var step := main._step_views[3] as RBMCreatorStep5Party
	step.refresh()
	step.select_character(party[0])
	step.open_status_sheet()
	await get_tree().process_frame
	await get_tree().process_frame
	return step

func _press(step: RBMCreatorStep5Party, button_name: String) -> void:
	(step.find_child(button_name, true, false) as BaseButton).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame

func _spin(step: RBMCreatorStep5Party, owner_id: String, field: String) -> SpinBox:
	return step.find_child("AllyStatOverrideSpin_%s_%s" % [owner_id, field], true, false) as SpinBox

func _bar(step: RBMCreatorStep5Party, owner_id: String, field: String) -> RBMCreatorStep5Party.MarkedStatBar:
	return step.find_child("AllyStatOverrideBar_%s_%s" % [owner_id, field], true, false) as RBMCreatorStep5Party.MarkedStatBar

func _note(step: RBMCreatorStep5Party, owner_id: String, field: String) -> String:
	return (step.find_child("AllyStatOverrideNote_%s_%s" % [owner_id, field], true, false) as Label).text

# --- バー ------------------------------------------------------------------

func test_marks_are_evenly_spaced_and_end_at_the_limit() -> void:
	var step := await _open(["hero"])
	for field in FIELDS:
		var bar := _bar(step, "hero", field)
		var marks: Array = bar.marks
		assert_eq(int(marks[0]), 1, field)
		assert_eq(int(marks[-1]), RBMDefinitionLoader.ally_stat_override_max(field), "%s: 右の端は入れられる上限" % field)
		for i in range(marks.size()):
			assert_almost_eq(bar.position_of(float(marks[i])), float(i) / float(marks.size() - 1), 0.0001, "%s: %d 番目の目盛りは同じ間隔" % [field, i])
	assert_eq(RBMDefinitionLoader.ally_stat_override_max("spd"), 999)
	assert_eq(RBMDefinitionLoader.ally_stat_override_max("max_sp"), 999)
	assert_eq(RBMDefinitionLoader.BOSS_SPD_MAX, 500, "ボスの SPD の上限は変えない")

func test_bar_grows_without_going_back_and_reaches_both_ends() -> void:
	var step := await _open(["hero"])
	for field in FIELDS:
		var bar := _bar(step, "hero", field)
		var last := 0
		for i in range(641):
			var v := bar.stat_at(float(i) / 640.0)
			assert_true(v >= last, "%s: 右へ動かすと減らない（%d の次が %d）" % [field, last, v])
			last = v
		assert_eq(bar.stat_at(0.0), 1, field)
		assert_eq(bar.stat_at(1.0), RBMDefinitionLoader.ally_stat_override_max(field), field)

func test_bar_and_number_box_follow_each_other() -> void:
	var step := await _open(["hero"])
	var bar := _bar(step, "hero", "hp")
	bar.value = bar.position_of(4000.0)
	assert_eq(int(_spin(step, "hero", "hp").value), 4000)
	assert_eq(int(step.draft.effective_character_def("hero")["hp"]), 4000)
	_spin(step, "hero", "hp").value = 12345
	assert_eq(bar.stat, 12345, "数の欄では1ずつ入れられる")
	assert_almost_eq(bar.value, bar.position_of(12345.0), 0.0001)
	assert_eq(int(step.draft.effective_character_def("hero")["hp"]), 12345, "バーの位置に合わせて丸めない")
	assert_eq(_note(step, "hero", "hp"), "標準 650")

func test_arrow_keys_move_one_step() -> void:
	var step := await _open(["hero"])
	var bar := _bar(step, "hero", "spd")
	bar.grab_focus()
	for pair in [["ui_right", 105], ["ui_right", 110], ["ui_left", 105]]:
		var e := InputEventAction.new()
		e.action = pair[0]
		e.pressed = true
		bar._gui_input(e)
		assert_eq(int(_spin(step, "hero", "spd").value), pair[1], pair[0])

# --- 上限 ------------------------------------------------------------------

func test_new_values_stop_at_999_but_older_saved_max_sp_still_loads() -> void:
	var draft := RBMCreatorDraft.new()
	draft.add_party_character("hero")
	assert_true(draft.set_ally_stat_override("hero", "max_sp", 999))
	assert_false(draft.set_ally_stat_override("hero", "max_sp", 1000))
	assert_false(draft.set_ally_stat_override("hero", "spd", 1000))
	assert_true(RBMDefinitionLoader.validate_ally_stat_override_value("max_sp", 5000), "前の版で公開されたボスは読める")
	assert_false(RBMDefinitionLoader.validate_ally_stat_override_value("max_sp", 100000))
	assert_false(RBMDefinitionLoader.validate_ally_stat_override_value("spd", 1000))
	assert_eq(draft._restore_ally_overrides({"hero": {"stats": {"max_sp": 5000}}}), {"hero": {"stats": {"max_sp": 5000}}}, "続きから開いても値を落とさない")

func test_an_older_large_max_sp_is_shown_as_it_is_until_changed() -> void:
	var step := await _open(["hero"], RBMCreatorDraft.CREATOR_MODE_SIMPLE, func(d: RBMCreatorDraft) -> void:
		d.set_ally_stat_override("hero", "max_sp", 5000, true))
	var spin := _spin(step, "hero", "max_sp")
	assert_eq(int(spin.value), 5000)
	assert_eq(_bar(step, "hero", "max_sp").position_of(5000.0), 1.0)
	spin.value = 4000
	assert_eq(int(spin.value), 999, "変えたら今の上限まで")
	assert_eq(int(step.draft.effective_character_def("hero")["max_sp"]), 999)

func test_everyone_page_also_lowers_an_older_large_max_sp() -> void:
	var step := await _open(["hero", "healer"], RBMCreatorDraft.CREATOR_MODE_SIMPLE, func(d: RBMCreatorDraft) -> void:
		d.set_ally_stat_override("hero", "max_sp", 5000, true))
	await _press(step, "StatusEditAll")
	_spin(step, "all", "max_sp").value = 4000
	assert_eq(int(_spin(step, "all", "max_sp").value), 999)
	assert_eq(_bar(step, "all", "max_sp").stat, 999, "見えている値と入った値が同じ")
	for id in ["hero", "healer"]:
		assert_eq(int(step.draft.effective_character_def(id)["max_sp"]), 999, id)

# --- 全員 ------------------------------------------------------------------

func test_everyone_card_needs_two_members() -> void:
	var alone := await _open(["hero"])
	assert_null(alone.find_child("StatusEditAll", true, false))
	var pair := await _open(["hero", "healer"])
	assert_not_null(pair.find_child("StatusEditAll", true, false))

func test_everyone_sets_the_same_value_in_both_modes() -> void:
	var ids := ["hero", "butler", "tank", "samurai"]
	for mode in [RBMCreatorDraft.CREATOR_MODE_SIMPLE, RBMCreatorDraft.CREATOR_MODE_ADVANCED]:
		var step := await _open(ids, mode)
		await _press(step, "StatusEditAll")
		assert_false((step.find_child("PerformanceTabButton", true, false) as Control).is_visible_in_tree(), "全員のページにタブは無い")
		assert_eq(_note(step, "all", "hp"), "ばらばら")
		assert_eq(_spin(step, "all", "hp").get_line_edit().text, "—")
		assert_true(step.draft.ally_overrides.is_empty(), "開いただけでは変わらない")
		_spin(step, "all", "hp").value = 5000
		_bar(step, "all", "atk").value = _bar(step, "all", "atk").position_of(1000.0)
		for id in ids:
			var now := step.draft.effective_character_def(id)
			assert_eq(int(now["hp"]), 5000, id)
			assert_eq(int(now["atk"]), 1000, id)
			assert_eq(int(now["spd"]), int(step.draft.master_character_def(id)["spd"]), "%s: 触っていない能力はそのまま" % id)
			assert_eq((step.find_child("StatusEditMemberState_%s" % id, true, false) as Label).text, "変更あり")
		assert_eq(_note(step, "all", "hp"), "全員同じ")
		await _press(step, "StatusEditMember_tank")
		assert_eq(int(_spin(step, "tank", "hp").value), 5000, "1人のページにも出る")

## 欄が「—」の時は、1人目と同じ数を打っても全員に入る。何も打たなければ変わらない。
func test_typing_the_first_members_value_applies_to_everyone() -> void:
	var step := await _open(["hero", "butler", "healer"])
	await _press(step, "StatusEditAll")
	var edit := _spin(step, "all", "hp").get_line_edit()
	edit.grab_focus()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(edit.text, "", "選ぶと空になる")
	edit.release_focus()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(edit.text, "—")
	assert_true(step.draft.ally_overrides.is_empty(), "何も打たなければ変わらない")
	edit.grab_focus()
	await get_tree().process_frame
	await get_tree().process_frame
	for c in "650":  # 本物のキー入力
		var key := InputEventKey.new()
		key.pressed = true
		key.unicode = c.unicode_at(0)
		get_viewport().push_input(key, true)
	assert_eq(edit.text, "650")
	edit.release_focus()
	await get_tree().process_frame
	await get_tree().process_frame
	for id in ["hero", "butler", "healer"]:
		assert_eq(int(step.draft.effective_character_def(id)["hp"]), 650, id)
	assert_eq(_note(step, "all", "hp"), "全員同じ")
	assert_eq(edit.text, "650")

func test_reset_everyone_keeps_skill_changes_and_cancel_restores_everything() -> void:
	var step := await _open(["hero", "healer"], RBMCreatorDraft.CREATOR_MODE_SIMPLE, func(d: RBMCreatorDraft) -> void:
		d.set_ally_stat_override("hero", "hp", 1200)
		d.set_ally_skill_override("hero", "hero_slash", "sp_cost", 33))
	var before := step.draft.ally_overrides.duplicate(true)
	await _press(step, "StatusEditAll")
	_spin(step, "all", "spd").value = 999
	assert_eq(int(step.draft.effective_character_def("healer")["spd"]), 999)
	await _press(step, "ResetAllyStatsButton_all")
	assert_false((step.draft.ally_overrides.get("hero", {}) as Dictionary).has("stats"))
	assert_eq(int(step.draft.ally_overrides["hero"]["skills"]["hero_slash"]["sp_cost"]), 33, "技の値はそのまま")
	assert_false(step.draft.ally_overrides.has("healer"))
	assert_eq(_note(step, "all", "hp"), "ばらばら")
	await _press(step, "StatusEditCloseButton")
	assert_eq(step.draft.ally_overrides, before, "「やめる」で開く前に戻る")
	step.open_status_sheet()
	await get_tree().process_frame
	assert_true((step.find_child("PerformanceTabButton", true, false) as Control).is_visible_in_tree(), "開き直すと1人のページ")

# --- 置き方 ----------------------------------------------------------------

func test_nothing_overlaps_in_either_language() -> void:
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		var step := await _open(["tank", "butler", "healer", "samurai"])
		var sheet := (step.find_child("StatusEditSheet", true, false) as Control).get_global_rect()
		var close := (step.find_child("StatusEditCloseButton", true, false) as Control).get_global_rect()
		var cards: Array[Rect2] = []
		for c in step._members_box.get_children():
			if not c.is_queued_for_deletion():
				cards.append((c as Control).get_global_rect())
				for label in c.find_children("*", "Label", true, false):
					assert_true((c as Control).get_global_rect().encloses((label as Label).get_global_rect()), "%s: 「%s」が札の中" % [locale, label.text])
		assert_eq(cards.size(), 5)
		for i in range(cards.size()):
			assert_true(sheet.encloses(cards[i]), "%s: 札 %d が紙の中" % [locale, i])
			assert_false(cards[i].intersects(close), "%s: 札 %d が「やめる」に重ならない" % [locale, i])
			if i > 0:
				assert_true(cards[i].position.y >= cards[i - 1].end.y, "%s: 札どうしが重ならない" % locale)
		await _press(step, "StatusEditAll")
		var hint := (step.find_child("StatusEditAllHint", true, false) as Control).get_global_rect()
		assert_false(hint.intersects((step.find_child("ResetAllyStatsButton_all", true, false) as Control).get_global_rect()), "%s: 説明と戻すボタン" % locale)
		for field in FIELDS:
			var bar := _bar(step, "all", field).get_global_rect()
			var note := (step.find_child("AllyStatOverrideNote_all_%s" % field, true, false) as Control).get_global_rect()
			assert_true(note.end.x <= bar.position.x, "%s: %s の説明がバーに重ならない" % [locale, field])
			assert_eq(bar.position.x, _bar(step, "all", "hp").get_global_rect().position.x, "%s: バーの左がそろう" % locale)
			assert_true(_spin(step, "all", field).get_global_rect().end.x <= sheet.end.x, "%s: 数の欄が紙の中" % locale)

# --- 表示の直し（2027-01-01 発売前の検査） ----------------------------------

## 英語の Lightning は属性の列より長く、その行の数の欄だけ右へずれて言葉にくっついていた。
func test_the_columns_line_up_even_with_the_longest_attribute_word() -> void:
	for locale in ["en", "ja"]:
		RBMLocale.set_locale(locale)
		for id in ["healer", "hero", "butler", "tank", "samurai"]:
			var step := await _open([id])
			await _press(step, "SkillPowerTabButton")
			var head := step.find_child("SkillTableHeader", true, false) as HBoxContainer
			for node in step.find_children("SkillAttributeLabel_*", "Label", true, false):
				var cell := node.get_parent() as Control
				var line := cell.get_parent() as HBoxContainer
				var what := "%s %s %s" % [locale, id, (node as Label).text]
				assert_true((node as Control).get_global_rect().end.x <= cell.get_global_rect().end.x - 6.0, "%s: 言葉が列からはみ出さない" % what)
				for i in [1, 2, 3, 4]:
					assert_almost_eq((line.get_child(i) as Control).global_position.x, (head.get_child(i) as Control).global_position.x, 0.5, "%s: %d 列目の左が見出しとそろう" % [what, i])
			for node in step.find_children("SkillNameLabel_*", "Label", true, false):
				var label := node as Label
				var wide := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
				assert_true(wide <= label.size.x, "%s %s: 技の名前が切れない（%d > %d）" % [locale, label.text, wide, label.size.x])

## 「全員」の数がばらばらの時の「—」は、点の字に無くて細い線1本になり、ほとんど見えなかった。
func test_the_dash_for_mixed_values_is_drawn_with_the_dot_letters() -> void:
	var font := RBMDesktop.dot_font() as FontFile
	assert_true(Array(font.get_glyph_list(0, Vector2i(8, 0))).has("—".unicode_at(0)))
	assert_eq(font.get_string_size("—", HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.DOT_SIZE).x, 14.0, "6 点の線と 1 点のすき間（1 点 = 2px）")
