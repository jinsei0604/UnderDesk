extends GutTest

## 押した時の短い演出（2026-12-24、ユーザーが動画で承認した「挑戦」「ボス作成」の切り替えと、ほかの10か所。RBMDeskFx）。
## 見た目・音の質は、実際の画面の録画で確かめる。ここでは「演出を出しても出さなくても結果が同じ」ことと、
## 後片付け・操作の受け方・残る物（作者クリアの跡、保存した後の棚）を確かめる。
## 画面の無い実行では演出は出ないので、出す側は RBMDeskFx.mode = "on" にして確かめる。

const TEST_DIR := "user://bossmaker_test_desk_fx/stages"

var _view: SubViewport
var _saved_locale := "ja"
var _tmp_steam_appid_path := "user://test_steam_dev_appid_desk_fx.local.txt"

## アカウントページ（とBGMのページ）は、開くと画像を裏で一度に読み始める。headless の描画は裏で同時にテクスチャを作ると壊れるので、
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
	RBMLocale.set_locale("ja")
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR)
	RBMSteamConfig.set_local_dev_app_id_path_for_testing(_tmp_steam_appid_path)
	var file := FileAccess.open(_tmp_steam_appid_path, FileAccess.WRITE)
	file.store_string("480")
	file.close()
	RBMDeskFx.mode = "on"

func after_each() -> void:
	RBMDeskFx.mode = ""
	RBMLocale.set_locale(_saved_locale)
	_remove_recursive(TEST_DIR)
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	RBMSteamConfig.set_local_dev_app_id_path_for_testing("")
	if FileAccess.file_exists(_tmp_steam_appid_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_tmp_steam_appid_path))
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

func _open_view() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child_autoqfree(_view)

func _open_home() -> RBMGameRoot:
	_open_view()
	var root := RBMGameRoot.new()
	_view.add_child(root)
	await _frames(3)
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

## host の下で今動いている演出（無ければ null）
func _fx_in(host: Node) -> RBMDeskFx:
	for c in host.get_children():
		if c is RBMDeskFx and (c as RBMDeskFx).is_playing():
			return c
	return null

func _fill(draft: RBMCreatorDraft, boss_name: String) -> void:
	draft.boss_name = boss_name
	draft.appearance_id = "appearance_dragon"
	draft.hp = 1000
	draft.atk = 100
	draft.spd = 50
	draft.add_skill({"name": "斬撃", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	draft.add_party_character("hero")

func _open_creator(mode: String) -> RBMCreatorMain:
	var root := await _open_home()
	root._show_only(root.creator_entry)
	root.creator_entry.enter_create()
	root.creator_entry._on_new_pressed()
	await _frames(1)
	if mode == "HARDCORE":
		root.creator_entry._on_choose_advanced_mode_pressed()
	else:
		root.creator_entry._on_choose_simple_mode_pressed()
	await _frames(2)
	return root.creator_entry.main

## 演出が自分で終わるまで待つ（解放される物を lambda に直接持たせると GUT がエラーに数えるので、弱い参照で持つ）。
func _wait_end(fx: RBMDeskFx) -> bool:
	var ref: WeakRef = weakref(fx)
	return await wait_until(func(): return ref.get_ref() == null or not ref.get_ref().is_playing(), 4.0)

func _finish(host: Node) -> void:
	var fx := _fx_in(host)
	if fx != null:
		fx.skip()
	await _frames(2)

# ---------------------------------------------------------------------------
# 土台
# ---------------------------------------------------------------------------

## 部品を動かして、つぶして、薄くするだけの演出
class Probe:
	extends RBMDeskFx
	var target: Control
	var steps := 0
	func _step(f: float) -> void:
		steps += 1
		shift(target, Vector2(f, -f))
		squash(target, 0.5, Vector2(10, 10))
		fade(target, 0.25)

func _probe_scene() -> Array:
	_open_view()
	var host := Control.new()
	host.size = Vector2(1280, 720)
	_view.add_child(host)
	var button := Button.new()
	button.position = Vector2(100, 100)
	button.size = Vector2(300, 100)
	button.modulate = Color(1.0, 0.5, 0.25, 0.8)
	host.add_child(button)
	var fx := Probe.new()
	fx.target = button
	return [host, button, fx]

func _assert_untouched(button: Control, why: String) -> void:
	assert_false(button.offset_transform_enabled, why + ": 場所のずれが残らない")
	assert_eq(button.offset_transform_position, Vector2.ZERO, why)
	assert_eq(button.offset_transform_scale, Vector2.ONE, why)
	assert_eq(button.modulate, Color(1.0, 0.5, 0.25, 0.8), why + ": 濃さが元のまま")
	assert_eq(button.position, Vector2(100, 100), why + ": 並べ方は変えない")

func test_motions_are_only_for_a_real_screen() -> void:
	RBMDeskFx.mode = ""
	assert_eq(RBMDeskFx.enabled(), DisplayServer.get_name() != "headless", "画面の無い実行では出さない")
	RBMDeskFx.mode = "off"
	assert_false(RBMDeskFx.enabled())
	RBMDeskFx.mode = "on"
	assert_true(RBMDeskFx.enabled())

func test_a_motion_puts_everything_back() -> void:
	var s := _probe_scene()
	var fx: Probe = s[2]
	watch_signals(fx)
	fx.length = 6.0
	fx.start(s[0])
	assert_true((s[1] as Control).offset_transform_enabled, "動いている")
	assert_true(await _wait_end(fx))
	_assert_untouched(s[1], "最後まで")
	# 途中で飛ばした時・画面ごと消えた時も同じ
	var skipped := Probe.new()
	skipped.target = s[1]
	skipped.start(s[0])
	watch_signals(skipped)
	skipped.skip()
	skipped.skip()
	assert_signal_emit_count(skipped, "finished", 1, "終わりは1回だけ伝える")
	_assert_untouched(s[1], "飛ばした時")
	var removed := Probe.new()
	removed.target = s[1]
	removed.start(s[0])
	(s[0] as Control).remove_child(removed)
	_assert_untouched(s[1], "消えた時")
	removed.free()

func test_sounds_are_played_once_and_in_order() -> void:
	var s := _probe_scene()
	var fx: Probe = s[2]
	fx.length = 12.0
	fx.cues = [[8, "ui_save"], [1, "desk_stamp"], [4, "desk_lock_open"]]
	fx.start(s[0])
	assert_true(await _wait_end(fx))
	var history: Array = RBMDeskFx.AudioNode.for_owner(s[0]).history
	assert_eq(history, ["desk_stamp", "desk_lock_open", "ui_save"] as Array[String])

## 動いている間のクリックは後ろのボタンに届かない。始まってすぐの2回目（ダブルクリック）では飛ばさない。
func test_a_motion_keeps_clicks_from_the_screen_behind() -> void:
	var s := _probe_scene()
	var pressed := [0]
	(s[1] as Button).pressed.connect(func(): pressed[0] += 1)
	var fx: Probe = s[2]
	fx.length = 100000.0
	fx.start(s[0])
	await _click(Vector2(200, 150))
	assert_true(fx.is_playing(), "始まってすぐのクリックは受けるだけ")
	fx._time = 1.0
	fx.frame = 60.0
	await _click(Vector2(200, 150))
	assert_true(not is_instance_valid(fx) or not fx.is_playing(), "その後のクリックで終わりまで進む")
	assert_eq(pressed[0], 0, "後ろのボタンは押されない")
	await _click(Vector2(200, 150))
	assert_eq(pressed[0], 1, "終わったら、いつもどおり押せる")

## 次の操作を待たせない演出では、始まってすぐの間の後は、押した物がそのまま後ろに届く。
func test_a_motion_that_passes_clicks_ends_and_lets_them_through() -> void:
	var s := _probe_scene()
	var pressed := [0]
	(s[1] as Button).pressed.connect(func(): pressed[0] += 1)
	var fx: Probe = s[2]
	fx.length = 100000.0
	fx.passes_after_start = true
	fx.start(s[0])
	await _click(Vector2(200, 150))
	assert_eq(pressed[0], 0, "始まってすぐの間は受けるだけ")
	fx._advance(0.05)
	fx._time = 1.0
	fx._advance(0.0)
	await _click(Vector2(200, 150))
	assert_true(not is_instance_valid(fx) or not fx.is_playing())
	assert_eq(pressed[0], 1, "押した物がそのまま届く")

## 画面が替わって選択が移っただけの「ピッ」は、演出の音に重ねない。
func test_the_cursor_tick_does_not_overlap_the_start_of_a_motion() -> void:
	var root := await _open_home()
	var audio: Node = root._se_audio
	assert_true(audio.is_in_group(audio.UI_GROUP))
	audio._cursor_time = -1000
	audio._hover(root._settings_button)
	var tick: AudioStream = audio._cache.get("ui_cursor")
	var ticking := func() -> bool: return audio._players.any(func(p): return p.playing and p.stream == tick)
	assert_true(ticking.call(), "ふだんは鳴る")
	RBMDeskFx.hush_cursor(root)
	assert_false(ticking.call(), "同じコマで鳴り始めた分は止める")
	var before: int = audio.history.size()
	audio._hover(root._settings_button)
	assert_eq(audio.history.size(), before, "すぐ後の分も鳴らさない")

# ---------------------------------------------------------------------------
# ホームの「挑戦」「ボス作成」
# ---------------------------------------------------------------------------

func test_the_home_windows_switch_at_once_and_the_music_waits_for_the_motion() -> void:
	var root := await _open_home()
	root._show_menu()
	await _frames(2)
	for pair in [[root._create_button, root.creator_entry], [root._challenge_button, root.challenge_entry]]:
		root._menu_bgm.hold(0.2)
		root._open_from_home(pair[0])
		assert_true((pair[1] as Control).visible, "画面は押した時に替わる")
		assert_true(root._menu_bgm.is_held(), "曲は演出が落ち着くまで待つ")
		var fx: RBMDeskFx = root.get_tree().get_nodes_in_group(RBMDeskFx.GROUP).filter(func(n): return n.is_playing()).front()
		assert_not_null(fx, "演出が出ている")
		assert_eq(root.find_children("*", "RBMScreenShot", true, false).size(), 1)
		fx.skip()
		assert_false(root._menu_bgm.is_held(), "終わったら次の曲を始めてよい")
		await _frames(3)
		assert_eq(root.find_children("*", "RBMScreenShot", true, false).size(), 0, "前の画面の写しを残さない")
		assert_eq(root.get_tree().get_nodes_in_group(RBMDeskFx.GROUP).filter(func(n): return root.is_ancestor_of(n)).size(), 0)
		root._show_menu()
		await _frames(2)

func test_the_shelf_music_does_not_wait_for_a_slow_connection() -> void:
	RBMDeskFx.mode = "on"
	assert_eq(RBMDeskFx.p(10.0, INF, INF), 0.0, "まだ始まる時刻が決まっていない動きは、始まっていない")
	var view := Control.new()
	view.size = Vector2(1280, 720)
	add_child_autoqfree(view)
	var rows := Control.new()
	view.add_child(rows)
	var shot := RBMScreenShot.take(view)
	var fx := RBMWorldArrivalFx.play(view, rows, shot)
	fx.set_process(false)
	watch_signals(fx)
	fx._advance((RBMWorldArrivalFx.G + 60.0) / 60.0)
	assert_signal_emit_count(fx, "music_ready", 0, "少しの待ちなら、曲は明かりがつく時に始まる")
	assert_gt(fx._hum.volume_db, -12.0, "低い音が鳴っている")
	fx._advance(90.0 / 60.0)
	assert_signal_emit_count(fx, "music_ready", 1, "長く待つ時は、「読み込み中...」と一緒に棚の曲を始める")
	fx._advance(1.0)
	assert_lt(fx._hum.volume_db, -60.0, "待つ間は低い音を消す")
	fx.arrive([])
	fx._advance(4.0 / 60.0)
	assert_true(fx.is_playing())
	fx._advance(2.0)
	assert_false(fx.is_playing(), "届いた後は、いつもどおり終わる")
	assert_signal_emit_count(fx, "music_ready", 1, "曲の合図は1回だけ")

## 2026-12-25: つながらない時に、届く前の動きをクリックで飛ばすと、消えた演出を調べて途中で止まり、「一覧を取得できませんでした」が出なかった。
class SlowBrokenApi:
	extends RBMFakeBossApiAdapter
	func list_popular_bosses(_limit: int = 20, _mode: String = "") -> Dictionary:
		for i in range(30):
			await get_tree().process_frame
		return {"ok": false, "error_kind": "network", "message": ""}

func test_a_failed_list_is_told_even_after_the_arrival_was_skipped() -> void:
	var root := await _open_home()
	var api := SlowBrokenApi.new()
	add_child_autoqfree(api)
	var list: RBMOnlineBossListView = root.challenge_entry._online_list_view
	list.set_api_adapter_for_testing(api)
	root._show_menu()
	await _frames(2)
	root._open_from_home(root._challenge_button)
	await _frames(4)
	var fx: RBMDeskFx = root.get_tree().get_nodes_in_group(RBMDeskFx.GROUP).filter(func(n): return n.is_playing()).front()
	assert_true(fx is RBMWorldArrivalFx, "カセットが届く動きが出ている")
	fx.skip()
	await _frames(40)
	assert_false(is_instance_valid(fx), "飛ばした動きは片付いている")
	assert_eq(list._status_title_label.text, "一覧を取得できませんでした")
	assert_true(list._status_title_label.is_visible_in_tree() and list._retry_button.is_visible_in_tree(), "失敗したことと「もう一度読み込む」が画面に出る")
	root.free()

func test_the_home_windows_open_the_same_screens_without_motions() -> void:
	RBMDeskFx.mode = "off"
	var root := await _open_home()
	root._show_menu()
	root._open_from_home(root._create_button)
	assert_true(root.creator_entry.visible)
	assert_false(root._menu_bgm.is_held())
	root._show_menu()
	root._open_from_home(root._challenge_button)
	assert_true(root.challenge_entry.visible)
	assert_eq(root.find_children("*", "RBMDeskFx", true, false).size(), 0)

# ---------------------------------------------------------------------------
# 曲を聴くページ・終了
# ---------------------------------------------------------------------------

func _room() -> RBMMusicRoom:
	_open_view()
	var room := RBMMusicRoom.new()
	_view.add_child(room)
	room.open()
	await wait_until(func(): return room._rows_left.is_empty(), 5.0)
	return room

func test_the_song_starts_when_the_needle_is_down() -> void:
	var room := await _room()
	room.select(1)
	assert_true(room._needle_wait, "針が下りるのを待つ")
	assert_false(room.player.playing)
	assert_true(room.is_playing(), "選んだ曲は「再生中」のまま")
	assert_true(await wait_until(func(): return room.player.playing, 3.0), "針が下りたら始まる")
	assert_true(room._record.needle_down())
	# 次の曲を選ぶと前の曲は止まり、もう一度針を待つ
	room.select(2)
	assert_false(room.player.playing)
	assert_true(await wait_until(func(): return room.player.playing, 3.0))
	room.close()
	assert_false(room.player.playing, "閉じたら止める")

func test_pausing_while_the_needle_comes_down_keeps_the_song_stopped() -> void:
	var room := await _room()
	room.select(1)
	room.toggle_pause()
	assert_true(room.paused)
	await _frames(90)
	assert_true(room.paused, "待っている間に止めたら、止まったまま")
	assert_false(room.player.playing and not room.player.stream_paused)
	room.toggle_pause()
	assert_true(await wait_until(func(): return room.player.playing and not room.player.stream_paused, 3.0), "再生で頭から始まる")

func test_closing_while_the_needle_comes_down_never_starts_the_song() -> void:
	var room := await _room()
	room.select(1)
	room.close()
	await _frames(90)
	assert_false(room.player.playing)

func test_quitting_calls_the_quit_once_after_the_screen_goes_off() -> void:
	var root := await _open_home()
	var quits := [0]
	root.quit_action = func(): quits[0] += 1
	root._show_menu()
	root._on_quit_confirmed()
	root._on_quit_confirmed()
	assert_eq(quits[0], 0, "画面が消えてから終わる")
	assert_true(await wait_until(func(): return quits[0] > 0, 3.0))
	await _frames(3)
	assert_eq(quits[0], 1, "2回押しても1回だけ")
	RBMDeskFx.mode = "off"
	var other := await _open_home()
	other.quit_action = func(): quits[0] += 1
	other._on_quit_confirmed()
	assert_eq(quits[0], 2, "演出の無い時はすぐ終わる")

# ---------------------------------------------------------------------------
# ボス作成
# ---------------------------------------------------------------------------

## 2026-12-24 直した不具合: HARDCORE を選んだ直後、左のカセットが灰色（SIMPLE）のままだった。
func test_a_new_hardcore_boss_starts_with_the_black_cassette() -> void:
	for motions in ["on", "off"]:
		RBMDeskFx.mode = motions
		for mode in ["HARDCORE", "SIMPLE"]:
			var main := await _open_creator(mode)
			var shown: Array = main.find_children("*", "RBMCassette", true, false).filter(func(c): return c.is_visible_in_tree() and not _inside_fx(c))
			assert_gt(shown.size(), 0)
			for c in shown:
				assert_eq((c as RBMCassette).mode, mode, "演出 %s: 左のカセットが選んだモードの色" % motions)
			_view.queue_free()
			await _frames(2)

func _inside_fx(node: Node) -> bool:
	while node != null:
		if node is RBMDeskFx:
			return true
		node = node.get_parent()
	return false

func _summary_of(main: RBMCreatorMain) -> RBMCreatorStep7Summary:
	for v in main._step_views:
		if v is RBMCreatorStep7Summary:
			return v
	return null

## 「作者クリア」の跡は、クリアチェックが有効な間だけ。ボスを直したら消える。
func _press_in(root: Node, node_name: String) -> void:
	(root.find_child(node_name, true, false) as Button).pressed.emit()

## 足した行が飛んでくる途中で一覧が作り直されても（続けて直した・言語を替えた時など）、エラーも古い数字も残らない。
func test_the_list_can_be_rebuilt_in_the_middle_of_the_chip_motion() -> void:
	var main := await _open_creator("SIMPLE")
	await _finish(main)
	main.go_to_step(3)
	await _frames(2)
	var step := (main._current_view() as RBMCreatorStep4)._simple_view
	_press_in(step, "AddNormalActionButton")
	step._form._name_edit.text = "かみつき"
	_press_in(step, "ActionConfirmButton")
	var fx := _fx_in(main) as RBMChipInsertFx
	assert_not_null(fx, "行動を足すと、チップが差さる動きが出る")
	await _frames(2)
	assert_true(fx.is_playing())
	step.refresh()
	(step._normal_list as Container).queue_sort()
	await _frames(3)
	assert_null(_fx_in(main), "行が無くなった動きは、そこで終わる")
	var ids: Array = step._normal_skill_ids()
	assert_eq(ids.size(), 1)
	assert_eq((step._normal_list.find_child("NormalActionPercent_%s" % ids[0], true, false) as Label).text, "100%")
	var card := step._normal_list.find_child("NormalActionCard_%s" % ids[0], true, false) as Control
	assert_eq(card.modulate.a, 1.0, "新しい行が見えている")
	assert_false(card.offset_transform_enabled)

func test_the_clear_mark_shows_only_while_the_clear_check_is_valid() -> void:
	RBMDeskFx.mode = "off"
	var main := await _open_creator("SIMPLE")
	_fill(main.draft, "はんこのボス")
	main.go_to_step(main.summary_step())
	await _frames(2)
	var mark := _summary_of(main)._clear_stamp
	assert_false(mark.visible, "まだ勝っていない")
	main.draft.record_clear_check_success()
	main.go_to_step(main.summary_step())
	assert_true(mark.visible, "作者が勝った")
	main.draft.hp = 1500
	main.go_to_step(main.summary_step())
	assert_false(mark.visible, "ボスを直したら、もう一度勝つまで付かない")

## 跡は、公開する情報のチェックの字にかからない（英語・Steam なしで余白が一番狭い時も）。
func test_the_clear_mark_does_not_cover_the_public_info() -> void:
	RBMDeskFx.mode = "off"
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		var main := await _open_creator("SIMPLE")
		_fill(main.draft, "はんこのボス")
		main.draft.record_clear_check_success()
		main.go_to_step(main.summary_step())
		await _frames(3)
		var view := _summary_of(main)
		var mark := view._clear_stamp
		assert_string_ends_with(mark.texture.resource_path, "stamp_ink_%s.png" % locale)
		var ink := Image.load_from_file(ProjectSettings.globalize_path(mark.texture.resource_path))
		var at := mark.get_global_rect()
		var seen := 0
		for box: CheckBox in view.find_children("*", "CheckBox", true, false):
			if not box.is_visible_in_tree():
				continue
			seen += 1
			# 字のある所だけ（四角いチェックの右。字の高さは行の真ん中の字の大きさ分）
			var px := box.get_theme_font_size("font_size")
			var words := box.get_theme_font("font").get_string_size(box.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
			var all := box.get_global_rect()
			var r := Rect2(all.position.x, all.get_center().y - px / 2.0, 28.0 + words.x, px)
			var hit := r.intersection(at)
			var covered := 0
			for y in range(int(hit.position.y), int(hit.end.y), RBMDesktop.K):
				for x in range(int(hit.position.x), int(hit.end.x), RBMDesktop.K):
					var q := Vector2i((Vector2(x, y) - at.position) / RBMDesktop.K)
					if q.x >= 0 and q.y >= 0 and q.x < ink.get_width() and q.y < ink.get_height() and ink.get_pixelv(q).a > 0.3:
						covered += 1
			assert_eq(covered, 0, "%s: 「%s」に跡がかからない" % [locale, box.text])
		assert_gt(seen, 3)
		_view.queue_free()
		await _frames(2)

## はんこを押す動きは、その戦いで初めて勝った時だけ。結果（跡・公開できるか）は動きの前から変わっている。
func test_the_stamp_is_pressed_only_for_the_first_win() -> void:
	var main := await _open_creator("SIMPLE")
	await _finish(main)
	_fill(main.draft, "はんこのボス")
	main._cleared_before_check = false
	main._on_clear_check_return_to_creator()
	await _frames(1)
	assert_null(_fx_in(main), "勝たずに戻った時は出さない")
	main.draft.record_clear_check_success()
	main._on_clear_check_return_to_creator()
	var fx := _fx_in(main)
	assert_true(fx is RBMClearStampFx)
	assert_true(_summary_of(main)._clear_stamp.visible)
	fx.skip()
	await _frames(2)
	assert_almost_eq(_summary_of(main)._clear_stamp.modulate.a, 1.0, 0.001, "終わったら跡がはっきり見える")
	main._cleared_before_check = true
	main._on_clear_check_return_to_creator()
	await _frames(1)
	assert_null(_fx_in(main), "もう済んでいる時は、もう一度押さない")
	assert_true(_summary_of(main)._clear_stamp.visible, "跡は付いたまま")

# ---------------------------------------------------------------------------
# 保存した後の棚
# ---------------------------------------------------------------------------

func test_the_saved_shelf_lines_up_old_to_new_with_the_new_boss_last() -> void:
	var shelf := RBMSavedShelf.new()
	add_child_autoqfree(shelf)
	var entries := []
	for i in 12:
		var t := (i * 5) % 12  # 順番はばらばらに渡す
		entries.append({"stage_id": "s%d" % t, "appearance_id": "appearance_slime" if t % 2 == 0 else "appearance_dragon", "creator_mode": RBMCreatorDraft.CREATOR_MODE_ADVANCED if t == 11 else "simple", "updated_unix_time": 100 + t})
	shelf.prepare(entries)
	shelf.arrange("new", "golem", "SIMPLE")
	assert_eq(shelf.cassettes.size(), 9, "3本ずつ3段まで")
	assert_eq(shelf.mine().boss_id, "golem", "今保存したボスが最後")
	assert_eq(shelf.cassettes[7].mode, "HARDCORE", "その前が、いちばん新しいほかのボス")
	assert_eq(shelf.cassettes.slice(0, 8).map(func(c): return c.boss_id), ["slime", "dragon", "slime", "dragon", "slime", "dragon", "slime", "dragon"])
	for c in shelf.cassettes:
		assert_true(c.visible)
		assert_true(Rect2(Vector2.ZERO, shelf.size).encloses(Rect2(c.position, c.custom_minimum_size)), "棚の中に収まる")
	# 上書き: 同じボスが2本にならない
	shelf.prepare(entries.slice(0, 4))
	shelf.arrange("s5", "dragon", "HARDCORE")
	assert_eq(shelf.cassettes.size(), 4)
	assert_eq(shelf.mine().mode, "HARDCORE")
	# 初めての1本
	shelf.prepare([])
	shelf.arrange("first", "wolf", "SIMPLE")
	assert_eq(shelf.cassettes.size(), 1)

## 保存・棚・音は、演出を出しても出さなくても同じ。
func test_saving_ends_the_same_with_and_without_the_motion() -> void:
	for motions in ["on", "off"]:
		RBMDeskFx.mode = motions
		_remove_recursive(TEST_DIR)
		var main := await _open_creator("HARDCORE")
		await _finish(main)
		_fill(main.draft, "しまうボス")
		main.press_save()
		await _frames(2)
		var view := main._save_view
		assert_true(view._cart.visible, "保存する前は大きなカセット")
		assert_false(view._shelf.visible)
		view._on_save_new_pressed()
		assert_eq(RBMLocalStageRepository.list().size(), 1, "%s: 保存は押した時に済んでいる" % motions)
		var fx := _fx_in(view)
		assert_eq(fx != null, motions == "on")
		if fx != null:
			fx._advance(0.05)
			await _click(view._test_battle_button.get_global_rect().get_center())
			assert_true(view._success_panel.is_visible_in_tree(), "動いている間のクリックは後ろに届かない")
			assert_true(await _wait_end(fx), "自分で終わる")
			await _frames(2)
		assert_true(view._success_panel.visible)
		assert_false(view._cart.visible)
		assert_true(view._shelf.visible)
		assert_eq(view._shelf.rise, 1.0)
		assert_true(view._shelf.mine().visible)
		assert_eq([view._shelf.mine().boss_id, view._shelf.mine().mode], ["dragon", "HARDCORE"])
		assert_eq(RBMDeskFx.AudioNode.for_owner(view).history.count("ui_save"), 1, "%s: 保存の音は1回" % motions)
		assert_almost_eq(view._success_title.modulate.a, 1.0, 0.001)
		for b: Control in [view._success_title, view._success_return_button, view._home_button, view._test_battle_button, view._edit_button, view._success_sub]:
			assert_false(b.offset_transform_enabled, "%s: %s が元の場所にある" % [motions, b.name])
		assert_eq(view.find_children("*", "RBMScreenShot", true, false).size(), 0)
		assert_null(view.get_node_or_null("LeavingSaveChoice"))
		# もう一度保存の画面を開くと、また大きなカセットから
		main.press_save()
		await _frames(2)
		assert_true(view._cart.visible)
		assert_false(view._shelf.visible)
		_view.queue_free()
		await _frames(2)

# ---------------------------------------------------------------------------
# 立体で回るカセットの絵
# ---------------------------------------------------------------------------

func test_every_turning_cassette_picture_has_all_its_frames() -> void:
	for anim in RBMCassetteTurn.ANIMS:
		var a: Dictionary = RBMCassetteTurn.ANIMS[anim]
		var need := Vector2i(int(a.cols) * (a.cell as Vector2i).x, int(ceilf(float(a.frames) / float(a.cols))) * (a.cell as Vector2i).y)
		for part in ["g", "k", "l", "s"]:
			var t := RBMCassetteTurn.sheet(anim, part)
			assert_not_null(t, "%s_%s" % [anim, part])
			assert_eq(Vector2i(t.get_size()), need, "%s_%s の大きさ" % [anim, part])
		for i in int(a.frames):
			assert_gt(float(RBMCassetteTurn.pose(anim, i).size), 0.0)

## 演出で使う音が、全部一覧（カタログ）にある。
func test_every_sound_of_the_motions_is_in_the_catalog() -> void:
	var catalog: Dictionary = RBMDeskFx.AudioNode.Catalog.FILES
	for key in RBMDeskFx.LEAD:
		assert_has(catalog, key)
	for key in catalog:
		if str(key).begins_with("desk_"):
			assert_true(ResourceLoader.exists(catalog[key]), "%s のファイル" % key)

## 「おまかせで1本」: 棚は流れている間だけ暗い。回り始めと止まる時は元の明るさ（広い範囲の明滅を目安の中に収める。2027-01-01）。
func test_the_spinning_shelf_is_dark_only_while_it_runs() -> void:
	assert_eq(RBMShelfSpinFx.darkness(RBMShelfSpinFx.START, 90.0), 0.0, "回り始め")
	assert_eq(RBMShelfSpinFx.darkness(60.0, 0.0), 0.0, "止まる時")
	assert_almost_eq(RBMShelfSpinFx.darkness(40.0, 90.0), RBMShelfSpinFx.DARK, 0.001, "速く流れている間")
	var before := 1.0
	for speed in [30.0, 16.0, 10.0, 5.0, 1.0]:
		var now := RBMShelfSpinFx.darkness(50.0, speed)
		assert_lte(now, before, "遅くなるほど明るい（速さ %.0f）" % speed)
		before = now
