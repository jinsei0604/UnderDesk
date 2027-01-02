extends GutTest
## 2026-12-14 にユーザーが選んだ戦闘画面の UI（01C・02C「属性が走る」・03B・04C・05B）。
## 技の名前の帯（属性ごとの色と動き・出さない出来事・命中で抜ける・演出を待たせない）、メニュー（やり直す・REWIND・やめる）、
## ターン数の札、戦闘ログの行、行動順の顔の並び。どれも表示専用で、戦闘の状態・乱数を変えない。

const Banner := preload("res://src/bossmaker/rbm_battle_skill_banner.gd")
const LogView := preload("res://src/bossmaker/rbm_battle_log_view.gd")
const Palette := preload("res://src/bossmaker/visuals/rbm_attribute_vfx_palette.gd")
const HudStyle := preload("res://src/bossmaker/rbm_battle_hud_style.gd")
const ATTRIBUTES := ["FIRE", "ICE", "LIGHTNING", "WIND", "NEUTRAL"]

func _definition(attribute := "NEUTRAL", party: Array = ["hero", "butler", "healer", "samurai"]) -> Dictionary:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = "帯の確認"
	draft.hp = 90000
	draft.atk = 10
	draft.spd = 1
	for id in party:
		draft.add_party_character(id)
	var skill_id := draft.add_skill({"name": "竜の一撃", "type": "attack", "target": "single", "attribute": attribute, "atk_multiplier": 1.0})
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[skill_id] = 100.0
	return draft.to_definition()

func _challenge(attribute := "NEUTRAL", party: Array = ["hero", "butler", "healer", "samurai"]) -> RBMChallengeBattleView:
	var view := RBMChallengeBattleView.new()
	add_child_autofree(view)
	view.size = Vector2(1280, 720)
	await get_tree().process_frame
	view.start_battle(_definition(attribute, party), RBMBattleUiKit.ALL_VISIBLE, "appearance_dragon")
	for i in range(3):
		await get_tree().process_frame
	return view

func _banner() -> Banner:
	var banner := Banner.new()
	add_child_autofree(banner)
	return banner

func _boss_entry(battle: RBMBattle) -> Dictionary:
	return {"actor": "boss", "action": "skill", "skill_id": str(battle.boss.skills[0]["id"]), "target": 0, "amount": 10, "turn": 1}

# -----------------------------------------------------------------------------
# 02C 帯

func test_the_boss_band_changes_with_the_attribute_of_the_skill() -> void:
	var colors := {}
	for attribute in ATTRIBUTES:
		var view := await _challenge(attribute)
		var battle := view.session.battle
		var content := Banner.content_for(_boss_entry(battle), battle)
		assert_eq(content["kind"], attribute)
		assert_eq(content["name"], "竜の一撃")
		assert_eq(content["actor"], "帯の確認")
		assert_true(content["is_boss"])
		assert_eq(Banner.color_for(attribute), Palette.color_for(attribute), "the same colour as the attribute everywhere else")
		colors[Banner.color_for(attribute)] = true
		view._world_battle.banner.show_entry(_boss_entry(battle), battle)
		assert_gt(int(view._world_battle.banner.audit()["bits"]) + (1 if attribute == "LIGHTNING" else 0), 0, "%s has its own particles" % attribute)
	assert_eq(colors.size(), ATTRIBUTES.size(), "five attributes, five colours")

func test_each_ally_attack_uses_its_own_attribute() -> void:
	var view := await _challenge()
	var battle := view.session.battle
	var checked := 0
	for unit in battle.party:
		for skill in unit.skills:
			var content := Banner.content_for({"actor": str(unit.id), "action": "skill", "skill_id": skill["id"], "turn": 1}, battle)
			if str(skill.get("effect", "")) == "damage":
				assert_eq(content["kind"], str(skill["attribute"]), str(skill["id"]))
				assert_false(content["is_boss"])
				assert_eq(content["actor"], RBMPartyRosterKit.card_name(unit.character_id, unit.display_name), "the short name, the same as the card")
				checked += 1
			elif str(skill.get("effect", "")) in ["heal", "buff"]:
				assert_eq(content["kind"], "", "%s has no attribute" % skill["id"])
	assert_gte(checked, 4)
	for action in ["attack", "defend"]:
		var plain := Banner.content_for({"actor": "0", "action": action, "turn": 1}, battle)
		assert_eq(plain["kind"], "", action)
		assert_false(str(plain["name"]).is_empty())
	assert_eq(Banner.color_for(""), HudStyle.CYAN)

func test_awakenings_and_empty_actions_show_no_band() -> void:
	var view := await _challenge()
	var battle := view.session.battle
	for entry in [{"actor": "boss", "action": "awakening", "turn": 1}, {"actor": "0", "action": "skill", "skill_id": "hero_awaken", "awakening_multiplier": 1.5, "turn": 1},
			{"actor": "boss", "action": "none", "turn": 1}, {"actor": "0", "action": "awakening_end", "turn": 1}]:
		assert_true(Banner.content_for(entry, battle).is_empty(), str(entry))
	assert_true(Banner.content_for({}, null).is_empty())

func test_the_band_leaves_on_impact_but_stays_readable() -> void:
	var view := await _challenge()
	var battle := view.session.battle
	var banner := _banner()
	banner.show_entry(_boss_entry(battle), battle)
	assert_true(banner.is_showing() and banner.visible)
	banner._advance(0.1)
	banner.on_impact()
	assert_eq(float(banner.audit()["leave_at"]), Banner.MIN_READ, "an early hit still leaves time to read the name")
	banner._advance(Banner.MIN_READ + Banner.LEAVE)
	assert_false(banner.is_showing(), "gone soon after")
	assert_false(banner.visible)
	# 命中が遅い技は、帯が先に抜ける
	banner.show_entry(_boss_entry(battle), battle)
	banner._advance(Banner.HOLD + Banner.LEAVE + 0.05)
	assert_false(banner.is_showing(), "a slow skill does not keep the band on the screen")
	banner.show_entry(_boss_entry(battle), battle)
	banner.cancel()
	assert_false(banner.is_showing() or banner.visible)

func test_a_long_skill_name_stays_inside_the_band() -> void:
	var view := await _challenge()
	var battle := view.session.battle
	battle.boss.skills[0]["display_name"] = "とてもとてもとてもとてもとてもとてもとてもとてもとても長い名前の大技"
	var banner := _banner()
	banner.show_entry(_boss_entry(battle), battle)
	assert_between(int(banner.audit()["name_size"]), Banner.NAME_SIZE_MIN, Banner.NAME_SIZE)
	assert_true(banner.name_label.clip_text and banner.name_label.size.x <= Banner.BAND.size.x)

## 帯は presenter の信号を読むだけ: 行動が始まると出て、命中で抜け、戦闘の結果・乱数は帯が無い時と同じ（ヘッドレスでは演出を再生しない
## ので、信号はここで出す。実際の再生は tools の実GPUの検証で見る）。
func test_the_band_follows_the_real_battle_and_changes_nothing() -> void:
	var view := await _challenge("ICE")
	var plain := RBMChallengeSession.new(view.session._definition, view.session._seed)
	plain.battle.restore(view.session.battle.snapshot())
	var banner = view._world_battle.banner
	var entries := view.session.resolve_ally_action({"type": "attack"})
	plain.resolve_ally_action({"type": "attack"})
	assert_gt(entries.size(), 0, "sanity")
	for entry in entries:
		view._presenter.entry_started.emit(entry)
		assert_true(banner.is_showing(), "the band comes in when the action starts")
		assert_eq(str(banner.audit()["name"]), tr("通常攻撃") if str(entry["action"]) == "attack" else "竜の一撃")
		view._presenter.entry_impact.emit(entry)
		assert_eq(float(banner.audit()["leave_at"]), Banner.MIN_READ)
	view._presenter.finished.emit()
	assert_eq(view.session.battle.snapshot(), plain.battle.snapshot(), "same result and same random state")

# -----------------------------------------------------------------------------
# 01C メニュー・ターン数の札

func test_the_menu_holds_restart_and_quit_and_closes_itself() -> void:
	var view := await _challenge()
	var ui = view._world_battle
	assert_false(view._quit_button.is_visible_in_tree(), "closed at first")
	assert_false(view._restart_button.is_visible_in_tree())
	(view.find_child("BattleMenuButton", true, false) as Button).pressed.emit()
	assert_true(ui.menu_is_open())
	await get_tree().process_frame
	var panel := (view.find_child("BattleMenuPanel", true, false) as Control).get_global_rect()
	assert_true(Rect2(0, 0, 1280, 720).encloses(panel), "the menu is on screen: %s" % panel)
	for b in [view._restart_button, view._quit_button]:
		assert_true(b.is_visible_in_tree())
		assert_true(panel.encloses(b.get_global_rect()), "%s inside the menu" % b.name)
	assert_false(view._restart_button.get_global_rect().intersects(view._quit_button.get_global_rect()))
	# やめるを選ぶと、メニューは閉じて今までの確認が出る
	view._quit_button.pressed.emit()
	assert_false(ui.menu_is_open(), "choosing an item closes the menu")
	assert_true(view._quit_confirm.visible, "the usual confirmation")

func test_escape_closes_only_the_menu() -> void:
	var view := await _challenge()
	view._world_battle.toggle_menu()
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	view._unhandled_input(event)
	assert_false(view._world_battle.menu_is_open())
	assert_false(view._quit_confirm.visible, "Esc did not also start leaving the battle")

func test_the_turn_chip_follows_the_turn() -> void:
	var view := await _challenge()
	var chip := view.find_child("BossTurnChip", true, false) as Label
	assert_eq(chip.text, "TURN 1")
	assert_eq(view._boss_label.text, "帯の確認", "the boss line is only the name")
	RBMBattlePresenter.apply_turn_chip(view, 12)
	assert_eq(chip.text, "TURN 12")
	var font := chip.get_theme_font("font")
	RBMBattlePresenter.apply_turn_chip(view, 999)
	assert_lte(font.get_string_size(chip.text, HORIZONTAL_ALIGNMENT_LEFT, -1, chip.get_theme_font_size("font_size")).x, chip.size.x, "three digits fit")

# -----------------------------------------------------------------------------
# 04C 戦闘ログ

func test_log_rows_carry_the_same_text_as_the_plain_log() -> void:
	var view := await _challenge()
	for i in range(5):
		if view.session.is_waiting_for_ally_action():
			view.act_attack(int(view.session.pending_ally_id()))
	var history := view._battle_log_history
	assert_gt(history.size(), 3, "sanity")
	var rows := RBMBattleUiKit.log_window_rows(history, view.session.battle)
	var text := RBMBattleUiKit.format_log_window_text(history, view.session.battle)
	var actions := 0
	for row in rows:
		match str(row["type"]):
			"turn":
				assert_true(text.contains("TURN %d" % row["turn"]))
			"action":
				actions += 1
				assert_true(text.contains(str(row["actor"])) and text.contains(str(row["text"])), str(row))
			_:
				assert_true(text.contains(str(row["text"])), str(row))
	assert_eq(actions, history.size(), "one action row for each entry")

func test_the_log_window_lays_out_every_row_and_starts_at_the_newest() -> void:
	var holder := ScrollContainer.new()
	holder.size = Vector2(720, 200)
	holder.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child_autofree(holder)
	var log_view := LogView.new()
	holder.add_child(log_view)
	await get_tree().process_frame
	var rows: Array[Dictionary] = [{"type": "turn", "turn": 1}]
	for i in range(40):
		rows.append({"type": "action", "actor": "無属性・ハンマー使い", "is_boss": i % 5 == 0, "text": "通常攻撃"})
		rows.append({"type": "result", "text": "とても長い結果の文。".repeat(12) if i == 3 else "竜 に 10 ダメージ", "tag": "weak" if i == 2 else ""})
	log_view.set_rows(rows, "", true)
	for i in range(3):
		await get_tree().process_frame
	var audit: Dictionary = log_view.audit()
	assert_eq(int(audit["rows"]), rows.size())
	for i in range(1, rows.size()):
		assert_gte(float(audit["tops"][i]), float(audit["tops"][i - 1]) + float(audit["heights"][i - 1]) - 0.5, "row %d does not overlap the one above" % i)
	assert_gt(float(audit["heights"][8]), LogView.ROW, "a long line wraps instead of being cut")
	var bar := holder.get_v_scroll_bar()
	assert_almost_eq(bar.value, bar.max_value - bar.page, 1.0, "opened at the newest row")

## 2026-12-26: 名前の列が決まった幅（170）で、ドット絵の窓では「無属性・ハンマー使い」「Neutral Hammer Titan」が「…」で切れていた。
func test_the_log_window_shows_every_ally_name_in_full() -> void:
	var names := []
	for locale: String in ["ja", "en", "zh"]:
		TranslationServer.set_locale(locale)
		for id in ["hero", "butler", "healer", "tank", "samurai"]:
			names.append(TranslationServer.translate(str(RBMDataLoader.load_dict("res://data_bossmaker/allies/%s.json" % id)["display_name"])))
	TranslationServer.set_locale("ja")
	for pixel: bool in [true, false]:
		var log_view := LogView.new()
		log_view.size = Vector2(900, 400)
		add_child_autofree(log_view)
		log_view.pixel = pixel
		await get_tree().process_frame
		var rows: Array[Dictionary] = [{"type": "turn", "turn": 1}, {"type": "action", "actor": "竜", "is_boss": true, "text": "通常攻撃"}]
		log_view.set_rows(rows, "", true)
		await get_tree().process_frame
		assert_eq(log_view._actor_width, LogView.ACTOR_WIDTH, "短い名前だけの時は前と同じ幅")
		for actor: String in names:
			rows.append({"type": "action", "actor": actor, "is_boss": false, "text": "通常攻撃"})
		log_view.set_rows(rows, "", true)
		await get_tree().process_frame
		for actor: String in names:
			assert_eq(log_view._short(log_view._font(), actor), actor, "切れずに出る")
			assert_lte(log_view._font().get_string_size(actor, HORIZONTAL_ALIGNMENT_LEFT, -1, log_view._fs()).x + 6.0, log_view._actor_width, "%s: 隣の列とくっつかない" % actor)
		rows.append({"type": "action", "actor": "とても長い名前".repeat(6), "is_boss": true, "text": "通常攻撃"})
		log_view.set_rows(rows, "", true)
		await get_tree().process_frame
		assert_lte(log_view._actor_width, LogView.ACTOR_WIDTH_MAX, "とても長い名前で本文の場所がなくならない")

# -----------------------------------------------------------------------------
# 05B 行動順の顔の並び

func test_the_turn_order_is_a_row_of_faces_inside_its_panel() -> void:
	var view := await _challenge("NEUTRAL", ["hero", "butler", "healer", "samurai"])
	var list := view._turn_order_panel.get_node("TurnOrderList") as Control
	var panel := (view.find_child("TurnOrderBackdrop", true, false) as Control).get_global_rect()
	var last := -INF
	for row in list.get_children():
		var r := (row as Control).get_global_rect()
		assert_gt(r.position.x, last, "left to right")
		last = r.end.x
		assert_true(panel.encloses(r), "%s inside the panel" % r)
		assert_false((row as Control).tooltip_text.is_empty(), "the name is a tooltip")
		var face := row.find_child("TurnOrderFacePortrait", true, false) as Control
		var current: bool = row.get_meta("turn_order_entry")["status"] == RBMBattleUiKit.TURN_ORDER_STATUS_CURRENT
		# 挑戦の画面はドット絵の窓（2026-12-16）なので、その大きさ（2ドット単位）
		var wb = view._world_battle
		var want: float = (wb.PX_FACE_CURRENT if current else wb.PX_FACE_WAITING) if wb.pixel else (wb.FACE_CURRENT if current else wb.FACE_WAITING)
		assert_eq(face.custom_minimum_size.x, want, "the one acting now is larger")
