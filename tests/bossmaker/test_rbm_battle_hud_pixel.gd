extends GutTest
## 2026-12-16 にユーザーが選んだ戦闘画面の C「ドット絵の窓」（挑戦だけ）。
## 作る場所（メニュー・テストバトル・クリアチェック）は今の未来的な見た目のまま、挑戦の戦闘に入ると自分の作ったゲームの中に入る。
## 字は PixelMplus（ぼかさない）、位置は 2px（1ドット）の格子、味方の札は顔だけ。表示専用で戦闘の状態・乱数を変えない。

const Pixel := preload("res://src/bossmaker/rbm_battle_hud_pixel.gd")
const BossHpBar := preload("res://src/bossmaker/rbm_boss_hp_bar.gd")
const ArrowKeys := preload("res://src/bossmaker/rbm_arrow_keys.gd")
const FullscreenUi := preload("res://src/bossmaker/rbm_fullscreen_battle_ui.gd")
const ALLIES := ["hero", "butler", "healer", "samurai", "tank"]
const FONTS := [
	"res://assets_bossmaker/fonts/PixelMplus12-Bold.ttf",
	"res://assets_bossmaker/fonts/PixelMplus12-Regular.ttf",
	"res://assets_bossmaker/fonts/PixelMplus10-Regular.ttf",
]

var _locale := ""

func before_each() -> void:
	_locale = TranslationServer.get_locale()

func after_each() -> void:
	TranslationServer.set_locale(_locale)

func _definition(party: Array = ["hero", "butler", "healer", "samurai"]) -> Dictionary:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = "ドットの確認"
	draft.hp = 3000
	draft.atk = 10
	draft.spd = 1
	for id in party:
		draft.add_party_character(id)
	var skill_id := draft.add_skill({"name": "竜の一撃", "type": "attack", "target": "single", "attribute": "FIRE", "atk_multiplier": 1.0})
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[skill_id] = 100.0
	return draft.to_definition()

## 本物の挑戦／クリアチェック／テストバトルの画面を開く。
func _open(mode: String, party: Array = ["hero", "butler", "healer", "samurai"]) -> Control:
	var view: Control
	match mode:
		"test": view = RBMCreatorTestBattleView.new()
		"clear_check": view = RBMCreatorClearCheckView.new()
		_: view = RBMChallengeBattleView.new()
	add_child_autofree(view)
	view.size = Vector2(1280, 720)
	if mode != "challenge":
		view.setup(null)
	await get_tree().process_frame
	var definition := _definition(party)
	if mode == "test":
		view.start(definition, 5)
	elif mode == "clear_check":
		view.start_battle(definition, 5)
	else:
		view.start_battle(definition, RBMBattleUiKit.ALL_VISIBLE, "appearance_dragon")
	for i in range(4):
		await get_tree().process_frame
	return view

func _font_path(control: Control) -> String:
	var font := control.get_theme_font("font")
	return font.resource_path if font != null else ""

# -----------------------------------------------------------------------------
# どの画面がドット絵の窓か

func test_the_challenge_enters_the_pixel_window() -> void:
	var view := await _open("challenge")
	assert_true(view._world_battle.pixel, "the challenge is inside the game the player made")
	assert_not_null(view.find_child("BossFace", true, false), "it shows the boss's face in its panel")
	assert_true(_font_path(view._boss_label).contains("PixelMplus12"), "it writes the boss name in PixelMplus")

## 作る場所の戦闘画面（ドット絵の窓でない方）: 倒れた仲間の名前に「（戦闘不能）」が付いた瞬間に、字をカードの幅に合わせ直す
## （2027-01-02。次の行動が始まるまで「…」で切れていた）。一番小さい字でも入らない「ハンマー使い（戦闘不能）」は2行になり、
## カードの高さは変わらない。何回も当たる攻撃の途中（entry_partial）で名前を入れ直しても同じ。
func test_a_fallen_allys_name_fits_its_card_at_the_moment_of_the_hit() -> void:
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		var view := await _open("test", ["tank", "hero", "healer", "samurai"])
		var ui = view._world_battle
		assert_false(ui.pixel, "sanity")
		view._presenter.entry_started.emit({"actor": "boss", "action": "none"})  # ボスの番（行動中の仲間はいない）
		await wait_process_frames(2)
		var heights: Array = view._party_rows.get_children().map(func(c: Control): return c.get_child(0).get_combined_minimum_size().y)
		var state: Dictionary = view.session.battle.presentation_state().duplicate(true)
		for id in state["party"]:
			state["party"][id]["hp"] = 0
		for moment in ["impact", "partial", "hits_landed"]:
			match moment:
				"impact": view._presenter.entry_impact.emit({"actor": "boss", "action": "none", "visual_state": state})
				"partial": view._presenter.entry_partial.emit(state)
				"hits_landed": view._presenter.entry_hits_landed.emit({"actor": "boss", "action": "none"}, state)
			var shrunk := 0
			for card in view._party_rows.get_children():
				var unit: Dictionary = state["party"][str(card.get_meta("unit_id"))]
				var label := card.find_child("PartyRowName_%d" % int(card.get_meta("unit_id")), true, false) as Label
				var what := "%s %s: 「%s」" % [locale, moment, label.text.replace("\n", "/")]
				assert_eq(label.text.replace("\n", ""), RBMBattleUiKit.party_card_name(unit["character_id"], unit["display_name"], true).replace(" (", "(" if label.text.contains("\n") else " ("), what)
				assert_true(label.text.ends_with(tr("（戦闘不能）").strip_edges()), what)
				var font_size := label.get_theme_font_size("font_size")
				for line in label.text.split("\n"):
					var wide := label.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
					assert_lte(wide, ui._name_width(), "%s の「%s」が切れずに入る（字 %d）" % [what, line, font_size])
				assert_gte(font_size, 12, what)
				shrunk += int(font_size < ui.NAME_SIZE)
			assert_gt(shrunk, 0, "%s: 長い名前は小さくなる" % locale)
			await wait_process_frames(2)
			assert_eq(view._party_rows.get_children().map(func(c: Control): return c.get_child(0).get_combined_minimum_size().y), heights, "%s %s: カードの中の高さは変わらない" % [locale, moment])
		view.queue_free()
		await get_tree().process_frame

## 戦闘の上に開く窓（詳細・ログ・メニュー・確認・結果）が開いている間は、後ろのボタンをキーボードで選べない（2027-01-02。ボスの詳細を
## 開いたままスペースキーを押すと、後ろで攻撃やメニューが動いていた）。閉じたら、前に選んでいたボタンへ戻る。
func test_the_battle_windows_keep_the_keys_to_themselves() -> void:
	for mode in ["challenge", "test", "clear_check"]:
		var view := await _open(mode)
		var ui = view._world_battle
		var attack := view.find_child("AttackButton", true, false) as Button
		assert_true(attack != null and attack.is_visible_in_tree(), "%s: 味方の番" % mode)
		var unit: int = view._party_rows.get_child(0).get_meta("unit_id")
		var windows := {"ボスの詳細": [view._boss_detail_overlay["overlay"], view.open_boss_detail], "味方の詳細": [view._ally_detail_overlay["overlay"], view.open_ally_detail.bind(unit)],
			"ログ": [view._log_window_overlay["overlay"], view.open_log_window], "メニュー": [ui._menu, ui.toggle_menu]}
		if view.has_method("_on_restart_pressed"):
			windows["やり直しの確認"] = [view._restart_confirm.get_parent(), view._on_restart_pressed]
		if view.has_method("_on_quit_pressed"):
			windows["やめる確認"] = [view._quit_confirm.get_parent(), view._on_quit_pressed]
		for key: String in windows:
			var tag := "%s %s" % [mode, key]
			var front: Control = windows[key][0]
			attack.grab_focus()
			(windows[key][1] as Callable).call()
			await wait_process_frames(2)
			assert_true(front.is_visible_in_tree(), tag)
			var reachable: Array[String] = []
			for b: BaseButton in view.find_children("*", "BaseButton", true, false):
				if b.is_visible_in_tree() and not front.is_ancestor_of(b) and b.get_focus_mode_with_override() != Control.FOCUS_NONE:
					reachable.append(String(b.name))
			assert_eq(reachable, ["BattleMenuButton"] as Array[String] if key == "メニュー" else [] as Array[String], "%s: 後ろのボタン" % tag)
			var owner := get_viewport().gui_get_focus_owner()
			assert_true(owner is BaseButton and front.is_ancestor_of(owner), "%s: 窓の中のボタンが選ばれている" % tag)
			if front == ui._menu:
				ui.close_menu()
			elif front.find_child("*CloseButton", true, false) != null:
				(front.find_child("*CloseButton", true, false) as Button).pressed.emit()
			else:
				(front.find_child("*CancelButton", true, false) as Button).pressed.emit()
			await wait_process_frames(2)
			assert_false(front.is_visible_in_tree(), "%s: 閉じた" % tag)
			assert_eq(get_viewport().gui_get_focus_owner(), attack, "%s: 元のボタンへ戻る" % tag)
		view._outcome_area.visible = true
		await wait_process_frames(2)
		assert_eq(attack.get_focus_mode_with_override(), Control.FOCUS_NONE, "%s: 結果の後ろ" % mode)
		view._outcome_area.visible = false
		await wait_process_frames(2)
		assert_eq(attack.get_focus_mode_with_override(), Control.FOCUS_ALL, "%s: 元に戻る" % mode)

## 戦闘ログは、開いたまま矢印の上下・PageUp／PageDown・Home／End で読み返せる（2027-01-02。前はマウスのホイールだけだった）。
func test_the_battle_log_can_be_read_back_with_the_keys() -> void:
	add_child_autofree(ArrowKeys.new())  # 本物の画面と同じ、矢印の行き先を決める部品もいる
	for mode in ["challenge", "test", "clear_check"]:
		var view := await _open(mode)
		view.act_attack(int(view.session.pending_ally_id()))
		var history: Array[Dictionary] = view._battle_log_history
		for i in 60:
			history.append(history[0].duplicate(true))
		view.open_log_window()
		await wait_process_frames(4)
		var bar := (view.find_child("LogWindowScroll", true, false) as ScrollContainer).get_v_scroll_bar()
		var end := bar.max_value - bar.page
		assert_gt(end, bar.page * 2.0, "%s sanity: 何枚ぶんもある" % mode)
		assert_almost_eq(bar.value, end, 1.0, "%s: 一番新しい行から" % mode)
		await _key(KEY_UP)
		assert_between(bar.value, end - bar.page * 0.5, end - 20.0, "%s: ↑ で少し前へ" % mode)
		await _key(KEY_DOWN)
		assert_almost_eq(bar.value, end, 1.0, "%s: ↓ で戻る" % mode)
		await _key(KEY_PAGEUP)
		assert_between(bar.value, end - bar.page, end - bar.page * 0.5, "%s: PageUp で1枚ぶん（続きが分かるように少し重なる）" % mode)
		await _key(KEY_HOME)
		assert_eq(bar.value, 0.0, "%s: Home で最初" % mode)
		await _key(KEY_PAGEDOWN)
		assert_between(bar.value, bar.page * 0.5, bar.page, "%s: PageDown" % mode)
		await _key(KEY_END)
		assert_almost_eq(bar.value, end, 1.0, "%s: End で最後" % mode)
		var close := view._log_window_overlay["close_button"] as Button
		assert_true(close.has_focus(), "%s: 選ばれているのは「閉じる」のまま" % mode)
		await _key(KEY_ENTER)
		assert_false((view._log_window_overlay["overlay"] as Control).visible, "%s: Enter で閉じる" % mode)

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		get_viewport().push_input(e)
		await wait_process_frames(1)

func test_the_test_battle_and_the_clear_check_keep_the_maker_look() -> void:
	for mode in ["test", "clear_check"]:
		var view := await _open(mode)
		assert_false(view._world_battle.pixel, "%s is part of making the boss, so it keeps the futuristic look" % mode)
		assert_null(view.find_child("BossFace", true, false), mode)
		assert_false(_font_path(view._boss_label).contains("PixelMplus"), "%s keeps its own font" % mode)
		var bar := view.find_child("BossHpBar", true, false) as BossHpBar
		assert_false(bar.pixel, mode)

# -----------------------------------------------------------------------------
# 字

func test_the_pixel_fonts_are_never_smoothed() -> void:
	for path in FONTS:
		assert_true(ResourceLoader.exists(path), path)
		var font := load(path) as FontFile
		assert_not_null(font, path)
		assert_eq(font.antialiasing, TextServer.FONT_ANTIALIASING_NONE, "%s: no blur on the dots" % path)
		assert_eq(font.hinting, TextServer.HINTING_NONE, path)
		assert_eq(font.subpixel_positioning, TextServer.SUBPIXEL_POSITIONING_DISABLED, "%s: letters start on whole pixels" % path)
	var license := FileAccess.get_file_as_string("res://licenses/LICENSES.txt")
	assert_true(license.contains("PixelMplus"), "the font is listed with the other licences")

## 太字の英字 N・W・m・w は、元の字体だとすき間がつぶれて四角に見えた（「Welcome」が「Nelcome」、「Home」が「Ho■e」）。
## 同じ幅のまま描き直した形になっているかを、塗ったドットの数で見る（2027-01-02）。
func test_the_bold_english_letters_keep_their_gaps() -> void:
	var ts := TextServerManager.get_primary_interface()
	for path in ["res://assets_bossmaker/fonts/PixelMplus12-Bold.ttf", "res://assets_bossmaker/fonts/MCPixel12zh-Bold.ttf"]:
		var font: FontFile = load(path)
		for spec in [["N", 33], ["W", 31], ["m", 21], ["w", 21], ["H", 37]]: # H は直していない字（数え方の確かめ）
			var rid := font.get_rids()[0]
			var shape := ts.font_get_glyph_contours(rid, 120, ts.font_get_glyph_index(rid, 120, (spec[0] as String).unicode_at(0), 0))
			var points: PackedVector3Array = shape.points
			var area := 0.0
			var from := 0
			for to: int in shape.contours:
				for i in range(from, to + 1):
					var a := points[i]
					var b := points[from if i == to else i + 1]
					area += a.x * b.y - b.x * a.y
				from = to + 1
			assert_almost_eq(absf(area) / 2.0 / 100.0, float(spec[1]), 0.6, "%s の %s: 塗ったドットの数" % [path.get_file(), spec[0]])
			assert_eq(font.get_char_size((spec[0] as String).unicode_at(0), 24).x, 12.0, "字の幅はそのまま")

func test_the_command_buttons_use_the_pixel_font() -> void:
	var view := await _open("challenge")
	for name in ["AttackButton", "OpenSkillListButton", "DefendButton"]:
		var button := view.find_child(name, true, false) as Button
		assert_not_null(button, "%s keeps its name" % name)
		assert_true(_font_path(button).contains("PixelMplus"), "%s writes in PixelMplus" % name)

# -----------------------------------------------------------------------------
# 味方の絵は今までと同じ（2026-12-16 ユーザー「顔だけじゃなくて既存の状態と同じにしてほしい」）

func _region(control: Control) -> Rect2:
	var picture := control as TextureRect
	if picture == null or not (picture.texture is AtlasTexture):
		return Rect2()
	return (picture.texture as AtlasTexture).region

func test_the_cards_show_the_same_picture_as_before_and_keep_their_names() -> void:
	var view := await _open("challenge", ALLIES.slice(0, 4))
	for unit in view.session.battle.party:
		var uid := int(unit.id)
		var card := view.find_child("PartyRow_%d" % uid, true, false) as Control
		assert_not_null(card, "PartyRow_%d" % uid)
		for key in ["PartyRowFace_%d", "PartyRowPortrait_%d", "PartyRowName_%d", "PartyRowHP_%d", "PartyRowSP_%d", "PartyRowHPBar_%d", "PartyRowSPBar_%d", "PartyRowActive_%d", "PartyRowAwakening_%d"]:
			assert_not_null(card.find_child(key % uid, true, false), key % uid)
		var face := card.find_child("PartyRowFace_%d" % uid, true, false) as Control
		var picture := face.find_child("PartyRowPortrait_%d" % uid, true, false) as TextureRect
		assert_not_null(picture, "the frame holds the card's own picture")
		var before := RBMBattleUiKit.build_portrait(unit.character_id, 32.0, "Before")
		assert_eq(_region(picture), _region(before), "%s: the same chest-up picture as the card had before" % unit.character_id)
		assert_eq(picture.custom_minimum_size, Vector2.ONE * (view._world_battle.PX_CARD_FACE.size.x - 8.0), "fills the frame")
		before.free()

func test_the_tank_card_shows_the_same_picture_as_before() -> void:
	var view := await _open("challenge", ["tank", "hero"])
	var unit: RBMUnit = view.session.battle.party[0]
	var picture := view.find_child("PartyRowPortrait_%d" % int(unit.id), true, false) as TextureRect
	var before := RBMBattleUiKit.build_portrait("tank", 32.0, "Before")
	assert_eq(_region(picture), _region(before))
	before.free()

func test_the_turn_order_faces_are_the_same_as_before() -> void:
	var view := await _open("challenge")
	var list := view._turn_order_panel.get_node("TurnOrderList") as Control
	var checked := 0
	for row in list.get_children():
		var face := row.find_child("TurnOrderFacePortrait", true, false) as Control
		assert_not_null(face)
		var frame := face.get_parent()
		var asset := str(frame.get_meta("face_asset", ""))
		var before := RBMBattleUiKit.build_face_portrait(asset, 22.0, "Before")
		assert_eq(_region(face), _region(before), "%s: the same face as before" % asset)
		before.free()
		checked += 1
	assert_gte(checked, 5, "four allies and the boss")

# -----------------------------------------------------------------------------
# 置き方

func test_the_hud_sits_on_the_two_pixel_grid() -> void:
	var view := await _open("challenge")
	var names := ["BossPanel", "BossFace", "BossLabel", "BossHpBar", "BossTurnChip", "TurnOrderBackdrop"]
	for unit in view.session.battle.party:
		names.append("PartyRowFace_%d" % int(unit.id))
	for name in names:
		var control := view.find_child(name, true, false) as Control
		assert_not_null(control, name)
		var p := control.global_position
		assert_eq(Vector2(fposmod(p.x, 2.0), fposmod(p.y, 2.0)), Vector2.ZERO, "%s at %s is on a whole dot" % [name, p])

func test_the_turn_chip_grows_with_the_turn_and_stays_at_the_right() -> void:
	var view := await _open("challenge")
	var chip := view.find_child("BossTurnChip", true, false) as Label
	var right := chip.position.x + chip.size.x
	RBMBattlePresenter.apply_turn_chip(view, 999)
	assert_eq(chip.text, "TURN 999")
	assert_gte(chip.size.x, chip.get_minimum_size().x, "three digits fit in the same frame")
	assert_eq(chip.position.x + chip.size.x, right, "the right edge does not move")

## 作る場所の戦闘画面: 行動中の仲間が覚醒している時も、4枚のカードは同じ幅のまま（2027-01-02。英語では2つの札でそのカードが広がり、
## 狭くなったほかのカードの「Samurai (Down)」が切れていた）。入らない時は ACTIVE を省く。挑戦の画面と同じ決まり。
func test_an_awakened_active_ally_does_not_squeeze_the_other_cards() -> void:
	for locale in ["ja", "en", "zh"]:
		for party in [["tank", "hero", "healer", "samurai"], ["tank", "hero"]]:
			TranslationServer.set_locale(locale)
			var view := await _open("test", party)
			var battle: RBMBattle = view.session.battle
			var acting := int(view.session.pending_ally_id())
			for unit: RBMUnit in battle.party:
				if unit.id == acting:
					unit.awaken(2.0, 2)
				else:
					unit.hp = 0
			view.refresh()
			await wait_process_frames(3)
			var what := "%s %d人" % [locale, party.size()]
			var widths: Array = view._party_rows.get_children().map(func(c: Control): return roundi(c.size.x))
			assert_lte(widths.max() - widths.min(), 1, "%s: 同じ幅（208.5 の端数だけ） %s" % [what, widths])
			var active := view._party_rows.find_child("PartyRowActive_%d" % acting, true, false) as Control
			assert_true((view._party_rows.find_child("PartyRowAwakening_%d" % acting, true, false) as Control).visible, what)
			assert_eq(active.visible, not (locale == "en" and party.size() == 4), "%s: 入る時は ACTIVE も出す" % what)
			for unit: RBMUnit in battle.party:
				var label := view._party_rows.find_child("PartyRowName_%d" % unit.id, true, false) as Label
				var font_size := label.get_theme_font_size("font_size")
				for line in label.text.split("\n"):
					assert_lte(label.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x, label.size.x + 0.5, "%s: 「%s」が切れない" % [what, line])
			battle.party.filter(func(u: RBMUnit): return u.id == acting)[0].end_awakening()
			view.refresh()
			await wait_process_frames(2)
			assert_true((view._party_rows.find_child("PartyRowActive_%d" % acting, true, false) as Control).visible, "%s: 覚醒が解けたら ACTIVE が戻る" % what)
			view.queue_free()
			await get_tree().process_frame

func test_the_fallen_word_has_no_brackets_in_any_language() -> void:
	var words := {"ja": "戦闘不能", "en": "Down", "zh": "已倒下"}
	for locale: String in words:
		TranslationServer.set_locale(locale)
		assert_eq(FullscreenUi.fallen_word(tr("（戦闘不能）")), words[locale])

## 覚醒中の仲間が倒れたら、札は「戦闘不能」だけ（2027-01-02。挑戦の画面では「覚醒 残り2」と同じ場所に重なって、どちらも読めなかった）。
## 戦場のオーラと同じで、倒れている間は出さない。REWIND で立っている所へ戻れば、また出る。
func test_a_fallen_awakened_ally_shows_only_the_fallen_word() -> void:
	for mode in ["challenge", "test", "clear_check"]:
		var view := await _open(mode)
		var battle: RBMBattle = view.session.battle
		for unit: RBMUnit in battle.party:
			unit.awaken(2.0, 2)
		view.refresh()
		await wait_process_frames(2)
		var fallen: RBMUnit = battle.party[1]
		var tag := func(unit: RBMUnit) -> Control: return view._party_rows.find_child("PartyRowAwakening_%d" % unit.id, true, false)
		for unit: RBMUnit in battle.party:
			assert_true(tag.call(unit).visible, "%s: 覚醒中の札" % mode)
		var standing: Dictionary = battle.presentation_state().duplicate(true)
		var state := standing.duplicate(true)
		state["party"][str(fallen.id)]["hp"] = 0
		view._presenter.entry_impact.emit({"actor": "boss", "action": "none", "visual_state": state})
		for unit: RBMUnit in battle.party:
			assert_eq(tag.call(unit).visible, unit != fallen, "%s: 命中の瞬間 %s" % [mode, unit.character_id])
		var was := fallen.hp
		fallen.hp = 0
		view.refresh()
		await wait_process_frames(2)
		for unit: RBMUnit in battle.party:
			assert_eq(tag.call(unit).visible, unit != fallen, "%s: 画面の更新の後 %s" % [mode, unit.character_id])
		fallen.hp = was
		RBMBattlePresenter.apply_status_snapshot(view, standing)
		assert_true(tag.call(fallen).visible, "%s: 立っている所へ戻れば、また出る" % mode)
		view.queue_free()
		await get_tree().process_frame

func test_the_active_and_awakening_line_stays_inside_its_card_in_english() -> void:
	TranslationServer.set_locale("en")
	var view := await _open("challenge")
	var battle: RBMBattle = view.session.battle
	var unit: RBMUnit = battle.party[2]
	unit.awakened = true
	unit.awakening_turns_left = 2
	view.refresh()
	for i in range(3):
		await get_tree().process_frame
	var uid := int(unit.id)
	var card := view.find_child("PartyRow_%d" % uid, true, false) as Control
	var awakening := card.find_child("PartyRowAwakening_%d" % uid, true, false) as Control
	assert_true(awakening.visible, "the awakening tag is shown")
	var card_rect := card.get_global_rect()
	var tag_rect := awakening.get_global_rect()
	assert_lte(tag_rect.end.x, card_rect.end.x + 0.5, "the awakening tag does not run into the next card")
	var active := card.find_child("PartyRowActive_%d" % uid, true, false) as Control
	if active.visible:
		assert_lte(active.get_global_rect().end.x, tag_rect.position.x + 0.5, "ACTIVE and the tag do not overlap")

## 2026-12-26: 4人の時、けたの多い HP（「HAMALからの挑戦状」の仲間は 18000〜38000）の後ろが隣のカードの顔の下に隠れていた。
func test_long_ally_hp_stays_inside_its_card() -> void:
	var view := await _open("challenge", ["hero", "butler", "healer", "tank"])
	var ui: Object = view._world_battle
	var digits := Pixel.digits()
	for hp: int in [450, 8400, 38000, 99999]:
		for unit: RBMUnit in view.session.battle.party:
			unit.max_hp = hp
			unit.hp = hp
		view.refresh()
		await get_tree().process_frame
		for unit: RBMUnit in view.session.battle.party:
			var card := view.find_child("PartyRow_%d" % unit.id, true, false) as Control
			var stat := card.find_child("PartyRowHP_%d" % unit.id, true, false) as Label
			var bar := card.find_child("PartyRowHPBar_%d" % unit.id, true, false) as Control
			var column_w: float = card.custom_minimum_size.x - ui.PX_CARD_COLUMN_X
			var full := "%d/%d" % [hp, hp]
			assert_eq(stat.text.trim_prefix("HP ").replace(" ", ""), full, "the card holds both numbers")
			var place: Dictionary = ui.pixel_stat_place("HP", full, bar.size.x, column_w)
			var value_w := Pixel.text_width(digits, full, Pixel.DIGIT_SIZE) - Pixel.U
			var left: float = float(place["right"]) - value_w
			assert_lte(float(place["right"]), column_w, "%s ends inside the card" % full)
			assert_gte(left, Pixel.text_width(digits, "HP", Pixel.DIGIT_SIZE) + 4.0 if place["head"] else 0.0, "%s does not run over the caption or the face" % full)
			assert_eq(place["head"], hp < 10000, "the caption is left out only when there is no room")
			for now: int in [1, 77, 950, 1200]:
				if now < hp:
					assert_eq(ui.pixel_stat_place("HP", "%d/%d" % [now, hp], bar.size.x, column_w), place, "the numbers do not move while HP falls")
	assert_eq(ui.pixel_stat_place("HP", "450/450", 126.0, 134.0), {"head": true, "right": 126.0}, "usual HP still ends at the bar")
	assert_eq(ui.pixel_stat_place("HP", "38000/38000", 198.0, 208.0), {"head": true, "right": 198.0}, "three allies have room for the caption")

func test_hidden_boss_hp_stays_hidden_in_the_pixel_window() -> void:
	var view := RBMChallengeBattleView.new()
	add_child_autofree(view)
	view.size = Vector2(1280, 720)
	await get_tree().process_frame
	var hidden := RBMBattleUiKit.ALL_VISIBLE.duplicate()
	hidden["hp"] = false
	view.start_battle(_definition(), hidden, "appearance_dragon")
	for i in range(3):
		await get_tree().process_frame
	var bar := view.find_child("BossHpBar", true, false) as BossHpBar
	assert_true(bar.pixel)
	assert_false(bar.audit()["hp_visible"], "a challenge with private HP keeps it private on the pixel bar")
	assert_lte(view._boss_label.position.x + view._boss_label.size.x, bar.position.x + bar.text_left(), "the name stops before the hidden HP")

func test_window_layers_never_overlap_so_fading_stays_blue() -> void:
	# 2026-12-17: 決着の瞬間に HUD が薄れる間、窓の下に重ねた白が透けて白っぽく見えた。
	for rect in [Rect2(16, 22, 946, 80), Rect2(0, 0, 60, 26), Rect2(10, 10, 320, 500), Rect2(0, 0, 24, 14)]:
		var parts: Array = Pixel.window_parts(rect)
		var r: Rect2 = Pixel.snap(rect)
		var covered := 0.0
		var overlaps := 0
		for i in parts.size():
			var a: Rect2 = parts[i][0]
			covered += a.get_area()
			assert_almost_eq((parts[i][1] as Color).a, 1.0, 0.001, "every part is opaque by itself")
			for j in range(i + 1, parts.size()):
				if a.intersection(parts[j][0]).get_area() > 0.0:
					overlaps += 1
		assert_eq(overlaps, 0, "no part is painted over another: %s" % rect)
		# 外の四角（1ドット外まで）から、欠けた四隅の4ドットを引いた広さを、すき間なく塗っている
		assert_almost_eq(covered, r.grow(Pixel.U).get_area() - 4.0 * Pixel.U * Pixel.U, 0.01, "no gap is left: %s" % rect)

## 技の説明が、コマンドの窓の中に収まる（2026-12-24。覚醒の「効果時間：3ターン（次の自分の行動から）」が、窓の右端で切れていた）。
## 長い説明は折り返し、その分だけ高くなっても「戻る」は窓の中に残る。作る場所の戦闘画面（テストバトル）も同じ部品を使うので一緒に見る。
## 英語の時は、説明に日本語が残らない（対象の「味方全体」「味方単体（自分含む）」に英語が無かった）。
func test_every_skill_detail_stays_inside_the_command_window() -> void:
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		for mode in ["challenge", "test"]:
			for party in [["hero", "butler", "healer", "samurai"], ["tank"]]:
				var view := await _open(mode, party)
				for unit in view.session.battle.party:
					await _check_skill_details(view, unit, "%s %s" % [locale, mode])
				view.queue_free()
				await get_tree().process_frame

func _check_skill_details(view: Control, unit: RBMUnit, tag: String) -> void:
	var japanese := RegEx.create_from_string("[\\x{3040}-\\x{30ff}\\x{4e00}-\\x{9fff}]")
	var window := (view._world_battle.command_scroll as ScrollContainer).get_global_rect()
	RBMBattleUiKit.clear_children_safely(view._skill_list_panel)
	view._build_skill_list(unit)
	view._main_command_row.visible = false
	view._skill_list_panel.visible = true
	view._world_battle.update()
	for skill in unit.skills:
		view._show_skill_detail(skill)
		for i in range(4):
			await get_tree().process_frame
		window = (view._world_battle.command_scroll as ScrollContainer).get_global_rect()
		var name_tag := "%s %s" % [tag, skill.id]
		var table := view._skill_detail_label.get_node(RBMBattleUiKit.SKILL_DETAIL_TABLE) as Control
		assert_gt(table.get_child_count(), 0, "%s: sanity" % name_tag)
		if tag.begins_with("en"):
			assert_null(japanese.search(RBMBattleUiKit.skill_detail_shown_text(view._skill_detail_label)), "%s: 英語の説明に日本語が残らない" % name_tag)
		for c in table.get_children():
			var l := c as Label
			assert_lte(l.get_global_rect().end.x, window.end.x, "%s: 「%s」が窓の右端で切れない" % [name_tag, l.text])
			assert_gte(l.size.y, l.get_line_height() * l.get_line_count() - 1.0, "%s: 「%s」の全部の行が見える" % [name_tag, l.text])
		var back := view._skill_list_panel.find_child("SkillListBackButton", true, false) as Control
		assert_lte(back.get_global_rect().end.y, window.end.y, "%s: 「戻る」が窓の中に見える" % name_tag)
