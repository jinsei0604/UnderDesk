extends GutTest
## 戦闘の速さ（1倍／2倍、2026-12-03、rbm_battle_speed.gd）。
## 速めるのは行動の演出の再生中だけ・登場と勝利の演出は1倍・演出の音は速く（高さは SEFast で戻す）・
## 鳴り終わってから元へ戻す・選んだ速さを保存する・画面を出たら必ず1倍に戻す。
## 覚醒の演出（ボス・味方）は戦闘の行動ではないので、2倍を選んでいても1倍（2026-12-07）。

class FakePresenter:
	extends Node
	signal entry_started(entry: Dictionary)
	var playing := false
	func is_playing() -> bool:
		return playing

class FakeEncounter:
	extends Node
	var playing := false
	func is_playing() -> bool:
		return playing

class FakeView:
	extends Control
	var _presenter: Node
	var _encounter: Node
	var _battlefield_ally_row: Node

var view: FakeView
var presenter: FakePresenter
var encounter: FakeEncounter
var stage: Node2D
var speed: RBMBattleSpeed
var button: Button
var saved_speed := 1.0

func before_each() -> void:
	saved_speed = RBMGameSettings.battle_speed
	RBMGameSettings.battle_speed = 1.0
	view = FakeView.new()
	presenter = FakePresenter.new()
	encounter = FakeEncounter.new()
	stage = Node2D.new()
	var row := Node.new()
	row.set_meta("visual_stage", stage)
	view._presenter = presenter
	view._encounter = encounter
	view._battlefield_ally_row = row
	view.add_child(presenter)
	view.add_child(encounter)
	view.add_child(row)
	view.add_child(stage)
	add_child_autofree(view)
	button = Button.new()
	view.add_child(button)
	speed = RBMBattleSpeed.new()
	view.add_child(speed)
	speed.setup(view, button)

func after_each() -> void:
	Engine.time_scale = 1.0
	RBMGameSettings.battle_speed = saved_speed

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func test_one_x_by_default_changes_nothing() -> void:
	presenter.playing = true
	await _frames(2)
	assert_eq(Engine.time_scale, 1.0)
	assert_eq(button.text, "▶ 1x")

func test_the_button_toggles_and_only_actions_run_fast() -> void:
	button.pressed.emit()
	assert_eq(RBMGameSettings.battle_speed, 2.0)
	assert_eq(button.text, "▶▶ 2x")
	await _frames(2)
	assert_eq(Engine.time_scale, 1.0, "choosing a command stays at normal speed")
	presenter.playing = true
	await _frames(2)
	assert_eq(Engine.time_scale, 2.0, "an action presentation runs at 2x")
	presenter.playing = false
	await _frames(2)
	assert_eq(Engine.time_scale, 1.0, "back to normal when the action ends")
	button.pressed.emit()
	assert_eq(RBMGameSettings.battle_speed, 1.0)

func test_intro_and_victory_stay_at_normal_speed() -> void:
	RBMGameSettings.battle_speed = 2.0
	presenter.playing = true
	encounter.playing = true
	await _frames(2)
	assert_eq(Engine.time_scale, 1.0, "the intro and the victory presentation are never sped up")
	encounter.playing = false
	await _frames(2)
	assert_eq(Engine.time_scale, 2.0)

func test_awakening_presentations_stay_at_normal_speed() -> void:
	RBMGameSettings.battle_speed = 2.0
	presenter.playing = true
	presenter.entry_started.emit({"actor": 0, "action": "skill", "skill_id": "hero_slash"})
	await _frames(2)
	assert_eq(Engine.time_scale, 2.0, "a normal action runs at 2x")
	presenter.entry_started.emit({"actor": "boss", "action": "awakening"})
	assert_eq(Engine.time_scale, 1.0, "the boss awakening is back to 1x from its first frame")
	await _frames(3)
	assert_eq(Engine.time_scale, 1.0, "and stays at 1x while it plays")
	presenter.entry_started.emit({"actor": 1, "action": "skill", "skill_id": "butler_awakening", "awakening_multiplier": 1.5, "awakening_turns": 3})
	await _frames(3)
	assert_eq(Engine.time_scale, 1.0, "an ally awakening is not sped up either")
	presenter.entry_started.emit({"actor": "boss", "action": "attack", "target": 0})
	await _frames(2)
	assert_eq(Engine.time_scale, 2.0, "the next battle action is fast again")
	presenter.entry_started.emit({"actor": "boss", "action": "awakening"})
	await _frames(1)
	presenter.playing = false
	await _frames(2)
	assert_eq(Engine.time_scale, 1.0)

func test_real_awakening_entries_are_recognised() -> void:
	# ボスの覚醒（RBMBattle._maybe_trigger_awakening の出来事）
	var draft := RBMCreatorDraft.new()
	draft.appearance_id = "appearance_plush"
	draft.boss_name = "Speed QA"
	draft.hp = 400
	draft.atk = 1
	draft.spd = 1
	draft.add_party_character("hero")
	var poke := draft.add_skill({"name": "poke", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 0.01})
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[poke] = 100.0
	draft.set_awakening({"conditions": [{"type": "hp_at_most", "percent": 99.0}], "condition_logic": "AND", "buff": {"buff_multiplier": 1.2, "duration_turns": 2}, "heal": {"heal_mode": "fixed", "heal_fixed_amount": 1, "heal_percent": 0.0}})
	var session := RBMCreatorTestSession.new(draft.to_definition(), 3)
	var boss_awakening: Dictionary = {}
	var others: Array = []
	for i in range(12):
		if session.battle.battle_over or not boss_awakening.is_empty():
			break
		for e in session.resolve_ally_action({"type": "attack"}):
			if str(e.get("action", "")) == "awakening":
				boss_awakening = e
			else:
				others.append(e)
	assert_false(boss_awakening.is_empty(), "the boss awakened")
	assert_true(RBMBattleSpeed.keeps_normal_speed(boss_awakening))
	assert_false(others.is_empty())
	for e in others:
		assert_false(RBMBattleSpeed.keeps_normal_speed(e), "attacks stay fast: " + str(e.get("action")))
	# 味方の覚醒（覚醒のスキルの出来事）
	var started := RBMDefinitionLoader.start_battle({
		"boss": {"boss_id": "speed_qa", "boss_name": "Speed QA", "hp": 99999, "atk": 1, "spd": 1,
			"skills": [{"skill_id": "poke", "name": "poke", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 0.01}],
			"normal_actions": [{"skill_id": "poke", "weight": 1}]},
		"party": [{"character_id": "hero"}]}, 7)
	assert_true(bool(started.get("ok", false)))
	var battle: RBMBattle = started.get("battle")
	for i in range(50):
		battle.advance_to_next_decision()
		if battle.pending_ally_id() >= 0:
			break
	var log := battle.resolve_pending_ally_action({"type": "skill", "skill_id": "hero_awakening", "target_id": -1})
	var ally_awakening: Dictionary = {}
	for e in log:
		if str(e.get("skill_id", "")) == "hero_awakening":
			ally_awakening = e
	assert_false(ally_awakening.is_empty(), "the hero awakened")
	assert_true(RBMBattleSpeed.keeps_normal_speed(ally_awakening))
	assert_false(RBMBattleSpeed.keeps_normal_speed({"actor": 0, "action": "skill", "skill_id": "hero_slash"}))
	assert_false(RBMBattleSpeed.keeps_normal_speed({"actor": 0, "action": "awakening_end"}), "the end of an ally awakening has no motion")

func test_a_sound_started_after_returning_to_normal_speed_is_not_left_fast() -> void:
	RBMGameSettings.battle_speed = 2.0
	var player := AudioStreamPlayer.new()
	player.stream = AudioStreamGenerator.new()
	stage.add_child(player)
	presenter.playing = true
	await _frames(2)
	player.play()
	await _frames(2)
	assert_eq(player.pitch_scale, 2.0, "the attack sound is sped up")
	presenter.entry_started.emit({"actor": "boss", "action": "awakening"})
	await _frames(2)
	assert_eq(Engine.time_scale, 1.0)
	if player.playing:
		assert_eq(player.pitch_scale, 2.0, "a sound already playing keeps its speed until it ends")
	player.stream = AudioStreamGenerator.new()
	player.play()
	await _frames(2)
	assert_eq(player.pitch_scale, 1.0, "the awakening reusing the player plays at its own speed")
	assert_eq(str(player.bus), "Master")
	presenter.playing = false

func test_stage_sounds_play_faster_on_the_pitch_restoring_bus_and_come_back_after_they_stop() -> void:
	RBMGameSettings.battle_speed = 2.0
	var early := AudioStreamPlayer.new()
	early.pitch_scale = 1.25
	stage.add_child(early)
	presenter.playing = true
	await _frames(2)
	assert_eq(early.pitch_scale, 2.5, "already-created stage players are sped up")
	assert_eq(str(early.bus), RBMBattleSpeed.FAST_BUS)
	var index := AudioServer.get_bus_index(RBMBattleSpeed.FAST_BUS)
	assert_true(index >= 0, "the pitch-restoring bus exists")
	assert_eq(AudioServer.get_bus_send(index), StringName(RBMGameSettings.SE_BUS), "it still goes through the SE volume")
	assert_almost_eq((AudioServer.get_bus_effect(index, 0) as AudioEffectPitchShift).pitch_scale, 0.5, 0.001)
	var late := AudioStreamPlayer.new()
	stage.add_child(late)
	await _frames(2)
	assert_eq(late.pitch_scale, 2.0, "players created during the action are sped up too")
	late.pitch_scale = 0.8
	await _frames(2)
	assert_almost_eq(late.pitch_scale, 1.6, 0.001, "a presentation's own pitch is kept and sped up")
	var outside := AudioStreamPlayer.new()
	view.add_child(outside)
	await _frames(2)
	assert_eq(outside.pitch_scale, 1.0, "sounds outside the battlefield (UI) are untouched")
	presenter.playing = false
	await _frames(2)
	assert_eq(Engine.time_scale, 1.0)
	assert_eq(early.pitch_scale, 1.25, "stopped players get their own pitch back")
	assert_eq(str(early.bus), "Master")
	assert_almost_eq(late.pitch_scale, 0.8, 0.001)

func test_leaving_the_screen_always_restores_normal_time() -> void:
	RBMGameSettings.battle_speed = 2.0
	presenter.playing = true
	await _frames(2)
	assert_eq(Engine.time_scale, 2.0)
	view.queue_free()
	await _frames(2)
	assert_eq(Engine.time_scale, 1.0)

func test_the_chosen_speed_is_saved_and_read_back() -> void:
	var path := "user://test_battle_speed_settings.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"master": 1.0, "battle_speed": 2}))
	f.close()
	assert_eq(RBMGameSettings.read_file(path).get("battle_speed"), 2.0)
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"battle_speed": "fast"}))
	f.close()
	assert_false(RBMGameSettings.read_file(path).has("battle_speed"), "a broken value is ignored")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
