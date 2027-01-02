extends GutTest

## ボス作成 STEP3 の紙（行動を作る・指定行動・覚醒・HARDCORE のターンの行動）が、本物の矢印で押せることの回帰テスト（2026-12-23）。
##
## 紙の後ろの暗い幕（Step3SheetDim）は top_level なので、重なりの見た目（z_index）に関係なく、ほかの部品より先に矢印を受け取る。
## そのままだと紙の上のボタンが1つも押せない（ボタンの pressed を直接鳴らすテストでは見つからなかった）。
## ここでは矢印を動かし、その場所で本当に反応する部品（gui_get_hovered_control）を確かめる。

var _view: SubViewport

func after_each() -> void:
	await get_tree().process_frame

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func _open_step3(mode: String) -> RBMCreatorMain:
	# GUT 自身の画面が矢印を受け取らないよう、別の小さな画面（SubViewport）の中で開く
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child_autoqfree(_view)
	var root := RBMGameRoot.new()
	_view.add_child(root)
	await _frames(2)
	root._show_only(root.creator_entry)
	root.creator_entry.enter_create()
	root.creator_entry._on_new_pressed()
	if mode == "advanced":
		root.creator_entry._on_choose_advanced_mode_pressed()
	else:
		root.creator_entry._on_choose_simple_mode_pressed()
	var main: RBMCreatorMain = root.creator_entry.main
	main.draft.boss_name = "矢印の確認"
	main.draft.appearance_id = "appearance_dragon"
	main._refresh()
	main.go_to_step(3)
	await _frames(4)
	return main

func _hover(at: Vector2) -> Control:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	_view.push_input(ev, true)
	return _view.gui_get_hovered_control()

func _click(at: Vector2) -> void:
	_hover(at)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		_view.push_input(ev, true)
	await _frames(3)

func _click_named(root: Node, node_name: String) -> void:
	var c := root.find_child(node_name, true, false) as Control
	assert_not_null(c, "%s がある" % node_name)
	if c != null:
		assert_true(c.is_visible_in_tree(), "%s が見えている" % node_name)
		await _click(c.get_global_rect().get_center())

## 見えている範囲（スクロールの窓で切り取る）
func _seen(c: Control) -> Rect2:
	var r := c.get_global_rect()
	var p := c.get_parent()
	while p is Control:
		if p is ScrollContainer or (p as Control).clip_contents:
			r = r.intersection((p as Control).get_global_rect())
		p = p.get_parent()
	return r

## 紙の上の見えているボタンが、矢印を乗せた時に自分で反応すること。戻り値は調べた数
func _assert_buttons_answer(view: Control, sheet: Control, what: String) -> int:
	var paper := sheet.get_global_rect()
	var n := 0
	var blocked := []
	for node in view.find_children("*", "BaseButton", true, false):
		var b := node as BaseButton
		if not b.is_visible_in_tree() or b.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		var r := _seen(b)
		if r.size.x < 8.0 or r.size.y < 8.0 or not paper.has_point(r.get_center()):
			continue
		var got := _hover(r.get_center())
		n += 1
		if got == null or not (got == b or b.is_ancestor_of(got)):
			blocked.append("%s ← %s" % [b.name, got.name if got != null else "なし"])
	assert_eq(blocked, [], "%s: 紙の上のボタンが矢印に反応する" % what)
	return n

func test_simple_sheets_answer_the_mouse_and_the_dim_blocks_outside() -> void:
	var main := await _open_step3("simple")
	var step: Control = main._step_views[2]
	await _click_named(step, "AddNormalActionButton")
	var view := (step.find_children("Step3SheetDim", "", true, false).filter(func(d): return d.is_visible_in_tree()) as Array)
	assert_eq(view.size(), 1, "暗い幕が1枚出ている")
	if view.is_empty():
		return
	var dim := view[0] as Control
	var owner_view = dim.get_parent()
	assert_gt(_assert_buttons_answer(owner_view, owner_view._sheet, "行動を作る"), 6, "紙の上のボタンを調べた")
	# 紙の外は幕が受け取る（後ろの画面を押せない）
	assert_eq(_hover(Vector2(6, 360)), dim, "紙の外は暗い幕が止める")
	assert_eq(_hover(Vector2(1274, 700)), dim, "紙の外は暗い幕が止める")

func test_scripted_action_footer_stays_on_screen_and_works() -> void:
	var main := await _open_step3("simple")
	var step: Control = main._step_views[2]
	var add := step.find_child("AddScriptedActionButton", true, false) as Control
	assert_not_null(add)
	await _click(add.get_global_rect().get_center())
	var dims := step.find_children("Step3SheetDim", "", true, false).filter(func(d): return d.is_visible_in_tree())
	assert_eq(dims.size(), 1)
	if dims.is_empty():
		return
	var view = dims[0].get_parent()
	var create := view.find_child("CreateNewActionButton", true, false) as Control
	if create != null and create.is_visible_in_tree():
		await _click(create.get_global_rect().get_center())
	await _frames(2)
	assert_true(view._sheet_footer.visible, "下の「やめる」「追加する」の段が出ている")
	assert_true(Rect2(0, 0, 1280, 720).encloses(view._sheet_footer.get_global_rect()), "画面の中に収まる")
	assert_almost_eq(view._scroll_container.get_global_rect().end.y, view._sheet_footer.get_global_rect().position.y, 1.0, "一覧の窓は下の段の上で終わる")
	for at in [0, 99999]:
		view._scroll_container.scroll_vertical = at
		await _frames(2)
		var row: Control = view._editor_actions_row
		assert_true(row.is_visible_in_tree() and view._sheet.get_global_rect().grow(1).encloses(row.get_global_rect()), "動かしても紙の中に見えている")
		_assert_buttons_answer(view, view._sheet, "指定行動")

func test_hardcore_sheets_answer_the_mouse() -> void:
	var main := await _open_step3("advanced")
	var view = (main._step_views[2] as RBMCreatorStep4)._advanced_view
	await _click_named(view, "AddTurnButton")
	if not view._dim.visible:
		view._open_turn(0)
		await _frames(3)
	assert_true(view._dim.visible, "ターンの紙が開いている")
	assert_gt(_assert_buttons_answer(view, view._sheet, "ターンの行動"), 1)
	view._open_add_choice("turn")
	await _frames(3)
	assert_gt(_assert_buttons_answer(view, view._sheet, "行動の足し方"), 0)
	view._open_entry_for_new_creation()
	await _frames(3)
	assert_gt(_assert_buttons_answer(view, view._sheet, "行動を作る"), 6)
	view._open_awakening()
	await _frames(3)
	assert_gt(_assert_buttons_answer(view, view._sheet, "覚醒"), 3)
	assert_eq(_hover(Vector2(6, 360)), view._dim, "紙の外は暗い幕が止める")

## 控えの札: まだ1人も入れていない5枚でも、全部が紙の中に収まり、名前が札からはみ出さない
func test_bench_cards_fit_in_both_languages() -> void:
	var before := TranslationServer.get_locale()
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		for count in [0, 1, 2]:
			var main := await _open_step3("simple")
			for id in ["hero", "butler"].slice(0, count):
				main.draft.add_party_character(id)
			main.go_to_step(main.party_step())
			await _frames(3)
			var bench := main._step_views[3].find_child("PartyBench", true, false) as Control
			assert_not_null(bench)
			var paper := bench.get_global_rect()
			var cards := bench.find_children("SelectCharacterButton_*", "Button", true, false)
			assert_eq(cards.size(), 5 - count)
			for c: Button in cards:
				assert_true(paper.encloses(c.get_global_rect()), "%s %d人: %s が紙の中" % [locale, count, c.name])
				var name_label := c.find_child("Name", true, false) as Label
				var font := name_label.get_theme_font("font")
				var w := font.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_label.get_theme_font_size("font_size")).x
				assert_lte(name_label.position.x + w, c.size.x + 0.5, "%s %d人: 名前「%s」が札の中" % [locale, count, name_label.text])
	TranslationServer.set_locale(before)

## 名前を決めると、その場で左のカセットのラベルと右上の名前が変わる（次のページへ進むのを待たない）
func test_name_is_printed_on_the_cassette_as_soon_as_it_is_confirmed() -> void:
	var main := await _open_step3("simple")
	main.go_to_step(1)
	await _frames(4)
	var cassette: RBMCassette = null
	for node in main._boss_profile_panel.find_children("*", "", true, false):
		if node is RBMCassette:
			cassette = node
	assert_not_null(cassette)
	(main.find_child("EditNameButton", true, false) as Button).pressed.emit()
	(main._step_views[0]._name_edit as LineEdit).text = "紅蓮の竜王"
	(main.find_child("ConfirmNameButton", true, false) as Button).pressed.emit()
	await _frames(2)
	assert_eq(cassette.boss_name, "紅蓮の竜王")
	assert_string_starts_with((main._header.get_meta("desktop_bar") as RBMDesktopParts.Bar).file_text, "紅蓮の竜王")

## 強さのバーを本物の矢印で引くと、HP は 100・ATK は 10・SPD は 5 ずつにそろう（下書き・数字の欄も同じ値）。数字の欄は1ずつのまま
func test_stat_bars_snap_while_dragging_with_the_mouse() -> void:
	var main := await _open_step3("simple")
	main.go_to_step(2)
	await _frames(4)
	var step: Control = main._step_views[1]
	for info in [["HP", 100], ["ATK", 10], ["SPD", 5]]:
		var bar := step.find_child("%sSlider" % info[0], true, false) as HSlider
		var spin := step.find_child("%sSpin" % info[0], true, false) as SpinBox
		assert_not_null(bar)
		var r := bar.get_global_rect()
		var k := (bar.value - bar.min_value) / (bar.max_value - bar.min_value)
		var from := Vector2(r.position.x + 15.0 + (r.size.x - 30.0) * k, r.get_center().y)
		_hover(from)
		_button(from, true)
		var seen := []
		for i in range(1, 24):
			var ev := InputEventMouseMotion.new()
			ev.position = from + Vector2(i * 7.0, 0)
			ev.global_position = ev.position
			ev.relative = Vector2(7, 0)
			ev.button_mask = MOUSE_BUTTON_MASK_LEFT
			_view.push_input(ev, true)
			await get_tree().process_frame
			seen.append(int(bar.value))
		_button(from + Vector2(161, 0), false)
		await _frames(2)
		var drafted: int = {"HP": main.draft.hp, "ATK": main.draft.atk, "SPD": main.draft.spd}[info[0]]
		assert_gt(drafted, int(bar.min_value), "%s が動いた" % info[0])
		assert_eq(seen.filter(func(v): return v % int(info[1]) != 0 and v != int(bar.min_value) and v != int(bar.max_value)), [], "%s は %d ずつ" % info)
		assert_eq(drafted, int(bar.value), "%s 下書きも同じ" % info[0])
		assert_eq(int(spin.value), int(bar.value), "%s 数字の欄も同じ" % info[0])
		spin.value = spin.value + 1
		await _frames(1)
		assert_eq(int(bar.value) % int(info[1]), 1, "%s 数字の欄からは1ずつ変えられる" % info[0])

func _button(at: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	ev.position = at
	ev.global_position = at
	_view.push_input(ev, true)
