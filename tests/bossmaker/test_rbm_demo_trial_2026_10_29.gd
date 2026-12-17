extends GutTest
## 体験版の仕上げ（2026-10-29 ユーザー確定）:
## - オンラインで挑戦できる異なるボスは累計15体まで（数えて断るのはサーバー。ゲームは新しいボスだけサーバーの受付を
##   待ってから戦闘を始める。挑戦済みは待たない。通信できなければ始めない。ローカルのボス・製品版は関係しない）
## - 初めての起動だけの歓迎画面 →「はじめる」→ ガイド（別の画面。同時に出さない。2回目以降は自動で出さない）
## - ガイドは実際のゲームの画面（日本語・英語）に番号の枠を重ね、番号の説明を下に並べる（2026-12-08 からボスの作り方の
##   ページも。体験版は SIMPLE だけの8ページ、製品版は SIMPLE と HARDCORE の11ページ。2026-12-09 にボス作成の中の画面の
##   詳しいページを足して、体験版16ページ・製品版20ページ）
## 本物の Steam・Supabase には触れない（偽の Steam・偽のサーバー RBMFakeBossApiAdapter）。サーバーの決まりは
## supabase/functions/demo-challenge-status の deno テストで試す。
const TEST_ROOT := "user://test_rbm_demo_trial_2026_10_29"
const ACCOUNT_A := "76561198000000001"
var _tmp_steam_appid_path := "user://test_steam_dev_appid_demo_trial.local.txt"

func before_each() -> void:
	RBMEdition.reset_for_testing()
	_remove_recursive(TEST_ROOT)
	_remove_recursive(RBMEdition.demo_root())
	DirAccess.remove_absolute(RBMDemoGuide.seen_path())  # 製品版のガイドを閉じた印（テスト用の置き場）も残さない
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_ROOT + "/stages")

func after_each() -> void:
	RBMEdition.reset_for_testing()
	RBMLocale.set_locale("ja")
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	RBMSteamConfig.set_local_dev_app_id_path_for_testing("")
	_remove_recursive(TEST_ROOT)
	_remove_recursive(RBMEdition.demo_root())
	DirAccess.remove_absolute(RBMDemoGuide.seen_path())
	DirAccess.remove_absolute(_tmp_steam_appid_path)
	await get_tree().process_frame

func _remove_recursive(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for d in DirAccess.get_directories_at(path):
		_remove_recursive(path.path_join(d))
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)

func _steam_auth() -> RBMSteamAuth:
	RBMSteamConfig.set_local_dev_app_id_path_for_testing(_tmp_steam_appid_path)
	var file := FileAccess.open(_tmp_steam_appid_path, FileAccess.WRITE)
	file.store_string("480")
	file.close()
	var fake := RBMFakeSteamAdapter.new()
	fake.configure_available()
	fake.configure_logged_on(true, int(ACCOUNT_A), "Tester")
	var auth := RBMSteamAuth.new()
	auth.set_adapter_for_testing(fake)
	add_child_autoqfree(auth)
	auth.initialize()
	auth.state_changed.connect(func(state):
		if state == RBMSteamAuth.AuthState.REQUESTING:
			_answer_ticket.call_deferred(auth))
	return auth

func _answer_ticket(auth: RBMSteamAuth) -> void:
	if not is_instance_valid(auth):
		return
	var fake := auth.adapter_for_testing() as RBMFakeSteamAdapter
	fake.fire_ticket_response(fake.last_issued_handle(), RBMFakeSteamAdapter.RESULT_OK, 3, PackedByteArray([1, 2, 3]))

func _draft() -> RBMCreatorDraft:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = "体験版の挑戦テストボス"
	draft.appearance_id = "appearance_dragon"
	draft.hp = 9999
	draft.atk = 1
	draft.spd = 1
	draft.add_party_character("hero")
	draft.add_skill({"name": "QA", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	return draft

## 挑戦画面（体験版かどうかは先に決める。オンライン一覧の上の札は作る時に決まるため）。api は偽のサーバー。
func _setup(demo: bool) -> Dictionary:
	RBMEdition.set_demo_for_testing(demo)
	var auth := _steam_auth()
	var api := RBMFakeBossApiAdapter.new()
	api.demo_limit_enabled = demo
	add_child_autofree(api)
	var recorder := RBMOnlineChallengeRecorder.new()
	add_child_autofree(recorder)
	recorder.set_steam_auth_for_testing(auth)
	recorder.set_api_adapter_for_testing(api)
	var browse_api := RBMFakeBossApiAdapter.new()
	add_child_autofree(browse_api)
	var entry := RBMChallengeEntry.new()
	entry.set_online_api_adapter_for_testing(browse_api)
	entry.set_online_recorder_for_testing(recorder)
	entry.set_defeat_record_for_testing(RBMDefeatRecord.new(ACCOUNT_A, RBMFakeSteamCloud.new()))
	add_child_autofree(entry)
	entry.enter_challenge()
	entry._last_browse_was_online = true
	return {"entry": entry, "api": api}

## オンラインのボスを選んで「挑戦する」。戦闘が始まったかを返す。
func _challenge(s: Dictionary, boss_id: String) -> bool:
	var entry: RBMChallengeEntry = s.entry
	entry._battle_view.visible = false
	entry._online_list_view._summaries[boss_id] = {"unique_challengers": 3, "unique_clearers": 1}
	entry._on_online_boss_selected(boss_id, _draft(), "体験版の挑戦テストボス", "")
	entry._confirm_view._on_challenge_pressed()
	await wait_process_frames(12)
	return entry._battle_view.visible

func _notice_visible(s: Dictionary) -> bool:
	var dialog: AcceptDialog = (s.entry as RBMChallengeEntry)._demo_dialog
	return dialog != null and dialog.visible

func _close_notice(s: Dictionary) -> void:
	var dialog: AcceptDialog = (s.entry as RBMChallengeEntry)._demo_dialog
	if dialog != null:
		dialog.hide()

# ---------------------------------------------------------------------------
# オンライン挑戦 15体
# ---------------------------------------------------------------------------

func test_a_new_boss_starts_after_the_server_accepts_it_and_the_attempt_is_sent_once() -> void:
	var s := _setup(true)
	var api: RBMFakeBossApiAdapter = s.api
	assert_true(await _challenge(s, "boss-1"), "the server accepted: the battle starts")
	assert_eq(api.record_attempt_calls.size(), 1, "the attempt sent before the battle is reused (not sent twice)")
	assert_eq(api.demo_challenged_ids, ["boss-1"])
	var entry: RBMChallengeEntry = s.entry
	assert_eq(entry._demo_status.get("used"), 1)
	assert_eq((entry._online_list_view.find_child("DemoChallengeCountLabel", true, false) as Label).text, tr("オンライン挑戦　%d / %d体") % [1, 15])

func test_re_challenging_the_same_boss_never_uses_another_slot() -> void:
	var s := _setup(true)
	var api: RBMFakeBossApiAdapter = s.api
	for i in range(3):
		assert_true(await _challenge(s, "boss-1"))
	assert_eq(api.demo_challenged_ids.size(), 1, "the same boss is counted once")
	assert_true(await _challenge(s, "boss-2"))
	assert_eq(api.demo_challenged_ids.size(), 2)

func test_at_15_a_new_boss_shows_the_notice_and_no_battle_but_the_15_stay_open() -> void:
	var s := _setup(true)
	var api: RBMFakeBossApiAdapter = s.api
	for i in range(15):
		api.demo_challenged_ids.append("old-%d" % i)
	assert_false(await _challenge(s, "boss-new"), "the 16th new boss does not start")
	assert_true(_notice_visible(s), "the trial notice is shown")
	var text: String = (s.entry as RBMChallengeEntry)._demo_dialog.dialog_text
	for line in ["体験版で新しく挑戦できるボスは15体までです", "挑戦済みのボスには何度でも再挑戦できます", "製品版では、さらに多くのボスに挑戦できます"]:
		assert_true(text.contains(tr(line)), line)
	assert_eq(api.demo_challenged_ids.size(), 15)
	_close_notice(s)
	assert_true(await _challenge(s, "old-3"), "an already-challenged boss can still be challenged")
	assert_eq(api.demo_challenged_ids.size(), 15)
	# 挑戦済みの15体を全部読んだ後（一覧を開いた時）は、新しいボスはサーバーへ送らずに案内を出す
	await (s.entry as RBMChallengeEntry)._refresh_demo_challenge_status()
	_close_notice(s)
	var calls := api.record_attempt_calls.size()
	assert_false(await _challenge(s, "boss-new-2"))
	assert_true(_notice_visible(s))
	assert_eq(api.record_attempt_calls.size(), calls, "known to be at 15: no request for a new boss")
	_close_notice(s)
	assert_true(await _challenge(s, "old-9"), "and a known challenged boss starts without asking")

func test_without_a_connection_a_new_boss_does_not_start_and_uses_no_slot() -> void:
	var s := _setup(true)
	var api: RBMFakeBossApiAdapter = s.api
	api.network_down = true
	assert_false(await _challenge(s, "boss-1"))
	assert_true(_notice_visible(s))
	assert_eq(api.demo_challenged_ids.size(), 0)
	_close_notice(s)
	api.network_down = false
	assert_true(await _challenge(s, "boss-1"), "retrying after the connection is back works and counts once")
	assert_eq(api.demo_challenged_ids.size(), 1)

func test_the_status_shows_unknown_when_it_cannot_be_read_never_zero() -> void:
	var s := _setup(true)
	var entry: RBMChallengeEntry = s.entry
	var api: RBMFakeBossApiAdapter = s.api
	api.demo_status_down = true
	await entry._refresh_demo_challenge_status()
	assert_eq((entry._online_list_view.find_child("DemoChallengeCountLabel", true, false) as Label).text, tr("オンライン挑戦　? / %d体") % 15)
	assert_eq((entry._online_list_view.find_child("DemoChallengeNoteLabel", true, false) as Label).text, tr("通信できないため、残りの数を確認できません"))
	api.demo_status_down = false
	for i in range(15):
		api.demo_challenged_ids.append("old-%d" % i)
	await entry._refresh_demo_challenge_status()
	assert_eq((entry._online_list_view.find_child("DemoChallengeCountLabel", true, false) as Label).text, tr("オンライン挑戦　%d / %d体") % [15, 15])
	assert_eq((entry._online_list_view.find_child("DemoChallengeNoteLabel", true, false) as Label).text, tr("挑戦済みのボスには引き続き挑戦できます"))

func test_local_bosses_are_not_gated_or_counted() -> void:
	var s := _setup(true)
	var entry: RBMChallengeEntry = s.entry
	var api: RBMFakeBossApiAdapter = s.api
	var saved := RBMLocalStageRepository.save_new(_draft())
	entry._last_browse_was_online = false
	entry._confirm_view.open(str(saved.get("stage_id", "")), _draft())
	entry._confirm_view._on_challenge_pressed()
	await wait_process_frames(12)
	assert_true(entry._battle_view.visible)
	assert_eq(api.record_attempt_calls.size(), 0)
	assert_eq(api.demo_challenged_ids.size(), 0)

func test_the_full_version_has_no_limit_no_meter_and_no_waiting() -> void:
	var s := _setup(false)
	var api: RBMFakeBossApiAdapter = s.api
	var entry: RBMChallengeEntry = s.entry
	assert_null(entry._online_list_view.find_child("DemoChallengeMeter", true, false), "no trial meter in the full version")
	for i in range(20):
		assert_true(await _challenge(s, "boss-%d" % i))
	assert_false(_notice_visible(s))
	assert_eq(api.demo_challenged_ids.size(), 0)

# ---------------------------------------------------------------------------
# 歓迎画面 → ガイド
# ---------------------------------------------------------------------------

func test_first_run_shows_welcome_then_the_guide_and_never_again() -> void:
	RBMEdition.set_demo_for_testing(true)
	var root := RBMGameRoot.new()
	add_child_autofree(root)
	await get_tree().process_frame
	var welcome := root.find_child("DemoWelcome", true, false) as RBMDemoWelcome
	var guide := root.find_child("DemoGuide", true, false) as RBMDemoGuide
	assert_not_null(welcome)
	root._on_boot_completed_for_edition()
	assert_true(welcome.visible, "the welcome screen comes first")
	assert_false(guide.visible, "the guide is not shown at the same time")
	assert_eq((welcome.find_child("DemoWelcomeTitle", true, false) as Label).text, tr("ようこそ！"))
	assert_eq((welcome.find_child("DemoWelcomeGameName", true, false) as Label).text, "Makers & Challengers")
	(welcome.find_child("DemoWelcomeStartButton", true, false) as Button).pressed.emit()
	assert_false(welcome.visible)
	assert_true(guide.visible, "the guide opens right after Start")
	assert_eq(guide.current_page(), 0)
	assert_true(RBMDemoWelcome.was_seen())
	assert_true(RBMDemoGuide.was_seen(), "even if the game is closed during the guide, it is not auto-shown again")
	guide.close_guide()
	# 2回目の起動
	var root2 := RBMGameRoot.new()
	add_child_autofree(root2)
	await get_tree().process_frame
	root2._on_boot_completed_for_edition()
	assert_false((root2.find_child("DemoWelcome", true, false) as Control).visible)
	assert_false((root2.find_child("DemoGuide", true, false) as Control).visible)
	assert_not_null(root2.find_child("DemoGuideButton", true, false), "the guide button stays")

## 2026-11-05: ホームで言語を切り替えると、ホームの「ガイド」・ガイドの固定の文字（見出し・前へ・次へ・閉じる）・
## 歓迎画面も今の言語になる（以前は作った時の言語のまま残った。英語で起動→日本語でも、日本語で起動→英語でも）。
func test_switching_the_language_relabels_the_guide_button_guide_and_welcome_both_ways() -> void:
	RBMEdition.set_demo_for_testing(true)
	for boot in ["ja", "en"]:
		RBMLocale.set_locale(boot)
		var root := RBMGameRoot.new()
		add_child_autofree(root)
		await get_tree().process_frame
		var other := "en" if boot == "ja" else "ja"
		RBMLocale.set_locale(other)
		await get_tree().process_frame
		var english := other == "en"
		assert_eq((root.find_child("DemoGuideButton", true, false) as Button).text, "Guide" if english else "ガイド", boot + "→" + other)
		var guide := root.find_child("DemoGuide", true, false) as RBMDemoGuide
		assert_eq((guide.find_child("DemoGuideCaption", true, false) as Label).text, "Trial Guide" if english else "体験版ガイド")
		assert_eq((guide.find_child("DemoGuidePrevButton", true, false) as Button).text, "Previous" if english else "前へ")
		assert_eq((guide.find_child("DemoGuideNextButton", true, false) as Button).text, "Next" if english else "次へ")
		assert_eq((guide.find_child("DemoGuideCloseButton", true, false) as Button).text, "Close" if english else "閉じる")
		assert_eq((guide.find_child("DemoGuideTitle", true, false) as Label).text, "How to Battle" if english else "戦闘の遊び方")
		assert_eq((guide.find_child("DemoGuideSection_make", true, false) as Button).text, "Making Bosses" if english else "ボスの作り方")
		var welcome := root.find_child("DemoWelcome", true, false) as RBMDemoWelcome
		assert_eq((welcome.find_child("DemoWelcomeTitle", true, false) as Label).text, "Welcome!" if english else "ようこそ！")
		assert_eq((welcome.find_child("DemoWelcomeStartButton", true, false) as Button).text, "Start" if english else "はじめる")

## 2026-12-08: 製品版のガイド（見出しの上は「ガイド」、部は SIMPLE・HARDCORE の作り方）も、言語を切り替えると今の言語になる。
func test_switching_the_language_relabels_the_full_version_guide() -> void:
	for boot in ["ja", "en"]:
		RBMLocale.set_locale(boot)
		var root := RBMGameRoot.new()
		add_child_autofree(root)
		await get_tree().process_frame
		var other := "en" if boot == "ja" else "ja"
		RBMLocale.set_locale(other)
		await get_tree().process_frame
		var english := other == "en"
		assert_eq((root.find_child("DemoGuideButton", true, false) as Button).text, "Guide" if english else "ガイド", boot + "→" + other)
		var guide := root.find_child("DemoGuide", true, false) as RBMDemoGuide
		assert_eq((guide.find_child("DemoGuideCaption", true, false) as Label).text, "Guide" if english else "ガイド")
		assert_eq((guide.find_child("DemoGuideSection_make", true, false) as Button).text, "Making SIMPLE" if english else "SIMPLE の作り方")
		assert_eq((guide.find_child("DemoGuideSection_hard", true, false) as Button).text, "Making HARDCORE" if english else "HARDCORE の作り方")
		assert_null(guide.find_child("DemoGuideSection_trial", true, false), "no trial part in the full version")

## 2026-11-05: 製品版の「体験版から引き継ぐ」と確認の「引き継ぐ／あとで」も、言語を切り替えると今の言語になる。
func test_switching_the_language_relabels_the_carry_over_button_and_confirmation() -> void:
	for boot in ["ja", "en"]:
		RBMLocale.set_locale(boot)
		var root := RBMGameRoot.new()
		add_child_autofree(root)
		await get_tree().process_frame
		var other := "en" if boot == "ja" else "ja"
		RBMLocale.set_locale(other)
		await get_tree().process_frame
		var english := other == "en"
		assert_eq((root.find_child("DemoCarryOverButton", true, false) as Button).text, "Carry Over from Trial" if english else "体験版から引き継ぐ", boot + "→" + other)
		var dialog := root.find_child("DemoCarryOverConfirmation", true, false) as ConfirmationDialog
		assert_eq(dialog.ok_button_text, "Carry Over" if english else "引き継ぐ")
		assert_eq(dialog.cancel_button_text, "Later" if english else "あとで")
		# 2026-11-24: 題名（無いと Godot の既定の英語「Please Confirm...」）と本文も今の言語（本文は翻訳表のキーと改行が違って日本語のままだった）
		assert_eq(dialog.title, "Carry Over from Trial" if english else "体験版から引き継ぐ")
		var body: String = root._carry_over_text({"stages": 2})
		if english:
			assert_true(body.begins_with("Trial data was found. Carry over 2 saved boss battles"), body)
		else:
			assert_true(body.begins_with("体験版のデータが見つかりました。保存したボス戦2体"), body)

## 2026-11-05: 体験版のホームのボス作成のカードは HARDCORE の札を残し（製品版で遊べると知らせる）、横に「製品版で解放」を添える。
## 製品版のカードは今までどおり（添え書きなし・札は普通の濃さ）。
func test_the_demo_home_card_keeps_hardcore_with_a_full_version_note_and_the_full_version_is_unchanged() -> void:
	for demo in [true, false]:
		RBMEdition.set_demo_for_testing(demo)
		RBMLocale.set_locale("ja")
		var root := RBMGameRoot.new()
		add_child_autofree(root)
		await get_tree().process_frame
		var tag := root.find_child("HardcoreTag", true, false) as Label
		assert_not_null(tag, "HARDCORE stays on the card")
		assert_eq(tag.text, "HARDCORE")
		var note := root.find_child("HardcoreFullVersionNote", true, false) as Label
		if demo:
			assert_not_null(note)
			assert_eq(note.text, "製品版で解放")
			assert_lt(tag.modulate.a, 1.0, "the tag is shown quieter in the trial")
			assert_gt(note.position.x, tag.position.x + tag.get_combined_minimum_size().x, "the note sits right of the tag")
			RBMLocale.set_locale("en")
			await get_tree().process_frame
			assert_eq(note.text, "Available in Full Version")
		else:
			assert_null(note)
			assert_eq(tag.modulate.a, 1.0)

func test_the_full_version_has_no_welcome_screen() -> void:
	var root := RBMGameRoot.new()
	add_child_autofree(root)
	await get_tree().process_frame
	assert_null(root.find_child("DemoWelcome", true, false))
	root._on_boot_completed_for_edition()
	assert_false(RBMDemoWelcome.was_seen())
	# 2026-12-08: 製品版にもガイドを置くが、自動では開かない（ホーム左上の「ガイド」から開く）
	var guide := root.find_child("DemoGuide", true, false) as RBMDemoGuide
	assert_not_null(guide)
	assert_false(guide.visible, "the full version never opens the guide by itself")
	assert_false(RBMDemoGuide.was_seen())
	(root.find_child("DemoGuideButton", true, false) as Button).pressed.emit()
	assert_true(guide.visible)
	assert_eq(guide.current_page(), 0)

# ---------------------------------------------------------------------------
# ガイド
# ---------------------------------------------------------------------------

## 2026-12-08: ボスの作り方のページを足した（体験版は SIMPLE だけの8ページ、製品版は SIMPLE と HARDCORE の11ページ）。
## どのページも、その言語の本物の画面・2〜3個の番号の枠（画像の上）・番号の説明があり、説明はボタンの上に収まる
## （説明が長いページは画像を小さくして入れる）。
func test_every_guide_page_has_a_real_screenshot_numbered_frames_and_fitting_text_in_both_editions_and_languages() -> void:
	for demo in [true, false]:
		RBMEdition.set_demo_for_testing(demo)
		var count := RBMDemoGuide.pages().size()
		# 2026-12-09: ボス作成の中の画面の詳しいページ（行動の作り方・指定行動・覚醒2・ステータス編集3・挑戦設定、製品版は HARDCORE の追加の行動も）を足した
		assert_eq(count, 16 if demo else 20)
		for locale in ["ja", "en"]:
			RBMLocale.set_locale(locale)
			var guide := RBMDemoGuide.new()
			guide.size = Vector2(1280, 720)
			add_child_autofree(guide)
			guide.open_guide()
			for page in range(count):
				var label := "%s %s page %d" % ["demo" if demo else "full", locale, page + 1]
				var path := RBMDemoGuide.image_path(page, locale)
				assert_true(path.ends_with("_%s.png" % locale), "%s has its own screenshot: %s" % [label, path])
				assert_true(ResourceLoader.exists(path), path)
				var image: TextureRect = guide.find_child("DemoGuideImage", true, false)
				assert_not_null(image.texture)
				var rect := guide.image_rect()
				assert_gte(rect.size.x, 760.0, "the screenshot stays large (%s: %d x %d px)" % [label, rect.size.x, rect.size.y])
				var marks: int = (RBMDemoGuide.pages()[page]["marks"] as Array).size()
				assert_between(marks, 2, 4, "2-4 numbered frames (4 on the detailed creator pages, 2026-12-09)")
				assert_eq((RBMDemoGuide.pages()[page]["lines"] as Array).size(), marks, "one numbered line per frame")
				for i in range(marks):
					var frame := guide.find_child("DemoGuideMark%d" % (i + 1), true, false) as Control
					assert_not_null(frame)
					assert_true(rect.grow(1).encloses(Rect2(frame.position, frame.size)), "%s frame %d stays on the screenshot" % [label, i + 1])
					assert_not_null(guide.find_child("DemoGuideLineBadge%d" % (i + 1), true, false), "each frame has its numbered line")
				await get_tree().process_frame
				var body := guide.find_child("DemoGuideBody", true, false) as Control
				var last := body.get_child(body.get_child_count() - 1) as Control
				var buttons_top := (guide.find_child("DemoGuideCloseButton", true, false) as Control).get_global_rect().position.y
				assert_true(last.get_global_rect().end.y <= buttons_top, "the text fits above the buttons (%s: %d > %d)" % [label, last.get_global_rect().end.y, buttons_top])
				assert_true(body.get_global_rect().position.y >= image.get_global_rect().end.y, "the text starts below the screenshot (%s)" % label)
				assert_eq((guide.find_child("DemoGuidePrevButton", true, false) as Button).disabled, page == 0)
				assert_eq((guide.find_child("DemoGuideNextButton", true, false) as Button).disabled, page == count - 1)
				assert_eq((guide.find_child("DemoGuidePage", true, false) as Label).text, "%d / %d" % [page + 1, count])
				if page < count - 1:
					(guide.find_child("DemoGuideNextButton", true, false) as Button).pressed.emit()
			guide.close_guide()

## 下の部のボタン: 押すとその部の最初のページへ。今の部のボタンは水色の枠。ボタンは前へ・次へ・閉じるに重ならない。
func test_the_section_buttons_jump_to_each_part_and_mark_the_current_one() -> void:
	for demo in [true, false]:
		RBMEdition.set_demo_for_testing(demo)
		for locale in ["ja", "en"]:
			RBMLocale.set_locale(locale)
			var guide := RBMDemoGuide.new()
			guide.size = Vector2(1280, 720)
			add_child_autofree(guide)
			guide.open_guide()
			var ids: Array = RBMDemoGuide.sections().map(func(s): return str(s[0]))
			assert_eq(ids, ["play", "make", "trial"] if demo else ["play", "make", "hard", "online"])
			var prev_left := (guide.find_child("DemoGuidePrevButton", true, false) as Control).get_global_rect().position.x
			var last_right := 0.0
			for id in ids:
				var b := guide.find_child("DemoGuideSection_%s" % id, true, false) as Button
				assert_not_null(b, id)
				assert_gte(b.get_global_rect().position.x, last_right, "the section buttons do not overlap")
				last_right = b.get_global_rect().end.x
				assert_lte(b.get_combined_minimum_size().x, b.size.x + 0.5, "%s %s: the label fits" % [locale, id])
				b.pressed.emit()
				assert_eq(guide.current_page(), RBMDemoGuide.first_page_of(id))
				assert_eq(str(RBMDemoGuide.pages()[guide.current_page()]["section"]), id)
				for other in ids:
					var o := guide.find_child("DemoGuideSection_%s" % other, true, false) as Button
					var edge := (o.get_theme_stylebox("normal") as StyleBoxFlat).border_color
					assert_eq(edge == RBMChallengeListStyle.ACCENT, other == id, "%s: only the current part is highlighted (%s)" % [id, other])
			assert_lt(last_right, prev_left, "the section buttons stay left of Previous")
			guide.close_guide()

## 体験版のガイドは SIMPLE の作り方だけ（HARDCORE のページ・生き残る勝利条件の説明は無い）。製品版は HARDCORE の作り方も。
func test_the_trial_guide_explains_only_simple_creation_and_the_full_guide_adds_hardcore() -> void:
	RBMEdition.set_demo_for_testing(true)
	var demo_titles: Array = RBMDemoGuide.pages().map(func(p): return str(p["title"]))
	for step in ["STEP1", "STEP2", "STEP3", "STEP4", "STEP5"]:
		assert_true(demo_titles.any(func(t): return t.begins_with(step)), "trial: " + step)
	assert_false(demo_titles.any(func(t): return t.begins_with("HARDCORE")), "trial: no HARDCORE pages")
	RBMEdition.set_demo_for_testing(false)
	var full_titles: Array = RBMDemoGuide.pages().map(func(p): return str(p["title"]))
	for step in ["STEP1", "STEP2", "STEP3", "STEP4", "STEP5", "HARDCORE ①", "HARDCORE ②", "HARDCORE ③", "HARDCORE ④"]:
		assert_true(full_titles.any(func(t): return t.begins_with(step)), "full: " + step)
	assert_false(full_titles.has("体験版でできること"), "full: no trial page")
	var text := ""
	for page in RBMDemoGuide.pages():
		text += " ".join(page["lines"]) + " ".join(page["notes"])
	for expected in ["SIMPLE", "HARDCORE", "ターンごと", "条件で分岐", "指定ターンを生き残る", "ボスを撃破する"]:
		assert_true(text.contains(expected), "full: " + expected)

## ガイドの文（見出し・説明・補足・部の名前）は全部、英語の訳がある（英語の画面に日本語が残らない）。
func test_every_guide_text_has_an_english_translation() -> void:
	RBMLocale.set_locale("en")
	for demo in [true, false]:
		RBMEdition.set_demo_for_testing(demo)
		var texts: Array = []
		for page in RBMDemoGuide.pages():
			texts.append(str(page["title"]))
			texts.append_array(page["lines"])
			texts.append_array(page["notes"])
		for s in RBMDemoGuide.sections():
			texts.append(str(s[1]))
		texts.append("体験版ガイド" if demo else "ガイド")
		for t in texts:
			var english := TranslationServer.translate(str(t))
			assert_ne(english, str(t), "translated: " + str(t))
			assert_false(_has_japanese(english), "no Japanese left: " + english)

func _has_japanese(text: String) -> bool:
	for i in range(text.length()):
		var c := text.unicode_at(i)
		if (c >= 0x3040 and c <= 0x30ff) or (c >= 0x4e00 and c <= 0x9fff) or (c >= 0xff01 and c <= 0xff5e and c != 0xff0b):
			return true
	return false

func test_the_guide_explains_the_trial_limits_that_exist() -> void:
	RBMEdition.set_demo_for_testing(true)
	var text := ""
	for page in RBMDemoGuide.pages():
		text += " ".join(page["lines"]) + " ".join(page["notes"])
	for expected in ["15体", "何度でも", "5体", "2体", "4種類", "HARDCORE", "同じPCの製品版"]:
		assert_true(text.contains(expected), expected)
	assert_false(text.contains("Steam Cloud"), "no promise of an unimplemented feature")
	assert_false(text.contains("生き残る"), "the HARDCORE-only survival victory is not explained in the trial")

# ---------------------------------------------------------------------------
# 2026-10-30: 体験版は HARDCORE のボスに挑戦できないので、挑戦の画面に空の HARDCORE の区分を出さない（製品版は今までどおり）
# ---------------------------------------------------------------------------

func test_the_trial_hub_shows_only_simple_and_the_full_version_keeps_both() -> void:
	for locale in ["ja", "en"]:
		RBMLocale.set_locale(locale)
		for demo in [true, false]:
			RBMEdition.set_demo_for_testing(demo)
			var hub := RBMChallengeHubView.new()
			add_child_autofree(hub)
			var simple := hub.find_child("SimpleCategoryButton", true, false) as Control
			var label := "%s demo=%s" % [locale, demo]
			assert_not_null(simple, label)
			assert_eq(hub.find_child("HardcoreCategoryButton", true, false) == null, demo, "HARDCORE category card " + label)
			# 2026-12-15: 討伐記録は挑戦トップに出さない（アカウントページで見る。体験版の HARDCORE の数はそこでも出さない）
			assert_null(hub.find_child("DefeatRecordSimple", true, false), label)
			var bar := hub.find_child("PageBarButton", true, false) as Control
			if demo:
				# SIMPLE が横いっぱいに広がる（右端は帯の右端と同じ）
				assert_almost_eq(simple.position.x, bar.position.x, 0.5, label)
				assert_almost_eq(simple.get_rect().end.x, bar.get_rect().end.x, 0.5, label)
				var arrow := simple.find_child("Arrow", true, false) as Control
				assert_true(arrow.get_rect().end.x <= simple.size.x, "the arrow stays inside the wide card " + label)
			else:
				var hardcore := hub.find_child("HardcoreCategoryButton", true, false) as Control
				assert_eq(simple.size, hardcore.size, label)
				assert_almost_eq(hardcore.get_rect().end.x, bar.get_rect().end.x, 0.5, label)
			# 帯の「戻る」の言葉: 体験版は SIMPLE だけ
			hub.show_lower_page(false)
			assert_eq((bar as Button).text, str(TranslationServer.translate("SIMPLE に戻る") if demo else TranslationServer.translate("SIMPLE／HARDCORE に戻る")), label)

func test_the_trial_online_list_has_no_hardcore_switch_and_the_full_version_keeps_it() -> void:
	for locale in ["ja", "en"]:
		RBMLocale.set_locale(locale)
		for demo in [true, false]:
			RBMEdition.set_demo_for_testing(demo)
			var api := RBMFakeBossApiAdapter.new()
			add_child_autofree(api)
			var view := RBMOnlineBossListView.new()
			view.set_api_adapter_for_testing(api)
			add_child_autofree(view)
			var label := "%s demo=%s" % [locale, demo]
			assert_not_null(view.find_child("OnlineListModeAll", true, false), label)
			assert_not_null(view.find_child("OnlineListModeSimple", true, false), label)
			assert_eq(view.find_child("OnlineListModeHardcore", true, false) == null, demo, label)
			if demo:
				# 札（オンライン挑戦 ○ / 15体）と切り替えが重ならない
				var meter := view.find_child("DemoChallengeMeter", true, false) as Control
				var all := view.find_child("OnlineListModeAll", true, false) as Control
				assert_true(meter.get_rect().end.x <= all.get_rect().position.x, "meter and switches do not overlap " + label)
