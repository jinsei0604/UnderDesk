extends RefCounted
## アカウントページ（2026-12-03、rbm_account_page.gd）の実画面の確認。本物の RBMGameRoot を起動し、ホームの「アカウント」から
## カード → 倒したボス → カード → 作ったボス と本物のクリックでたどって撮る（日本語・英語）。
## 保存先は出力フォルダの中の一時フォルダだけ（見本の討伐記録・回数・保存したボスを入れる）。通信・Steam には触れない。
## 起動: Godot --path . res://tools/gpu_runner.tscn -- --tool=res://tools/verify_account_page_gpu.gd --output=<dir>

var _gpu_verification_completed := false
var tree: SceneTree
var out := ""
var checks: Array = []

const SAMPLE := [
	["b1", "紅蓮の竜王", "appearance_dragon", "takumi", "advanced", true],
	["b2", "零式・修羅", "appearance_musha", "Kei", "advanced", false],
	["b3", "ぷるぷる大王", "appearance_slime", "mochi", "simple", false],
	["b4", "霧の夜会", "appearance_gentleman", "noir", "advanced", true],
	["b5", "", "", "", "simple", false],
]

func _check(name: String, ok: bool, detail: Variant = "") -> void:
	checks.append({"name": name, "ok": ok, "detail": str(detail)})
	print("CHECK ", "OK  " if ok else "FAIL", " ", name, " ", detail)

func _frames(n: int) -> void:
	for i in range(n):
		await tree.process_frame

func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await tree.process_frame
		t += tree.root.get_process_delta_time()

func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(out.path_join(tag + ".png"))

func _click(c: Control) -> void:
	var at := c.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	tree.root.push_input(move)
	await _frames(1)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		tree.root.push_input(e)
		await _frames(1)
	await _frames(4)

func run_gpu_verification(scene_tree: SceneTree, directory: String) -> int:
	tree = scene_tree
	out = directory
	DirAccess.make_dir_recursive_absolute(out)
	tree.root.size = Vector2i(1280, 720)
	tree.root.content_scale_size = Vector2i(1280, 720)
	tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	for locale in ["ja", "en"]:
		await _run(locale)
	var bad := checks.filter(func(c): return not c.ok).size()
	FileAccess.open(out.path_join("account-report.json"), FileAccess.WRITE).store_string(JSON.stringify({"checks": checks, "failed": bad}, "  "))
	print("ACCOUNT_GPU_DONE checks=%d failed=%d" % [checks.size(), bad])
	_gpu_verification_completed = true
	return 0 if bad == 0 else 1

func _run(locale: String) -> void:
	var stages := out.path_join(locale).path_join("stages")
	DirAccess.make_dir_recursive_absolute(stages)
	RBMLocalStageRepository.set_stages_dir_for_testing(stages)
	# 見本: 保存したボス3体（1体は公開中）
	for i in range(3):
		var d := RBMCreatorDraft.new()
		d.boss_name = ["試練の竜", "ぷるぷる道場", "時計塔の番人"][i]
		d.appearance_id = ["appearance_dragon", "appearance_slime", "appearance_clock"][i]
		d.set_creator_mode(RBMCreatorDraft.CREATOR_MODE_ADVANCED if i != 1 else RBMCreatorDraft.CREATOR_MODE_SIMPLE)
		d.author_name = "check"
		d.add_skill({"name": "強襲", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
		if i == 0:
			d.record_clear_check_success()
			d.set_online_boss_id("00000000-0000-4000-8000-00000000000%d" % i)
			d.set_online_published(true)
		RBMLocalStageRepository.save_new(d)
	var game: Node = RBMGameRoot.new()
	tree.root.add_child(game)
	await _frames(12)
	TranslationServer.set_locale(locale)
	await _frames(6)
	var book := RBMDefeatRecord.new("local")
	book.load_records()
	for i in range(SAMPLE.size()):
		var s: Array = SAMPLE[i]
		var info := {} if str(s[1]).is_empty() else {"name": s[1], "appearance": s[2], "author": s[3]}
		book.record_clear(s[0], s[4], 0.1, 1764900000 + i * 86400, s[5], info)
	var stats := RBMAccountStats.new("local")
	stats.load_stats()
	for i in range(9):
		stats.add_challenge()
	for i in range(5):
		stats.add_win()
	game.challenge_entry.set_defeat_record_for_testing(book)
	game.challenge_entry.set_account_stats_for_testing(stats)
	# タイトル（START）を押してホームへ（本物の流れ）
	var start := game.find_child("StartButton", true, false) as Button
	if start != null and start.is_visible_in_tree():
		await _click(start)
	await _wait(2.0)
	var button := game.find_child("AccountButton", true, false) as Button
	_check(locale + " ホームにアカウントのボタン", button != null and button.is_visible_in_tree(), button.text if button != null else "")
	await _shot(locale + "_00_home")
	await _click(button)
	var page: RBMAccountPage = game.get("_account_page")
	_check(locale + " ページが開く", page != null and page.visible)
	await _frames(4)
	await _shot(locale + "_01_card")
	_check(locale + " SIMPLE の数", (page.find_child("StatSimple", true, false).find_child("ValueLabel", true, false) as Label).text == "2")
	_check(locale + " HARDCORE の数", (page.find_child("StatHardcore", true, false).find_child("ValueLabel", true, false) as Label).text == "3")
	_check(locale + " 難関の数", (page.find_child("StatHard", true, false).find_child("ValueLabel", true, false) as Label).text == "2")
	_check(locale + " 挑戦・勝利の回数", (page.find_child("LineChallengesValue", true, false) as Label).text == "9" and (page.find_child("LineWinsValue", true, false) as Label).text == "5")
	_check(locale + " 作ったボス・公開中", (page.find_child("LineMadeValue", true, false) as Label).text == "3" and (page.find_child("LinePublishedValue", true, false) as Label).text == "1")
	var fav := page.find_child("FavoritesButton", true, false) as Button
	_check(locale + " お気に入りは押せない（準備中）", fav != null and fav.disabled)
	_check(locale + " 文字がはみ出さない", _no_overflow(page))
	await _click(page.find_child("DefeatedBossesButton", true, false) as Control)
	await _frames(4)
	await _shot(locale + "_02_defeated")
	var rows := page.find_child("AccountListRows", true, false)
	_check(locale + " 倒したボスの行の数", rows != null and rows.get_child_count() == 5, rows.get_child_count() if rows != null else -1)
	_check(locale + " 倒したボスの文字がはみ出さない", _no_overflow(page))
	await _click(page.find_child("AccountListBackButton", true, false) as Control)
	await _frames(4)
	await _click(page.find_child("MadeBossesButton", true, false) as Control)
	await _frames(4)
	await _shot(locale + "_03_made")
	rows = page.find_child("AccountListRows", true, false)
	_check(locale + " 作ったボスの行の数", rows != null and rows.get_child_count() == 3)
	await _click(page.find_child("AccountListBackButton", true, false) as Control)
	await _frames(4)
	await _click(page.find_child("AccountBackButton", true, false) as Control)
	await _frames(4)
	_check(locale + " 戻るでホームへ", not page.visible and button.is_visible_in_tree())
	game.queue_free()
	await _frames(6)
	RBMLocalStageRepository.set_stages_dir_for_testing("")

## 見えている Label の文字が、自分の枠からはみ出していないか（clip しているものは除く）。
func _no_overflow(root_node: Node) -> bool:
	for l in root_node.find_children("*", "Label", true, false):
		var label := l as Label
		if not label.is_visible_in_tree() or label.clip_text or label.text.is_empty() or label.autowrap_mode != TextServer.AUTOWRAP_OFF:
			continue
		if label.get_combined_minimum_size().x > label.size.x + 1.0:
			print("OVERFLOW ", label.name, " ", label.text, " ", label.get_combined_minimum_size().x, " > ", label.size.x)
			return false
	return true
