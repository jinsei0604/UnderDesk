extends GutTest

## 上に重ねて出す窓（ガイド・終了の確認・戦闘のメニューと確認）が、後ろの画面の部品に隠れず、押せることの回帰テスト（2026-12-24）。
##
## ユーザーの報告: ボス作成の STEP3 でガイドを開くと、行動の一覧がガイドの上に重なって出た。
## 原因: STEP3 の一覧に、設定の紙を開いていない時も z_index が付いたままだった。
## 同じ形の不具合: 窓の×の確認（「変更内容を保存しますか？」）が、STEP3 の一覧・設定の紙・ステータス編集・テストバトル・
## クリアチェックの後ろに隠れて、×を押しても何も起きないように見えた。

const Order := preload("res://tests/bossmaker/overlay_order.gd")

const TEST_DIR := "user://bossmaker_test_overlay_order/stages"
const TMP_APP_ID := "user://test_steam_dev_appid_overlay_order.local.txt"

var _view: SubViewport

func before_each() -> void:
	# 本物の Steam と、本物の保存データに触れない
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR)
	RBMSteamConfig.set_local_dev_app_id_path_for_testing(TMP_APP_ID)
	var file := FileAccess.open(TMP_APP_ID, FileAccess.WRITE)
	file.store_string("480")
	file.close()

func after_each() -> void:
	RBMEdition.reset_for_testing()
	_remove_recursive(TEST_DIR)
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	RBMSteamConfig.set_local_dev_app_id_path_for_testing("")
	if FileAccess.file_exists(TMP_APP_ID):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_APP_ID))
	await get_tree().process_frame

func _remove_recursive(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for f in dir.get_files():
		DirAccess.remove_absolute(path + "/" + f)
	for d in dir.get_directories():
		_remove_recursive(path + "/" + d)
	DirAccess.remove_absolute(path)

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func _open_creator(mode: String) -> RBMCreatorMain:
	# GUT 自身の画面が重ならないよう、別の小さな画面（SubViewport）の中で開く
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
	var d := main.draft
	d.boss_name = "重なりの確認"
	d.appearance_id = "appearance_dragon"
	d.hp = 9000
	d.atk = 60
	d.spd = 40
	var bite := d.add_skill({"name": "ひっかき", "type": "attack", "target": "single", "attribute": "FIRE", "atk_multiplier": 1.0})
	var ice := d.add_skill({"name": "吹雪", "type": "attack", "target": "all", "attribute": "ICE", "atk_multiplier": 1.0})
	if mode == "advanced":
		d.add_turn_action({"mode": "fixed", "entries": [{"skill_id": bite}]})
		d.add_turn_action({"mode": "random", "entries": [{"skill_id": bite, "weight": 50.0}, {"skill_id": ice, "weight": 50.0}]})
	else:
		d.normal_action_percentages[bite] = 50.0
		d.normal_action_percentages[ice] = 50.0
		d.normal_actions_enabled = true
		d.add_scripted_action(3, ice, "replace")
	for c in ["hero", "butler", "healer", "samurai"]:
		d.add_party_character(c)
	main.on_skills_changed()
	main.on_party_changed()
	main._refresh()
	await _frames(3)
	return main

func _click(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	_view.push_input(move, true)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		_view.push_input(ev, true)
	await _frames(3)

func _press(root: Node, node_name: String) -> void:
	var b := root.find_child(node_name, true, false) as Control
	assert_not_null(b, "%s がある" % node_name)
	if b != null:
		await _click(b.get_global_rect().get_center())

func _esc() -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ESCAPE
		ev.physical_keycode = KEY_ESCAPE
		ev.pressed = pressed
		_view.push_input(ev)
	await _frames(3)

func _exit_window(main: RBMCreatorMain) -> Control:
	return main.find_child("DesktopExitDialogOverlay", true, false) as Control

## 確認の窓が一番手前にあり、マウスで「キャンセル」を押すと閉じ、もう一度出して Esc でも閉じる。
func _check_exit_window(main: RBMCreatorMain, where: String) -> void:
	assert_true(main.request_window_close(), "%s: 未保存なので確認が出る" % where)
	await _frames(3)
	assert_eq(Order.problems(_view, _exit_window(main)), [], "%s: 確認の窓が一番手前" % where)
	await _press(main, "ExitConfirmCancelButton")
	assert_false(main._exit_confirm_panel.visible, "%s: 「キャンセル」をマウスで押すと閉じる" % where)
	main.request_window_close()
	await _frames(3)
	await _esc()
	assert_false(main._exit_confirm_panel.visible, "%s: Esc でも閉じる" % where)

# ---------------------------------------------------------------------------
# どの STEP でも

func test_guide_and_exit_window_are_in_front_on_every_step() -> void:
	for mode in ["simple", "advanced"]:
		var main := await _open_creator(mode)
		for step in range(1, main.step_count() + 1):
			var where := "%s STEP%d" % [mode, step]
			main.go_to_step(step)
			await _frames(2)
			await _click(main._guide_button.get_global_rect().get_center())
			assert_true(main.is_guide_open(), "%s: ガイドが開く" % where)
			assert_eq(Order.problems(_view, main._guide), [], "%s: ガイドが一番手前" % where)
			await _press(main._guide, "DemoGuideCloseButton")
			assert_false(main.is_guide_open(), "%s: 「とじる」をマウスで押すと閉じる" % where)
			await _click(main._exit_button.get_global_rect().get_center())
			assert_true(main._exit_confirm_panel.visible, "%s: 「作成を終了」で確認が出る" % where)
			assert_eq(Order.problems(_view, _exit_window(main)), [], "%s: 確認の窓が一番手前" % where)
			await _press(main, "ExitConfirmCancelButton")
			assert_false(main._exit_confirm_panel.visible, "%s: 「キャンセル」で閉じる" % where)
		_view.queue_free()
		await _frames(2)

## 開いている紙を、画面に見えている「キャンセル」「やめる」を押して閉じる（一覧に戻るまで）。
func _close_sheet(view: Control) -> void:
	for i in range(4):
		if view._list_view.visible:
			return
		for b in view.find_children("*Cancel*", "Button", true, false):
			if (b as Button).is_visible_in_tree():
				await _click((b as Button).get_global_rect().get_center())
				break

## 行動の一覧を手前に出すのは、設定の紙を開いている間だけ（閉じたら戻す）。
func test_step3_list_is_lifted_only_while_a_sheet_is_open() -> void:
	for mode in ["simple", "advanced"]:
		var main := await _open_creator(mode)
		main.go_to_step(3)
		await _frames(2)
		var step3 := main._current_view() as RBMCreatorStep4
		var view: Control = step3._advanced_view if mode == "advanced" else step3._simple_view
		var scroll: Control = view._scroll_container
		assert_eq(scroll.z_index, 0, "%s: 一覧だけの時" % mode)
		await _press(main, "AddTurnButton" if mode == "advanced" else "AddNormalActionButton")
		assert_true((view._dim as Control).is_visible_in_tree(), "%s: 紙が開いた" % mode)
		assert_gt(scroll.z_index, view._dim.z_index, "%s: 紙の中身は暗い幕より手前" % mode)
		await _close_sheet(view)
		assert_false((view._dim as Control).is_visible_in_tree(), "%s: 紙が閉じた" % mode)
		assert_eq(scroll.z_index, 0, "%s: 閉じたら戻す" % mode)
		_view.queue_free()
		await _frames(2)

## 前の STEP に戻っても、上の STEP の札どうしが重ならない（「✓」が消えた札が太いまま残って、次の札に重なっていた）。
func test_step_tabs_do_not_overlap_after_going_back() -> void:
	for mode in ["simple", "advanced"]:
		var main := await _open_creator(mode)
		var tabs := main._header.get_meta("desktop_tabs") as RBMDesktopParts.StepTabs
		var last := main.step_count()
		var on_the_way := {}
		for step in range(1, last + 1):
			main.go_to_step(step)
			await _frames(2)
			on_the_way[step] = _tab_rects(tabs)
		for step in range(last, 0, -1):
			main.go_to_step(step)
			await _frames(2)
			assert_eq(_tab_rects(tabs), on_the_way[step], "%s STEP%d: 進んだ時と同じ並び" % [mode, step])
		main.go_to_step(last)
		await _frames(2)
		main.go_to_step(1)  # 一気に戻る（上の札を押した時）
		await _frames(2)
		var rects := _tab_rects(tabs)
		for i in range(rects.size() - 1):
			assert_lte((rects[i] as Rect2).end.x, (rects[i + 1] as Rect2).position.x, "%s: 札%dが次の札に重ならない" % [mode, i + 1])
		_view.queue_free()
		await _frames(2)

## 今の工程の札だけは太字。中国語の太字はふつうの字より1文字ごとに1ドット広い（2027-01-02: 細い字の幅で測っていて、次の札に重なっていた）。
func test_step_tabs_fit_in_every_language() -> void:
	var was := TranslationServer.get_locale()
	for locale in RBMLocale.SUPPORTED_LOCALES:
		TranslationServer.set_locale(locale)
		for mode in ["simple", "advanced"]:
			var main := await _open_creator(mode)
			var tabs := main._header.get_meta("desktop_tabs") as RBMDesktopParts.StepTabs
			for step in range(1, main.step_count() + 1):
				main.go_to_step(step)
				await _frames(2)
				var rects := _tab_rects(tabs)
				for i in range(rects.size() - 1):
					assert_lte((rects[i] as Rect2).end.x, (rects[i + 1] as Rect2).position.x, "%s %s STEP%d: 札%dが次の札に重ならない" % [locale, mode, step, i + 1])
				assert_lte((rects[-1] as Rect2).end.x, 1280.0, "%s %s STEP%d: 最後の札も画面の中" % [locale, mode, step])
			_view.queue_free()
			await _frames(2)
	TranslationServer.set_locale(was)

func _tab_rects(tabs: RBMDesktopParts.StepTabs) -> Array:
	var out := []
	for b in tabs.buttons():
		out.append(b.get_rect())
	return out

# ---------------------------------------------------------------------------
# 窓の×（ゲームの窓を閉じる）は、どの画面が開いていても押せる

func test_exit_window_is_in_front_of_open_sheets() -> void:
	var main := await _open_creator("simple")
	main.go_to_step(3)
	await _frames(2)
	var simple = (main._current_view() as RBMCreatorStep4)._simple_view
	await _press(main, "AddNormalActionButton")
	assert_true(simple._dim.is_visible_in_tree())
	await _check_exit_window(main, "行動を追加する紙")
	assert_true(simple._dim.is_visible_in_tree(), "確認を閉じても、紙は開いたまま")
	simple.escape()
	main.go_to_step(4)
	await _frames(2)
	await _press(main, "StatusEditButton")
	var party := main._current_view() as RBMCreatorStep5Party
	assert_true(party._sheet_layer.visible, "ステータス編集が開いた")
	await _check_exit_window(main, "ステータス編集")
	assert_true(party._sheet_layer.visible, "確認を閉じても、ステータス編集は開いたまま")
	party.escape()
	main._show_only(main._appearance_picker)
	await _frames(3)
	await _check_exit_window(main, "外見の選択")
	assert_true(main._appearance_picker.visible, "確認を閉じても、外見の選択のまま")

func test_exit_window_is_in_front_of_hardcore_turn_sheet() -> void:
	var main := await _open_creator("advanced")
	main.go_to_step(3)
	await _frames(2)
	var advanced = (main._current_view() as RBMCreatorStep4)._advanced_view
	await _press(main, "AddTurnButton")
	assert_true(advanced._dim.is_visible_in_tree())
	await _check_exit_window(main, "ターンの紙")
	assert_true(advanced._dim.is_visible_in_tree(), "確認を閉じても、紙は開いたまま")

func test_exit_window_is_in_front_of_test_battle_and_clear_check() -> void:
	var main := await _open_creator("simple")
	assert_true(bool(main.press_test_battle().get("ok", false)))
	await _frames(4)
	await _check_exit_window(main, "テストバトル")
	assert_true(main._test_battle_view.visible, "確認を閉じても、テストバトルのまま")
	assert_false(main._test_battle_view._quit_confirm.visible, "Esc は確認の窓だけが受け取る（テストバトルの終了の確認は出さない）")
	main._show_only(main._steps_root)
	main.press_clear_check()
	await _frames(4)
	await _check_exit_window(main, "クリアチェックの前")
	assert_true(main._clear_check_view.visible, "Esc で、クリアチェックの画面までは閉じない")
	main.press_save()
	await _frames(4)
	await _check_exit_window(main, "保存の画面")
	assert_true(main._save_view.visible, "Esc で、保存の画面までは閉じない")

## 確認の窓は別の層にあるので、ボス作成を離れたら一緒に隠す（別の画面の上に残らない）。
func test_exit_window_does_not_stay_over_other_screens() -> void:
	var main := await _open_creator("simple")
	main.request_window_close()
	await _frames(2)
	assert_true(_exit_window(main).is_visible_in_tree())
	main.visible = false
	assert_false(_exit_window(main).is_visible_in_tree(), "ボス作成を隠すと、窓も隠れる")
	main.visible = true
	assert_true(_exit_window(main).is_visible_in_tree())

## 窓が出ている間は、キーボードで後ろの画面のボタンを選べない。閉じたら元のボタンに戻る。
func test_exit_window_keeps_the_keyboard_inside() -> void:
	var main := await _open_creator("simple")
	main.go_to_step(2)
	await _frames(2)
	main._exit_button.grab_focus()
	await _click(main._exit_button.get_global_rect().get_center())
	await _frames(2)
	var window := _exit_window(main)
	for i in 5:
		var owner := _view.gui_get_focus_owner()
		assert_not_null(owner, "何かが選ばれている")
		if owner == null:
			return
		assert_true(window.is_ancestor_of(owner), "選べるのは窓の中だけ: %s" % owner.name)
		var next := owner.find_next_valid_focus()
		if next != null:
			next.grab_focus()
	await _press(main, "ExitConfirmCancelButton")
	await _frames(2)
	assert_eq(_view.gui_get_focus_owner(), main._exit_button, "閉じたら「作成を終了」に戻る")

## 登場の演出の途中で窓の × を押した時も、確認の窓をキーボードで動かせる（2027-01-02。演出の「入力を止める板」が選択を持ったままで、
## 演出が終わるまで矢印も Esc も効かなかった）。やめたら板へ戻るので、演出の間のキーは戦闘画面へ届かない。
func test_exit_window_takes_the_keyboard_during_an_entrance() -> void:
	var main := await _open_creator("simple")
	main.press_test_battle()
	await _frames(4)
	var overlay := preload("res://src/bossmaker/visuals/encounter/rbm_encounter_overlay.gd").new()
	main._test_battle_view.add_child(overlay)
	await _frames(2)
	assert_eq(_view.gui_get_focus_owner(), overlay.blocker, "演出の間は、板が選択を預かる")
	assert_true(main.request_window_close(), "未保存なので確認が出る")
	await _frames(3)
	var owner := _view.gui_get_focus_owner()
	assert_true(owner is Button and _exit_window(main).is_ancestor_of(owner), "確認の窓のボタンが選ばれている")
	await _esc()
	assert_false(main._exit_confirm_panel.visible, "Esc で閉じる")
	assert_eq(_view.gui_get_focus_owner(), overlay.blocker, "演出が続いていれば、板へ戻る")

# ---------------------------------------------------------------------------
# 戦闘のメニュー・確認の窓は、大技の演出（z_index 80〜96）とダメージの数字（120）より手前

func test_battle_menu_and_windows_are_in_front_of_effects_and_numbers() -> void:
	var main := await _open_creator("simple")
	main.press_test_battle()
	await _frames(4)
	var battle := main._test_battle_view
	var ui = battle._world_battle
	var stage: Control = ui.stage
	var numbers := stage.find_child("DamageNumbers", true, false) as CanvasItem
	assert_not_null(numbers)
	# 演出の代わりに、数字と同じ高さの絵を画面いっぱいに出す
	var effect := ColorRect.new()
	effect.color = Color.RED
	effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	effect.z_index = numbers.z_index
	stage.add_child(effect)
	effect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.toggle_menu()
	await _frames(2)
	assert_eq(Order.problems(_view, ui._menu), [], "メニュー")
	await _click(battle._quit_button.get_global_rect().get_center())
	assert_false(ui.menu_is_open(), "選んだらメニューは閉じる")
	assert_true(battle._quit_confirm.visible, "やめる確認が出る")
	assert_eq(Order.problems(_view, battle._quit_confirm), [], "やめる確認")
	battle._quit_confirm.visible = false
	(battle.find_child("LogButton", true, false) as Button).pressed.emit()
	await _frames(2)
	assert_eq(Order.problems(_view, battle._log_window_overlay["overlay"]), [], "ログ")

# ---------------------------------------------------------------------------
# 挑戦の棚

func _shelf() -> RBMChallengeEntry:
	var steam := RBMFakeSteamAdapter.new()
	steam.configure_unavailable()
	var auth := RBMSteamAuth.new()
	auth.set_adapter_for_testing(steam)
	add_child_autoqfree(auth)
	auth.initialize()
	var api := RBMFakeBossApiAdapter.new()
	add_child_autoqfree(api)
	var rows := []
	for i in 6:
		rows.append({"id": "b%d" % i, "boss_name": "ボス%d" % i, "author_name": "作者", "creator_mode": "simple", "appearance_id": "appearance_slime",
			"unique_challengers": 10, "unique_clearers": 3, "published_at": "2026-12-01T00:00:00+00:00"})
	api.configure_list_popular_response({"ok": true, "bosses": rows})
	var recorder := RBMOnlineChallengeRecorder.new()
	add_child_autoqfree(recorder)
	recorder.set_steam_auth_for_testing(auth)
	recorder.set_api_adapter_for_testing(api)
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	add_child_autoqfree(_view)
	var entry := RBMChallengeEntry.new()
	entry.set_online_api_adapter_for_testing(api)
	entry.set_online_recorder_for_testing(recorder)
	_view.add_child(entry)
	entry.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _frames(2)
	entry.enter_challenge()
	await _frames(3)
	return entry

## 「はこのうら」を開いている間も、暗くしていない上の帯の「ガイド」「とじる」はマウスで押せる。
## ガイドは箱より手前に出て、閉じると箱に戻る。
func test_shelf_top_bar_works_while_the_box_is_open() -> void:
	var entry := await _shelf()
	var list := entry._online_list_view
	await _press(list, "OnlineBossRow_b1")
	assert_true(list.is_detail_open(), "箱を開いた")
	await _press(list, "OnlineListGuideButton")
	assert_not_null(entry._guide, "ガイドが開いた")
	if entry._guide == null:
		return
	assert_true(entry._guide.visible, "ガイドが開いた")
	assert_eq(entry._guide.current_page(), RBMDemoGuide.page_index_of("online"), "オンラインのページ")
	assert_eq(Order.problems(_view, entry._guide), [], "ガイドが一番手前")
	await _press(entry._guide, "DemoGuideCloseButton")
	assert_false(entry._guide.visible)
	assert_true(list.is_detail_open(), "閉じると箱に戻る")
	watch_signals(entry)
	await _press(list, "OnlineListBackButton")
	assert_signal_emitted(entry, "exit_requested", "「とじる」でホームへ")

## 棚の「ガイド」は、体験版でも製品版でも、オンラインのページを開く（ページの名前が無いと別のページが開いてしまう）。
func test_shelf_guide_page_exists_in_both_editions() -> void:
	for demo in [false, true]:
		RBMEdition.set_demo_for_testing(demo)
		assert_gte(RBMDemoGuide.page_index_of("online"), 0, "demo=%s" % demo)
