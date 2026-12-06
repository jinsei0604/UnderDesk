extends RefCounted
## 戦闘背景の小さな動き（RBMBattleBackgroundAnim、2026-12-05 採用）の実GPUの確認。本物の挑戦の戦闘画面（HUD・味方・ボス）で行う。
## 戦闘の状態・乱数には触れない（戦闘を始めて、操作を待つ間の画面を見るだけ）。
##
## 録画（音なし、ボスごとの mp4 と全員をつないだ 00_all_bosses.mp4）:
##   godot --path . --fixed-fps 30 --audio-driver Dummy res://tools/gpu_runner.tscn -- \
##     --tool=res://tools/verify_battle_background_anim_gpu.gd --output=<dir> [--bosses=ghost,slime] [--seconds=8] [--ffmpeg=<ffmpeg.exe>]
##   ffmpeg が無い時はコマの PNG を残す。
## 計測（実時間。--fixed-fps を付けない）:
##   ... --mode=measure [--size=1920x1080]
##   ボスごとに、戦闘を開いた直後の30コマの最悪、動きを外した素の背景の180コマ、動きを付け直した180コマ（コマの間隔・GPU・CPU）。
##   ... --mode=opening: 戦闘の画面を開くコマの重さを、動きなし（RBMBattleBackgroundAnim.enabled = false）→ 動きあり の順に比べる。
## 確かめること: 3つの戦闘画面の共通部品（rbm_fullscreen_battle_ui.gd）がボスの動きを付けている・戦闘の状態が変わらない・
## 1280×720 と 1920×1080 で 60fps を保つ（20ms 超・33ms 超のコマ）。
const Anim := preload("res://src/bossmaker/visuals/battle_background/rbm_battle_background_anim.gd")
const Specs := preload("res://src/bossmaker/visuals/battle_background/rbm_battle_background_anim_specs.gd")
const DEFAULT_FFMPEG := "C:/src/mc-trailer/2026-10-22/remotion/node_modules/@remotion/compositor-win32-x64-msvc/ffmpeg.exe"

var _gpu_verification_completed := false
var tree: SceneTree
var output := ""
var ffmpeg := DEFAULT_FFMPEG

func run_gpu_verification(scene_tree: SceneTree, directory: String) -> int:
	tree = scene_tree
	output = directory
	DirAccess.make_dir_recursive_absolute(output)
	var bosses: Array = Specs.BOSSES.duplicate()
	var seconds := 8.0
	var mode := "video"
	var size := Vector2i(1280, 720)
	for arg in OS.get_cmdline_user_args():
		var a := str(arg)
		if a.begins_with("--bosses="): bosses = Array(a.trim_prefix("--bosses=").split(",", false))
		elif a.begins_with("--seconds="): seconds = float(a.trim_prefix("--seconds="))
		elif a.begins_with("--mode="): mode = a.trim_prefix("--mode=")
		elif a.begins_with("--ffmpeg="): ffmpeg = a.trim_prefix("--ffmpeg=")
		elif a.begins_with("--size="):
			var p := a.trim_prefix("--size=").split("x")
			size = Vector2i(int(p[0]), int(p[1]))
	if DisplayServer.get_name() == "headless":
		push_error("GPU verification refuses --headless")
		return 2
	tree.root.size = size
	tree.root.content_scale_size = Vector2i(1280, 720)
	tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var results: Array = []
	for boss in bosses:
		if mode == "measure":
			results.append(await measure(str(boss)))
		elif mode == "opening":
			results.append(await opening(str(boss)))
		else:
			results.append(await record(str(boss), seconds))
	if mode == "video" and bosses.size() > 1:
		results.append(_concat(results))
	var report := {"mode": mode, "size": "%dx%d" % [size.x, size.y], "adapter": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "results": results}
	FileAccess.open(output.path_join("%s.json" % mode), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	_gpu_verification_completed = true
	return 0 if results.all(func(r): return r.ok) else 1

## 本物の挑戦の戦闘画面を開く（味方4人・ボス1体、操作を待つ所まで）。
func open(boss: String) -> Control:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = "Background"
	draft.appearance_id = "appearance_" + boss
	draft.hp = 3000
	draft.atk = 40
	draft.spd = 1
	for id in ["hero", "butler", "healer", "samurai"]:
		draft.add_party_character(id)
	var skill := draft.add_skill({"name": "Preview", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[skill] = 100.0
	var view := RBMChallengeBattleView.new()
	tree.root.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.set_boss_appearance(draft.appearance_id)
	view.start_battle(draft.to_definition(), RBMBattleUiKit.ALL_VISIBLE, draft.appearance_id)
	return view

func _anim(view: Control) -> RBMBattleBackgroundAnim:
	return Anim.current(view._world_battle.background)

func record(boss: String, seconds: float) -> Dictionary:
	var view := open(boss)
	for i in 20:
		await tree.process_frame
	var before: Dictionary = view.session.battle.snapshot().duplicate(true)
	var anim := _anim(view)
	var folder := output.path_join(boss)
	DirAccess.make_dir_recursive_absolute(folder)
	var count := int(seconds * 30.0)
	for i in count:
		await tree.process_frame
		await RenderingServer.frame_post_draw
		tree.root.get_texture().get_image().save_png(folder.path_join("%04d.png" % i))
	var unchanged: bool = view.session.battle.snapshot() == before
	# 画面を閉じる前に、付いていた動きを調べる
	var attached := is_instance_valid(anim) and Anim.current(view._world_battle.background) == anim
	var anim_boss := anim.boss if attached else ""
	var t_end := anim.t if attached else -1.0
	view.queue_free()
	await tree.process_frame
	var mp4 := output.path_join("%02d_%s.mp4" % [Specs.BOSSES.find(boss) + 1, boss])
	var code := -1
	if FileAccess.file_exists(ffmpeg):
		code = OS.execute(ffmpeg, ["-y", "-loglevel", "error", "-framerate", "30", "-i", folder.path_join("%04d.png"), "-an", "-c:v", "libx264", "-preset", "slow", "-crf", "14", "-pix_fmt", "yuv420p", "-movflags", "+faststart", mp4], [], true)
		if code == 0:
			for f in DirAccess.get_files_at(folder):
				DirAccess.remove_absolute(folder.path_join(f))
			DirAccess.remove_absolute(folder)
	var r := {"boss": boss, "frames": count, "mp4": mp4 if code == 0 else "", "ffmpeg": code, "anim": attached,
		"anim_boss": anim_boss, "anim_seconds": snappedf(t_end, 0.01), "battle_unchanged": unchanged,
		"ok": attached and anim_boss == boss and unchanged}
	print("BGANIM_VERIFY ", r)
	return r

func _concat(results: Array) -> Dictionary:
	var parts: Array = results.filter(func(r): return str(r.get("mp4", "")) != "")
	if parts.is_empty() or not FileAccess.file_exists(ffmpeg):
		return {"concat": "", "ok": true}
	var list := output.path_join("concat.txt")
	var f := FileAccess.open(list, FileAccess.WRITE)
	for r in parts:
		f.store_line("file '%s'" % str(r.mp4).replace("\\", "/"))
	f.close()
	var all := output.path_join("00_all_bosses.mp4")
	var code := OS.execute(ffmpeg, ["-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", list, "-c", "copy", all], [], true)
	DirAccess.remove_absolute(list)
	return {"concat": all, "ffmpeg": code, "ok": code == 0}

## 実時間の計測: 開いた直後30コマ（動きあり＝本番どおり）→ 動きを外した180コマ → 動きを付け直した180コマ。
func measure(boss: String) -> Dictionary:
	var rid := tree.root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var view := open(boss)
	var opening := await _sample(rid, 30)
	for i in 30:
		await tree.process_frame
	var before: Dictionary = view.session.battle.snapshot().duplicate(true)
	var bg: TextureRect = view._world_battle.background
	var attached := is_instance_valid(_anim(view))
	Anim.detach(bg)
	for i in 30:
		await tree.process_frame
	var plain := await _sample(rid, 180)
	Anim.refresh(bg, boss, view._world_battle.current_background_path)
	for i in 30:
		await tree.process_frame
	var anim := await _sample(rid, 180)
	var unchanged: bool = view.session.battle.snapshot() == before
	view.queue_free()
	await tree.process_frame
	var r := {"boss": boss, "size": "%dx%d" % [tree.root.size.x, tree.root.size.y], "opening": opening, "plain": plain, "anim": anim,
		"gpu_added_ms": snappedf(float(anim.gpu_avg) - float(plain.gpu_avg), 0.001), "cpu_added_ms": snappedf(float(anim.cpu_avg) - float(plain.cpu_avg), 0.001),
		"attached": attached, "battle_unchanged": unchanged, "ok": attached and unchanged and int(anim.over33) == 0}
	print("BGANIM_MEASURE ", r)
	return r

## 戦闘の画面を開くコマ: 動きなし → 動きあり（同じボス、同じ起動の中）。
func opening(boss: String) -> Dictionary:
	var rid := tree.root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var out := {"boss": boss}
	for on in [false, true]:
		Anim.enabled = on
		var view := open(boss)
		var s := await _sample(rid, 30)
		out["anim" if on else "plain"] = {"open_max": s.frame_max, "over33": s.over33, "attached": is_instance_valid(_anim(view))}
		view.queue_free()
		for i in 30:
			await tree.process_frame
	Anim.enabled = true
	out["added_ms"] = snappedf(float(out.anim.open_max) - float(out.plain.open_max), 0.001)
	out["ok"] = bool(out.anim.attached) and not bool(out.plain.attached)
	print("BGANIM_OPENING ", out)
	return out

func _sample(rid: RID, n: int) -> Dictionary:
	var gpu := PackedFloat64Array()
	var cpu := PackedFloat64Array()
	var dt := PackedFloat64Array()
	var last := Time.get_ticks_usec()
	for i in n:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		dt.append(float(now - last) / 1000.0)
		last = now
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
	return {"frame_avg": _avg(dt), "frame_max": _max(dt), "over20": _over(dt, 20.0), "over33": _over(dt, 33.3), "gpu_avg": _avg(gpu), "gpu_max": _max(gpu), "cpu_avg": _avg(cpu), "cpu_max": _max(cpu)}

static func _avg(a: PackedFloat64Array) -> float:
	var s := 0.0
	for v in a: s += v
	return snappedf(s / maxf(1.0, a.size()), 0.001)

static func _max(a: PackedFloat64Array) -> float:
	var m := 0.0
	for v in a: m = maxf(m, v)
	return snappedf(m, 0.001)

static func _over(a: PackedFloat64Array, lim: float) -> int:
	var n := 0
	for v in a:
		if v > lim: n += 1
	return n
