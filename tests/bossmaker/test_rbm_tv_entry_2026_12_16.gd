extends GutTest
## 挑戦の戦闘への入り（src/bossmaker/visuals/encounter/rbm_tv_entry.gd）の契約テスト。2026-12-16 案J 第3版 →
## 2026-12-21 ユーザー採用の「カセットをゲーム機に差し込む」案A（テレビが落ちてくる所を、差し込む場面に替えた。電源が入った後は同じ）。
## 見た目・速さ・音の良し悪しは実GPU（tools/verify_encounter_gpu.gd）と動画で確かめる。ここでは次を確かめる:
## - テレビの前で止まってから呼び出し元の処理（戦闘を始める）を1回だけ呼び、画面の中へ入り終わるまで登場を待たせ、開き終わったら残らない
## - プレイヤーの操作なしで最後まで進む。出ている間は入力を下の画面へ届けない
## - 重いフレームがあっても押す動きを飛ばさない。登場が始まらなくても、題の画面のまま残り続けない
## - 題の画面の絵は、選ばれた11枚から1枚ずつランダムに出て小さく動く。朝・夜は時計で決まり、看板の場所は絵と合っている。音は1回ずつ鳴り、押す音はほかの音より大きくない
## - 「挑戦する」だけで使い、その間はメニューの BGM を流さない
const TvEntry = preload("res://src/bossmaker/visuals/encounter/rbm_tv_entry.gd")
const Pictures = preload("res://src/bossmaker/visuals/encounter/rbm_tv_entry_pictures.gd")
const ScreenClose = preload("res://src/bossmaker/visuals/encounter/rbm_screen_close.gd")
const IntroPlayer = preload("res://src/bossmaker/visuals/encounter/rbm_intro_player.gd")
const Overlay = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_overlay.gd")
const Insert = preload("res://src/bossmaker/visuals/encounter/rbm_cassette_insert.gd")
const STEP := 1.0 / 60.0

var _calls := 0

func before_each() -> void:
	_calls = 0

func after_each() -> void:
	for n in get_tree().get_nodes_in_group(ScreenClose.GROUP):
		n.free()

func _start() -> CanvasLayer:
	var host := Node.new()
	add_child_autofree(host)
	var layer := TvEntry.start(host, func(): _calls += 1)
	layer.set_process(false)
	return layer

func _run_to(layer: CanvasLayer, age: float) -> void:
	while float(layer._age) < age:
		layer._process(STEP)

func test_it_runs_to_the_battle_by_itself() -> void:
	var layer := _start()
	assert_eq(ScreenClose.active_count(get_tree()), 1, "counted as a closing layer")
	_run_to(layer, TvEntry.T_HOLD - STEP * 2.0)
	assert_eq(_calls, 0, "the battle is not started while the view is still moving")
	assert_false(ScreenClose.intro_held(get_tree()))
	_run_to(layer, TvEntry.T_HOLD + STEP)
	assert_eq(_calls, 1, "started while the television is standing still")
	assert_true(ScreenClose.intro_held(get_tree()), "the intro waits until the view is inside the screen")
	_run_to(layer, TvEntry.T_READY + STEP)
	assert_eq(_calls, 1, "once")
	assert_false(ScreenClose.intro_held(get_tree()))
	ScreenClose.release_all(get_tree())
	assert_false(layer.is_queued_for_deletion(), "the sign opens onto the battle first")
	var t := 0.0
	while not layer.is_queued_for_deletion() and t < 2.0:
		layer._process(STEP)
		t += STEP
	assert_almost_eq(t, TvEntry.OPEN_WAIT + TvEntry.OPEN_TIME, 0.05)
	await get_tree().process_frame
	assert_eq(ScreenClose.active_count(get_tree()), 0, "nothing is left")
	assert_eq(_calls, 1)

## 押してから戦闘が見えるまでの長さは、ユーザーが動画で承認した値（題の画面が画面いっぱいになるまで 2.96秒。2026-12-21）。
func test_the_length_is_the_approved_one() -> void:
	assert_almost_eq(TvEntry.T_READY, 2.96, 0.001)
	assert_almost_eq(TvEntry.T_READY + TvEntry.OPEN_WAIT + TvEntry.OPEN_TIME, 3.42, 0.001)
	assert_eq(Insert.T_CLOSE, ScreenClose.DURATION)
	assert_eq(TvEntry.T_CLOSE, ScreenClose.DURATION, "the current screen closes the same way as everywhere else")

func test_release_before_the_battle_starts_removes_it_at_once() -> void:
	var layer := _start()
	_run_to(layer, 0.5)
	ScreenClose.release_all(get_tree())
	assert_true(layer.is_queued_for_deletion())
	assert_eq(_calls, 0)

## 戦闘を作るフレームが長くかかっても、看板が押される動きは飛ばない。
func test_a_slow_frame_does_not_skip_the_press() -> void:
	var layer := _start()
	_run_to(layer, TvEntry.T_HOLD + STEP)
	layer._process(1.5)
	assert_lt(float(layer._age), TvEntry.T_PRESS, "a slow frame advances only a little")

func test_it_does_not_stay_forever_when_the_intro_never_starts() -> void:
	var layer := _start()
	_run_to(layer, TvEntry.T_READY)
	for i in 200:
		if layer.is_queued_for_deletion():
			break
		layer._process(0.05)
	assert_true(layer.is_queued_for_deletion() or bool(layer._released), "opens by itself after the limit")

func test_input_does_not_reach_the_screen_below() -> void:
	var layer := _start()
	for age in [0.1, 1.0, TvEntry.T_HOLD + 0.1, TvEntry.T_PRESS + 0.1]:
		_run_to(layer, age)
		var blocker: Control = layer._close_rect
		assert_true(blocker.visible)
		assert_eq(blocker.mouse_filter, Control.MOUSE_FILTER_STOP)
		assert_eq(blocker.size, Vector2(1280, 720))
		assert_true(blocker.has_focus(), "keys go to the blocker at %.1f" % age)

func test_the_picture_follows_the_clock() -> void:
	for hour in 24:
		assert_eq(TvEntry.is_night(hour), hour >= 18 or hour < 5, "%d時" % hour)

## 2026-12-17 ユーザー「GAMESTARTボタン押すまではテレビの枠はだしててほしい」。
func test_the_television_frame_stays_until_the_sign_is_pressed() -> void:
	var layer := _start()
	_run_to(layer, TvEntry.T_LAND)
	while float(layer._age) < TvEntry.T_DIVE - STEP:
		layer._process(STEP)
		assert_true((layer._room_rect as Control).visible)
		# テレビの画面（題が映る所）のまわりに、上下左右とも枠が見えている（承認された動画と同じカメラ。寄る途中も画面の外へ切れず、止まって看板が押される間は 36px 以上）
		var at := Insert.pose(Insert.frame_of(layer._age) / Insert.FPS, true)
		for corner in [Vector2(-2.62, -1.74), Vector2(2.62, 1.74), Vector2(-2.62, 1.74), Vector2(2.62, -1.74)]:
			var p := Insert.project(Insert.SCREEN_CENTER + Vector3(corner.x, corner.y, 0.0), at.cam, at.tar)
			assert_true(Rect2(0, 0, 1280, 720).grow(-36.0 if float(layer._age) > TvEntry.T_HOLD else 0.0).has_point(p), "framed at %.2f %s" % [layer._age, p])
	assert_gt(float(layer._title.press), 0.0, "pressed inside the television")
	_run_to(layer, TvEntry.T_READY + STEP)
	assert_false((layer._room_rect as Control).visible, "then the view goes into the screen")

## 2026-12-21 ユーザー採用の案A: 画面にあったカセットが、同じ場所・同じラベルのまま飛んでゲーム機へ入る。
func test_the_cassette_on_the_page_flies_into_the_console() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var page := RBMCassette.new().setup("musha", "墨染めの武者", "HARDCORE", 100)
	page.position = Vector2(68, 108)
	host.add_child(page)
	var layer := TvEntry.start(host, func(): pass, {"boss": "musha", "name": "墨染めの武者", "mode": "HARDCORE", "node": page})
	layer.set_process(false)
	assert_false(page.visible, "the cassette leaves the page")
	# 始まりは画面のカセットと同じ場所・同じ大きさ
	var rect := Insert.cassette_rect(Insert.pose(0.0, true, layer._start_at))
	assert_almost_eq(rect.get_center().x, page.get_global_rect().get_center().x, 4.0)
	assert_almost_eq(rect.size.x, page.size.x, 36.0) # 描く範囲は、厚みと 4px の余白の分だけ大きい
	var label: RBMCassette = layer._label_view.get_child(0)
	assert_eq([label.boss_id, label.boss_name, label.mode], ["musha", "墨染めの武者", "HARDCORE"])
	assert_eq(layer._cart_material.get_shader_parameter("ccol"), Insert.BLACK, "a HARDCORE cassette is black")
	# 差し込み口の真上 → 奥まで
	assert_eq(Insert.pose(TvEntry.T_DROP, true, layer._start_at).cpos, Insert.HOVER)
	assert_almost_eq((Insert.pose(TvEntry.T_ON, true, layer._start_at).cpos as Vector3).y, Insert.INSERTED.y, 0.01)
	layer.free()
	assert_true(page.visible, "back on the page when the player returns")

func test_the_room_pictures_cover_the_whole_scene_for_morning_and_night() -> void:
	for tag in ["night", "day"]:
		var plates: Resource = load(TvEntry.PLATE_PATH % tag)
		assert_eq(plates.first, Insert.FIRST_FRAME)
		assert_eq(plates.index.size(), Insert.FRAMES - Insert.FIRST_FRAME, "one entry per frame")
		assert_eq(int(plates.index[-1]), plates.frames.size() - 1)
		for i in [0, plates.frames.size() / 2, plates.frames.size() - 1]:
			assert_eq((plates.decode(i) as Image).get_size(), Vector2i(640, 360), "%s %d" % [tag, i])

## 2026-12-17 ユーザーが選んだ11枚（1・2・3・4・5・9・11・12・13・15・16）。朝と夜で同じ顔ぶれ。
func test_the_eleven_chosen_pictures_exist_for_morning_and_night() -> void:
	assert_eq(Pictures.LIST.keys(), ["door", "bridge", "arena", "throne", "giant", "dragon", "reaper", "versus", "sea", "forest", "crest"])
	for id: String in Pictures.LIST:
		var board := Pictures.board(id)
		assert_eq(board.size, Vector2(132, 22))
		assert_true(Rect2(0, 0, 320, 180).encloses(board), id)
		for night in [true, false]:
			var tag := "%s %s" % [id, "night" if night else "day"]
			var files := Pictures.paths(id, night)
			var sheet := (load(files[0]) as Texture2D).get_image()
			assert_eq(sheet.get_size(), Vector2i(1280, 720), "16 frames: " + tag)
			# 小さく動く: 3コマ後（約0.4秒後）と同じではないが、ほとんどの場所は止まっている
			var still := 0
			for y in range(0, 180, 3):
				for x in range(0, 320, 3):
					if sheet.get_pixel(x, y).is_equal_approx(sheet.get_pixel(x + 960, y)):
						still += 1
			assert_between(still / 6420.0, 0.40, 0.995, "moves a little: " + tag)
			var plate := (load(files[1]) as Texture2D).get_image()
			assert_eq(plate.get_width(), 320)
			assert_eq(plate.get_height() % 3, 0, "three rows")
			assert_eq(Pictures.edge(id, night).size(), 4)
			# 看板が開く所は、看板の絵の板の場所と合っている
			var row := plate.get_height() / 3
			for i in 3:
				var y := int(Pictures.PLATE_MARGIN + board.size.y * 0.5) + row * i
				assert_gt(plate.get_pixel(int(board.position.x) + 1, y).a, 0.9, "%s row %d left" % [tag, i])
				assert_gt(plate.get_pixel(int(board.end.x) - 2, y).a, 0.9, "%s row %d right" % [tag, i])
				assert_lt(plate.get_pixel(int(board.position.x) + 6, row * i).a, 0.1, "%s row %d above" % [tag, i])

func test_every_picture_comes_out_before_any_repeats() -> void:
	Pictures._deck.clear()
	var last := ""
	for round_i in 6:
		var seen := {}
		for i in Pictures.LIST.size():
			var id := Pictures.draw_next()
			assert_ne(id, last, "never the same picture twice in a row")
			last = id
			seen[id] = true
		assert_eq(seen.size(), Pictures.LIST.size(), "each of the eleven once per round")

func test_drawing_a_picture_does_not_touch_the_shared_random_numbers() -> void:
	seed(20261217)
	var expected := randi()
	seed(20261217)
	for i in 30:
		Pictures.draw_next()
	assert_eq(randi(), expected)

func test_the_picture_moves_while_the_title_screen_is_shown() -> void:
	var layer := _start()
	_run_to(layer, TvEntry.T_ON + 0.05)
	assert_not_null(layer._title.sheet, "ready before the power comes on")
	assert_eq(layer._board, Pictures.board(layer.picture_id))
	var first := Pictures.frame_rect(layer._title.shown)
	_run_to(layer, TvEntry.T_HOLD + 0.1)
	assert_ne(Pictures.frame_rect(layer._title.shown), first)
	_run_to(layer, TvEntry.T_READY)
	for i in Pictures.FRAMES:
		assert_true(Rect2(0, 0, 1280, 720).encloses(Pictures.frame_rect(i / Pictures.FPS)))
	assert_eq(Pictures.frame_rect(Pictures.FRAMES / Pictures.FPS), Pictures.frame_rect(0.0), "loops")

func test_each_sound_plays_once_in_order() -> void:
	var layer := _start()
	_run_to(layer, TvEntry.T_READY)
	var keys: Array = layer._audio.history.map(func(h): return h[1])
	assert_eq(keys, ["enc:crt_off", "enc:cassette_fly", "enc:cassette_insert", "enc:power_switch", "enc:tv_on", "enc:game_start", "enc:tv_dive"])
	for key in TvEntry.SOUNDS:
		var path: String = IntroPlayer.Audio.path_of(key)
		assert_true(TvEntry.SOUND_FILES.any(func(s): return s.resource_path == path), "%s is loaded with the script" % key)

## 2026-12-16 ユーザー「クリック音が他の音に比べて大きく聞こえる」: 押す音（一番大きい 0.1秒の平均）は、閉じる音と同じくらい。ほかの音の大きさは、承認された動画（2026-12-21）と同じ値。
func test_the_press_is_not_louder_than_the_other_sounds() -> void:
	var press := _loudest_db("enc:game_start")
	assert_eq([TvEntry.SOUNDS["enc:cassette_insert"], TvEntry.SOUNDS["enc:tv_on"], TvEntry.SOUNDS["enc:power_switch"]], [1.1, 6.0, -4.0])
	assert_lt(press, _loudest_db("enc:crt_off") + 3.0)

## 2026-12-23 ユーザー「カセットを差し込むときの音がおかしすぎる。カチッという音がしてない」→ 案5。はまる音（一番大きい所）が、カセットが奥まで入るコマに合う。
func test_the_cassette_clicks_when_it_is_all_the_way_in() -> void:
	var stream: AudioStreamWAV = load(IntroPlayer.Audio.path_of("enc:cassette_insert"))
	var bytes := FileAccess.get_file_as_bytes(IntroPlayer.Audio.path_of("enc:cassette_insert"))
	var channels := bytes.decode_u16(22)
	var rate := bytes.decode_u32(24)
	var at := 12
	while bytes.slice(at, at + 4).get_string_from_ascii() != "data":
		at += 8 + bytes.decode_u32(at + 4)
	var loudest := 0
	var where := 0
	for i in range(at + 8, at + 8 + bytes.decode_u32(at + 4), 2):
		var v := absi(bytes.decode_s16(i))
		if v > loudest:
			loudest = v
			where = (i - at - 8) / 2 / channels
	assert_not_null(stream)
	assert_almost_eq(TvEntry.T_DROP + 0.06 + where / float(rate), TvEntry.T_LAND, 0.03)

func _loudest_db(key: String) -> float:
	var bytes := FileAccess.get_file_as_bytes(IntroPlayer.Audio.path_of(key))
	var channels := bytes.decode_u16(22)
	var rate := bytes.decode_u32(24)
	assert_eq(bytes.decode_u16(34), 16, "%s is 16-bit" % key)
	var at := 12
	while bytes.slice(at, at + 4).get_string_from_ascii() != "data":
		at += 8 + bytes.decode_u32(at + 4)
	var end := at + 8 + bytes.decode_u32(at + 4)
	at += 8
	var window := int(rate * 0.1) * channels
	var best := 0.0
	while at + window * 2 <= end:
		var sum := 0.0
		for i in range(0, window, 4):
			var v := bytes.decode_s16(at + i * 2) / 32768.0
			sum += v * v
		best = maxf(best, sum / (window / 4.0))
		at += window
	return linear_to_db(sqrt(best)) + float(TvEntry.SOUNDS[key])

# ---------------------------------------------------------------------------

## 看板が開いた中に登場が最初から見えるよう、始まりの黒い幕を出さない。ほかの入り方（閉じるだけ）では今までどおり黒から始まる。
func test_the_intro_skips_its_black_start_only_behind_the_sign() -> void:
	assert_false(ScreenClose.intro_shown_behind(get_tree()))
	var host := Node.new()
	add_child_autofree(host)
	var plain := ScreenClose.start(host, func(): pass)
	assert_false(ScreenClose.intro_shown_behind(get_tree()), "the plain close starts from black")
	assert_false(ScreenClose.intro_held(get_tree()))
	plain.free()
	_start()
	assert_true(ScreenClose.intro_shown_behind(get_tree()))
	for skip in [false, true]:
		var player := IntroPlayer.new()
		autofree(player)
		player.skip_fade_in = skip
		player.overlay = Overlay.new()
		autofree(player.overlay)
		var choreo: RefCounted = IntroPlayer.CHOREO["slime"].new()
		choreo.p = player
		choreo.fade_in(0.30, 0.36)
		assert_eq(player.overlay.fade, 0.0 if skip else 1.0)
		choreo.p = null

func test_only_the_challenge_button_uses_it() -> void:
	var entry := FileAccess.get_file_as_string("res://src/bossmaker/challenge/rbm_challenge_entry.gd")
	assert_true(entry.contains("TvEntry.start(self, _start_challenge.bind(definition, info), _entry_cassette())"))
	for path in ["res://src/bossmaker/challenge/rbm_challenge_battle_view.gd", "res://src/bossmaker/creator/rbm_creator_clear_check_view.gd"]:
		var source := FileAccess.get_file_as_string(path)
		assert_true(source.contains("ScreenClose.start("), path)
		assert_false(source.contains("rbm_tv_entry"), "retry and the clear check keep the plain close: " + path)

## 2026-12-16 ユーザー「挑戦ボタン押したらBGMはなしにしよう」。
func test_the_menu_music_stops_when_the_challenge_button_is_pressed() -> void:
	var root := RBMGameRoot.new()
	add_child_autofree(root)
	await get_tree().process_frame
	root._title_boot_launcher._finish_start()
	await get_tree().process_frame
	root._challenge_button.pressed.emit()
	assert_eq(root.menu_bgm_track(), "challenge")
	var layer := TvEntry.start(root.challenge_entry, func(): pass)
	layer.set_process(false)
	assert_eq(root.menu_bgm_track(), "", "silent before the battle screen is shown")
	# 今の画面が閉じ終わるまでに消える
	var m := RBMMenuBgm.new()
	m.track_source = func() -> String: return "home" if ScreenClose.active_count(get_tree()) == 0 else ""
	add_child_autofree(m)
	m._track = "home"
	m._gain = 1.0
	m.player.stream = RBMBossBgm.load_stream(RBMBgmCatalog.menu_path("home"))
	m.player.play()
	for i in 7:
		m._process(0.05)
	assert_false(m.is_audible(), "gone by the time the screen has closed")
	layer.free()
	assert_eq(root.menu_bgm_track(), "challenge", "back in the list the music returns")
