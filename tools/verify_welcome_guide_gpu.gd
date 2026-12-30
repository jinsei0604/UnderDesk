extends "res://tools/verify_menu_screens_gpu.gd"
## おしらせに届く手紙（RBMHomeNotice・RBMWelcomeLetterFx）と、本の形のガイド（RBMDemoGuide・RBMGuideBookFx）の実画面の確認（2026-12-30）。
## 本物の RBMGameRoot を本物のクリックで動かす:
## - 初めての起動: タイトルの後、自分からは何も開かず、通知音1回と「HAMALから手紙が届きました」。押すと手紙が開き、もう一度押すと閉じる
## - ガイド: 上の帯から開く → もくじの行・見出しの札・次へで、書いてある番号のページへ飛ぶ → とじる
## - キーボードだけで開く・めくる・閉じる
## - 実時間のコマの重さ（手紙・開く・1枚めくる・3枚めくる・閉じる）。同じ起動の中で2周（手紙は1周目だけ）
## --shots=1 を付けると、途中の絵と全ページを残す（読み出しで止まるので、重さを見る時は付けない）。保存先は出力フォルダの中だけ。
## 起動: Godot --path . res://tools/gpu_runner.tscn -- --tool=res://tools/verify_welcome_guide_gpu.gd --output=<dir> [--size=1920x1080] [--locale=en] [--shots=1] [--mc-demo]

var _shots := false

func run_gpu_verification(scene_tree: SceneTree, directory: String) -> int:
	tree = scene_tree
	out = directory
	DirAccess.make_dir_recursive_absolute(out)
	locale = _arg("locale", "ja")
	TranslationServer.set_locale(locale)
	_shots = _arg("shots", "") == "1"
	var size := _arg("size", "1280x720").split("x")
	tree.root.size = Vector2i(int(size[0]), int(size[1]))
	RBMDeskFx.mode = "on"
	var stages := out.path_join("sample_stages")
	_reset_dir(stages)
	RBMLocalStageRepository.set_stages_dir_for_testing(stages)
	for mark in [RBMHomeNotice.LETTER_FILE, RBMHomeNotice.OLD_WELCOME_FILE]:
		DirAccess.remove_absolute(out.path_join(mark))
	await _boot_game()
	TranslationServer.set_locale(locale)
	var start := _find(game, "StartButton")
	if start != null and start.is_visible_in_tree():
		await _click(_center(start))
	for i in 900:
		if not game._title_boot_launcher.is_visible_in_tree():
			break
		await tree.process_frame
	await _letter()
	for i in 2:
		await _guide(i + 1)
	await _by_keyboard()
	game.queue_free()
	await _frames(3)
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	RBMDeskFx.mode = ""
	var f := FileAccess.open(out.path_join("welcome-guide-report-%s-%s.json" % [locale, _arg("size", "1280x720")]), FileAccess.WRITE)
	f.store_string(JSON.stringify(evidence, "\t"))
	f.close()
	for key in evidence.metrics:
		print("METRIC ", key, " ", evidence.metrics[key])
	print("WELCOME_GUIDE_DONE locale=%s checks=%d errors=%d %s" % [locale, evidence.checks.size(), evidence.errors.size(), evidence.errors])
	_gpu_verification_completed = true
	return 0 if evidence.errors.is_empty() else 1

func _picture(shot_name: String) -> void:
	if _shots:
		await _shot(shot_name)

func _letter() -> void:
	var notice := game._home_notice
	_check(not game._demo_guide.visible, "ガイドは自分からは開かない")
	await _hold(0.3)
	_check(notice.kind == "", "ホームが見えてすぐには届かない")
	await _hold(1.6)
	evidence.metrics["home_idle"] = await _frame_stats(1.5)  # くらべる元（ホームで何もしていない時）
	_check(notice.has_unread_letter(), "おしらせに手紙が届く")
	_check((game._title_screen.get_node("RBMAudio").history as Array).count("desk_news") == 1, "通知音は1回だけ")
	await _picture("letter_arrived")
	await _measured("letter_open", _center(notice.find_child("HomeLetterButton", true, false)), 3.4)
	var fx := game._title_screen.find_children("*", "RBMWelcomeLetterFx", true, false)
	_check(fx.size() == 1 or game._title_screen.get_children().any(func(c): return c is RBMWelcomeLetterFx), "押すと手紙が開く")
	_check(not RBMHomeNotice.was_letter_read(), "閉じるまでは読んだことにしない")
	await _picture("letter_open")
	await _measured("letter_close", Vector2(640, 400), 2.0)
	_check(not game._title_screen.get_children().any(func(c): return c is RBMWelcomeLetterFx), "もう一度押すと閉じる")
	_check(RBMHomeNotice.was_letter_read() and notice.kind == "", "読んだ印が付き、いつものおしらせに戻る")
	await _picture("letter_read")

func _guide(turn: int) -> void:
	var guide: RBMDemoGuide = game._demo_guide
	var tag := "round%d_" % turn
	await _measured(tag + "book_open", _center(game._demo_guide_button), 1.6)
	_check(guide.visible and guide.current_page() == 0, "もくじから開く")
	if turn == 1:
		await _picture("guide_index")
	var row := guide.find_child("GuideIndex_make_2", true, false) as RBMGuideBook.IndexRow
	var number := row.number
	await _measured(tag + "book_fly", _center(row), 1.0)
	_check(RBMGuideBook.page_number(guide.current_page()) == number and guide.current_page() > 1, "もくじの行で、書いてある番号のページへ")
	var page := guide.current_page()
	await _measured(tag + "book_next", _center(_find(guide, "DemoGuideNextButton")), 0.8)
	_check(guide.current_page() == page + 1, "次のページへ")
	await _click(_center(guide.find_child("DemoGuideSection_play", true, false)))
	await _hold(0.8)
	_check(guide.current_page() == RBMDemoGuide.first_page_of("play"), "見出しの札でその部へ")
	if turn == 1 and _shots:
		for i in range(1, RBMDemoGuide.pages().size()):
			guide._show_page(i)
			await _frames(2)
			await _shot("guide_%02d_%s" % [i, RBMDemoGuide.pages()[i]["image"]])
	await _measured(tag + "book_close", _center(_find(guide, "DemoGuideCloseButton")), 1.2)
	_check(not guide.visible, "とじるで閉じる")
	_check(guide.find_children("*", "SubViewport", true, false).is_empty(), "頁の写しが残らない")

## キーボードだけ: 開くと「次へ」が選ばれている → Enter でめくる → Esc で閉じる
func _by_keyboard() -> void:
	var guide: RBMDemoGuide = game._demo_guide
	game._demo_guide_button.grab_focus()
	await _key(KEY_ENTER)
	await _hold(1.6)
	_check(guide.visible and tree.root.gui_get_focus_owner() == _find(guide, "DemoGuideNextButton"), "Enter で開き、「次へ」が選ばれている")
	await _key(KEY_ENTER)
	await _hold(0.8)
	_check(guide.current_page() == 1, "Enter で次のページへ")
	await _picture("guide_keyboard")
	await _key(KEY_ESCAPE)
	await _hold(1.2)
	_check(not guide.visible and game._title_screen.is_visible_in_tree(), "Esc でガイドだけが閉じ、ホームに戻る")

## 押してから seconds 秒の、実時間のコマの重さ
func _measured(key: String, at: Vector2, seconds: float) -> void:
	await _move(at, 0.15)
	_click(at)
	evidence.metrics[key] = await _frame_stats(seconds)
