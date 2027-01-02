extends GutTest
## ホームの「おしらせ」に届く手紙と知らせ（2026-12-30 ユーザー決定）:
## - 初めて遊ぶ人に「HAMALから手紙が届きました」。自分からは開かず、押した時だけ開く。1回読んだら出ない（読むまでは、起動するたびに届く）
## - 届いた時に通知音を1回だけ鳴らす。自分のボスに新しい挑戦者が来た時も同じ音と「NEW」
## - 体験版と製品版で同じ
## 本物の保存・Steam・サーバーには触れない。

const TEST_ROOT := "user://test_rbm_welcome_letter_2026_12_30"

## 称号の演出・手紙・会員証は絵を裏で読み始める。headless の描画は裏で同時にテクスチャを作ると壊れるので、先に読んで持っておく
## （avatar_images_ready.gd）。
const AvatarImagesReady := preload("res://tests/bossmaker/avatar_images_ready.gd")
var _held_images: Array = []

func before_all() -> void:
	_held_images = AvatarImagesReady.hold() + AvatarImagesReady.hold_letters()

func after_all() -> void:
	AvatarImagesReady.wait_for_background_loads()
	_held_images.clear()

func before_each() -> void:
	RBMEdition.reset_for_testing()
	_clear()
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_ROOT + "/stages")

func after_each() -> void:
	RBMDeskFx.mode = ""
	RBMLocale.set_locale("ja")
	_clear()
	RBMEdition.reset_for_testing()
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	await get_tree().process_frame

func _clear() -> void:
	for dir in [TEST_ROOT, RBMLocalStageRepository.GUT_DEFAULT_ROOT, RBMLocalStageRepository.GUT_DEFAULT_ROOT + "/demo"]:
		for file_name in [RBMHomeNotice.LETTER_FILE, RBMHomeNotice.OLD_WELCOME_FILE, RBMHomeNews.FILE_NAME]:
			DirAccess.remove_absolute(dir + "/" + file_name)
	for file_name in DirAccess.get_files_at(TEST_ROOT + "/stages") if DirAccess.dir_exists_absolute(TEST_ROOT + "/stages") else PackedStringArray():
		DirAccess.remove_absolute(TEST_ROOT + "/stages/" + file_name)
	DirAccess.remove_absolute(TEST_ROOT + "/stages")
	DirAccess.remove_absolute(TEST_ROOT)

func _root() -> RBMGameRoot:
	var root := RBMGameRoot.new()
	add_child_autofree(root)
	await get_tree().process_frame
	return root

## 届くまでの時間を進める
func _wait_arrival(root: RBMGameRoot) -> void:
	root._home_notice._process(RBMHomeNotice.ARRIVE_AFTER + 0.1)

func _chimes(root: RBMGameRoot) -> int:
	var audio := root._title_screen.get_node_or_null("RBMAudio")
	return 0 if audio == null else (audio.history as Array).count("desk_news")

func test_the_letter_arrives_with_one_chime_and_opens_only_when_pressed() -> void:
	for demo in [true, false]:
		_clear()
		RBMEdition.set_demo_for_testing(demo)
		var root := await _root()
		var notice := root._home_notice
		var button := notice.find_child("HomeLetterButton", true, false) as Button
		var usual := root._desktop_home.news_text
		_wait_arrival(root)
		assert_eq(notice.kind, "", "nothing arrives while the title is still on")
		root._on_boot_completed_for_edition()
		assert_eq(notice.kind, "", "a moment after the home appears")
		_wait_arrival(root)
		assert_true(notice.has_unread_letter())
		assert_true(button.visible)
		assert_eq(Rect2(button.position, button.size), Rect2(RBMDesktopHome.NEWS_WINDOW.position * 2.0, RBMDesktopHome.NEWS_WINDOW.size * 2.0), "the whole news window can be pressed")
		assert_eq(root._desktop_home.news_text, "", "the letter line replaces the usual line")
		assert_eq(_chimes(root), 1)
		for i in 5:
			_wait_arrival(root)
		assert_eq(_chimes(root), 1, "only once")
		assert_false(RBMHomeNotice.was_letter_read(), "not read until it is opened")
		root.queue_free()
		# 読まずに終えた: 次の起動でもう一度届く
		var second := await _root()
		second._on_boot_completed_for_edition()
		_wait_arrival(second)
		assert_true(second._home_notice.has_unread_letter())
		(second._home_notice.find_child("HomeLetterButton", true, false) as Button).pressed.emit()
		assert_true(RBMHomeNotice.was_letter_read())
		assert_false(second._home_notice.has_unread_letter())
		assert_eq(second._desktop_home.news_text, usual, "back to the usual line")
		second.queue_free()
		# 読んだ後の起動: 届かない・鳴らない
		var third := await _root()
		third._on_boot_completed_for_edition()
		_wait_arrival(third)
		assert_eq(third._home_notice.kind, "")
		assert_eq(_chimes(third), 0)
		third.queue_free()
		await get_tree().process_frame

func test_the_letter_is_saved_in_the_editions_own_folder_and_old_trial_players_do_not_get_it() -> void:
	# 本物のゲームでの置き場（名前を見るだけ。書かない）: ボスの保存と同じく、体験版と製品版で別
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	assert_true(RBMHomeNotice.letter_path().begins_with(RBMLocalStageRepository.GUT_DEFAULT_ROOT), "tests never write the real save folder")
	RBMLocalStageRepository._under_gut = 0
	RBMEdition.set_demo_for_testing(true)
	var trial_path := RBMHomeNotice.letter_path()
	RBMEdition.set_demo_for_testing(false)
	var full_path := RBMHomeNotice.letter_path()
	RBMLocalStageRepository._under_gut = 1
	assert_eq(trial_path, RBMEdition.DEMO_DATA_ROOT + "/" + RBMHomeNotice.LETTER_FILE)
	assert_eq(full_path, RBMEdition.FULL_DATA_ROOT + "/" + RBMHomeNotice.LETTER_FILE)
	# 前の体験版で「ようこそ」を見た人には届かない
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_ROOT + "/stages")
	assert_false(RBMHomeNotice.was_letter_read())
	DirAccess.make_dir_recursive_absolute(TEST_ROOT)
	FileAccess.open(TEST_ROOT + "/" + RBMHomeNotice.OLD_WELCOME_FILE, FileAccess.WRITE).store_string("{}")
	assert_true(RBMHomeNotice.was_letter_read(), "whoever saw the old welcome screen is not new")

func test_reading_the_letter_with_its_motion_ends_on_the_challenge_window() -> void:
	RBMDeskFx.mode = "on"
	var root := await _root()
	root._title_boot_launcher.visible = false
	root._on_boot_completed_for_edition()
	_wait_arrival(root)
	var notice := root._home_notice
	var button := notice.find_child("HomeLetterButton", true, false) as Button
	button.grab_focus()
	button.pressed.emit()
	button.pressed.emit()
	var letters := root._title_screen.get_children().filter(func(c): return c is RBMWelcomeLetterFx)
	assert_eq(letters.size(), 1, "one letter even when pressed twice")
	var fx := letters[0] as RBMWelcomeLetterFx
	assert_false(button.visible)
	fx.skip()
	assert_gte(fx.frame, RBMWelcomeLetterFx.READY, "a press while it opens shows the whole letter")
	assert_false(RBMHomeNotice.was_letter_read(), "still open: not read yet")
	await wait_process_frames(3)
	assert_true(fx.is_playing(), "it stays until pressed")
	fx.skip()
	assert_true(RBMHomeNotice.was_letter_read())
	fx.jump(fx.length)
	await wait_process_frames(2)
	assert_false(is_instance_valid(fx))
	assert_eq(notice.kind, "")
	assert_false(button.visible)
	assert_eq(get_viewport().gui_get_focus_owner(), root._challenge_monitor, "with the keyboard, the next thing to press is the challenge window")

func test_new_challengers_ring_the_same_chime_and_wait_for_the_home() -> void:
	RBMHomeNotice.mark_letter_read()
	var root := await _root()
	root._on_boot_completed_for_edition()
	root._title_screen.visible = false
	root._home_news.message = {"kind": "new", "name": "炎の王", "count": 3}
	root._home_news.news_changed.emit(root._home_news.current_text())
	root._home_news.arrived.emit()
	_wait_arrival(root)
	assert_eq(root._home_notice.kind, "", "waits while another screen is open")
	assert_eq(_chimes(root), 0)
	root._title_screen.visible = true
	_wait_arrival(root)
	assert_eq(root._home_notice.kind, "news")
	assert_eq(_chimes(root), 1)
	assert_false((root._home_notice.find_child("HomeLetterButton", true, false) as Button).visible, "news is only read")
	# ホームを離れて戻ると「NEW」は消え、文は残る
	root._title_screen.visible = false
	root._home_notice._process(0.02)
	root._title_screen.visible = true
	assert_eq(root._home_notice.kind, "")
	assert_eq(root._desktop_home.news_text, "「炎の王」に新しく 3人 が挑戦しました")

func test_only_new_challengers_count_as_arrived_news() -> void:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = "炎の王"
	draft.set_online_boss_id("online-1")
	draft.set_online_published(true)
	assert_true(bool(RBMLocalStageRepository.save_new(draft).get("ok", false)))
	var api := RBMFakeBossApiAdapter.new()
	add_child_autofree(api)
	# 起動するたびに1回だけ尋ねる: 4人 → 4人のまま → 6人
	var rang: Array = []
	for count in [4, 4, 6]:
		api.configure_search_response({"ok": true, "bosses": [{"id": "online-1", "challenge_count": count}]})
		var news := RBMHomeNews.new()
		news.api = api
		add_child_autofree(news)
		watch_signals(news)
		await news.refresh()
		rang.append(get_signal_emit_count(news, "arrived"))
	assert_eq(rang, [1, 0, 1], "no chime when nobody new came")

func test_the_letter_changes_with_the_language() -> void:
	var root := await _root()
	root._on_boot_completed_for_edition()
	_wait_arrival(root)
	RBMLocale.set_locale("en")
	await get_tree().process_frame
	assert_true(root._home_notice.has_unread_letter())
	assert_eq(root._desktop_home.news_text, "", "the usual line does not come back over the letter")
	var room := RBMDesktopHome.NEWS_WINDOW.size.x - 48.0 - 18.0
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		var words := root.tr("HAMALから手紙が届きました")
		assert_lte(RBMDesktop.font_at(24, true).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x / 2.0, room, "%s: fits beside the envelope" % locale)
		for picture in ["env_addr", "letter"]:
			assert_true(ResourceLoader.exists(RBMWelcomeLetterFx.ART + RBMLetterStage.worded(picture) + ".png"), "%s %s" % [locale, picture])
