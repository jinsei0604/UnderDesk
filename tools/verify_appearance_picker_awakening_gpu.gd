extends SceneTree

## GPU/Visual検証: STEP1「ボスを選ぶ」画面（RBMCreatorAppearancePicker）の配置・選び方・覚醒の表示。
##
## 実行（実ウィンドウが要る。--headless は不可）:
##   Godot_v4.7.2-stable_win64_console.exe --path . -s res://tools/verify_appearance_picker_awakening_gpu.gd [-- --output <dir>]
## 出力先の既定は res://../gpu-appearance-picker（リポジトリの外）。画像と appearance-picker-report.json を書く。
## 合格なら exit 0、失敗が1件でもあれば exit 1、--headless は 2、途中で止まったら 3。
##
## 2026-12-23 作り直し: 画面が「動きを見て選ぶ」（パソコンとカセットの世界、試作 04）になったので、その決まりを
## 実GPU・実際の画面の大きさ・実際のマウス操作（クリック／ホイール）で確かめる（ふつうのテストは
## tests/bossmaker/test_rbm_appearance_picker_awakening_preview.gd）。
##
## 画面は本番と同じ流れで開く（RBMGameRoot → ボス作成 → STEP1 → 外見の選択）。RBMCreatorMain の root_column の中に置かれた
## 本物の大きさで測るため。ボスの保存先はテスト用（user://appearance_picker_gpu_qa）に切り替え、言語の設定ファイルには書かない
## （言語は TranslationServer だけを一時的に切り替える）。音は鳴らさない（Master を消音）。
##
## 確かめること:
##   1. 配置（1280x720）: 左のシールの一覧・真ん中の画面・右の紙・「戻る」が画面内に収まり重ならない。シールは3列で全ボス
##      （製品版15体）が同じ大きさで全部見え、スクロールバーは出ない。上の帯（ガイド・作成を終了）が見える。
##   2. 選ぶと決める（実際のクリック）: シールを押すと選ぶだけ。「このボスにする」で1回だけ決定される。「戻る」は決定せず、
##      開いた時のボスへ戻す（外見をまだ決めていない新しいボスは、直前に見ていたボスを選んだまま）。
##   3. 覚醒（実在の全15体）: 覚醒できるボスだけ星と「通常の姿／覚醒後の姿」が出る。押すと動画・見出し・特徴が変わる。
##      単体攻撃／全体攻撃の切り替え・動画の進みの線・時間が動く。各ボスの右の紙を1枚の一覧画像にする（目で見て確かめる用）。
##      覚醒後を見ている時に「このボスにする」を押しても、決まるのはボスそのものの id。開き直すと通常へ戻る。
##   4. 絵の無い覚醒対応ボス（fixture、カタログには足さない）: 星は出るが、切り替えは押せない・何も変わらない。
##   5. 英語: 字が紙・ボタンからはみ出さない。
##   6. 体験版（RBMEdition、4体）: 一覧が全部見える。
## 動画の再生の滑らかさ・ループ・一時停止は tools/verify_boss_picker_video_gpu.gd が見る（ここでは見ない）。

const SCREEN := Vector2i(1280, 720)
const PreviewVideo := preload("res://src/bossmaker/creator/rbm_boss_preview_video.gd")
const VisualAssets := preload("res://src/bossmaker/visuals/rbm_visual_assets.gd")
const FIXTURE_ID := "appearance_awakening_demo"
const FIXTURE_ENTRY := {"id": FIXTURE_ID, "name": "覚醒対応デモ", "supports_awakening": true}
const WATCHDOG_SECONDS := 150.0
const STAGES_DIR := "user://appearance_picker_gpu_qa"
const PREVIEW_KINDS := ["single", "all"]
const KIND_BUTTONS := {"single": "SingleAttackButton", "all": "AllAttackButton"}

var output_dir := "res://../gpu-appearance-picker"
var report := {"errors": [], "notices": [], "screenshots": [], "check_count": 0}
var _confirmed: Array = []
var _cancelled := 0
var _done := false
var _original_locale := ""
## RBMGameRoot / RBMCreatorMain は autoload を静的に参照するので、-s では型を書かずに動的に扱う。
var _game_root
var _main
var _production_rect := Rect2()

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--output" and i + 1 < args.size():
			output_dir = args[i + 1]
		elif args[i].begins_with("--output="):
			output_dir = args[i].substr("--output=".length())
	call_deferred("_run")

# ---------------------------------------------------------------------------
# 記録

func _fail(message: String) -> void:
	if not report["errors"].has(message):
		report["errors"].append(message)
	push_error(message)

func _check(ok: bool, message: String) -> bool:
	report["check_count"] = int(report["check_count"]) + 1
	if not ok:
		_fail(message)
	return ok

func _notice(message: String) -> void:
	if not report["notices"].has(message):
		report["notices"].append(message)
	print("NOTICE ", message)

func _frames(n: int) -> void:
	for i in range(n):
		await process_frame

func _capture() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _shot(file_name: String) -> void:
	var image := await _capture()
	if image == null:
		_fail("null capture: " + file_name)
		return
	_check(image.get_size() == SCREEN, "capture %s must be %s (got %s)" % [file_name, SCREEN, image.get_size()])
	image.save_png(output_dir.path_join(file_name))
	report["screenshots"].append(file_name)

# ---------------------------------------------------------------------------
# 実際のマウス操作（論理座標のまま渡す。DPI・ウィンドウの拡大で位置がずれないように。verify_boss_picker_input.gd と同じ）

func _send_mouse(at: Vector2, button: MouseButton) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = at
		event.global_position = at
		event.factor = 1.0
		root.push_input(event, true)

func _click(control: Control) -> void:
	_send_mouse(control.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await _frames(3)

func _wheel(at: Vector2, button: MouseButton, times: int) -> void:
	for i in range(times):
		_send_mouse(at, button)
		await _frames(1)
	await _frames(4)

# ---------------------------------------------------------------------------
# 本体

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("GPU preview requires a windowed display; --headless is not valid.")
		quit(2)
		return
	create_timer(WATCHDOG_SECONDS).timeout.connect(_on_watchdog)
	RBMDeskFx.mode = "off"  # 画面が開く短い演出の間は、1回目のクリックが「演出を飛ばす」になる
	root.mode = Window.MODE_WINDOWED
	root.size = SCREEN
	root.content_scale_size = SCREEN
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	AudioServer.set_bus_mute(0, true)
	_original_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("ja")
	RBMEdition.set_demo_for_testing(false)
	RBMLocalStageRepository.set_stages_dir_for_testing(STAGES_DIR)

	# 本番と同じ流れで開く。
	_game_root = load("res://src/bossmaker/rbm_game_root.gd").new()
	root.add_child(_game_root)
	await _frames(4)
	_game_root._show_only(_game_root.creator_entry)
	_game_root.creator_entry.enter_create()
	_game_root.creator_entry._on_new_pressed()
	_game_root.creator_entry._on_choose_advanced_mode_pressed()
	_main = _game_root.creator_entry.main
	_main.go_to_step(1)
	await _frames(3)
	_main.open_appearance_picker()
	await _frames(8)
	var picker: RBMCreatorAppearancePicker = _main._appearance_picker
	picker.confirmed.connect(func(id): _confirmed.append(id))
	picker.cancelled.connect(func(): _cancelled += 1)
	_check(TranslationServer.get_locale().begins_with("ja"), "environment: the run must start in Japanese (got %s)" % TranslationServer.get_locale())
	_check(_button(picker, "ConfirmAppearanceButton").text == "このボスにする", "environment: the picker must be built in Japanese")
	_check(root.get_visible_rect().size == Vector2(SCREEN), "environment: the visible area must be %s (got %s)" % [SCREEN, root.get_visible_rect().size])
	_check(picker.visible and picker.is_visible_in_tree(), "the picker opened from STEP1 must be visible")
	_production_rect = picker.get_global_rect()

	_check_catalog_data()
	var real_ids := _allowed_ids()
	await _section_layout(picker, real_ids)
	await _section_select_and_confirm(picker)
	await _section_awakening_sweep(picker, real_ids)
	await _section_confirm_while_awakened(picker)
	await _section_fixture(picker, real_ids.size())
	await _section_english(picker)
	await _section_demo(picker)
	await _finish()

func _on_watchdog() -> void:
	if _done:
		return
	_fail("timeout: the verification did not finish within %d s" % int(WATCHDOG_SECONDS))
	_write_report()
	quit(3)

func _finish() -> void:
	_done = true
	if is_instance_valid(_game_root):
		_game_root.queue_free()
	await _frames(3)
	RBMEdition.reset_for_testing()
	TranslationServer.set_locale(_original_locale)
	_write_report()
	print("APPEARANCE_PICKER_GPU_DONE passed=%s checks=%d errors=%d notices=%d" % [report["passed"], report["check_count"], report["errors"].size(), report["notices"].size()])
	quit(0 if report["passed"] else 1)

func _write_report() -> void:
	report["passed"] = report["errors"].is_empty()
	var f := FileAccess.open(output_dir.path_join("appearance-picker-report.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "\t"))

# ---------------------------------------------------------------------------
# 0. カタログ・絵・録画がそろっていること（覚醒の札とプレビューの元）

func _allowed_ids() -> Array:
	var ids: Array = []
	for entry in RBMCreatorAppearanceCatalog.all():
		if RBMEdition.allows_appearance(str(entry["id"])):
			ids.append(str(entry["id"]))
	return ids

func _check_catalog_data() -> void:
	var awakening_from_catalog: Array = []
	for entry in RBMCreatorAppearanceCatalog.all():
		var id := str(entry["id"])
		var boss := id.trim_prefix("appearance_")
		_check(boss in PreviewVideo.BOSSES, "%s must have attack preview recordings (RBMBossPreviewVideo.BOSSES)" % id)
		for kind in PREVIEW_KINDS:
			var normal_path := PreviewVideo.path_for(id, false, kind)
			_check(not normal_path.is_empty() and ResourceLoader.exists(normal_path), "%s: normal %s preview must exist (%s)" % [id, kind, normal_path])
		if bool(entry.get("supports_awakening", false)):
			awakening_from_catalog.append(boss)
			_check(VisualAssets.has_awakened_design(VisualAssets.boss_asset(id)), "%s supports awakening, so its awakened art must exist (else the toggle is disabled)" % id)
			for kind in PREVIEW_KINDS:
				var awakened_path := PreviewVideo.path_for(id, true, kind)
				_check(not awakened_path.is_empty() and ResourceLoader.exists(awakened_path), "%s: awakened %s preview must exist (%s)" % [id, kind, awakened_path])
		else:
			for kind in PREVIEW_KINDS:
				_check(PreviewVideo.path_for(id, true, kind).is_empty(), "%s does not awaken, so it must not have an awakened %s preview" % [id, kind])
	var recorded: Array = PreviewVideo.AWAKENED.duplicate()
	recorded.sort()
	awakening_from_catalog.sort()
	_check(awakening_from_catalog == recorded, "awakening bosses in the catalog %s must match the awakened recordings %s" % [awakening_from_catalog, recorded])

# ---------------------------------------------------------------------------
# 部品

func _named(picker: Control, node_name: String) -> Control:
	return picker.find_child(node_name, true, false) as Control

func _button(picker: Control, node_name: String) -> Button:
	return picker.find_child(node_name, true, false) as Button

func _seal(picker: Control, id: String) -> Button:
	return _button(picker, "Appearance_%s" % id)

func _text(picker: Control, node_name: String) -> String:
	return (picker.find_child(node_name, true, false) as Label).text

## 光っているシール・右の紙・動画が同じボスを指すこと。
func _check_shown(picker: RBMCreatorAppearancePicker, id: String, awakened: bool, kind: String, tag: String) -> void:
	_check(picker.selected_appearance_id() == id, "%s: selected %s (got %s)" % [tag, id, picker.selected_appearance_id()])
	for other in picker._entries:
		var lit: bool = _seal(picker, other).button_pressed
		_check(lit == (other == id), "%s: only %s is lit (%s = %s)" % [tag, id, other, lit])
	_check(_text(picker, "ProfileBossName") == RBMCreatorAppearanceCatalog.display_name(id), "%s: the paper names %s (got %s)" % [tag, id, _text(picker, "ProfileBossName")])
	_check(picker._video.current_path == PreviewVideo.path_for(id, awakened, kind), "%s: %s %s movie (got %s)" % [tag, id, kind, picker._video.current_path])
	var words := {"single": "覚醒後の単体攻撃", "all": "覚醒後の全体攻撃"} if awakened else {"single": "単体攻撃", "all": "全体攻撃"}
	_check(_text(picker, "PreviewCaption") == tr(words[kind]), "%s: movie caption (got %s)" % [tag, _text(picker, "PreviewCaption")])
	_check(not _named(picker, "PreviewPending").visible, "%s: %s has its movie" % [tag, id])

## 見えている部品が画面と、それぞれの紙の中に収まり、字が枠より長くないこと。
func _check_layout(picker: RBMCreatorAppearancePicker, tag: String) -> void:
	var screen := Rect2(Vector2.ZERO, SCREEN)
	var list := _named(picker, "BossListPanel").get_global_rect()
	var paper := _named(picker, "AppearanceProfile").get_global_rect()
	var origin := picker.get_global_rect().position
	var tv := Rect2(origin + picker.SCREEN_RECT.position, picker.SCREEN_RECT.size)
	var back := _button(picker, "BackButton").get_global_rect()
	for pair in [["list", list], ["screen", tv], ["paper", paper], ["back", back]]:
		_check(screen.encloses(pair[1]), "%s: the %s is inside the window %s" % [tag, pair[0], pair[1]])
	_check(list.end.x <= tv.position.x and tv.end.x <= paper.position.x and list.end.y <= back.position.y, "%s: list, screen, paper and 戻る do not overlap" % tag)
	for node_name in ["SingleAttackButton", "AllAttackButton", "NormalPreviewToggle", "AwakenedPreviewToggle", "PreviewPauseButton", "PreviewTime", "PreviewNote"]:
		var c := _named(picker, node_name)
		if c.is_visible_in_tree():
			_check(tv.encloses(c.get_global_rect()), "%s: %s is inside the screen's frame" % [tag, node_name])
	_check(_button(picker, "AllAttackButton").get_global_rect().end.x <= _button(picker, "PreviewPauseButton").global_position.x, "%s: the attack buttons do not touch 止める" % tag)
	var bottom := 0.0
	for node_name in ["ProfileBossName", "ProfileDescription", "ProfileFeatures", "ProfileAwakenedHead", "ProfileAwakenedArt", "ProfileAwakenedCaption", "ProfileNoAwakening", "ConfirmAppearanceButton"]:
		var c := _named(picker, node_name)
		if not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		_check(paper.encloses(r), "%s: %s is inside the paper %s" % [tag, node_name, r])
		if c is Label:
			var l := c as Label
			r.size.y = l.get_line_count() * l.get_line_height()
		_check(r.position.y >= bottom - 8.0, "%s: %s does not overlap the item above (%.0f < %.0f)" % [tag, node_name, r.position.y, bottom])
		bottom = r.end.y

func _check_list(picker: RBMCreatorAppearancePicker, expected_ids: Array, tag: String) -> void:
	var scroll := _named(picker, "GridScroll") as ScrollContainer
	var grid := _named(picker, "AppearanceGrid") as GridContainer
	_check(grid.columns == 3, "%s: three stickers in a row" % tag)
	_check(grid.get_child_count() == expected_ids.size(), "%s: %d stickers (got %d)" % [tag, expected_ids.size(), grid.get_child_count()])
	_check(not scroll.get_v_scroll_bar().visible and not scroll.get_h_scroll_bar().visible, "%s: no scroll bar" % tag)
	var size_of_all: Vector2 = (grid.get_child(0) as Control).size
	for i in range(grid.get_child_count()):
		var seal := grid.get_child(i) as Control
		_check(seal.name == "Appearance_%s" % expected_ids[i], "%s: sticker %d is %s" % [tag, i, expected_ids[i]])
		_check(seal.size == size_of_all, "%s: %s keeps the shared size" % [tag, seal.name])
		_check(scroll.get_global_rect().encloses(seal.get_global_rect().grow(4)), "%s: %s and its red frame are fully visible" % [tag, seal.name])
		for j in range(i):
			_check(not seal.get_global_rect().intersects((grid.get_child(j) as Control).get_global_rect()), "%s: stickers do not overlap" % tag)

# ---------------------------------------------------------------------------
# 1. 配置

func _section_layout(picker: RBMCreatorAppearancePicker, real_ids: Array) -> void:
	_check(_main._header.is_visible_in_tree() and _main._guide_button.is_visible_in_tree() and _main._exit_button.is_visible_in_tree(), "the top bar stays on this screen")
	_check(_main._header.get_global_rect().end.y <= picker.global_position.y + 0.5, "the top bar does not cover the screen")
	_check(not (_main._header.get_meta("desktop_tabs") as Control).visible, "the step tabs are not on this screen (approved mock)")
	_check(not _main._nav_row.is_visible_in_tree(), "the step's 戻る／次へ are not on this screen")
	_check_list(picker, real_ids, "ja")
	_check_layout(picker, "ja")
	await _wheel(_seal(picker, real_ids[4]).get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN, 6)
	_check((_named(picker, "GridScroll") as ScrollContainer).scroll_vertical == 0, "the wheel does not move a list that already fits")
	await _shot("01-layout.png")

# ---------------------------------------------------------------------------
# 2. 選ぶと決める

func _reopen() -> void:
	_main.open_appearance_picker()
	await _frames(4)

func _section_select_and_confirm(picker: RBMCreatorAppearancePicker) -> void:
	var before: String = _main.draft.appearance_id
	for id in ["appearance_wolf", "appearance_clock", "appearance_slime"]:
		await _click(_seal(picker, id))
		_check_shown(picker, id, false, "all", "click")
	_check(_confirmed.is_empty() and _main.draft.appearance_id == before, "a sticker only selects")
	# 外見をまだ決めていない新しいボスの「戻る」: 直前に見ていたボスを選んだまま
	await _click(_button(picker, "BackButton"))
	_check(_cancelled == 1 and _confirmed.is_empty() and not picker.visible, "戻る closes without deciding")
	_check(_main._header.get_meta("desktop_tabs").visible and _main._steps_root.visible, "the step screen is back with its tabs")
	await _reopen()
	if before.is_empty():
		_check_shown(picker, "appearance_slime", false, "all", "reopened")
	await _click(_seal(picker, "appearance_knight"))
	await _click(_button(picker, "ConfirmAppearanceButton"))
	_check(_confirmed == ["appearance_knight"] and _main.draft.appearance_id == "appearance_knight", "このボスにする decides once (%s)" % [_confirmed])
	await _reopen()
	_check_shown(picker, "appearance_knight", false, "all", "opened with the decided boss")
	await _click(_seal(picker, "appearance_golem"))
	await _click(_button(picker, "BackButton"))
	_check(_main.draft.appearance_id == "appearance_knight" and _confirmed.size() == 1, "戻る keeps the decided boss")
	await _reopen()
	_check_shown(picker, "appearance_knight", false, "all", "after 戻る")

# ---------------------------------------------------------------------------
# 3. 覚醒と攻撃の切り替え（全ボス）

func _wait_for_movie(picker: RBMCreatorAppearancePicker) -> void:
	for i in range(120):
		if picker._video.player.stream != null and picker._video.player.stream_position > 0.05:
			return
		await process_frame

func _section_awakening_sweep(picker: RBMCreatorAppearancePicker, real_ids: Array) -> void:
	var papers: Array = []
	for id in real_ids:
		var can: bool = RBMCreatorAppearanceCatalog.supports_awakening(id)
		await _click(_seal(picker, id))
		await _click(_button(picker, "SingleAttackButton"))
		_check_shown(picker, id, false, "single", "sweep")
		_check(_named(picker, "ProfileStateTag").visible == can, "%s: the star by the name" % id)
		_check(_button(picker, "AwakenedPreviewToggle").is_visible_in_tree() == can, "%s: the form buttons" % id)
		_check(_named(picker, "ProfileAwakenedArt").visible == can and _named(picker, "ProfileNoAwakening").visible == (not can), "%s: the awakened part of the paper" % id)
		_check_layout(picker, id)
		await _wait_for_movie(picker)
		_check(picker._video.player.is_playing(), "%s: the movie plays" % id)
		await _frames(2)
		_check(picker._progress.ratio > 0.0 and " / " in _text(picker, "PreviewTime"), "%s: the line and the time move with the movie" % id)
		papers.append((await _capture()).get_region(Rect2i(_named(picker, "AppearanceProfile").get_global_rect())))
		if can:
			var normal_lines := _text(picker, "ProfileFeatures")
			await _click(_button(picker, "AwakenedPreviewToggle"))
			_check_shown(picker, id, true, "single", "sweep awakened")
			_check(_text(picker, "ProfileFeatures") != normal_lines, "%s: the traits change with the form" % id)
			_check_layout(picker, id + " awakened")
			await _click(_button(picker, "AllAttackButton"))
			_check_shown(picker, id, true, "all", "sweep awakened")
			await _click(_button(picker, "NormalPreviewToggle"))
			_check(_text(picker, "ProfileFeatures") == normal_lines, "%s: back to the normal form" % id)
		await _click(_button(picker, "AllAttackButton"))
		_check_shown(picker, id, false, "all", "sweep")
	_check(_confirmed.size() == 1, "looking never decides")
	var cell: Vector2i = papers[0].get_size()
	var sheet := Image.create(cell.x * 5, cell.y * 3, false, papers[0].get_format())
	for i in range(papers.size()):
		sheet.blit_rect(papers[i], Rect2i(Vector2i.ZERO, cell), Vector2i(i % 5, i / 5) * cell)
	sheet.save_png(output_dir.path_join("02-papers-all-bosses.png"))
	report["screenshots"].append("02-papers-all-bosses.png")

func _section_confirm_while_awakened(picker: RBMCreatorAppearancePicker) -> void:
	await _click(_seal(picker, "appearance_dragon"))
	await _click(_button(picker, "AwakenedPreviewToggle"))
	await _wait_for_movie(picker)
	await _shot("03-dragon-awakened.png")
	await _click(_button(picker, "ConfirmAppearanceButton"))
	_check(_confirmed.back() == "appearance_dragon" and _main.draft.appearance_id == "appearance_dragon", "deciding while awakened saves the boss itself")
	await _reopen()
	_check_shown(picker, "appearance_dragon", false, "all", "reopened after awakened")

# ---------------------------------------------------------------------------
# 4. 絵の無い覚醒対応ボス

func _section_fixture(picker: RBMCreatorAppearancePicker, real_count: int) -> void:
	picker._build_card(_named(picker, "AppearanceGrid") as GridContainer, FIXTURE_ENTRY)
	await _frames(3)
	var seal := _seal(picker, FIXTURE_ID)
	_check(seal.awakens, "fixture: the star is on the sticker")
	(_named(picker, "GridScroll") as ScrollContainer).ensure_control_visible(seal)
	await _frames(2)
	await _click(seal)
	_check(picker.selected_appearance_id() == FIXTURE_ID, "fixture: it can be selected after scrolling (16th sticker)")
	var toggle := _button(picker, "AwakenedPreviewToggle")
	_check(toggle.is_visible_in_tree() and toggle.disabled, "fixture: the form buttons are there but cannot be pressed")
	await _click(toggle)
	_check(not picker.is_showing_awakened(FIXTURE_ID), "fixture: pressing does nothing")
	_check(_named(picker, "PreviewPending").visible and not picker._video.visible, "fixture: 準備中 instead of a movie")
	await _shot("04-fixture.png")
	(_named(picker, "AppearanceGrid") as GridContainer).remove_child(seal)
	seal.queue_free()
	picker._entries.erase(FIXTURE_ID)
	picker._entry_buttons.erase(FIXTURE_ID)
	picker.select("appearance_dragon")
	await _frames(3)
	_check((_named(picker, "AppearanceGrid") as GridContainer).get_child_count() == real_count, "fixture removed")

# ---------------------------------------------------------------------------
# 5. 英語・6. 体験版（新しく作って同じ場所に置く）

func _fresh(production: RBMCreatorAppearancePicker) -> RBMCreatorAppearancePicker:
	production.visible = false
	var picker := RBMCreatorAppearancePicker.new()
	root.add_child(picker)
	picker.position = _production_rect.position
	picker.size = _production_rect.size
	await _frames(4)
	return picker

func _section_english(production: RBMCreatorAppearancePicker) -> void:
	TranslationServer.set_locale("en")
	var picker := await _fresh(production)
	_check(_button(picker, "ConfirmAppearanceButton").text == "Choose This Boss", "en: translated")
	_check_list(picker, _allowed_ids(), "en")
	for id in _allowed_ids():
		await _click(_seal(picker, id))
		_check_shown(picker, id, false, "all", "en")
		_check_layout(picker, "en " + id)
		if RBMCreatorAppearanceCatalog.supports_awakening(id):
			await _click(_button(picker, "AwakenedPreviewToggle"))
			_check_layout(picker, "en awakened " + id)
	await _click(_seal(picker, "appearance_musha"))
	await _wait_for_movie(picker)
	await _shot("05-english.png")
	picker.queue_free()
	TranslationServer.set_locale("ja")
	await _frames(3)

func _section_demo(production: RBMCreatorAppearancePicker) -> void:
	RBMEdition.set_demo_for_testing(true)
	var picker := await _fresh(production)
	var ids := _allowed_ids()
	_check(ids.size() == 4, "demo: four bosses (got %s)" % [ids])
	_check_list(picker, ids, "demo")
	for id in ids:
		await _click(_seal(picker, id))
		_check_shown(picker, id, false, "all", "demo")
		_check_layout(picker, "demo " + id)
	await _wait_for_movie(picker)
	await _shot("06-demo.png")
	picker.queue_free()
	RBMEdition.set_demo_for_testing(false)
	await _frames(3)
