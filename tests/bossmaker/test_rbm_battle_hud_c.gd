extends GutTest
## 戦闘画面の HUD（案C、2026-10-23 ユーザーが採用。rbm_fullscreen_battle_ui.gd・rbm_battle_hud_style.gd）。
## 行動順のボスの顔の写真が顔を切り出していること、味方のカードの文字（HP・SP の数値）は今までどおり、行動中の味方の札。
## 2026-12-14 にユーザーが選んだ配置（01C・02C・03B・05B）: 上の段は ボスの欄（右上に TURN の札）・行動順の顔の横の並び・
## 右の列（戦闘の速さ、その下に LOG とメニュー）の3つ。最新の行動の欄は出さず、技の名前の帯（test_rbm_battle_ui_2026_12_14.gd）に
## した。表示専用で、戦闘の状態を変えないことも確かめる。

func _definition(party: Array = ["hero", "butler", "healer", "samurai"]) -> Dictionary:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = "HUDの確認"
	draft.hp = 5000
	draft.atk = 30
	draft.spd = 1
	for id in party:
		draft.add_party_character(id)
	var skill_id := draft.add_skill({"name": "攻撃", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[skill_id] = 100.0
	return draft.to_definition()

func _view(party: Array = ["hero", "butler", "healer", "samurai"]) -> RBMChallengeBattleView:
	var view := RBMChallengeBattleView.new()
	add_child_autofree(view)
	view.size = Vector2(1280, 720)
	await get_tree().process_frame
	view.start_battle(_definition(party), RBMBattleUiKit.ALL_VISIBLE, "appearance_dragon")
	for i in range(3):
		await get_tree().process_frame
	return view

func _rect(c: Control) -> Rect2:
	return c.get_global_rect()

func _row_text(row: Control) -> String:
	var parts: Array[String] = []
	for child in row.get_child(0).get_children():
		if child is Label:
			parts.append((child as Label).text)
	return "".join(parts)

## 2026-10-23 ユーザーの指定「ボスの行動順にある写真はちゃんと顔が映るように」: ボスの行は FACE_REGIONS の顔の範囲を切り出す。
func test_the_turn_order_shows_the_boss_face() -> void:
	var view := await _view()
	var list: Control = view._turn_order_panel.get_node("TurnOrderList")
	assert_eq(list.get_child_count(), 5, "sanity: 4 allies + boss")
	var boss_rows := 0
	for row in list.get_children():
		var entry: Dictionary = row.get_meta("turn_order_entry")
		var face := row.find_child("TurnOrderFacePortrait", true, false) as TextureRect
		assert_not_null(face, "every row has a face picture")
		if not bool(entry["is_boss"]):
			continue
		boss_rows += 1
		assert_true(face.texture is AtlasTexture, "the boss picture is cut out")
		var atlas := face.texture as AtlasTexture
		assert_eq(atlas.region, RBMVisualAssets.face_region("dragon", atlas.atlas.get_size()), "cut at the dragon's face (FACE_REGIONS)")
	assert_eq(boss_rows, 1)
	# 行の文字（▶ と名前）は今までどおり（▶ は見せず、帯と右の ▶ で示す）
	var current := list.get_child(0) as Control
	assert_true(_row_text(current).begins_with("▶"), "the current row still starts with ▶: %s" % _row_text(current))

func test_every_boss_face_is_inside_its_picture() -> void:
	for asset_id in RBMVisualAssets.FACE_REGIONS:
		var texture := RBMVisualAssets.texture(asset_id)
		assert_not_null(texture, "%s has a picture" % asset_id)
		if texture == null:
			continue
		var region := RBMVisualAssets.face_region(asset_id, texture.get_size())
		assert_true(region.has_area(), "%s has a face" % asset_id)
		assert_true(Rect2(Vector2.ZERO, texture.get_size()).encloses(region), "%s face inside the picture" % asset_id)
		assert_almost_eq(region.size.x, region.size.y, 1.0, "%s face is square (not stretched in the 22px frame)" % asset_id)
	assert_eq(RBMVisualAssets.face_region("hero", Vector2(512, 512)), Rect2(), "allies keep the usual portrait cut")

## 2026-12-14 ユーザーの決定（01C・05B と「倍速のボタンを画面に合った大きさに」）: 右上の列は、戦闘の速さが列の幅いっぱい、その下に
## LOG とメニュー。3つの欄（ボス・行動順・右の列）の高さはそろえる。やり直す・やめるはメニューの中。
func test_the_top_row_is_boss_turn_order_and_side_column() -> void:
	var view := await _view()
	var screen := Rect2(0, 0, 1280, 720)
	var boss := _rect(view.find_child("BossPanel", true, false))
	var order := _rect(view.find_child("TurnOrderBackdrop", true, false))
	var speed := _rect(view.find_child("BattleSpeedButton", true, false))
	var log_button := _rect(view.find_child("LogButton", true, false))
	var menu := _rect(view.find_child("BattleMenuButton", true, false))
	for r in [boss, order, speed, log_button, menu]:
		assert_true(screen.encloses(r), "on screen: %s" % r)
	assert_true(order.encloses(_rect(view._turn_order_panel)), "the faces are inside the turn order panel")
	assert_lte(boss.end.x, order.position.x, "boss, then turn order")
	assert_lte(order.end.x, speed.position.x, "then the side column")
	assert_eq(speed.position.x, log_button.position.x, "the side column starts at one edge")
	assert_eq(speed.end.x, menu.end.x, "and ends at one edge: the speed button fills the column")
	assert_lte(speed.end.y, log_button.position.y, "LOG under the speed button")
	assert_lte(log_button.end.x, menu.position.x, "LOG on the left, the menu on the right")
	assert_eq(log_button.position.y, menu.position.y, "one row")
	assert_eq(log_button.size.y, menu.size.y)
	assert_almost_eq(speed.size.y, log_button.size.y, 1.0, "the speed button is as tall as the others")
	for r in [order, Rect2(speed.position, Vector2(speed.size.x, menu.end.y - speed.position.y))]:
		assert_almost_eq(r.position.y, boss.position.y, 1.0, "the three blocks share one top")
		assert_almost_eq(r.end.y, boss.end.y, 1.0, "and one bottom")
	# 技の一覧を開いても、コマンドの欄は右の列の下
	view._open_skill_list()
	await get_tree().process_frame
	await get_tree().process_frame
	var command := view.find_child("CommandBackdrop", true, false) as Control
	assert_gt(_rect(command).position.y, menu.end.y, "the skill list stays below LOG and the menu")
	assert_false(_rect(view._world_battle.command_scroll).intersects(menu))

func test_party_cards_keep_their_texts_and_mark_the_active_ally() -> void:
	var view := await _view()
	var battle := view.session.battle
	var pending := int(view.session.pending_ally_id())
	assert_gte(pending, 0, "sanity: waiting for an ally")
	for unit in battle.party:
		var card := view._party_rows.find_child("PartyRow_%d" % unit.id, true, false) as Control
		assert_not_null(card)
		assert_eq((card.find_child("PartyRowHP_%d" % unit.id, true, false) as Label).text, "HP %d / %d" % [unit.hp, unit.max_hp], "the HP text is unchanged")
		assert_eq((card.find_child("PartyRowSP_%d" % unit.id, true, false) as Label).text, "SP %d / %d" % [unit.sp, unit.max_sp])
		assert_true((card.find_child("PartyRowName_%d" % unit.id, true, false) as Label).text.contains(RBMPartyRosterKit.card_name(unit.character_id, unit.display_name)), "the short name (03B); the attribute is the mark beside it")
		var chip := card.find_child("PartyRowActive_%d" % unit.id, true, false) as Control
		assert_not_null(chip, "each card has an ACTIVE tag")
		assert_eq(chip.visible, unit.id == pending, "only the ally choosing a command is ACTIVE")
	assert_eq(view.find_child("CommandActorName", true, false).text, tr(RBMBattleUiKit.unit_by_id(battle, pending).display_name), "the command panel names the ally")
	assert_true(Rect2(0, 0, 1280, 720).encloses(_rect(view._party_rows)))
	assert_true(_rect(view.find_child("PartyPanel", true, false)).encloses(_rect(view._party_rows)))
	# 行動すると次の味方が ACTIVE になる（HP の文字の同期は presenter のまま）
	view.act_attack(pending)
	for i in range(3):
		await get_tree().process_frame
	var next := int(view.session.pending_ally_id())
	if next >= 0 and next != pending:
		assert_true(view._party_rows.find_child("PartyRowActive_%d" % next, true, false).visible)
		assert_false(view._party_rows.find_child("PartyRowActive_%d" % pending, true, false).visible)

## 最新の行動と結果の欄は出さない（2026-12-14 ユーザーの決定 02C）。文字は今までどおり入る（中身の記録）ので、結果は帯・数字・ログで読む。
func test_the_latest_info_is_kept_but_not_shown() -> void:
	var view := await _view()
	assert_null(view.find_child("LatestInfoBackdrop", true, false), "no frame over the battlefield")
	view._log_label.text = "竜：炎のブレス\n炎属性・勇者 に 28 ダメージ"
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(view._log_label.is_visible_in_tree(), "the old message area is never shown")

func test_the_hud_is_display_only() -> void:
	var view := await _view()
	var before: Dictionary = view.session.battle.snapshot().duplicate(true)
	view._world_battle.update()
	view._world_battle._apply_style()
	await get_tree().process_frame
	assert_eq(view.session.battle.snapshot(), before)
