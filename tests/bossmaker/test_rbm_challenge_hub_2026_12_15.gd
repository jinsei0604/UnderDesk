extends GutTest

## 2026-12-15 の挑戦トップ（ユーザーが「案Bを開いた画面にして案Dも取り入れる」形を承認）。
## 上のページ = SIMPLE／HARDCORE、下のページ = 項目＋上位3体。切り替えは帯のボタンだけ（普通のスクロールはできない）。
## 最初の項目は人気（3体に満たなければ新着）。ボスを押すとそのボスを選んだ状態で一覧を開く。体験版は SIMPLE を1枚だけ。

func before_each() -> void:
	RBMLocale.set_locale("ja")
	RBMEdition.set_demo_for_testing(false)

func after_each() -> void:
	RBMEdition.set_demo_for_testing(false)
	RBMLocale.set_locale("ja")
	RBMSteamConfig.set_local_dev_app_id_path_for_testing("")

func _row(id: String, boss_name: String, mode: String = "simple", challengers: int = 10, clearers: int = 3) -> Dictionary:
	return {"id": id, "boss_name": boss_name, "author_name": "作者" + id, "creator_mode": mode, "appearance_id": "appearance_slime",
		"unique_challengers": challengers, "unique_clearers": clearers, "published_at": "2026-12-01T00:00:00+00:00"}

func _rows(prefix: String, count: int) -> Array:
	var out := []
	for i in count:
		out.append(_row("%s%d" % [prefix, i + 1], "%sのボス%d" % [prefix, i + 1]))
	return out

## 偽の取得係（その場で答える）。calls に呼ばれた項目を残す。
func _hub(responses: Dictionary, calls: Array) -> RBMChallengeHubView:
	var hub := RBMChallengeHubView.new()
	hub.size = Vector2(1280, 720)
	hub.set_preview_fetcher(func(category: String) -> Dictionary:
		calls.append(category)
		return (responses.get(category, {"ok": true, "bosses": []}) as Dictionary).duplicate(true))
	add_child_autofree(hub)
	await get_tree().process_frame
	return hub

func _hub_item(hub: RBMChallengeHubView, category: String) -> Control:
	var names := {"featured": "FeaturedCategoryButton", "new": "NewCategoryButton", "popular": "PopularCategoryButton",
		"unchallenged": "UnchallengedCategoryButton", "high_difficulty": "HighDifficultyCategoryButton"}
	return _child(hub, names[category])

func _child(root: Node, node_name: String) -> Control:
	return root.find_child(node_name, true, false) as Control

func _strip_y(hub: RBMChallengeHubView) -> float:
	return (hub.find_child("HubPageStrip", true, false) as Control).position.y

func _wait_page(hub: RBMChallengeHubView) -> void:
	for i in 60:
		if not hub.is_page_moving():
			return
		await get_tree().process_frame

# ---------------------------------------------------------------------------
# ページの切り替え

func test_the_page_changes_only_with_the_bar_and_slides() -> void:
	var hub := await _hub({}, [])
	var bar := _child(hub, "PageBarButton") as Button
	assert_false(hub.is_lower_page())
	assert_eq(_strip_y(hub), 0.0)
	assert_true(hub.find_children("*", "ScrollContainer", true, false).is_empty(), "no scroll container anywhere")
	# ホイールでは動かない（ユーザーの指定: 普通のスクロールはできない）
	for button in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = button
		wheel.pressed = true
		wheel.position = Vector2(640, 360)
		wheel.global_position = wheel.position
		get_viewport().push_input(wheel)
		await get_tree().process_frame
	assert_false(hub.is_lower_page(), "the wheel does not change the page")
	assert_eq(_strip_y(hub), 0.0, "the wheel does not move the page")
	# 帯を押すと 0.3 秒で下のページへ（途中の位置を通る）
	bar.pressed.emit()
	assert_true(hub.is_lower_page())
	assert_true(hub.is_page_moving(), "the change animates")
	await get_tree().process_frame
	await get_tree().process_frame
	var mid := _strip_y(hub)
	assert_lt(mid, 0.0)
	assert_gt(mid, -RBMChallengeHubView.BAR_Y, "passes through the middle")
	await _wait_page(hub)
	assert_false(hub.is_page_moving())
	assert_eq(_strip_y(hub), -RBMChallengeHubView.BAR_Y)
	assert_almost_eq(bar.global_position.y, RBMChallengeHubView.PAGER_RECT.position.y, 0.5, "the bar is now at the top of the lower page")
	assert_eq(bar.text, "SIMPLE／HARDCORE に戻る")
	# もう一度押すと上のページへ
	bar.pressed.emit()
	await _wait_page(hub)
	assert_false(hub.is_lower_page())
	assert_eq(_strip_y(hub), 0.0)
	assert_eq(bar.text, "人気のボス")
	assert_eq(RBMChallengeHubView.PAGE_SECONDS, 0.3)

func test_the_header_stays_put_while_the_page_changes() -> void:
	var hub := await _hub({}, [])
	var header := ["BackToRootButton", "HubTitleLabel", "SearchBossField", "RandomChallengeButton"]
	var before := {}
	for key in header:
		before[key] = _child(hub, key).global_position
	hub.show_lower_page(false)
	for key in header:
		assert_eq(_child(hub, key).global_position, before[key], key + " does not move")
	# ページの窓は見出しの線の下から始まる（下のページの中身が見出しに重ならない）
	var pager := _child(hub, "HubPager")
	assert_true(pager.clip_contents)
	assert_gte(pager.global_position.y, 76.0)

func test_only_the_shown_page_can_be_focused_or_clicked() -> void:
	var hub := await _hub({}, [])
	var upper := _child(hub, "HubUpperPage")
	var lower := _child(hub, "HubLowerPage")
	var simple := _child(hub, "SimpleCategoryButton")
	var popular := _child(hub, "PopularCategoryButton")
	assert_eq(simple.get_focus_mode_with_override(), Control.FOCUS_ALL)
	assert_eq(popular.get_focus_mode_with_override(), Control.FOCUS_NONE, "the lower page cannot take focus from the upper page")
	assert_eq(lower.mouse_behavior_recursive, Control.MOUSE_BEHAVIOR_DISABLED)
	assert_eq(upper.mouse_behavior_recursive, Control.MOUSE_BEHAVIOR_INHERITED)
	hub.show_lower_page(false)
	assert_eq(simple.get_focus_mode_with_override(), Control.FOCUS_NONE)
	assert_eq(popular.get_focus_mode_with_override(), Control.FOCUS_ALL)
	assert_eq(upper.mouse_behavior_recursive, Control.MOUSE_BEHAVIOR_DISABLED)
	assert_eq(lower.mouse_behavior_recursive, Control.MOUSE_BEHAVIOR_INHERITED)
	# 帯と見出しの段は、どちらのページでも押せる
	for key in ["PageBarButton", "BackToRootButton", "RandomChallengeButton", "SearchBossField"]:
		assert_ne(_child(hub, key).get_focus_mode_with_override(), Control.FOCUS_NONE, key)
	# 動いている間は、どちらのページも押せない
	hub.show_upper_page()
	assert_eq(upper.mouse_behavior_recursive, Control.MOUSE_BEHAVIOR_DISABLED)
	assert_eq(lower.mouse_behavior_recursive, Control.MOUSE_BEHAVIOR_DISABLED)
	await _wait_page(hub)
	assert_eq(upper.mouse_behavior_recursive, Control.MOUSE_BEHAVIOR_INHERITED)

func test_down_from_the_bar_goes_to_the_chosen_item_on_the_lower_page() -> void:
	var hub := await _hub({}, [])
	var bar := _child(hub, "PageBarButton") as Button
	assert_eq(bar.focus_neighbor_bottom, NodePath(), "on the upper page the bar has nothing below it")
	hub.show_lower_page(false)
	var first := hub.selected_category()
	assert_eq(bar.get_node(bar.focus_neighbor_bottom), _hub_item(hub, first))
	(_child(hub, "HighDifficultyCategoryButton") as Button).pressed.emit()
	await wait_process_frames(2)
	assert_eq(hub.selected_category(), RBMChallengeHubView.CATEGORY_HIGH_DIFFICULTY)
	assert_eq(bar.get_node(bar.focus_neighbor_bottom), _child(hub, "HighDifficultyCategoryButton"), "follows the chosen item")
	hub.show_upper_page(false)
	assert_eq(bar.focus_neighbor_bottom, NodePath())

# ---------------------------------------------------------------------------
# 下のページの中身

func test_popular_comes_first_with_ranks() -> void:
	var calls := []
	var hub := await _hub({"popular": {"ok": true, "bosses": _rows("p", 5)}}, calls)
	hub.refresh_preview()
	assert_eq(calls, ["popular"])
	assert_eq(hub.selected_category(), RBMChallengeHubView.CATEGORY_POPULAR)
	assert_eq(hub.preview_boss_ids(), ["p1", "p2", "p3"], "only the top 3")
	var card := _child(hub, "PreviewBossCard1")
	assert_eq((card.find_child("RankBadge", true, false) as Label).text, "1")
	assert_eq((card.find_child("NameLabel", true, false) as Label).text, "pのボス1")
	assert_eq((card.find_child("AuthorLabel", true, false) as Label).text, "by 作者p1")
	assert_eq((card.find_child("ChallengersValue", true, false) as Label).text, "10人")
	assert_eq((card.find_child("ClearRateValue", true, false) as Label).text, "30.0%")
	assert_eq((card.find_child("ModeTag", true, false) as Label).text, "SIMPLE")
	assert_true(_child(hub, "OpenListButton").visible)
	assert_eq((_child(hub, "PageBarButton") as Button).text, "人気のボス")

func test_new_is_used_when_popular_has_fewer_than_three() -> void:
	var calls := []
	var hub := await _hub({"popular": {"ok": true, "bosses": _rows("p", 2)}, "new": {"ok": true, "bosses": _rows("n", 4)}}, calls)
	hub.refresh_preview()
	assert_eq(calls, ["popular", "new"])
	assert_eq(hub.selected_category(), RBMChallengeHubView.CATEGORY_NEW)
	assert_eq(hub.preview_boss_ids(), ["n1", "n2", "n3"])
	assert_eq((_child(hub, "PageBarButton") as Button).text, "新着のボス")
	assert_null(_child(hub, "PreviewBossCard1").find_child("RankBadge", true, false), "no rank for new bosses")
	assert_not_null(_child(hub, "PreviewBossCard1").find_child("DateLabel", true, false), "new bosses show the day they were published")
	# 自分で人気を選んだ時は、2体でもそのまま見せる（新着へは戻さない）
	hub.show_lower_page(false)
	(_child(hub, "PopularCategoryButton") as Button).pressed.emit()
	assert_eq(hub.selected_category(), RBMChallengeHubView.CATEGORY_POPULAR)
	assert_eq(hub.preview_boss_ids(), ["p1", "p2"])

func test_items_switch_the_right_side_and_results_are_remembered() -> void:
	var calls := []
	var hub := await _hub({"popular": {"ok": true, "bosses": _rows("p", 3)}, "high_difficulty": {"ok": true, "bosses": _rows("h", 3)}}, calls)
	hub.refresh_preview()
	hub.show_lower_page(false)
	(_child(hub, "HighDifficultyCategoryButton") as Button).pressed.emit()
	assert_eq(hub.preview_boss_ids(), ["h1", "h2", "h3"])
	assert_true((_child(hub, "HighDifficultyCategoryButton").find_child("SelectedBar", true, false) as CanvasItem).visible)
	assert_false((_child(hub, "PopularCategoryButton").find_child("SelectedBar", true, false) as CanvasItem).visible)
	(_child(hub, "PopularCategoryButton") as Button).pressed.emit()
	hub.refresh_preview()
	assert_eq(calls, ["popular", "high_difficulty"], "a category read within a minute is not read again")
	hub.forget_preview()
	hub.refresh_preview()
	assert_eq(calls, ["popular", "high_difficulty", "popular"], "after a challenge starts the hub reads again")

func test_switching_items_reuses_the_cards_and_swaps_every_part() -> void:
	var popular := [_row("p1", "人気1", "advanced", 50, 5), _row("p2", "人気2"), _row("p3", "人気3")]
	popular[0]["appearance_id"] = "appearance_dragon"
	var newest := [_row("n1", "新着1"), _row("n2", "新着2", "advanced")]
	var hub := await _hub({"popular": {"ok": true, "bosses": popular}, "new": {"ok": true, "bosses": newest}, "high_difficulty": {"ok": true, "bosses": []}}, [])
	hub.refresh_preview()
	hub.show_lower_page(false)
	var card1 := _child(hub, "PreviewBossCard1") as Button
	var sprite1 := card1.get_node("Picture/Sprite") as TextureRect
	assert_eq((card1.get_node("NameLabel") as Label).text, "人気1")
	assert_eq((card1.get_node("ModeTag") as Label).text, "HARDCORE")
	assert_eq((card1.get_node("ChallengersValue") as Label).text, "50人")
	assert_eq((card1.get_node("ChallengersValue") as Label).get_theme_font_size("font_size"), 22, "popular puts weight on challengers")
	assert_eq(sprite1.texture, RBMChallengeListStyle.fitted_sprite("dragon", RBMChallengeHubView.PREVIEW_SPRITE_FIT))
	(_child(hub, "NewCategoryButton") as Button).pressed.emit()
	assert_same(_child(hub, "PreviewBossCard1"), card1, "the same card is used again")
	assert_eq((card1.get_node("NameLabel") as Label).text, "新着1")
	assert_eq((card1.get_node("AuthorLabel") as Label).text, "by 作者n1")
	assert_eq((card1.get_node("ModeTag") as Label).text, "SIMPLE")
	assert_eq((card1.get_node("ChallengersValue") as Label).get_theme_font_size("font_size"), 20)
	assert_eq(sprite1.texture, RBMChallengeListStyle.fitted_sprite("slime", RBMChallengeHubView.PREVIEW_SPRITE_FIT), "the picture follows the boss")
	assert_null(card1.get_node_or_null("RankBadge"))
	assert_not_null(card1.get_node_or_null("DateLabel"))
	assert_false(_child(hub, "PreviewBossCard3").visible, "only as many cards as bosses")
	assert_eq(hub.preview_boss_ids(), ["n1", "n2"])
	watch_signals(hub)
	(_child(hub, "PreviewBossCard2") as Button).pressed.emit()
	assert_signal_emitted_with_parameters(hub, "list_requested", ["new", "n2"])
	(_child(hub, "HighDifficultyCategoryButton") as Button).pressed.emit()
	for key in ["PreviewBossCard1", "PreviewBossCard2", "PreviewBossCard3"]:
		assert_false(_child(hub, key).visible, "no cards behind the empty message")
	(_child(hub, "PopularCategoryButton") as Button).pressed.emit()
	assert_true(card1.visible)
	assert_eq((card1.get_node("RankBadge") as Label).text, "1")
	assert_null(card1.get_node_or_null("DateLabel"))
	assert_eq((card1.get_node("NameLabel") as Label).text, "人気1")

func test_empty_and_failed_states_stay_inside_the_lower_page() -> void:
	var calls := []
	var hub := await _hub({"popular": {"ok": true, "bosses": []}, "new": {"ok": true, "bosses": []}, "unchallenged": {"ok": true, "bosses": []}, "high_difficulty": {"ok": false}}, calls)
	watch_signals(hub)
	hub.refresh_preview()
	assert_eq(hub.selected_category(), RBMChallengeHubView.CATEGORY_NEW)
	assert_eq((_child(hub, "PreviewMessageLabel") as Label).text, "まだボスがいません")
	assert_false(_child(hub, "OpenListButton").visible)
	hub.show_lower_page(false)
	(_child(hub, "PreviewCreateButton") as Button).pressed.emit()
	assert_signal_emitted(hub, "create_requested")
	(_child(hub, "UnchallengedCategoryButton") as Button).pressed.emit()
	assert_eq((_child(hub, "PreviewMessageLabel") as Label).text, "未挑戦のボスはありません")
	(_child(hub, "HighDifficultyCategoryButton") as Button).pressed.emit()
	assert_eq((_child(hub, "PreviewMessageLabel") as Label).text, "一覧を取得できませんでした")
	var before := calls.size()
	(_child(hub, "PreviewRetryButton") as Button).pressed.emit()
	assert_eq(calls.size(), before + 1, "try again reads again")
	# 上のページはいつでも使える
	assert_not_null(_child(hub, "SimpleCategoryButton"))

func test_an_old_answer_is_dropped_when_another_item_was_chosen() -> void:
	var gate := []
	var hub := RBMChallengeHubView.new()
	hub.set_preview_fetcher(func(category: String) -> Dictionary:
		if category == "popular":
			await get_tree().process_frame
			await get_tree().process_frame
		gate.append(category)
		return {"ok": true, "bosses": _rows(category.substr(0, 1), 3)})
	add_child_autofree(hub)
	hub.refresh_preview()
	assert_not_null(_child(hub, "PreviewSkeleton1"), "loading shows card shapes")
	hub.show_lower_page(false)
	(_child(hub, "NewCategoryButton") as Button).pressed.emit()
	for i in 4:
		await get_tree().process_frame
	assert_eq(hub.selected_category(), RBMChallengeHubView.CATEGORY_NEW)
	assert_eq(hub.preview_boss_ids(), ["n1", "n2", "n3"], "the late popular answer is not shown")

## 2026-12-16: 届いた時に挑戦トップが隠れていれば（一覧へ進んだ・戦闘を始めた）カードを作らない。戦闘の登場の途中に
## 裏でカード3枚を作って約70〜90msの停止になっていた。もう一度出た時に取り直して出す。
func test_an_answer_that_arrives_while_hidden_builds_nothing_until_shown_again() -> void:
	var calls := []
	var hub := RBMChallengeHubView.new()
	hub.set_preview_fetcher(func(category: String) -> Dictionary:
		calls.append(category)
		await get_tree().process_frame
		await get_tree().process_frame
		return {"ok": true, "bosses": _rows("p", 3)})
	add_child_autofree(hub)
	hub.refresh_preview()
	hub.visible = false # 一覧へ進んだ・戦闘を始めた
	for i in 4:
		await get_tree().process_frame
	assert_eq(calls.size(), 1)
	assert_null(_child(hub, "PreviewBossCard1"), "no cards are built behind the battle")
	assert_eq(hub.preview_boss_ids(), [], "nothing is shown or remembered")
	hub.visible = true
	hub.refresh_preview() # RBMChallengeEntry._show_hub() と同じ
	for i in 4:
		await get_tree().process_frame
	assert_eq(calls.size(), 2, "the hub asks again when shown")
	assert_eq(hub.preview_boss_ids(), ["p1", "p2", "p3"])
	assert_true((_child(hub, "PreviewBossCard1") as Control).visible)

# ---------------------------------------------------------------------------
# 挑戦画面（RBMChallengeEntry）とのつながり

func _entry(api: RBMFakeBossApiAdapter) -> RBMChallengeEntry:
	var entry := RBMChallengeEntry.new()
	entry.set_online_api_adapter_for_testing(api)
	entry.set_online_recorder_for_testing(_offline_recorder())
	add_child_autofree(entry)
	await get_tree().process_frame
	return entry

## 本物の Steam に触れない記録係（test_rbm_challenge_hub_and_discovery.gd と同じ確立済みの形）。
var _tmp_steam_appid_path := "user://test_steam_dev_appid_hub_2026_12_15.local.txt"

func _offline_recorder() -> RBMOnlineChallengeRecorder:
	RBMSteamConfig.set_local_dev_app_id_path_for_testing(_tmp_steam_appid_path)
	var file := FileAccess.open(_tmp_steam_appid_path, FileAccess.WRITE)
	file.store_string("480")
	file.close()
	var fake := RBMFakeSteamAdapter.new()
	fake.configure_unavailable()
	fake.configure_logged_on(false, 76561198000000001, "Tester")
	var auth := RBMSteamAuth.new()
	auth.set_adapter_for_testing(fake)
	add_child_autoqfree(auth)
	auth.initialize()
	var recorder_api := RBMFakeBossApiAdapter.new()
	add_child_autofree(recorder_api)
	var recorder := RBMOnlineChallengeRecorder.new()
	add_child_autofree(recorder)
	recorder.set_steam_auth_for_testing(auth)
	recorder.set_api_adapter_for_testing(recorder_api)
	return recorder

func _api() -> RBMFakeBossApiAdapter:
	var api := RBMFakeBossApiAdapter.new()
	add_child_autofree(api)
	api.configure_list_popular_response({"ok": true, "bosses": [_row("b1", "一番"), _row("b2", "二番", "advanced"), _row("b3", "三番")]})
	api.configure_list_response({"ok": true, "bosses": _rows("n", 3)})
	return api

## 2026-12-21（ユーザー決定「挑戦画面 案A ゲーム屋の棚」）: 「挑戦」は前の挑戦トップを通らず、棚を「人気」の札で開く。
func test_entering_the_challenge_opens_the_shelf_on_popular_and_keeps_the_chosen_mode() -> void:
	var api := _api()
	var entry := await _entry(api)
	entry.enter_challenge()
	await get_tree().process_frame
	var view := entry._online_list_view
	assert_true(view.visible)
	assert_false(entry._hub_view.visible, "the old hub is never shown")
	assert_eq(view.current_category(), RBMOnlineBossListView.CATEGORY_POPULAR)
	assert_eq(api.list_popular_calls.size(), 1, "one request, not one for a hub and one for a list")
	assert_eq(str(api.list_popular_calls[0].mode), RBMCreatorDraft.CREATOR_MODE_SIMPLE)
	assert_false(view.is_detail_open())
	(view.find_child("OnlineBossRow_b3", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(view.is_detail_open())
	assert_eq(view.selected_boss_id(), "b3", "the pressed cassette is opened")
	# ホームへ戻って入り直すと、箱は閉じて「人気」から。看板は前に選んだ方のまま
	view._on_mode_segment_pressed(RBMCreatorDraft.CREATOR_MODE_ADVANCED)
	await get_tree().process_frame
	view._on_tab_pressed(RBMOnlineBossListView.CATEGORY_NEW)
	await get_tree().process_frame
	entry.enter_challenge()
	await get_tree().process_frame
	assert_eq(view.current_category(), RBMOnlineBossListView.CATEGORY_POPULAR)
	assert_eq(view.current_mode(), RBMCreatorDraft.CREATOR_MODE_ADVANCED)
	assert_false(view.is_detail_open())

## 2026-12-16: 挑戦画面が出た時（visibility_changed の中ではまだ子へ伝わっていない）に、すぐ返った答えも捨てずに出す。
## 隠れている間に届く答えだけを捨てる（test_an_answer_that_arrives_while_hidden_builds_nothing_until_shown_again）。
func test_the_shelf_keeps_its_cassettes_when_the_challenge_screen_is_hidden_and_shown() -> void:
	var api := _api()
	var entry := await _entry(api)
	entry.enter_challenge()
	await get_tree().process_frame
	var view := entry._online_list_view
	var ids := func() -> Array: return view._rows_container.get_children().map(func(card): return card.boss_id)
	assert_eq(ids.call(), ["b1", "b2", "b3"])
	entry.visible = false
	await get_tree().process_frame
	entry.visible = true
	await get_tree().process_frame
	assert_eq(ids.call(), ["b1", "b2", "b3"], "still there when the challenge screen appears again")
	assert_true((view._rows_container.get_child(0) as Control).is_visible_in_tree())
	assert_eq(api.list_popular_calls.size(), 1, "and nothing is asked again")

func test_simple_and_hardcore_still_open_their_mode() -> void:
	var api := _api()
	var entry := await _entry(api)
	entry.enter_challenge()
	(_child(entry._hub_view, "HardcoreCategoryButton") as Button).pressed.emit()
	await get_tree().process_frame
	assert_true(entry._online_list_view.visible)
	assert_eq(entry._online_list_view.current_mode(), RBMCreatorDraft.CREATOR_MODE_ADVANCED)

func test_escape_puts_the_cassette_back_first_and_then_goes_home() -> void:
	var api := _api()
	var entry := await _entry(api)
	watch_signals(entry)
	entry.enter_challenge()
	await get_tree().process_frame
	(entry._online_list_view.find_child("OnlineBossRow_b1", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	get_viewport().push_input(ev)
	await get_tree().process_frame
	assert_true(entry._online_list_view.visible)
	assert_false(entry._online_list_view.is_detail_open(), "Esc on the box goes back to the shelf")
	assert_signal_not_emitted(entry, "exit_requested")
	var ev2 := InputEventAction.new()
	ev2.action = "ui_cancel"
	ev2.pressed = true
	get_viewport().push_input(ev2)
	await get_tree().process_frame
	assert_signal_emitted(entry, "exit_requested", "Esc on the shelf goes home")

func test_the_empty_state_button_asks_for_boss_creation() -> void:
	var api := RBMFakeBossApiAdapter.new()
	add_child_autofree(api)
	var entry := await _entry(api)
	watch_signals(entry)
	entry.enter_challenge()
	await get_tree().process_frame
	var button := entry._online_list_view.find_child("OnlineListCreateButton", true, false) as Button
	assert_true(button.is_visible_in_tree())
	button.pressed.emit()
	assert_signal_emitted(entry, "create_requested")

func test_the_hub_does_not_show_the_defeat_record() -> void:
	var api := _api()
	var entry := await _entry(api)
	entry.enter_challenge()
	for n in ["DefeatRecordTitle", "DefeatRecordSimple", "DefeatRecordHardcore", "DefeatRecordHard"]:
		assert_null(entry._hub_view.find_child(n, true, false), n)

func test_the_trial_shows_one_wide_simple_card_and_english_fits() -> void:
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		for demo in [true, false]:
			RBMEdition.set_demo_for_testing(demo)
			var hub := await _hub({"popular": {"ok": true, "bosses": _rows("p", 3)}}, [])
			hub.refresh_preview()
			var label := "%s demo=%s" % [locale, demo]
			assert_eq(hub.find_child("HardcoreCategoryButton", true, false) == null, demo, label)
			var bar := _child(hub, "PageBarButton") as Button
			var chevron := bar.find_child("Chevron", true, false) as Control
			var font := bar.get_theme_font("font")
			var text_w := font.get_string_size(bar.text, HORIZONTAL_ALIGNMENT_LEFT, -1, bar.get_theme_font_size("font_size")).x
			assert_lt(chevron.position.x + chevron.size.x, (bar.size.x - text_w) * 0.5, "the arrow sits just left of the words " + label)
			assert_gt(chevron.position.x, (bar.size.x - text_w) * 0.5 - 40.0, label)
			hub.show_lower_page(false)
			for key in ["FeaturedCategoryButton", "NewCategoryButton", "PopularCategoryButton", "UnchallengedCategoryButton", "HighDifficultyCategoryButton", "OpenListButton", "RandomChallengeButton"]:
				var b := _child(hub, key) as Button
				var title_w := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
				assert_lte(title_w, b.size.x - 20.0, "%s text fits %s" % [key, label])
