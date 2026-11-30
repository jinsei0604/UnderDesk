extends Node
## 起動時の HAMAL のロゴ（RBMLogoIntro、2026-11-30）の実GPUの確認。
##   godot --path . res://tools/gpu_runner.tscn -- --tool=res://tools/verify_logo_intro_gpu.gd --output=<dir> [--size=1280x720]
## --size を付けると、その大きさの窓で測る（付けないと設定どおり。開発機では全画面のことが多い）
## - ゲームのルートを作り、ロゴを最後まで流す（実時間）。各コマの間隔を測る（再生中は画面の読み出し・保存・print をしない）
## - ロゴの絵を作る処理（render_frame）の CPU の時間を別に測る
## - ロゴが終わったらタイトルの部屋が動き出し、ロゴが消えていること
## 録画で見る時は --write-movie <file.avi> --fixed-fps 60 を足す（録画モードの滑らかさで重さを判断しない）。

func run_gpu_verification(tree: SceneTree, output_dir: String) -> int:
	if not DirAccess.dir_exists_absolute(output_dir):
		DirAccess.make_dir_recursive_absolute(output_dir)
	var failures := 0
	RBMLogoIntro.play_override = 1
	var root := RBMGameRoot.new()
	tree.root.add_child(root)
	var logo := root.find_child("LogoIntro", false, false) as RBMLogoIntro
	if logo == null:
		printerr("LOGO_FAIL ロゴが無い")
		return 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--size="):
			var wh := arg.substr("--size=".length()).split("x")
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
	var launcher: Node = root.find_child("TitleBootLauncher", true, false)
	var logo_duration := logo.duration
	var state := {"finished": false}
	logo.finished.connect(func(): state["finished"] = true)
	# 実時間でロゴの間のコマの間隔を測る
	var stamps := PackedInt64Array()
	var logo_t := PackedFloat64Array()
	while is_instance_valid(logo) and stamps.size() < 900:  # 録画モードは実時間より遅いので、時間ではなくコマ数で区切る
		await tree.process_frame
		stamps.append(Time.get_ticks_usec())
		logo_t.append(logo._last_t if is_instance_valid(logo) else -1.0)
	# 録画と台本の照合用に、各コマでロゴが使った時刻を書く（再生が終わってから）
	var times_file := FileAccess.open(output_dir.path_join("logo_t.json"), FileAccess.WRITE)
	if times_file != null:
		times_file.store_string(JSON.stringify(Array(logo_t)))
		times_file.close()
	var gaps := PackedFloat64Array()
	var slow: Array = []
	for i in range(2, stamps.size()):  # 最初の2コマは画面を作る時間を含むので除く
		var g := (stamps[i] - stamps[i - 1]) / 1000.0
		gaps.append(g)
		if g > 20.0:
			slow.append("%.1fms@t=%.2f%s" % [g, logo_t[i], "(finishing)" if logo_t[i] >= logo_duration - 0.001 else ""])
	var total := 0.0
	var worst := 0.0
	var over20 := 0
	var over33 := 0
	for g in gaps:
		total += g
		worst = maxf(worst, g)
		if g > 20.0: over20 += 1
		if g > 33.4: over33 += 1
	var size := tree.root.get_visible_rect().size
	var win := DisplayServer.window_get_size()
	print("LOGO_PERF window=%dx%d frames=%d avg_ms=%.2f avg_fps=%.1f worst_ms=%.2f over20=%d over33=%d" % [win.x, win.y, gaps.size(), total / maxf(1, gaps.size()), 1000.0 * gaps.size() / maxf(total, 0.001), worst, over20, over33])
	# ロゴの後: タイトルが動き出し、ロゴは消えている
	await tree.create_timer(0.5).timeout
	var running: bool = launcher.can_process() and float(launcher.get("_elapsed")) > 0.0
	print("LOGO_SLOW %s" % " ".join(slow))
	print("LOGO_FLOW finished=%s logo_gone=%s title_running=%s viewport=%s" % [state["finished"], not is_instance_valid(logo), running, size])
	if not state["finished"] or is_instance_valid(logo) or not running:
		failures += 1
	tree.root.get_texture().get_image().save_png(output_dir.path_join("after_logo_title.png"))
	# 絵を作る処理の CPU の時間（同じ処理を全体の時間に沿って 318 回）
	var bench := RBMLogoIntro.new()
	var worst_us := 0
	var sum_us := 0
	for i in 318:
		var t0 := Time.get_ticks_usec()
		bench.render_frame(i / 60.0)
		var us := Time.get_ticks_usec() - t0
		sum_us += us
		worst_us = maxi(worst_us, us)
	bench.free()
	print("LOGO_RENDER_CPU frames=318 avg_us=%d worst_us=%d" % [sum_us / 318, worst_us])
	RBMLogoIntro.play_override = -1
	root.queue_free()
	await tree.process_frame
	print("LOGO_VERIFY %s" % ("PASS" if failures == 0 else "FAIL"))
	return failures
