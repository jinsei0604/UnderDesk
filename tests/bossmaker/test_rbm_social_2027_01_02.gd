extends GutTest
## いいね・通報・倒した人の記録・挑戦状の名簿のゲーム側（2027-01-02）: RBMSocialStore（手元の控え）・RBMSocialClient（窓口）・
## 棚と「はこのうら」・戦闘の後のいいね・結果と一緒に送るターン数と名前・アカウントの「のせない」。
## 本物の Steam・Supabase には触れない（偽の Steam・偽のサーバー RBMFakeBossApiAdapter・テスト用の保存先）。
## サーバーの決まり（自分のボス・回数の上限・順位・のせない人）は supabase/functions/social のテストと verify_social_checks.sql。
const Client := preload("res://src/bossmaker/social/rbm_social_client.gd")
const Store := preload("res://src/bossmaker/social/rbm_social_store.gd")
const Board := preload("res://src/bossmaker/social/rbm_record_board.gd")
const ReportCard := preload("res://src/bossmaker/social/rbm_report_card.gd")
const TEST_ROOT := "user://test_rbm_social"
const TEST_DIR := TEST_ROOT + "/stages"
const ACCOUNT := "76561198000000001"
const APPID_PATH := "user://test_steam_dev_appid_social.local.txt"

func before_each() -> void:
	_remove(TEST_ROOT)
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR)

func after_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	RBMSteamConfig.set_local_dev_app_id_path_for_testing("")
	_remove(TEST_ROOT)
	DirAccess.remove_absolute(APPID_PATH)
	await get_tree().process_frame

func _remove(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for d in DirAccess.get_directories_at(path):
		_remove(path.path_join(d))
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)

# --- 組み立て ---------------------------------------------------------------

func _steam_auth(logged_on := true) -> RBMSteamAuth:
	RBMSteamConfig.set_local_dev_app_id_path_for_testing(APPID_PATH)
	var file := FileAccess.open(APPID_PATH, FileAccess.WRITE)
	file.store_string("480")
	file.close()
	var fake := RBMFakeSteamAdapter.new()
	fake.configure_available()
	fake.configure_logged_on(logged_on, int(ACCOUNT), "Tester")
	var auth := RBMSteamAuth.new()
	auth.set_adapter_for_testing(fake)
	add_child_autoqfree(auth)
	auth.initialize()
	auth.state_changed.connect(func(state):
		if state == RBMSteamAuth.AuthState.REQUESTING:
			_answer_ticket.call_deferred(auth))
	return auth

func _answer_ticket(auth: RBMSteamAuth) -> void:
	if is_instance_valid(auth):
		var fake := auth.adapter_for_testing() as RBMFakeSteamAdapter
		fake.fire_ticket_response(fake.last_issued_handle(), RBMFakeSteamAdapter.RESULT_OK, 3, PackedByteArray([1, 2, 3]))

func _api() -> RBMFakeBossApiAdapter:
	var api := RBMFakeBossApiAdapter.new()
	api.tickets_enabled = true
	add_child_autofree(api)
	return api

func _recorder(api: RBMFakeBossApiAdapter, logged_on := true) -> RBMOnlineChallengeRecorder:
	var recorder := RBMOnlineChallengeRecorder.new()
	add_child_autofree(recorder)
	recorder.set_steam_auth_for_testing(_steam_auth(logged_on))
	recorder.set_api_adapter_for_testing(api)
	return recorder

## 窓口だけ（画面なし）。
func _client(api: RBMFakeBossApiAdapter, logged_on := true, store: Store = null) -> Client:
	var recorder := _recorder(api, logged_on)
	var box := store if store != null else Store.new(ACCOUNT)
	var client := Client.new()
	client.recorder_source = func(): return recorder
	client.store_source = func(): return box
	client.profile_source = func(): return {"name": "塩むすび", "avatar": "hero", "show_records": true}
	client.allowed_source = func(): return true
	add_child_autofree(client)
	return client

func _rows(with_likes := true) -> Array:
	var out: Array = []
	for i in 3:
		var row := {"id": "b%d" % (i + 1), "boss_name": "ボス%d" % (i + 1), "author_name": "作者", "appearance_id": "appearance_golem", "creator_mode": "simple", "revision": 1,
			"unique_challengers": 30, "unique_clearers": 3, "published_at": "2027-01-01T09:00:00+00:00"}
		if with_likes:
			row["likes"] = [0, 7, 1250][i]
		out.append(row)
	return out

## 挑戦の画面（棚は人気）。browse = 一覧のサーバー、api = 記録のサーバー。
func _entry(rows: Array, logged_on := true) -> Dictionary:
	var api := _api()
	var browse := _api()
	browse.configure_list_popular_response({"ok": true, "bosses": rows.duplicate(true)})
	browse.configure_list_liked_response({"ok": true, "bosses": rows.slice(1).duplicate(true)})
	browse.configure_get_response({"ok": true, "boss": {"id": "x", "boss_name": "", "author_name": "", "revision": 1, "payload": RBMOnlineBossPayload.build_for_publish(_draft())["payload"]}})
	var entry := RBMChallengeEntry.new()
	entry.set_online_api_adapter_for_testing(browse)
	entry.set_online_recorder_for_testing(_recorder(api, logged_on))
	entry.set_defeat_record_for_testing(RBMDefeatRecord.new(ACCOUNT, RBMFakeSteamCloud.new()))
	entry.size = Vector2(1280, 720)
	add_child_autofree(entry)
	var view: RBMOnlineBossListView = entry._online_list_view
	entry._last_browse_was_online = true
	await view.refresh_with("simple", RBMOnlineBossListView.CATEGORY_POPULAR, "人気")
	await wait_process_frames(2)
	return {"entry": entry, "view": view, "api": api, "browse": browse}

func _draft() -> RBMCreatorDraft:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = "ボス"
	draft.hp = 1
	draft.atk = 1
	draft.spd = 1
	draft.add_party_character("hero")
	draft.add_skill({"name": "打つ", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	draft.record_clear_check_success()
	return draft

func _open(view: RBMOnlineBossListView, boss_id: String) -> void:
	view._on_card_clicked(boss_id)
	await wait_process_frames(4)

func _heart(view: RBMOnlineBossListView, boss_id: String) -> Control:
	return view._rows_container.get_node("OnlineBossRow_%s" % boss_id).get_node_or_null("LikeMark")

func _actions(api: RBMFakeBossApiAdapter) -> Array:
	return api.social_calls.map(func(c): return c.action)

# --- 手元の控え --------------------------------------------------------------

func test_likes_and_reports_are_kept_per_account_across_restarts() -> void:
	var store := Store.new(ACCOUNT)
	store.set_like("b1", true)
	store.set_like("b2", true)
	store.like_delivered("b2", true)
	store.mark_reported("b3")
	store.letters_delivered([{"id": "slime", "turns": 12}], ["slime"])
	var again := Store.new(ACCOUNT)
	assert_true(again.is_liked("b1") and again.is_liked("b2") and not again.is_liked("b3"))
	assert_eq(again.pending_likes(), {"b1": true}, "only the one the server has not seen")
	assert_true(again.is_reported("b3"))
	assert_eq(again.letters_to_send({"slime": {"turns": 12}}), [])
	assert_eq(again.letters_to_send({"slime": {"turns": 9}}), [{"id": "slime", "turns": 9}], "a shorter win is sent again")
	assert_eq(again.letters_to_send({"wolf": {"turns": 0}}), [], "turns unknown (restored from an achievement): not sent")
	assert_false(Store.new("76561198000000002").is_liked("b1"), "another account")

func test_a_store_that_must_not_persist_writes_no_file() -> void:
	Store.new(ACCOUNT, false).set_like("b1", true)
	assert_false(Store.new(ACCOUNT).is_liked("b1"))

func test_a_broken_store_is_set_aside() -> void:
	var store := Store.new(ACCOUNT)
	DirAccess.make_dir_recursive_absolute(store.path().get_base_dir())
	var f := FileAccess.open(store.path(), FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	assert_eq(Store.new(ACCOUNT).data, store.empty())
	assert_true(Array(DirAccess.get_files_at(store.path().get_base_dir())).any(func(n): return str(n).contains(".corrupt.")))

# --- 窓口: いいね -------------------------------------------------------------

func test_a_like_is_remembered_at_once_and_sent_with_a_ticket() -> void:
	var api := _api()
	api.configure_social_response("like", {"ok": true, "status": "ok", "likes": 8})
	var client := _client(api)
	watch_signals(client)
	client.set_like("b1", true)
	assert_true(client.is_liked("b1"), "before the server answers")
	await wait_process_frames(6)
	assert_eq(api.social_calls, [{"action": "like", "ticket": "010203", "params": {"boss_id": "b1", "liked": true}}])
	assert_signal_emitted_with_parameters(client, "like_changed", ["b1", true, 8])
	assert_eq(client.store().pending_likes(), {})

func test_a_like_that_did_not_arrive_waits_and_is_sent_later() -> void:
	var api := _api()
	api.configure_social_response("like", {"ok": true, "status": "ok", "likes": 1})
	api.social_down = true
	var client := _client(api)
	client.set_like("b1", true)
	await wait_process_frames(6)
	assert_eq(api.social_calls.size(), 1)
	assert_true(client.is_liked("b1"), "not taken back")
	assert_eq(client.store().pending_likes(), {"b1": true})
	api.social_down = false
	client.send_likes()
	await wait_process_frames(6)
	assert_eq(client.store().pending_likes(), {})
	client.send_likes()
	await wait_process_frames(6)
	assert_eq(api.social_calls.size(), 2, "nothing left to send")

func test_pressing_again_while_sending_ends_with_the_last_choice() -> void:
	var api := _api()
	api.configure_social_response("like", {"ok": true, "status": "ok", "likes": 3})
	api.social_delay_frames = 10
	var client := _client(api)
	watch_signals(client)
	client.set_like("b1", true)
	await wait_process_frames(5)
	assert_signal_emit_count(client, "like_changed", 0, "sanity: the first answer has not come yet")
	client.set_like("b1", false)
	await wait_process_frames(40)
	assert_eq(api.social_calls.map(func(c): return c.params.liked), [true, false])
	assert_false(client.is_liked("b1"))
	assert_eq(client.store().pending_likes(), {})
	assert_signal_emit_count(client, "like_changed", 1, "the answer to the old press does not move the number")

func test_a_refused_like_is_taken_back() -> void:
	for reason in ["own", "not_found", "limit"]:
		var api := _api()
		api.configure_social_response("like", {"ok": false, "error_kind": "http_403", "server_error_kind": reason, "message": ""})
		var client := _client(api, true, Store.new("a_" + reason))
		watch_signals(client)
		client.set_like("b1", true)
		await wait_process_frames(6)
		assert_false(client.is_liked("b1"), reason)
		assert_eq(client.store().pending_likes(), {}, reason)
		assert_signal_emitted_with_parameters(client, "like_refused", ["b1", reason])

func test_without_steam_nothing_is_sent_but_records_can_be_read() -> void:
	var api := _api()
	api.configure_social_response("boss_records", {"ok": true, "total": 0, "first": [], "fast": [], "mine": null})
	var client := _client(api, false)
	assert_false(client.can_send())
	client.set_like("b1", true)
	client.sync_letters({"slime": {"turns": 9}})
	client.read_my_likes()
	await wait_process_frames(6)
	assert_eq(_actions(api), ["letter_totals"], "only the public numbers")
	assert_eq((await client.boss_records("b1")).state, "ok")
	assert_eq(str(api.social_calls[-1].ticket), "")

# --- 窓口: 記録・名簿 ----------------------------------------------------------

func test_records_are_read_once_a_minute_and_again_after_a_new_win() -> void:
	var api := _api()
	api.configure_social_response("boss_records", {"ok": true, "total": 2, "first": [], "fast": [], "mine": null})
	var client := _client(api)
	assert_eq(int((await client.boss_records("b1")).total), 2)
	await client.boss_records("b1")
	assert_eq(_actions(api), ["boss_records"])
	client.forget_boss_records("b1")
	await client.boss_records("b1")
	assert_eq(_actions(api), ["boss_records", "boss_records"])

func test_records_that_cannot_be_read_say_so() -> void:
	var api := _api()
	api.social_down = true
	assert_eq((await _client(api).boss_records("b1")).state, "failed")

## 記録の欄（はこのうら 316・名簿 220）の文が、どの状態でも3つの言語で収まる（2027-01-02。英語の「つながっていない時」だけ、
## 名簿で「…」に切れていた）。
func test_the_words_of_the_record_board_fit_in_every_language() -> void:
	var before := TranslationServer.get_locale()
	var mine := _line("塩むすび", 9)
	mine.me = true
	var full := {"state": "ok", "total": 128, "first": [_line("塩むすび", 12)], "fast": [_line("塩むすび", 9)], "mine": mine}
	var states := [{"state": "loading"}, {"state": "failed"}, {"state": "ok", "total": 0}, {"state": "ok", "total": 3, "first": [], "fast": [], "mine": null}, full]
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		for width in [220.0, 316.0]:
			for i in states.size():
				for own in ["", tr("あなたの記録は まだ届いていません"), tr("すべて倒すと ここにあなたの記録がのります")]:
					var board: Board = Board.new()
					add_child_autofree(board)
					board.no_mine_text = own
					board.setup(states[i], width, 4, true)
					for l: Label in board.find_children("*", "Label", true, false):
						var need := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
						assert_lte(need, l.size.x, "%s %d %d「%s」" % [locale, width, i, l.text])
	TranslationServer.set_locale(before)

func test_the_ledger_shows_loading_first_then_the_names() -> void:
	var api := _api()
	api.configure_social_response("letter_records", {"ok": true, "total": 1, "first": [_line("塩むすび", 9)], "fast": [_line("塩むすび", 9)], "mine": null})
	var client := _client(api)
	assert_eq(client.letter_board(["slime"]).state, "loading")
	await wait_process_frames(6)
	assert_eq(client.letter_board(["slime"]).state, "ok")
	assert_eq(client.letter_board(["slime"]).first[0].name, "塩むすび")
	assert_eq(api.social_calls.size(), 1)
	assert_eq(api.social_calls[0].params, {"letters": ["slime"]})

func test_beaten_letters_are_sent_together_and_only_once() -> void:
	var api := _api()
	api.configure_social_response("letter_sync", {"ok": true, "saved": ["slime", "wolf"], "totals": {"slime": 5, "wolf": 2}})
	var client := _client(api)
	assert_eq(client.letter_total("slime"), -1, "unknown before the first answer")
	client.sync_letters({"slime": {"turns": 9}, "wolf": {"turns": 14}})
	await wait_process_frames(6)
	assert_eq(api.social_calls[0].params, {"letters": [{"id": "slime", "turns": 9}, {"id": "wolf", "turns": 14}], "profile": {"name": "塩むすび", "avatar": "hero", "show_records": true}})
	assert_eq(client.letter_total("slime"), 5)
	assert_eq(client.letter_total("ghost"), 0)
	client.sync_letters({"slime": {"turns": 9}, "wolf": {"turns": 14}})
	await wait_process_frames(6)
	assert_eq(api.social_calls.size(), 1, "nothing new, and the numbers are fresh")

func test_a_letter_beaten_while_sending_is_sent_next() -> void:
	var api := _api()
	api.configure_social_response("letter_sync", {"ok": true, "saved": ["slime", "wolf"], "totals": {}})
	api.social_delay_frames = 4
	var client := _client(api)
	client.sync_letters({"slime": {"turns": 9}})
	await wait_process_frames(3)
	client.sync_letters({"slime": {"turns": 9}, "wolf": {"turns": 14}})
	await wait_process_frames(20)
	assert_eq(api.social_calls.map(func(c): return c.params.letters.map(func(l): return l.id)), [["slime"], ["wolf"]])

# --- 棚と「はこのうら」 ----------------------------------------------------------

func test_an_old_server_shows_no_likes_reports_or_records() -> void:
	var s := await _entry(_rows(false))
	var view: RBMOnlineBossListView = s.view
	assert_false(view._tab_buttons[RBMOnlineBossListView.CATEGORY_LIKED].visible)
	await _open(view, "b1")
	assert_null(view._detail.find_child("DetailLikeButton", true, false))
	assert_null(view._detail.find_child("DetailReportButton", true, false))
	assert_eq(view._detail._tabs.size(), 2, "the back and the skills only")
	assert_null(_heart(view, "b1"))

func test_the_shelf_shows_a_heart_with_the_number_only_when_someone_liked_it() -> void:
	var s := await _entry(_rows())
	assert_true(s.view._tab_buttons[RBMOnlineBossListView.CATEGORY_LIKED].visible)
	assert_null(_heart(s.view, "b1"), "0 likes: nothing under the cassette")
	assert_eq(_heart(s.view, "b2").count, "7")
	assert_eq(_heart(s.view, "b3").count, "1250")

func test_the_liked_shelf_asks_the_server_for_the_most_liked() -> void:
	var s := await _entry(_rows())
	await s.view.refresh_with("simple", RBMOnlineBossListView.CATEGORY_LIKED, "いいね")
	assert_eq(s.browse.list_liked_calls, [{"limit": RBMOnlineBossListView.PAGE_SIZE, "mode": "simple"}])
	assert_eq(s.view._order, ["b2", "b3"], "in the order of the server")
	s.browse.configure_list_liked_response({"ok": true, "bosses": []})
	s.view._list_cache.clear()
	await s.view.refresh()
	assert_eq(s.view._status_label.text, "いいねの付いたボスはまだありません。")

func test_liking_on_the_back_adds_one_now_and_takes_the_number_of_the_server_later() -> void:
	var s := await _entry(_rows())
	var view: RBMOnlineBossListView = s.view
	s.api.configure_social_response("like", {"ok": true, "status": "ok", "likes": 9})
	await _open(view, "b2")
	var like := view._detail.find_child("DetailLikeButton", true, false) as Button
	assert_false(like.disabled)
	like.pressed.emit()
	assert_eq(_heart(view, "b2").count, "8")
	assert_true(_heart(view, "b2").mine)
	await wait_process_frames(8)
	assert_eq(_heart(view, "b2").count, "9", "someone else liked it in the meantime")
	await wait_seconds(1.2)
	assert_eq(view._detail._shown_likes, 9, "the button, after the sticker landed")
	like.pressed.emit()
	assert_eq(_heart(view, "b2").count, "8")
	assert_false(_heart(view, "b2").mine)

func test_a_refused_like_puts_the_number_back_and_says_why() -> void:
	var s := await _entry(_rows())
	var view: RBMOnlineBossListView = s.view
	s.api.configure_social_response("like", {"ok": false, "error_kind": "http_429", "server_error_kind": "limit", "message": ""})
	await _open(view, "b1")
	(view._detail.find_child("DetailLikeButton", true, false) as Button).pressed.emit()
	assert_eq(_heart(view, "b1").count, "1")
	await wait_process_frames(8)
	assert_false(_heart(view, "b1").visible)
	assert_false(bool(view._summaries["b1"].liked))
	assert_true(view._more_error_label.visible)
	assert_true(view._more_error_label.visible)
	assert_eq(view._more_error_label.text.replace("\n", ""), "今日いいねできる数の上限です。明日また付けられます。")

func test_my_own_boss_cannot_be_liked() -> void:
	var made := _draft()
	made.set_online_boss_id("b1")
	assert_true(bool(RBMLocalStageRepository.save_new(made).ok), "saved on this PC")
	var s := await _entry(_rows())
	await _open(s.view, "b1")
	var like := s.view._detail.find_child("DetailLikeButton", true, false) as Button
	assert_true(like.disabled)
	assert_eq(like.tooltip_text, "自分のボスには付けられません")

func test_without_steam_the_like_button_explains_itself() -> void:
	var s := await _entry(_rows(), false)
	await _open(s.view, "b1")
	var like := s.view._detail.find_child("DetailLikeButton", true, false) as Button
	assert_true(like.disabled)
	assert_eq(like.tooltip_text, "Steamにログインしている時に付けられます")

func test_the_records_page_asks_once_and_lists_the_names() -> void:
	var s := await _entry(_rows())
	var first := [_line("はやい人", 9), _line("", 14)]
	s.api.configure_social_response("boss_records", {"ok": true, "total": 3, "first": first, "fast": first,
		"mine": {"name": "自分", "avatar": "hero", "turns": 20, "at": "2027-01-02T00:00:00+00:00", "me": true, "hidden": true}})
	await _open(s.view, "b1")
	assert_false("boss_records" in _actions(s.api), "not before the page is opened")
	s.view._detail.show_page(3)
	assert_eq(str(s.view._detail._board.data.state), "loading")
	await wait_process_frames(8)
	var board: Board = s.view._detail._board
	assert_eq(int(board.data.total), 3)
	assert_eq(_actions(s.api), ["boss_records"])
	var texts := board.find_children("*", "Label", true, false).map(func(l): return l.text)
	assert_true("はやい人" in texts)
	assert_true("無名" in texts, "a player without a name")
	assert_true("自分" in texts, "my own row, seen only by me")
	s.view._detail.show_page(1)
	s.view._detail.show_page(3)
	await wait_process_frames(4)
	assert_eq(_actions(s.api), ["boss_records"], "kept while this box is open")

func test_a_report_gets_its_stamp_only_after_it_arrived() -> void:
	var s := await _entry(_rows())
	await _open(s.view, "b1")
	(s.view._detail.find_child("DetailReportButton", true, false) as Button).pressed.emit()
	await wait_process_frames(2)
	var card: ReportCard = s.view._detail.get_children().filter(func(c): return c is ReportCard)[0]
	s.api.social_down = true
	card.choose("words")
	card.send()
	await wait_process_frames(8)
	assert_lt(card._stamp, 0.0, "not received")
	assert_false(card._send.disabled, "can be sent again")
	assert_ne(card._notice.text, "")
	s.api.social_down = false
	s.api.configure_social_response("report", {"ok": true, "status": "received"})
	card.send()
	await wait_process_frames(8)
	assert_gte(card._stamp, 0.0)
	assert_eq(s.api.social_calls[-1].params, {"boss_id": "b1", "reason": "words"})
	assert_true(s.entry.social().is_reported("b1"))
	assert_true(bool(s.view._summaries["b1"].reported))

## 届かなかった理由の文は1行に入らない（日本語で最大800、欄は496）。2行で全部出て、ボタンに重ならないこと（2027-01-02）
func test_a_report_shows_the_whole_reason_when_it_did_not_arrive() -> void:
	var saved := RBMLocale.current_locale()
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		for kind in ["network_error", "steam_unavailable", "steam_ticket_failed", "http_5xx", "not_found", "other"]:
			var screen := SubViewport.new()
			screen.size = Vector2i(1280, 720)
			add_child_autofree(screen)
			var host := Control.new()
			host.size = Vector2(1280, 720)
			screen.add_child(host)
			var card: ReportCard = ReportCard.open(host, "b1")
			await wait_process_frames(1)
			var before := card._send.position.y
			card.choose("words")
			card.refuse(RBMOnlineErrorText.describe({"error_kind": kind, "message": ""}))
			await wait_process_frames(1)
			var n := card._notice
			var what := "%s %s「%s」" % [locale, kind, n.text]
			assert_eq(n.get_visible_line_count(), n.get_line_count(), "全部の行が見える " + what)
			assert_lte(n.get_line_count(), 2, what)
			assert_lte(n.get_line_count() * (n.get_line_height() + n.get_theme_constant("line_spacing")), n.size.y + n.get_theme_constant("line_spacing"), "欄の高さに入る " + what)
			assert_lte(n.position.y + n.size.y, card._send.position.y + 0.5, "ボタンに重ならない " + what)
			assert_lte(card._send.position.y + card._send.size.y, card._paper.size.y - 8.0, "ボタンは紙の中 " + what)
			var moved := card._send.position.y - before
			card.refuse(n.text)
			assert_eq(card._send.position.y - before, moved, "もう一度だめでも、さらには伸びない")
	RBMLocale.set_locale(saved)

# --- 戦闘の後 ----------------------------------------------------------------

func _start(s: Dictionary, boss_id: String) -> void:
	var entry: RBMChallengeEntry = s.entry
	entry._on_online_boss_selected(boss_id, _draft(), "ボス", "作者")
	entry._confirm_view._on_challenge_pressed()
	await wait_process_frames(5)

func test_the_ending_offers_a_like_for_someone_elses_boss() -> void:
	var s := await _entry(_rows())
	s.api.configure_social_response("like", {"ok": true, "status": "ok", "likes": 8})
	await _start(s, "b2")
	var battle: RBMChallengeBattleView = s.entry._battle_view
	assert_true(bool(battle.get_meta("can_like")))
	assert_false(bool(battle.get_meta("liked")))
	battle.like_toggled.emit(true)
	assert_true(bool(battle.get_meta("liked")), "still on after a retry")
	await wait_process_frames(8)
	assert_true(s.entry.social().is_liked("b2"))
	assert_eq(_heart(s.view, "b2").count, "8")

func test_the_ending_offers_no_like_without_the_server() -> void:
	var s := await _entry(_rows(false))
	await _start(s, "b1")
	assert_false(bool(s.entry._battle_view.get_meta("can_like")))

func test_a_win_sends_the_turns_and_the_name_for_the_records() -> void:
	var s := await _entry(_rows())
	var stats := RBMAccountStats.new("local")
	stats.set_player_name("塩むすび")
	s.entry.set_account_stats_for_testing(stats)
	await _start(s, "b2")
	s.entry._battle_view.act_attack(0)
	assert_true(s.entry._battle_view.session.battle.battle_over, "sanity: won")
	await wait_process_frames(8)
	var call: Dictionary = s.api.submit_calls[-1]
	assert_eq(int(call.results[0].turns), s.entry._battle_view.session.battle.current_turn)
	assert_eq(call.profile, {"name": "塩むすび", "avatar": stats.avatar(), "show_records": true})

func test_a_loss_sends_no_name() -> void:
	var s := await _entry(_rows())
	await _start(s, "b2")
	s.entry._battle_view.challenge_lost.emit()
	await wait_process_frames(8)
	assert_eq(s.api.submit_calls[-1].profile, {})

# --- アカウントの「のせない」 -----------------------------------------------------

func test_hiding_my_name_is_saved_and_told_to_the_server_once() -> void:
	var stats := RBMAccountStats.new("local")
	assert_true(stats.show_records(), "shown by default")
	assert_false(stats.show_records_needs_sync())
	stats.set_show_records(false)
	var again := RBMAccountStats.new("local")
	again.load_stats()
	assert_false(again.show_records())
	assert_true(again.show_records_needs_sync())
	assert_false(bool(again.record_profile().show_records))
	again.mark_show_records_synced(false)
	assert_false(again.show_records_needs_sync())

func test_the_name_window_reports_a_changed_choice() -> void:
	var page := RBMAccountPage.new()
	page.data_source = func(): return {"name": "塩むすび", "show_records": true}
	add_child_autofree(page)
	page.open()
	watch_signals(page)
	page.open_name_editor("塩むすび")
	page._records_choice = false
	page._confirm_name()
	assert_signal_emitted_with_parameters(page, "show_records_chosen", [false])
	assert_signal_not_emitted(page, "name_chosen", "the name did not change")
	page.open_name_editor("塩むすび")
	page._confirm_name()
	assert_signal_emit_count(page, "show_records_chosen", 1, "unchanged: nothing to send")

func _line(player: String, turns: int) -> Dictionary:
	return {"rank": 1, "name": player, "avatar": "hero", "turns": turns, "at": "2027-01-02T00:00:00+00:00", "me": false}
