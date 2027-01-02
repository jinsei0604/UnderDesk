extends GutTest

## ボス図鑑（2026-12-30 ユーザー決定の案A「シール帳」。RBMBossBook・RBMBossBookRecord・RBMBossStickerFx）。
## 決まり: ボスを完成させて保存すると、その見た目のシールが1枚貼られる。頁の文は、外見を選ぶ画面と同じボスの特徴。
## 見た目・動き・音の質は、実際の画面の録画で確かめる。

const TEST_ROOT := "user://bossmaker_test_boss_book"
const TEST_DIR := TEST_ROOT + "/stages"
const K := RBMDesktop.K

var _view: SubViewport
var _saved_locale := "ja"
const AvatarImagesReady := preload("res://tests/bossmaker/avatar_images_ready.gd")
var _held_images: Array = []

func before_all() -> void:
	_held_images = AvatarImagesReady.hold()

func after_all() -> void:
	AvatarImagesReady.wait_for_background_loads()
	_held_images.clear()

func before_each() -> void:
	_saved_locale = RBMLocale.current_locale()
	RBMLocale.set_locale("ja")
	RBMEdition.set_demo_for_testing(false)
	_remove_recursive(TEST_ROOT)
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR)
	RBMDeskFx.mode = "off"

func after_each() -> void:
	RBMDeskFx.mode = ""
	RBMEdition.reset_for_testing()
	RBMLocale.set_locale(_saved_locale)
	_remove_recursive(TEST_ROOT)
	RBMLocalStageRepository.set_stages_dir_for_testing("")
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

func _home() -> RBMGameRoot:
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child_autoqfree(_view)
	var root := RBMGameRoot.new()
	_view.add_child(root)
	await _frames(3)
	root._title_boot_launcher.visible = false
	return root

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
	await _frames(1)

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		_view.push_input(ev, true)
	await _frames(1)

func _draft(appearance := "appearance_dragon", complete := true, boss_name := "ためしのボス") -> RBMCreatorDraft:
	var draft := RBMCreatorDraft.new()
	_fill(draft, appearance, boss_name)
	if not complete:
		draft.skills.clear()
		draft.party_character_ids.clear()
	return draft

func _fill(draft: RBMCreatorDraft, appearance: String, boss_name: String) -> void:
	draft.boss_name = boss_name
	draft.appearance_id = appearance
	draft.hp = 1000
	draft.atk = 100
	draft.spd = 50
	draft.add_skill({"name": "斬撃", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	draft.add_party_character("hero")

func _give(ids: Array, unseen := "") -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var d := {}
	for id in ids:
		d["appearance_" + str(id)] = true
	RBMBossBookRecord._write({"opened": d, "unseen": unseen})

func _all_ids() -> Array:
	return RBMBossBookRecord.bosses().map(func(id: String) -> String: return id.trim_prefix("appearance_"))

# ---------------------------------------------------------------------------
# 記録
# ---------------------------------------------------------------------------

func test_a_sticker_is_added_only_the_first_time_a_finished_boss_is_saved() -> void:
	assert_eq(RBMBossBookRecord.opened(), [] as Array[String])
	var draft := _draft()
	assert_true(draft.is_playable(), "見本は完成したボス")
	var saved := RBMLocalStageRepository.save_new(draft)
	assert_true(RBMBossBookRecord.note_saved(saved["stage_id"], draft), "1体目は新しい")
	assert_eq(RBMBossBookRecord.opened(), ["appearance_dragon"] as Array[String])
	assert_eq(RBMBossBookRecord.unseen(), "appearance_dragon")
	assert_false(RBMBossBookRecord.note_saved(saved["stage_id"], draft), "上書き保存では増えない")
	var again := _draft("appearance_dragon", true, "2体目")
	assert_false(RBMBossBookRecord.note_saved(RBMLocalStageRepository.save_new(again)["stage_id"], again), "同じ見た目の2体目では増えない")
	RBMBossBookRecord.mark_seen()
	assert_eq(RBMBossBookRecord.unseen(), "")

func test_an_unfinished_boss_adds_its_sticker_when_it_is_finished() -> void:
	var draft := _draft("appearance_wolf", false)
	assert_false(draft.is_playable())
	var id: String = RBMLocalStageRepository.save_new(draft)["stage_id"]
	assert_false(RBMBossBookRecord.note_saved(id, draft))
	assert_eq(RBMBossBookRecord.opened(), [] as Array[String], "作りかけは数えない")
	_fill(draft, "appearance_wolf", "できた狼")
	assert_true(draft.is_playable())
	RBMLocalStageRepository.overwrite(id, draft)
	assert_true(RBMBossBookRecord.note_saved(id, draft), "上書きで完成したら増える")

func test_bosses_saved_before_the_book_count_and_stay_after_they_are_deleted() -> void:
	var id: String = RBMLocalStageRepository.save_new(_draft("appearance_golem"))["stage_id"]
	assert_false(FileAccess.file_exists(RBMBossBookRecord.path()))
	var second := _draft("appearance_golem", true, "もう1体")
	assert_false(RBMBossBookRecord.note_saved(RBMLocalStageRepository.save_new(second)["stage_id"], second), "前に保存した同じ見た目があれば、新しくない")
	assert_eq(RBMBossBookRecord.opened(), ["appearance_golem"] as Array[String])
	for entry in RBMLocalStageRepository.list():
		RBMLocalStageRepository.delete(str(entry["stage_id"]))
	assert_eq(RBMLocalStageRepository.list().size(), 0)
	assert_eq(RBMBossBookRecord.opened(), ["appearance_golem"] as Array[String], "消してもシールは残る")
	assert_ne(id, "")

func test_the_book_file_never_touches_the_saved_bosses() -> void:
	var draft := _draft()
	var id: String = RBMLocalStageRepository.save_new(draft)["stage_id"]
	var file := "%s/%s.json" % [TEST_DIR, id]
	var before := FileAccess.get_file_as_bytes(file)
	RBMBossBookRecord.note_saved(id, draft)
	RBMBossBookRecord.opened()
	RBMBossBookRecord.mark_seen()
	assert_eq(FileAccess.get_file_as_bytes(file), before)
	assert_eq(RBMLocalStageRepository.list().size(), 1, "図鑑の記録は、保存したボス戦に数えない")

func test_a_broken_book_file_is_treated_as_empty() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	for text in ["", "{", "[]", "3", '{"opened": 5, "unseen": []}', '{"opened": [1, null, "appearance_slime", "nobody"], "unseen": "nobody"}']:
		var f := FileAccess.open(RBMBossBookRecord.path(), FileAccess.WRITE)
		f.store_string(text)
		f.close()
		assert_eq(RBMBossBookRecord.opened(), (["appearance_slime"] if text.contains("slime") else []) as Array[String], text)
		assert_eq(RBMBossBookRecord.unseen(), "", text)
		RBMBossBookRecord.mark_seen()

func test_the_trial_shows_only_its_own_bosses() -> void:
	assert_eq(RBMBossBookRecord.bosses().size(), 15)
	RBMEdition.set_demo_for_testing(true)
	assert_eq(RBMBossBookRecord.bosses().size(), 4)
	for id in RBMBossBookRecord.bosses():
		assert_true(RBMEdition.allows_appearance(id))

# ---------------------------------------------------------------------------
# 絵と文
# ---------------------------------------------------------------------------

func test_every_boss_has_a_face_a_name_that_fits_and_its_features() -> void:
	assert_eq(RBMBossBookArt.FACES.get_size(), Vector2(RBMBossBookArt.FACE.size.x * RBMBossBookArt.FACE_ORDER.size(), RBMBossBookArt.FACE.size.y) * K)
	for id in RBMBossBookRecord.bosses():
		assert_true(RBMBossBookArt.FACE_ORDER.has(RBMVisualAssets.boss_asset(id)), "%s の顔" % id)
		assert_true(RBMCreatorAppearancePicker.FEATURES.has(id), "%s の特徴" % id)
		for locale in ["ja", "en", "zh"]:
			RBMLocale.set_locale(locale)
			var words := RBMBossBookArt.sticker_name(id)
			var w := RBMDesktop.font_small().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x
			assert_lte(w, RBMBossBookArt.STICKER.x * K, "%s %s: 「%s」がシールに入る" % [locale, id, words])
			if locale == "ja":
				assert_eq(words, RBMCreatorAppearanceCatalog.display_name(id), "日本語は全部の名")

func test_the_slots_are_inside_the_pages_and_do_not_overlap() -> void:
	for count in [15, 4]:
		var used: Array[Rect2] = []
		for i in (18 if count == 15 else 4):
			var r := Rect2(RBMBossBookArt.slot(i, count), RBMBossBookArt.STICKER + Vector2(0, 14))
			assert_true(RBMBossBookArt.PAGE_L.encloses(r) or RBMBossBookArt.PAGE_R.encloses(r), "%d枚の %d 番目が頁の中" % [count, i + 1])
			for other in used:
				assert_false(r.intersects(other), "%d枚の %d 番目が重ならない" % [count, i + 1])
			used.append(r)

func test_the_words_of_every_page_fit_on_the_note() -> void:
	_give(_all_ids())
	var root := await _home()
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		root._boss_book.open()
		for id in RBMBossBookRecord.bosses():
			root._boss_book.show_boss(id)
			await _frames(1)
			var page := root._boss_book._page
			var words: Dictionary = RBMCreatorAppearancePicker.FEATURES[id]
			var want: Array = words["normal"].duplicate()
			if RBMCreatorAppearanceCatalog.supports_awakening(id):
				want.append_array(words["awakened"])
			assert_eq(page._labels.size(), want.size(), "%s %s: 特徴の行" % [locale, id])
			var note := Rect2(page.NOTE * K, Vector2(page.NOTE_W, page._note_h) * K)
			var above := 0.0
			for i in page._labels.size():
				var l: Label = page._labels[i]
				assert_eq(l.text.trim_prefix("・"), tr(want[i]))
				assert_true(note.encloses(Rect2(l.position, l.get_minimum_size())), "%s %s: 「%s」が紙の中" % [locale, id, l.text])
				assert_gte(l.position.y, above, "%s %s: 前の行と重ならない" % [locale, id])
				above = l.position.y + l.get_minimum_size().y
			assert_true(RBMBossBookArt.PAGE_R.encloses(Rect2(page.NOTE, Vector2(page.NOTE_W, page._note_h))), "%s %s: 紙が頁の中" % [locale, id])
		root._boss_book.close()

func test_the_new_words_are_translated() -> void:
	RBMLocale.set_locale("en")
	for words in ["図鑑", "ボス図鑑", "シール　%d / %d", "ボスを作って保存するとシールが貼られます", "一覧へ", "覚醒した姿", "図鑑に「%s」のシールが貼られました", "図鑑に「%s」のシールが増えました"]:
		assert_ne(tr(words), words, words)

# ---------------------------------------------------------------------------
# 画面
# ---------------------------------------------------------------------------

func test_the_home_button_opens_the_book_and_the_mouse_can_walk_through_it() -> void:
	_give(["slime", "dragon", "clock"], "appearance_dragon")
	var root := await _home()
	assert_eq(RBMHomeNews.local_text(), "図鑑に「竜」のシールが増えました")
	var book := root._boss_book
	assert_false(book.visible)
	await _click(root._book_button.get_global_rect().get_center())
	assert_true(book.visible)
	assert_eq(RBMBossBookRecord.unseen(), "", "開いたら見たことになる")
	assert_eq(book._list.stickers.keys(), ["appearance_slime", "appearance_dragon", "appearance_clock"])
	# 空いている枠を押しても何も起きない
	await _click((RBMBossBookArt.slot(1, 15) + RBMBossBookArt.STICKER / 2.0) * K)
	assert_eq(book.current, "")
	await _click((RBMBossBookArt.slot(3, 15) + RBMBossBookArt.STICKER / 2.0) * K)
	assert_eq(book.current, "appearance_dragon")
	assert_false(book._list.visible)
	assert_false(book._close.is_visible_in_tree())
	await _click(book._next.get_global_rect().get_center())
	assert_eq(book.current, "appearance_clock", "貼ってあるボスだけを進む")
	await _click(book._next.get_global_rect().get_center())
	assert_eq(book.current, "appearance_slime", "最後の次は最初")
	await _click(book._prev.get_global_rect().get_center())
	assert_eq(book.current, "appearance_clock")
	await _click(book._back.get_global_rect().get_center())
	assert_eq(book.current, "")
	assert_true(book._list.visible)
	await _click(book._close.get_global_rect().get_center())
	assert_false(book.visible)
	assert_ne(RBMHomeNews.local_text(), "図鑑に「竜」のシールが増えました")

func test_the_keyboard_can_open_a_page_and_escape_steps_back() -> void:
	_give(["slime", "wolf"])
	var root := await _home()
	var book := root._boss_book
	root._book_button.grab_focus()
	await _key(KEY_ENTER)
	await _frames(2)
	assert_true(book.visible)
	assert_same(_view.gui_get_focus_owner(), book._list.stickers["appearance_slime"])
	await _key(KEY_RIGHT)
	assert_same(_view.gui_get_focus_owner(), book._list.stickers["appearance_wolf"])
	await _key(KEY_ENTER)
	assert_eq(book.current, "appearance_wolf")
	assert_same(_view.gui_get_focus_owner(), book._next)
	await _key(KEY_ESCAPE)
	assert_true(book.visible)
	assert_eq(book.current, "")
	assert_same(_view.gui_get_focus_owner(), book._list.stickers["appearance_wolf"], "見ていたボスに戻る")
	await _key(KEY_ESCAPE)
	assert_false(book.visible)
	await _frames(2)
	assert_same(_view.gui_get_focus_owner(), root._book_button)

func test_one_sticker_and_no_sticker() -> void:
	var root := await _home()
	var book := root._boss_book
	book.open()
	assert_eq(book._list.stickers.size(), 0)
	assert_same(_view.gui_get_focus_owner(), book._close)
	book.show_boss("appearance_dragon")
	assert_eq(book.current, "", "貼っていないボスの頁は開かない")
	book.close()
	_give(["dragon"])
	book.open()
	book.show_boss("appearance_dragon")
	assert_true(book._next.disabled)
	assert_true(book._prev.disabled)
	assert_same(_view.gui_get_focus_owner(), book._back)

func test_changing_the_language_keeps_the_open_page() -> void:
	_give(["dragon"])
	var root := await _home()
	root._boss_book.open()
	root._boss_book.show_boss("appearance_dragon")
	RBMLocale.set_locale("en")
	await _frames(2)
	assert_eq(root._book_button.text, "Album")
	assert_eq(root._boss_book.current, "appearance_dragon")
	assert_eq(root._boss_book._page._labels.map(func(l: Label) -> String: return l.text), ["A great-winged green dragon", "・Burns foes with its breath", "・Dives down from the sky", "・Wreathed in black lightning", "・Black flame and meteors"])

## 覚醒できるボスの頁の写真2枚は、本物の戦闘画面の写し（2026-12-30「覚醒後の姿はちゃんとオーラもいれて」）。枠の内側とぴったり同じ大きさ。
func test_every_awakening_boss_has_both_photos_in_the_frame_size() -> void:
	var page: GDScript = RBMBossBook.Page
	var count := 0
	for id in RBMBossBookRecord.bosses():
		var asset := RBMVisualAssets.boss_asset(id)
		for e in [["before", page.PHOTO_BEFORE], ["awakened", page.PHOTO_AWAKENED]]:
			var path: String = page.PRINTS % [e[0], asset]
			assert_eq(ResourceLoader.exists(path), RBMCreatorAppearanceCatalog.supports_awakening(id), path)
			if ResourceLoader.exists(path):
				assert_eq((load(path) as Texture2D).get_size(), (e[1] as Rect2).grow(-5.0).size * K, path)
				count += 1
	assert_eq(count, 20)

# ---------------------------------------------------------------------------
# 開く・めくる演出
# ---------------------------------------------------------------------------

func _shots_left(book: RBMBossBook) -> int:
	return book.get_children().filter(func(c: Node) -> bool: return c is SubViewport and not c.is_queued_for_deletion()).size()

func test_the_book_opens_with_a_motion_and_a_click_ends_it() -> void:
	_give(["slime", "dragon", "clock"])
	var root := await _home()
	RBMDeskFx.mode = "on"
	var book := root._boss_book
	await _click(root._book_button.get_global_rect().get_center())
	assert_true(book.visible)
	assert_not_null(book._fx)
	for part: Control in [book._album, book._list, book._close]:
		assert_eq(part.modulate.a, 0.0, "開き終わるまで、本物の頁は見えない")
	for f in [5.0, 14.0, 24.0, 30.0, 31.0, 36.0]:
		book._fx.jump(f)
		await _frames(1)
	await _click((RBMBossBookArt.slot(3, 15) + RBMBossBookArt.STICKER / 2.0) * K)
	assert_eq(book.current, "", "開いている間のクリックは、終わりまで進めるだけ")
	assert_null(book._fx)
	for part: Control in [book._album, book._list, book._close]:
		assert_true(part.visible)
		assert_eq(part.modulate.a, 1.0)
	assert_eq(book._dim, 1.0)
	await _frames(2)
	assert_eq(_shots_left(book), 0)
	assert_same(_view.gui_get_focus_owner(), book._list.stickers["appearance_slime"])

func test_turning_pages_ends_the_same_with_and_without_the_motion() -> void:
	_give(["slime", "wolf", "knight", "dragon", "clock"])
	for motions in ["on", "off"]:
		var root := await _home()
		var book := root._boss_book
		book.open()
		RBMDeskFx.mode = motions
		await _click(book._list.stickers["appearance_dragon"].get_global_rect().get_center())
		assert_eq(book.current, "appearance_dragon", motions)
		assert_eq(book._fx != null, motions == "on")
		if motions == "on":
			assert_eq(book._fx._shots.size(), 4, "離れた頁へは紙が3枚")
			for f in [3.0, 8.0, 14.0, 20.0, 26.0]:
				book._fx.jump(f)
				await _frames(1)
		# めくっている途中に押しても、押した分だけ進む
		for want in ["appearance_clock", "appearance_slime", "appearance_wolf"]:
			await _click(book._next.get_global_rect().get_center())
			assert_eq(book.current, want, motions)
			assert_true(book._page.visible)
			assert_eq(book._page.id, want)
		await _click(book._prev.get_global_rect().get_center())
		assert_eq(book.current, "appearance_slime")
		if motions == "on":
			assert_true(book._fx._back)
			assert_eq(book._fx._shots.size(), 2, "となりの頁へは紙が1枚")
		await _key(KEY_ESCAPE)
		assert_eq(book.current, "", "%s: めくっている途中の Esc は一覧へ" % motions)
		assert_true(book._list.visible)
		assert_false(book._page.visible)
		assert_eq(book._list.stickers.size(), 5)
		await _key(KEY_ESCAPE)
		assert_false(book.visible, "%s: もう一度で閉じる" % motions)
		await _frames(2)
		assert_eq(_shots_left(book), 0, "写しが残らない")
		assert_eq(book.find_children("*", "RBMBossBookFx", true, false).size(), 0)
		assert_same(_view.gui_get_focus_owner(), root._book_button)
		RBMDeskFx.mode = "off"
		_view.queue_free()
		await _frames(2)

func test_closing_reopening_and_changing_the_language_during_the_motion_is_safe() -> void:
	_give(["slime", "wolf"])
	var root := await _home()
	var book := root._boss_book
	RBMDeskFx.mode = "on"
	book.open()
	await _frames(1)
	book.close()
	assert_false(book.visible)
	assert_eq(book._dim, 1.0)
	book.open()
	await _frames(1)
	RBMLocale.set_locale("en")
	await _frames(2)
	assert_true(book.visible)
	assert_true(book._list.visible)
	assert_eq(book._close.text, "Close")
	book.show_boss("appearance_wolf")
	await _frames(1)
	RBMLocale.set_locale("ja")
	await _frames(2)
	assert_eq(book.current, "appearance_wolf")
	assert_true(book._page.visible)
	book.show_list()
	_view.queue_free()
	await _frames(3)
	assert_eq(RBMBossBookRecord.opened().size(), 2)

## めくれる紙は、始めは平ら・終わりは反対側で平ら。どの途中でも長さが同じで、机の下へ沈まない。
func test_the_turning_sheet_starts_and_ends_flat() -> void:
	for t in [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]:
		var parts := RBMBossBookFx._sheet(t)
		var length := 0.0
		for q: Array in parts:
			assert_gte(q[2], -0.01, "t=%.1f" % t)
			length += absf((q[1] - q[0]) / cos(q[3])) if absf(cos(q[3])) > 0.01 else RBMBossBookFx.PW / parts.size()
		assert_almost_eq(length, RBMBossBookFx.PW, 0.5, "t=%.1f" % t)
	assert_almost_eq(RBMBossBookFx._sheet(0.0)[43][1], RBMBossBookFx.HOLE + RBMBossBookFx.PW, 0.01)
	assert_almost_eq(RBMBossBookFx._sheet(1.0)[43][1], -RBMBossBookFx.HOLE - RBMBossBookFx.PW, 0.01)

# ---------------------------------------------------------------------------
# 保存した時の、はがして貼る演出
# ---------------------------------------------------------------------------

func _save_screen(root: RBMGameRoot, appearance: String) -> RBMCreatorMain:
	root._show_only(root.creator_entry)
	root.creator_entry.enter_create()
	root.creator_entry._on_new_pressed()
	await _frames(1)
	root.creator_entry._on_choose_simple_mode_pressed()
	await _frames(2)
	var main := root.creator_entry.main
	_fill(main.draft, appearance, "貼るボス")
	main.press_save()
	await _frames(2)
	return main

func _sticker_fx(view: Node) -> RBMBossStickerFx:
	for c in view.get_children():
		if c is RBMBossStickerFx and (c as RBMBossStickerFx).is_playing():
			return c
	return null

func test_saving_plays_the_sticker_once_and_ends_the_same_without_it() -> void:
	for motions in ["on", "off"]:
		_remove_recursive(TEST_ROOT)
		RBMDeskFx.mode = "off"
		var root := await _home()
		var main := await _save_screen(root, "appearance_dragon")
		RBMDeskFx.mode = motions
		var view := main._save_view
		view._on_save_new_pressed()
		assert_eq(RBMBossBookRecord.opened(), ["appearance_dragon"] as Array[String], "%s: 演出の前に、もう記録してある" % motions)
		assert_null(_sticker_fx(view), "棚にしまい終わるまでは出ない")
		if motions == "on":
			for c in view.get_children():
				if c is RBMShelveFx:
					c.skip()
			var fx := _sticker_fx(view)
			assert_not_null(fx, "棚の後に出る")
			for f in [10.0, 30.0, 44.0, 50.0, 60.0, 73.0, 78.0, 90.0, 120.0, 150.0]:
				fx.jump(f)
				await _frames(1)
			assert_eq(fx._list.waiting, "", "貼り終わっている")
			await _click(view._home_button.get_global_rect().get_center())
			assert_true(view._success_panel.is_visible_in_tree(), "動いている間のクリックは後ろに届かない")
			await _frames(2)
			assert_null(_sticker_fx(view), "クリックで終わる")
			assert_eq(view.find_children("*", "RBMBossStickerFx", true, false).size(), 0)
			assert_eq(main.new_book_sticker, "")
		assert_true(view._success_panel.visible)
		# もう一度保存しても、もう出ない
		main.press_save()
		await _frames(1)
		view._on_overwrite_pressed()
		for c in view.get_children():
			if c is RBMShelveFx:
				c.skip()
		assert_null(_sticker_fx(view), "%s: 2回目は出ない" % motions)
		_view.queue_free()
		await _frames(2)

func test_leaving_the_screen_while_the_sticker_moves_is_safe() -> void:
	var root := await _home()
	var main := await _save_screen(root, "appearance_slime")
	RBMDeskFx.mode = "on"
	main._save_view._on_save_new_pressed()
	for c in main._save_view.get_children():
		if c is RBMShelveFx:
			c.skip()
	assert_not_null(_sticker_fx(main._save_view))
	_view.queue_free()
	await _frames(3)
	assert_eq(RBMBossBookRecord.opened(), ["appearance_slime"] as Array[String])
