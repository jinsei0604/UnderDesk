extends RefCounted
## BGM を聴くページ（2026-12-07、rbm_music_room.gd）とメニューの BGM（rbm_menu_bgm.gd）の実画面の確認。
## 本物の RBMGameRoot を起動し、タイトルの START → ホーム → 「BGM」 → 曲を押す → 一時停止 → 戻る → ボス作成 → 挑戦 →
## アカウントを本物のクリックでたどる。製品版・体験版 × 日本語・英語で撮り、次を確かめる:
## - ホームの「BGM」ボタンが「設定」の左隣にあり、アカウント・言語のボタンと重ならない
## - ホーム・ボス作成・挑戦のボス選び・アカウントでそれぞれの曲が Music バスで鳴り（バスの音の大きさで確かめる）、
##   BGM を聴くページを開くとメニューの曲が消える（ページでは押した曲だけ）。ページを閉じるとホームの曲が続きから戻る
## - タイトル画面（宇宙飛行士の部屋）でタイトル画面の曲「Challengers are asleep.」が Music バスで鳴り、START の後はホームの曲へ替わる
##   （2026-12-07 追加）。タイトル画面の曲を流している間のタイトルのコマの重さ（実時間）
## - ページの行の数（製品版 30・体験版 11）、題・説明・作曲者の文字がはみ出さない、押した曲の再生・進み・一時停止
## - 「再生中」の欄: 日本語の画面だけ英語の題の下に日本語の訳（RBMBgmCatalog.TITLE_MEANINGS）、題・訳・ボスの名前が重ならない
## - ページを開いたコマの重さ（実時間。最初に開いた時と2回目）
## - ホームを出している間に、ページの絵と行を前もって作る間のホームのコマの重さ（実時間）
## 保存先は出力フォルダの中の一時フォルダだけ。体験版の歓迎画面は隠すだけ（見たことを保存しない）。通信・Steam には触れない。
## 言語は表示だけを切り替える（RBMLocale.set_locale は設定ファイルへ保存するので使わない。終わったら元へ戻す）。
## 起動: Godot --path . res://tools/gpu_runner.tscn -- --tool=res://tools/verify_music_room_gpu.gd --output=<dir> [--size=1920x1080]
##   [--edition=product|demo] [--locale=ja|en]（省くと4通り全部。分けると同時に回せる）

var _gpu_verification_completed := false
var tree: SceneTree
var out := ""
var size_tag := "1280x720"
var checks: Array = []
var metrics := {}

func _check(name: String, ok: bool, detail: Variant = "") -> void:
	checks.append({"name": name, "ok": ok, "detail": str(detail)})
	print("CHECK ", "OK  " if ok else "FAIL", " ", name, " ", detail)

func _frames(n: int) -> void:
	for i in range(n):
		await tree.process_frame

func _wait(sec: float) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(sec * 1000.0):
		await tree.process_frame

func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(out.path_join(size_tag + "_" + tag + ".png"))

## 画面の座標（1280×720 の論理座標）でマウスを動かして押す。ウィンドウが 1920×1080 でも同じ位置を押せるよう、
## 論理座標のまま渡す（push_input の in_local_coords）。
func _click(c: Control) -> void:
	await _end_motion()
	await _press_at(c.get_global_rect().get_center())

## 押した時の短い演出（RBMDeskFx）が出ている間のクリックは、演出を飛ばすだけ（つながらない時の「世界から届く」演出は長く続く）。
## 遊ぶ人と同じように、1回押して飛ばしてから次を押す。
func _end_motion() -> void:
	var playing := func() -> bool: return tree.get_nodes_in_group(RBMDeskFx.GROUP).any(func(n: RBMDeskFx) -> bool: return n.is_playing())
	if not playing.call():
		return
	await _press_at(Vector2(640, 700))
	var limit := Time.get_ticks_msec() + 4000
	while playing.call() and Time.get_ticks_msec() < limit:
		await tree.process_frame
	await _frames(2)

func _press_at(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	tree.root.push_input(move, true)
	await _frames(1)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		tree.root.push_input(e, true)
		await _frames(1)
	await _frames(2)

## 押してから n コマの間の、いちばん長いコマ（ミリ秒）。
func _click_and_measure(c: Control, n := 20) -> float:
	var at := c.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	tree.root.push_input(move, true)
	await _frames(1)
	var worst := 0.0
	var last := Time.get_ticks_usec()
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		tree.root.push_input(e, true)
		await tree.process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	for i in range(n):
		await tree.process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	return worst

## Music バスの今の音の大きさ（dB、左右の大きい方）。
func _music_peak() -> float:
	var bus := AudioServer.get_bus_index(RBMBattleBgm.ensure_bus())
	return maxf(AudioServer.get_bus_peak_volume_left_db(bus, 0), AudioServer.get_bus_peak_volume_right_db(bus, 0))

## sec 秒の間の Music バスの一番大きい音（dB）。
func _loudest(sec: float) -> float:
	var top := -200.0
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(sec * 1000.0):
		await tree.process_frame
		top = maxf(top, _music_peak())
	return top

func run_gpu_verification(scene_tree: SceneTree, directory: String) -> int:
	tree = scene_tree
	out = directory
	DirAccess.make_dir_recursive_absolute(out)
	if DisplayServer.get_name() == "headless":
		push_error("GPU verification refuses --headless")
		return 2
	var size := Vector2i(1280, 720)
	var editions := ["product", "demo"]
	var locales := ["ja", "en"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var p := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(p[0]), int(p[1]))
		elif a.begins_with("--edition="):
			editions = [a.trim_prefix("--edition=")]
		elif a.begins_with("--locale="):
			locales = [a.trim_prefix("--locale=")]
	size_tag = "%dx%d" % [size.x, size.y]
	tree.root.size = size
	tree.root.content_scale_size = Vector2i(1280, 720)
	tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var bus := AudioServer.get_bus_index(RBMBattleBgm.ensure_bus())
	metrics["music_bus_volume_db"] = AudioServer.get_bus_volume_db(bus)
	metrics["music_bus_mute"] = AudioServer.is_bus_mute(bus)
	var saved_locale: String = RBMLocale.current_locale()
	for edition in editions:
		for locale in locales:
			await _run(edition, locale)
	RBMEdition.reset_for_testing()
	_show_locale(saved_locale)
	var bad := checks.filter(func(c): return not c.ok).size()
	var f := FileAccess.open(out.path_join("music-room-report-%s.json" % size_tag), FileAccess.WRITE)
	f.store_string(JSON.stringify({"size": size_tag, "checks": checks, "failed": bad, "metrics": metrics}, "  "))
	f.close()
	print("MUSIC_ROOM_GPU_DONE size=%s checks=%d failed=%d metrics=%s" % [size_tag, checks.size(), bad, JSON.stringify(metrics)])
	_gpu_verification_completed = true
	return 0 if bad == 0 else 1

func _run(edition: String, locale: String) -> void:
	var tag := "%s_%s" % [edition, locale]
	RBMEdition.set_demo_for_testing(edition == "demo")
	var stages := out.path_join(size_tag).path_join(tag).path_join("stages")
	DirAccess.make_dir_recursive_absolute(stages)
	RBMLocalStageRepository.set_stages_dir_for_testing(stages)
	var game: RBMGameRoot = RBMGameRoot.new()
	tree.root.add_child(game)
	# 挑戦の一覧は偽物から（通信しない。空の一覧で、届いた後の曲の替わりだけを見る）
	var fake := RBMFakeBossApiAdapter.new()
	game.add_child(fake)
	game.challenge_entry._online_list_view.set_api_adapter_for_testing(fake)
	await _frames(12)
	_show_locale(locale)
	await _frames(6)
	_check(tag + " タイトル画面ではタイトル画面の曲", game.menu_bgm_track() == "title", game.menu_bgm_track())
	var title_menu: RBMMenuBgm = game.get("_menu_bgm")
	var title_frames := await _frame_times(2.0)
	metrics[tag + "_title_worst_ms"] = snappedf(title_frames.worst, 0.1)
	metrics[tag + "_title_over20"] = title_frames.over20
	metrics[tag + "_title_over33"] = title_frames.over33
	_check(tag + " タイトル画面の曲が流れる", title_menu.current_track() == "title" and title_menu.player.playing and title_menu.player.bus == RBMBattleBgm.BUS, "%s %s" % [title_menu.current_track(), title_menu.player.bus])
	var title_peak := await _loudest(1.0)
	_check(tag + " タイトル画面の曲が Music バスで聞こえる", title_peak > -40.0, "%.1f dB" % title_peak)
	await _shot(tag + "_title")
	var start := game.find_child("StartButton", true, false) as Button
	if start != null and start.is_visible_in_tree():
		await _click(start)
	await _wait_for_home(game)
	_hide_demo_welcome(game)
	# ホームが出てから3秒間のコマ（この間にページの絵と行を前もって作る）
	var room: RBMMusicRoom = game.get("_music_room")
	var home_frames := await _frame_times(3.0)
	metrics[tag + "_home_warm_worst_ms"] = snappedf(home_frames.worst, 0.1)
	metrics[tag + "_home_warm_over20"] = home_frames.over20
	metrics[tag + "_home_warm_over33"] = home_frames.over33
	_check(tag + " ホームの間にページを作り終える", room._rows.size() == (11 if edition == "demo" else 30) and room._rows_left.is_empty() and not room.visible, room._rows.size())

	# --- ホーム: ボタンの位置と曲 ---------------------------------------------------
	var music_button := game.find_child("MusicRoomButton", true, false) as Button
	var settings_button := game.find_child("SettingsButton", true, false) as Button
	var account_button := game.find_child("AccountButton", true, false) as Button
	_check(tag + " ホームに BGM のボタン", music_button != null and music_button.is_visible_in_tree(), music_button.text if music_button != null else "")
	_check(tag + " ボタンの文字", music_button.text == ("BGM" if locale == "ja" else "Music"), music_button.text)
	var mr := music_button.get_global_rect()
	var sr := settings_button.get_global_rect()
	var ar := account_button.get_global_rect()
	# 2026-12-21: 右の列に縦に並ぶアイコン（アカウント → BGM → 設定）
	_check(tag + " 設定のすぐ上（同じ列）", is_equal_approx(mr.position.x, sr.position.x) and sr.position.y >= mr.end.y and sr.position.y - mr.end.y < 40.0, "%s / %s" % [mr, sr])
	# HAMALからの挑戦状（2026-12-24、製品版）のアイコンがある時は、アカウント → 挑戦状 → BGM の順にすぐ下へ並ぶ
	var letter := game.find_child("AuthorChallengeOpenButton", true, false) as Button
	var above: Array[Rect2] = [ar]
	if letter != null and letter.is_visible_in_tree():
		above.append(letter.get_global_rect())
	above.append(mr)
	var in_order := true
	for i in range(1, above.size()):
		in_order = in_order and is_equal_approx(above[i].position.x, above[i - 1].position.x) and above[i].position.y >= above[i - 1].end.y and above[i].position.y - above[i - 1].end.y < 40.0
	_check(tag + " アカウントのすぐ下（同じ列。挑戦状があれば間に入る）", in_order, "%s" % [above])
	_check(tag + " 上の段のボタンが重ならない・画面に収まる", _top_buttons_ok(game), "")
	_check(tag + " ボタンの文字が収まる", _no_overflow(music_button.get_parent()), "")
	var menu: RBMMenuBgm = game.get("_menu_bgm")
	await _wait(1.0)
	_check(tag + " ホームの曲", menu.current_track() == "home" and menu.player.playing and menu.player.bus == RBMBattleBgm.BUS, "%s %s" % [menu.current_track(), menu.player.bus])
	var home_peak := await _loudest(1.0)
	_check(tag + " ホームの曲が Music バスで聞こえる", home_peak > -40.0, "%.1f dB" % home_peak)
	await _shot(tag + "_00_home")

	# --- BGM を聴くページ ------------------------------------------------------------
	var home_at := menu.player.get_playback_position()
	var open_ms := await _click_and_measure(music_button)
	metrics[tag + "_open_worst_ms"] = snappedf(open_ms, 0.1)
	_check(tag + " ページが開く", room.visible, "")
	_check(tag + " ページを開いた時にメニューの曲を止める", game.menu_bgm_track() == "", game.menu_bgm_track())
	await _wait(1.0)
	_check(tag + " ページではメニューの曲が鳴っていない", not menu.player.playing, menu.current_track())
	var quiet := await _loudest(0.5)
	_check(tag + " 曲を選ぶまでは無音", quiet < -80.0, "%.1f dB" % quiet)
	var expected_rows := 11 if edition == "demo" else 30
	_check(tag + " 曲の数", room.tracks.size() == expected_rows and room.find_child("MusicRoomRows", true, false).get_children().filter(func(n): return n is Button).size() == expected_rows, room.tracks.size())
	var demo_note := room.find_child("DemoNote", true, false) as Label
	_check(tag + " 体験版だけ製品版の案内", (demo_note != null and demo_note.is_visible_in_tree()) == (edition == "demo"), "")
	_check(tag + " ページの文字がはみ出さない", _no_overflow(room), "")
	_check(tag + " 曲名が省略されない", _titles_fit(room), "")
	var title_row := room.find_child("Track_menu_title", true, false) as Control
	var composer := title_row.find_child("ComposerLabel", true, false) as Label if title_row != null else null
	_check(tag + " タイトル画面の曲が先頭で作曲者を出す", room._rows.find(title_row) == 0 and composer != null and composer.is_visible_in_tree()
		and composer.text == ("作曲：偏頭痛" if locale == "ja" else "Music by 偏頭痛")
		and composer.get_global_rect().end.x <= title_row.get_global_rect().end.x - 120.0, composer.text if composer != null else "")
	await _shot(tag + "_01_room")
	# 2回目に開いた時の重さも測る（閉じてもう一度）
	await _click(room.find_child("MusicRoomBackButton", true, false) as Control)
	await _wait(0.3)
	var again_ms := await _click_and_measure(music_button)
	metrics[tag + "_reopen_worst_ms"] = snappedf(again_ms, 0.1)

	# 曲を押す（製品版は異形紳士の覚醒後、体験版は竜の覚醒後）。行が見える所まで送ってから本物のクリック。
	var key := "dragon_awakened" if edition == "demo" else "gentleman_awakened"
	var row := room.find_child("Track_" + key, true, false) as Button
	var scroll := room.find_child("MusicRoomList", true, false) as ScrollContainer
	scroll.ensure_control_visible(row)
	await _frames(3)
	var play_ms := await _click_and_measure(row)
	metrics[tag + "_play_worst_ms"] = snappedf(play_ms, 0.1)
	# 2026-12-24: 曲はレコードの針が下りてから始まる（選んだことは押した時に出る）
	_check(tag + " 押した時に「再生中」になる", room.is_playing() and room.current_key() == key, room.current_key())
	var needle_from := Time.get_ticks_msec()
	while not room.player.playing and Time.get_ticks_msec() - needle_from < 3000:
		await tree.process_frame
	_check(tag + " 針が下りたら曲が始まる", room.player.playing and Time.get_ticks_msec() - needle_from < 1500, "%d ms" % (Time.get_ticks_msec() - needle_from))
	await _wait(1.5)
	_check(tag + " 押した曲が流れる", room.is_playing() and room.current_key() == key, room.current_key())
	# 日本語の画面だけ、英語の題の下に日本語の訳（2026-12-07 ユーザーが案B）。英語の画面では出さない
	var meaning := room.find_child("NowPlayingMeaning", true, false) as Label
	var now_title := room.find_child("NowPlayingTitle", true, false) as Label
	var now_sub := room.find_child("NowPlayingSub", true, false) as Label
	var want_meaning := str(RBMBgmCatalog.TITLE_MEANINGS.get(now_title.text, "")) if locale == "ja" else ""
	_check(tag + " 題の訳は日本語の画面だけ", meaning != null and meaning.is_visible_in_tree() == (locale == "ja") and (locale != "ja" or (meaning.text == want_meaning and not want_meaning.is_empty())), meaning.text if meaning != null else "")
	_check(tag + " 題・訳・ボスの名前が重ならない", now_title.get_global_rect().end.y <= (meaning.get_global_rect().position.y if meaning.visible else now_sub.get_global_rect().position.y) + 0.5
		and (not meaning.visible or meaning.get_global_rect().end.y <= now_sub.get_global_rect().position.y + 0.5)
		and now_title.get_combined_minimum_size().y <= now_title.size.y + 0.5, "%s / %s / %s" % [now_title.get_global_rect(), meaning.get_global_rect(), now_sub.get_global_rect()])
	_check(tag + " 曲が進む", room.player.get_playback_position() > 1.0, "%.2f s" % room.player.get_playback_position())
	var fill := room.find_child("ProgressFill", true, false) as Control
	_check(tag + " 進みの棒が伸びる", fill != null and fill.size.x > 0.5, fill.size.x if fill != null else -1)
	var play_peak := await _loudest(1.0)
	_check(tag + " 押した曲が Music バスで聞こえる", play_peak > -40.0, "%.1f dB" % play_peak)
	_check(tag + " ページではメニューの曲は止まったまま", not menu.player.playing, "")
	_check(tag + " 再生中の文字もはみ出さない", _no_overflow(room), "")
	await _shot(tag + "_02_playing")
	await _click(room.find_child("PlayPauseButton", true, false) as Control)
	await _frames(4)
	_check(tag + " 一時停止", not room.is_playing() and room.paused and room.current_key() == key, "")
	var paused_time := (room.find_child("TimeLabel", true, false) as Label).text
	_check(tag + " 一時停止の間も止めた位置を出す", paused_time != "0:00" and (room.find_child("ProgressFill", true, false) as Control).size.x > 0.5, paused_time)
	await _shot(tag + "_03_paused")
	await _click(room.find_child("PlayPauseButton", true, false) as Control)
	await _frames(4)
	_check(tag + " 再開", room.is_playing(), "")
	await _click(room.find_child("NextTrackButton", true, false) as Control)
	await _frames(4)
	var next_key := room.current_key()
	_check(tag + " 次の曲", room.is_playing() and next_key != key and next_key != "", next_key)

	# --- 閉じるとホームの曲が続きから --------------------------------------------------
	await _click(room.find_child("MusicRoomBackButton", true, false) as Control)
	await _frames(2)
	_check(tag + " 閉じるとページの曲は止まる", not room.visible and not room.player.playing, "")
	await _wait(1.2)
	_check(tag + " ホームの曲が戻る", menu.current_track() == "home" and menu.player.playing, menu.current_track())
	_check(tag + " ホームの曲は続きから", menu.player.get_playback_position() >= home_at, "%.2f >= %.2f" % [menu.player.get_playback_position(), home_at])

	# --- 画面ごとの曲 -----------------------------------------------------------------
	await _click(game.find_child("CreatorHomeMonitor", true, false) as Control)
	await _wait(3.0)
	_check(tag + " ボス作成の曲", menu.current_track() == "creator" and menu.player.playing, menu.current_track())
	var creator_peak := await _loudest(0.6)
	_check(tag + " ボス作成の曲が聞こえる", creator_peak > -40.0, "%.1f dB" % creator_peak)
	await _shot(tag + "_04_creator")
	await _click(game.creator_entry.find_child("BackToRootButton", true, false) as Control)
	await _wait(1.6)
	_check(tag + " ホームへ戻るとホームの曲", menu.current_track() == "home" and menu.player.playing, menu.current_track())
	await _click(game.find_child("ChallengeHomeMonitor", true, false) as Control)
	await _wait(3.0)
	_check(tag + " 挑戦のボス選びの曲", menu.current_track() == "challenge" and menu.player.playing, menu.current_track())
	await _click(game.challenge_entry.find_child("OnlineListBackButton", true, false) as Control)
	await _wait(1.6)
	await _click(account_button)
	await _wait(1.6)
	_check(tag + " アカウントの曲", menu.current_track() == "account" and menu.player.playing, menu.current_track())
	await _click(game.find_child("AccountBackButton", true, false) as Control)
	await _wait(1.6)
	_check(tag + " アカウントから戻るとホームの曲", menu.current_track() == "home" and menu.player.playing, menu.current_track())
	game.queue_free()
	await _frames(6)
	RBMLocalStageRepository.set_stages_dir_for_testing("")

## 表示の言語だけを切り替える（保存しない）。ゲームの画面は RBMLocale.locale_changed で文字を入れ直す。
func _show_locale(locale: String) -> void:
	TranslationServer.set_locale(locale)
	RBMLocale.set("_locale", locale)
	RBMLocale.locale_changed.emit(locale)

## 題の画面の「起動」の動き（2026-12-21、約2〜3秒）が終わってホームが見えるまで待つ。
func _wait_for_home(game: RBMGameRoot) -> void:
	var launcher := game.get("_title_boot_launcher") as Control
	var limit := Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < limit and is_instance_valid(launcher) and launcher.is_visible_in_tree():
		await tree.process_frame
	await _wait(0.4)

## sec 秒の間のコマの経過時間（いちばん長いコマ・20ms 超・33ms 超の数）。
func _frame_times(sec: float) -> Dictionary:
	var r := {"worst": 0.0, "over20": 0, "over33": 0, "frames": 0}
	var start := Time.get_ticks_msec()
	var last := Time.get_ticks_usec()
	while Time.get_ticks_msec() - start < int(sec * 1000.0):
		await tree.process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		r.frames += 1
		r.worst = maxf(r.worst, ms)
		if ms > 20.0:
			r.over20 += 1
		if ms > 33.0:
			r.over33 += 1
	return r

func _hide_demo_welcome(game: RBMGameRoot) -> void:
	var welcome = game.get("_demo_welcome")
	if welcome != null and is_instance_valid(welcome) and (welcome as Control).visible:
		(welcome as Control).visible = false

## ホームの上の段（右上）のボタンが互いに重ならず、1280×720 の中に収まるか。
func _top_buttons_ok(game: RBMGameRoot) -> bool:
	var rects: Array[Rect2] = []
	for n in ["LocaleToggleButton", "AccountButton", "MusicRoomButton", "SettingsButton", "QuitGameButton"]:
		var b := game.find_child(n, true, false) as Control
		if b != null and b.is_visible_in_tree():
			rects.append(b.get_global_rect())
	for i in range(rects.size()):
		if not Rect2(0, 0, 1280, 720).encloses(rects[i]):
			print("OUTSIDE ", rects[i])
			return false
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				print("OVERLAP ", rects[i], " ", rects[j])
				return false
	return rects.size() >= 3

## 見えている Label の文字が、自分の枠からはみ出していないか（clip・折り返しの物は除く）。
func _no_overflow(root_node: Node) -> bool:
	for l in root_node.find_children("*", "Label", true, false):
		var label := l as Label
		if not label.is_visible_in_tree() or label.clip_text or label.text.is_empty() or label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			continue
		if label.get_combined_minimum_size().x > label.size.x + 1.0:
			print("OVERFLOW ", label.name, " ", label.text, " ", label.get_combined_minimum_size().x, " > ", label.size.x)
			return false
	return true

## 行の題・説明（clip_text の Label）が枠に収まっているか（「…」で切れていないか）。
func _titles_fit(room: Control) -> bool:
	var ok := true
	for l in room.find_children("*", "Label", true, false):
		var label := l as Label
		if not label.clip_text or label.text.is_empty():
			continue
		var font := label.get_theme_font("font")
		var fs := label.get_theme_font_size("font_size")
		var w := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if w > label.size.x + 1.0:
			print("CLIPPED ", label.name, " ", label.text, " ", w, " > ", label.size.x)
			ok = false
	return ok
