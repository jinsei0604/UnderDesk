extends GutTest

## 挑戦の戦闘の終わり「テレビのエンディング」（rbm_tv_ending.gd。2026-12-17 ユーザーが動画と字の候補で決めた）の回帰テスト。
## - 素材（背景・味方・倒れた味方・全ボスの影・飾り字）がそろっている
## - 文・数字が戦闘と同じで、長い名前・英語でも窓に収まる
## - メニューのボタンは本物で、出るまで押せず、出たらテレビの絵の中に置かれて先頭にフォーカスがある
## - やり直すと元の見た目に戻る / 最初の一手で負けても登場より前に出ない / クリアチェックとテストバトルには使わない
## 戦闘の計算・乱数・保存の形には触れない（画面の表示だけを確かめる）。

const Ending = preload("res://src/bossmaker/visuals/encounter/rbm_tv_ending.gd")
const Letters = preload("res://src/bossmaker/visuals/encounter/rbm_ending_letters.gd")
const Fallen = preload("res://src/bossmaker/visuals/encounter/rbm_fallen_allies.gd")
const ResultPanel = preload("res://src/bossmaker/rbm_battle_result_panel.gd")
const Px = preload("res://src/bossmaker/rbm_battle_hud_pixel.gd")
## 木のテレビの画面の中の、終わりの絵の場所（2026-12-23 ユーザー「新しい木のテレビに合わせる」）。
const TV_SCREEN := Rect2(160, 90, 960, 540)

func after_each() -> void:
	TranslationServer.set_locale("ja")
	await get_tree().process_frame

func _definition(boss_name: String, strong: bool, party: Array) -> Dictionary:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = boss_name
	draft.appearance_id = "appearance_golem"
	draft.hp = 99999 if strong else 1
	draft.atk = 9999 if strong else 1
	draft.spd = 1
	if strong:
		var skill_id := draft.add_skill({"name": "猛攻", "type": "attack", "target": "all", "attribute": "NEUTRAL", "atk_multiplier": 100.0})
		draft.normal_actions_enabled = true
		draft.normal_action_percentages[skill_id] = 100.0
	for id in party:
		draft.add_party_character(id)
	return draft.to_definition()

## 戦って、結果が出た所まで進めた挑戦の戦闘画面。
func _finished_view(strong: bool, boss_name := "一撃のボス", party: Array = ["hero", "healer"]) -> RBMChallengeBattleView:
	var view := RBMChallengeBattleView.new()
	add_child_autofree(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	view.start_battle(_definition(boss_name, strong, party), RBMBattleUiKit.ALL_VISIBLE, "appearance_golem")
	for i in 40:
		if view.session.battle.battle_over:
			break
		view.act_attack(view.session.pending_ally_id())
	for i in 3:
		await get_tree().process_frame
	return view

func _ending(view: RBMChallengeBattleView) -> Control:
	return view._outcome_area.get("_tv")

func _jump(ending: Control, to: float) -> void:
	ending.set("t", to)
	ending.call("_apply")

# ---------------------------------------------------------------------------
# 素材

func test_every_boss_and_ally_has_a_picture() -> void:
	for kind in ["win", "lose"]:
		var sheet := load(Ending.FOLDER + kind + ".png") as Texture2D
		assert_eq(sheet.get_size(), Vector2(1280, 864), kind + ": 320×216 が16コマ（320×180 の絵の上下に、背景を18ドットずつ足した）")
	assert_not_null(load(Ending.FOLDER + "ground.png"))
	for id in RBMVisualAssets.ALLY_IDS:
		for path in Ending.picture_paths("", [id], true) + Ending.picture_paths("", [id], false):
			assert_true(ResourceLoader.exists(path), path)
	for id in RBMVisualAssets.BOSS_IDS:
		for asset in [id, RBMVisualAssets.awakened_asset_id(id)]:
			if ResourceLoader.exists(RBMVisualAssets.frame_path(asset, 0), "Texture2D"):
				var tex := load(Ending.FOLDER + "boss_%s.png" % asset) as Texture2D
				assert_not_null(tex, "負けの絵のボスの影: " + asset)
				if tex != null:
					assert_lte(tex.get_height(), 82, asset)
					assert_lte(tex.get_width(), 151, asset)

func test_the_letters_are_hand_drawn_fourteen_dots_high() -> void:
	for ch in Letters.GLYPHS:
		var rows: Array = Letters.GLYPHS[ch]
		assert_eq(rows.size(), Letters.ROWS, ch)
		for row in rows:
			assert_eq(String(row).length(), String(rows[0]).length(), ch)
	# ユーザーが選んだ候補の絵（縁と影の余白4ドットを含めて 77 と 135）と同じ幅
	assert_eq(Letters.width("CLEAR"), 77 - 8)
	assert_eq(Letters.width("GAME OVER"), 135 - 8)
	for word in ["VICTORY!", "SURVIVED!", "CLEAR", "GAME OVER"]:
		var list := Letters.row(word, Letters.BLUE, 160, 12)
		assert_eq(list.size(), word.replace(" ", "").length(), word)
	assert_eq(Ending.HITS.size(), "VICTORY!".length())
	assert_eq(Ending.HITS_SURVIVED.size(), "SURVIVED!".length())

func test_a_letter_uses_only_three_flat_colours() -> void:
	for paint in [Letters.BLUE, Letters.RED]:
		var image := Letters.letter_image("G", paint)
		var colours := {}
		for y in image.get_height():
			for x in image.get_width():
				var c := image.get_pixel(x, y)
				if c.a > 0.0:
					colours[c.to_html()] = true
		assert_eq(colours.size(), 3, "白・下の1/3・縁と影だけ")

func test_the_fallen_poses_match_the_drawings() -> void:
	for id in RBMVisualAssets.ALLY_IDS:
		assert_true(Fallen.POSES.has(id), id)
		var image := (load(RBMVisualAssets.frame_path(id, Fallen.POSES[id][0])) as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		assert_eq(Rect2(image.get_used_rect()), Fallen.POSES[id][1], id + ": 絵の見えている範囲")

## 部屋のコマ画像（木のテレビ）: 引く間のコマと、止まった所の2枚。テレビのガラスの場所が、終わりの絵の中に収まる（黒い帯が出ない）。
func test_the_wooden_tv_frames_fit_the_picture() -> void:
	assert_eq(Ending.PULL_FRAMES, int(ceilf(Ending.PULL_TIME * 60.0)) + 1, "引き終わるまでのコマがそろう")
	assert_almost_eq(Ending.pull_scale(0.0), Ending.SCALE_FULL, 0.001)
	assert_almost_eq(Ending.pull_scale((Ending.PULL_FRAMES - 1) / 60.0), Ending.SCALE_NEAR, 0.001, "最後のコマで止まっている")
	var full := Rect2(Ending.PICTURE.position - Vector2(0, Ending.ABOVE * Ending.VIEW_SCALE), Ending.FULL * Ending.VIEW_SCALE)
	for time in ["night", "day"]:
		var plates: Resource = load(Ending.PLATE_PATH % time)
		assert_not_null(plates, time)
		assert_eq(plates.frames.size(), Ending.PULL_FRAMES + 2, time + ": 引く間 ＋ 赤い月の光 ＋ 朝日の光")
		for n in [Ending.PULL_FRAMES - 1, Ending.PULL_FRAMES, Ending.PULL_FRAMES + 1]:
			var plate: Image = plates.decode(n)
			assert_eq(plate.get_size(), Vector2i(640, 360))
			var glass := Rect2i(320, 180, 0, 0)
			for y in 360:
				for x in 640:
					if plate.get_pixel(x, y).a < 0.75:
						glass = glass.expand(Vector2i(x, y)).expand(Vector2i(x + 1, y + 1))
			var tube := Rect2(glass.position * 2, glass.size * 2)
			assert_true(full.grow(8.0).encloses(tube), "%s %d: ガラス %s が絵 %s の中（はみ出しは、ガラスの縁の暗い所の8pxまで）" % [time, n, tube, full])
			assert_gt(glass.size.x * 2.0, Ending.PICTURE.size.x - 12.0, "絵の左右が枠で大きく切れない")
			assert_gt(glass.size.y * 2.0, Ending.PICTURE.size.y, "絵の上下が枠で切れない")

# ---------------------------------------------------------------------------
# 勝ち・負けの画面

func test_a_win_shows_the_boss_name_turn_and_the_two_real_buttons() -> void:
	var view := await _finished_view(false)
	assert_eq(view.session.battle.winner, "ally", "sanity")
	var ending := _ending(view)
	assert_true(ending.visible and ending.call("is_on"))
	assert_eq(ending.call("message"), "一撃のボスを たおした！")
	assert_eq(ending.call("stat_texts")[0], "撃破ターン %d" % view.session.battle.current_turn)
	assert_eq(ending.call("stat_texts").size(), 1, "勝利演出が無い時はクリアタイムを作らない")
	assert_false(view._outcome_label.visible, "見出しは絵の中の CLEAR だけ（二重に出さない）")
	for b in [view._retry_button, view._return_button]:
		assert_eq(b.mouse_filter, Control.MOUSE_FILTER_IGNORE, "メニューが出るまで押せない: " + b.text)
		assert_eq(b.focus_mode, Control.FOCUS_NONE)
	_jump(ending, ending.call("_menu_at") + Ending.WINDOW_OPEN)
	assert_true(ending.call("is_menu_ready"))
	assert_true(view._retry_button.has_focus(), "先頭の「もう一度挑戦」が選ばれている")
	for b in [view._retry_button, view._return_button]:
		assert_eq(b.mouse_filter, Control.MOUSE_FILTER_STOP)
		assert_true(TV_SCREEN.encloses(b.get_global_rect()), "テレビの絵の中: %s %s" % [b.text, b.get_global_rect()])
		assert_gte(b.size.y, 48.0, "押しやすい高さ")
	assert_lt(view._retry_button.position.y, view._return_button.position.y)
	assert_eq(view._retry_button.text, "もう一度挑戦")
	assert_eq(view._return_button.text, "挑戦一覧へ")
	# 矢印で、消えている戦闘のボタンへは行かない
	assert_eq(view._retry_button.get_node(view._retry_button.focus_neighbor_bottom), view._return_button)
	assert_eq(view._return_button.get_node(view._return_button.focus_neighbor_bottom), view._retry_button)
	view._return_button.grab_focus()
	assert_eq(ending.call("selected_row"), 1)

func test_a_defeat_shows_the_fallen_turn() -> void:
	var view := await _finished_view(true)
	assert_eq(view.session.battle.winner, "boss", "sanity")
	var ending := _ending(view)
	assert_false(ending.get("won"))
	assert_eq(ending.call("message"), "パーティは ぜんめつした……")
	assert_eq(ending.call("stat_texts")[0], "倒れたターン %d" % view.session.battle.current_turn)
	assert_eq((ending.get("info") as Dictionary).boss_asset, "golem", "月の前に立つのは戦ったボス")

func test_the_ending_plays_its_own_sounds_and_not_the_old_jingles() -> void:
	for strong in [false, true]:
		var view := await _finished_view(strong)
		var ending := _ending(view)
		_jump(ending, 20.0)
		var keys: Array = (ending.get("_se").history + ending.get("_jingle").history).map(func(h): return h[1])
		for key in ["enc:end_pull", "enc:end_window", "enc:end_type", "enc:end_set", "enc:end_lose" if strong else "enc:end_win"]:
			assert_true(keys.has(key), key)
		var audio := view.get_node_or_null("RBMAudio")
		if audio != null:
			assert_false(audio.history.has("victory") or audio.history.has("defeat"))

func test_long_names_stay_inside_the_window_in_both_languages() -> void:
	for locale in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		for name in ["あ".repeat(RBMCreatorDraft.MAX_BOSS_NAME_LENGTH), "W".repeat(RBMCreatorDraft.MAX_BOSS_NAME_LENGTH), "Queen of the Garden"]:
			for survived in [false, true]:
				var ending: Control = Ending.new()
				add_child_autofree(ending)
				var retry := Button.new()
				retry.text = tr("もう一度挑戦")
				var back := Button.new()
				back.text = tr("挑戦一覧へ")
				for b in [retry, back]:
					add_child_autofree(b)
				var buttons: Array[Button] = [retry, back]
				ending.call("start", {"won": true, "survival": survived, "boss_name": name, "turns": 99, "clear_seconds": 3599.0, "party": ["hero"]}, buttons)
				var lines: PackedStringArray = ending.get("_message")
				var box: Rect2 = ending.get("_box")
				assert_lte(lines.size(), 2, "%s %s: %s" % [locale, survived, lines])
				var small: bool = ending.get("_message_small")
				for line in lines:
					assert_lte(Px.text_width(Px.small() if small else Px.jp_regular(), line, Px.SMALL_SIZE if small else Px.JP_SIZE), box.size.x - Ending.PADDING * 2.0, line)
				assert_eq("".join(lines).replace(" ", ""), String(ending.call("message")).replace(" ", ""), "文が欠けない")
				var menu: Rect2 = ending.get("_menu_rect")
				assert_lte(menu.end.x, Ending.VIEW.x)
				assert_gt(menu.position.x, box.end.x)
				for b in buttons:
					assert_lte(Ending.ROW_TEXT_X + Px.text_width(Px.jp_regular(), b.text, Px.JP_SIZE), menu.size.x, b.text)
				ending.call("stop")

func test_wrapping_never_starts_a_line_with_punctuation() -> void:
	var font := Px.small()
	for n in range(10, 30):
		for line in Ending.wrap_text("あ".repeat(n) + "を たおした！", font, Px.SMALL_SIZE, 360.0):
			assert_false(line.begins_with("！"), line)
			assert_lte(Px.text_width(font, line, Px.SMALL_SIZE), 360.0)

func test_every_new_text_has_an_english_version() -> void:
	TranslationServer.set_locale("en")
	for key in ["%sを たおした！", "%sの もうこうを たえぬいた！", "パーティは ぜんめつした……", "倒れたターン", "撃破ターン", "クリアターン", "クリアタイム"]:
		assert_ne(tr(key), key, key)

# ---------------------------------------------------------------------------
# 元に戻る・出る時機

func test_retry_restores_the_battle_and_a_second_result_starts_clean() -> void:
	var view := await _finished_view(false)
	var ending := _ending(view)
	_jump(ending, 20.0)
	view._do_restart()
	for i in 3:
		await get_tree().process_frame
	assert_false(view._outcome_area.visible)
	assert_false(ending.visible or ending.call("is_on"))
	var hud: Control = view._battlefield_ally_row.get_meta("visual_stage").get_meta("battle_hud")
	for c in hud.get_children():
		if c is Control and str(c.name) != "OutcomeDialog":
			assert_eq((c as Control).modulate.a, 1.0, "HUD が戻る: " + str(c.name))
	for i in 20:
		if view.session.battle.battle_over:
			break
		view.act_attack(view.session.pending_ally_id())
	for i in 3:
		await get_tree().process_frame
	assert_eq(_ending(view), ending, "1つを使い回す")
	assert_true(ending.call("is_on"))
	assert_false(ending.call("is_menu_ready"), "2回目も最初から")
	assert_eq(view._retry_button.mouse_filter, Control.MOUSE_FILTER_IGNORE)

func test_a_result_waits_until_the_intro_and_the_first_action_were_shown() -> void:
	var view := await _finished_view(true)
	var director: RBMEncounterDirector = view._encounter
	view._outcome_area.visible = false
	# 登場を待っている間（ボスの最初の一手で決着していても、まだ何も見せていない）
	director.begin_battle({"boss_name": "QA", "author": "qa"})
	director._intro_wait = 0.0
	view.refresh()
	assert_true(director.is_before_opening())
	assert_false(view._outcome_area.visible, "登場の間は結果を出さない")
	director.cancel()
	view.refresh()
	assert_true(view._outcome_area.visible)

func test_fallen_allies_replace_the_standing_ones_and_go_away_on_cancel() -> void:
	var view := await _finished_view(true)
	var director: RBMEncounterDirector = view._encounter
	var stage: Control = view._battlefield_ally_row.get_meta("visual_stage")
	director.begin_battle({"boss_name": "QA", "author": "qa"})
	director.on_impact({"visual_state": view.session.battle.presentation_state()})
	var fallen := stage.get_node_or_null("FallenAllies")
	assert_not_null(fallen)
	assert_false(director.holds_outcome(), "負けは結果の画面を待たせない")
	assert_eq(fallen.get_child_count(), 2, "味方の人数だけ")
	for key in stage.get("_party_keys"):
		assert_false((stage.get("_visuals")[key] as Control).visible)
	director.on_impact({"visual_state": view.session.battle.presentation_state()})
	assert_eq(stage.find_children("FallenAllies*", "", false, false).size(), 1, "二重に作らない")
	director.cancel()
	await get_tree().process_frame
	assert_null(stage.get_node_or_null("FallenAllies"))
	for key in stage.get("_party_keys"):
		assert_true((stage.get("_visuals")[key] as Control).visible)

func test_only_the_challenge_uses_the_tv_ending() -> void:
	var challenge := RBMChallengeBattleView.new()
	add_child_autofree(challenge)
	assert_eq(challenge._outcome_area.style, ResultPanel.STYLE_TV)
	var main := RBMCreatorMain.new()
	add_child_autofree(main)
	await get_tree().process_frame
	assert_eq(main._clear_check_view._outcome_area.style, ResultPanel.STYLE_RPG, "クリアチェックは今までのまま")
	assert_eq(main._test_battle_view._outcome_area.style, ResultPanel.STYLE_CINEMATIC, "テストバトルは今までのまま")
