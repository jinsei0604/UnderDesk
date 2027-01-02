extends GutTest
## アカウントページ（2026-12-03 案C → 2026-12-07 案B から「最近倒したボス」を除いた形。rbm_account_page.gd・rbm_account_stats.gd）と、
## 討伐記録に残す名前（rbm_defeat_record.gd）、アカウントの画像（rbm_avatar.gd、2026-12-07）。
## 挑戦・勝利の回数・記録を始めた日・壊れたファイル、倒したボスの名前の記録と統合、名札の数・入口・一覧・空の時・言語、
## 画像の保存・サーバーへ伝えたかの印・選ぶ窓・作者の画像。

const TEST_DIR := "user://test_account_page"
## ページを開いた時に裏で読み始める画像の補助（avatar_images_ready.gd。headless の描画は裏で同時にテクスチャを作ると壊れるため）。
const AvatarImagesReady := preload("res://tests/bossmaker/avatar_images_ready.gd")
## 裏で本当に読ませる画像（これ以外は先に読んで持っておく。1枚だけなら裏のスレッド同士がぶつからない）。
const BACKGROUND_ID := "tank_awakened"

var _held_images: Array = []

func before_all() -> void:
	_held_images = AvatarImagesReady.hold([BACKGROUND_ID])

func after_all() -> void:
	AvatarImagesReady.wait_for_background_loads()
	_held_images.clear()

func before_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR + "/stages")
	_clear(TEST_DIR)

func after_each() -> void:
	assert_true(AvatarImagesReady.wait_for_background_loads(), "no picture is still loading in the background (nothing carries over)")
	_clear(TEST_DIR)
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	TranslationServer.set_locale("ja")

func _clear(dir: String) -> void:
	var abs := ProjectSettings.globalize_path(dir)
	if not DirAccess.dir_exists_absolute(abs):
		return
	var d := DirAccess.open(abs)
	for sub in d.get_directories():
		_clear(dir + "/" + sub)
	for f in d.get_files():
		DirAccess.remove_absolute(abs + "/" + f)
	DirAccess.remove_absolute(abs)

# --- 挑戦・勝利の回数 ------------------------------------------------------------
func test_counts_start_at_zero_and_remember_the_start_day() -> void:
	var stats := RBMAccountStats.new("local")
	stats.load_stats()
	assert_eq(stats.challenges(), 0)
	assert_eq(stats.wins(), 0)
	assert_almost_eq(float(stats.since_unix()), Time.get_unix_time_from_system(), 5.0)
	stats.add_challenge()
	stats.add_challenge()
	stats.add_win()
	var again := RBMAccountStats.new("local")
	again.load_stats()
	assert_eq([again.challenges(), again.wins(), again.since_unix()], [2, 1, stats.since_unix()], "saved and read back")

func test_each_account_has_its_own_counts() -> void:
	var a := RBMAccountStats.new("76561198000000001")
	a.add_win()
	var b := RBMAccountStats.new("76561198000000002")
	b.load_stats()
	assert_eq(b.wins(), 0)
	assert_ne(a.path(), b.path())

func test_a_broken_file_is_set_aside_and_counting_restarts() -> void:
	var stats := RBMAccountStats.new("local")
	DirAccess.make_dir_recursive_absolute(RBMAccountStats.stats_dir())
	var f := FileAccess.open(stats.path(), FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	stats.load_stats()
	assert_eq(stats.challenges(), 0)
	var moved := DirAccess.get_files_at(RBMAccountStats.stats_dir())
	assert_true(Array(moved).any(func(n): return str(n).contains(".corrupt.")), "the broken file is kept aside")

# --- 倒したボスの名前 ------------------------------------------------------------
func test_defeat_records_keep_the_name_look_and_author() -> void:
	var book := RBMDefeatRecord.new("local")
	book.load_records()
	assert_true(book.record_clear("b1", "advanced", 0.2, 100, false, {"name": "紅蓮の竜王", "appearance": "appearance_dragon", "author": "takumi"}))
	var e: Dictionary = book.data.bosses["b1"]
	assert_eq([e.name, e.appearance, e.author], ["紅蓮の竜王", "appearance_dragon", "takumi"])
	var again := RBMDefeatRecord.new("local")
	again.load_records()
	assert_eq(str(again.data.bosses["b1"].get("name", "")), "紅蓮の竜王", "the name is saved")
	assert_eq(again.counts(), {"simple": 0, "hardcore": 1, "hard": 0}, "counting is unchanged")

func test_merging_fills_a_missing_name_from_the_other_copy() -> void:
	var older := {"bosses": {"b1": {"mode": "simple", "rate": 0.5, "hard": false, "at": 10}}}
	var newer := {"bosses": {"b1": {"mode": "simple", "rate": 0.5, "hard": true, "at": 20, "name": "ぷるぷる"}}}
	var merged := RBMDefeatRecord.merge(older, newer)
	var e: Dictionary = merged.bosses["b1"]
	assert_eq(int(e.at), 10, "the earlier clear is kept")
	assert_true(bool(e.hard), "a rare clear is never removed")
	assert_eq(str(e.get("name", "")), "ぷるぷる", "the name comes from the other copy")

func test_old_records_without_names_still_work() -> void:
	var merged := RBMDefeatRecord.merge({"bosses": {"b1": {"mode": "advanced", "at": 5}}}, {})
	assert_false((merged.bosses["b1"] as Dictionary).has("name"))

# --- ページ ----------------------------------------------------------------
func _values() -> Dictionary:
	return {"name": "テストの名前", "since_unix": 1764900000, "counts": {"simple": 4, "hardcore": 2, "hard": 1}, "challenges": 12, "wins": 7,
		"defeated": [
			{"boss_id": "b1", "name": "古い勝ち", "appearance": "appearance_slime", "author": "a", "mode": "simple", "hard": false, "at": 100},
			{"boss_id": "b2", "name": "", "appearance": "", "author": "", "mode": "advanced", "hard": true, "at": 300},
			{"boss_id": "b3", "name": "新しい勝ち", "appearance": "appearance_dragon", "author": "b", "mode": "advanced", "hard": false, "at": 200}],
		"made": [
			{"boss_name": "下書き", "appearance_id": "appearance_golem", "creator_mode": "simple", "status": "draft", "online_published": false, "updated_unix_time": 1},
			{"boss_name": "公開した", "appearance_id": "appearance_knight", "creator_mode": "advanced", "status": "clear_checked", "online_published": true, "updated_unix_time": 2}]}

func _page(values: Dictionary) -> RBMAccountPage:
	var page := RBMAccountPage.new()
	page.data_source = func(): return values
	add_child_autofree(page)
	page.open()
	# 開いた時に裏で読み始めた画像が読み終わるまで、フレームを進めない（読んでいる間に本体のスレッドでテクスチャを作らない）
	assert_true(AvatarImagesReady.wait_for_background_loads(), "the pictures started in the background finish loading")
	await get_tree().process_frame
	return page

func _text(page: Node, path: String) -> String:
	var parts := path.split("/")
	var n: Node = page
	for p in parts:
		n = n.find_child(p, true, false)
		if n == null:
			return "<missing %s>" % p
	return (n as Label).text if n is Label else (n as Button).text

func test_the_card_shows_the_records_and_counts() -> void:
	var page := await _page(_values())
	assert_true(page.visible)
	assert_eq(_text(page, "PlayerNameLabel"), "テストの名前")
	assert_eq(_text(page, "StatSimple/ValueLabel"), "4")
	assert_eq(_text(page, "StatHardcore/ValueLabel"), "2")
	assert_eq(_text(page, "StatHard/ValueLabel"), "1")
	assert_eq(_text(page, "LineChallengesValue"), "12")
	assert_eq(_text(page, "LineWinsValue"), "7")
	assert_eq(_text(page, "DefeatedBossesButton/ValueLabel"), "3 体")
	assert_eq(_text(page, "MadeBossesButton/ValueLabel"), "2 体")
	assert_eq(_text(page, "PublishedBossesButton/ValueLabel"), "1 体")
	assert_eq(_text(page, "SinceLabel"), "記録の開始 " + RBMAccountPage.date_text(1764900000))
	assert_null(page.find_child("Achievement*", true, false), "no achievements (2026-12-03 decision)")

## 2026-12-07: 案B から「最近倒したボス」の棚を除いた形。お気に入りの入口は出さない。
func test_the_layout_has_no_shelf_and_no_favorites() -> void:
	var page := await _page(_values())
	assert_null(page.find_child("FavoritesButton", true, false), "favorites come after release")
	assert_null(page.find_child("*Shelf*", true, false), "no recent-defeats shelf")
	var card := page.find_child("ProfileCard", true, false) as Control
	var navs: Array = ["DefeatedBossesButton", "MadeBossesButton", "PublishedBossesButton"].map(func(n): return page.find_child(n, true, false) as Control)
	var top := card.position.y
	var bottom: float = (navs[0] as Control).position.y + (navs[0] as Control).size.y
	assert_almost_eq((top - RBMAccountPage.CONTENT_TOP) - (RBMAccountPage.CONTENT_BOTTOM - bottom), 0.0, 1.0, "the card and the entries are centred vertically")
	for n in navs:
		assert_gt((n as Control).position.y, card.position.y + card.size.y, "entries are below the card")
		assert_almost_eq((n as Control).position.y, (navs[0] as Control).position.y, 0.1)

func test_published_bosses_have_their_own_list() -> void:
	var page := await _page(_values())
	(page.find_child("PublishedBossesButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var rows := page.find_child("AccountListRows", true, false)
	assert_eq(rows.get_child_count(), 1)
	assert_eq((rows.get_child(0).find_child("NameLabel", true, false) as Label).text, "公開した")
	var v := _values()
	for m in v["made"]:
		m["online_published"] = false
	var empty_page := await _page(v)
	(empty_page.find_child("PublishedBossesButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq(_text(empty_page, "AccountListEmpty"), "公開中のボスはありません。ボス作成の最後の画面でオンラインに公開できます。")

func test_defeated_bosses_are_listed_newest_first_with_tags() -> void:
	var page := await _page(_values())
	(page.find_child("DefeatedBossesButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var rows := page.find_child("AccountListRows", true, false)
	assert_eq(rows.get_child_count(), 3)
	var names: Array = []
	for r in rows.get_children():
		names.append((r.find_child("NameLabel", true, false) as Label).text)
	assert_eq(names, ["（名前の記録なし）", "新しい勝ち", "古い勝ち"])
	var first_tags: Array = []
	for c in rows.get_child(0).get_children():
		if c is Label and c.get_theme_stylebox("normal") is StyleBoxFlat and c.name != "NameLabel" and c.name != "DateLabel":
			first_tags.append(c.text)
	assert_true(first_tags.has("HARDCORE") and first_tags.has("難関"))
	(page.find_child("AccountListBackButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_not_null(page.find_child("ProfileCard", true, false), "back to the card")

func test_made_bosses_show_their_state() -> void:
	var page := await _page(_values())
	(page.find_child("MadeBossesButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var rows := page.find_child("AccountListRows", true, false)
	assert_eq(rows.get_child_count(), 2)
	assert_eq((rows.get_child(0).find_child("NameLabel", true, false) as Label).text, "公開した", "newest first")

func test_empty_lists_say_so() -> void:
	var v := _values()
	v["defeated"] = []
	var page := await _page(v)
	(page.find_child("DefeatedBossesButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq(_text(page, "AccountListEmpty"), "まだ倒したボスはいません。挑戦で勝つと、ここに並びます。")

func test_back_closes_and_signals() -> void:
	var page := await _page(_values())
	watch_signals(page)
	(page.find_child("AccountBackButton", true, false) as Button).pressed.emit()
	assert_false(page.visible)
	assert_signal_emitted(page, "closed")

func test_the_page_follows_the_language() -> void:
	TranslationServer.set_locale("en")
	var page := await _page(_values())
	assert_eq((page.find_child("AccountWindow", true, false) as RBMDesktopParts.PcWindow).title, "Account")
	assert_eq(_text(page, "ChangeAvatarButton"), "Change Picture")
	(page.find_child("ChangeAvatarButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq((page.find_child("AvatarPickerWindow", true, false) as RBMDesktopParts.PcWindow).title, "Choose a Picture")
	assert_eq(_text(page, "AvatarPickerChoiceName"), "Default Icon")
	TranslationServer.set_locale("ja")
	page.refresh_locale()
	await get_tree().process_frame
	assert_eq((page.find_child("AccountWindow", true, false) as RBMDesktopParts.PcWindow).title, "アカウント")

# --- アカウントの画像（2026-12-07） ---------------------------------------------------
func test_the_avatar_is_saved_per_account_with_a_sync_mark() -> void:
	var stats := RBMAccountStats.new("local")
	stats.load_stats()
	assert_eq(stats.avatar(), RBMAvatar.DEFAULT, "the default icon at first")
	assert_false(stats.avatar_needs_sync(), "nothing to send at first")
	stats.set_avatar("musha")
	var again := RBMAccountStats.new("local")
	again.load_stats()
	assert_eq(again.avatar(), "musha")
	assert_true(again.avatar_needs_sync(), "not yet sent to the server")
	assert_eq(RBMAccountStats.saved_avatar("local"), "musha")
	again.mark_avatar_synced("lion")
	assert_true(again.avatar_needs_sync(), "a different picture was sent: still to send")
	again.mark_avatar_synced("musha")
	assert_false(again.avatar_needs_sync())
	again.add_win()
	assert_eq(again.avatar(), "musha", "counting keeps the picture")
	var other := RBMAccountStats.new("76561198000000002")
	other.load_stats()
	assert_eq(other.avatar(), RBMAvatar.DEFAULT, "each account has its own picture")
	assert_eq(RBMAccountStats.saved_avatar("76561198000000003"), RBMAvatar.DEFAULT)
	assert_false(FileAccess.file_exists(RBMAccountStats.new("76561198000000003").path()), "reading the picture does not create the file")

func test_an_old_stats_file_or_an_unknown_picture_falls_back_to_the_default() -> void:
	var stats := RBMAccountStats.new("local")
	DirAccess.make_dir_recursive_absolute(RBMAccountStats.stats_dir())
	var f := FileAccess.open(stats.path(), FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": RBMAccountStats.FORMAT, "version": 1, "since": 5, "challenges": 3, "wins": 1}))
	f.close()
	stats.load_stats()
	assert_eq([stats.challenges(), stats.avatar(), stats.avatar_needs_sync()], [3, RBMAvatar.DEFAULT, false])
	assert_eq(stats.player_name(), "", "a file from before the name existed: 無名")
	stats.set_avatar("not_a_picture")
	assert_eq(stats.avatar(), RBMAvatar.DEFAULT)

func test_avatar_choices_and_names() -> void:
	var choices := RBMAvatar.choices()
	assert_eq(choices.size(), 1 + 5 + 5 + RBMVisualAssets.BOSS_IDS.size() + 10 + 15 + 5)
	assert_eq(choices[0], RBMAvatar.DEFAULT, "the default icon comes first")
	assert_eq(choices.slice(1, 6), ["hero", "butler", "healer", "samurai", "tank"])
	assert_eq(choices.slice(6, 11), ["hero_awakened", "butler_awakened", "healer_awakened", "samurai_awakened", "tank_awakened"], "then the awakened allies")
	assert_eq(choices.slice(11, 26), RBMVisualAssets.BOSS_IDS, "then the bosses")
	assert_eq(RBMAvatar.boss_awakened_choices(), ["dragon_awakened", "musha_awakened", "astronaut_awakened", "gentleman_awakened", "plush_awakened",
		"hero_boss_awakened", "lion_awakened", "flower_awakened", "lava_awakened", "clock_awakened"], "every boss that has an awakened look")
	assert_eq(choices.slice(36, 51), RBMAvatar.boss_sigil_choices(), "then the boss sigils")
	assert_eq(choices.slice(51), ["sigil_hero", "sigil_butler", "sigil_healer", "sigil_samurai", "sigil_tank"], "the ally gear, last")
	for id in RBMVisualAssets.BOSS_IDS:
		assert_true(RBMAvatar.boss_sigil_choices().has("sigil_" + str(id)), "every boss has a sigil: %s" % id)
	assert_true(RBMAvatar.is_sigil("sigil_musha"))
	assert_false(RBMAvatar.is_sigil("sigil_nobody"))
	assert_eq(RBMAvatar.normalize("sigil_nobody"), RBMAvatar.DEFAULT)
	assert_eq(RBMAvatar.display_name("sigil_musha"), "墨の円相と刀")
	assert_eq(RBMAvatar.display_name("sigil_butler"), "銀の呼び鈴")
	assert_eq(RBMAvatar.aura_color("sigil_lion").a, 0.0, "a sigil has no aura frame")
	assert_eq(RBMAvatar.normalize(" lion "), "lion")
	assert_eq(RBMAvatar.normalize("Lion"), RBMAvatar.DEFAULT)
	assert_eq(RBMAvatar.normalize("dragon_awakened"), "dragon_awakened")
	assert_eq(RBMAvatar.normalize("slime_awakened"), RBMAvatar.DEFAULT, "the slime has no awakened look")
	assert_eq(RBMAvatar.normalize("someone_awakened"), RBMAvatar.DEFAULT)
	assert_eq(RBMAvatar.normalize("_awakened"), RBMAvatar.DEFAULT)
	assert_true(RBMAvatar.is_awakened("tank_awakened"))
	assert_false(RBMAvatar.is_awakened("hero_boss"))
	assert_eq(RBMAvatar.display_name("butler"), "老執事")
	assert_eq(RBMAvatar.display_name("clock"), "振り子の給仕長")
	assert_eq(RBMAvatar.display_name(""), "初期のアイコン")
	assert_eq(RBMAvatar.display_name("butler_awakened"), "老執事（覚醒後）")
	assert_eq(RBMAvatar.display_name("musha_awakened"), "朽ちた機械武者（覚醒後）")
	for id in choices:
		assert_true(RBMAvatar.is_known(id))
		assert_true(str(id).length() <= RBMAvatar.MAX_LENGTH and RegEx.create_from_string("^[a-z0-9_]{0,40}$").search(str(id)) != null, "the server accepts %s" % id)

func test_the_trial_offers_only_its_bosses() -> void:
	RBMEdition.set_demo_for_testing(true)
	var bosses := RBMAvatar.boss_choices()
	RBMEdition.reset_for_testing()
	RBMEdition.set_demo_for_testing(true)
	var awakened := RBMAvatar.boss_awakened_choices()
	var allies_awakened := RBMAvatar.ally_awakened_choices()
	RBMEdition.reset_for_testing()
	RBMEdition.set_demo_for_testing(true)
	var sigils := RBMAvatar.boss_sigil_choices()
	var gear := RBMAvatar.ally_sigil_choices()
	RBMEdition.reset_for_testing()
	assert_eq(sigils, ["sigil_slime", "sigil_dragon", "sigil_ghost", "sigil_musha"], "the trial bosses' sigils")
	assert_eq(gear.size(), 5, "every ally's gear")
	assert_eq(awakened, ["dragon_awakened", "musha_awakened"], "only the trial bosses that awaken")
	assert_eq(allies_awakened.size(), 5, "every ally's awakened picture")
	assert_eq(bosses, ["slime", "dragon", "ghost", "musha"], "the trial's four bosses, in the usual order")
	assert_eq(bosses.size(), RBMEdition.DEMO_APPEARANCES.size())
	for b in bosses:
		assert_true(RBMEdition.DEMO_APPEARANCES.has("appearance_" + b))

func test_the_default_icon_and_faces() -> void:
	var img := RBMAvatar.default_image()
	assert_eq(img.get_size(), Vector2i(RBMAvatar.DEFAULT_GRID, RBMAvatar.DEFAULT_GRID))
	assert_gt(img.get_pixel(16, 12).a, 0.99, "the head is drawn")
	var default_pic := RBMAvatar.build("", 64, "Pic") as TextureRect
	autofree(default_pic)
	assert_eq(default_pic.texture, RBMAvatar.default_texture())
	var unknown := RBMAvatar.build("someday_new_picture", 64, "Pic") as TextureRect
	autofree(unknown)
	assert_eq(unknown.texture, RBMAvatar.default_texture(), "a picture this version does not know shows the default icon")
	var face := RBMAvatar.build("musha", 64, "Pic") as TextureRect
	autofree(face)
	assert_eq(face.texture, load(RBMAvatar.image_path("musha")), "a boss picture is the image made beforehand")
	assert_eq(face.size, Vector2(64, 64))

## 前もって作った画像（tools/make_account_avatars.gd）が、今の切り出し・オーラで作り直した物と同じ（作り直し忘れを見つける）。
func test_the_images_made_beforehand_are_up_to_date() -> void:
	var MakeAvatars := load("res://tools/make_account_avatars.gd")
	var ids: Array[String] = MakeAvatars.all_ids()
	assert_eq(ids.size(), RBMAvatar.choices().size() - 1, "every picture but the default icon")
	for id in ids:
		var path := RBMAvatar.image_path(id)
		assert_true(ResourceLoader.exists(path, "Texture2D"), "%s is imported" % path)
		var saved := Image.load_from_file(ProjectSettings.globalize_path(path))
		var made := RBMAvatar.image(id)
		assert_not_null(made, id)
		if saved == null or made == null:
			continue
		saved.convert(Image.FORMAT_RGBA8)
		assert_eq(saved.get_size(), made.get_size(), id)
		assert_true(saved.get_data() == made.get_data(), "%s matches; run tools/make_account_avatars.gd again" % id)
		assert_lte(made.get_width(), RBMAvatar.MAX_IMAGE, id)

## 覚醒の画像: 背景とオーラがあり（角が透明でない）、枠はオーラの色。通常の画像は背景が透明。
func test_awakened_pictures_have_an_aura() -> void:
	var sigil := RBMAvatar.image("sigil_dragon")
	assert_eq(sigil.get_size(), Vector2i(32, 32), "a sigil is a 32x32 pixel picture like the default icon")
	assert_eq(sigil.get_pixel(0, 0).a, 1.0, "with its own background")
	for pair in [["hero", "hero_awakened"], ["lion", "lion_awakened"], ["astronaut", "astronaut_awakened"]]:
		var normal := RBMAvatar.image(str(pair[0]))
		var awakened := RBMAvatar.image(str(pair[1]))
		assert_eq(normal.get_pixel(0, 0).a, 0.0, "%s: no background" % pair[0])
		assert_eq(awakened.get_pixel(0, 0).a, 1.0, "%s: aura background" % pair[1])
		assert_false(normal.get_data() == awakened.get_data())
	assert_eq(RBMAvatar.aura_color("lion_awakened"), Color("f29424"), "the lion's golden aura")
	assert_eq(RBMAvatar.aura_color("samurai_awakened"), Color("a4f255"))
	assert_eq(RBMAvatar.aura_color("lion").a, 0.0, "no aura when not awakened")
	var framed := RBMAvatar.build_framed("lion_awakened", Rect2(0, 0, 20, 20), Color.WHITE, "F")
	autofree(framed)
	assert_eq((framed.get_theme_stylebox("panel") as StyleBoxFlat).border_color, Color(Color("f29424"), 0.75), "the frame takes the aura color")
	var plain := RBMAvatar.build_framed("lion", Rect2(0, 0, 20, 20), Color.WHITE, "F")
	autofree(plain)
	assert_eq((plain.get_theme_stylebox("panel") as StyleBoxFlat).border_color, Color.WHITE)

func test_pictures_load_in_the_background_when_the_page_opens() -> void:
	# 前のテストで読んだ（または読み始めた）分を受け取ってから捨て、画像がメモリに無い状態から始める
	if RBMAvatar._requested.has(BACKGROUND_ID):
		RBMAvatar.texture(BACKGROUND_ID)
	RBMAvatar.clear_cache()
	var path := RBMAvatar.image_path(BACKGROUND_ID)
	assert_false(ResourceLoader.has_cached(path), "the picture is not in memory before the page opens")
	await _page(_values())
	assert_true(RBMAvatar._requested.has(BACKGROUND_ID), "opening the page started reading it in the background")
	var t := RBMAvatar.texture(BACKGROUND_ID)
	assert_false(RBMAvatar._requested.has(BACKGROUND_ID), "texture() took the background result")
	assert_eq(t, load(path), "the same image, read in the background")
	assert_eq(RBMAvatar.texture(BACKGROUND_ID), t, "read once")

func test_the_card_shows_the_chosen_picture() -> void:
	var v := _values()
	var page := await _page(v)
	var pic := page.find_child("AvatarFrame", true, false).get_node("Avatar") as TextureRect
	assert_eq(pic.texture, RBMAvatar.default_texture(), "no picture chosen: the default icon")
	v["avatar"] = "lion"
	var page2 := await _page(v)
	var face := page2.find_child("AvatarFrame", true, false).get_node("Avatar") as TextureRect
	assert_eq(face.texture, RBMAvatar.texture("lion"))
	assert_ne(face.texture, RBMAvatar.default_texture())

func test_choosing_a_picture() -> void:
	var v := _values()
	v["avatar"] = "hero"
	var page := await _page(v)
	watch_signals(page)
	(page.find_child("ChangeAvatarButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var picker := page.find_child("AvatarPicker", true, false)
	assert_not_null(picker)
	assert_eq(page.picker_choice(), "hero", "starts on the current picture")
	assert_eq(picker.find_children("AvatarChoice_*", "Button", true, false).size(), RBMAvatar.choices().size())
	var default_tile := picker.find_child("AvatarChoice_default", true, false) as Button
	assert_not_null(default_tile, "the default icon can be chosen")
	assert_true((picker.find_child("AvatarChoice_hero", true, false).get_node("SelectedRing") as Control).visible)
	(picker.find_child("AvatarChoice_gentleman", true, false) as Button).pressed.emit()
	assert_eq(page.picker_choice(), "gentleman")
	assert_false((picker.find_child("AvatarChoice_hero", true, false).get_node("SelectedRing") as Control).visible)
	await get_tree().process_frame
	assert_eq(_text(page, "AvatarPickerChoiceName"), "異形紳士")
	# やめる: 何も変えない
	(page.find_child("AvatarPickerCancelButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_null(page.find_child("AvatarPicker", true, false))
	assert_signal_not_emitted(page, "avatar_chosen")
	assert_eq(page.current_avatar(), "hero")
	# 決める: 名札の画像が変わり、avatar_chosen
	(page.find_child("ChangeAvatarButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(page.find_child("AvatarChoice_default", true, false) as Button).pressed.emit()
	(page.find_child("AvatarPickerOkButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_signal_emitted_with_parameters(page, "avatar_chosen", [RBMAvatar.DEFAULT])
	assert_eq(page.current_avatar(), RBMAvatar.DEFAULT)
	assert_eq((page.find_child("AvatarFrame", true, false).get_node("Avatar") as TextureRect).texture, RBMAvatar.default_texture())
	assert_null(page.find_child("AvatarPicker", true, false))

## 画像の一覧は窓の中でスクロールする。選んでいる画像（一番下の覚醒したボスでも）が見える所から始まる。
func test_the_picker_scrolls_inside_the_window() -> void:
	var v := _values()
	v["avatar"] = "clock_awakened"
	var page := await _page(v)
	watch_signals(page)
	page.open_picker(page.current_avatar())
	for i in range(3):
		await get_tree().process_frame
	var scroll := page.find_child("AvatarPickerScroll", true, false) as ScrollContainer
	assert_not_null(scroll)
	var list := scroll.get_node("AvatarPickerList") as Control
	assert_gt(list.custom_minimum_size.y, scroll.size.y, "more pictures than fit: it scrolls")
	# 2026-12-21 画像を選ぶ窓: 選んだ画像は一覧の右
	assert_lte(scroll.position.x + scroll.size.x, (page.find_child("AvatarPickerPreview", true, false) as Control).position.x, "left of the chosen picture")
	assert_eq(list.find_children("AvatarChoice_*", "Button", true, false).size(), RBMAvatar.choices().size(), "every picture is in the list")
	for caption in ["AvatarPickerDefaultCaption", "AvatarPickerAlliesCaption", "AvatarPickerAlliesAwakenedCaption", "AvatarPickerBossesCaption", "AvatarPickerBossesAwakenedCaption",
			"AvatarPickerBossSigilsCaption", "AvatarPickerAllySigilsCaption"]:
		assert_not_null(list.find_child(caption, true, false), caption)
	var last := list.find_child("AvatarChoice_clock_awakened", true, false) as Button
	var gear := list.find_child("AvatarChoice_sigil_tank", true, false) as Button
	assert_gt(gear.position.y, last.position.y, "the sigils come after the awakened bosses")
	assert_gt(scroll.scroll_vertical, 0, "starts scrolled to the chosen picture")
	assert_true(scroll.get_global_rect().encloses(last.get_global_rect()), "the chosen picture is visible")
	assert_eq(last.mouse_filter, Control.MOUSE_FILTER_PASS, "the wheel over a picture scrolls the list")
	(list.find_child("AvatarChoice_samurai_awakened", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_eq(_text(page, "AvatarPickerChoiceName"), "侍（覚醒後）")
	(page.find_child("AvatarPickerOkButton", true, false) as Button).pressed.emit()
	assert_signal_emitted_with_parameters(page, "avatar_chosen", ["samurai_awakened"])
	assert_eq(page.current_avatar(), "samurai_awakened")

func test_choosing_the_same_picture_sends_nothing() -> void:
	var page := await _page(_values())
	watch_signals(page)
	page.open_picker(page.current_avatar())
	(page.find_child("AvatarPickerOkButton", true, false) as Button).pressed.emit()
	assert_signal_not_emitted(page, "avatar_chosen")

func test_defeated_rows_show_the_author_picture() -> void:
	var v := _values()
	v["defeated"][2]["author_avatar"] = "lion"
	var page := await _page(v)
	(page.find_child("DefeatedBossesButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	var rows := page.find_child("AccountListRows", true, false)
	var with_author := rows.get_child(1)
	assert_eq((with_author.find_child("NameLabel", true, false) as Label).text, "新しい勝ち")
	assert_eq((with_author.find_child("AuthorAvatar", true, false).get_node("Picture") as TextureRect).texture, RBMAvatar.texture("lion"))
	var old_record := rows.get_child(2)
	assert_eq((old_record.find_child("AuthorAvatar", true, false).get_node("Picture") as TextureRect).texture, RBMAvatar.default_texture(), "records from before 2026-12-07 show the default icon")
	assert_null(rows.get_child(0).find_child("AuthorAvatar", true, false), "no author, no picture")

func test_defeat_records_keep_the_author_picture() -> void:
	var book := RBMDefeatRecord.new("local")
	book.load_records()
	book.record_clear("b1", "simple", 0.5, 100, false, {"name": "n", "appearance": "appearance_slime", "author": "a", "author_avatar": "clock"})
	var again := RBMDefeatRecord.new("local")
	again.load_records()
	assert_eq(str(again.data.bosses["b1"].get("author_avatar", "")), "clock")

# --- 名前（2026-12-07。Steam の名前は出さない・初期は無名・自分で決める） ----------------------------
func test_the_name_starts_empty_and_is_saved_per_account() -> void:
	var stats := RBMAccountStats.new("local")
	stats.load_stats()
	assert_eq(stats.player_name(), "", "no name at first (shown as 無名)")
	stats.set_player_name("  かさ  ")
	var again := RBMAccountStats.new("local")
	again.load_stats()
	assert_eq(again.player_name(), "かさ", "saved with the spaces trimmed")
	again.add_win()
	again.set_avatar("musha")
	assert_eq(again.player_name(), "かさ", "counting and choosing a picture keep the name")
	var other := RBMAccountStats.new("76561198000000002")
	other.load_stats()
	assert_eq(other.player_name(), "", "each account has its own name")
	again.set_player_name("")
	var cleared := RBMAccountStats.new("local")
	cleared.load_stats()
	assert_eq(cleared.player_name(), "", "an empty name goes back to 無名")

func test_names_are_cleaned_and_limited() -> void:
	assert_eq(RBMAccountStats.sanitize_name("a\nb\tc\u007f"), "abc", "no line breaks or control characters")
	assert_eq(RBMAccountStats.sanitize_name("   "), "")
	assert_eq(RBMAccountStats.sanitize_name("あ".repeat(30)), "あ".repeat(RBMAccountStats.MAX_NAME_LENGTH))
	assert_eq(RBMAccountStats.MAX_NAME_LENGTH, RBMCreatorDraft.MAX_AUTHOR_NAME_LENGTH, "the same limit as a boss author name")
	var stats := RBMAccountStats.new("local")
	DirAccess.make_dir_recursive_absolute(RBMAccountStats.stats_dir())
	var f := FileAccess.open(stats.path(), FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": RBMAccountStats.FORMAT, "version": 1, "since": 5, "name": "x\n" + "い".repeat(40)}))
	f.close()
	stats.load_stats()
	assert_eq(stats.player_name(), ("xい" + "い".repeat(40)).left(RBMAccountStats.MAX_NAME_LENGTH), "a hand-edited file is cleaned when read")

func test_an_unset_name_shows_anonymous() -> void:
	var v := _values()
	v["name"] = ""
	var page := await _page(v)
	assert_eq(_text(page, "PlayerNameLabel"), "無名")
	assert_eq(_text(page, "ChangeNameButton"), "名前を変える")
	TranslationServer.set_locale("en")
	page.refresh_locale()
	await get_tree().process_frame
	assert_eq(_text(page, "PlayerNameLabel"), "Anonymous")
	assert_eq(_text(page, "ChangeNameButton"), "Change Name")

func test_changing_the_name() -> void:
	var page := await _page(_values())
	watch_signals(page)
	(page.find_child("ChangeNameButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_not_null(page.find_child("NameEditor", true, false))
	assert_eq(page.name_editor_text(), "テストの名前", "starts with the current name")
	var edit := page.find_child("NameEdit", true, false) as LineEdit
	assert_eq(edit.max_length, RBMAccountStats.MAX_NAME_LENGTH)
	assert_eq(edit.placeholder_text, "無名")
	assert_eq(_text(page, "NameEditorCount"), "6 / 20")
	await get_tree().process_frame
	assert_true(edit.has_focus(), "ready to type")
	# やめる: 何も変えない
	edit.text = "別の名前"
	(page.find_child("NameEditorCancelButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_null(page.find_child("NameEditor", true, false))
	assert_signal_not_emitted(page, "name_chosen")
	assert_eq(_text(page, "PlayerNameLabel"), "テストの名前")
	# 決める: 名札の名前が変わり、name_chosen（前後の空白は取る）
	(page.find_child("ChangeNameButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	edit = page.find_child("NameEdit", true, false) as LineEdit
	edit.text = "  新しい名前 "
	(page.find_child("NameEditorOkButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_signal_emitted_with_parameters(page, "name_chosen", ["新しい名前"])
	assert_eq(_text(page, "PlayerNameLabel"), "新しい名前")
	assert_null(page.find_child("NameEditor", true, false))
	# 同じ名前で決めても送らない
	(page.find_child("ChangeNameButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	(page.find_child("NameEditorOkButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	assert_signal_emit_count(page, "name_chosen", 1)
	# 空にして Enter: 無名へ戻る
	(page.find_child("ChangeNameButton", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	edit = page.find_child("NameEdit", true, false) as LineEdit
	edit.text = ""
	edit.text_submitted.emit("")
	await get_tree().process_frame
	assert_signal_emit_count(page, "name_chosen", 2)
	assert_eq(get_signal_parameters(page, "name_chosen"), [""])
	assert_eq(_text(page, "PlayerNameLabel"), "無名")

## 長い名前でも「画像を変える」「名前を変える」に重ならない。記録の行もボタンに重ならない（日本語・英語）。
func test_a_long_name_and_the_record_line_stay_clear_of_the_buttons() -> void:
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		var v := _values()
		v["name"] = "あ".repeat(RBMAccountStats.MAX_NAME_LENGTH)
		v["challenges"] = 99999
		v["wins"] = 99999
		var page := await _page(v)
		var label := page.find_child("PlayerNameLabel", true, false) as Label
		var rename := page.find_child("ChangeNameButton", true, false) as Button
		var change := page.find_child("ChangeAvatarButton", true, false) as Button
		assert_eq(rename.position.x, change.position.x, "the two buttons line up")
		assert_eq(rename.size, change.size)
		# 2026-12-21 アカウント 案A: 上に「名前を変える」、その下に「画像を変える」
		assert_lt(rename.position.y + rename.size.y, change.position.y, "one above the other")
		assert_lte(label.position.x + label.size.x, change.position.x, "the name stays left of the buttons")
		var font_size := label.get_theme_font_size("font_size")
		assert_between(font_size, RBMAccountPage.NAME_FONT_MIN, RBMAccountPage.NAME_FONT_SIZE, "a long name gets smaller")
		var card := page.find_child("ProfileCard", true, false) as Control
		for n in ["SinceLabel", "LineChallengesCaption", "LineChallengesValue", "LineWinsCaption", "LineWinsValue"]:
			var l := card.find_child(n, true, false) as Label
			var used := Rect2(l.position, l.get_combined_minimum_size())
			assert_false(used.intersects(rename.get_rect()) or used.intersects(change.get_rect()), "%s (%s) stays clear of the buttons" % [n, locale])
			assert_lte(used.end.x, card.size.x - 16.0, "%s (%s) stays on the card" % [n, locale])
		page.queue_free()
		await get_tree().process_frame

## ゲームの画面から: 名札の名前はアカウントの保存の名前だけ（Steam の名前は使わない）。決めた名前はアカウントに保存される。
func test_the_game_saves_the_chosen_name_for_the_account() -> void:
	var root := RBMGameRoot.new()
	add_child_autofree(root)
	await get_tree().process_frame
	assert_eq(str(root.account_values().get("name", "x")), "", "無名 at first")
	root._account_page.open()
	assert_true(AvatarImagesReady.wait_for_background_loads(), "the pictures started in the background finish loading")
	await get_tree().process_frame
	assert_eq(_text(root._account_page, "PlayerNameLabel"), "無名")
	root._account_page.name_chosen.emit("ホームの名前")
	var stats := RBMAccountStats.new(root.challenge_entry.account_stats().account_id)
	stats.load_stats()
	assert_eq(stats.player_name(), "ホームの名前", "saved for this account")
	assert_eq(str(root.account_values().get("name", "")), "ホームの名前")

# ---------------------------------------------------------------------------
# 2026-12-08 ユーザー「アカウント名は作者名にも使おう」: 名前を変えたら、公開したボスの作者名もサーバーで書き換える。
# サーバーへ伝えた名前（name_synced）を覚える。名前に対応する前のサーバーへは、同じ名前を送り続けない（次に開いた時にもう一度）。

## 送り手の代わり（Steam・サーバーへ出ない）。送った物を覚え、決めた答えを返す。
class StubProfilePublisher:
	extends RBMBossPublisher
	var calls: Array = []
	var results: Array = []
	var shown: Array = []
	func sync_author_profile(author_avatar: String, author_name: Variant = null, show_records: Variant = null) -> Dictionary:
		calls.append([author_avatar, author_name])
		shown.append(show_records)
		if not results.is_empty():
			return results.pop_front()
		return {"ok": true, "name_saved": author_name != null, "records_saved": show_records != null, "blocked_word": ""}

func test_the_name_sync_mark_and_the_saved_name() -> void:
	var stats := RBMAccountStats.new("local")
	stats.load_stats()
	assert_false(stats.name_needs_sync(), "no name chosen: nothing to send (old bosses already have an empty author)")
	assert_eq(RBMAccountStats.saved_name("local"), "")
	stats.set_player_name("かさ")
	assert_true(stats.name_needs_sync())
	assert_eq(RBMAccountStats.saved_name("local"), "かさ")
	stats.mark_name_synced("前の名前")
	assert_true(stats.name_needs_sync(), "a different name was sent: still to send")
	stats.mark_name_synced("かさ")
	var again := RBMAccountStats.new("local")
	again.load_stats()
	assert_false(again.name_needs_sync(), "remembered in the file")
	again.set_player_name("")
	assert_true(again.name_needs_sync(), "going back to 無名 is sent too")
	# 数字でないアカウントは local に読み替えられるので、ファイルの無い Steam の番号で確かめる
	assert_false(FileAccess.file_exists(RBMAccountStats.new("76561190000000001").path()))
	assert_eq(RBMAccountStats.saved_name("76561190000000001"), "", "no file: unnamed, and no file is made")
	assert_false(FileAccess.file_exists(RBMAccountStats.new("76561190000000001").path()))

func _root_with_stub() -> Array:
	var root := RBMGameRoot.new()
	add_child_autofree(root)
	await get_tree().process_frame
	var stub := StubProfilePublisher.new()
	autofree(stub)
	root.set_avatar_publisher_for_testing(stub)
	return [root, stub]

func test_choosing_a_name_changes_the_author_name_of_published_bosses() -> void:
	var pair: Array = await _root_with_stub()
	var root: RBMGameRoot = pair[0]
	var stub: StubProfilePublisher = pair[1]
	root._account_page.name_chosen.emit("竜使いカサ")
	await get_tree().process_frame
	assert_eq(stub.calls, [[RBMAvatar.DEFAULT, "竜使いカサ"]], "the name goes with the current picture")
	var stats := RBMAccountStats.new(root.challenge_entry.account_stats().account_id)
	stats.load_stats()
	assert_false(stats.name_needs_sync())
	await root.sync_account_avatar()
	assert_eq(stub.calls.size(), 1, "nothing more to send")

## 2027-01-02: 「倒したボスの記録に名前と画像を のせる／のせない」も、変えた時に1回だけ伝える。
func test_hiding_the_name_in_the_records_is_sent_once() -> void:
	var pair: Array = await _root_with_stub()
	var root: RBMGameRoot = pair[0]
	var stub: StubProfilePublisher = pair[1]
	assert_eq(bool(root.account_values().get("show_records", false)), true, "のせる at first")
	root._account_page.show_records_chosen.emit(false)
	await get_tree().process_frame
	assert_eq(stub.shown, [false])
	assert_eq(bool(root.account_values().get("show_records", true)), false)
	await root.sync_account_avatar()
	assert_eq(stub.shown.size(), 1, "nothing more to send")
	# 名前だけを変えた時は、のせる／のせないは送らない
	root._account_page.name_chosen.emit("カサ")
	await get_tree().process_frame
	assert_eq(stub.shown, [false, null])

func test_an_older_server_that_ignores_the_choice_gets_it_again_later_without_a_loop() -> void:
	var pair: Array = await _root_with_stub()
	var root: RBMGameRoot = pair[0]
	var stub: StubProfilePublisher = pair[1]
	stub.results = [{"ok": true, "name_saved": false, "blocked_word": ""}]
	root._account_page.show_records_chosen.emit(false)
	await get_tree().process_frame
	assert_eq(stub.shown, [false], "sent once, not again and again")
	await root.sync_account_avatar()
	assert_eq(stub.shown, [false, false])

func test_an_older_server_gets_the_name_again_later_without_a_loop() -> void:
	var pair: Array = await _root_with_stub()
	var root: RBMGameRoot = pair[0]
	var stub: StubProfilePublisher = pair[1]
	stub.results = [{"ok": true, "name_saved": false, "blocked_word": ""}]
	root._account_page.name_chosen.emit("カサ")
	await get_tree().process_frame
	assert_eq(stub.calls.size(), 1, "sent once, not again and again")
	var stats := RBMAccountStats.new(root.challenge_entry.account_stats().account_id)
	stats.load_stats()
	assert_true(stats.name_needs_sync(), "the server did not save it: kept to send later")
	await root.sync_account_avatar()
	assert_eq(stub.calls.size(), 2)
	stats.load_stats()
	assert_false(stats.name_needs_sync())

func test_a_blocked_name_is_not_sent_again_and_the_picture_still_goes() -> void:
	var pair: Array = await _root_with_stub()
	var root: RBMGameRoot = pair[0]
	var stub: StubProfilePublisher = pair[1]
	var stats: RBMAccountStats = root.challenge_entry.account_stats()
	stats.set_avatar("musha")
	stats.set_player_name("porn king")
	stub.results = [{"ok": false, "name_saved": false, "blocked_word": "porn"}]
	await root.sync_account_avatar()
	await get_tree().process_frame
	assert_eq(stub.calls, [["musha", "porn king"], ["musha", null]], "refused: then the picture alone")
	stats.load_stats()
	assert_false(stats.name_needs_sync(), "the refused name is not sent again")
	assert_false(stats.avatar_needs_sync())
