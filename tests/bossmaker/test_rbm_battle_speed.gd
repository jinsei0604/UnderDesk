extends GutTest
## 戦闘の速さ（1倍／2倍、2026-12-03、rbm_battle_speed.gd）。
## 速めるのは行動の演出の再生中だけ・登場と勝利の演出は1倍・演出の音は速く（高さは SEFast で戻す）・
## 鳴り終わってから元へ戻す・選んだ速さを保存する・画面を出たら必ず1倍に戻す。

class FakePresenter:
	extends Node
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
