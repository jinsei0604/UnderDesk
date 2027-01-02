extends GutTest

## 「パソコンとカセットの世界」の見直し（2026-12-23）で直した、文字と操作の回帰テスト（その2）。
## - 文字の切れ・重なり・字体の大きさ（ドットの字は決まった倍数の大きさだけ）
## - 英語の数（1 turn / 2 turns）・文の途中の大文字・折り返しで1〜2文字だけ残る行
## - 重ねて開いた窓の後ろをキーで押せない・一覧を作り直しても選択が消えない
## - 棚の続きを読めなかった時の文（カセットの札の字と重なって読めなかった）
## キーは、GUT の画面に取られないよう、別の小さな画面（SubViewport）の中へ本物の入力として送る。

const TEST_DIR := "user://bossmaker_test_cassette_audit_text/stages"
const LONG_JA := "永遠の闇を統べる深紅の破壊神ヴァルガス王"  # 20文字
const LONG_EN := "Crimson Worm Monarch"  # 20文字
const WIDE := "WWWWWWWWWWWWWWWWWWWW"

var _view: SubViewport
var _saved_locale := "ja"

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
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR)
	RBMLocale.set_locale("ja")

func after_each() -> void:
	RBMLocale.set_locale(_saved_locale)
	var dir := DirAccess.open(TEST_DIR)
	if dir != null:
		for file in dir.get_files():
			dir.remove(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_DIR))
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	await get_tree().process_frame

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

## 題の画面を終えて、ホームのデスクトップが前に出た所まで進める（題の画面の間は、キーは題の画面が受け取る）。
func _open_desktop() -> RBMGameRoot:
	var root := await _open_home()
	root._title_boot_launcher._finish_start()
	await _frames(3)
	return root

func _open_creator(mode: String = "simple") -> RBMCreatorMain:
	var root := await _open_home()
	root._show_only(root.creator_entry)
	root.creator_entry.enter_create()
	root.creator_entry._on_new_pressed()
	if mode == "advanced":
		root.creator_entry._on_choose_advanced_mode_pressed()
	else:
		root.creator_entry._on_choose_simple_mode_pressed()
	await _frames(2)
	return root.creator_entry.main

func _key(code: Key, shift: bool = false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.shift_pressed = shift
		ev.pressed = pressed
		_view.push_input(ev, true)
	await _frames(2)

func _fill(draft: RBMCreatorDraft, boss_name: String) -> void:
	draft.boss_name = boss_name
	draft.appearance_id = "appearance_dragon"
	draft.hp = 99999
	draft.atk = 9999
	draft.spd = 500
	var strike := draft.add_skill({"name": "斬撃", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 9.9})
	var roar := draft.add_skill({"name": "咆哮", "type": "atk_self_buff", "buff_multiplier": 1.5, "duration_turns": 1})
	draft.normal_action_percentages[strike] = 60.0
	draft.normal_action_percentages[roar] = 40.0
	for id in ["hero", "tank", "butler"]:
		draft.add_party_character(id)

func _rows(count: int, boss_name: String) -> Array:
	var rows: Array = []
	for i in count:
		rows.append({"id": "5f7a21%02d-0000-4000-8000-0000000000%02d" % [i, i], "boss_name": boss_name, "author_name": LONG_JA, "creator_mode": "simple",
			"appearance_id": "appearance_dragon", "published_at": "2026-12-20T03:00:00+00:00", "unique_challengers": 99999, "unique_clearers": 88888, "revision": 1})
	return rows

func _open_shelf(api: RBMFakeBossApiAdapter, category: String) -> RBMOnlineBossListView:
	_open_view()
	_view.add_child(api)
	var view := RBMOnlineBossListView.new()
	view.set_api_adapter_for_testing(api)
	_view.add_child(view)
	await _frames(2)
	await view.refresh_with("", category, "")
	await _frames(2)
	return view

## 見えている字の部品（字が空の物・透明な物を除く）
func _texts(root: Node) -> Array:
	return root.find_children("*", "Control", true, false).filter(func(c: Control) -> bool:
		return (c is Label or c is Button or c is LineEdit or c is TextEdit) and c.is_visible_in_tree() and not str(c.get("text")).strip_edges().is_empty() and c.self_modulate.a > 0.05)

# ---------------------------------------------------------------------------
# 英語の数と文
# ---------------------------------------------------------------------------

func test_english_uses_the_singular_for_one() -> void:
	for pair in [["1 turns left", "1 turn left"], ["Self ATK Buff / ATK×1.50 / 1 Turns", "Self ATK Buff / ATK×1.50 / 1 Turn"],
			["You have 1 cartridges.", "You have 1 cartridge."], ["1 cartridges, newest first", "1 cartridge, newest first"], ["1 more bosses", "1 more boss"],
			["had 1 new challengers", "had 1 new challenger"], ["At most 1 party members alive", "At most 1 party member alive"],
			["11 turns left", "11 turns left"], ["2 turns", "2 turns"], ["ATK×1.1 turns", "ATK×1.1 turns"], ["1,001 challengers", "1,001 challengers"], ["残り1ターン", "残り1ターン"]]:
		assert_eq(RBMPlural.fix(pair[0]), pair[1], pair[0])

func test_english_lines_with_one_turn() -> void:
	RBMLocale.set_locale("en")
	var buff := {"type": "atk_self_buff", "name": "Roar", "buff_multiplier": 1.5, "duration_turns": 1}
	var lines: Array[String] = [RBMActionPatternSummary.awakening_buff_line({"buff": buff})]
	lines.append_array(RBMActionPatternSummary.skill_performance_variants(buff).slice(0, 2))
	for line in lines:
		assert_true(line.ends_with("1 Turn"), line)
	buff["duration_turns"] = 3
	assert_true(RBMActionPatternSummary.skill_performance_line(buff).ends_with("3 Turns"))
	var party: RBMCreatorStep5Party = autofree(RBMCreatorStep5Party.new())
	assert_eq(party._cell_unit("duration_turns", 1.0), "turn", "表の単位も数に合わせる")
	assert_eq(party._cell_unit("duration_turns", 2.0), "turns")
	RBMLocale.set_locale("ja")
	assert_eq(party._cell_unit("duration_turns", 1.0), "ターン")

## 2027-01-01: 守りの技の説明は「(2 turn)」と、いつも単数だった（既定は1ターンなので、効果時間を延ばした時だけ見えた）。
func test_english_skill_notes_count_their_turns() -> void:
	RBMLocale.set_locale("en")
	for skill: Dictionary in [{"effect": "guard_boost", "new_rate": 0.6}, {"effect": "party_damage_reduction", "reduction_rate": 0.1}, {"effect": "buff_atk_self", "buff_multiplier": 1.5},
			{"effect": RBMDataLoader.AWAKENING_EFFECT, "awakening_multiplier": 1.5}]:
		for turns: int in [1, 2, 3]:
			skill["duration_turns"] = turns
			skill["awakening_turns"] = turns
			var line := RBMPartyRosterKit.skill_effect(skill)
			assert_true(line.ends_with("(%d turn%s)" % [turns, "" if turns == 1 else "s"]), line)
	RBMLocale.set_locale("ja")

func test_english_conditions_are_lower_case_inside_a_sentence() -> void:
	RBMLocale.set_locale("en")
	var draft := RBMCreatorDraft.new()
	var conditions := [{"type": "hp_at_most", "percent": 50.0}, {"type": "turn_at_least", "turn": 3}, {"type": "character_downed", "character_id": "hero"}]
	var alone := RBMActionPatternSummary.conditions_text(conditions, "AND", draft)
	var inside := RBMActionPatternSummary.conditions_text(conditions, "AND", draft, true)
	var first := RBMActionPatternSummary.condition_line(conditions[0], draft)
	var second := RBMActionPatternSummary.condition_line(conditions[1], draft)
	assert_true(alone.begins_with(first), alone)
	assert_true(alone.contains(second.left(1).to_lower() + second.substr(1)), alone)
	assert_true(inside.begins_with(first.left(1).to_lower()), inside)
	assert_true(inside.contains(RBMActionPatternSummary.condition_line(conditions[2], draft)), "仲間の名前はそのまま: " + inside)

# ---------------------------------------------------------------------------
# 折り返し
# ---------------------------------------------------------------------------

func test_messages_break_at_the_end_of_a_sentence() -> void:
	var gone := "見つかりませんでした。公開が取り下げられた可能性があります。"
	var net := "通信できませんでした。インターネットへの接続を確かめて、もう一度お試しください。"
	assert_eq(RBMDesktop.break_sentences(gone, 632.0), "見つかりませんでした。\n公開が取り下げられた可能性があります。")
	assert_eq(RBMDesktop.break_sentences(net, 632.0), "通信できませんでした。\nインターネットへの接続を確かめて、\nもう一度お試しください。", "1文が入らない時は「、」で分ける")
	assert_eq(RBMDesktop.break_sentences(net, 700.0), "通信できませんでした。\nインターネットへの接続を確かめて、もう一度お試しください。", "文が入る幅なら1文は1行")
	assert_eq(RBMDesktop.break_sentences("短い文です。もう1つ。", 632.0), "短い文です。もう1つ。", "1行に入る文は変えない")
	assert_eq(RBMDesktop.break_sentences("The server cannot respond right now. Please try again later.", 632.0), "The server cannot respond right now.\nPlease try again later.")
	assert_eq(RBMDesktop.break_sentences("上の行\n" + gone, 632.0), "上の行\n見つかりませんでした。\n公開が取り下げられた可能性があります。", "元の改行は残す")

func test_every_publish_failure_reason_fits_in_its_window() -> void:
	var summary: RBMCreatorStep7Summary = autofree(RBMCreatorStep7Summary.new())
	_open_view()
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		for kind in ["clear_check_not_valid", "steam_unavailable", "steam_not_logged_on", "steam_ticket_failed", "not_configured", "forbidden", "demo_publish_limit",
				"demo_not_allowed", "inappropriate_text", "boss_blocked", "owner_blocked", "not_found", "network_error", "invalid_payload", "something_else"]:
			var fx := RBMPublishTransferFx.new()
			_view.add_child(fx)
			fx.set_process(false)  # 演出を始めずに（start() を呼ばずに）失敗の窓だけ作るので、消えるまで動かさない
			fx._message = summary._online_publish_failure_message(kind, "" if kind != "inappropriate_text" else LONG_JA)
			fx._show_failure()
			var label := fx._message_label
			assert_lte(label.get_line_count(), label.get_visible_line_count(), "%s %s: 全部の行が見える" % [locale, kind])
			assert_lte(label.position.y + label.get_line_count() * label.get_line_height(), fx._close_button.position.y, "%s %s: 「閉じる」に重ならない" % [locale, kind])
			fx.queue_free()

## 公開できた窓の「公開ID」と番号。英語の「Public ID」は長いので、番号と重なっていた（2026-12-24）。
func test_published_window_keeps_the_id_clear_of_its_label() -> void:
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		var label := tr("公開ID")
		var right := RBMPublishTransferFx.ID_LABEL_X + RBMDesktop.font_small().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x / RBMDesktop.K
		var x := RBMPublishTransferFx.id_value_x(label)
		assert_gte(x, right + 8.0, "%s: 「%s」と番号の間があく" % [locale, label])
		assert_lte(x + RBMDesktop.text_width("4f7a2199"), 500.0, "%s: 番号が窓の中に入る" % locale)
	RBMLocale.set_locale("ja")
	assert_eq(RBMPublishTransferFx.id_value_x(tr("公開ID")), 180.0, "日本語の位置は今までどおり")

## 字が実際に出ている所（折り返した行の数・行の高さ・そろえ方から）。
func _ink(l: Label) -> Rect2:
	var lines := l.get_line_count()
	var h := lines * l.get_line_height() + maxi(0, lines - 1) * l.get_theme_constant("line_spacing")
	var w := l.size.x
	if l.autowrap_mode == TextServer.AUTOWRAP_OFF and not l.text.contains("\n"):
		w = minf(w, l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
	var x := {HORIZONTAL_ALIGNMENT_CENTER: 0.5, HORIZONTAL_ALIGNMENT_RIGHT: 1.0}.get(l.horizontal_alignment, 0.0) as float
	var y := {VERTICAL_ALIGNMENT_CENTER: 0.5, VERTICAL_ALIGNMENT_BOTTOM: 1.0}.get(l.vertical_alignment, 0.0) as float
	return Rect2(l.global_position + Vector2((l.size.x - w) * x, maxf(0.0, l.size.y - h) * y), Vector2(w, h))

## 窓の中の字が、押すボタンに隠れない（2px の余白まで）。
func _check_clear_of_buttons(window: Node, where: String) -> void:
	var buttons := window.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree())
	for l in _texts(window):
		if not l is Label:
			continue
		for b in buttons:
			if not (b as Button).is_ancestor_of(l):
				assert_false(_ink(l).grow(2.0).intersects((b as Button).get_global_rect()), "%s: %s「%s」が %s に重なる" % [where, l.name, str(l.text).left(20), b.name])

## 字が右でも下でも切れずに、全部見えている。
func _check_shown_in_full(l: Label, where: String) -> void:
	assert_lte(_ink(l).size.y, l.size.y + 0.5, "%s: 「%s」の行が全部入る" % [where, l.text.left(24)])
	if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
		for line in l.text.split("\n"):
			var w := l.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			assert_lte(w, l.size.x + 0.5, "%s: 「%s」が右で切れない" % [where, line.left(24)])

func test_every_picture_name_is_shown_in_full() -> void:
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		var root := await _open_desktop()
		var page := root._account_page
		page.open()
		page.open_picker("")
		for id in RBMAvatar.choices():
			page.select_in_picker(id)
			var l := page.find_child("AvatarPickerChoiceName", true, false) as Label
			assert_eq(l.text.replace("\n", ""), RBMAvatar.display_name(id))
			_check_shown_in_full(l, locale + " " + id)
		page.close_picker()
		page.close()
		_view.queue_free()
		await _frames(2)

func test_saved_boss_details_show_every_value_in_full() -> void:
	var draft := RBMCreatorDraft.new()
	_fill(draft, LONG_JA)
	draft.record_clear_check_success()
	draft.set_online_boss_id("5f7a2103-0000-4000-8000-000000000003")
	draft.set_online_published(true)
	RBMLocalStageRepository.save_new(draft)
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		var root := await _open_desktop()
		root._show_only(root.creator_entry)
		root.creator_entry.enter_create()
		root.creator_entry._show_list()
		await _frames(2)
		(root.creator_entry.find_child("StageListRows", true, false).get_child(0) as Button).pressed.emit()
		await _frames(2)
		var detail := root.creator_entry._saved_detail
		var state := detail.find_child("DetailPublishStateValue", true, false) as Label
		assert_true(state.text.contains("5f7a2103"), "%s: 公開IDを出す" % locale)
		for l in _texts(detail):
			if l is Label:
				_check_shown_in_full(l, "保存したボスの詳細 " + locale)
		_view.queue_free()
		await _frames(2)

func test_window_notes_are_not_hidden_by_the_buttons() -> void:
	var draft := RBMCreatorDraft.new()
	_fill(draft, WIDE)
	var saved := RBMLocalStageRepository.save_new(draft)
	for locale in ["ja", "en"]:
		RBMLocale.set_locale(locale)
		var root := await _open_desktop()
		# 保存したボス戦の削除の確認（注意の文は日英とも2行）
		root._show_only(root.creator_entry)
		root.creator_entry.enter_create()
		root.creator_entry._show_list()
		await _frames(2)
		root.creator_entry._on_delete_stage_pressed(str(saved["stage_id"]), WIDE)
		await _frames(2)
		var dialog := root.creator_entry.find_child("DeleteConfirmDialog", true, false) as Control
		assert_true(dialog.is_visible_in_tree())
		assert_eq((dialog.find_child("DeleteConfirmWarning", true, false) as Label).get_line_count(), 2, locale)
		_check_clear_of_buttons(dialog, "削除の確認 " + locale)
		var name_label := dialog.find_child("DeleteConfirmLabel", true, false) as Label
		for boss_name in ["あ".repeat(RBMCreatorDraft.MAX_BOSS_NAME_LENGTH), WIDE, "短い名前"]:
			root.creator_entry._on_delete_stage_pressed(str(saved["stage_id"]), boss_name)
			_check_shown_in_full(name_label, "削除の確認 " + locale)
		root.creator_entry._on_delete_cancelled()
		# 設定のお問い合わせの一言
		var panel := root._settings_panel
		panel.open_settings()
		for note in [tr("コピーしました"), tr("メールを開けませんでした。アドレスをコピーしてください")]:
			panel._show_support_feedback(note)
			await _frames(1)
			_check_clear_of_buttons(panel.get_node("SettingsWindow"), "設定 " + locale)
			_check_shown_in_full(panel.find_child("SupportFeedbackLabel", true, false) as Label, "設定 " + locale)
		panel.close_settings()
		_view.queue_free()
		await _frames(2)

# ---------------------------------------------------------------------------
# 棚（オンライン挑戦）
# ---------------------------------------------------------------------------

func test_failing_to_load_the_next_shelf_page_is_readable() -> void:
	var api := RBMFakeBossApiAdapter.new()
	api.configure_list_pages({"": {"ok": true, "bosses": _rows(20, LONG_JA), "has_more": true, "next_cursor": "c2"}, "c2": {"ok": false, "error_kind": "network_error", "message": "x"}})
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		var view := await _open_shelf(api, RBMOnlineBossListView.CATEGORY_ONLINE)
		var note := view._more_error_label
		assert_false(note.visible)
		await view.next_page()
		await view.next_page()
		await _frames(1)
		assert_true(note.visible, "%s: 続きを読めなかったことを出す" % locale)
		assert_true(note.get_theme_stylebox("normal") is StyleBoxTexture, "%s: 紙の上に出す（棚や札の字に重ねない）" % locale)
		assert_true(Rect2(0, 0, 1280, 720).encloses(note.get_global_rect()), "%s: 画面の中に全部入る" % locale)
		for card in view._rows_container.get_children():
			for l in card.find_children("*", "Label", true, false):
				if l.is_visible_in_tree() and not l.text.is_empty():
					assert_false(note.get_global_rect().intersects(l.get_global_rect()), "%s: 札の字「%s」を隠さない" % [locale, l.text])
		view.show_page(0)
		assert_false(note.visible, "%s: 別のページへ動いたら消す" % locale)
		# 「はこのうら」の「次の」で続きを読めなかった時も、箱より手前に出す
		view._on_card_pressed(view._order[-1])
		await _frames(2)
		await view._step_detail(1)
		await _frames(1)
		assert_true(note.visible, "%s: 箱を開いている時も出す" % locale)
		assert_gt(note.get_index(), view._detail.get_index(), "%s: 箱より手前" % locale)
		var next := view._detail.find_child("DetailNextButton", true, false) as Control
		assert_false(note.get_global_rect().intersects(next.get_global_rect()), "%s: 「次の」を隠さない" % locale)
		view.close_detail()
		assert_false(note.visible, "%s: 棚へ戻ったら消す" % locale)
		_view.remove_child(api)

func test_search_note_keeps_its_ending_with_a_long_word() -> void:
	var api := RBMFakeBossApiAdapter.new()
	var view := await _open_shelf(api, RBMOnlineBossListView.CATEGORY_NEW)
	view._on_search_submitted("どこにもない名前のボスをさがす長い言葉")
	await _frames(2)
	var note := view._description_label
	assert_true(note.text.ends_with("でさがした結果"), note.text)
	assert_lte(RBMDesktop.text_size(note).x, note.size.x + 1.0, "欄に入る")

func test_shelf_tags_do_not_overlap_with_the_longest_name_and_numbers() -> void:
	var api := RBMFakeBossApiAdapter.new()
	for boss_name in [LONG_JA, WIDE, "短い"]:
		api.configure_list_popular_response({"ok": true, "bosses": _rows(3, boss_name)})
		var before := RBMDesktop.focus_box().get_content_margin(SIDE_LEFT)
		var view := await _open_shelf(api, RBMOnlineBossListView.CATEGORY_POPULAR)
		assert_eq(RBMDesktop.focus_box().get_content_margin(SIDE_LEFT), before, "棚が、みんなで使う選択の枠を書き換えない")
		var labels: Array = view._rows_container.get_child(0).find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree() and not l.text.is_empty())
		assert_gt(labels.size(), 1)
		for i in labels.size():
			for j in range(i + 1, labels.size()):
				var a := Rect2((labels[i] as Label).global_position, RBMDesktop.text_size(labels[i]))
				var b := Rect2((labels[j] as Label).global_position, RBMDesktop.text_size(labels[j]))
				if (labels[i] as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT and (labels[j] as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT:
					assert_false(a.grow(-3.0).intersects(b.grow(-3.0)), "%s: 「%s」と「%s」" % [boss_name, labels[i].text, labels[j].text])
		_view.remove_child(api)

# ---------------------------------------------------------------------------
# ホーム
# ---------------------------------------------------------------------------

func test_home_news_and_continue_shorten_the_name_not_the_number() -> void:
	var news: RBMHomeNews = autofree(RBMHomeNews.new())
	var home: RBMDesktopHome = autofree(RBMDesktopHome.new())
	var room := (RBMDesktopHome.NEWS_WINDOW.size.x - 24.0) * RBMDesktop.K
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		for boss_name in [LONG_JA, WIDE]:
			news.message = {"kind": "new", "name": boss_name, "count": 12345}
			var text := news.current_text()
			assert_true(text.contains("12345"), "%s: 人数が残る: %s" % [locale, text])
			assert_lte(RBMDesktop.font_small().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x, room, text)
			home.continue_entry = {"stage_id": "x", "boss_name": boss_name, "appearance_id": "appearance_dragon", "updated_unix_time": 1797000000}
			var line := home.continue_text(300.0)
			assert_true(line.contains("12/"), "%s: 日付が残る: %s" % [locale, line])
			assert_lte(RBMDesktop.font_small().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x, 300.0, line)
	RBMLocale.set_locale("en")
	news.message = {"kind": "new", "name": "Dragon", "count": 1}
	assert_true(news.current_text().contains("1 new challenger") and not news.current_text().contains("challengers"), news.current_text())

func test_home_windows_open_with_the_enter_key() -> void:
	for pair in [["ChallengeHomeMonitor", "challenge_entry"], ["CreatorHomeMonitor", "creator_entry"]]:
		var root := await _open_desktop()
		var monitor := root.find_child(pair[0], true, false) as RBMHomeMonitorPanel
		assert_not_null(monitor)
		monitor.grab_focus()
		assert_eq(_view.gui_get_focus_owner(), monitor, "キーで選べる")
		await _key(KEY_ENTER)
		assert_eq(monitor._state, RBMHomeMonitorPanel._State.BOOTING, "%s: Enter で開き始める" % pair[0])
		_view.queue_free()

func test_tab_starts_from_a_button_when_nothing_is_selected() -> void:
	var root := await _open_desktop()
	_view.gui_release_focus()
	assert_null(_view.gui_get_focus_owner())
	await _key(KEY_TAB)
	var owner := _view.gui_get_focus_owner()
	assert_not_null(owner, "Tab で最初のボタンが選ばれる")
	if owner != null:
		assert_true(root.is_ancestor_of(owner) and owner.is_visible_in_tree())

func test_carry_over_result_is_a_window_with_one_button() -> void:
	var root := await _open_desktop()
	root._show_carry_over_result({"ok": true, "stages": 3})
	await _frames(3)
	var dialog := root.find_child("DemoCarryOverResult", true, false) as RBMDesktopDialog
	assert_not_null(dialog)
	if dialog == null:
		return
	assert_true(dialog.visible)
	assert_true(dialog.get_ok_button().visible)
	assert_false(dialog.get_cancel_button().visible, "お知らせはボタン1つ")
	assert_eq(_view.gui_get_focus_owner(), dialog.get_ok_button())
	for i in 4:
		await _key(KEY_TAB)
		assert_eq(_view.gui_get_focus_owner(), dialog.get_ok_button(), "後ろのホームのボタンへ移らない")
	assert_lte(dialog._text.get_line_count(), dialog._text.get_visible_line_count(), "文が全部見える")
	await _key(KEY_ENTER)
	assert_null(root.find_child("DemoCarryOverResult", true, false), "「閉じる」で消える")

# ---------------------------------------------------------------------------
# 重ねて開いた画面とキーボード
# ---------------------------------------------------------------------------

func _button(parent: Node, node_name: String, y: float) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = node_name
	b.position = Vector2(100, y)
	b.size = Vector2(200, 30)
	parent.add_child(b)
	return b

func test_a_window_in_front_keeps_the_keyboard_and_gives_it_back() -> void:
	_open_view()
	var top := Control.new()
	top.size = Vector2(1280, 720)
	_view.add_child(top)
	var page := Control.new()
	page.size = top.size
	top.add_child(page)
	var behind := _button(page, "Behind", 20)
	_button(page, "Behind2", 60)
	var fronts: Array = []
	for i in 2:
		var front := Control.new()
		front.size = top.size
		front.visible = false
		top.add_child(front)
		fronts.append([front, _button(front, "Front%d" % i, 200 + i * 40)])
		RBMDesktop.guard_focus(front, top)
	behind.grab_focus()
	for i in 2:  # 窓の上に、もう1つ窓を開く
		(fronts[i][0] as Control).visible = true
		await _frames(2)
		assert_eq(_view.gui_get_focus_owner(), fronts[i][1], "%d枚目: 窓の中のボタンに合う" % (i + 1))
		for j in 3:
			await _key(KEY_TAB)
			assert_eq(_view.gui_get_focus_owner(), fronts[i][1], "%d枚目: Tab で後ろへ移らない" % (i + 1))
	(fronts[1][0] as Control).visible = false
	await _frames(2)
	assert_eq(_view.gui_get_focus_owner(), fronts[0][1], "上の窓を閉じたら、下の窓に戻る")
	(fronts[0][0] as Control).visible = false
	await _frames(2)
	assert_eq(_view.gui_get_focus_owner(), behind, "全部閉じたら、前に選んでいたボタンに戻る")
	await _key(KEY_TAB)
	assert_eq(String(_view.gui_get_focus_owner().name), "Behind2", "後ろのページもまた選べる")

func test_rebuilding_a_list_keeps_the_selected_button() -> void:
	_open_view()
	var list := Control.new()
	list.size = Vector2(1280, 720)
	_view.add_child(list)
	var build := func(names: Array) -> void:
		for c in list.get_children():
			list.remove_child(c)
			c.queue_free()
		for i in names.size():
			_button(list, names[i], 20 + i * 40)
	build.call(["A", "B", "C"])
	(list.get_node("B") as Button).grab_focus()
	var back := RBMDesktop.keep_focus(list)
	build.call(["A", "B", "C"])
	back.call()
	await _frames(2)
	assert_eq(_view.gui_get_focus_owner(), list.get_node("B"), "同じボタンに戻る")
	back = RBMDesktop.keep_focus(list)
	build.call(["A", "C"])
	back.call()
	await _frames(3)
	assert_not_null(_view.gui_get_focus_owner(), "消えたら近くのボタンへ")

func test_tab_leaves_the_author_message() -> void:
	var main := await _open_creator()
	_fill(main.draft, LONG_JA)
	main.go_to_step(main.step_count())
	await _frames(2)
	var edit := main.find_child("AuthorNotesEdit", true, false) as TextEdit
	assert_not_null(edit)
	for shift in [false, true]:
		edit.grab_focus()
		await _key(KEY_TAB, shift)
		assert_eq(edit.text, "", "タブの字は入らない")
		assert_ne(_view.gui_get_focus_owner(), edit, "Tab で次の部品へ移る" if not shift else "Shift+Tab で前の部品へ移る")

func test_the_message_field_shows_whole_lines() -> void:
	var main := await _open_creator()
	_fill(main.draft, LONG_JA)
	main.go_to_step(main.step_count())
	await _frames(2)
	var edit := main.find_child("AuthorNotesEdit", true, false) as TextEdit
	assert_gte(edit.size.y, 3.0 * edit.get_line_height(), "3行が切れずに見える")

func test_keyboard_selection_scrolls_the_saved_list_but_the_mouse_does_not() -> void:
	for i in 14:
		var draft := RBMCreatorDraft.new()
		_fill(draft, "カセット%d" % i)
		RBMLocalStageRepository.save_new(draft)
	var root := await _open_home()
	root._show_only(root.creator_entry)
	root.creator_entry.enter_create()
	root.creator_entry._show_list()
	await _frames(3)
	var rows: Node = root.creator_entry._list_rows
	var last := rows.get_child(rows.get_child_count() - 1) as Control
	var scroll := last.get_parent()
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	assert_not_null(scroll)
	if scroll == null:
		return
	var before: int = (scroll as ScrollContainer).scroll_vertical
	last.grab_focus(true)
	await _frames(2)
	assert_eq((scroll as ScrollContainer).scroll_vertical, before, "マウスで押した時は動かさない（押す物がずれない）")
	_view.gui_release_focus()
	last.grab_focus()
	await _frames(2)
	assert_gt((scroll as ScrollContainer).scroll_vertical, before, "キーで選んだ時は見える所まで動く")

func test_a_saved_boss_without_a_name_has_a_name_to_show() -> void:
	var draft := RBMCreatorDraft.new()
	_fill(draft, "")
	RBMLocalStageRepository.save_new(draft)
	var root := await _open_home()
	root._show_only(root.creator_entry)
	root.creator_entry.enter_create()
	root.creator_entry._show_list()
	await _frames(3)
	var texts: Array = _texts(root.creator_entry).map(func(c: Control) -> String: return str(c.get("text")))
	assert_true(texts.any(func(t: String) -> bool: return t.contains("（名前未設定）")), str(texts))

# ---------------------------------------------------------------------------
# 全部のページ: 字体の大きさ・ボタンの字・数の欄
# ---------------------------------------------------------------------------

## ドットの字は、12 の倍数（PixelMplus12）・10 の倍数（PixelMplus10）・8 の倍数（数字）の大きさでだけ、ドットの形が崩れない。
func _check_fonts(root: Node, where: String) -> void:
	for c in _texts(root):
		var font: Font = c.get_theme_font("font")
		var px: int = c.get_theme_font_size("font_size")
		while font is FontVariation and (font as FontVariation).base_font != null:
			font = (font as FontVariation).base_font
		var file := font.resource_path.get_file()
		var unit := 12 if file.contains("Mplus12") else (10 if file.contains("Mplus10") else (8 if font == RBMDesktop.dot_font() else 0))
		if unit > 0:
			assert_eq(px % unit, 0, "%s: %s「%s」が %s の %d px" % [where, c.name, str(c.get("text")).left(16), file, px])

## 押すボタンの字は、ボタンの中に全部入る（「…」にもしない）。名前など、遊ぶ人が決める字のボタンは除く。
func _check_buttons(root: Node, where: String) -> void:
	for c in _texts(root):
		if not c is Button or (c as Button).clip_text or (c as Button).autowrap_mode != TextServer.AUTOWRAP_OFF or c.get_theme_color("font_color").a < 0.05:
			continue
		var font: Font = c.get_theme_font("font")
		var w := font.get_string_size((c as Button).text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
		assert_lte(w, c.size.x + 0.5, "%s: %s「%s」" % [where, c.name, (c as Button).text])

## 数の欄は、入っている数字が全部見える。
func _check_numbers(root: Node, where: String) -> void:
	for s in root.find_children("*", "SpinBox", true, false):
		var spin := s as SpinBox
		if not spin.is_visible_in_tree():
			continue
		var edit := spin.get_line_edit()
		var box := edit.get_theme_stylebox("normal")
		var room := edit.size.x - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT)
		var w := edit.get_theme_font("font").get_string_size(edit.text, HORIZONTAL_ALIGNMENT_LEFT, -1, edit.get_theme_font_size("font_size")).x
		assert_lte(w, room + 1.0, "%s: %s の「%s」" % [where, spin.name, edit.text])

func test_every_creator_page_in_both_languages() -> void:
	for mode in ["simple", "advanced"]:
		for locale in ["ja", "en", "zh"]:
			RBMLocale.set_locale(locale)
			var main := await _open_creator(mode)
			_fill(main.draft, LONG_JA if locale == "ja" else LONG_EN)
			main.on_skills_changed()
			for step in range(1, main.step_count() + 1):
				main.go_to_step(step)
				await _frames(3)
				var where := "%s %s STEP%d" % [mode, locale, step]
				assert_eq(main.current_step, step, where)
				_check_fonts(main, where)
				_check_buttons(main, where)
				_check_numbers(main, where)
			_view.queue_free()
			await _frames(2)

func test_home_and_shelf_pages_in_both_languages() -> void:
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		var root := await _open_home()
		_check_fonts(root, "home " + locale)
		_check_buttons(root, "home " + locale)
		_view.queue_free()
		var api := RBMFakeBossApiAdapter.new()
		api.configure_list_popular_response({"ok": true, "bosses": _rows(12, LONG_JA)})
		var view := await _open_shelf(api, RBMOnlineBossListView.CATEGORY_POPULAR)
		_check_fonts(view, "shelf " + locale)
		_check_buttons(view, "shelf " + locale)
		view.set_demo_challenge_status({"state": "ok", "used": 6, "limit": 15})
		view._on_card_pressed(view._order[0])
		await _frames(3)
		_check_fonts(view, "detail " + locale)
		_check_buttons(view, "detail " + locale)
		_view.queue_free()

func test_names_split_in_two_lines_have_no_spaces_at_the_cut() -> void:
	for boss_name in ["Crimson Dragon King", "The Last Bell Keeper", LONG_JA]:
		var two := RBMCassette.two_lines(boss_name, 96.0 if boss_name != LONG_JA else 130.0, 12)
		assert_ne(two, "", boss_name)
		for line in two.split("\n"):
			assert_eq(line, line.strip_edges(), "「%s」の行の端に空白が残らない" % line)

func test_arrow_icon_beside_text_is_drawn_once() -> void:
	_open_view()
	var b := Button.new()
	b.text = "次へ"
	b.icon = RBMDesktop.icon_texture("R", RBMDesktop.INK)
	RBMDesktop.style_button(b, "sub")
	_view.add_child(b)
	RBMDesktop.icon_beside_text(b)
	b.add_theme_color_override("icon_normal_color", Color.WHITE)  # 後から色を決める所があっても
	await _frames(2)
	for key in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color", "icon_disabled_color"]:
		assert_eq(b.get_theme_color(key).a, 0.0, "%s: Button が自分で描く絵は透明（同じ印が2つ重ならない）" % key)

func test_hardcore_board_chips_have_no_pins() -> void:
	var main := await _open_creator("advanced")
	_fill(main.draft, LONG_JA)
	for id in main.draft.skills.map(func(s: Dictionary) -> String: return str(s.get("id", s.get("skill_id", "")))):
		main.draft.add_turn_action({"mode": "fixed", "entries": [{"skill_id": id}]})
	main.on_skills_changed()
	main.go_to_step(3)
	await _frames(3)
	var chips: Array = main.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c is RBMDesktopBoard.Chip and c.is_visible_in_tree())
	assert_gt(chips.size(), 1)
	for chip in chips:
		assert_true(chip.plain, "HARDCORE の表の行動は、足の無い札（試作のとおり）")

# ---------------------------------------------------------------------------
# STEP3 の基板（2026-12-27）
# ---------------------------------------------------------------------------

## 板の中身は、板の下の端で切れる（板の下の影の上に、次の見出しの字の上の端が出て見えていた）。設定の紙を開いて閉じた後も同じ。
func test_the_action_board_cuts_its_list_at_its_own_bottom_edge() -> void:
	for mode in ["simple", "advanced"]:
		var main := await _open_creator(mode)
		_fill(main.draft, LONG_JA)
		main.on_skills_changed()
		main.go_to_step(3)
		await _frames(3)
		var step := main._step_views[2] as RBMCreatorStep4
		var view: Control = step._simple_view if mode == "simple" else step._advanced_view
		var board := view.get("_board") as Control
		var list := view.get("_scroll_container") as Control
		assert_true(board.is_visible_in_tree(), mode)
		assert_lte(list.get_global_rect().end.y, board.get_global_rect().end.y, mode + ": 開いた時")
		view.call("_show_only", view.get("_editor_view") if mode == "simple" else view.get("_turn_view"))
		await _frames(2)
		assert_false(board.is_visible_in_tree(), mode)
		view.call("_show_only", view.get("_list_view"))
		await _frames(2)
		assert_lte(list.get_global_rect().end.y, board.get_global_rect().end.y, mode + ": 設定の紙を閉じた後")
		_view.queue_free()
		await _frames(2)

## HARDCORE の一覧の条件の札は、選べる条件の全部・仲間の全員・2つ以上の条件が、「…」にならずに全部読める。
## 札の幅は一覧の中で同じ（▶ がそろう）で、右の行動が板の外へはみ出さない。
func test_every_condition_on_the_hardcore_board_is_shown_in_full() -> void:
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		var main := await _open_creator("advanced")
		_fill(main.draft, LONG_JA)
		var skill := str(main.draft.skills[0]["skill_id"])
		var advanced := (main._step_views[2] as RBMCreatorStep4)._advanced_view
		var singles: Array = []
		for type in RBMActionPatternRules.NORMAL_ACTION_UI_CONDITION_TYPES:
			if type.begins_with("character_"):
				for id in RBMDefinitionLoader.KNOWN_ALLY_PATHS:
					singles.append({"type": type, "character_id": id})
			else:
				singles.append({"type": type, "percent": 100.0, "turn": 99, "n": 99, "count": 4})
		var sets: Array = singles.map(func(c: Dictionary) -> Array: return [c])
		sets.append([singles[0], singles[2]])
		sets.append(singles.slice(-3))
		main.go_to_step(3)
		for i in range(0, sets.size(), 4):  # 1つのボスに入れられるターンの数に分ける
			while not main.draft.turn_actions.is_empty():
				main.draft.remove_turn_action(0)
			var part := sets.slice(i, i + 4)
			for conditions in part:
				main.draft.add_turn_action({"mode": "conditional", "entries": [{"skill_id": skill, "conditions": conditions, "condition_logic": "OR"}], "else_skill_id": skill})
			advanced.refresh()
			await _frames(4)
			var labels: Array = advanced._turn_list.find_children("*When", "Label", true, false)
			assert_eq(labels.size(), part.size() * 2, locale)
			var widths := {}
			for label: Label in labels:
				widths[(label.get_parent() as Control).size.x] = true
				_check_shown_in_full(label, locale)
				assert_eq(label.text_overrun_behavior, TextServer.OVERRUN_NO_TRIMMING, "「…」にしない")
				var body := label.get_parent().get_parent().get_parent() as Control
				assert_lte((label.get_parent().get_parent() as Control).get_global_rect().end.x, body.get_global_rect().end.x + 0.5, "%s: 「%s」の行が右へはみ出さない" % [locale, label.text])
			assert_eq(widths.size(), 1, "%s: 札の幅がそろう %s" % [locale, widths.keys()])
			for j in part.size():
				var shown := (advanced._turn_list.find_child("TurnCard_%dEntry_0When" % j, true, false) as Label).text
				var whole := RBMActionPatternSummary.conditions_text(part[j], "OR", main.draft)
				assert_eq(shown.replace("\n", "").replace(" ", ""), whole.replace(" ", ""), "%s: 折り返しても文は同じ" % locale)
				var chip := advanced._turn_list.find_child("TurnCard_%dEntry_0Chip" % j, true, false) as Control
				assert_gte(chip.size.x, 200.0, "%s: 「%s」の右の行動の名前が読める幅" % [locale, whole])
		_view.queue_free()
		await _frames(2)

## 折り返す所は、言葉の切れ目。1つの言葉だけで入らない時（長い行動名）だけ、字の間で折り返す。
func test_long_conditions_break_between_words() -> void:
	var room := RBMCreatorStep4ActionPatterns.CONDITION_TAG_ROOM
	assert_eq(RBMCreatorStep4ActionPatterns.condition_lines("ボスHPが50%以下", room), "ボスHPが50%以下", "入る条件はそのまま")
	assert_eq(RBMCreatorStep4ActionPatterns.condition_lines("攻略側の生存人数が4人以下", room), "攻略側の生存人数が\n4人以下")
	assert_eq(RBMCreatorStep4ActionPatterns.condition_lines("ボスHPが50%以下 かつ 3ターン目以降", room), "ボスHPが50%以下 かつ\n3ターン目以降")
	assert_eq(RBMCreatorStep4ActionPatterns.condition_lines("At most 2 party members alive", room), "At most 2 party\nmembers alive")
	for line in RBMCreatorStep4ActionPatterns.condition_lines("前回使った行動が「" + LONG_JA + "」", room).split("\n"):
		assert_lte(RBMDesktop.font_small().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x, room, line)

## SIMPLE の指定行動の白い札の2行（何ターン目・いつ使うか）が重ならない。3つの使い方とも、下の行が切れない。
func test_the_two_lines_of_the_scripted_tag_do_not_overlap() -> void:
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		var main := await _open_creator("simple")
		_fill(main.draft, LONG_JA)
		var skill := str(main.draft.skills[0]["skill_id"])
		for i in RBMCreatorStep4Actions.TIMING_ORDER.size():
			main.draft.add_scripted_action(97 + i, skill, RBMCreatorStep4Actions.TIMING_ORDER[i])
		main.on_skills_changed()
		main.go_to_step(3)
		await _frames(3)
		for i in 3:
			var turn := main.find_child("ScriptedActionTurn_%d" % i, true, false) as Label
			var timing := main.find_child("ScriptedActionTiming_%d" % i, true, false) as Label
			var card := main.find_child("ScriptedActionCard_%d" % i, true, false) as Control
			assert_lte(turn.get_global_rect().end.y, timing.get_global_rect().position.y, "%s: 「%s」と「%s」" % [locale, turn.text, timing.text])
			_check_shown_in_full(timing, locale)
			assert_lte((turn.get_parent().get_parent() as Control).size.y, card.size.y + 0.5, "%s: 札で行が高くならない" % locale)
		_view.queue_free()
		await _frames(2)
