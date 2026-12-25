extends RefCounted
## 登場・勝利の演出の粒（rbm_encounter_fx.gd）のまとめ描き（2026-12-05 は煙の円、2026-12-25 に全部の粒）が、
## 1つずつエンジンの描き方（draw_circle・draw_colored_polygon・draw_line・draw_rect）で描いた時と同じ画素になるかを、実際の描画で確かめる。
## 粒は本番の退場と同じ呼び方（ぬいぐるみの綿の噴き出し 6か所×8粒＋光の粒、ヒーローの片膝の土煙、煙の柱、火花・霊気）を混ぜ、
## 種類の違う粒の描く順（重なり）も比べる。揺れで戦場がずれた時（奇数の画素）も確かめる。
## 起動: godot --path . res://tools/gpu_runner.tscn -- --tool=res://tools/verify_encounter_fx_batch_gpu.gd --output=<dir> [--1080]
## 違う画素があれば、両方の画像を保存する。
const FX = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_fx.gd")
const COTTON := Color(0.96, 0.95, 0.92)
const AGES := [0.0, 0.05, 0.2, 0.45, 0.8]
const SHAKES := [Vector2.ZERO, Vector2(3, 0), Vector2(-4, 2)]
var _gpu_verification_completed := false
var report: Dictionary = {"cases": [], "errors": []}

func run_gpu_verification(tree: SceneTree, directory: String) -> int:
	DirAccess.make_dir_recursive_absolute(directory)
	tree.root.mode = Window.MODE_WINDOWED
	tree.root.size = Vector2i(1280, 720)
	if "--1080" in OS.get_cmdline_user_args():
		tree.root.mode = Window.MODE_FULLSCREEN
		tree.root.size = Vector2i(1920, 1080)
	tree.root.content_scale_size = Vector2i(1280, 720)
	for i in range(4):
		await tree.process_frame
	report.window = [tree.root.size.x, tree.root.size.y]
	var stage := Node2D.new()
	tree.root.add_child(stage)
	# 半透明の重なりが分かるよう、色の違う背景の上に描く
	var bg := ColorRect.new()
	bg.size = Vector2(1400, 800)
	bg.position = Vector2(-60, -40)
	bg.color = Color(0.16, 0.18, 0.24)
	stage.add_child(bg)
	for i in range(6):
		var band := ColorRect.new()
		band.size = Vector2(220, 800)
		band.position = Vector2(-60 + 240 * i, -40)
		band.color = Color.from_hsv(float(i) / 6.0, 0.45, 0.55)
		stage.add_child(band)
	var fx: Node2D = FX.new()
	stage.add_child(fx)
	# ぬいぐるみの覚醒後の退場の綿の噴き出し（rbm_survival_plush_awakened.gd の "burst" と同じ）
	var h := Vector2(900, 560)
	for k in range(6):
		fx.puff(h + Vector2(-60 + 24 * k, -40 - 100.0 * fposmod(sin(float(k) * 127.1 + 4.0 * 311.7 + 17.3) * 43758.5453, 1.0)), 8, 60, Color(COTTON, 0.95), 0.6, 0.5, 1.2)
	fx.motes(Rect2(h.x - 110, h.y - 200, 220, 160), 24, Color(COTTON, 0.9), Vector2(0, 26), 2.8)
	# ヒーローの覚醒後の退場の片膝の土煙と火花（rbm_survival_hero_boss_awakened.gd の "kneel"）
	fx.puff(Vector2(330, 600), 10, 70, Color(0.5, 0.48, 0.5, 0.7), 0.8, 0.4, 1.1)
	fx.sparks(Vector2(380, 520), 8, Color(1.0, 0.9, 0.8), Color(1.0, 0.5, 0.3), -PI / 2, PI * 1.4, 0.45)
	fx.puff(Vector2(430, 600), 10, 70, Color(0.5, 0.48, 0.5, 0.7), 0.8, 0.4, 1.1)
	# 煙の柱・霊気・不透明の土煙
	fx.smoke(Vector2(620, 620), 8, Color(0.3, 0.3, 0.34, 0.85))
	fx.wisps(Vector2(700, 540), 6, Color(0.8, 0.8, 0.82, 0.4), 10.0, 40.0, 0.9)
	fx.puff(Vector2(160, 640), 12, 90, Color(0.62, 0.5, 0.36, 1.0), 1.0, 1.0, 1.4)
	# 残りの粒と形: 岩・落ちる小石・火の粉・しずく・墨・きらめき・地割れ・衝撃の輪・命中の光・放射の線・速さの線（2026-12-25）
	fx.rocks(Vector2(240, 560), 14, Color(0.45, 0.42, 0.40), 1.0, 1.4)
	fx.fall(Rect2(420, 200, 300, 60), 16, Color(0.5, 0.47, 0.44))
	fx.embers(Vector2(520, 500), 14, Color(1.0, 0.7, 0.4), 40.0, 60.0, 1.2)
	fx.drops(Vector2(780, 560), 16, Color(0.35, 0.75, 0.5, 0.95))
	fx.ink(Vector2(820, 420), 12, -1.0, Color(0.05, 0.05, 0.08, 0.9))
	fx.stars(Vector2(1040, 380), 8, Color(1.0, 0.95, 0.7))
	fx.crack(Vector2(900, 640), 220.0, Color(0.06, 0.05, 0.08, 0.9))
	fx.shock(Vector2(560, 600), 30.0, 260.0, 1.0, Color(1.0, 0.85, 0.6, 0.8), 14.0, 0.3)
	fx.flash(Vector2(700, 380), 50.0, 1.0, Color(1.0, 0.9, 0.7, 0.9))
	fx.ray_burst(Vector2(700, 380), 14, 180.0, 1.0, Color(1.0, 0.95, 0.85, 0.85))
	fx.speed_lines(Rect2(200, 120, 700, 200), 14, Vector2(-1, 0.2), Color(1, 1, 1, 0.7), 1.0)
	var total := 0
	var worst := 0
	var t := 0.0
	for age in AGES:
		while t < float(age) - 0.0001:
			fx.advance(1.0 / 60.0)
			t += 1.0 / 60.0
		for shake in SHAKES:
			stage.position = shake
			FX.batch_shapes = false
			fx.queue_redraw()
			var a := await _grab(tree)
			FX.batch_shapes = true
			fx.queue_redraw()
			var b := await _grab(tree)
			var d := _diff(a, b)
			total += int(d.pixels)
			worst = maxi(worst, int(d.max))
			report.cases.append({"age": age, "shake": [shake.x, shake.y], "parts": fx.parts.size(), "differing_pixels": d.pixels, "max_channel_diff": d.max})
			print("FX_BATCH age=", age, " shake=", shake, " parts=", fx.parts.size(), " diff_pixels=", d.pixels, " max=", d.max)
			if int(d.pixels) > 0:
				a.save_png(directory.path_join("fx_%.2f_%d_%d_single.png" % [age, shake.x, shake.y]))
				b.save_png(directory.path_join("fx_%.2f_%d_%d_batch.png" % [age, shake.x, shake.y]))
	FX.batch_shapes = true
	if fx.parts.is_empty():
		report.errors.append("no particles were drawn")
	report.total_differing_pixels = total
	report.worst_channel_diff = worst
	report.passed = report.errors.is_empty() and total == 0
	FileAccess.open(directory.path_join("encounter-fx-batch-report.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	stage.queue_free()
	_gpu_verification_completed = true
	print("FX_BATCH_DONE ", report.passed, " total_diff_pixels=", total, " worst=", worst, " window=", report.window)
	return 0 if report.passed else 1

func _grab(tree: SceneTree) -> Image:
	for i in range(2):
		await tree.process_frame
	await RenderingServer.frame_post_draw
	return tree.root.get_texture().get_image()

func _diff(a: Image, b: Image) -> Dictionary:
	var da := a.get_data()
	var db := b.get_data()
	var pixels := 0
	var worst := 0
	var stride := 4 if a.get_format() == Image.FORMAT_RGBA8 else 3
	for i in range(0, mini(da.size(), db.size()), stride):
		var d := 0
		for k in range(3):
			d = maxi(d, absi(int(da[i + k]) - int(db[i + k])))
		if d > 0:
			pixels += 1
			worst = maxi(worst, d)
	return {"pixels": pixels, "max": worst}
