extends GutTest
## 2026-12-07 ユーザー: 決めた BGM（MC_BGM）を全部ゲームに入れる・ホーム／ボス作成／挑戦のボス選び／アカウントにメニューの曲を流す・
## ホームの「設定」の横に、題を付けて全部の曲を聴けるページ（そのページではメニューの BGM なし）。
## - 曲のファイル（render_game.mjs で書き出し）: どれも「前奏4小節 → 本体」で、ループの戻り先＝前奏の長さ（5小節目の頭）、曲の長さどおり。
## - 音量: 曲全体の大きさ（LUFS）を REFERENCE_LUFS にそろえ、ALL_DB を足す（ボスの曲もメニューの曲も同じ基準）。
## - メニューの BGM（RBMMenuBgm）: 画面ごとの曲・戦闘の画面では止める・消してから次の曲・止めた位置から続ける。
## - BGM を聴くページ（RBMMusicRoom）: 製品版は30曲、体験版は体験版のボスの曲とメニューの曲だけ。押した曲を流す・一時停止・次の曲・閉じたら止める。
## 2026-12-07 ユーザー: 宇宙飛行士がパソコンを操作しているタイトル画面に、送ってくれた曲（作曲 偏頭痛・題「Challengers are asleep.」）。
## - タイトル画面の間（START まで）はその曲。BGM を聴くページでは題と「作曲：偏頭痛」を出す。
## 2026-12-07 ユーザー: 題を付け直す（「霧のタンゴ」「サイレンの夜」のような題はやめる・覚醒前と覚醒後で同じ題はおかしい）。
## - どの曲も「Challengers are asleep.」と同じ形の英語の短い文（どの言語でもその文）。覚醒前と覚醒後で題が違う。
## - 狼・騎士・朽ちた機械武者は漢字2文字（機械武者は覚醒前と覚醒後で対）。英語の画面ではボスに合わせた英語の題。
## - 日本語の画面では「再生中」の欄で英語の題の下に日本語の訳を小さく添える（ユーザーが案B を選んだ。一覧は英語のまま）。
## - この曲は曲の終わりで自然に消えて頭へ戻る作り（前奏4小節ではない）。ループの戻り先は音の出だし（0.67秒。その前は無音）。

const BGM_ROOT := "res://assets_bossmaker/audio/bgm/"
## [bgm/ からのパス, ♩, 1小節の4分音符の数, ループの戻り先（秒）, 曲の長さ（秒）, LUFS, 一番大きい所（dBFS）]
## ♩ が 0 の曲は前奏4小節の作りではない（タイトル画面の曲。戻り先は音の出だし）。
const TRACKS := [
	["menu/menu_title.ogg", 0, 4, 0.67, 65.75, -19.9, -1.1],
	["menu/menu_home.ogg", 100, 4, 9.6, 86.4, -14.4, -1.0],
	["menu/menu_creator.ogg", 112, 4, 8.571429, 77.142834, -13.1, -1.1],
	["menu/menu_challenge.ogg", 116, 4, 8.27585, 82.758571, -15.4, -1.0],
	["menu/menu_account.ogg", 72, 4, 13.333333, 119.999955, -17.9, -1.0],
	["hero_boss/hero_boss_normal.ogg", 124, 4, 7.741927, 81.29034, -17.7, -1.0],
	["hero_boss/hero_boss_awakened.ogg", 128, 4, 7.5, 78.75, -14.8, -1.1],
	["wolf/wolf_normal.ogg", 140, 4, 6.857143, 71.999932, -15.5, -1.0],
	["golem/golem_normal.ogg", 132, 3, 5.454535, 68.181746, -15.7, -0.9],
	["gentleman/gentleman_normal.ogg", 124, 4, 7.741927, 116.129025, -15.5, -1.1],
	["gentleman/gentleman_awakened.ogg", 140, 4, 6.857143, 102.857052, -15.1, -1.0],
	["flower/flower_normal.ogg", 112, 4, 8.571429, 89.999955, -13.8, -1.1],
	["flower/flower_awakened.ogg", 128, 4, 7.5, 78.75, -14.8, -1.1],
	["lava/lava_normal.ogg", 138, 4, 6.956531, 73.04356, -16.4, -1.7],
	["lava/lava_awakened.ogg", 152, 4, 6.315782, 66.315828, -15.4, -1.0],
	["slime/slime_normal.ogg", 132, 4, 7.272721, 76.36356, -16.1, -1.0],
	["knight/knight_normal.ogg", 132, 4, 7.272721, 76.36356, -16.7, -1.1],
	["ghost/ghost_normal.ogg", 136, 4, 7.058821, 74.117574, -13.9, -0.9],
	["dragon/dragon_normal.ogg", 150, 3, 4.8, 60.0, -15.2, -0.9],
	["dragon/dragon_awakened.ogg", 168, 4, 5.714286, 60.000023, -14.4, -1.1],
	["musha/musha_normal.ogg", 140, 4, 6.857143, 71.999932, -17.4, -1.3],
	["musha/musha_awakened.ogg", 156, 4, 6.153832, 64.615306, -14.9, -1.1],
	["astronaut/astronaut_normal.ogg", 120, 4, 8.0, 84.0, -14.6, -1.1],
	["astronaut/astronaut_awakened.ogg", 138, 4, 6.956531, 73.04356, -15.0, -1.0],
	["plush/plush_normal.ogg", 152, 3, 4.736848, 94.736893, -17.2, -0.9],
	["plush/plush_awakened.ogg", 168, 3, 4.285714, 85.714308, -14.7, -0.9],
	["lion/lion_normal.ogg", 140, 4, 6.857143, 71.999932, -15.5, -0.9],
	["lion/lion_awakened.ogg", 156, 4, 6.153832, 64.615306, -16.3, -1.3],
	["clock/clock_normal.ogg", 138, 3, 5.217392, 104.347914, -15.9, -1.0],
	["clock/clock_awakened.ogg", 152, 3, 4.736848, 94.736893, -15.4, -0.9],
]

var _saved_locale := "ja"
## アカウントページを開くと画像を裏で一度に読み始める。headless の描画は裏で同時にテクスチャを作ると壊れるので、
## 先に読んで持っておく（裏では読まずに「読み終わり」で返る。avatar_images_ready.gd）。
const AvatarImagesReady := preload("res://tests/bossmaker/avatar_images_ready.gd")
var _held_images: Array = []

func before_all() -> void:
	_held_images = AvatarImagesReady.hold()

func after_all() -> void:
	AvatarImagesReady.wait_for_background_loads()
	_held_images.clear()

func before_each() -> void:
	_saved_locale = RBMLocale.current_locale()

func after_each() -> void:
	RBMLocale.set_locale(_saved_locale)
	RBMEdition.reset_for_testing()

# ---------------------------------------------------------------------------
# 曲のファイル
# ---------------------------------------------------------------------------

func test_every_track_loops_back_to_the_end_of_its_four_bar_intro() -> void:
	for row in TRACKS:
		var path := BGM_ROOT + str(row[0])
		var stream := load(path) as AudioStreamOggVorbis
		assert_not_null(stream, "%s を読める" % row[0])
		if stream == null:
			continue
		assert_true(stream.loop, "%s は取り込みの設定でループする" % row[0])
		assert_almost_eq(stream.loop_offset, float(row[3]), 0.00001, "%s の戻り先は書き出した前奏の長さ（タイトル画面の曲は音の出だし）" % row[0])
		if int(row[1]) > 0:
			var intro := 4.0 * float(row[2]) * 60.0 / float(row[1])
			assert_almost_eq(stream.loop_offset, intro, 0.0001, "%s の戻り先は前奏4小節の後（5小節目の頭）" % row[0])
		assert_almost_eq(stream.get_length(), float(row[4]), 0.01, "%s の長さ" % row[0])

func test_there_are_no_other_bgm_files_than_the_decided_ones() -> void:
	var listed := {}
	for row in TRACKS:
		listed[str(row[0])] = true
	var found := 0
	for folder in DirAccess.get_directories_at(BGM_ROOT):
		for file in DirAccess.get_files_at(BGM_ROOT + folder):
			if file.ends_with(".ogg"):
				found += 1
				assert_true(listed.has(folder + "/" + file), "%s/%s は決めた曲の一覧にある" % [folder, file])
	assert_eq(found, TRACKS.size(), "メニュー5曲＋ボス25曲")

func test_every_boss_uses_its_decided_tracks() -> void:
	for entry in RBMCreatorAppearanceCatalog.all():
		var appearance := str(entry["id"])
		var boss_id := RBMVisualAssets.boss_asset(appearance)
		assert_eq(RBMBossBgm.path_for(boss_id, false), BGM_ROOT + "%s/%s_normal.ogg" % [boss_id, boss_id], "%s の戦闘の曲" % boss_id)
		var awakened := RBMBossBgm.path_for(boss_id, true)
		if bool(entry.get("supports_awakening", false)):
			assert_eq(awakened, BGM_ROOT + "%s/%s_awakened.ogg" % [boss_id, boss_id], "%s は覚醒後の曲に替わる" % boss_id)
		else:
			assert_eq(awakened, RBMBossBgm.path_for(boss_id, false), "%s は覚醒が無いので1曲" % boss_id)

func test_every_track_plays_at_the_reference_loudness_without_clipping() -> void:
	for row in TRACKS:
		var rel := str(row[0])
		var db := 0.0
		if rel.begins_with("menu/"):
			db = RBMBgmCatalog.menu_volume_db(rel.get_file().get_basename().trim_prefix("menu_"))
		else:
			var boss_id := rel.get_base_dir()
			db = RBMBossBgm.volume_db(boss_id, rel.ends_with("_awakened.ogg"))
		assert_almost_eq(db - RBMBossBgm.ALL_DB, RBMBossBgm.REFERENCE_LUFS - float(row[5]), 0.05, "%s は -24 LUFS にそろえる" % rel)
		assert_lt(float(row[6]) + db, -6.0, "%s の一番大きい所に足しても余裕がある" % rel)

# ---------------------------------------------------------------------------
# 曲の一覧（RBMBgmCatalog）
# ---------------------------------------------------------------------------

func test_the_catalog_lists_every_track_in_the_full_version() -> void:
	var tracks := RBMBgmCatalog.tracks(false)
	assert_eq(tracks.size(), 30, "メニュー5曲＋ボス25曲")
	var keys := {}
	for t in tracks:
		assert_false(keys.has(t["key"]), "%s は1回だけ" % t["key"])
		keys[t["key"]] = true
		assert_true(ResourceLoader.exists(str(t["path"]), "AudioStream"), "%s の曲がある" % t["key"])
		assert_false(str(t["title"]).is_empty(), "%s に題がある" % t["key"])
	assert_eq(str(tracks[0]["title"]), "Challengers are asleep.", "タイトル画面の曲が最初（題はユーザーの指定どおり）")
	assert_eq(str(tracks[0]["caption"]), "タイトル画面")
	assert_eq(str(tracks[0]["composer"]), "偏頭痛", "作曲者を書く")
	assert_eq([str(tracks[1]["title"]), str(tracks[2]["title"]), str(tracks[3]["title"]), str(tracks[4]["title"])],
		["Everyone is awake now.", "Make it a little meaner.", "Pick one you can't beat.", "Every win is written down."])
	assert_eq(tracks.filter(func(t): return not str(t["composer"]).is_empty()).size(), 1, "作曲者を書くのはタイトル画面の曲だけ")
	var musha_awakened := tracks.filter(func(t): return t["key"] == "musha_awakened")
	assert_eq(musha_awakened.size(), 1)
	assert_eq(str(musha_awakened[0]["asset"]), "musha_awakened", "覚醒後の曲は覚醒後の絵")

func test_the_demo_lists_only_the_trial_bosses_and_the_menu_tracks() -> void:
	var tracks := RBMBgmCatalog.tracks(true)
	assert_eq(tracks.size(), 11, "メニュー5曲＋竜2・スライム・幽霊・機械武者2")
	assert_eq(str(tracks[0]["key"]), "menu_title", "体験版もタイトル画面の曲を聴ける")
	for t in tracks:
		if str(t["kind"]) == "boss":
			assert_true(RBMEdition.DEMO_APPEARANCES.has(str(t["appearance"])), "%s は体験版のボス" % t["key"])

## 漢字の題（狼・騎士・朽ちた機械武者）と、英語の画面の題。
const KANJI_TITLES := {"wolf_normal": ["蒼牙", "Azure Fang"], "knight_normal": ["鉄律", "Iron Creed"],
	"musha_normal": ["錆鞘", "Sheathed in Rust"], "musha_awakened": ["墨刃", "Drawn in Ink"]}

func _has_japanese(text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if (c >= 0x3040 and c <= 0x30FF) or (c >= 0x4E00 and c <= 0x9FFF):
			return true
	return false

## 英語の文の題は、どの言語でもその文のまま。日本語の題（漢字の題）と画面・ボスの名前は英語に訳される。
func test_every_title_and_caption_has_an_english_translation() -> void:
	RBMLocale.set_locale("en")
	for t in RBMBgmCatalog.tracks(false):
		for key in ["title", "caption"]:
			var text := str(t[key])
			if key == "title" and not _has_japanese(text):
				assert_eq(String(TranslationServer.translate(text)), text, "%s の題「%s」は英語でも同じ" % [t["key"], text])
				assert_true(text.ends_with("."), "%s の題は「Challengers are asleep.」と同じく文の形" % t["key"])
				continue
			assert_ne(String(TranslationServer.translate(text)), text, "%s の %s「%s」は英語に訳される" % [t["key"], key, text])
	assert_eq(tr("作曲：%s") % "偏頭痛", "Music by 偏頭痛")

## 狼・騎士・朽ちた機械武者は漢字2文字の題（機械武者は覚醒前と覚醒後で対）。英語の画面ではボスに合わせた英語の題。
func test_the_wolf_knight_and_musha_have_kanji_titles() -> void:
	var by_key := {}
	for t in RBMBgmCatalog.tracks(false):
		by_key[t["key"]] = t
		if not KANJI_TITLES.has(t["key"]):
			assert_false(_has_japanese(str(t["title"])), "%s は英語の文の題" % t["key"])
	RBMLocale.set_locale("en")
	for key in KANJI_TITLES:
		var want: Array = KANJI_TITLES[key]
		assert_eq(str(by_key[key]["title"]), want[0], "%s の題" % key)
		assert_eq(str(by_key[key]["title"]).length(), 2, "%s は漢字2文字" % key)
		assert_eq(String(TranslationServer.translate(str(want[0]))), want[1], "%s の英語の題" % key)

## 英語の文の題には全部、日本語の訳がある（漢字の題には無い）。
func test_every_english_title_has_a_japanese_meaning() -> void:
	for t in RBMBgmCatalog.tracks(false):
		var title := str(t["title"])
		if _has_japanese(title):
			assert_eq(str(t["meaning"]), "", "%s は漢字の題なので訳は無い" % t["key"])
		else:
			assert_true(_has_japanese(str(t["meaning"])), "%s「%s」の日本語の訳" % [t["key"], title])
	assert_eq(RBMBgmCatalog.TITLE_MEANINGS.size(), 26, "英語の文の題は26曲")

## 「再生中」の欄: 日本語の画面だけ、英語の題の下に訳を出し、その下に流れる画面（ボスの名前）。漢字の題・英語の画面では出さない。
func test_the_now_playing_panel_shows_the_meaning_only_on_the_japanese_screen() -> void:
	var room := _room()
	await _wait_rows(room)
	var title := room.find_child("NowPlayingTitle", true, false) as Label
	var meaning := room.find_child("NowPlayingMeaning", true, false) as Label
	var sub := room.find_child("NowPlayingSub", true, false) as Label
	room.select(room.tracks.map(func(t): return t["key"]).find("gentleman_awakened"))
	assert_eq(title.text, "His eyes are red now.")
	assert_true(meaning.visible)
	assert_eq(meaning.text, "その眼は、もう紅い。")
	assert_gt(meaning.position.y, title.position.y + title.size.y - 0.5, "訳は題の下")
	assert_gt(sub.position.y, meaning.position.y + meaning.size.y - 0.5, "ボスの名前は訳の下")
	assert_eq(sub.text, "異形紳士　覚醒後")
	room.select(room.tracks.map(func(t): return t["key"]).find("musha_normal"))
	assert_eq(title.text, "錆鞘")
	assert_false(meaning.visible, "漢字の題には訳を出さない")
	assert_lt(sub.position.y, title.position.y + title.size.y + 10.0, "訳が無い時はボスの名前を題のすぐ下へ")
	room.select(room.tracks.map(func(t): return t["key"]).find("gentleman_awakened"))
	RBMLocale.set_locale("en")
	room.refresh_locale()
	# 言語が変わるとページを作り直すので、部品を探し直す
	title = room.find_child("NowPlayingTitle", true, false) as Label
	meaning = room.find_child("NowPlayingMeaning", true, false) as Label
	sub = room.find_child("NowPlayingSub", true, false) as Label
	assert_eq(title.text, "His eyes are red now.")
	assert_false(meaning.visible, "英語の画面では訳を出さない")
	assert_eq(sub.text, "Faceless Gentleman　Awakened")

## 「再生中」の欄の題は、どの曲も2行（題の枠の高さ）に収まる（日本語・英語）。
func test_every_title_fits_the_now_playing_panel() -> void:
	var room := _room()
	await _wait_rows(room)
	var title := room.find_child("NowPlayingTitle", true, false) as Label
	var meaning := room.find_child("NowPlayingMeaning", true, false) as Label
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		room.refresh_locale()
		title = room.find_child("NowPlayingTitle", true, false) as Label
		meaning = room.find_child("NowPlayingMeaning", true, false) as Label
		for i in range(room.tracks.size()):
			room.select(i)
			assert_lte(title.get_combined_minimum_size().y, RBMMusicRoom.TITLE_H + 0.5, "%s %s: 題が枠に収まる" % [locale, room.tracks[i]["key"]])
			var font := meaning.get_theme_font("font")
			var w := font.get_string_size(meaning.text, HORIZONTAL_ALIGNMENT_LEFT, -1, meaning.get_theme_font_size("font_size")).x
			assert_lte(w, meaning.size.x, "%s %s: 訳が切れない" % [locale, room.tracks[i]["key"]])
	room.stop()

## 覚醒前と覚醒後で同じ題にしない（覚醒後の題は覚醒前の題の続き）。全部の曲の題が違う。
func test_every_track_has_its_own_title() -> void:
	var seen := {}
	for t in RBMBgmCatalog.tracks(false):
		var title := str(t["title"])
		assert_false(seen.has(title), "「%s」は %s と %s で同じ題" % [title, seen.get(title, ""), t["key"]])
		seen[title] = t["key"]
	assert_eq(seen.size(), 30)

# ---------------------------------------------------------------------------
# メニューの BGM（RBMMenuBgm）
# ---------------------------------------------------------------------------

var _want := ""

func _menu_bgm() -> RBMMenuBgm:
	var m := RBMMenuBgm.new()
	m.track_source = func() -> String: return _want
	add_child_autofree(m)
	return m

func _run(m: RBMMenuBgm, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		m._process(0.05)
		t += 0.05

func test_the_menu_bgm_fades_in_on_the_music_bus() -> void:
	var m := _menu_bgm()
	_want = "home"
	_run(m, 0.05)
	assert_eq(m.current_track(), "home")
	assert_eq(m.player.bus, &"Music", "設定の「BGMの音量」で変わる")
	assert_lt(m.player.volume_db, RBMBgmCatalog.menu_volume_db("home") - 6.0, "はじめは小さい")
	_run(m, RBMMenuBgm.FADE_IN + 0.1)
	assert_almost_eq(m.player.volume_db, RBMBgmCatalog.menu_volume_db("home"), 0.01, "大きくし終わると曲の音量")

func test_switching_screens_fades_out_first_then_starts_the_next_track() -> void:
	var m := _menu_bgm()
	_want = "home"
	_run(m, 1.0)
	_want = "account"
	_run(m, RBMMenuBgm.FADE_OUT * 0.5)
	assert_eq(m.current_track(), "home", "消している途中は前の曲のまま（2曲を重ねない）")
	_run(m, RBMMenuBgm.FADE_OUT)
	assert_eq(m.current_track(), "account", "消し終わったら次の曲")
	assert_true(m._positions.has("home"), "止めた位置を覚える")

func test_returning_to_a_screen_resumes_its_track() -> void:
	var m := _menu_bgm()
	m._positions["home"] = 12.5
	_want = "home"
	_run(m, 0.05)
	assert_eq(m.current_track(), "home")
	assert_almost_eq(m.resume_position("home"), 12.5, 0.001)

func test_no_track_means_silence() -> void:
	var m := _menu_bgm()
	_want = "home"
	_run(m, 1.0)
	_want = ""
	_run(m, RBMMenuBgm.FADE_OUT + 0.1)
	assert_eq(m.current_track(), "", "戦闘・BGM を聴くページでは止める")
	assert_false(m.is_audible())
	_want = "nonexistent"
	_run(m, 0.1)
	assert_eq(m.current_track(), "", "知らない id は流さない")

func test_a_battle_screen_is_found_only_while_it_is_shown_and_not_muted() -> void:
	var area := Control.new()
	add_child_autofree(area)
	var view := Control.new()
	area.add_child(view)
	var bgm := RBMBattleBgm.attach(view)
	await get_tree().process_frame
	assert_true(RBMBattleBgm.battle_screen_shown(area), "出ている戦闘の画面")
	view.visible = false
	assert_false(RBMBattleBgm.battle_screen_shown(area), "隠れた戦闘の画面は数えない")
	view.visible = true
	bgm.enabled = false
	assert_false(RBMBattleBgm.battle_screen_shown(area), "音を消したプレビューは数えない")
	bgm.enabled = true
	var other := Control.new()
	add_child_autofree(other)
	assert_false(RBMBattleBgm.battle_screen_shown(other), "ほかの場所の戦闘の画面は数えない")

# ---------------------------------------------------------------------------
# 本物のホーム（RBMGameRoot）
# ---------------------------------------------------------------------------

func _root() -> RBMGameRoot:
	var root := RBMGameRoot.new()
	add_child_autofree(root)
	await get_tree().process_frame
	return root

func _pass_title(root: RBMGameRoot) -> void:
	root._title_boot_launcher._finish_start()
	await get_tree().process_frame

func test_each_screen_has_its_menu_track() -> void:
	var root := await _root()
	assert_eq(root.menu_bgm_track(), "title", "タイトル画面（宇宙飛行士の部屋）の間はタイトル画面の曲")
	await _pass_title(root)
	assert_eq(root.menu_bgm_track(), "home", "ホーム")
	(root.find_child("SettingsButton", true, false) as Button).pressed.emit()
	assert_eq(root.menu_bgm_track(), "home", "設定を開いてもホームの曲のまま")
	(root.find_child("SettingsCloseButton", true, false) as Button).pressed.emit()
	(root.find_child("AccountButton", true, false) as Button).pressed.emit()
	assert_eq(root.menu_bgm_track(), "account", "アカウントページ")
	root._account_page.close()
	(root.find_child("MusicRoomButton", true, false) as Button).pressed.emit()
	assert_eq(root.menu_bgm_track(), "", "BGM を聴くページではメニューの BGM なし")
	root._music_room.close()
	assert_eq(root.menu_bgm_track(), "home")
	root._create_button.pressed.emit()
	assert_eq(root.menu_bgm_track(), "creator", "ボス作成")
	root._on_creator_exit_requested()
	root._challenge_button.pressed.emit()
	assert_eq(root.menu_bgm_track(), "challenge", "挑戦のボス選び")
	var battle_view := root.challenge_entry._battle_view as Control
	battle_view.visible = true
	assert_eq(root.menu_bgm_track(), "", "挑戦の戦闘（と結果）の間はボスの曲だけ")
	battle_view.visible = false
	assert_eq(root.menu_bgm_track(), "challenge", "一覧に戻ったら挑戦の曲")
	root._on_challenge_exit_requested()
	assert_eq(root.menu_bgm_track(), "home")

## 裏の箱が開いた後の音楽が鳴り終わるまで待つ（2027-01-02）
func test_release_after_waits_and_gives_up_when_the_screen_changes() -> void:
	var bgm := RBMMenuBgm.new()
	var shown := ["challenge"]
	bgm.track_source = func() -> String: return shown[0]
	add_child_autofree(bgm)
	bgm.set_process(false)
	bgm.hold(0.25)
	bgm.release_after(1.0)
	bgm._process(0.6)
	assert_true(bgm.is_held(), "まだ響いている")
	bgm._process(0.5)
	assert_false(bgm.is_held(), "鳴り終わったら続きから流す")
	bgm.hold(0.25)
	bgm.release_after(5.0)
	shown[0] = "home"
	bgm._process(0.1)
	assert_false(bgm.is_held(), "ほかの画面へ移ったら待たない")
	bgm.hold(0.25)
	bgm.release_after(0.5)
	bgm.hold(0.25)
	bgm._process(0.6)
	assert_true(bgm.is_held(), "次の演出が止めたら、前の待ちは取り消す")
	bgm.release_after(0.0)
	assert_false(bgm.is_held(), "鳴っていなければ、すぐ流す")

## 裏の箱の鍵を開ける演出の間と、箱が開いた時の音楽が響いている間は、曲を流さない（2027-01-02 ユーザー「BGMはいれないように」）
func test_no_menu_music_while_the_key_opens_the_back_box() -> void:
	var box := preload("res://src/bossmaker/author/fx/rbm_box_unlock_fx.gd")
	for at: float in [100.0, 400.0]:
		RBMLocalStageRepository.set_stages_dir_for_testing("user://test_key_bgm_%d/stages" % Time.get_ticks_usec())
		RBMDeskFx.mode = "off"
		var root := await _root()
		await _pass_title(root)
		var entry := root.author_entry
		var ids: Array = RBMAuthorChallenges.box("silver").ids
		for id in ids: entry.record().mark_cleared(id, 9)
		entry.record().mark_box_seen("silver")
		RBMDeskFx.mode = "on"
		entry.enter(null)
		root._show_only(entry)
		assert_false(root._menu_bgm.is_held(), "画面を開いただけでは、演出も始まらず曲も止まらない")
		(entry.view().find_child("AuthorBox_fleece", true, false) as Button).pressed.emit()
		assert_true(root._menu_bgm.is_held(), "鍵の演出の間は曲なし")
		entry.fx().jump(at)
		entry.fx().skip()
		if at < box.OPEN - 60.0:
			assert_false(root._menu_bgm.is_held(), "音楽が鳴る前に飛ばしたら、すぐ曲が戻る")
		else:
			assert_true(root._menu_bgm.is_held(), "音楽が響いている間は、まだ戻さない")
			assert_almost_eq(root._menu_bgm._release_in, (box.HUSH - at) / 60.0, 0.1)
		root.queue_free()
		await get_tree().process_frame
	RBMDeskFx.mode = ""
	RBMLocalStageRepository.set_stages_dir_for_testing("")

func test_the_home_plays_its_track_after_the_title() -> void:
	var root := await _root()
	for i in range(2):
		await get_tree().process_frame
	assert_eq(root._menu_bgm.current_track(), "title", "タイトル画面ではタイトル画面の曲")
	assert_almost_eq(root._menu_bgm.player.volume_db, RBMBgmCatalog.menu_volume_db("title") + linear_to_db(root._menu_bgm._gain), 0.01, "音量は他の曲と同じ基準")
	await _pass_title(root)
	var waited := 0.0
	while waited < RBMMenuBgm.FADE_OUT + 1.0 and root._menu_bgm.current_track() != "home":
		await get_tree().process_frame
		waited += get_process_delta_time()
	assert_eq(root._menu_bgm.current_track(), "home", "START の後はタイトル画面の曲を消してからホームの曲")
	assert_true(root._menu_bgm.is_audible())

## 左上の「ガイド」（体験版）・「体験版から引き継ぐ」（製品版）は、ホームの上に開く画面（設定・アカウント・BGM）より下。
## 上にあると、開いた画面の左上の「戻る」に重なって見え、押すとガイド・引き継ぎが開いてしまっていた（2026-12-07 に直した）。
func test_the_corner_buttons_stay_under_the_pages_opened_from_the_home() -> void:
	for demo in [true, false]:
		RBMEdition.set_demo_for_testing(demo)
		var root := await _root()
		# 2026-12-08: 製品版にも「ガイド」を置いた（製品版は「ガイド」と「体験版から引き継ぐ」の2つ）
		var names := ["DemoGuideButton"] if demo else ["DemoGuideButton", "DemoCarryOverButton"]
		for corner_name in names:
			var corner := root.find_child(corner_name, true, false) as Control
			assert_not_null(corner, corner_name)
			for page_name in ["_settings_panel", "_account_page", "_music_room"]:
				var page := root.get(page_name) as Control
				# 2026-12-21: 「ガイド」「引き継ぎ」は上の帯（HomeDesktopBar）の中。帯ごとページより下にあること
				var layer: Node = corner
				while layer != null and layer.get_parent() != page.get_parent():
					layer = layer.get_parent()
				assert_not_null(layer, "%s と同じ画面の上にある" % page_name)
				assert_lt(layer.get_index(), page.get_index(), "%s: %s が %s より下" % ["体験版" if demo else "製品版", corner_name, page_name])
		root.queue_free()
		await get_tree().process_frame
	RBMEdition.reset_for_testing()

func test_the_music_room_button_sits_next_to_settings() -> void:
	var root := await _root()
	var music := root.find_child("MusicRoomButton", true, false) as Button
	var settings := root.find_child("SettingsButton", true, false) as Button
	var account := root.find_child("AccountButton", true, false) as Button
	assert_not_null(music)
	# 2026-12-21（ホーム案A）: 右の列に上から アカウント・BGM・設定（同じ間隔）。2026-12-24: アカウントとBGMの間に「挑戦状」（HAMALからの挑戦状）
	var letter := root.find_child("AuthorChallengeOpenButton", true, false) as Button
	assert_eq(letter.global_position.x, music.global_position.x, "同じ列")
	assert_eq(music.global_position.x, settings.global_position.x, "同じ列")
	assert_eq(music.global_position.x, account.global_position.x, "同じ列")
	assert_gte(settings.global_position.y, music.get_global_rect().end.y, "設定のすぐ上")
	assert_gte(music.global_position.y, letter.get_global_rect().end.y, "その上に挑戦状")
	assert_gte(letter.global_position.y, account.get_global_rect().end.y, "その上にアカウント")
	# 2026-12-30: 挑戦状とBGMの間に「図鑑」（ユーザー決定の並び）
	var book := root.find_child("BossBookButton", true, false) as Control
	assert_almost_eq(settings.global_position.y - music.global_position.y, music.global_position.y - book.global_position.y, 0.5, "同じ間隔")
	assert_almost_eq(music.global_position.y - book.global_position.y, book.global_position.y - letter.global_position.y, 0.5, "同じ間隔")
	assert_almost_eq(book.global_position.y - letter.global_position.y, letter.global_position.y - account.global_position.y, 0.5, "同じ間隔")
	assert_gt(settings.global_position.y, music.global_position.y)
	assert_eq(music.text, "BGM")
	RBMLocale.set_locale("en")
	await get_tree().process_frame
	assert_eq(music.text, "Music")

## 右上のボタン（アカウント・BGM・設定・言語）はホームだけに出す。ホームの上に開く画面（設定・アカウント・BGM）より下に置く。
## 後から足した「アカウント」「BGM」が設定の画面より上にあり、設定・アカウントの画面の上に出ていた（2026-12-07 に直した）。
func test_the_top_right_buttons_stay_under_the_pages_opened_from_the_home() -> void:
	var root := await _root()
	for button_name in ["AccountButton", "MusicRoomButton", "SettingsButton", "LocaleToggleButton"]:
		var button := root.find_child(button_name, true, false) as Control
		assert_not_null(button, button_name)
		for page_name in ["_settings_panel", "_account_page", "_music_room"]:
			var page := root.get(page_name) as Control
			assert_eq(page.get_parent(), button.get_parent())
			assert_lt(button.get_index(), page.get_index(), "%s は %s より下" % [button_name, page_name])

## 設定・アカウント・BGM のページやゲーム終了の確認から戻った時、ボタンにフォーカスは戻す（キーボード・パッドで続けて動かせる）が、
## 枠は出さない（マウスで戻ると赤い枠が残って見えた。2026-12-07 に直した）。
func test_returning_from_a_page_gives_focus_back_without_the_ring() -> void:
	var root := await _root()
	await _pass_title(root)
	for pair in [["SettingsButton", "SettingsCloseButton"], ["AccountButton", "AccountBackButton"], ["MusicRoomButton", "MusicRoomBackButton"]]:
		var button := root.find_child(pair[0], true, false) as Button
		button.pressed.emit()
		await get_tree().process_frame
		(root.find_child(pair[1], true, false) as Button).pressed.emit()
		await get_tree().process_frame
		assert_true(button.has_focus(), "%s へフォーカスが戻る" % pair[0])
		assert_false(button.has_focus(true), "%s の枠は出さない" % pair[0])
	assert_not_null(root._quit_button, "タイトルの後にゲーム終了のボタンがある")
	root._quit_dialog.canceled.emit()
	await get_tree().process_frame
	assert_true(root._quit_button.has_focus(), "ゲーム終了の確認をやめるとボタンへ戻る")
	assert_false(root._quit_button.has_focus(true), "ゲーム終了のボタンにも枠は出さない")

# ---------------------------------------------------------------------------
# BGM を聴くページ（RBMMusicRoom）
# ---------------------------------------------------------------------------

func _room() -> RBMMusicRoom:
	var room := RBMMusicRoom.new()
	add_child_autofree(room)
	room.open()
	return room

## 一覧の行は、開いた後に何フレームかに分けて作る（押した瞬間に止まらないように）。作り終わるまで待つ。
func _wait_rows(room: RBMMusicRoom) -> void:
	for i in 240:
		if room._rows_left.is_empty() and room.find_child("MusicRoomRows", true, false) != null:
			return
		await get_tree().process_frame
	assert_true(room._rows_left.is_empty(), "一覧の行を作り終わる")

func test_the_page_lists_every_track_with_its_title() -> void:
	var room := _room()
	await _wait_rows(room)
	var rows := room.find_child("MusicRoomRows", true, false)
	var buttons := rows.get_children().filter(func(c): return c is Button)
	assert_eq(buttons.size(), 30)
	assert_eq(((buttons[0] as Node).find_child("TitleLabel", true, false) as Label).text, "Challengers are asleep.")
	assert_eq(((buttons[0] as Node).find_child("CaptionLabel", true, false) as Label).text, "タイトル画面")
	assert_eq(((buttons[0] as Node).find_child("ComposerLabel", true, false) as Label).text, "作曲：偏頭痛", "作曲者を書く")
	assert_eq(((buttons[1] as Node).find_child("TitleLabel", true, false) as Label).text, "Everyone is awake now.")
	assert_eq(((buttons[1] as Node).find_child("CaptionLabel", true, false) as Label).text, "ホーム")
	assert_null((buttons[1] as Node).find_child("ComposerLabel", true, false), "他の曲には作曲者を書かない")
	var musha := room.find_child("Track_musha_awakened", true, false)
	assert_eq((musha.find_child("TitleLabel", true, false) as Label).text, "墨刃")
	assert_not_null(musha.find_child("AwakenedTag", true, false), "覚醒後の曲には札")
	assert_eq((room.find_child("MusicRoomBar", true, false) as RBMDesktopParts.Bar).title, "BGM")
	assert_eq((room.find_child("MusicRoomListWindow", true, false) as RBMDesktopParts.PcWindow).title, "曲のならび　30 曲")
	assert_false(room.is_playing(), "開いた時は何も流さない")
	assert_eq((room.find_child("NowPlayingCaption", true, false) as Label).text, "曲を選んでください")

func test_pressing_a_track_plays_it_and_pressing_again_pauses() -> void:
	var room := _room()
	await _wait_rows(room)
	var row := room.find_child("Track_dragon_awakened", true, false) as Button
	row.pressed.emit()
	assert_eq(room.current_key(), "dragon_awakened")
	assert_true(room.player.playing)
	assert_eq(room.player.bus, &"Music")
	assert_almost_eq(room.player.volume_db, RBMBossBgm.volume_db("dragon", true), 0.01, "戦闘と同じ音量")
	assert_eq((room.find_child("NowPlayingTitle", true, false) as Label).text, "Now the sky is falling.")
	assert_eq((room.find_child("NowPlayingSub", true, false) as Label).text, "竜　覚醒後")
	row.pressed.emit()
	assert_true(room.paused, "流している曲を押すと一時停止")
	assert_eq((room.find_child("PlayPauseButton", true, false) as Button).text, "再生")
	row.pressed.emit()
	assert_false(room.paused, "もう一度で続きから")
	(room.find_child("NextTrackButton", true, false) as Button).pressed.emit()
	assert_eq(room.current_key(), RBMBgmCatalog.tracks(false)[room.current]["key"])
	assert_eq(room.current, room.tracks.map(func(t): return t["key"]).find("dragon_awakened") + 1, "次の曲")

## タイトル画面の曲を流すと、題と「タイトル画面　作曲：偏頭痛」を出す（英語でも作曲者の名前はそのまま）。
func test_the_title_track_shows_its_composer_while_playing() -> void:
	var room := _room()
	await _wait_rows(room)
	room.select(0)
	assert_eq(room.current_key(), "menu_title")
	assert_true(room.player.playing)
	assert_almost_eq(room.player.volume_db, RBMBgmCatalog.menu_volume_db("title"), 0.01, "タイトル画面と同じ音量")
	assert_eq((room.find_child("NowPlayingTitle", true, false) as Label).text, "Challengers are asleep.")
	assert_eq((room.find_child("NowPlayingSub", true, false) as Label).text, "タイトル画面　作曲：偏頭痛")
	assert_eq((room.find_child("NowPlayingMeaning", true, false) as Label).text, "挑戦者たちは眠っている。", "日本語の画面では題の訳")
	assert_eq((room.find_child("LengthLabel", true, false) as Label).text, "1:05")
	RBMLocale.set_locale("en")
	room.refresh_locale()
	assert_eq((room.find_child("NowPlayingSub", true, false) as Label).text, "Title Screen　Music by 偏頭痛")

## 一時停止の間も、止めた位置（時間・進みの棒）を出したまま（0:00 に戻さない）。
func test_pausing_keeps_showing_the_position() -> void:
	var room := _room()
	await _wait_rows(room)
	room.select(0)
	room.player.seek(12.4)
	room._process(0.016)
	room.toggle_pause()
	room._process(0.016)
	var at := room.player.get_playback_position()
	assert_gt(at, 12.0, "止めた位置")
	assert_eq((room.find_child("TimeLabel", true, false) as Label).text, RBMBgmCatalog.time_text(at), "時間は止めた位置のまま")
	assert_gt((room.find_child("ProgressFill", true, false) as Control).size.x, 10.0, "進みの棒も止めた位置のまま")

func test_closing_the_page_stops_the_music() -> void:
	var room := _room()
	await _wait_rows(room)
	room.select(0)
	assert_true(room.player.playing)
	watch_signals(room)
	(room.find_child("MusicRoomBackButton", true, false) as Button).pressed.emit()
	assert_false(room.visible)
	assert_false(room.player.playing, "閉じたら止める")
	assert_signal_emitted(room, "closed")

## 曲の長さは一覧の表（RBMBgmCatalog.LENGTHS）で出す。表はファイルの長さと同じ（曲を差し替えたら表も直す）。
func test_the_catalog_knows_every_track_length() -> void:
	assert_eq(RBMBgmCatalog.LENGTHS.size(), TRACKS.size(), "表は決めた曲の数だけ")
	for row in TRACKS:
		assert_true(RBMBgmCatalog.LENGTHS.has(str(row[0])), "%s の長さが表にある" % row[0])
	for t in RBMBgmCatalog.tracks(false):
		var stream := load(str(t["path"])) as AudioStream
		assert_almost_eq(float(t["length"]), stream.get_length(), 0.01, "%s の表の長さ＝ファイルの長さ" % t["key"])

## 開く時に曲のファイルを読まない（29曲を読むと約0.17秒止まる）。押した曲だけ読み、持つのは今の曲だけ。
func test_opening_the_page_reads_no_song_files() -> void:
	var room := _room()
	await _wait_rows(room)
	assert_true(room._streams.is_empty(), "開いただけでは曲を読まない")
	assert_eq(((room.find_child("Track_menu_home", true, false) as Node).find_child("LengthLabel", true, false) as Label).text, "1:26", "長さは表から")
	room.select(0)
	room.select(5)
	assert_eq(room._streams.size(), 1, "持っておくのは今の曲だけ")

## ホームを出している間（warm_when）に、閉じたままの画面を少しずつ作っておく。開く時はその画面を出すだけ。
func test_the_page_is_built_ahead_while_the_home_is_shown_and_reused() -> void:
	var room := RBMMusicRoom.new()
	add_child_autofree(room)
	var home := [false]
	room.warm_when = func() -> bool: return home[0]
	for i in range(80):
		room._process(0.016)
	assert_eq(room.get_child_count(), 1, "ホームでなければ何も作らない（再生器だけ）")
	home[0] = true
	var frames := 0
	while frames < 800 and (room._rows.size() < 30 or not room._rows_left.is_empty()):
		room._process(0.016)
		frames += 1
	assert_eq(room._rows.size(), 30, "閉じたまま全部の行を作り終える")
	assert_gt(frames, RBMMusicRoom.WARM_DELAY_FRAMES, "ホームが出た直後は待ってから作る")
	assert_false(room.visible)
	var first := room._rows[0]
	room.open()
	assert_same(room._rows[0], first, "開く時は作ってある行を出すだけ")
	room.close()
	room.open()
	assert_same(room._rows[0], first, "閉じてもう一度開いても作り直さない")
	room.close()
	RBMLocale.set_locale("en")
	room.refresh_locale()
	room.open()
	assert_ne(room._rows[0], first, "言語が変わったら作り直す")
	assert_eq((room._rows[1].find_child("CaptionLabel", true, false) as Label).text, "Home", "作り直した行は英語")
	assert_eq(((room.find_child("Track_wolf_normal", true, false) as Node).find_child("TitleLabel", true, false) as Label).text, "Azure Fang")

## 「覚醒後」の札はボスの名前のすぐ後ろ（どの行も同じ間隔）。
func test_the_awakened_tag_follows_the_boss_name_at_the_same_gap() -> void:
	var room := _room()
	await _wait_rows(room)
	await get_tree().process_frame
	await get_tree().process_frame
	for key in ["dragon_awakened", "musha_awakened", "astronaut_awakened", "gentleman_awakened", "clock_awakened"]:
		var row := room.find_child("Track_" + key, true, false) as Control
		var caption := row.find_child("CaptionLabel", true, false) as Control
		var tag := row.find_child("AwakenedTag", true, false) as Control
		var gap := tag.get_global_rect().position.x - caption.get_global_rect().end.x
		assert_almost_eq(gap, 10.0, 0.5, "%s: 名前と札の間" % key)
		assert_almost_eq(caption.size.x, caption.get_combined_minimum_size().x, 0.5, "%s: 名前の幅は文字の幅" % key)

func test_the_demo_page_shows_only_its_tracks_and_says_more_are_in_the_full_version() -> void:
	RBMEdition.set_demo_for_testing(true)
	var room := _room()
	await _wait_rows(room)
	var rows := room.find_child("MusicRoomRows", true, false).get_children().filter(func(c): return c is Button)
	assert_eq(rows.size(), 11)
	assert_null(room.find_child("Track_hero_boss_normal", true, false), "製品版のボスの曲は並べない")
	assert_not_null(room.find_child("DemoNote", true, false))

func test_the_page_follows_the_language() -> void:
	var room := _room()
	await _wait_rows(room)
	room.select(4)
	RBMLocale.set_locale("en")
	room.refresh_locale()
	await _wait_rows(room)
	assert_eq((room.find_child("MusicRoomBar", true, false) as RBMDesktopParts.Bar).title, tr("BGM"))
	assert_eq((room.find_child("MusicRoomListWindow", true, false) as RBMDesktopParts.PcWindow).title, "Track List　30 tracks")
	assert_eq(((room.find_child("Track_menu_home", true, false) as Node).find_child("TitleLabel", true, false) as Label).text, "Everyone is awake now.")
	var title_row := room.find_child("Track_menu_title", true, false) as Node
	assert_eq((title_row.find_child("TitleLabel", true, false) as Label).text, "Challengers are asleep.")
	assert_eq((title_row.find_child("CaptionLabel", true, false) as Label).text, "Title Screen")
	assert_eq((title_row.find_child("ComposerLabel", true, false) as Label).text, "Music by 偏頭痛")
	var musha_row := room.find_child("Track_musha_awakened", true, false) as Node
	assert_eq((musha_row.find_child("TitleLabel", true, false) as Label).text, "Drawn in Ink", "漢字の題は英語の画面では英語")
	assert_eq((room.find_child("NowPlayingCaption", true, false) as Label).text, "Now Playing")
	assert_eq(room.current, 4, "流している曲はそのまま")

# ---------------------------------------------------------------------------
# 設定の試聴の曲
# ---------------------------------------------------------------------------

func test_the_settings_preview_is_skipped_while_the_menu_bgm_is_heard() -> void:
	var settings := RBMGameSettings.new()
	add_child_autofree(settings)
	var panel := RBMSettingsPanel.new()
	panel.setup(settings)
	add_child_autofree(panel)
	panel.bgm_audible = func() -> bool: return true
	panel._on_slider_changed(0.5, "bgm")
	assert_false(panel._preview.playing, "メニューの BGM が聞こえている時は試聴の曲を重ねない")
	panel.bgm_audible = func() -> bool: return false
	panel._on_slider_changed(0.6, "bgm")
	assert_true(panel._preview.playing, "聞こえていない時は今までどおり試聴の曲")
	panel.close_settings()
	settings.set_volume("bgm", 1.0)
