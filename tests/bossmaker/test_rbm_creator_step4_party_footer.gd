extends GutTest

## Creator STEP4（攻略パーティ）が下部の帯（戻る/次へ/作成を終了）に重ならないことの回帰テスト。
##
## 2026-10-17 UI 刷新（案C）: STEP4 は「編成（戦場）・仲間の札・人物の札」を中央の欄に収め、画面全体は
## スクロールしない。使用可能スキル・性能調整は「ステータス編集」で重ねて開き、長い一覧はその中（タブ領域、
## 最小160px）だけがスクロールする。使用可能スキルの操作ボタン（編集 / 決定・キャンセル）はどのスクロールにも
## 入れず、タブ領域の下に常に表示する。横スクロールは無し。
## 2026-12-21（試作 13〜15）: 編成は4つの札・右に選んだ人の紙・下に控えの札。「ステータス編集」は画面いっぱいの紙で、
## 「強さ」「使える技」の一覧だけがその中でスクロールし（収まる時は動かない）、下の「やめる」「決定」は最初から見えている。
## 下の段は 戻る・次へ（StepNavRow）。「作成を終了」は上の帯へ移った。

const PARTY := ["hero", "butler", "samurai", "healer"]

func after_each() -> void:
	await get_tree().process_frame

## 上中央モニターの初期化(_init_battle)は完了前に解放するとエラーになるため、
## 完了を待ってから停止する(test_rbm_creator_no_horizontal_scroll.gdと同じ)。
func _make_root() -> RBMGameRoot:
	get_tree().root.size = Vector2i(1280, 720)
	var root := RBMGameRoot.new()
	add_child_autoqfree(root)
	await get_tree().process_frame
	await get_tree().process_frame
	return root

func _open_step4(root: RBMGameRoot, mode: String, party_ids: Array, open_sheet: bool = true) -> RBMCreatorStep5Party:
	root._show_only(root.creator_entry)
	root.creator_entry.enter_create()
	root.creator_entry._on_new_pressed()
	if mode == "advanced":
		root.creator_entry._on_choose_advanced_mode_pressed()
	else:
		root.creator_entry._on_choose_simple_mode_pressed()
	var main: RBMCreatorMain = root.creator_entry.main
	main.draft.boss_name = "帯の確認"
	for id in party_ids:
		main.draft.add_party_character(id)
	main._refresh()
	main.go_to_step(main.party_step())
	await _frames(3)
	var party: RBMCreatorStep5Party = main._step_views[3]
	party.select_character(str(party_ids[0]))
	if open_sheet:
		await _press(party, "StatusEditButton")
	await _frames(2)
	return party

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func _main(root: RBMGameRoot) -> RBMCreatorMain:
	return root.creator_entry.main

func _canvas(party: RBMCreatorStep5Party) -> Control:
	return party.find_child("PartyStepCanvas", true, false) as Control

func _tab(party: RBMCreatorStep5Party) -> ScrollContainer:
	return party.find_child("SelectedCharacterTabScroll", true, false) as ScrollContainer

func _range(scroll: ScrollContainer) -> float:
	var bar := scroll.get_v_scroll_bar()
	return max(0.0, bar.max_value - bar.page)

func _press(node: Node, button_name: String) -> void:
	var button := node.find_child(button_name, true, false) as Button
	assert_not_null(button, "expected %s" % button_name)
	button.pressed.emit()
	await _frames(2)

func _footer_rect(main: RBMCreatorMain) -> Rect2:
	return main._nav_row.get_global_rect()

## 表示中のSTEP4の部品のうち、実際に見える部分（祖先のScrollContainer・切り取る部品で切り取った
## 範囲）が下部の帯へ入り込んでいるものの名前。
func _controls_drawn_over_footer(party: RBMCreatorStep5Party, footer: Rect2) -> Array:
	var over := []
	for node in party.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or c.size.x <= 0.0 or c.size.y <= 0.0:
			continue
		var visible := c.get_global_rect()
		var ancestor := c.get_parent()
		while ancestor != null and ancestor != party:
			if ancestor is ScrollContainer or (ancestor is Control and (ancestor as Control).clip_contents):
				visible = visible.intersection((ancestor as Control).get_global_rect())
			ancestor = ancestor.get_parent()
		if visible.size.y > 0.5 and visible.intersects(footer):
			over.append(str(c.name))
	return over

func _assert_above_footer(party: RBMCreatorStep5Party, main: RBMCreatorMain, label: String) -> void:
	var footer := _footer_rect(main)
	assert_true(_canvas(party).get_global_rect().end.y <= footer.position.y + 0.5, "%s: STEP4は下部の帯より上で終わること" % label)
	assert_eq(_controls_drawn_over_footer(party, footer), [], "%s: 表示中の部品が下部の帯へ入り込まないこと" % label)
	for scroll in party.find_children("*", "ScrollContainer", true, false):
		assert_eq((scroll as ScrollContainer).scroll_horizontal, 0, "%s: 横には動かないこと" % label)
		assert_eq((scroll as ScrollContainer).horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED, "%s: 横スクロールは無し" % label)

## 「ステータス編集」の紙の下の段（「やめる」「決定」）。
func _sheet_buttons_rect(party: RBMCreatorStep5Party) -> Rect2:
	var close := party.find_child("StatusEditCloseButton", true, false) as Control
	var confirm := party.find_child("StatusEditConfirmButton", true, false) as Control
	return close.get_global_rect().merge(confirm.get_global_rect())

## 「ステータス編集」の紙が画面の中に収まり、一覧がその中・下のボタンより上にあること。
func _assert_sheet_layout(party: RBMCreatorStep5Party, label: String) -> void:
	assert_true(party.is_status_sheet_open(), "%s: ステータス編集が開いていること" % label)
	var sheet := party.find_child("StatusEditSheet", true, false) as Control
	assert_true(Rect2(0, 0, 1280, 720).encloses(sheet.get_global_rect()), "%s: 紙が画面の中" % label)
	var buttons := _sheet_buttons_rect(party)
	assert_true(sheet.get_global_rect().encloses(buttons), "%s: 「やめる」「決定」が紙の中" % label)
	var tab := _tab(party)
	assert_true(sheet.get_global_rect().encloses(tab.get_global_rect()), "%s: 一覧が紙の中" % label)
	assert_lte(tab.get_global_rect().end.y, buttons.position.y + 0.5, "%s: 一覧は下のボタンより上で終わること" % label)
	assert_gte(tab.size.y, RBMCreatorStep5Party.TAB_SCROLL_MIN_HEIGHT_PX - 0.5, "%s: 一覧は最小の高さを保つこと" % label)
	assert_eq(tab.scroll_horizontal, 0, "%s: 横には動かないこと" % label)
	assert_eq(tab.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED, "%s: 横スクロールは無し" % label)
	for button_name in ["StatusEditCloseButton", "StatusEditConfirmButton", "PerformanceTabButton", "SkillPowerTabButton", "SkillsTabButton"]:
		var button := party.find_child(button_name, true, false) as Control
		assert_true(button.is_visible_in_tree(), "%s: %s が見える" % [label, button_name])
		assert_true(sheet.get_global_rect().encloses(button.get_global_rect()), "%s: %s が紙の中" % [label, button_name])
		var ancestor := button.get_parent()
		while ancestor != null and ancestor != party:
			assert_false(ancestor is ScrollContainer, "%s: %sはスクロールの中に入れないこと" % [label, button_name])
			ancestor = ancestor.get_parent()

## 一覧の最後の行まで（必要ならスクロールして）見えること。
func _assert_last_row_reachable(party: RBMCreatorStep5Party, pattern: String, label: String) -> void:
	var tab := _tab(party)
	var last: Control = null
	for node in party._tab_content.find_children(pattern, "", true, false):
		var c := node as Control
		if c != null and c.is_visible_in_tree() and (last == null or c.get_global_rect().end.y > last.get_global_rect().end.y):
			last = c
	assert_not_null(last, "%s: 一覧の行がある" % label)
	if last == null:
		return
	if _range(tab) > 0.0:
		tab.scroll_vertical = int(ceil(tab.get_v_scroll_bar().max_value))
		await _frames(2)
		assert_gt(tab.scroll_vertical, 0, "%s: 一覧の中でスクロールできる" % label)
	assert_true(tab.get_global_rect().grow(0.5).encloses(last.get_global_rect()), "%s: 最後の行まで一覧の中で見えること" % label)

## 操作ボタンがどのScrollContainerにも入っておらず、最初から全体が見え、下部の帯より上にあること。
func _assert_action_always_visible(party: RBMCreatorStep5Party, main: RBMCreatorMain, button_name: String, label: String) -> void:
	var button := party.find_child(button_name, true, false) as Control
	assert_not_null(button, "%s: %s" % [label, button_name])
	if button == null:
		return
	assert_true(button.is_visible_in_tree(), "%s: %sが表示されていること" % [label, button_name])
	var ancestor := button.get_parent()
	while ancestor != null and ancestor != party:
		assert_false(ancestor is ScrollContainer, "%s: %sはスクロールの中に入れないこと" % [label, button_name])
		ancestor = ancestor.get_parent()
	var rect := button.get_global_rect()
	assert_true(party.get_global_rect().encloses(rect), "%s: %sの全体がSTEP4内に見えること" % [label, button_name])
	assert_true(rect.end.y <= _footer_rect(main).position.y + 0.5, "%s: %sは下部の帯より上にあること" % [label, button_name])

## 編成の画面（ステータス編集を開く前）: 3人・4人のどちらでも、編成・仲間の札・人物の札とその操作が
## 下部の帯より上に収まる。
func test_formation_bench_and_sheet_fit_above_the_footer() -> void:
	var root := await _make_root()
	for mode in ["simple", "advanced"]:
		for ids in [["hero", "butler", "samurai"], PARTY]:
			var party := await _open_step4(root, mode, ids, false)
			var label := "%s %d人" % [mode, ids.size()]
			_assert_above_footer(party, _main(root), label)
			for button_name in ["StatusEditButton", "RemoveCharacterButton_hero", "SelectCharacterButton_tank", "FormationSlot_0", "FormationSlot_%d" % (ids.size() - 1)]:
				_assert_action_always_visible(party, _main(root), button_name, label)
			party.select_character("tank")
			await _frames(2)
			_assert_action_always_visible(party, _main(root), "AddCharacterButton", "%s 編成の外の人" % label)

func test_normal_state_fits_without_scrolling_the_whole_step() -> void:
	var root := await _make_root()
	for mode in ["simple", "advanced"]:
		var party := await _open_step4(root, mode, PARTY)
		_assert_sheet_layout(party, "%s 強さ" % mode)
		await _assert_last_row_reachable(party, "AllyStatOverrideRow_*", "%s 強さ" % mode)
		await _press(party, "SkillPowerTabButton")
		_assert_sheet_layout(party, "%s 技の強さ" % mode)
		await _assert_last_row_reachable(party, "CharacterSkillCard_*", "%s 技の強さ" % mode)
		await _press(party, "SkillsTabButton")
		_assert_sheet_layout(party, "%s 使える技" % mode)
		await _assert_last_row_reachable(party, "SkillAllowRow_*", "%s 使える技" % mode)
		await _press(party, "PerformanceTabButton")
		await _press(party, "StatusEditConfirmButton")
		assert_false(party.is_status_sheet_open(), "%s: 「決定」で閉じる" % mode)
		_assert_above_footer(party, _main(root), "%s 閉じた後" % mode)

## 使える技: 「やめる」「決定」は開いた直後から見え、一覧だけがその上でスクロールし、
## 一覧を最後までスクロールしてもボタンは動かない。
func test_skills_edit_buttons_are_shown_from_the_start_and_only_the_list_scrolls() -> void:
	var root := await _make_root()
	for mode in ["simple", "advanced"]:
		var party := await _open_step4(root, mode, PARTY)
		await _press(party, "SkillsTabButton")
		_assert_sheet_layout(party, "%s 使える技(直後)" % mode)
		var before := _sheet_buttons_rect(party)
		await _assert_last_row_reachable(party, "SkillCheck_hero_*", "%s 使える技" % mode)
		assert_eq(_sheet_buttons_rect(party), before, "%s: 「やめる」「決定」は一覧をスクロールしても同じ位置に表示されたままであること" % mode)
		await _press(party, "StatusEditCloseButton")
		_assert_above_footer(party, _main(root), "%s 閉じた後" % mode)

## 全員を調整済み（CUSTOM）にしても、仲間の札・編集のボタンは画面全体を動かさずに見える。
func test_customized_members_keep_the_edit_button_visible_without_scrolling_the_whole_step() -> void:
	var root := await _make_root()
	root._show_only(root.creator_entry)
	root.creator_entry.enter_create()
	root.creator_entry._on_new_pressed()
	root.creator_entry._on_choose_advanced_mode_pressed()
	var main := _main(root)
	for id in ["hero", "butler", "tank", "healer"]:
		main.draft.add_party_character(id)
		main.draft.set_ally_stat_override(id, "hp", 1500)
	main._refresh()
	main.go_to_step(main.party_step())
	await _frames(3)
	var party: RBMCreatorStep5Party = main._step_views[3]
	party.select_character("hero")
	await _frames(2)
	for id in ["hero", "butler", "tank", "healer"]:
		assert_not_null(party.find_child("CustomBadgeLabel_%s" % id, true, false), "%s: 調整済みの印を出すこと" % id)
	_assert_action_always_visible(party, main, "StatusEditButton", "HARDCORE CUSTOM")
	_assert_above_footer(party, main, "HARDCORE CUSTOM")
	await _press(party, "StatusEditButton")
	_assert_sheet_layout(party, "HARDCORE CUSTOM")
	assert_eq((party.find_child("AllyStatOverrideSpin_hero_hp", true, false) as SpinBox).value, 1500.0, "ステータス編集の能力は調整後の値")

func _wheel(down: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	event.pressed = true
	event.factor = 1.0
	return event

## タブ領域のホイール1刻みは40px。端では動かさない（受け取らない）。
func test_tab_wheel_moves_40px_per_notch_and_stops_at_the_ends() -> void:
	var root := await _make_root()
	var party := await _open_step4(root, "advanced", PARTY)
	await _press(party, "PerformanceTabButton")
	var tab := _tab(party)
	# 2026-12-21: 今の表は1画面に収まるので、一覧の枠を低くして、収まらない時の動きを確かめる
	tab.size = Vector2(tab.size.x, RBMCreatorStep5Party.TAB_SCROLL_MIN_HEIGHT_PX)
	await _frames(2)
	var bottom := int(_range(tab))
	assert_gt(bottom, 80, "sanity: 低い枠では一覧がはみ出す")
	assert_eq(RBMCreatorStep5Party.TAB_SCROLL_WHEEL_STEP_PX, 40.0)
	tab.scroll_vertical = 0
	party._on_tab_scroll_gui_input(_wheel(true), tab)
	assert_eq(tab.scroll_vertical, 40, "1刻みで40px下へ")
	party._on_tab_scroll_gui_input(_wheel(true), tab)
	assert_eq(tab.scroll_vertical, 80)
	party._on_tab_scroll_gui_input(_wheel(false), tab)
	assert_eq(tab.scroll_vertical, 40, "1刻みで40px上へ")
	tab.scroll_vertical = bottom - 10
	party._on_tab_scroll_gui_input(_wheel(true), tab)
	assert_eq(tab.scroll_vertical, bottom, "最下部を越えない")
	party._on_tab_scroll_gui_input(_wheel(true), tab)
	assert_eq(tab.scroll_vertical, bottom, "最下部ではそれ以上動かない")
	tab.scroll_vertical = 0
	party._on_tab_scroll_gui_input(_wheel(false), tab)
	assert_eq(tab.scroll_vertical, 0, "最上部ではそれ以上動かない")
