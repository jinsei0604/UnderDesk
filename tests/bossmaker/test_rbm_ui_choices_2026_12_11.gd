extends GutTest
## 2026-12-11 ユーザーが選んだ UI の改善（デスクトップの UI改善案_2026-12-11 の 01B・02C・03C・04B・05B）。
## 01 戦闘の味方のカードの名前は、並べ直しの途中の狭い幅で縮まない（いつも16px。長い名前だけ縮める。2026-12-14 の 03B で名前が短くなったので 15px から 16px に）。
## 02 技の一覧: 名前は左、SP は右の別の文字、左に属性の印。説明は「見出し｜値」の表。
## 03 ボス作成の BOSS PROFILE: HP・ATK・SPD は3つの枠（3桁区切り）、覚醒・弱点・耐性は2列。
## 04 オンラインの一覧を開いた時に一番上のボスを選ぶ → test_rbm_online_boss_list_view.gd
## 05 オンラインの詳細・挑戦の確認の数字の3桁区切り → test_rbm_online_boss_list_view.gd・test_rbm_challenge_flow.gd

const TEST_DIR := "user://bossmaker_test_ui_choices_2026_12_11/stages"

func before_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing(TEST_DIR)

func after_each() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing("")
	RBMLocale.set_locale("ja")
	await get_tree().process_frame

func _definition(party: Array = ["hero", "butler"]) -> Dictionary:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = "UIの確認"
	draft.hp = 99999
	draft.atk = 1
	draft.spd = 1
	for id in party:
		draft.add_party_character(str(id))
	return draft.to_definition()

func _test_battle_view(party: Array = ["hero", "butler"]) -> Control:
	var main := RBMCreatorMain.new()
	add_child_autofree(main)
	await get_tree().process_frame
	assert_true(main._test_battle_view.start(_definition(party), 1), "sanity")
	return main._test_battle_view

## 戦闘画面の味方のカードが作られるまで待つ（案Cの見た目は画面の更新で付く）
func _cards(view: Control) -> Array:
	for i in 20:
		var cards: Array = []
		for c in view._party_rows.get_children():
			if c.has_meta("hud_c") and c.has_meta("unit_id"):
				cards.append(c)
		if not cards.is_empty():
			return cards
		await get_tree().process_frame
	return []

func _btn(view: Node, node_name: String) -> Button:
	return view.find_child(node_name, true, false) as Button

# -----------------------------------------------------------------------------
# 01 味方のカードの名前

func test_a_short_card_name_stays_full_size_even_while_the_label_is_narrow() -> void:
	var view := await _test_battle_view(["hero", "butler", "healer", "samurai"])
	var ui = view._world_battle
	var checked := 0
	for card in await _cards(view):
		var label := card.find_child("PartyRowName_%d" % int(card.get_meta("unit_id")), true, false) as Label
		if label == null:
			continue
		# 並べ直しの途中（カードを作り直した直後など）の狭い幅。前はこの幅で測って縮み、戻らなかった。
		label.size.x = 30.0
		ui._apply_active()
		assert_eq(label.get_theme_font_size("font_size"), view._world_battle.NAME_SIZE, "%s: 短い名前は16pxのまま" % label.text)
		checked += 1
	assert_eq(checked, 4, "4人のカードを確かめた")

func test_a_long_card_name_still_shrinks_to_fit_the_card() -> void:
	var view := await _test_battle_view(["hero", "butler", "healer", "samurai"])
	var ui = view._world_battle
	var cards := await _cards(view)
	assert_false(cards.is_empty(), "sanity: cards are built")
	var card: Control = cards[0]
	var label := card.find_child("PartyRowName_%d" % int(card.get_meta("unit_id")), true, false) as Label
	label.text = "Extraordinarily Long Ally Name"
	ui._apply_active()
	var size := label.get_theme_font_size("font_size")
	assert_lt(size, ui.NAME_SIZE, "長い名前はカードの幅へ縮める")
	assert_gte(size, 12, "12px より小さくはしない（UI_UX §2）")

# -----------------------------------------------------------------------------
# 02 技の一覧

func test_skill_rows_show_the_name_left_the_sp_right_and_the_attribute_mark() -> void:
	var view := await _test_battle_view()
	_btn(view, "OpenSkillListButton").pressed.emit()
	await get_tree().process_frame
	var rows := 0
	for c in view._skill_list_panel.get_children():
		if not (c is Button) or not str(c.name).begins_with("SkillButton_"):
			continue
		var button := c as Button
		var sp := button.get_node_or_null(RBMBattleUiKit.SKILL_SP_LABEL) as Label
		assert_not_null(sp, "%s: SP の文字がある" % button.name)
		assert_true(sp.text.begins_with("SP "), sp.text)
		assert_eq(sp.horizontal_alignment, HORIZONTAL_ALIGNMENT_RIGHT, "SP は右に揃える")
		assert_false(button.text.contains("SP "), "名前の文字に SP を重ねない: %s" % button.text)
		assert_not_null(button.icon, "属性の印")
		var margin := (button.get_theme_stylebox("normal") as StyleBoxFlat).content_margin_right
		assert_gte(margin, 60.0, "名前は SP の手前で折り返す（右の余白）")
		rows += 1
	assert_gt(rows, 0, "sanity")

func test_a_skill_without_enough_sp_keeps_the_note_and_dims_the_sp() -> void:
	var unit := RBMUnit.new()
	unit.max_sp = 100
	unit.sp = 5
	var skill := {"id": "x", "display_name": "単体攻撃", "sp_cost": 15, "attribute": "FIRE"}
	var button := Button.new()
	add_child_autofree(button)
	RBMBattleUiKit.decorate_skill_button(button, skill, unit)
	assert_true(button.text.contains("SP不足"), button.text)
	var sp := button.get_node(RBMBattleUiKit.SKILL_SP_LABEL) as Label
	assert_eq(sp.text, "SP 15")
	assert_lt(sp.get_theme_color("font_color").a, 0.6, "押せない時の SP は薄く")
	assert_eq(RBMBattleUiKit.skill_attribute_mark("FIRE"), button.icon, "同じ色の印は使い回す")
	assert_ne(RBMBattleUiKit.skill_attribute_mark("ICE"), button.icon, "属性ごとに色が違う")

## 挑戦の戦闘画面（ドット絵の窓）を開き、who の番で SP を0にして技の一覧を開く。
func _short_of_sp_list(who: String) -> RBMChallengeBattleView:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = "UIの確認"
	draft.hp = 99999
	draft.atk = 1
	draft.spd = 1
	draft.add_party_character(who)
	var view := RBMChallengeBattleView.new()
	add_child_autofree(view)
	view.size = Vector2(1280, 720)
	await get_tree().process_frame
	view.start_battle(draft.to_definition())
	view.session.battle.party[0].sp = 0
	view.refresh()
	await get_tree().process_frame
	_btn(view, "OpenSkillListButton").pressed.emit()
	for i in 4:
		await get_tree().process_frame
	return view

## 2026-12-26: ドット絵の字は幅が広く、「（SP不足）」まで名前の後ろに書くと2〜3行に折れて、説明と「戻る」が窓の外へ出ていた。
func test_the_skill_list_stays_inside_the_window_while_sp_is_short() -> void:
	for locale: String in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		for who: String in ["hero", "butler", "healer", "tank", "samurai"]:
			var view := await _short_of_sp_list(who)
			assert_true(view._world_battle.pixel, "sanity: 挑戦はドット絵の窓")
			var panel: Control = view._skill_list_panel
			var scroll: ScrollContainer = view._world_battle.command_scroll
			var back := panel.find_child("SkillListBackButton", true, false) as Control
			var rows := panel.get_children().filter(func(c): return c is Button and str(c.name).begins_with("SkillButton_"))
			assert_gt(rows.size(), 3, "sanity")
			var short_rows := 0
			for row: Button in rows:
				var tag := "%s %s %s" % [locale, who, row.text]
				row.mouse_entered.emit()
				for i in 2:
					await get_tree().process_frame
				assert_lte(panel.get_combined_minimum_size().y, scroll.size.y, "%s: 一覧と説明と「戻る」が窓に収まる" % tag)
				assert_true(scroll.get_global_rect().grow(0.5).encloses(back.get_global_rect()), "%s: 「戻る」が見える" % tag)
				assert_eq(row.size.y, (rows[0] as Control).size.y, "%s: どの行も1行の高さ" % tag)
				if not row.disabled:
					assert_null(row.get_node_or_null("SkillNoteLabel"), "%s: SP が足りる技には出さない" % tag)
					continue
				short_rows += 1
				var font := row.get_theme_font("font")
				var style := row.get_theme_stylebox("normal")
				var name_end := style.content_margin_left + row.icon.get_width() + row.get_theme_constant("h_separation") + font.get_string_size(str(row.get_meta("px_show")), HORIZONTAL_ALIGNMENT_LEFT, -1, row.get_theme_font_size("font_size")).x
				var note := row.get_node("SkillNoteLabel") as Label
				var sp := row.get_node(RBMBattleUiKit.SKILL_SP_LABEL) as Label
				var note_end := row.size.x + note.offset_right
				var note_start := note_end - note.get_theme_font("font").get_string_size(note.text, HORIZONTAL_ALIGNMENT_LEFT, -1, note.get_theme_font_size("font_size")).x
				var sp_start := row.size.x + sp.offset_right - sp.get_theme_font("font").get_string_size(sp.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sp.get_theme_font_size("font_size")).x
				assert_eq(note.text, "Low" if locale == "en" else "不足", tag)
				assert_gte(note_start, name_end + 6.0, "%s: 名前と注意書きが離れている" % tag)
				assert_gte(sp_start, note_end + 6.0, "%s: 注意書きと SP の数が離れている" % tag)
				for skill in view.session.battle.party[0].skills:
					if str(row.name) == "SkillButton_%s" % skill["id"]:
						assert_eq(sp.text.trim_prefix("SP "), str(int(skill["sp_cost"])), "%s: 必要な SP の数は残す" % tag)
			assert_gt(short_rows, 0, "sanity")

## 戦闘画面の右下と同じ形（スクロールの中に技のボタン・説明・戻る）。説明の枠は案Cの見た目（inner、14px）。
func _skill_list(width: float, height: float) -> Dictionary:
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(width, height)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child_autofree(scroll)
	var panel := VBoxContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(panel)
	for i in 3:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 44)
		panel.add_child(b)
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_stylebox_override("normal", preload("res://src/bossmaker/rbm_battle_hud_style.gd").inner())
	label.add_theme_font_size_override("font_size", 14)
	panel.add_child(label)
	await get_tree().process_frame
	return {"scroll": scroll, "panel": panel, "label": label}

func test_the_detail_is_a_key_value_table_under_the_skill_name() -> void:
	var ui := await _skill_list(330.0, 600.0)
	var label: Label = ui.label
	var skill := {"id": "butler_ice_bolt", "display_name": "氷属性単体魔法", "sp_cost": 15, "target": "boss", "attribute": "ICE", "atk_multiplier": 1.5}
	RBMBattleUiKit.show_skill_detail(label, skill)
	for i in 4:
		await get_tree().process_frame
	assert_eq(label.text, "氷属性単体魔法", "label の文字は技の名前だけ")
	var table := label.get_node(RBMBattleUiKit.SKILL_DETAIL_TABLE) as Control
	var keys: Array[String] = []
	var values: Array[String] = []
	var key_x := -1.0
	for c in table.get_children():
		var l := c as Label
		if l.get_theme_font_size("font_size") == 13:
			keys.append(l.text)
			key_x = l.position.x
		else:
			values.append(l.text)
	assert_true(keys.has("消費SP"), str(keys))
	assert_true(keys.has("対象"), str(keys))
	assert_true(keys.has("属性"), str(keys))
	assert_true(values.has("15"), str(values))
	assert_true(values.has("氷"), str(values))
	assert_eq(key_x, 0.0, "見出しは左の列")
	assert_gte(label.custom_minimum_size.y, table.position.y + table.size.y, "label の高さに表が入る")
	assert_true(label.get_global_rect().encloses(table.get_global_rect()), "表は説明の枠の中: %s / %s" % [label.get_global_rect(), table.get_global_rect()])
	var scroll: ScrollContainer = ui.scroll
	assert_lte(label.get_global_rect().end.x, scroll.get_global_rect().end.x + 0.5, "説明の枠は一覧の幅を超えない")

func test_english_detail_lines_split_on_the_colon() -> void:
	assert_eq(RBMBattleUiKit.split_detail_line("消費SP：15"), PackedStringArray(["消費SP", "：", "15"]))
	assert_eq(RBMBattleUiKit.split_detail_line("SP Cost: 15"), PackedStringArray(["SP Cost", ": ", "15"]))
	assert_eq(RBMBattleUiKit.split_detail_line("Effect: ATK ×1.5"), PackedStringArray(["Effect", ": ", "ATK ×1.5"]))
	assert_eq(RBMBattleUiKit.split_detail_line("区切りの無い説明"), PackedStringArray(["", "", "区切りの無い説明"]))

# -----------------------------------------------------------------------------
# 03 BOSS PROFILE

func _profile(draft: RBMCreatorDraft, hide_core := false) -> Control:
	var panel := RBMCreatorUiKit.BossProfilePanel.new()
	panel.size = Vector2(304, 900)
	add_child_autofree(panel)
	await get_tree().process_frame
	panel.update(draft, hide_core)
	await get_tree().process_frame
	return panel

func _text(panel: Node, node_name: String) -> String:
	var l := panel.find_child(node_name, true, false) as Label
	return l.text if l != null else "<none>"

func test_the_profile_shows_hp_atk_spd_in_three_tiles_with_separators() -> void:
	var draft := RBMCreatorDraft.new()
	draft.hp = 12000
	draft.atk = 150
	draft.spd = 90
	draft.weak_attributes = ["ICE"]
	var panel := await _profile(draft)
	assert_eq(_text(panel, "BossProfileHpLabel"), "12,000")
	assert_eq(_text(panel, "BossProfileAtkLabel"), "150")
	assert_eq(_text(panel, "BossProfileSpdLabel"), "90")
	assert_eq(_text(panel, "BossProfileHpCaption"), "HP")
	var tiles := panel.find_child("BossProfileStatTiles", true, false) as HBoxContainer
	assert_eq(tiles.get_child_count(), 3, "3つの枠")
	assert_eq(_text(panel, "BossProfileAwakeningKey"), "覚醒")
	assert_eq(_text(panel, "BossProfileAwakeningLabel"), "なし")
	assert_eq(_text(panel, "BossProfileWeakKey"), "弱点")
	assert_eq(_text(panel, "BossProfileWeakLabel"), "氷")
	assert_eq(_text(panel, "BossProfileResistKey"), "耐性")
	assert_eq(_text(panel, "BossProfileResistLabel"), "なし")
	var hp := panel.find_child("BossProfileHpLabel", true, false) as Label
	var tile := panel.find_child("BossProfileHpTile", true, false) as Control
	assert_true(tile.get_global_rect().encloses(hp.get_global_rect()), "数字は枠の中")
	assert_true((panel.find_child("BossProfileHpTile", true, false) as Control).has_meta("world_styles"), "作成画面の枠の差し替えを受けない")

func test_the_profile_keys_follow_the_language() -> void:
	RBMLocale.set_locale("en")
	var draft := RBMCreatorDraft.new()
	draft.resist_attributes = ["FIRE", "ICE"]
	var panel := await _profile(draft)
	assert_eq(_text(panel, "BossProfileAwakeningKey"), "Awakening")
	assert_eq(_text(panel, "BossProfileWeakKey"), "Weak")
	assert_eq(_text(panel, "BossProfileResistKey"), "Resist")
	assert_eq(_text(panel, "BossProfileWeakLabel"), "None")
	assert_true(_text(panel, "BossProfileResistLabel").contains(","), "2つ以上は「, 」でつなぐ")

func test_editing_stats_hides_the_tiles_and_weak_resist_but_keeps_awakening() -> void:
	var draft := RBMCreatorDraft.new()
	var panel := await _profile(draft, true)
	assert_false((panel.find_child("BossProfileStatTiles", true, false) as Control).visible)
	for n in ["BossProfileWeakKey", "BossProfileWeakLabel", "BossProfileResistKey", "BossProfileResistLabel"]:
		assert_false((panel.find_child(n, true, false) as Control).visible, n)
	for n in ["BossProfileAwakeningKey", "BossProfileAwakeningLabel"]:
		assert_true((panel.find_child(n, true, false) as Control).visible, n)
	panel.update(draft, false)
	assert_true((panel.find_child("BossProfileStatTiles", true, false) as Control).visible)
	assert_true((panel.find_child("BossProfileWeakLabel", true, false) as Control).visible)

# -----------------------------------------------------------------------------
# 見切れの直し（同じ日の依頼「文字とか数字が見切れてる所を全部直そう」）

const K := preload("res://src/bossmaker/creator/rbm_party_roster_kit.gd")

func _font_label() -> Label:
	var l := Label.new()
	add_child_autofree(l)
	return l

func test_skill_names_joined_with_dots_break_only_between_names() -> void:
	var probe := _font_label()
	await get_tree().process_frame
	var font := probe.get_theme_font("font")
	var names := ["単体攻撃", "全体攻撃", "炎属性高威力単体攻撃", "防御"]
	var joined: Array[String] = []
	for n in names:
		joined.append(K.no_break(n))
	var text := "ほかの技：" + "・".join(joined)
	assert_eq(text.replace("⁠", ""), "ほかの技：" + "・".join(names), "見える文字は同じ")
	assert_eq(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, font.get_string_size(text.replace("⁠", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, "幅も同じ")
	var longest := font.get_string_size("炎属性高威力単体攻撃・", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var widths_checked := 0
	for w in range(int(ceilf(longest)) + 2, 420, 7):
		var lines: PackedStringArray = K._wrapped_lines(text, font, 13, float(w))
		for i in range(lines.size() - 1):
			var line := lines[i].replace("⁠", "").strip_edges()
			assert_true(line.ends_with("・") or line.ends_with("："), "幅 %d で名前の途中で折り返した: %s" % [w, lines])
		widths_checked += 1
	assert_gt(widths_checked, 10)
	assert_eq(K.no_break("Fire Slash"), "F⁠i⁠r⁠e Slash".replace("Slash", "S⁠l⁠a⁠s⁠h"), "英語は空白で折り返せる")

func test_a_wrapped_description_does_not_end_with_one_or_two_lonely_characters() -> void:
	var probe := _font_label()
	await get_tree().process_frame
	var font := probe.get_theme_font("font")
	var text := "いかなる攻撃にも怯まず、仲間を守りながら最後まで粘り強く攻め続ける。"
	# 最後の行が1〜2文字になる幅を探す
	var orphan_width := -1
	for w in range(120, 420):
		var lines: PackedStringArray = K._wrapped_lines(text, font, 14, float(w))
		if lines.size() >= 2 and lines[lines.size() - 1].strip_edges().length() <= 2:
			orphan_width = w
			break
	assert_gt(orphan_width, 0, "最後の行が短くなる幅がある（前提）")
	var before: PackedStringArray = K._wrapped_lines(text, font, 14, float(orphan_width))
	var parent := Control.new()
	add_child_autofree(parent)
	var label := K.wrap_label(parent, text, Rect2(0, 0, orphan_width, 80), 14, Color.WHITE, "OrphanCheck")
	await get_tree().process_frame
	var box := label.get_theme_stylebox("normal")
	var inner := label.size.x - (box.content_margin_right if box != null and box.content_margin_right > 0.0 else 0.0)
	assert_lt(inner, float(orphan_width), "折り返す幅を少し狭める")
	var after: PackedStringArray = K._wrapped_lines(text, font, 14, inner)
	assert_eq(after.size(), before.size(), "行の数は同じ")
	assert_gt(after[after.size() - 1].strip_edges().length(), 2, "最後の行は3文字以上: %s" % [after])
	assert_eq(label.text, text, "文字は変えない")

func test_scroll_bars_that_hide_content_are_visible() -> void:
	var panel := await _profile(RBMCreatorDraft.new())
	var profile_scroll := panel.find_child("BossProfileScroll", true, false) as ScrollContainer
	# 幅はオンラインの一覧などと同じ細いバー（2px）。前は0で見えなかった
	assert_gte(profile_scroll.get_v_scroll_bar().get_minimum_size().x, 2.0, "BOSS PROFILE のバーに幅がある")
	var main := RBMCreatorMain.new()
	add_child_autofree(main)
	await get_tree().process_frame
	var outer := main.find_child("SummaryOuter", true, false) as Control
	assert_not_null(outer, "最終確認の画面")
	# 2026-12-21: 最終確認は1画面に収まる作り（試作 16）。中にスクロールがあるなら、バーに幅があること。
	for node in outer.find_children("*", "ScrollContainer", true, false):
		var summary_scroll := node as ScrollContainer
		if summary_scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			assert_gte(summary_scroll.get_v_scroll_bar().get_minimum_size().x, 2.0, "最終確認の %s のバーに幅がある" % summary_scroll.name)
	var view := await _test_battle_view()
	for i in 6:
		await get_tree().process_frame
	var rewind := view._rewind_list.get_parent() as ScrollContainer
	assert_not_null(rewind)
	assert_gte(rewind.get_v_scroll_bar().get_minimum_size().x, 2.0, "REWIND の欄のバーに幅がある")
