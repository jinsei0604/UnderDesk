extends GutTest
## 起動時の HAMAL のロゴ（2026-11-30、RBMLogoIntro）。
## - ゲームの中の絵が、承認された動画を作った台本（tools/hamal_logo/render.cjs）と画素まで同じ（暗転前の 10 コマの md5）
## - 暗転は 5 段、全体 5.3 秒、音は効果音のバス
## - 流すのは書き出したゲームだけ（エディター・GUT では流さない）。流れている間はタイトルの部屋を止め、終わったら動かす
## - キー・クリックで飛ばせ、入力は下のタイトルへ漏れない

func after_each() -> void:
	RBMLogoIntro.play_override = -1

func _md5(image: Image) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(image.get_data())
	return ctx.finish().hex_encode()

func test_frames_match_the_approved_video_script() -> void:
	var logo := RBMLogoIntro.new()
	autofree(logo)
	assert_eq(logo.reference_md5.size(), 10, "台本が書いた照合用のコマ")
	for key in logo.reference_md5:
		var image := logo.render_frame(float(key))
		assert_eq(image.get_width(), 320)
		assert_eq(image.get_height(), 180)
		assert_eq(image.get_format(), Image.FORMAT_RGB8)
		assert_eq(_md5(image), str(logo.reference_md5[key]), "t=%s の絵が台本と同じ" % key)

## マーク（左右対称のしずくと角＝太い線）の中心線と HAMAL の文字が、画面の真ん中にある。
## 左上へ飛び出す星座まで入れた範囲で真ん中に置いていたので、マークが 3 ドット右にあり、文字がマークより左にずれて見えた（2026-12-07 に直した）。
func test_the_mark_and_the_word_sit_on_the_screen_center() -> void:
	var logo := RBMLogoIntro.new()
	autofree(logo)
	var center := 320 / 2.0
	var lo := 9999
	var hi := -1
	for i in range(0, logo._cells.size(), 4):
		if logo._cells[i + 2] == 1:
			lo = mini(lo, logo._cells[i])
			hi = maxi(hi, logo._cells[i])
	assert_eq((lo + hi + 1) / 2.0, center, "マークの中心線が画面の真ん中")
	var tlo := 9999
	var thi := -1
	for k in range(0, logo._text_cells.size(), 4):
		tlo = mini(tlo, logo._text_cells[k])
		thi = maxi(thi, logo._text_cells[k])
	assert_almost_eq((tlo + thi + 1) / 2.0, center, 0.5, "HAMAL の文字の範囲の中心も真ん中（文字の幅が奇数なので半ドットまで）")

## 星座は、おひつじ座の本物の並び（41番星 → ハマル → シェラタン → メサルティム）。一番大きい星が、線の曲がり角にあるハマル
## （作者の名前 HAMAL の由来。2026-12-25 ユーザーの決定で、元の絵の並びから直した）。
func test_the_constellation_is_aries_with_hamal_as_the_biggest_star() -> void:
	var logo := RBMLogoIntro.new()
	autofree(logo)
	assert_eq(logo._dots.size(), 4)
	var at: Array[Vector2] = []
	for i in logo._dots.size():
		var d: Dictionary = logo._dots[i]
		at.append(Vector2(d.ci, d.cj) + Vector2.ONE * (0.5 if int(d.dia) % 2 == 1 else 0.0))
		if i != logo._main_dot:
			assert_lt(int(d.dia), int(logo._dots[logo._main_dot].dia), "ハマルが一番大きい")
	assert_eq(logo._main_dot, 1, "左上の端の次＝曲がり角の星")
	for i in range(1, 4):
		assert_true(at[i].x > at[i - 1].x and at[i].y > at[i - 1].y, "左上から右下へ並ぶ")
	assert_gt(at[0].distance_to(at[1]), at[1].distance_to(at[2]) + at[2].distance_to(at[3]), "41番星だけが遠い")
	var bend: Array[float] = []
	for i in [1, 2]:
		bend.append(absf((at[i] - at[i - 1]).angle_to(at[i + 1] - at[i])))
	assert_gt(bend[0], deg_to_rad(15.0), "ハマルの所で曲がる（本物の空では約21度）")

func test_timeline_fade_and_sound() -> void:
	var logo := RBMLogoIntro.new()
	autofree(logo)
	assert_almost_eq(logo.duration, 5.3, 0.001)
	assert_eq(logo.fade_factor(0.0), 1.0)
	assert_eq(logo.fade_factor(4.44), 1.0, "暗転は 4.45 秒から")
	assert_almost_eq(logo.fade_factor(4.5), 0.8, 0.001)
	assert_almost_eq(logo.fade_factor(4.7), 0.4, 0.001)
	assert_eq(logo.fade_factor(4.93), 0.0, "5 段目で真っ黒")
	var sound := load(RBMLogoIntro.SOUND_PATH) as AudioStreamWAV
	assert_not_null(sound)
	assert_almost_eq(sound.get_length(), 5.3, 0.01, "音と絵の長さが同じ")
	# 始めは真っ暗（背景の色だけ）、描き終わりの後はクリーム色の線がある
	var first := logo.render_frame(0.0)
	assert_eq(first.get_pixel(160, 90), Color8(5, 7, 15))
	var done := logo.render_frame(4.0)
	var cream := 0
	for y in 180:
		for x in 320:
			if done.get_pixel(x, y) == Color8(246, 241, 228):
				cream += 1
	assert_gt(cream, 700, "アイコンと HAMAL の文字がクリーム色で出ている")

func test_not_played_in_editor_or_tests() -> void:
	assert_false(OS.has_feature("template"))
	assert_false(RBMLogoIntro.should_play(), "書き出したゲームだけで流す")
	var root := RBMGameRoot.new()
	add_child_autofree(root)
	await get_tree().process_frame
	assert_null(root.find_child("LogoIntro", false, false))
	var launcher := root.find_child("TitleBootLauncher", true, false)
	assert_eq(launcher.process_mode, Node.PROCESS_MODE_INHERIT)

func test_title_waits_for_the_logo_and_then_starts() -> void:
	RBMLogoIntro.play_override = 1
	var root := RBMGameRoot.new()
	add_child_autofree(root)
	await get_tree().process_frame
	var logo := root.find_child("LogoIntro", false, false) as RBMLogoIntro
	assert_not_null(logo)
	assert_eq(root.get_child(root.get_child_count() - 1), logo, "一番上に重なる")
	var launcher := root.find_child("TitleBootLauncher", true, false)
	assert_eq(launcher.process_mode, Node.PROCESS_MODE_DISABLED, "ロゴの間はタイトルの部屋を止める")
	assert_eq((logo.find_child("Sound", false, false) as AudioStreamPlayer).bus, &"SE")
	await get_tree().create_timer(0.5).timeout
	assert_false(launcher.can_process())
	assert_eq(launcher._elapsed, 0.0, "部屋の時間は進まない")
	watch_signals(logo)
	logo.skip()
	await get_tree().create_timer(0.3).timeout
	assert_eq(get_signal_emit_count(logo, "finished"), 1)
	assert_eq(launcher.process_mode, Node.PROCESS_MODE_INHERIT, "ロゴが終わったらタイトルが動く")
	await get_tree().create_timer(0.4).timeout
	assert_false(is_instance_valid(logo), "溶け終わったら消える")
	assert_gt(launcher._elapsed, 0.0, "部屋の動きが始まった")

func test_input_during_the_logo_skips_and_does_not_reach_start() -> void:
	RBMLogoIntro.play_override = 1
	var root := RBMGameRoot.new()
	add_child_autofree(root)
	await get_tree().process_frame
	var logo := root.find_child("LogoIntro", false, false) as RBMLogoIntro
	var launcher := root.find_child("TitleBootLauncher", true, false)
	watch_signals(launcher)
	watch_signals(logo)
	# 始まって 0.2 秒までは飛ばさない
	await get_tree().create_timer(0.2).timeout
	var early := InputEventKey.new()
	early.keycode = KEY_ENTER
	early.pressed = true
	Input.parse_input_event(early)
	await get_tree().process_frame
	assert_false(logo._finishing, "始まったばかりの押しっぱなしでは飛ばさない")
	await get_tree().create_timer(0.3).timeout
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(640, 360)
	Input.parse_input_event(click)
	await get_tree().process_frame
	assert_true(logo._finishing, "クリックで飛ばす")
	await get_tree().create_timer(0.3).timeout
	assert_eq(get_signal_emit_count(logo, "finished"), 1)
	assert_eq(get_signal_emit_count(launcher, "boot_completed"), 0, "飛ばしたクリックで START まで押さない")
	assert_false(launcher._starting)
	# 溶ける間のクリックもタイトルへ漏らさない
	Input.parse_input_event(click)
	await get_tree().process_frame
	assert_false(launcher._starting)
	# ロゴが消えた後はタイトルの START が今までどおり押せる
	await get_tree().create_timer(0.4).timeout
	assert_false(is_instance_valid(logo))
	Input.parse_input_event(click)
	# 2026-12-21 タイトルの演出 A2: 押してからホームまで約3.1秒（モニターへ寄って起動）
	await get_tree().process_frame
	assert_true(launcher._starting, "ロゴの後は START が効く")
	await wait_for_signal(launcher.boot_completed, 4.0)
	assert_eq(get_signal_emit_count(launcher, "boot_completed"), 1, "ロゴの後は START が効く")
