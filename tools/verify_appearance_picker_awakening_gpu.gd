extends SceneTree

## GPU/Visual検証: STEP1「ボスを選ぶ」画面（RBMCreatorAppearancePicker）の配置・選び方・覚醒の表示。
##
## 実行（実ウィンドウが要る。--headless は不可）:
##   Godot_v4.7.2-stable_win64_console.exe --path . -s res://tools/verify_appearance_picker_awakening_gpu.gd [-- --output <dir>]
## 出力先の既定は res://../gpu-appearance-picker（リポジトリの外）。画像と appearance-picker-report.json を書く。
## 合格なら exit 0、失敗が1件でもあれば exit 1、--headless は 2、途中で止まったら 3。
##
## 2026-12-09 作り直し: 以前の版は「3列×2行・カードを押した瞬間に決定・覚醒できるボスは0体」の頃の画面を前提にしていて、
## 2026-10-28 の作り直し（左にボスの一覧・右にプロフィール・カードは選ぶだけで「このボスにする」で決定、
## 覚醒できるボスだけ「覚醒あり」の札とプロフィールの「覚醒後を見る」／「通常に戻す」）の後は 54件の誤った失敗を出していた。
## 今の画面の決まり（rbm_creator_appearance_picker.gd・tests/bossmaker/test_rbm_appearance_picker_awakening_preview.gd）を、
## 実GPU・実際の画面の大きさ・実際のマウス操作（クリック／ホイール）で確かめる。
##
## 画面は本番と同じ流れで開く（RBMGameRoot → ボス作成 → STEP1 → 外見の選択）。RBMCreatorMain の root_column の中に置かれた
## 本物の大きさで測るため。ボスの保存先はテスト用（user://appearance_picker_gpu_qa）に切り替え、言語の設定ファイルには書かない
## （言語は TranslationServer だけを一時的に切り替える）。音は鳴らさない（Master を消音）。
##
## 確かめること:
##   1. 配置（1280x720）: 一覧とプロフィールが画面内に収まり重ならない。一覧は1列・全ボス（製品版15体）。入り切らない時だけ
##      縦のスクロールバーが出て、横には出ない。カードはスクロールバーの下に潜らない。どのカードもスクロールで全体を見せられる。
##      実際のホイールで一番下まで行き、最後のカードが全部見え、上へ戻せる。
##   2. 選ぶと決める（実際のクリック）: カードを押すと選ぶだけ（決定しない・作成中のボスは変わらない）。
##      「このボスにする」で、プロフィールに出ているそのボスの id が1回だけ決定される。「戻る」は決定せず、開いた時のボスへ戻す
##      （外見をまだ決めていない新しいボスは、直前に見ていたボスを選んだまま）。
##      開き直した時も、光っているカード・プロフィール・「選択中」・「このボスにする」が同じボスを指す。
##   3. 覚醒（実在の全15体）: 覚醒できるボス（カタログの supports_awakening）だけ一覧に「覚醒あり」、それ以外は「覚醒なし」。
##      覚醒できるボスはプロフィールに「覚醒後を見る」（押せる）が出て、実際に押すと立ち絵・名前（覚醒後）・札・攻撃のプレビューの
##      見出しと動画が覚醒後に変わり、もう一度押すと通常へ戻る。切り替えは決定・選択を変えない。覚醒後を見ている時に
##      「このボスにする」を押しても、決まるのはボスそのものの id。開き直すと通常の表示へ戻る。
##      カタログの覚醒の有無・覚醒後の絵・覚醒後の録画（RBMBossPreviewVideo.AWAKENED）がそろっていること。
##      各ボスのプロフィールの舞台（通常／覚醒後）を1枚の一覧画像にする（目で見て確かめる用）。
##   4. 絵の無い覚醒対応ボス（fixture、カタログには足さない）: 「覚醒あり」の札は出るが、「覚醒後を見る」は押せない・何も変わらない。
##   5. 英語: 札・切り替えのボタン・決定のボタンがカード／舞台／画面からはみ出さない。
##   6. 体験版（RBMEdition、4体）: 一覧が全部見え、スクロールバーが出ない。
## 動画の再生の滑らかさ・ループ・一時停止は tools/verify_boss_picker_video_gpu.gd が見る（ここでは見ない）。
## 文字が「…」で切れているのは設計どおり（clip + ellipsis）なので失敗にせず、notices として報告に残す。

const SCREEN := Vector2i(1280, 720)
const PreviewVideo := preload("res://src/bossmaker/creator/rbm_boss_preview_video.gd")
const VisualAssets := preload("res://src/bossmaker/visuals/rbm_visual_assets.gd")
const FIXTURE_ID := "appearance_awakening_demo"
const FIXTURE_ENTRY := {"id": FIXTURE_ID, "name": "覚醒対応デモ", "supports_awakening": true}
const WATCHDOG_SECONDS := 420.0
const STAGES_DIR := "user://appearance_picker_gpu_qa"
const PREVIEW_KINDS := ["single", "all"]
const PREVIEW_FRAME_NAMES := ["SingleAttackPreview", "AllAttackPreview"]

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
	_check((picker.find_child("PickerTitleLabel", true, false) as Label).text == "ボスを選ぶ", "environment: the picker must be built in Japanese")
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
# 1. 配置・スクロール

func _cards(picker: RBMCreatorAppearancePicker) -> Array[Button]:
	var out: Array[Button] = []
	for child in (picker.find_child("AppearanceGrid", true, false) as GridContainer).get_children():
		if child is Button:
			out.append(child as Button)
	return out

func _card_id(card: Button) -> String:
	return str(card.name).trim_prefix("Appearance_")

func _card(picker: RBMCreatorAppearancePicker, id: String) -> Button:
	return picker.find_child("Appearance_%s" % id, true, false) as Button

func _inside(outer: Rect2, inner: Rect2) -> bool:
	return outer.grow(0.5).encloses(inner)

func _label_truncated(label: Label) -> bool:
	if label == null or label.text.is_empty():
		return false
	var font := label.get_theme_font("font")
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	var style := label.get_theme_stylebox("normal")
	var margins := (style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT)) if style != null else 0.0
	return width > label.size.x - margins + 0.5

func _check_list_layout(picker: RBMCreatorAppearancePicker, expected_ids: Array, tag: String) -> void:
	var screen := Rect2(Vector2.ZERO, Vector2(SCREEN))
	var picker_rect := picker.get_global_rect()
	_check(_inside(screen, picker_rect), "%s: the picker must fit the 1280x720 screen (got %s)" % [tag, picker_rect])
	var list_rect := (picker.find_child("BossListPanel", true, false) as Control).get_global_rect()
	var profile_rect := (picker.find_child("AppearanceProfile", true, false) as Control).get_global_rect()
	_check(_inside(picker_rect, list_rect) and _inside(screen, list_rect), "%s: the boss list must stay on screen (got %s)" % [tag, list_rect])
	_check(_inside(picker_rect, profile_rect) and _inside(screen, profile_rect), "%s: the profile must stay on screen (got %s)" % [tag, profile_rect])
	_check(list_rect.end.x <= profile_rect.position.x + 0.5, "%s: the list (%s) must sit left of the profile (%s) without overlapping" % [tag, list_rect, profile_rect])
	var scroll := picker.find_child("GridScroll", true, false) as ScrollContainer
	var grid := picker.find_child("AppearanceGrid", true, false) as GridContainer
	_check(grid.columns == 1, "%s: the boss list must be a single column (got %d)" % [tag, grid.columns])
	_check(grid.get_parent() == scroll, "%s: the boss list must be inside its ScrollContainer" % tag)
	_check(scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "%s: the list must never scroll sideways" % tag)
	var scroll_rect := scroll.get_global_rect()
	_check(_inside(list_rect, scroll_rect), "%s: the scroll area must stay inside the list panel" % tag)
	var cards := _cards(picker)
	var ids: Array = []
	for card in cards:
		ids.append(_card_id(card))
	_check(ids == expected_ids, "%s: the list must show exactly %s in catalog order (got %s)" % [tag, expected_ids, ids])
	# 入り切らない時だけ縦のバー。横のバーは出ない。
	var vbar := scroll.get_v_scroll_bar()
	var needs_scroll := grid.size.y > scroll_rect.size.y + 0.5
	_check(vbar.visible == needs_scroll, "%s: the vertical scrollbar must show only when the cards do not fit (cards %.0fpx, area %.0fpx, bar %s)" % [tag, grid.size.y, scroll_rect.size.y, vbar.visible])
	_check(not scroll.get_h_scroll_bar().visible, "%s: no horizontal scrollbar" % tag)
	if needs_scroll:
		_check(vbar.max_value - vbar.page > 0.5, "%s: the list must have room to scroll" % tag)
	var right_limit := vbar.get_global_rect().position.x if vbar.visible else scroll_rect.end.x
	var first_area_size := Vector2.ZERO
	var previous := Rect2()
	for i in range(cards.size()):
		var card := cards[i]
		var id := _card_id(card)
		var card_rect := card.get_global_rect()
		_check(card_rect.position.x >= scroll_rect.position.x - 0.5 and card_rect.end.x <= right_limit + 0.5, "%s: %s card must stay inside the list and not run under the scrollbar (card %s, limit x=%.0f)" % [tag, id, card_rect, right_limit])
		_check(is_equal_approx(card.size.y, RBMCreatorAppearancePicker.CARD_HEIGHT), "%s: %s card must keep the shared height %.0f (got %.0f)" % [tag, id, RBMCreatorAppearancePicker.CARD_HEIGHT, card.size.y])
		if i > 0:
			_check(not previous.intersects(card_rect), "%s: %s card must not overlap the card above" % [tag, id])
		previous = card_rect
		var area := card.find_child("AppearancePreviewArea_%s" % id, true, false) as Control
		var thumb := card.find_child("AppearancePreview_%s" % id, true, false) as TextureRect
		var name_label := card.find_child("AppearanceName_%s" % id, true, false) as Label
		var badge := card.find_child("AwakeningCapableBadge_%s" % id, true, false) as Label
		var no_awakening := card.find_child("NoAwakeningLabel_%s" % id, true, false) as Label
		if not _check(area != null and thumb != null and name_label != null, "%s: %s card must have its image box, image and name" % [tag, id]):
			continue
		if i == 0:
			first_area_size = area.size
		_check(area.size == first_area_size, "%s: %s image box must share one size with the others (%s vs %s)" % [tag, id, area.size, first_area_size])
		_check(area.size.x > 48.0 and area.size.y > 48.0, "%s: %s image box must be larger than the old 48px icon (got %s)" % [tag, id, area.size])
		_check(thumb.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "%s: %s pixel art must never be smoothed" % [tag, id])
		if id != FIXTURE_ID:
			_check(thumb.texture != null, "%s: %s card must show its boss image" % [tag, id])
		_check(_inside(card_rect, area.get_global_rect()), "%s: %s image box must stay inside the card" % [tag, id])
		_check(_inside(area.get_global_rect(), thumb.get_global_rect()), "%s: %s image must stay inside its box" % [tag, id])
		_check(_inside(card_rect, name_label.get_global_rect()), "%s: %s name must stay inside the card" % [tag, id])
		_check(not name_label.get_global_rect().intersects(area.get_global_rect()), "%s: %s name must not cover the image" % [tag, id])
		if _label_truncated(name_label):
			_notice("%s: %s card name is cut with … (%s)" % [tag, id, name_label.text])
		var entry: Dictionary = picker._entries.get(id, {})
		var supports := bool(entry.get("supports_awakening", false))
		if supports:
			_check(badge != null and badge.visible, "%s: %s supports awakening, so its card must show the 覚醒あり badge" % [tag, id])
			_check(no_awakening == null, "%s: %s supports awakening, so its card must not say 覚醒なし" % [tag, id])
		else:
			_check(badge == null, "%s: %s does not awaken, so its card must not show the 覚醒あり badge" % [tag, id])
			_check(no_awakening != null and no_awakening.visible, "%s: %s card must say 覚醒なし" % [tag, id])
		var mark: Label = badge if supports else no_awakening
		if mark != null:
			var mark_rect := mark.get_global_rect()
			_check(_inside(card_rect, mark_rect), "%s: %s awakening mark must stay inside the card (mark %s, card %s)" % [tag, id, mark_rect, card_rect])
			_check(not mark_rect.intersects(area.get_global_rect()), "%s: %s awakening mark must not cover the image" % [tag, id])
			_check(not mark_rect.intersects(name_label.get_global_rect()), "%s: %s awakening mark must not cover the name" % [tag, id])
			_check(mark.text == (tr("覚醒あり") if supports else tr("覚醒なし")), "%s: %s awakening mark text (got %s)" % [tag, id, mark.text])
			if _label_truncated(mark):
				_notice("%s: %s awakening mark is cut with … (%s)" % [tag, id, mark.text])

func _scroll_card_into_view(picker: RBMCreatorAppearancePicker, card: Control) -> bool:
	var scroll := picker.find_child("GridScroll", true, false) as ScrollContainer
	scroll.ensure_control_visible(card)
	await _frames(3)
	return _inside(scroll.get_global_rect(), card.get_global_rect())

func _section_layout(picker: RBMCreatorAppearancePicker, real_ids: Array) -> void:
	_check_list_layout(picker, real_ids, "1280x720")
	_check((picker.find_child("BossListCount", true, false) as Label).text == tr("%d体") % real_ids.size(), "the list count must say %d bosses" % real_ids.size())
	var scroll := picker.find_child("GridScroll", true, false) as ScrollContainer
	_check(scroll.scroll_vertical == 0, "the list must start at the top")
	await _shot("01_list_top.png")
	# 実際のホイール（カードの上から）で一番下まで。
	var cards := _cards(picker)
	var last := cards[cards.size() - 1]
	var vbar := scroll.get_v_scroll_bar()
	var wheel_at := cards[0].get_global_rect().get_center()
	await _wheel(wheel_at, MOUSE_BUTTON_WHEEL_DOWN, 40)
	_check(scroll.scroll_vertical > 0, "the real mouse wheel over a card must scroll the list")
	_check(absf(scroll.scroll_vertical - (vbar.max_value - vbar.page)) <= 1.0, "the wheel must reach the bottom of the list (at %d of %.0f)" % [scroll.scroll_vertical, vbar.max_value - vbar.page])
	_check(_inside(scroll.get_global_rect(), last.get_global_rect()), "after scrolling down, the last card (%s) must be fully visible" % _card_id(last))
	_check(scroll.scroll_horizontal == 0, "scrolling must never move the list sideways")
	await _shot("02_list_scrolled_bottom.png")
	await _wheel(wheel_at, MOUSE_BUTTON_WHEEL_UP, 40)
	_check(scroll.scroll_vertical == 0, "the wheel must bring the list back to the top (at %d)" % scroll.scroll_vertical)
	# どのカードもスクロールで全体を見せられる。
	for card in cards:
		_check(await _scroll_card_into_view(picker, card), "%s card must scroll fully into view" % _card_id(card))
	scroll.scroll_vertical = 0
	await _frames(3)

# ---------------------------------------------------------------------------
# 2. 選ぶ（カード）と決める（このボスにする）・戻る

## 光っているカード・プロフィールの名前・「選択中」が同じボスを指し、それがピッカーの選択でもあること。そのボスの id を返す。
func _check_selection_consistent(picker: RBMCreatorAppearancePicker, tag: String) -> String:
	var lit: Array = []
	for card in _cards(picker):
		var bar := card.get_node("SelectedBar") as CanvasItem
		if card.button_pressed:
			lit.append(_card_id(card))
			_check(bar.visible, "%s: the highlighted %s card must show its selection bar" % [tag, _card_id(card)])
		else:
			_check(not bar.visible, "%s: the %s card is not selected, so its selection bar must be hidden" % [tag, _card_id(card)])
	var selected := picker.selected_appearance_id()
	var shown_name := (picker.find_child("ProfileBossName", true, false) as Label).text
	var selected_text := (picker.find_child("SelectedBossLabel", true, false) as Label).text
	if not _check(lit.size() == 1, "%s: exactly one boss card must be highlighted (got %s, picker selection '%s') while the profile shows %s / %s" % [tag, lit, selected, shown_name, selected_text]):
		return ""
	var id := str(lit[0])
	_check(selected == id, "%s: the picker's selection (%s) must be the highlighted card (%s)" % [tag, selected, id])
	var plain := tr(str((picker._entries.get(id, {}) as Dictionary).get("name", "")))
	_check(shown_name == plain or (picker.is_showing_awakened(id) and shown_name == tr("%s（覚醒後）") % plain), "%s: the profile must show the highlighted boss %s (got %s)" % [tag, plain, shown_name])
	_check(selected_text == tr("選択中：%s") % plain, "%s: 選択中 must name the highlighted boss %s (got %s)" % [tag, plain, selected_text])
	return id

func _click_card(picker: RBMCreatorAppearancePicker, id: String) -> void:
	var card := _card(picker, id)
	_check(await _scroll_card_into_view(picker, card), "%s card must be visible before clicking it" % id)
	await _click(card)

func _click_named(picker: RBMCreatorAppearancePicker, node_name: String) -> void:
	await _click(picker.find_child(node_name, true, false) as Control)

func _reopen(picker: RBMCreatorAppearancePicker) -> void:
	_main.open_appearance_picker()
	await _frames(6)
	_check(picker.visible, "STEP1 must reopen the picker")

func _section_select_and_confirm(picker: RBMCreatorAppearancePicker) -> void:
	var start_appearance := str(_main.draft.appearance_id)
	_check_selection_consistent(picker, "first open of a new boss")
	# カードを押すと選ぶだけ。
	_confirmed.clear()
	await _click_card(picker, "appearance_knight")
	_check(picker.selected_appearance_id() == "appearance_knight", "a real click on the 騎士 card must select it (selected %s)" % picker.selected_appearance_id())
	_check(_confirmed.is_empty(), "clicking a card must only select it, never confirm (got %s)" % [_confirmed])
	_check(str(_main.draft.appearance_id) == start_appearance and picker.visible, "clicking a card must not change the boss being made nor leave the screen")
	_check_selection_consistent(picker, "after clicking 騎士")
	await _shot("03_card_click_selects_only.png")

	# 戻る（まだ外見を決めていない新しいボス）: 決定せず、作成中のボスは変わらない。
	await _click_card(picker, "appearance_wolf")
	_cancelled = 0
	await _click_named(picker, "BackButton")
	_check(_cancelled == 1, "戻る must cancel exactly once (got %d)" % _cancelled)
	_check(_confirmed.is_empty(), "戻る must never confirm (got %s)" % [_confirmed])
	_check(str(_main.draft.appearance_id) == start_appearance, "戻る must not change the boss being made ('%s' -> '%s')" % [start_appearance, _main.draft.appearance_id])
	_check(not picker.visible, "戻る must close the picker")
	await _reopen(picker)
	# 開き直した画面は、光っているカード・プロフィール・「このボスにする」が同じボスを指していること。
	# 外見をまだ決めていない時は、直前に見ていたボス（狼）を選んだまま（2026-12-09 ユーザー判断）。
	var reopened := _check_selection_consistent(picker, "reopened after 戻る on a new boss (no appearance chosen yet)")
	_check(reopened == "appearance_wolf", "reopened after 戻る on a new boss: the last viewed boss (appearance_wolf) must stay selected (got '%s')" % reopened)
	var shown_selected := (picker.find_child("SelectedBossLabel", true, false) as Label).text
	await _shot("04_reopen_after_back_on_new_boss.png")
	_confirmed.clear()
	await _click_named(picker, "ConfirmAppearanceButton")
	if _check(not _confirmed.is_empty(), "reopened after 戻る on a new boss: このボスにする must confirm the boss the profile shows (%s), but nothing was confirmed" % shown_selected):
		_check(_confirmed == [reopened], "reopened after 戻る: このボスにする must confirm %s (got %s)" % [reopened, _confirmed])
		await _reopen(picker)

	# このボスにする: そのボスの id が1回だけ決まる。
	_confirmed.clear()
	await _click_card(picker, "appearance_knight")
	await _click_named(picker, "ConfirmAppearanceButton")
	_check(_confirmed == ["appearance_knight"], "このボスにする must confirm exactly the selected boss id once (got %s)" % [_confirmed])
	_check(str(_main.draft.appearance_id) == "appearance_knight", "the boss being made must now use 騎士 (got %s)" % _main.draft.appearance_id)
	_check(not picker.visible, "confirming must return to STEP1")

	# 決めた後に開き直す → 一番下のカードを選ぶ → 戻る: 開いた時のボス（騎士）へ戻す。
	await _reopen(picker)
	_check(_check_selection_consistent(picker, "reopened with 騎士") == "appearance_knight", "reopening must select the boss being made (騎士)")
	var cards := _cards(picker)
	var last_id := _card_id(cards[cards.size() - 1])
	await _click_card(picker, last_id)
	_check(picker.selected_appearance_id() == last_id, "a real click on the last card after scrolling must select it")
	_confirmed.clear()
	_cancelled = 0
	await _click_named(picker, "BackButton")
	_check(_cancelled == 1 and _confirmed.is_empty(), "戻る must cancel once and never confirm (cancelled %d, confirmed %s)" % [_cancelled, _confirmed])
	_check(str(_main.draft.appearance_id) == "appearance_knight", "戻る must keep 騎士 (got %s)" % _main.draft.appearance_id)
	await _reopen(picker)
	_check(_check_selection_consistent(picker, "reopened after 戻る") == "appearance_knight", "after 戻る, reopening must show 騎士 again")
	if not _inside((picker.find_child("GridScroll", true, false) as Control).get_global_rect(), _card(picker, "appearance_knight").get_global_rect()):
		_notice("reopening keeps the list where it was scrolled, so the selected 騎士 card is out of view")

# ---------------------------------------------------------------------------
# 3. 覚醒の表示（実在の全ボス）

func _check_profile(picker: RBMCreatorAppearancePicker, id: String, awakened: bool, tag: String) -> void:
	var entry: Dictionary = picker._entries.get(id, {})
	var supports := bool(entry.get("supports_awakening", false))
	var plain := tr(str(entry.get("name", "")))
	var stage_rect := (picker.find_child("ProfileStage", true, false) as Control).get_global_rect()
	var info_rect := (picker.find_child("ProfileInfo", true, false) as Control).get_global_rect()
	var profile_rect := (picker.find_child("AppearanceProfile", true, false) as Control).get_global_rect()
	var toggle := picker.find_child("AwakenedPreviewToggle", true, false) as Button
	var state_tag := picker.find_child("ProfileStateTag", true, false) as Label
	var name_label := picker.find_child("ProfileBossName", true, false) as Label
	var sprite := picker.find_child("ProfileBossSprite", true, false) as TextureRect
	var confirm_rect := (picker.find_child("ConfirmAppearanceButton", true, false) as Control).get_global_rect()
	_check(picker.is_showing_awakened(id) == awakened, "%s: %s must %s the awakened form" % [tag, id, "show" if awakened else "not show"])
	_check(name_label.text == ((tr("%s（覚醒後）") % plain) if awakened else plain), "%s: %s profile name (got %s)" % [tag, id, name_label.text])
	_check((picker.find_child("SelectedBossLabel", true, false) as Label).text == tr("選択中：%s") % plain, "%s: %s 選択中 must name the boss itself, even while viewing the awakened form" % [tag, id])
	_check(state_tag.visible == supports, "%s: %s state tag must %s" % [tag, id, "show" if supports else "be hidden"])
	_check(toggle.visible == supports, "%s: %s 覚醒後を見る must %s" % [tag, id, "show" if supports else "be hidden"])
	if supports:
		_check(state_tag.text == (tr("覚醒後") if awakened else tr("覚醒あり")), "%s: %s state tag text (got %s)" % [tag, id, state_tag.text])
		_check(toggle.text == (tr("通常に戻す") if awakened else tr("覚醒後を見る")), "%s: %s toggle text (got %s)" % [tag, id, toggle.text])
		_check(_inside(stage_rect, toggle.get_global_rect()), "%s: %s toggle must stay inside the profile stage (toggle %s, stage %s)" % [tag, id, toggle.get_global_rect(), stage_rect])
		_check(_inside(stage_rect, state_tag.get_global_rect()), "%s: %s state tag must stay inside the profile stage" % [tag, id])
		if id != FIXTURE_ID:
			_check(not toggle.disabled, "%s: %s has its awakened art, so 覚醒後を見る must be pressable" % [tag, id])
	if _label_truncated(name_label):
		_notice("%s: %s profile name is cut with … (%s)" % [tag, id, name_label.text])
	for line in (picker.find_child("ProfileFeatures", true, false) as Control).get_children():
		if line is Label and _label_truncated(line as Label):
			_notice("%s: %s feature line is cut with … (%s)" % [tag, id, (line as Label).text])
	if id != FIXTURE_ID:
		_check(sprite.texture != null, "%s: %s profile must show the boss" % [tag, id])
		_check(_inside(stage_rect, sprite.get_global_rect()), "%s: %s boss image must stay inside the stage" % [tag, id])
		_check(not sprite.get_global_rect().intersects(info_rect), "%s: %s boss image must not cover the name and features" % [tag, id])
	_check(_inside(profile_rect, confirm_rect) and _inside(Rect2(Vector2.ZERO, Vector2(SCREEN)), confirm_rect), "%s: このボスにする must stay on screen" % tag)
	_check((picker.find_child("PreviewTitle", true, false) as Label).text == (tr("覚醒後の攻撃のプレビュー") if awakened else tr("攻撃のプレビュー")), "%s: %s preview title" % [tag, id])
	var captions := [tr("覚醒後の単体攻撃"), tr("覚醒後の全体攻撃")] if awakened else [tr("単体攻撃"), tr("全体攻撃")]
	for i in range(2):
		var frame := picker.find_child(PREVIEW_FRAME_NAMES[i], true, false) as Control
		var video = picker._preview_videos[i]
		var expected := PreviewVideo.path_for(id, awakened, PREVIEW_KINDS[i])
		var available := not expected.is_empty() and ResourceLoader.exists(expected)
		_check((frame.find_child("PreviewCaption", true, false) as Label).text == captions[i], "%s: %s %s preview caption" % [tag, id, PREVIEW_KINDS[i]])
		_check(video.visible == available, "%s: %s %s preview video must %s" % [tag, id, PREVIEW_KINDS[i], "play" if available else "stay hidden"])
		_check((frame.find_child("PreviewPending", true, false) as Control).visible == (not available), "%s: %s %s preview 準備中 must %s" % [tag, id, PREVIEW_KINDS[i], "be hidden" if available else "show"])
		if available:
			_check(str(video.current_path) == expected, "%s: %s %s preview must play %s (got %s)" % [tag, id, PREVIEW_KINDS[i], expected, video.current_path])

func _diff_fraction(a: Image, b: Image) -> float:
	if a == null or b == null or a.get_size() != b.get_size():
		return 1.0
	var changed := 0
	var total := 0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			total += 1
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.15:
				changed += 1
	return float(changed) / float(maxi(total, 1))

func _stage_crop(picker: RBMCreatorAppearancePicker) -> Image:
	var image := await _capture()
	if image == null:
		return null
	var crop := image.get_region(Rect2i((picker.find_child("ProfileStage", true, false) as Control).get_global_rect()))
	crop.convert(Image.FORMAT_RGBA8)
	return crop

func _section_awakening_sweep(picker: RBMCreatorAppearancePicker, real_ids: Array) -> void:
	var rows: Array = []
	var toggle := picker.find_child("AwakenedPreviewToggle", true, false) as Button
	var sprite := picker.find_child("ProfileBossSprite", true, false) as TextureRect
	for id in real_ids:
		_confirmed.clear()
		_cancelled = 0
		await _click_card(picker, id)
		_check(picker.selected_appearance_id() == id, "a real click on the %s card must select it" % id)
		_check_selection_consistent(picker, id)
		_check_profile(picker, id, false, "normal")
		var normal_texture := sprite.texture
		var normal_crop := await _stage_crop(picker)
		var awakened_crop: Image = null
		if RBMCreatorAppearanceCatalog.supports_awakening(id):
			await _click(toggle)
			_check_profile(picker, id, true, "awakened")
			_check(sprite.texture != null and sprite.texture != normal_texture, "%s: 覚醒後を見る must switch the boss image to its awakened form" % id)
			awakened_crop = await _stage_crop(picker)
			var changed := _diff_fraction(normal_crop, awakened_crop)
			_check(changed > 0.05, "%s: the awakened profile must look different on screen (only %.1f%% of the stage changed)" % [id, changed * 100.0])
			await _click(toggle)
			_check_profile(picker, id, false, "back to normal")
			_check(sprite.texture == normal_texture, "%s: 通常に戻す must bring back the normal image" % id)
		_check(_confirmed.is_empty() and _cancelled == 0, "%s: selecting and switching the preview must never confirm or leave (confirmed %s, cancelled %d)" % [id, _confirmed, _cancelled])
		_check(picker.visible and picker.selected_appearance_id() == id, "%s: the picker must stay open on %s" % [id, id])
		rows.append({"id": id, "normal": normal_crop, "awakened": awakened_crop})
	_save_contact_sheet(rows)

## 各ボスのプロフィールの舞台を「通常 | 覚醒後」で縦に並べた1枚（覚醒の無いボスは右が空）。
func _save_contact_sheet(rows: Array) -> void:
	if rows.is_empty() or rows[0]["normal"] == null:
		_fail("no profile captures for the contact sheet")
		return
	var cell: Vector2i = (rows[0]["normal"] as Image).get_size() / 2
	var gap := 8
	var sheet := Image.create(cell.x * 2 + gap * 3, (cell.y + gap) * rows.size() + gap, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("0a1016"))
	for r in range(rows.size()):
		for c in range(2):
			var image: Image = rows[r]["normal" if c == 0 else "awakened"]
			var at := Vector2i(gap + c * (cell.x + gap), gap + r * (cell.y + gap))
			if image == null:
				sheet.fill_rect(Rect2i(at, cell), Color("161e26"))
				continue
			var small := image.duplicate() as Image
			small.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(small, Rect2i(Vector2i.ZERO, cell), at)
	sheet.save_png(output_dir.path_join("profile_contact_sheet.png"))
	report["screenshots"].append("profile_contact_sheet.png")
	report["contact_sheet_rows"] = rows.map(func(row): return row["id"])

func _wait_for_previews(picker: RBMCreatorAppearancePicker, max_frames: int = 240) -> bool:
	for i in range(max_frames):
		var ready := true
		for n in range(picker._preview_videos.size()):
			var video = picker._preview_videos[n]
			if video.visible and (not video.player.is_playing() or video.player.get_video_texture() == null):
				ready = false
		if ready:
			await _frames(20)
			return true
		await process_frame
	return false

## 覚醒後を見ている時に「このボスにする」→ 決まるのはボスそのもの。開き直すと通常へ戻る。
func _section_confirm_while_awakened(picker: RBMCreatorAppearancePicker) -> void:
	await _click_card(picker, "appearance_dragon")
	await _click_named(picker, "AwakenedPreviewToggle")
	_check_profile(picker, "appearance_dragon", true, "dragon before confirming")
	_check(await _wait_for_previews(picker), "the awakened dragon previews must start playing")
	await _shot("05_dragon_awakened_profile.png")
	_confirmed.clear()
	await _click_named(picker, "ConfirmAppearanceButton")
	_check(_confirmed == ["appearance_dragon"], "confirming while viewing the awakened form must confirm the plain boss id (got %s)" % [_confirmed])
	_check(str(_main.draft.appearance_id) == "appearance_dragon", "the boss being made must use the plain dragon id (got %s)" % _main.draft.appearance_id)
	await _reopen(picker)
	for entry in RBMCreatorAppearanceCatalog.all():
		_check(not picker.is_showing_awakened(str(entry["id"])), "reopening must reset %s to its normal preview" % entry["id"])
	_check_profile(picker, "appearance_dragon", false, "dragon reopened")

# ---------------------------------------------------------------------------
# 4. 絵の無い覚醒対応ボス（fixture。カタログ・保存には足さない）

func _section_fixture(picker: RBMCreatorAppearancePicker, real_count: int) -> void:
	picker._build_card(picker.find_child("AppearanceGrid", true, false) as GridContainer, FIXTURE_ENTRY)
	await _frames(4)
	var ids := _allowed_ids()
	ids.append(FIXTURE_ID)
	_check_list_layout(picker, ids, "with fixture")
	_check(_cards(picker).size() == real_count + 1, "the fixture card must be added at the end of the list")
	await _click_card(picker, FIXTURE_ID)
	_check(picker.selected_appearance_id() == FIXTURE_ID, "a real click on the fixture card must select it")
	var toggle := picker.find_child("AwakenedPreviewToggle", true, false) as Button
	_check(toggle.visible and toggle.disabled, "the fixture supports awakening but has no awakened art, so 覚醒後を見る must show disabled")
	_check_profile(picker, FIXTURE_ID, false, "fixture")
	_confirmed.clear()
	_cancelled = 0
	await _click(toggle)
	_check(not picker.is_showing_awakened(FIXTURE_ID), "the disabled toggle must not switch to an awakened form")
	_check(_confirmed.is_empty() and _cancelled == 0, "pressing the disabled toggle must do nothing")
	await _shot("06_fixture_awakening_without_art.png")

# ---------------------------------------------------------------------------
# 5. 英語（新しいピッカーを本番と同じ場所に置く。言語の設定ファイルには書かない）

func _fresh_picker_in_place(production: RBMCreatorAppearancePicker) -> RBMCreatorAppearancePicker:
	var parent := production.get_parent()
	production.visible = false
	var fresh := RBMCreatorAppearancePicker.new()
	fresh.set_meta("world_gold_zone", true)
	parent.add_child(fresh)
	parent.move_child(fresh, production.get_index() + 1)
	await _frames(6)
	_check(fresh.get_global_rect().is_equal_approx(_production_rect), "a fresh picker must take the same place as the production picker (%s vs %s)" % [fresh.get_global_rect(), _production_rect])
	return fresh

func _section_english(production: RBMCreatorAppearancePicker) -> void:
	TranslationServer.set_locale("en")
	var picker := await _fresh_picker_in_place(production)
	_check(tr("ボスを選ぶ") != "ボスを選ぶ" and (picker.find_child("PickerTitleLabel", true, false) as Label).text == tr("ボスを選ぶ"), "the English picker must be built in English")
	var ids := _allowed_ids()
	_check_list_layout(picker, ids, "English")
	for id in ids:
		_check(await _scroll_card_into_view(picker, _card(picker, id)), "English: %s card must scroll fully into view" % id)
		picker.select(id)
		await _frames(2)
		_check_profile(picker, id, false, "English")
		if RBMCreatorAppearanceCatalog.supports_awakening(id):
			picker._on_preview_toggle_pressed(id)
			await _frames(2)
			_check_profile(picker, id, true, "English awakened")
	(picker.find_child("GridScroll", true, false) as ScrollContainer).scroll_vertical = 0
	picker.select("appearance_clock")
	await _frames(4)
	await _wait_for_previews(picker)
	await _shot("07_english_awakened_profile.png")
	picker.queue_free()
	await _frames(2)
	TranslationServer.set_locale("ja")
	production.visible = true

# ---------------------------------------------------------------------------
# 6. 体験版（4体。スクロールせずに全部見える）

func _section_demo(production: RBMCreatorAppearancePicker) -> void:
	RBMEdition.set_demo_for_testing(true)
	var picker := await _fresh_picker_in_place(production)
	var ids := _allowed_ids()
	var expected: Array = []
	for entry in RBMCreatorAppearanceCatalog.all():
		if RBMEdition.DEMO_APPEARANCES.has(str(entry["id"])):
			expected.append(str(entry["id"]))
	_check(ids == expected and ids.size() == 4, "demo: the list must offer the 4 demo bosses in catalog order (got %s)" % [ids])
	_check_list_layout(picker, ids, "demo")
	var scroll := picker.find_child("GridScroll", true, false) as ScrollContainer
	_check(not scroll.get_v_scroll_bar().visible, "demo: the 4 bosses fit, so no scrollbar")
	for card in _cards(picker):
		_check(_inside(scroll.get_global_rect(), card.get_global_rect()), "demo: %s card must be fully visible without scrolling" % _card_id(card))
	await _wait_for_previews(picker)
	await _shot("08_demo_edition_list.png")
	picker.queue_free()
	await _frames(2)
	RBMEdition.set_demo_for_testing(false)
	production.visible = true
