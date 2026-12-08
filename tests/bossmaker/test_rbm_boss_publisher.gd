extends GutTest

## Phase 4C — RBMBossPublisherのfake駆動E2Eテスト。実Steam/実Supabaseへは
## 一切出ない。正式AppID取得後、RBMSteamAuthの中身をfakeから実アダプター
## へ差し替えるだけでこの経路がそのまま本番動作する設計であることを
## この一連のテストで裏付ける。
##
## publish()はGDScriptのcoroutineのため、呼び出し箇所では必ずawaitする
## 必要がある(静的解析でも強制される)。callback到着を待っている最中の
## 状態を検証したい場合は、call_deferred()でcallback発火を1フレーム後へ
## 予約してからawaitする(publish()は自分のawait _steam_auth.state_changed
## で一旦中断するため、その中断中にdeferred呼び出しが実行される)。
##
## Steam App ID環境分離（2026-09-13）: test_rbm_steam_auth.gdと同じ確立済み
## パターン。修正前は_ready_steam_auth()がRBMFakeSteamAdapter.configure_
## available()でfakeを「利用可能」に設定していても、RBMSteamAuth.
## initialize()が先にRBMSteamConfig.is_configured()を確認するため、開発者
## PCのGit管理外ローカルファイル(steam_dev_appid.local.txt)の有無に
## テスト結果が左右されていた（そのファイルが無いfresh checkout/CIでは
## このファイルの公開/取り下げ系テストがsteam_unavailableで失敗する一方、
## たまたまそのファイルが存在する環境ではPASSしてしまう、という再現性の
## ない状態だった）。他のテストへ絶対に影響しないよう、テスト専用の
## 一時パスへ差し替え、after_each()で必ず元に戻す。
var _tmp_steam_appid_path := "user://test_steam_dev_appid_boss_publisher.local.txt"

func before_each() -> void:
	RBMSteamConfig.set_local_dev_app_id_path_for_testing(_tmp_steam_appid_path)
	var file := FileAccess.open(_tmp_steam_appid_path, FileAccess.WRITE)
	file.store_string("480")
	file.close()

func after_each() -> void:
	RBMSteamConfig.set_local_dev_app_id_path_for_testing("")
	if FileAccess.file_exists(_tmp_steam_appid_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_tmp_steam_appid_path))

func _playable_draft(boss_name: String = "公開E2Eボス") -> RBMCreatorDraft:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = boss_name
	draft.hp = 1000
	draft.atk = 100
	draft.spd = 50
	draft.add_skill({"name": "斬撃", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	draft.add_party_character("hero")
	return draft

func _cleared_draft(boss_name: String = "公開E2Eボス") -> RBMCreatorDraft:
	var draft := _playable_draft(boss_name)
	draft.record_clear_check_success()
	return draft

func _ready_steam_auth(available := true, logged_on := true) -> RBMSteamAuth:
	var fake := RBMFakeSteamAdapter.new()
	if available:
		fake.configure_available()
	else:
		fake.configure_unavailable()
	fake.configure_logged_on(logged_on, 76561198000000001, "Tester")
	var auth := RBMSteamAuth.new()
	auth.set_adapter_for_testing(fake)
	# add_child_autoqfree (queue_free), not add_child_autofree (free): when a
	# test fires the fake ticket callback via call_deferred() and then makes
	# no further await before returning, GUT's teardown can run while `auth`
	# is still nested inside its own state_changed.emit() call (the signal
	# emission that is resuming this whole await chain) -- Godot refuses an
	# immediate .free() on a Node that is still "locked" like that. queue_free()
	# defers the actual free past that point instead of erroring.
	add_child_autoqfree(auth)
	auth.initialize()
	return auth

func _publisher(auth: RBMSteamAuth, api: RBMFakeBossApiAdapter) -> RBMBossPublisher:
	# RBMBossApiAdapter extends Node (its real subclass owns an HTTPRequest
	# child), so the fake must also be parented somewhere and freed --
	# RBMBossPublisher.set_api_adapter_for_testing() only stores a reference,
	# it does not adopt ownership.
	add_child_autofree(api)
	var publisher := RBMBossPublisher.new()
	add_child_autofree(publisher)
	publisher.set_steam_auth_for_testing(auth)
	publisher.set_api_adapter_for_testing(api)
	return publisher

func _fake_steam_adapter_of(auth: RBMSteamAuth) -> RBMFakeSteamAdapter:
	return auth.adapter_for_testing() as RBMFakeSteamAdapter

## publish()内部のawaitで中断している間に、次のidleフレームで実際に
## callback(成功)を発火させる。
func _schedule_ticket_success(auth: RBMSteamAuth) -> void:
	_fire_ticket_success.call_deferred(auth)

func _fire_ticket_success(auth: RBMSteamAuth) -> void:
	var fake := _fake_steam_adapter_of(auth)
	fake.fire_ticket_response(fake.last_issued_handle(), RBMFakeSteamAdapter.RESULT_OK, 3, PackedByteArray([1, 2, 3]))

# ---------------------------------------------------------------------------

func test_publish_rejects_a_draft_without_clear_check_without_touching_steam_or_the_api() -> void:
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	var publisher := _publisher(auth, api)
	var draft := _playable_draft() # never cleared

	var ok: bool = await publisher.publish(draft)
	assert_false(ok)
	assert_eq(publisher.last_error_kind(), "clear_check_not_valid")
	assert_eq(api.publish_calls.size(), 0)

func test_publish_rejects_when_content_changed_after_clear_check() -> void:
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	var publisher := _publisher(auth, api)
	var draft := _cleared_draft()
	draft.hp += 1 # invalidates is_clear_check_currently_valid()

	var ok: bool = await publisher.publish(draft)
	assert_false(ok)
	assert_eq(publisher.last_error_kind(), "clear_check_not_valid")
	assert_eq(api.publish_calls.size(), 0)

func test_publish_fails_safely_when_steam_is_unavailable() -> void:
	var auth := _ready_steam_auth(false, false)
	var api := RBMFakeBossApiAdapter.new()
	var publisher := _publisher(auth, api)
	var draft := _cleared_draft()

	var ok: bool = await publisher.publish(draft)
	assert_false(ok)
	assert_eq(publisher.last_error_kind(), "steam_unavailable")
	assert_eq(api.publish_calls.size(), 0)

func test_publish_fails_safely_when_steam_is_available_but_not_logged_on() -> void:
	var auth := _ready_steam_auth(true, false)
	var api := RBMFakeBossApiAdapter.new()
	var publisher := _publisher(auth, api)
	var draft := _cleared_draft()

	var ok: bool = await publisher.publish(draft)
	assert_false(ok)
	assert_eq(publisher.last_error_kind(), "steam_not_logged_on")
	assert_eq(api.publish_calls.size(), 0)

func test_publish_succeeds_end_to_end_with_fake_steam_ticket_and_fake_api() -> void:
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	api.configure_publish_response({"ok": true, "boss_id": "abc-123", "revision": 1})
	var publisher := _publisher(auth, api)
	var draft := _cleared_draft()

	_schedule_ticket_success(auth)
	var ok: bool = await publisher.publish(draft)

	assert_true(ok)
	assert_eq(publisher.current_state(), RBMBossPublisher.PublishState.SUCCEEDED)
	assert_eq(publisher.last_boss_id(), "abc-123")
	assert_eq(api.publish_calls.size(), 1)
	assert_true((api.publish_calls[0]["ticket"] as String).length() > 0, "the hex ticket from Steam must actually be sent")

func test_publish_never_sends_the_ticket_before_the_steam_callback_arrives() -> void:
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	var publisher := _publisher(auth, api)
	var draft := _cleared_draft()

	var states_seen: Array = []
	publisher.state_changed.connect(func(s): states_seen.append(s))

	_schedule_ticket_success(auth)
	var ok: bool = await publisher.publish(draft)

	assert_true(ok)
	# REQUESTING_TICKET must have been observed before UPLOADING/SUCCEEDED --
	# the API call never happens until the callback (and thus the real hex
	# ticket) is in hand.
	assert_eq(states_seen[0], RBMBossPublisher.PublishState.REQUESTING_TICKET)
	assert_true(states_seen.has(RBMBossPublisher.PublishState.UPLOADING))
	assert_eq(api.publish_calls.size(), 1)

func test_publish_surfaces_edge_function_rejection_as_failure() -> void:
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	api.configure_publish_response({"ok": false, "error_kind": "not_configured", "message": "Steam auth not ready"})
	var publisher := _publisher(auth, api)
	var draft := _cleared_draft()

	_schedule_ticket_success(auth)
	var ok: bool = await publisher.publish(draft)

	assert_false(ok, "a not_configured response from the server must never be treated as a successful publish")
	assert_eq(publisher.last_error_kind(), "not_configured")

func test_double_tap_while_publishing_is_ignored_not_a_second_request() -> void:
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	var publisher := _publisher(auth, api)
	var draft := _cleared_draft()

	# Both deferred calls are queued below, but neither can actually run
	# until this test function itself suspends -- which only happens once
	# the first publish() call underneath reaches its own internal await
	# (after already flipping state to REQUESTING_TICKET synchronously).
	# So by the time the deferred "second attempt" runs, the first call is
	# guaranteed to already be mid-flight.
	var second_result := {"started": true}
	var second_attempt := func():
		second_result["started"] = await publisher.publish(draft)
	second_attempt.call_deferred()
	_schedule_ticket_success(auth)

	var first_ok: bool = await publisher.publish(draft)
	await wait_process_frames(2)

	assert_true(first_ok)
	assert_false(second_result["started"], "a publish already in flight must reject a concurrent duplicate call")
	assert_eq(api.publish_calls.size(), 1)

# ---------------------------------------------------------------------------
# unpublish() — 公開UI整理（2026-09-10）: ソフト取り下げ。DB上のデータは
# 削除せず、既存のunpublish-boss Edge Function(is_published=falseへ戻す
# サーバ側実装、ここでは変更しない)を叩くだけ。認証経路はpublish()と共通。
# ---------------------------------------------------------------------------

func test_unpublish_fails_safely_when_steam_is_unavailable() -> void:
	var auth := _ready_steam_auth(false, false)
	var api := RBMFakeBossApiAdapter.new()
	var publisher := _publisher(auth, api)

	var ok: bool = await publisher.unpublish("some-boss-id")
	assert_false(ok)
	assert_eq(publisher.last_error_kind(), "steam_unavailable")
	assert_eq(api.unpublish_calls.size(), 0)

func test_unpublish_rejects_an_empty_boss_id_without_touching_steam_or_the_api() -> void:
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	var publisher := _publisher(auth, api)

	var ok: bool = await publisher.unpublish("")
	assert_false(ok)
	assert_eq(api.unpublish_calls.size(), 0)

func test_unpublish_succeeds_end_to_end_with_fake_steam_ticket_and_fake_api() -> void:
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	api.configure_unpublish_response({"ok": true})
	var publisher := _publisher(auth, api)

	_schedule_ticket_success(auth)
	var ok: bool = await publisher.unpublish("abc-123")

	assert_true(ok)
	assert_eq(publisher.current_state(), RBMBossPublisher.PublishState.SUCCEEDED)
	assert_eq(api.unpublish_calls.size(), 1)
	assert_eq(api.unpublish_calls[0]["boss_id"], "abc-123")
	assert_true((api.unpublish_calls[0]["ticket"] as String).length() > 0, "the hex ticket from Steam must actually be sent")

func test_unpublish_surfaces_edge_function_rejection_as_failure() -> void:
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	api.configure_unpublish_response({"ok": false, "error_kind": "forbidden", "message": "not the owner"})
	var publisher := _publisher(auth, api)

	_schedule_ticket_success(auth)
	var ok: bool = await publisher.unpublish("abc-123")

	assert_false(ok)
	assert_eq(publisher.last_error_kind(), "forbidden")

func test_is_steam_available_reflects_the_injected_fake_without_a_network_call() -> void:
	var available_auth := _ready_steam_auth(true, true)
	var api := RBMFakeBossApiAdapter.new()
	var publisher := _publisher(available_auth, api)
	assert_true(publisher.is_steam_available())

	var unavailable_auth := _ready_steam_auth(false, false)
	var api2 := RBMFakeBossApiAdapter.new()
	var publisher2 := _publisher(unavailable_auth, api2)
	assert_false(publisher2.is_steam_available())

# ---------------------------------------------------------------------------
# check_online_published() — サーバー同期（2026-09-11）: online_publishedは
# ローカルキャッシュに過ぎず最終的な正はSupabase側。既存のget-boss(公開済み
# の行だけを返す)をそのまま使い、新しいAPIは増やさない。Steamチケットは
# 不要（get-bossは認証不要の公開読み取りエンドポイント）——auth無しの
# publisherでもテストできることそのものが、この経路がSteamに依存しない
# ことの裏付けにもなる。
# ---------------------------------------------------------------------------

func _publisher_no_auth(api: RBMFakeBossApiAdapter) -> RBMBossPublisher:
	add_child_autofree(api)
	var publisher := RBMBossPublisher.new()
	add_child_autofree(publisher)
	publisher.set_api_adapter_for_testing(api)
	return publisher

func test_check_online_published_returns_published_when_get_boss_succeeds() -> void:
	var api := RBMFakeBossApiAdapter.new()
	api.configure_get_response({"ok": true, "boss": {"id": "abc-123"}})
	var publisher := _publisher_no_auth(api)

	var result: Dictionary = await publisher.check_online_published("abc-123")
	assert_eq(result.get("state"), "published")
	assert_eq(api.get_calls, ["abc-123"])

## get-boss(supabase/functions/get-boss/index.ts)はis_published=trueの行
## だけをクエリし、該当なしならHTTP 404 + error_kind "not_found" を返す
## （存在しない場合と非公開の場合を区別しない設計、実装済みEdge Function
## のコード確認済み）——自分が過去にpublish()した既知のboss_idに対して
## この404が返るのは、soft unpublishでis_published=falseへ戻された場合
## だけなので、この文脈では安全に「非公開」と解釈できる。
func test_check_online_published_returns_not_published_on_http_404() -> void:
	var api := RBMFakeBossApiAdapter.new()
	api.configure_get_response({"ok": false, "error_kind": "http_4xx", "http_status": 404, "message": "not found"})
	var publisher := _publisher_no_auth(api)

	var result: Dictionary = await publisher.check_online_published("abc-123")
	assert_eq(result.get("state"), "not_published")

## 最重要のユーザー確定仕様: 「非公開と確認できた」と「サーバーへ接続
## できなかった」を混同しない——network_error/5xx/その他の4xx/JSON解析
## 失敗など、404以外のあらゆる失敗はすべて"unknown"にまとめ、呼び出し側
## （RBMCreatorStep7Summary）がローカルキャッシュを一切書き換えない前提を
## 支える。
func test_check_online_published_returns_unknown_on_network_error() -> void:
	var api := RBMFakeBossApiAdapter.new()
	api.configure_get_response({"ok": false, "error_kind": "network_error", "http_status": -1, "message": "DNS failure"})
	var publisher := _publisher_no_auth(api)

	var result: Dictionary = await publisher.check_online_published("abc-123")
	assert_eq(result.get("state"), "unknown")

func test_check_online_published_returns_unknown_on_http_5xx() -> void:
	var api := RBMFakeBossApiAdapter.new()
	api.configure_get_response({"ok": false, "error_kind": "http_5xx", "http_status": 503, "message": "server error"})
	var publisher := _publisher_no_auth(api)

	var result: Dictionary = await publisher.check_online_published("abc-123")
	assert_eq(result.get("state"), "unknown")

## 404以外の4xx（400/403/429等）も"not_found"と混同せず"unknown"に
## まとめる——RBMSupabaseResponse.parse()は全4xxを一律"http_4xx"として
## しか分類しないため、http_statusの実値(404かどうか)だけで判定する必要が
## あることの直接的な裏付け。
func test_check_online_published_treats_non_404_4xx_as_unknown_not_not_published() -> void:
	var api := RBMFakeBossApiAdapter.new()
	api.configure_get_response({"ok": false, "error_kind": "http_4xx", "http_status": 429, "message": "rate limited"})
	var publisher := _publisher_no_auth(api)

	var result: Dictionary = await publisher.check_online_published("abc-123")
	assert_eq(result.get("state"), "unknown")

func test_check_online_published_returns_unknown_for_an_empty_boss_id_without_calling_the_api() -> void:
	var api := RBMFakeBossApiAdapter.new()
	var publisher := _publisher_no_auth(api)

	var result: Dictionary = await publisher.check_online_published("")
	assert_eq(result.get("state"), "unknown")
	assert_eq(api.get_calls.size(), 0)

## 2026-11-22: サーバーが4xxで断った時は、本文の理由（server_error_kind）を last_error_kind にする（体験版の公開上限など）。
func test_publish_uses_the_server_reason_of_a_4xx_rejection() -> void:
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	api.configure_publish_response({"ok": false, "error_kind": "http_4xx", "http_status": 403, "server_error_kind": "demo_publish_limit", "message": "リクエストエラー (HTTP 403)"})
	var publisher := _publisher(auth, api)
	_schedule_ticket_success(auth)
	assert_false(await publisher.publish(_cleared_draft()))
	assert_eq(publisher.last_error_kind(), "demo_publish_limit")
	var api2 := RBMFakeBossApiAdapter.new()
	api2.configure_publish_response({"ok": false, "error_kind": "http_4xx", "http_status": 413, "message": "リクエストエラー (HTTP 413)"})
	var publisher2 := _publisher(auth, api2)
	_schedule_ticket_success(auth)
	assert_false(await publisher2.publish(_cleared_draft()))
	assert_eq(publisher2.last_error_kind(), "http_4xx", "without a server reason the kind stays http_4xx")

## 2026-12-07: 公開できない言葉で断られた時は、見つかった言葉を last_error_message にする（画面の文に入れる）。
## 管理者が止めたボス・アカウントは、理由だけ（言葉は無いので、今までどおり message）。
func test_an_inappropriate_text_rejection_keeps_the_blocked_word() -> void:
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	api.configure_publish_response({"ok": false, "error_kind": "http_4xx", "http_status": 422, "server_error_kind": "inappropriate_text", "server_blocked_word": "rapist", "message": "リクエストエラー (HTTP 422)"})
	var publisher := _publisher(auth, api)
	_schedule_ticket_success(auth)
	assert_false(await publisher.publish(_cleared_draft()))
	assert_eq(publisher.last_error_kind(), "inappropriate_text")
	assert_eq(publisher.last_error_message(), "rapist")
	var api2 := RBMFakeBossApiAdapter.new()
	api2.configure_publish_response({"ok": false, "error_kind": "http_4xx", "http_status": 403, "server_error_kind": "boss_blocked", "server_blocked_word": "", "message": "リクエストエラー (HTTP 403)"})
	var publisher2 := _publisher(auth, api2)
	_schedule_ticket_success(auth)
	assert_false(await publisher2.publish(_cleared_draft()))
	assert_eq(publisher2.last_error_kind(), "boss_blocked")
	assert_eq(publisher2.last_error_message(), "リクエストエラー (HTTP 403)")

# --- 作者のアカウントの画像（2026-12-07） ---------------------------------------------
const AVATAR_TEST_DIR := "user://test_publisher_author_avatar"

func _clear_avatar_dir() -> void:
	var stats_dir := ProjectSettings.globalize_path(AVATAR_TEST_DIR + "/account_stats")
	for f in DirAccess.get_files_at(stats_dir):
		DirAccess.remove_absolute(stats_dir + "/" + f)
	DirAccess.remove_absolute(stats_dir)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(AVATAR_TEST_DIR))

func test_publish_sends_the_account_picture() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing(AVATAR_TEST_DIR + "/stages")
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	var publisher := _publisher(auth, api)
	_schedule_ticket_success(auth)
	assert_true(await publisher.publish(_cleared_draft()))
	assert_eq(str(api.publish_calls[0].get("author_avatar", "?")), RBMAvatar.DEFAULT, "no picture chosen: the default icon (empty)")
	RBMAccountStats.new(RBMDefeatRecord.LOCAL_ACCOUNT).set_avatar("gentleman")
	_schedule_ticket_success(auth)
	assert_true(await publisher.publish(_cleared_draft(), "fake-boss-id"))
	assert_eq(str(api.publish_calls[1].get("author_avatar", "")), "gentleman")
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	_clear_avatar_dir()

func test_sync_author_avatar_sends_the_picture_with_a_ticket_without_touching_the_publish_state() -> void:
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	api.configure_set_author_avatar_response({"ok": true, "updated": 3})
	var publisher := _publisher(auth, api)
	watch_signals(publisher)
	_schedule_ticket_success(auth)
	assert_true(await publisher.sync_author_avatar("musha"))
	assert_eq(api.set_author_avatar_calls.size(), 1)
	assert_eq(str(api.set_author_avatar_calls[0].author_avatar), "musha")
	assert_false(str(api.set_author_avatar_calls[0].ticket).is_empty())
	assert_eq(publisher.current_state(), RBMBossPublisher.PublishState.IDLE, "the creator's publish status is not changed")
	assert_signal_not_emitted(publisher, "publish_failed")
	api.configure_set_author_avatar_response({"ok": false, "error_kind": "network_error"})
	_schedule_ticket_success(auth)
	assert_false(await publisher.sync_author_avatar("Not Valid"))
	assert_eq(str(api.set_author_avatar_calls[1].author_avatar), RBMAvatar.DEFAULT, "an unknown picture is sent as the default")
	assert_signal_not_emitted(publisher, "publish_failed")

func test_sync_author_avatar_without_steam_sends_nothing() -> void:
	var auth := _ready_steam_auth(false, false)
	var api := RBMFakeBossApiAdapter.new()
	var publisher := _publisher(auth, api)
	assert_false(await publisher.sync_author_avatar("musha"))
	assert_eq(api.set_author_avatar_calls.size(), 0)

# 2026-12-08 ユーザー「アカウント名は作者名にも使おう」: 公開する時の作者名は今のアカウントページの名前（空＝無名）。
# 名前を変えたら、公開したボスの作者名もサーバーで書き換える（set-author-avatar に author_name を付ける）。

func test_publish_sends_the_account_name_as_the_author() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing(AVATAR_TEST_DIR + "/stages")
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	var publisher := _publisher(auth, api)
	var draft := _cleared_draft()
	_schedule_ticket_success(auth)
	assert_true(await publisher.publish(draft))
	var first: Dictionary = api.publish_calls[0].payload
	assert_eq(str(first.author_name), "", "no name chosen yet: unnamed (shown as 無名)")
	RBMAccountStats.new(RBMDefeatRecord.LOCAL_ACCOUNT).set_player_name("  竜使いカサ  ")
	_schedule_ticket_success(auth)
	assert_true(await publisher.publish(draft, "fake-boss-id"))
	var second: Dictionary = api.publish_calls[1].payload
	assert_eq(str(second.author_name), "竜使いカサ")
	assert_eq(str((second.draft_fields as Dictionary).author_name), "竜使いカサ", "the copy inside the boss data matches")
	assert_eq(draft.author_name, "", "the draft itself is not changed (no unsaved change, clear check untouched)")
	assert_true(draft.is_clear_check_currently_valid())
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	_clear_avatar_dir()

func test_sync_author_profile_sends_the_name_and_reports_whether_the_server_saved_it() -> void:
	var auth := _ready_steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	var publisher := _publisher(auth, api)
	api.configure_set_author_avatar_response({"ok": true, "updated": 2, "author_name_saved": true})
	_schedule_ticket_success(auth)
	var saved: Dictionary = await publisher.sync_author_profile("musha", " 名前 ")
	assert_eq([saved.ok, saved.name_saved, saved.blocked_word], [true, true, ""])
	assert_eq(str(api.set_author_avatar_calls[0].author_name), "名前", "the name is cleaned before sending")
	# 名前に対応する前のサーバー（author_name_saved を返さない）: 画像は届いたが名前は届いていない
	api.configure_set_author_avatar_response({"ok": true, "updated": 2})
	_schedule_ticket_success(auth)
	var old_server: Dictionary = await publisher.sync_author_profile("musha", "名前")
	assert_eq([old_server.ok, old_server.name_saved], [true, false])
	# 名前を送らない時
	_schedule_ticket_success(auth)
	var no_name: Dictionary = await publisher.sync_author_profile("musha")
	assert_null(api.set_author_avatar_calls[2].author_name, "no name: the field is not sent")
	assert_false(no_name.name_saved)
	# 断る言葉: サーバーの 400 の理由と言葉を返す
	api.configure_set_author_avatar_response({"ok": false, "error_kind": "http_4xx", "server_error_kind": "blocked_word", "server_blocked_word": "porn"})
	_schedule_ticket_success(auth)
	var blocked: Dictionary = await publisher.sync_author_profile("musha", "porn king")
	assert_eq([blocked.ok, blocked.name_saved, blocked.blocked_word], [false, false, "porn"])
