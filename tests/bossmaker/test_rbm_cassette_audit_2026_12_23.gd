extends GutTest

## 「パソコンとカセットの世界」を一度に実装した後の見直し（2026-12-23）で見つけた不具合の回帰テスト。
## キーと矢印は、GUT の画面に取られないよう、別の小さな画面（SubViewport）の中へ本物の入力として送る。
## - 「使うターン」のマス: もう一度押しても印と数字の字体が残る
## - 言語を変えた時、ホームの上の帯の字がその場で並び直る
## - 公開の演出の間は、キーが後ろの画面に届かない（公開した直後の Enter で公開を取り下げない）
## - 保存した後の画面・最終確認の公開の状態・確かめる窓・長い名前

const TEST_DIR := "user://bossmaker_test_cassette_audit/stages"

var _view: SubViewport
var _saved_locale := "ja"
var _tmp_steam_appid_path := "user://test_steam_dev_appid_cassette_audit.local.txt"

func before_each() -> void:
	_saved_locale = RBMLocale.current_locale()
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR)
	RBMSteamConfig.set_local_dev_app_id_path_for_testing(_tmp_steam_appid_path)
	var file := FileAccess.open(_tmp_steam_appid_path, FileAccess.WRITE)
	file.store_string("480")
	file.close()

func after_each() -> void:
	RBMLocale.set_locale(_saved_locale)
	_remove_recursive(TEST_DIR)
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	RBMSteamConfig.set_local_dev_app_id_path_for_testing("")
	if FileAccess.file_exists(_tmp_steam_appid_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_tmp_steam_appid_path))
	await get_tree().process_frame

func _remove_recursive(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if entry != "." and entry != "..":
			var full := path + "/" + entry
			if dir.current_is_dir():
				_remove_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func _open_view() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child_autoqfree(_view)

func _open_home() -> RBMGameRoot:
	_open_view()
	var root := RBMGameRoot.new()
	_view.add_child(root)
	await _frames(3)
	return root

func _open_creator(mode: String = "simple") -> RBMCreatorMain:
	var root := await _open_home()
	root._show_only(root.creator_entry)
	root.creator_entry.enter_create()
	root.creator_entry._on_new_pressed()
	if mode == "advanced":
		root.creator_entry._on_choose_advanced_mode_pressed()
	else:
		root.creator_entry._on_choose_simple_mode_pressed()
	await _frames(2)
	return root.creator_entry.main

func _hover(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	_view.push_input(ev, true)

func _click(at: Vector2) -> void:
	_hover(at)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		_view.push_input(ev, true)
	await _frames(2)

func _key(code: Key, shift: bool = false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.shift_pressed = shift
		ev.pressed = pressed
		_view.push_input(ev, true)
	await _frames(2)

func _make_cleared(main: RBMCreatorMain, boss_name: String = "見直しのボス") -> void:
	var draft := main.draft
	draft.boss_name = boss_name
	draft.appearance_id = "appearance_dragon"
	draft.hp = 1000
	draft.atk = 100
	draft.spd = 50
	draft.add_skill({"name": "斬撃", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	draft.add_party_character("hero")
	draft.record_clear_check_success()

func _summary_of(main: RBMCreatorMain) -> RBMCreatorStep7Summary:
	for v in main._step_views:
		if v is RBMCreatorStep7Summary:
			return v
	return null

## 本物の Steam・サーバーには触れない公開の部品を入れる（test_rbm_creator_online_publish_ui.gd と同じ）。
func _install_fake_publisher(main: RBMCreatorMain, api: RBMFakeBossApiAdapter) -> RBMFakeSteamAdapter:
	var fake := RBMFakeSteamAdapter.new()
	fake.configure_available()
	fake.configure_logged_on(true, 76561198000000001, "Tester")
	var auth := RBMSteamAuth.new()
	auth.set_adapter_for_testing(fake)
	add_child_autoqfree(auth)
	auth.initialize()
	add_child_autoqfree(api)
	var publisher := RBMBossPublisher.new()
	add_child_autoqfree(publisher)
	publisher.set_steam_auth_for_testing(auth)
	publisher.set_api_adapter_for_testing(api)
	_summary_of(main).set_boss_publisher_for_testing(publisher)
	return fake

func _answer_ticket(steam: RBMFakeSteamAdapter) -> void:
	steam.fire_ticket_response(steam.last_issued_handle(), RBMFakeSteamAdapter.RESULT_OK, 3, PackedByteArray([1, 2, 3]))

func _fx_in(node: Node) -> RBMPublishTransferFx:
	for c in node.get_children():
		if c is RBMPublishTransferFx and not c.is_queued_for_deletion():
			return c
	return null

## 演出が閉じて解放されるまで待つ（解放される物を lambda に直接持たせると GUT がエラーに数えるので、弱い参照で持つ）。
func _wait_fx_gone(fx: Node) -> bool:
	var ref: WeakRef = weakref(fx)
	return await wait_until(func(): return ref.get_ref() == null, 6.0)

func _wait_fx(fx: Node, ready: Callable) -> bool:
	var ref: WeakRef = weakref(fx)
	return await wait_until(func(): return ref.get_ref() != null and bool(ready.call(ref.get_ref())), 6.0)

# ---------------------------------------------------------------------------
# 1 「使うターン」のマス
# ---------------------------------------------------------------------------

func test_turn_cell_keeps_its_mark_and_digits_when_pressed_again() -> void:
	_open_view()
	var spin := SpinBox.new()
	spin.name = "TurnSpin"
	spin.min_value = 1
	spin.max_value = 99
	spin.value = 3
	add_child_autoqfree(spin)
	var grid := RBMDesktopControls.TurnGrid.new(spin, 11)
	grid.position = Vector2(20, 20)
	_view.add_child(grid)
	await _frames(3)
	var cell := grid.find_child("TurnSpinCell_5", true, false) as Button
	for i in range(3):
		await _click(cell.get_global_rect().get_center())
		assert_eq(int(spin.value), 5, "%d回目: 5ターンが選ばれている" % (i + 1))
		assert_true(cell.button_pressed, "%d回目: 選んだマスに印が残る" % (i + 1))
		assert_eq(cell.get_theme_font("font"), RBMDesktop.dot_font(), "%d回目: 数字の字体は変わらない" % (i + 1))
	spin.value = 7
	await _frames(2)
	assert_false(cell.button_pressed, "数字の欄で変えたら前の印は消える")
	assert_eq(cell.get_theme_font("font"), RBMDesktop.dot_font())
	assert_true((grid.find_child("TurnSpinCell_7", true, false) as Button).button_pressed)

# ---------------------------------------------------------------------------
# 2 言語を変えた時のホームの上の帯
# ---------------------------------------------------------------------------

func test_home_bar_lays_out_its_menu_again_when_the_language_changes() -> void:
	RBMLocale.set_locale("ja")
	var root := await _open_home()
	for locale in ["en", "ja", "en"]:
		RBMLocale.set_locale(locale)
		await _frames(2)
		var right := 0.0
		var seen := 0
		for b in root._home_bar._menu:
			if not b.visible:
				continue
			seen += 1
			assert_eq(b.size.x, (RBMDesktop.text_width(b.text) + 6.0) * RBMDesktop.K, "%s: 「%s」の幅が今の字に合う" % [locale, b.text])
			assert_gte(b.position.x, right, "%s: 「%s」が左の字に重ならない" % [locale, b.text])
			right = b.position.x + b.size.x
		assert_gt(seen, 0)

# ---------------------------------------------------------------------------
# 3 公開の演出の間のキー
# ---------------------------------------------------------------------------

func test_keys_do_not_reach_the_screen_behind_while_publishing() -> void:
	var main := await _open_creator()
	var api := RBMFakeBossApiAdapter.new()
	api.configure_publish_response({"ok": true, "boss_id": "11111111-2222-3333-4444-555555555555", "revision": 1})
	var steam := _install_fake_publisher(main, api)
	_make_cleared(main)
	main.go_to_step(main.step_count())
	await _frames(2)
	var button := main.find_child("PublishOnlineButton", true, false) as Button
	button.grab_focus()
	await _key(KEY_ENTER)
	var fx := _fx_in(main)
	assert_not_null(fx, "演出が出ている")
	# 送っている間: Esc で前の STEP に戻らない・Tab で後ろのボタンへ動かない
	await _key(KEY_ESCAPE)
	await _key(KEY_TAB)
	await _key(KEY_ENTER)
	assert_eq(main.current_step, main.step_count(), "送っている間に画面が変わらない")
	assert_true(main._steps_root.visible)
	_answer_ticket(steam)
	assert_true(await _wait_fx(fx, func(f): return f._done_frame >= 0), "公開しました！まで進む")
	for i in range(3):
		await _key(KEY_ENTER)
		await _key(KEY_SPACE)
	assert_eq(steam.last_issued_handle(), 1, "公開の後の Enter で、もう一度サーバーに頼まない")
	assert_true(main.draft.is_online_published(), "公開したまま")
	assert_true(await _wait_fx_gone(fx), "演出は自分で閉じる")
	await _frames(2)
	assert_eq(main.current_step, main.step_count())
	var owner := _view.gui_get_focus_owner()
	assert_not_null(owner, "閉じた後もキーで動かせる（フォーカスがある）")
	assert_ne(owner, button, "「公開を取り下げる」には合わせない")

func test_publish_failure_window_holds_the_keyboard_until_it_is_closed() -> void:
	var main := await _open_creator()
	var api := RBMFakeBossApiAdapter.new()
	api.configure_publish_response({"ok": false, "error_kind": "network_error", "message": "offline"})
	var steam := _install_fake_publisher(main, api)
	_make_cleared(main)
	main.go_to_step(main.step_count())
	await _frames(2)
	var button := main.find_child("PublishOnlineButton", true, false) as Button
	for closing in ["enter", "esc", "esc_after_click"]:
		button.grab_focus()
		await _key(KEY_ENTER)
		_answer_ticket(steam)
		var fx := _fx_in(main)
		assert_not_null(fx, closing)
		assert_true(await _wait_fx(fx, func(f): return f._close_button != null), "%s: 失敗の窓が出る" % closing)
		await _frames(2)
		var close := fx._close_button
		assert_eq(_view.gui_get_focus_owner(), close, "%s: 「閉じる」に合う" % closing)
		for code in [KEY_TAB, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			await _key(code)
			assert_eq(_view.gui_get_focus_owner(), close, "%s: 後ろのボタンへ動かない" % closing)
		if closing == "enter":
			await _key(KEY_ENTER)
		else:
			if closing == "esc_after_click":
				await _click(Vector2(30, 400))  # 窓の外（暗い所）を押しても閉じられる
			await _key(KEY_ESCAPE)
		assert_true(await _wait_fx_gone(fx), "%s: 閉じる" % closing)
		await _frames(2)
		assert_eq(main.current_step, main.step_count(), "%s: 画面は最終確認のまま" % closing)
		assert_eq(_view.gui_get_focus_owner(), button, "%s: 押したボタンに戻る" % closing)

# ---------------------------------------------------------------------------
# 4 保存した後の画面
# ---------------------------------------------------------------------------

func _open_saved(main: RBMCreatorMain) -> RBMCreatorSaveView:
	main._show_only(main._save_view)
	main._save_view.open()
	main._save_view._on_save_new_pressed()
	if main._save_view._same_name_panel.visible:
		main._save_view._on_same_name_confirmed()
	await _frames(2)
	assert_true(main._save_view._success_panel.visible, "保存できた")
	return main._save_view

func test_saving_a_published_boss_whose_clear_check_is_gone_is_not_called_finished() -> void:
	var main := await _open_creator()
	_install_fake_publisher(main, RBMFakeBossApiAdapter.new())
	_make_cleared(main)
	main.draft.set_online_boss_id("11111111-2222-3333-4444-555555555555")
	main.draft.set_online_published(true)
	var save := await _open_saved(main)
	assert_eq(save._success_title.text, "完成！", "公開中でクリアチェック済みなら完成")
	main.draft.hp += 100  # 中身を変えた = クリアチェックはやり直し
	main._save_view.open()
	main._save_view._on_overwrite_pressed()
	await _frames(2)
	assert_eq(save._success_title.text, "保存しました", "クリアチェックがまだなら「完成！」と言わない")
	assert_eq((save.find_child("ClearCheckStatus", true, false) as Label).text, "まだです")

func test_test_battle_from_the_save_screen_says_why_it_cannot_start() -> void:
	var main := await _open_creator()
	_install_fake_publisher(main, RBMFakeBossApiAdapter.new())
	var save := await _open_saved(main)  # 攻略パーティが空の下書き
	assert_true(save._test_battle_button.visible)
	save._test_battle_button.pressed.emit()
	await _frames(2)
	assert_true(save.visible, "戦闘は始まらない")
	assert_true(save._test_battle_note.visible)
	assert_eq(save._test_battle_note.text, "テストバトルを開始できません（設定を確認してください）")
	save = await _open_saved(main)
	assert_eq(save._test_battle_note.text, "自分で戦って確かめる（記録は残りません）", "保存し直したら元の説明")

func test_edit_note_names_the_real_number_of_steps() -> void:
	for pair in [["simple", 5], ["advanced", 6]]:
		var main := await _open_creator(pair[0])
		assert_eq(main.step_count(), pair[1])
		_install_fake_publisher(main, RBMFakeBossApiAdapter.new())
		var save := await _open_saved(main)
		assert_true(save._edit_note.visible)
		assert_eq(save._edit_note.text, "作った内容をもう一度直す（STEP1〜%dへ）" % pair[1], pair[0])

func test_copying_the_public_id_answers() -> void:
	var main := await _open_creator()
	_install_fake_publisher(main, RBMFakeBossApiAdapter.new())
	_make_cleared(main)
	main.draft.set_online_boss_id("11111111-2222-3333-4444-555555555555")
	main.draft.set_online_published(true)
	var save := await _open_saved(main)
	var copied: Array[String] = []
	save.copy_text = func(text: String) -> void: copied.append(text)
	var copy := save.find_child("CopyPublicIdButton", true, false) as Button
	assert_eq(copy.text, "写す")
	copy.pressed.emit()
	assert_eq(copied, [RBMPublicBossId.from_boss_id("11111111-2222-3333-4444-555555555555")] as Array[String])
	assert_eq(copy.text, "写しました", "押したら写せたことが分かる")
	assert_true(await wait_until(func(): return copy.text == "写す", 5.0), "少しすると元の字に戻る")

func test_publish_failure_on_the_save_screen_keeps_the_failure_window_focused() -> void:
	var main := await _open_creator()
	var api := RBMFakeBossApiAdapter.new()
	api.configure_publish_response({"ok": false, "error_kind": "network_error", "message": "offline"})
	var steam := _install_fake_publisher(main, api)
	_make_cleared(main)
	var save := await _open_saved(main)
	assert_true(save._publish_button.visible)
	assert_false(save._publish_button.disabled)
	save._publish_button.grab_focus()
	await _key(KEY_ENTER)
	_answer_ticket(steam)
	await _frames(3)
	var fx := _fx_in(save)
	assert_not_null(fx)
	assert_false(save._publish_button.has_focus(), "理由の窓が出ている間に、後ろのボタンへ戻さない")
	assert_true(await _wait_fx(fx, func(f): return f._close_button != null))
	await _frames(2)
	await _key(KEY_ENTER)
	assert_true(await _wait_fx_gone(fx), "Enter で閉じる")
	await _frames(2)
	assert_eq(steam.last_issued_handle(), 1, "閉じる Enter で、もう一度公開しない")
	assert_true(save._publish_button.has_focus(), "閉じたら「オンラインに公開する」に戻る")

# ---------------------------------------------------------------------------
# 5 最終確認の公開の状態
# ---------------------------------------------------------------------------

func _status_text(main: RBMCreatorMain) -> String:
	return (main.find_child("OnlinePublishStatusLabel", true, false) as Label).text

func test_online_status_does_not_carry_over_to_the_next_boss() -> void:
	var main := await _open_creator()
	var api := RBMFakeBossApiAdapter.new()
	api.configure_get_response({"ok": true, "boss": {"id": "11111111-2222-3333-4444-555555555555"}})
	_install_fake_publisher(main, api)
	_make_cleared(main, "公開したボス")
	main.draft.set_online_boss_id("11111111-2222-3333-4444-555555555555")
	main.draft.set_online_published(true)
	var saved := main.press_save_as_new()
	assert_true(main.start_loaded(str(saved.get("stage_id", ""))).get("ok", false))
	await _frames(3)
	assert_eq(_status_text(main), "オンライン公開中")
	assert_eq(api.get_calls.size(), 1)
	# 続けて新しいボスを作る: 前のボスの「公開中」を出さない
	main.start_new()
	_make_cleared(main, "新しいボス")
	main.go_to_step(main.step_count())
	await _frames(2)
	assert_eq(_status_text(main), "オンライン未公開", "前のボスの状態が残らない")
	# もう一度開いた時は、もう一度サーバーに確かめる（向こうで取り下げられていることがある）
	api.configure_get_response({"ok": false, "http_status": 404, "error_kind": "not_found"})
	main.start_loaded(str(saved.get("stage_id", "")))
	await _frames(3)
	assert_eq(api.get_calls.size(), 2, "開くたびに確かめる")
	assert_false(main.draft.is_online_published())
	assert_eq(_status_text(main), "オンライン未公開")

func test_a_late_server_check_does_not_undo_a_publish_or_touch_another_boss() -> void:
	var main := await _open_creator()
	var api := RBMFakeBossApiAdapter.new()
	api.configure_get_response({"ok": false, "http_status": 404, "error_kind": "not_found"})
	api.configure_publish_response({"ok": true, "boss_id": "11111111-2222-3333-4444-555555555555", "revision": 2})
	var steam := _install_fake_publisher(main, api)
	_make_cleared(main, "取り下げたボス")
	main.draft.set_online_boss_id("11111111-2222-3333-4444-555555555555")
	var saved := main.press_save_as_new()
	# 開いた時の確認（404 = 未公開）の返事が遅れている間に、公開が先に済む
	api.get_delay_frames = 40
	main.start_loaded(str(saved.get("stage_id", "")))
	var publish_button := main.find_child("PublishOnlineButton", true, false) as Button
	publish_button.pressed.emit()
	await _frames(1)
	_answer_ticket(steam)
	await _frames(3)
	assert_true(main.draft.is_online_published(), "公開できた")
	await _frames(60)
	assert_true(main.draft.is_online_published(), "遅れて届いた古い返事で、未公開に戻さない")
	assert_eq(_status_text(main), "オンライン公開に成功しました。")
	# 別のボスを開いた後に届いた返事も、開いているボスに書かない
	api.configure_get_response({"ok": true, "boss": {"id": "11111111-2222-3333-4444-555555555555"}})
	main.start_loaded(str(saved.get("stage_id", "")))
	await _frames(2)
	main.start_new()
	_make_cleared(main, "新しいボス")
	main.go_to_step(main.step_count())
	await _frames(60)
	assert_false(main.draft.is_online_published(), "前のボスの返事を、新しいボスに書かない")
	assert_eq(_status_text(main), "オンライン未公開")

# ---------------------------------------------------------------------------
# 6 出る時の後片付け・確かめる窓・つづき
# ---------------------------------------------------------------------------

func test_leaving_for_home_releases_the_prepared_battle_materials() -> void:
	var main := await _open_creator()
	for sig in [main.exited, main.exited_to_saved_list, main.exited_to_home]:
		assert_true((sig as Signal).is_connected(main._test_battle_view.release_presentations), "%s で手放す" % (sig as Signal).get_name())

func test_quit_window_keeps_the_keyboard_inside() -> void:
	var root := await _open_home()
	root._title_boot_launcher.visible = false
	root._quit_button.pressed.emit()
	await _frames(2)
	var dialog := root._quit_dialog
	assert_true(dialog.visible)
	var inside := [dialog.get_ok_button(), dialog.get_cancel_button()]
	assert_eq(_view.gui_get_focus_owner(), dialog.get_cancel_button(), "最初は「やめる」")
	for code in [KEY_TAB, KEY_TAB, KEY_LEFT, KEY_LEFT, KEY_RIGHT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		await _key(code)
		assert_true(inside.has(_view.gui_get_focus_owner()), "窓の中のボタンの間だけを動く")
	dialog.get_cancel_button().grab_focus()
	await _key(KEY_RIGHT)
	assert_eq(_view.gui_get_focus_owner(), dialog.get_ok_button(), "右で「終了する」")
	await _key(KEY_ESCAPE)
	assert_false(dialog.visible, "Esc は「やめる」")

func test_continue_is_ignored_while_a_window_is_opening() -> void:
	var root := await _open_home()
	var main := root.creator_entry.main
	_make_cleared(main, "つづきのボス")
	var stage_id := str(main.press_save_as_new().get("stage_id", ""))
	assert_false(stage_id.is_empty())
	root._challenge_monitor._state = RBMHomeMonitorPanel._State.BOOTING
	root._on_home_continue_pressed(stage_id)
	assert_false(root.creator_entry.visible, "挑戦の窓が開いている途中の「つづき」は無視する")
	root._challenge_monitor._state = RBMHomeMonitorPanel._State.IDLE
	root._on_home_continue_pressed(stage_id)
	assert_true(root.creator_entry.visible, "何も開いていない時は開く")
	await _frames(2)

# ---------------------------------------------------------------------------
# 7 長い名前
# ---------------------------------------------------------------------------

func test_long_names_do_not_push_the_date_out_of_the_create_card() -> void:
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		_open_view()
		var top := RBMCreatorTopChoice.new()
		_view.add_child(top)
		await _frames(2)
		for boss_name in ["竜", "あいうえおかきくけこさしすせそたちつてと", "WWWWWWWWWWWWWWWWWWWW"]:
			top.set_counts({"total": 12, "recent": [], "last_name": boss_name, "last_unix_time": 1766480000})
			await _frames(1)
			var l := top._last_label
			var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			assert_lte(w, l.size.x, "%s %s: 1行に収まる（%s）" % [locale, boss_name, l.text])
			assert_string_ends_with(l.text, "12/23", "%s %s: 日付が見える" % [locale, boss_name])
