extends GutTest
## 行動順の行を作り直さずに使い回す（2026-12-02、行動の演出が終わって操作が戻るコマの停止の対策）。
## 使い回した行が、同じ状態から作り直した行と同じになること（今の番の移動・行動済み・戦闘不能・並べ替え・ボスの絵が
## 変わった時）と、行（文字の部品）を本当に作り直していないことを確かめる。

func _definition() -> Dictionary:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = "行動順の確認"
	draft.hp = 99999
	draft.atk = 1
	draft.spd = 1
	for id in ["hero", "butler", "healer", "samurai"]:
		draft.add_party_character(id)
	var skill_id := draft.add_skill({"name": "攻撃", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[skill_id] = 100.0
	return draft.to_definition()

func _box(box: StyleBox) -> Array:
	if box is StyleBoxFlat:
		var flat := box as StyleBoxFlat
		return ["flat", flat.bg_color, flat.border_color, flat.border_width_left, flat.border_width_top, flat.border_width_right, flat.border_width_bottom,
			flat.content_margin_left, flat.content_margin_top, flat.content_margin_right, flat.content_margin_bottom, flat.corner_radius_top_left, flat.draw_center]
	return [box.get_class() if box != null else "null"]

## 行の見た目と情報（文字・薄さ・枠・顔の額・今の番の帯・元の情報）を並べた物。
func _signature(list: Control) -> Array:
	var out: Array = []
	for child in list.get_children():
		var row := child as Control
		var content := row.get_child(0) as Control
		var parts: Array = [str(row.name), row.modulate, _box(row.get_theme_stylebox("panel")), row.get_meta("turn_order_entry"),
			bool(row.get_meta("hud_turn_current", false)), bool(row.get_meta("hud_c", false)), content.get_theme_constant("separation"), content.get_child_count()]
		for c in content.get_children():
			if c is Label:
				var label := c as Label
				parts.append([label.visible, label.text, label.tooltip_text, label.get_theme_font_size("font_size"), label.get_theme_color("font_color"),
					label.vertical_alignment, label.text_overrun_behavior, label.size_flags_horizontal, label.theme_type_variation])
			else:
				var frame := c as Control
				var face_parts: Array = [str(frame.name), _box(frame.get_theme_stylebox("panel")), frame.get_child_count()]
				for face in frame.get_children():
					var picture := face as TextureRect
					face_parts.append([str(picture.name), picture.texture is AtlasTexture])
					if picture.texture is AtlasTexture:
						var atlas := picture.texture as AtlasTexture
						face_parts.append([atlas.region, atlas.atlas.resource_path])
				parts.append(face_parts)
		out.append(parts)
	return out

func _row_ids(list: Control) -> Array:
	var ids: Array = []
	for row in list.get_children():
		ids.append(row.get_instance_id())
	return ids

## 文字の部品（▶・名前）の id。使い回しなら変わらない。
func _label_ids(list: Control) -> Dictionary:
	var ids := {}
	for row in list.get_children():
		for c in row.get_child(0).get_children():
			if c is Label:
				ids[c.get_instance_id()] = true
	return ids

func _fresh_panel(parent: Node, decorator: Variant) -> Control:
	var panel := RBMBattleUiKit.build_turn_order_panel()
	panel.set_meta("world_skip", true)
	if decorator != null:
		panel.set_meta("row_decorator", decorator)
	parent.add_child(panel)
	return panel

## 画面の飾りの無い行動順（作成の画面などと同じ部品だけ）: 使い回した行が作り直した行と同じ。
func test_reused_plain_rows_match_rebuilt_rows() -> void:
	var holder := Control.new()
	add_child_autofree(holder)
	var session := RBMChallengeSession.new(_definition(), 4242)
	var battle := session.battle
	var kept := _fresh_panel(holder, null)
	RBMBattleUiKit.refresh_turn_order_panel(kept, battle)
	var list: Control = kept.get_node("TurnOrderList")
	assert_eq(list.get_child_count(), 5, "sanity: 4 allies + boss")
	var labels := _label_ids(list)
	var states := 0
	for step in range(7):
		if step == 2:
			battle.party[1].hp = 0  # 戦闘不能（名前に「（戦闘不能）」）
		if step == 3:
			battle.party[3].spd = 999  # 次のラウンドで先頭へ（並べ替え）
		if session.is_waiting_for_ally_action():
			session.resolve_ally_action({"type": "defend"})
		RBMBattleUiKit.refresh_turn_order_panel(kept, battle)
		var rebuilt := _fresh_panel(holder, null)
		RBMBattleUiKit.refresh_turn_order_panel(rebuilt, battle)
		assert_eq(_signature(list), _signature(rebuilt.get_node("TurnOrderList")), "step %d: the kept rows look like rebuilt rows" % step)
		rebuilt.free()
		states += 1
	assert_eq(states, 7)
	var first_row := list.get_child(0) as Control
	assert_eq(str((first_row.get_meta("turn_order_entry") as Dictionary)["character_id"]), "samurai", "the faster ally moved to the top (the rows were reordered)")
	assert_eq(_label_ids(list), labels, "no text part was rebuilt (same labels, only reordered)")

## 戦闘画面（顔の額・帯・色を付ける HUD）: 使い回した行が作り直した行と同じ。ボスの絵が変わった時は顔だけ入れ替える。
func test_reused_hud_rows_match_rebuilt_rows() -> void:
	var view := RBMChallengeBattleView.new()
	add_child_autofree(view)
	view.size = Vector2(1280, 720)
	await get_tree().process_frame
	view.start_battle(_definition(), RBMBattleUiKit.ALL_VISIBLE, "appearance_dragon")
	for i in range(3):
		await get_tree().process_frame
	var panel: Control = view._turn_order_panel
	assert_true(panel.has_meta("row_decorator"), "sanity: the battle HUD decorates the turn order")
	var list: Control = panel.get_node("TurnOrderList")
	var rows := _row_ids(list)
	var labels := _label_ids(list)
	var battle: RBMBattle = view.session.battle
	var decorator: Variant = panel.get_meta("row_decorator")
	var stage = view._world_battle.stage
	var old_boss: String = str(stage._asset_ids.get("boss", ""))
	for step in range(7):
		if step == 2:
			battle.party[2].hp = 0
		if step == 3:
			battle.party[3].spd = 999
		if step == 5:
			# 覚醒などでボスの絵が変わった時（画面の更新はステージの絵を戻すので、行動順だけを直接更新する）
			stage._asset_ids["boss"] = "lion"
			RBMBattleUiKit.refresh_turn_order_panel(panel, battle)
		elif view.session.is_waiting_for_ally_action():
			view._resolve_and_refresh({"type": "defend"})
		else:
			view.refresh()
		await get_tree().process_frame
		if step == 5:
			var boss_face: TextureRect = null
			for row in list.get_children():
				if bool((row.get_meta("turn_order_entry") as Dictionary)["is_boss"]):
					boss_face = row.find_child("TurnOrderFacePortrait", true, false) as TextureRect
			assert_not_null(boss_face)
			var atlas := boss_face.texture as AtlasTexture
			assert_eq(atlas.region, RBMVisualAssets.face_region("lion", atlas.atlas.get_size()), "the boss face follows the new picture")
		var rebuilt := _fresh_panel(panel.get_parent(), decorator)
		RBMBattleUiKit.refresh_turn_order_panel(rebuilt, battle)
		assert_eq(_signature(list), _signature(rebuilt.get_node("TurnOrderList")), "step %d: the kept HUD rows look like rebuilt rows" % step)
		rebuilt.free()
	stage._asset_ids["boss"] = old_boss
	var kept_rows := _row_ids(list)
	kept_rows.sort()
	rows.sort()
	assert_eq(kept_rows, rows, "the same row nodes were kept")
	assert_eq(_label_ids(list), labels, "no text part was rebuilt")
	var current := 0
	for row in list.get_children():
		if bool(row.get_meta("hud_turn_current", false)):
			current += 1
	assert_lte(current, 1, "at most one row draws the current band")

## 人が入れ替わった時（別の戦闘・やり直しで顔ぶれが違う）は作り直す。
func test_rows_are_rebuilt_when_the_party_changes() -> void:
	var holder := Control.new()
	add_child_autofree(holder)
	var panel := _fresh_panel(holder, null)
	var first := RBMChallengeSession.new(_definition(), 1)
	RBMBattleUiKit.refresh_turn_order_panel(panel, first.battle)
	var list: Control = panel.get_node("TurnOrderList")
	var before := _row_ids(list)
	var draft_definition := _definition()
	draft_definition["party"].remove_at(3)
	var second := RBMChallengeSession.new(draft_definition, 1)
	RBMBattleUiKit.refresh_turn_order_panel(panel, second.battle)
	await get_tree().process_frame
	assert_eq(list.get_child_count(), 4, "3 allies + boss")
	for id in _row_ids(list):
		assert_false(before.has(id), "a new party gets new rows")
	var rebuilt := _fresh_panel(holder, null)
	RBMBattleUiKit.refresh_turn_order_panel(rebuilt, second.battle)
	assert_eq(_signature(list), _signature(rebuilt.get_node("TurnOrderList")))
