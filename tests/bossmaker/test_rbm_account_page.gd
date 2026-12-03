extends GutTest
## アカウントページ（2026-12-03、案C。rbm_account_page.gd・rbm_account_stats.gd）と、討伐記録に残す名前（rbm_defeat_record.gd）。
## 挑戦・勝利の回数・記録を始めた日・壊れたファイル、倒したボスの名前の記録と統合、カードの数・入口・一覧・空の時・言語。

const TEST_DIR := "user://test_account_page"

func before_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR + "/stages")
	_clear(TEST_DIR)

func after_each() -> void:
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
	assert_eq(_text(page, "LineMadeValue"), "2")
	assert_eq(_text(page, "LinePublishedValue"), "1")
	assert_eq(_text(page, "SinceLabel"), "記録の開始 " + RBMAccountPage.date_text(1764900000))
	assert_null(page.find_child("Achievement*", true, false), "no achievements (2026-12-03 decision)")

func test_favorites_are_coming_soon_and_cannot_be_pressed() -> void:
	var page := await _page(_values())
	var fav := page.find_child("FavoritesButton", true, false) as Button
	assert_true(fav.disabled)
	assert_eq(_text(page, "FavoritesButton/ValueLabel"), "準備中")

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
	assert_eq(_text(page, "AccountTitleLabel"), "Account")
	assert_eq(_text(page, "FavoritesButton/ValueLabel"), "Coming soon")
	TranslationServer.set_locale("ja")
	page.refresh_locale()
	await get_tree().process_frame
	assert_eq(_text(page, "AccountTitleLabel"), "アカウント")
