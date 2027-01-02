extends GutTest
## 体験版の仕上げ（2026-10-29 ユーザー確定）:
## - オンラインで挑戦できる異なるボスは累計15体まで（数えて断るのはサーバー。ゲームは新しいボスだけサーバーの受付を
##   待ってから戦闘を始める。挑戦済みは待たない。通信できなければ始めない。ローカルのボス・製品版は関係しない）
## - 初めての起動: おしらせに手紙が届くだけで、歓迎の画面もガイドも自分からは開かない（2026-12-30 ユーザー決定。手紙は
##   test_rbm_welcome_letter_2026_12_30.gd）
## - ガイドは本の形（2026-12-30）。最初の見開きは、押すとそのページへ飛ぶもくじ。ほかは左右に見出し・文・本物の画面の切り抜き。
##   体験版は SIMPLE の作り方と体験版の説明（21見開き）、製品版は SIMPLE と HARDCORE の作り方・HAMALからの挑戦状（25見開き）
## 本物の Steam・Supabase には触れない（偽の Steam・偽のサーバー RBMFakeBossApiAdapter）。サーバーの決まりは
## supabase/functions/demo-challenge-status の deno テストで試す。
const TEST_ROOT := "user://test_rbm_demo_trial_2026_10_29"
const ACCOUNT_A := "76561198000000001"
var _tmp_steam_appid_path := "user://test_steam_dev_appid_demo_trial.local.txt"

func before_each() -> void:
	RBMEdition.reset_for_testing()
	_remove_recursive(TEST_ROOT)
	_remove_recursive(RBMEdition.demo_root())
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_ROOT + "/stages")

func after_each() -> void:
	RBMDeskFx.mode = ""
	RBMEdition.reset_for_testing()
	RBMLocale.set_locale("ja")
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	RBMSteamConfig.set_local_dev_app_id_path_for_testing("")
	_remove_recursive(TEST_ROOT)
	_remove_recursive(RBMEdition.demo_root())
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
	var dialog: RBMDesktopDialog = (s.entry as RBMChallengeEntry)._demo_dialog
	return dialog != null and dialog.visible

func _close_notice(s: Dictionary) -> void:
	var dialog: RBMDesktopDialog = (s.entry as RBMChallengeEntry)._demo_dialog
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
	assert_eq((entry._online_list_view.find_child("DemoChallengeNoteLabel", true, false) as Label).text, tr("残りの数は確認できません"))
	assert_string_contains(entry._online_list_view._demo_meter.tooltip_text, tr("通信できないため、残りの数を確認できません"))
	api.demo_status_down = false
	for i in range(15):
		api.demo_challenged_ids.append("old-%d" % i)
	await entry._refresh_demo_challenge_status()
	assert_eq((entry._online_list_view.find_child("DemoChallengeCountLabel", true, false) as Label).text, tr("オンライン挑戦　%d / %d体") % [15, 15])
	assert_eq((entry._online_list_view.find_child("DemoChallengeNoteLabel", true, false) as Label).text, tr("挑戦済みはまた遊べます"))
	assert_string_contains(entry._online_list_view._demo_meter.tooltip_text, tr("挑戦済みのボスには引き続き挑戦できます"))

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
# ホームとガイド
# ---------------------------------------------------------------------------

## 2026-12-30 ユーザー決定: 初めての起動でも、体験版も製品版も、歓迎の画面・ガイドは自分からは開かない（上の帯の「ガイド」から開く）。
func test_nothing_opens_by_itself_on_the_first_run_in_both_editions() -> void:
	for demo in [true, false]:
		RBMEdition.set_demo_for_testing(demo)
		var root := RBMGameRoot.new()
		add_child_autofree(root)
		await get_tree().process_frame
		root._on_boot_completed_for_edition()
		await wait_process_frames(5)
		var guide := root.find_child("DemoGuide", true, false) as RBMDemoGuide
		assert_not_null(guide)
		assert_false(guide.visible, "demo=%s: the guide never opens by itself" % demo)
		assert_null(root.find_child("DemoWelcome", true, false), "demo=%s: no welcome screen" % demo)
		(root.find_child("DemoGuideButton", true, false) as Button).pressed.emit()
		assert_true(guide.visible)
		assert_eq(guide.current_page(), 0, "it opens at the contents")
		guide.close_guide()

func _spread(guide: RBMDemoGuide) -> RBMGuideBook.Spread:
	return guide.find_child("DemoGuideSpread", true, false) as RBMGuideBook.Spread

## 2026-11-05: ホームで言語を切り替えると、ホームの「ガイド」・ガイドの固定の文字（題・見出しの札・前へ・次へ・とじる）も
## 今の言語になる（以前は作った時の言語のまま残った。英語で起動→日本語でも、日本語で起動→英語でも）。体験版も製品版も。
func test_switching_the_language_relabels_the_guide_button_and_the_guide_both_ways() -> void:
	for demo in [true, false]:
		RBMEdition.set_demo_for_testing(demo)
		for boot in ["ja", "en", "zh"]:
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
			assert_eq((guide.find_child("DemoGuidePrevButton", true, false) as Button).text, "Previous" if english else "前へ")
			assert_eq((guide.find_child("DemoGuideNextButton", true, false) as Button).text, "Next" if english else "次へ")
			assert_eq((guide.find_child("DemoGuideCloseButton", true, false) as Button).text, "Close" if english else "とじる")
			assert_eq(_spread(guide).title, "Contents" if english else "もくじ")
			var tabs := {"index": ["Contents", "もくじ"], "play": ["Challenge", "挑戦"], "make": ["Boss Creator", "ボス作成"]}
			tabs.merge({"trial": ["Trial", "体験版"]} if demo else {"hard": ["HARDCORE", "HARDCORE"]})
			for id in tabs:
				var tab := guide.find_child("DemoGuideSection_" + id, true, false) as RBMGuideBook.Sticker
				assert_eq(tab.words, tabs[id][0 if english else 1])
			assert_eq(guide.find_child("DemoGuideSection_trial", true, false) == null, not demo, "no trial part in the full version")

## 2026-11-05: 製品版の「体験版から引き継ぐ」と確認の「引き継ぐ／あとで」も、言語を切り替えると今の言語になる。
func test_switching_the_language_relabels_the_carry_over_button_and_confirmation() -> void:
	for boot in ["ja", "en", "zh"]:
		RBMLocale.set_locale(boot)
		var root := RBMGameRoot.new()
		add_child_autofree(root)
		await get_tree().process_frame
		var other := "en" if boot == "ja" else "ja"
		RBMLocale.set_locale(other)
		await get_tree().process_frame
		var english := other == "en"
		assert_eq((root.find_child("DemoCarryOverButton", true, false) as Button).text, "Carry Over from Trial" if english else "体験版から引き継ぐ", boot + "→" + other)
		var dialog := root.find_child("DemoCarryOverConfirmation", true, false) as RBMDesktopDialog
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
## 2026-12-21（ホーム 案A）: ホームの窓にはモードの札を出さない（製品版も）。HARDCORE が製品版で遊べることは、
## 「作り方を選ぶ」の札（製品版限定・製品版で利用できます）で知らせる。
func test_hardcore_is_announced_as_a_full_version_mode_on_the_mode_choice_only_in_the_trial() -> void:
	for demo in [true, false]:
		RBMEdition.set_demo_for_testing(demo)
		RBMLocale.set_locale("ja")
		var root := RBMGameRoot.new()
		add_child_autofree(root)
		await get_tree().process_frame
		assert_null(root.find_child("HardcoreTag", true, false), "the home windows carry no mode tags")
		root.creator_entry.enter_create()
		root.creator_entry._on_new_pressed()
		await get_tree().process_frame
		var card := root.creator_entry.find_child("ChooseAdvancedModeButton", true, false) as Button
		var tag := card.find_child("FullVersionOnlyTag", true, false) as Label
		assert_eq(card.disabled, demo)
		assert_eq(tag != null, demo)
		if demo:
			assert_eq(tag.text, "製品版限定")
			assert_eq((card.find_child("CtaLabel", true, false) as Label).text, "製品版で利用できます")

## 2027-01-01: 英語の札は文字が枠いっぱいで、紙の端まで届いていた。文字の左右に余白があり、右の端は下のボタンとそろう。
func test_the_full_version_tag_has_room_for_its_words_in_both_languages() -> void:
	RBMEdition.set_demo_for_testing(true)
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		var entry := RBMCreatorEntry.new()
		entry.size = Vector2(1280, 720)
		add_child_autofree(entry)
		await get_tree().process_frame
		entry._ensure_mode_choice_content_built()
		await get_tree().process_frame
		var tag := entry.find_child("FullVersionOnlyTag", true, false) as Label
		var words := tag.get_theme_font("font").get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag.get_theme_font_size("font_size")).x
		assert_true(tag.size.x >= words + 20.0, "%s: 札 %d に文字 %d" % [locale, tag.size.x, words])
		assert_almost_eq(tag.position.x + tag.size.x, RBMCreatorEntry.MODE_CARD_SIZE.x - 24.0, 0.5, "%s: 右の端" % locale)
	RBMLocale.set_locale("ja")

# ---------------------------------------------------------------------------
# ガイド
# ---------------------------------------------------------------------------

## 開いた本。1ページ＝見開きで、左右に見出し・文・本物の画面の切り抜きが並ぶ（最初のもくじは次のテスト）。どのページも左右の両方に
## 中身があり、絵か図が1つ以上あって、文も絵も自分の側の紙の中に収まる（紙の下・本の折り目・ボタンにかからない）。
func test_every_guide_spread_has_real_pictures_and_fits_on_its_pages_in_both_editions_and_languages() -> void:
	for demo in [true, false]:
		RBMEdition.set_demo_for_testing(demo)
		var count := RBMDemoGuide.pages().size()
		assert_eq(count, 22 if demo else 26)
		for locale in ["ja", "en", "zh"]:
			RBMLocale.set_locale(locale)
			var guide := RBMDemoGuide.new()
			guide.size = Vector2(1280, 720)
			add_child_autofree(guide)
			guide.open_guide()
			assert_eq(guide.current_page(), 0)
			assert_true((guide.find_child("DemoGuidePrevButton", true, false) as Button).disabled, "nothing before the contents")
			for page in range(1, count):
				(guide.find_child("DemoGuideNextButton", true, false) as Button).pressed.emit()
				await get_tree().process_frame
				assert_eq(guide.current_page(), page)
				var label := "%s %s page %d" % ["demo" if demo else "full", locale, page + 1]
				var pictures := 0
				for side in ["DemoGuideLeft", "DemoGuideRight"]:
					var area := guide.find_child(side, true, false) as Control
					var paper := Rect2(area.position, area.size)
					assert_true(RBMDemoGuide.BOOK.encloses(paper), "%s stays on the book" % side)
					assert_gt(area.get_child_count(), 0, "%s %s has something to read" % [label, side])
					var below := 0.0
					for block in area.get_children():
						var c := block as Control
						assert_gte(c.position.y, below - 0.5, "%s %s: %s does not overlap the one above" % [label, side, c.name])
						below = c.position.y if str(c.name).begins_with("DemoGuidePicture") else c.position.y + c.size.y
						assert_lte(c.position.x + c.size.x, area.size.x + 0.5, "%s %s: %s is not wider than the page" % [label, side, c.name])
						assert_lte(c.position.y + c.size.y, area.size.y + 0.5, "%s %s: %s is not lower than the page" % [label, side, c.name])
						if c is Label and str(c.name).begins_with("DemoGuideText"):
							var l := c as Label
							var font := l.get_theme_font("font")
							var px := l.get_theme_font_size("font_size")
							var rows := l.get_line_count()
							assert_almost_eq(l.size.y, rows * font.get_height(px) + (rows - 1) * RBMDemoGuide._line_spacing(px), 1.5, "%s %s: room for every line" % [label, c.name])
						if str(c.name).begins_with("DemoGuidePicture"):
							pictures += 1
							var texture := (c as TextureRect).texture
							assert_not_null(texture, c.name)
							assert_true(texture.resource_path.ends_with("_%s.png" % locale), "%s shows the screen in its own language: %s" % [label, texture.resource_path])
							assert_eq(c.size, texture.get_size(), "shown at the same size as the real screen")
						elif str(c.name).begins_with("DemoGuideDrawing"):
							pictures += 1
				assert_gte(pictures, 1, label + " has a picture")
				var spread := _spread(guide)
				assert_eq(spread.index, page, "the number printed on the page")
				assert_lte(RBMDesktop.font_at(24, true).get_string_size(spread.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x, RBMDemoGuide.LEFT_AREA.size.x, label + ": the title fits above the left page")
				assert_false((guide.find_child("DemoGuidePrevButton", true, false) as Button).disabled)
				assert_eq((guide.find_child("DemoGuideNextButton", true, false) as Button).disabled, page == count - 1)
			for button in ["Prev", "Close", "Next"]:
				assert_gte((guide.find_child("DemoGuide%sButton" % button, true, false) as Control).position.y, RBMDemoGuide.BOOK.end.y, "the buttons are below the book")
			guide.close_guide()

## 日本語の文は、言葉の途中で切らない（ひらがなから漢字・カタカナ・英数字へ変わる所か、句読点の後で切る）。英語はそのまま。
func test_guide_text_breaks_between_words_and_not_inside_them() -> void:
	var text := "毎ターン、ボスは「通常行動」から1つ選んで使います。"
	var wrapped := RBMDemoGuide.wrapped(text, 464, RBMDesktop.SIZE)
	assert_eq(wrapped.replace("\n", ""), text, "no character is lost")
	assert_eq(wrapped, "毎ターン、ボスは「通常行動」から1つ\n選んで使います。")
	assert_eq(RBMDemoGuide.wrapped("押すと場所が入れ替わります。使い方です。", 200, RBMDesktop.SIZE).count("入れ\n替"), 0)
	assert_eq(RBMDemoGuide.wrapped("Every turn the boss picks one.", 100, RBMDesktop.SIZE), "Every turn the boss picks one.")

## もくじ: どの行も、今の版にあるページを開き、そのページの番号が書いてある。名前と番号は重ならず、行どうしも重ならず、紙の中に収まる。
## 版にあるページは、続きのページ（前のページの続きとして読む物）のほかは、全部もくじから行ける。
func test_every_row_of_the_contents_jumps_to_its_page() -> void:
	for demo in [true, false]:
		RBMEdition.set_demo_for_testing(demo)
		for locale in ["ja", "en", "zh"]:
			RBMLocale.set_locale(locale)
			var guide := RBMDemoGuide.new()
			guide.size = Vector2(1280, 720)
			add_child_autofree(guide)
			guide.open_guide()
			var names: Array = guide.find_children("GuideIndex_*", "Button", true, false).map(func(b): return str(b.name))
			assert_eq(names.size(), 17 if demo else 21)
			var reached := {}
			for row_name in names:
				var row := guide.find_child(row_name, true, false) as RBMGuideBook.IndexRow
				var label := "%s %s %s" % ["demo" if demo else "full", locale, row.words]
				var area := row.get_parent() as Control
				assert_true(Rect2(Vector2.ZERO, area.size).encloses(Rect2(row.position, row.size)), label + ": inside the page")
				for other in area.get_children():
					if other != row:
						assert_false(Rect2(row.position, row.size).grow(-0.5).intersects(Rect2(other.position, other.size).grow(-0.5)), "%s does not overlap %s" % [label, other.name])
				var number_left := row.size.x / 2.0 - (12.0 if row.dots else 2.0) - RBMDesktop.text_width(str(row.number))
				assert_lt(10.0 + RBMDesktop.text_width(row.words), number_left - 2.0, label + ": the words are clear of the number")
				var number := row.number
				row.pressed.emit()
				assert_gt(guide.current_page(), 0, label)
				assert_true(number in [RBMGuideBook.page_number(guide.current_page()), RBMGuideBook.page_number(guide.current_page(), true)], label + ": the printed number is that page")
				reached[guide.current_page()] = true
				guide.open_guide()
				assert_eq(guide.current_page(), 0)
			var skipped: Array = []
			for i in range(1, RBMDemoGuide.pages().size()):
				if not reached.has(i):
					skipped.append(str(RBMDemoGuide.pages()[i]["image"]))
			assert_eq(skipped, ["make_action_new", "make_awakening", "make_awakening_condition", "make_status_stats", "make_status_skill_perf"], "only the second pages of a topic are not listed")
			guide.close_guide()

## 本の上の見出しの札: 押すとその部の最初のページへ。今の部の札だけが色で塗られて紙の手前に出る。左から右へ並び、重ならず、
## 上の帯の下・画面の中に収まる。
func test_the_section_buttons_jump_to_each_part_and_mark_the_current_one() -> void:
	for demo in [true, false]:
		RBMEdition.set_demo_for_testing(demo)
		for locale in ["ja", "en", "zh"]:
			RBMLocale.set_locale(locale)
			var guide := RBMDemoGuide.new()
			guide.size = Vector2(1280, 720)
			add_child_autofree(guide)
			guide.open_guide()
			var ids: Array = RBMDemoGuide.sections().map(func(s): return str(s[0]))
			assert_eq(ids, ["index", "play", "make", "trial"] if demo else ["index", "play", "make", "hard"])
			var last_right := RBMDemoGuide.BOOK.position.x
			for id in ids:
				var b := guide.find_child("DemoGuideSection_%s" % id, true, false) as RBMGuideBook.Sticker
				assert_not_null(b, id)
				var r := b.get_global_rect()
				assert_gte(r.position.x, last_right, "the tabs do not overlap")
				last_right = r.end.x
				assert_gte(r.position.y, 36.0, "below the top bar")
				assert_lt(r.position.y, RBMDemoGuide.BOOK.position.y, "sticks out of the top of the book")
				assert_gte(r.end.y, RBMDemoGuide.BOOK.position.y, "tucked into the book")
				assert_gte(r.size.y, 44.0, "easy to press")
				b.pressed.emit()
				assert_eq(guide.current_page(), RBMDemoGuide.first_page_of(id))
				assert_eq(str(RBMDemoGuide.pages()[guide.current_page()]["section"]), id)
				for other in ids:
					var o := guide.find_child("DemoGuideSection_%s" % other, true, false) as RBMGuideBook.Sticker
					assert_eq(o.current, other == id, "%s: only the current part is highlighted (%s)" % [id, other])
					assert_eq(o.get_index() > _spread(guide).get_index(), other == id, "only the current tab is in front of the paper")
			assert_lt(last_right, RBMDemoGuide.BOOK.end.x, "the tabs stay above the book")
			guide.close_guide()

## 動きがある時（本物の画面）: 開く・めくる・閉じるの間も、ページの番号はすぐ替わり、終わると部品も写しも残らない。
## めくっている途中で次を押しても、押した分だけ進む。
func test_the_book_opens_turns_and_closes_with_its_motion() -> void:
	RBMDeskFx.mode = "on"
	RBMEdition.set_demo_for_testing(false)
	var guide := RBMDemoGuide.new()
	guide.size = Vector2(1280, 720)
	add_child_autofree(guide)
	guide.open_guide()
	var next := guide.find_child("DemoGuideNextButton", true, false) as Button
	assert_true(guide.visible)
	assert_false(next.visible, "the buttons wait until the book is open")
	await _until_still(guide)
	assert_true(next.visible)
	assert_true(_spread(guide).visible)
	next.pressed.emit()
	next.pressed.emit()
	assert_eq(guide.current_page(), 2, "quick presses are not lost")
	guide.turn_to(14)
	assert_eq(guide.current_page(), 14)
	await _until_still(guide)
	guide.close_guide()
	guide.close_guide()
	await _until_still(guide)
	assert_false(guide.visible)
	guide.open_guide_at("make_scripted")
	guide.close_guide(true)
	assert_false(guide.visible, "closes at once when something else has to be seen")
	await wait_process_frames(2)
	assert_eq(guide.find_children("GuidePageShot*", "SubViewport", true, false).size(), 0, "no copies of the pages are left")
	guide.open_guide()
	assert_true(guide.visible, "it opens again")
	guide.close_guide(true)

func _until_still(guide: RBMDemoGuide) -> void:
	for i in 600:
		if not is_instance_valid(guide._fx):
			break
		await get_tree().process_frame
	assert_false(is_instance_valid(guide._fx), "the motion ends by itself")
	await get_tree().process_frame
	assert_eq(guide.find_children("*", "SubViewport", true, false).size(), 0, "no copies of the pages are left")

## 体験版のガイドは SIMPLE の作り方だけ（HARDCORE のページ・生き残る勝利条件の説明は無い）。製品版は HARDCORE の作り方も。
func test_the_trial_guide_explains_only_simple_creation_and_the_full_guide_adds_hardcore() -> void:
	RBMEdition.set_demo_for_testing(true)
	var demo_titles: Array = RBMDemoGuide.pages().map(func(p): return str(p["title"]))
	for step in ["STEP1", "STEP2", "行動の決めかた", "STEP4", "最終確認"]:
		assert_true(demo_titles.any(func(t): return t.begins_with(step)), "trial: " + step)
	assert_false(demo_titles.any(func(t): return t.begins_with("HARDCORE")), "trial: no HARDCORE pages")
	RBMEdition.set_demo_for_testing(false)
	var full_titles: Array = RBMDemoGuide.pages().map(func(p): return str(p["title"]))
	for step in ["STEP1", "STEP2", "行動の決めかた", "STEP4", "最終確認", "HARDCORE：ターンごとの行動", "HARDCORE：ターンの決め方", "HARDCORE：追加の行動", "HARDCORE：勝利条件"]:
		assert_true(full_titles.any(func(t): return t.begins_with(step)), "full: " + step)
	assert_false(full_titles.has("体験版でできること"), "full: no trial page")
	var text := " ".join(_guide_texts())
	for expected in ["SIMPLE", "HARDCORE", "ターンごと", "条件で分岐", "指定ターンを生き残る", "ボスを撃破する"]:
		assert_true(text.contains(expected), "full: " + expected)
	# 使用率は合計100%が本物の決まり（RBMCreatorDraft の検査）。ガイドも同じことを書く
	assert_true(text.contains("合計が100%になるように"), "the usage-rate rule matches the real one")

## 今の版のガイドの見出し・文（日本語のもと）。
func _guide_texts() -> Array:
	var texts: Array = []
	for page in RBMDemoGuide.pages():
		texts.append(str(page["title"]))
		for side in ["left", "right"]:
			for block in page[side]:
				if block.has("h"):
					texts.append(str(block["h"]))
				if block.has("t"):
					texts.append(str(block["t"]))
	return texts

## ガイドの文（見出し・説明・補足・部の名前）は全部、英語の訳がある（英語の画面に日本語が残らない）。
func test_every_guide_text_has_an_english_translation() -> void:
	RBMLocale.set_locale("en")
	for demo in [true, false]:
		RBMEdition.set_demo_for_testing(demo)
		var texts := _guide_texts()
		texts.append_array(["かみつき", "ほのおのいき", "攻撃 / 単体", "攻撃 / 全体", "このカセットで挑戦する"])
		for s in RBMDemoGuide.sections():
			texts.append(str(s[1]))
		texts.append_array(["ガイド", "ガイドブック"])
		for side in ["index_left", "index_right"]:
			for group in RBMDemoGuide.pages()[0][side]:
				texts.append(str(group["head"]))
				for row in group["rows"]:
					texts.append(str(row[0]))
		for t in texts:
			if not _has_japanese(str(t)):  # 「SIMPLE」などの英字の見出しは両方の言語で同じ
				continue
			var english := RBMGuideBook.say(str(t))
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
	var text := " ".join(_guide_texts())
	for expected in ["15体", "何度でも", "5体", "2体", "4種類", "HARDCORE", "同じPCの製品版"]:
		assert_true(text.contains(expected), expected)
	assert_false(text.contains("Steam Cloud"), "no promise of an unimplemented feature")
	assert_false(text.contains("生き残る"), "the HARDCORE-only survival victory is not explained in the trial")

# ---------------------------------------------------------------------------
# 2026-10-30: 体験版は HARDCORE のボスに挑戦できないので、挑戦の画面に空の HARDCORE の区分を出さない（製品版は今までどおり）
# ---------------------------------------------------------------------------

func test_the_trial_hub_shows_only_simple_and_the_full_version_keeps_both() -> void:
	for locale in ["ja", "en", "zh"]:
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
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		for demo in [true, false]:
			RBMEdition.set_demo_for_testing(demo)
			var api := RBMFakeBossApiAdapter.new()
			add_child_autofree(api)
			var view := RBMOnlineBossListView.new()
			view.set_api_adapter_for_testing(api)
			add_child_autofree(view)
			var label := "%s demo=%s" % [locale, demo]
			assert_not_null(view.find_child("OnlineListModeSimple", true, false), label)
			assert_eq(view.find_child("OnlineListModeHardcore", true, false) == null, demo, label)
			if demo:
				# 札（オンライン挑戦 ○ / 15体）は、看板とさがす欄の間に重ならずに入る
				var meter := view.find_child("DemoChallengeMeter", true, false) as Control
				var simple := view.find_child("OnlineListModeSimple", true, false) as Control
				var search := view.find_child("OnlineListSearchEdit", true, false) as Control
				assert_true(simple.get_rect().end.x <= meter.get_rect().position.x, "the meter is clear of the sign " + label)
				assert_true(meter.get_rect().end.x <= search.get_rect().position.x, "and of the search field " + label)

## 体験版で選べる外見だけが、体験版のガイドのシートの絵に写っている（絵そのものは、体験版の画面から撮った別の物）
func test_the_trials_guide_shows_the_trials_own_sticker_sheet() -> void:
	for pair in [[RBMGuidePages.DEMO, "step1_b_demo"], [RBMGuidePages.PRODUCT, "step1_b"]]:
		var pictures: Array = []
		for page in pair[0]:
			if page["image"] == "make_step1":
				for block in page["right"]:
					pictures.append_array(block.get("p", []))
		assert_has(pictures, pair[1])
	for lang in ["ja", "en", "zh"]:
		assert_true(ResourceLoader.exists("res://assets_bossmaker/ui/guide_book/step1_b_demo_%s.png" % lang))
