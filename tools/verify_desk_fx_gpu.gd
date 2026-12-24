extends "res://tools/verify_menu_screens_gpu.gd"
## 押した時の短い演出（2026-12-24 ユーザーが動画で承認した「挑戦」「ボス作成」の切り替えと、ほかの10か所。RBMDeskFx）の実画面の確認。
## 本物の RBMGameRoot を本物のクリックで動かし、1か所ごとに次を確かめる:
## - 押すと、その演出が出て、決まった長さのうちに自分で終わる
## - 終わった後に、演出の部品・前の画面の写し・ずらした部品・薄くした部品が残らない
## - 演出の後に、その画面の次の操作ができる（次の場面へ進めることで確かめる）
## - 実時間のコマの重さ（押してから演出が終わるまでの、いちばん長いコマと 20ms 超・33ms 超の数）。同じ起動の中で2周して、初めてと2回目を分ける
## --shots=1 を付けると、演出の途中の絵を1枚ずつ残す（読み出しで止まるので、重さを見る時は付けない）。
## 保存先は出力フォルダの中だけ。オンラインは偽物・Steam は使わない。
## 起動: Godot --path . res://tools/gpu_runner.tscn -- --tool=res://tools/verify_desk_fx_gpu.gd --output=<dir> [--size=1920x1080] [--locale=en] [--shots=1] [--mc-demo]

## 演出の途中の絵を撮るコマ（押してから）
const SHOT_AT := {"challenge": 60, "create": 34, "pick_up": 16, "flip": 24, "random": 50, "mode": 30, "seal": 14, "chip": 26, "stamp": 28, "shelve": 22, "window": 6, "record": 24, "quit": 12}

## 一覧が届くまで待たせる偽物（本当の通信は、すぐには届かない）
class LateApi:
	extends RBMFakeBossApiAdapter
	var base: RBMFakeBossApiAdapter
	var delay := 0
	func list_popular_bosses(limit: int = 20, mode: String = "") -> Dictionary:
		for i in range(delay):
			await Engine.get_main_loop().process_frame
		return base.list_popular_bosses(limit, mode)

var _metrics := {}
var _round := 1

func run_gpu_verification(scene_tree: SceneTree, directory: String) -> int:
	tree = scene_tree
	out = directory
	DirAccess.make_dir_recursive_absolute(out)
	locale = _arg("locale", "ja")
	TranslationServer.set_locale(locale)
	var size := _arg("size", "1280x720").split("x")
	tree.root.size = Vector2i(int(size[0]), int(size[1]))
	RBMDeskFx.mode = "on"
	var stages := out.path_join("sample_stages")
	_reset_dir(stages)
	_save_samples(stages, SAMPLES)
	# 体験版は保存できる数に上限がある。2周で2体保存するので、その分を空けておく
	if RBMEdition.is_demo():
		var saved := RBMLocalStageRepository.list()
		while saved.size() > RBMEdition.DEMO_MAX_LOCAL_SAVES - 2:
			RBMLocalStageRepository.delete(str((saved.pop_back() as Dictionary).get("stage_id", "")))
	await _boot_game()
	var quits := [0]
	game.quit_action = func(): quits[0] += 1
	var start := game.find_child("StartButton", true, false) as Button
	if start != null and start.is_visible_in_tree():
		await _click(_center(start))
	await _until(func(): return not _shown_in(game, "TitleBootLauncher"), 12.0)
	await _pause(0.6)
	# 体験版（--mc-demo）の歓迎の画面は隠すだけ（見たことは保存しない）
	var welcome = game.get("_demo_welcome")
	if is_instance_valid(welcome):
		(welcome as Control).visible = false
	for i in 2:
		_round = i + 1
		await _challenge_side()
		await _creator_side()
		await _windows()
	_round = 3
	await _slow_connection()
	# 終了: 画面が消えてから、終了の処理が1回だけ呼ばれる
	await _click(_center(_find(game, "QuitGameButton")))
	await _pause(0.4)
	await _motion_of("quit", RBMPowerOffFx, _center(_find(game._quit_dialog, "DialogOkButton")))
	_check(quits[0] == 1, "終了の処理は1回だけ呼ばれる（%d）" % quits[0])
	game.queue_free()
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	RBMDeskFx.mode = ""
	evidence["metrics"] = _metrics
	var f := FileAccess.open(out.path_join("desk-fx-report-%s-%s.json" % [locale, _arg("size", "1280x720")]), FileAccess.WRITE)
	f.store_string(JSON.stringify(evidence, "\t"))
	f.close()
	for key in _metrics:
		print("METRIC ", key, " ", _metrics[key])
	print("DESK_FX_DONE locale=%s checks=%d errors=%d %s" % [locale, evidence.checks.size(), evidence.errors.size(), evidence.errors])
	_gpu_verification_completed = true
	return 0 if evidence.errors.is_empty() else 1

# --- 挑戦: 棚が届く → 手に取る → SIMPLE⇔HARDCORE → おまかせ → ホーム -----------------------------
func _challenge_side() -> void:
	await _motion_of("challenge", RBMWorldArrivalFx, _center(_find(game, "ChallengeHomeMonitor")))
	var list: RBMOnlineBossListView = game.challenge_entry._online_list_view
	_check(list.is_visible_in_tree() and not _shelf_ids(list).is_empty(), "棚にカセットが並ぶ")
	await _motion_of("pick_up", RBMPickUpFx, _center(_find(list, "OnlineBossRow_" + _shelf_ids(list)[1])))
	_check(_shown_in(list, "DetailBackButton"), "はこのうらが開く")
	await _click(_center(_find(list, "DetailBackButton")))
	await _pause(0.3)
	if _shown_in(list, "OnlineListModeHardcore"):
		await _motion_of("flip", RBMShelfFlipFx, _center(_find(list, "OnlineListModeHardcore")))
		_check(list.current_mode() == RBMCreatorDraft.CREATOR_MODE_ADVANCED, "HARDCORE の棚になる")
		await _motion_of("flip", RBMShelfFlipFx, _center(_find(list, "OnlineListModeSimple")))
	menu_fake_api.configure_random_response({"ok": true, "bosses": [_online_rows()[0]]})
	await _motion_of("random", RBMShelfSpinFx, _center(_find(list, "OnlineListRandomButton")))
	_check(_shown_in(list, "DetailBackButton"), "おまかせの1本が開く")
	await _click(_center(_find(list, "DetailBackButton")))
	await _pause(0.3)
	await _click(_center(_find(list, "OnlineListBackButton")))
	await _until(func(): return _shown_in(game, "ChallengeHomeMonitor"), 4.0)
	await _pause(0.4)

# --- 一覧がなかなか届かない時: 夜空と地球のまま待つ → 「読み込み中...」と一緒に棚の曲が始まる → 届いたら続き ------
func _slow_connection() -> void:
	var list: RBMOnlineBossListView = game.challenge_entry._online_list_view
	var late := LateApi.new()
	late.base = menu_fake_api
	late.delay = 170
	game.add_child(late)
	list.set_api_adapter_for_testing(late)
	list._list_cache.clear()
	var seen := {}
	var look := func(name: String) -> void:
		await RenderingServer.frame_post_draw
		var im := tree.root.get_texture().get_image()
		im.save_png(out.path_join("wait_%s_%s.png" % [name, locale]))
		# 左上（棚の画面なら「SIMPLE」の看板がある所）は夜空の色のはず
		seen[name] = im.get_pixelv(Vector2i(Vector2(120, 130) * (im.get_size().y / 720.0)))
	var run := func() -> void:
		await _frames(40)
		await look.call("early")
		seen["early_song"] = game._menu_bgm.current_track() if game._menu_bgm.player.playing else ""
		await _frames(95)
		await look.call("late")
		seen["late_song"] = game._menu_bgm.current_track() if game._menu_bgm.player.playing else ""
	run.call()
	await _motion_of("challenge_slow", RBMWorldArrivalFx, _center(_find(game, "ChallengeHomeMonitor")))
	for name in ["early", "late"]:
		var c: Color = seen.get(name, Color.WHITE)
		_check(c.get_luminance() < 0.12 and c.b > c.r, "待っている間は夜空（%s: %s）" % [name, c.to_html(false)])
	_check(seen.get("early_song", "?") == "", "少しの待ちの間は曲が無い（%s）" % seen.get("early_song", "?"))
	_check(seen.get("late_song", "?") == "challenge", "長く待つ時は棚の曲が始まる（%s）" % seen.get("late_song", "?"))
	_check(not _shelf_ids(list).is_empty(), "届いた後に棚にカセットが並ぶ")
	list.set_api_adapter_for_testing(menu_fake_api)
	await _click(_center(_find(list, "OnlineListBackButton")))
	await _until(func(): return _shown_in(game, "ChallengeHomeMonitor"), 4.0)
	await _pause(0.4)

# --- ボス作成: 作業台 → モード → シール → 行動 → はんこ → 保存 → ホーム ------------------------------
func _creator_side() -> void:
	await _motion_of("create", RBMWorkbenchFx, _center(_find(game, "CreatorHomeMonitor")))
	var entry: RBMCreatorEntry = game.creator_entry
	await _click(_center(_find(entry, "NewBossButton")))
	await _pause(0.4)
	await _motion_of("mode", RBMModeChosenFx, _center(_find(entry, "ChooseSimpleModeButton")))
	var main: RBMCreatorMain = entry.main
	_check(main.is_visible_in_tree() and main.current_step == 1, "最初の工程が開く")
	await _motion_of("seal", RBMSealPasteFx, _center(_find(main, "AppearanceSeal_appearance_dragon")))
	_check(main.draft.appearance_id == "appearance_dragon", "選んだ外見になる")
	main.draft.boss_name = "検証の竜王%d" % _round  # 同じ名前があると、保存の前に確認の窓が出る
	for c in ["hero", "butler", "healer", "samurai"]:
		main.draft.add_party_character(c)
	main.go_to_step(3)
	await _pause(0.4)
	await _click(_center(_find(main, "AddNormalActionButton")))
	await _pause(0.4)
	if _shown_in(main, "AddChoiceCreateNewButton"):
		await _click(_center(_find(main, "AddChoiceCreateNewButton")))
		await _pause(0.4)
	var field := main.find_child("ActionNameEdit", true, false) as LineEdit
	field.text = "かみつき"
	field.text_changed.emit("かみつき")
	await _pause(0.3)
	await _motion_of("chip", RBMChipInsertFx, _center(_find(main, "ActionConfirmButton")))
	_check(main.draft.skills.size() == 1, "行動が1つ増える")
	main.go_to_step(main.summary_step())
	await _pause(0.4)
	# 本物の戦いは長いので、勝った所だけ作る（画面の流れは本物と同じ）
	await _click(_center(_find(main, "ClearCheckButton")))
	await _pause(0.5)
	main.draft.record_clear_check_success()
	await _motion_of("stamp", RBMClearStampFx, Vector2.ZERO, func(): main._clear_check_view.return_to_creator_requested.emit())
	_check(_shown_in(main, "ClearStampMark"), "作者クリアの跡が残る")
	await _click(_center(_find(main, "SaveButton")))
	await _pause(0.5)
	var before := RBMLocalStageRepository.list().size()
	await _motion_of("shelve", RBMShelveFx, _center(_find(main._save_view, "SaveNewButton")))
	_check(RBMLocalStageRepository.list().size() == before + 1, "保存されている")
	_check(main._save_view._shelf.is_visible_in_tree() and main._save_view._shelf.mine().visible, "棚に今保存した1本がある")
	await _click(_center(main._save_view._home_button))
	await _until(func(): return _shown_in(game, "CreatorHomeMonitor"), 4.0)
	await _pause(0.4)

# --- ホームの右の列の窓と、曲のレコード ----------------------------------------------------------
func _windows() -> void:
	await _motion_of("window", RBMWindowOpenFx, _center(_find(game, "MusicRoomButton")))
	var room: RBMMusicRoom = game.get("_music_room")
	_check(room.visible, "BGM のページが開く")
	await _measure("record", _center(room._rows[1]), func(): return room.player.playing, 2.0)
	_check(room.player.playing, "針が下りて曲が始まる")
	await _click(_center(_find(room, "MusicRoomBackButton")))
	await _pause(0.4)

# --- 測る ---------------------------------------------------------------------------------------
## at を押して（press があればそれを呼んで）、type の演出が終わるまで待つ。
func _motion_of(key: String, type: Script, at: Vector2, press := Callable()) -> void:
	var seen := [false]
	var find := func() -> bool: return tree.get_nodes_in_group(RBMDeskFx.GROUP).any(func(n: RBMDeskFx) -> bool: return is_instance_of(n, type) and n.is_playing())
	var playing := func() -> bool: return tree.get_nodes_in_group(RBMDeskFx.GROUP).any(func(n: RBMDeskFx) -> bool: return n.is_playing())
	await _measure(key, at, func() -> bool:
		seen[0] = seen[0] or find.call()
		return seen[0] and not playing.call(), 6.0, press)
	_check(seen[0], "%d周目 %s: 演出が出る" % [_round, key])
	_check(not playing.call(), "%d周目 %s: 自分で終わる" % [_round, key])
	await _frames(3)
	_check(tree.get_nodes_in_group(RBMDeskFx.GROUP).is_empty(), "%d周目 %s: 演出の部品が残らない" % [_round, key])
	_check(game.find_children("*", "RBMScreenShot", true, false).is_empty(), "%d周目 %s: 前の画面の写しが残らない" % [_round, key])
	# 棚のカセットは、矢印が載っている間は自分で少し浮く（RBMOnlineBossCard）ので数えない
	var moved := game.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.offset_transform_enabled and c.is_visible_in_tree() and not c is RBMOnlineBossCard)
	_check(moved.is_empty(), "%d周目 %s: ずらした部品が残らない %s" % [_round, key, moved.map(func(c): return c.name)])

func _measure(key: String, at: Vector2, over: Callable, limit: float, press := Callable()) -> void:
	if press.is_valid():
		press.call()
	else:
		_motion(at)
		await _frames(2)
		_button(at, true)
		await _frames(3)
		_button(at, false)
	var worst := 0.0
	var over20 := 0
	var over33 := 0
	var frames := 0
	var from := Time.get_ticks_usec()
	var last := from
	var shot_at := int(SHOT_AT.get(key, 20)) if _arg("shots", "0") == "1" and _round == 1 else -1
	while (Time.get_ticks_usec() - from) / 1e6 < limit:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		frames += 1
		worst = maxf(worst, ms)
		over20 += int(ms > 20.0)
		over33 += int(ms > 33.4)
		if frames == shot_at:
			await RenderingServer.frame_post_draw
			tree.root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [key, locale]))
		if over.call():
			break
	var name := "%s_%d" % [key, _round]
	if _metrics.has(name):
		name += "_back"
	_metrics[name] = {"frames": frames, "sec": snappedf((last - from) / 1e6, 0.01), "worst_ms": snappedf(worst, 0.1), "over20": over20, "over33": over33}

func _button(at: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = at
	ev.global_position = at
	tree.root.push_input(ev, true)

func _shown_in(root: Node, node_name: String) -> bool:
	var c := root.find_child(node_name, true, false) as CanvasItem
	return c != null and c.is_visible_in_tree()

func _until(cond: Callable, limit: float) -> void:
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < int(limit * 1000.0) and not cond.call():
		await tree.process_frame

func _pause(sec: float) -> void:
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < int(sec * 1000.0):
		await tree.process_frame
