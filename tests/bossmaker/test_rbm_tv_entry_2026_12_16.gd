extends GutTest
## 挑戦の戦闘への入り（src/bossmaker/visuals/encounter/rbm_tv_entry.gd、2026-12-16 ユーザー採用の案J 第3版）の契約テスト。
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

## 押してから戦闘が見えるまでの長さは、ユーザーが動画で承認した値（約3.2秒。2026-12-16）。
func test_the_length_is_the_approved_one() -> void:
	assert_almost_eq(TvEntry.T_READY + TvEntry.OPEN_WAIT + TvEntry.OPEN_TIME, 3.2, 0.05)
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
		var tv: Control = layer._tv
		assert_true(tv.visible)
		# テレビの画面（題が映る所）のまわりに、上下左右とも枠が 60px 以上見えている
		var hole: Vector4 = layer._material.get_shader_parameter("hole")
		if float(layer._age) > TvEntry.T_ON:
			assert_true(Rect2(60, 60, 1160, 600).encloses(Rect2(hole.x, hole.y, hole.z, hole.w)), "framed at %.2f" % layer._age)
	assert_gt(float(layer._title.press), 0.0, "pressed inside the television")
	_run_to(layer, TvEntry.T_READY + STEP)
	assert_false((layer._tv as Control).visible, "then the view goes into the screen")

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
	assert_eq(keys, ["enc:crt_off", "enc:tv_fall", "enc:tv_land", "enc:tv_on", "enc:game_start", "enc:tv_dive"])
	for key in TvEntry.SOUNDS:
		var path: String = IntroPlayer.Audio.path_of(key)
		assert_true(TvEntry.SOUND_FILES.any(func(s): return s.resource_path == path), "%s is loaded with the script" % key)

## 2026-12-16 ユーザー「クリック音が他の音に比べて大きく聞こえる」: 押す音（一番大きい 0.1秒の平均）は、着地より小さく、閉じる音と同じくらい。
func test_the_press_is_not_louder_than_the_other_sounds() -> void:
	var press := _loudest_db("enc:game_start")
	assert_lt(press, _loudest_db("enc:tv_land") - 2.0)
	assert_lt(press, _loudest_db("enc:crt_off") + 3.0)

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
	assert_true(entry.contains("TvEntry.start(self, _start_challenge.bind(definition, info))"))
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
