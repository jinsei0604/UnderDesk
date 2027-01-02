extends GutTest

func _session() -> RBMCreatorTestSession:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = "ハンマー演出回帰"
	draft.hp = 99999
	draft.atk = 1
	draft.spd = 1
	draft.add_party_character("tank")
	var skill_id := draft.add_skill({"name":"攻撃", "type":"attack", "target":"single", "attribute":"NEUTRAL", "atk_multiplier":1.0})
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[skill_id] = 100.0
	return RBMCreatorTestSession.new(draft.to_definition(), 31)

func _stage(session: RBMCreatorTestSession) -> RBMBattleStage:
	var result := RBMBattleStage.new()
	result.size = Vector2(1280,720)
	result.set_meta("fullscreen_formation",true)
	add_child_autofree(result)
	# 決め技そのものを確かめるテストなので、相手は専用外見(=専用演出)を持たないボスにする。
	# 竜などの専用演出は長さが別々に決まっているため、決め技の後の反撃の長さに結果が左右されない
	# ように(2026-10、竜の専用攻撃が加わって「4.9秒で全部終わる」が成り立たなくなったため)。
	result.configure(session.battle,"")
	result.set_state(session.battle.presentation_state())
	return result

func test_finish_blocks_next_entry_and_emits_each_impact_once() -> void:
	var session := _session()
	var before := session.battle.presentation_state()
	var stage := _stage(session)
	var log := session.resolve_ally_action({"type":"skill","skill_id":"tank_hammer_smash"})
	assert_eq(log.size(),2)
	var final_snapshot := session.battle.snapshot()
	var presenter := RBMBattlePresenter.new()
	add_child_autofree(presenter)
	presenter.enabled = true
	presenter.setup(stage)
	var seen: Array = []
	presenter.entry_impact.connect(func(entry): seen.append(entry))
	presenter.play(log,session.battle,before)
	stage._tween.custom_step(.70)
	assert_eq(seen.size(),1)
	assert_ne(stage._motion_offset,Vector2.ZERO,"Tank walks into melee range, unlike the ranged finishes")
	stage._tween.custom_step(1.0)
	assert_eq(seen.size(),1,"Boss cannot attack during the finish")
	assert_true(stage.is_playing())
	assert_eq(presenter.display_state(),log[0]["visual_state"],"No future boss damage in HUD")
	stage._tween.custom_step(1.2)
	await get_tree().process_frame
	assert_false(stage._tank_hammer.visible)
	assert_false(stage._tank_finish)
	assert_eq(stage._tank_shake,Vector2.ZERO)
	stage._tween.custom_step(2.0)
	await get_tree().process_frame
	assert_eq(seen.size(),2)
	assert_false(presenter.is_playing())
	assert_eq(session.battle.snapshot(),final_snapshot,"VFX must not change battle or RNG")
	await get_tree().process_frame

## 2027-01-02: 数字・ボスののけぞり・割れる床・止める間が、ハンマーが足元に落ちた瞬間にそろう。それまでは何も起きない
func test_everything_starts_when_the_hammer_lands_at_the_boss_feet() -> void:
	var session := _session()
	var stage := _stage(session)
	var log := session.resolve_ally_action({"type":"skill","skill_id":"tank_hammer_smash"})
	var seen: Array = []
	stage.impact.connect(func(entry): seen.append(entry))
	stage.play_entry(log[0])
	var Motion: GDScript = RBMBattleStage.TankHammerMotion
	var contact: float = 0.30 + Motion.CONTACT
	stage._tween.custom_step(contact - .03)
	assert_eq(seen.size(),0,"No damage number while the hammer is still in the air")
	assert_false(stage._tank_impact_frame.visible)
	stage._tween.custom_step(.06)
	assert_eq(seen.size(),1)
	assert_true(stage._tank_impact_frame.visible,"The floor breaks at the same moment")
	assert_eq(stage._tank_hammer.age,stage.TankHammer.IMPACT_MOMENT,"The blow holds still for a moment")
	var tank := str(session.battle.party[0].id)
	var head: Vector2 = stage._foot(tank) + Motion.HEAD_DOWN
	assert_lt(absf(head.x - stage._foot("boss").x),8.0,"The hammer head comes down at the boss's feet")
	assert_lt(absf(head.y - stage._foot("boss").y),16.0)
	stage._tween.custom_step(3.0)
	assert_false(stage._tank_impact_frame.visible)
	assert_true(stage.ground_shift.is_empty(),"His shadow is back in his own row")
	for key in stage._homes: assert_eq(stage._visuals[key].position,stage._homes[key])
	await get_tree().process_frame

## 画面全体を塗る物（白い止め絵）を、どの瞬間にも出さない
func test_nothing_covers_the_whole_screen() -> void:
	var session := _session()
	var stage := _stage(session)
	var log := session.resolve_ally_action({"type":"skill","skill_id":"tank_hammer_smash"})
	stage.play_entry(log[0])
	var ground: ColorRect = stage._tank_impact_frame._ground
	for i in 50:
		stage._tween.custom_step(.05)
		assert_lt(ground.size.x * ground.size.y,stage.size.x * stage.size.y * 0.2,"The broken floor stays around the boss")
	assert_false(stage.is_playing())
	await get_tree().process_frame

func test_cancel_each_phase_then_rewind_and_replay_at_double_speed() -> void:
	for seconds in [.15,.40,.55,.68,1.0,2.0]:
		var session := _session()
		var stage := _stage(session)
		var initial := session.battle.presentation_state()
		var log := session.resolve_ally_action({"type":"skill","skill_id":"tank_hammer_smash"})
		var final_snapshot := session.battle.snapshot()
		var impacts: Array = []
		var finishes: Array = []
		stage.impact.connect(func(entry): impacts.append(entry))
		stage.finished.connect(func(): finishes.append(true))
		stage.play_entry(log[0])
		stage._tween.custom_step(seconds)
		var impact_count := impacts.size()
		stage.cancel()
		await get_tree().process_frame
		assert_false(stage.is_playing())
		assert_false(stage._tank_hammer.visible)
		assert_eq(stage._tank_hammer.age,-1.0)
		assert_eq(stage._tank_shake,Vector2.ZERO)
		assert_false(stage._tank_impact_frame.visible)
		assert_true(stage.ground_shift.is_empty())
		assert_null(stage._tank_camera)
		assert_eq(impacts.size(),impact_count,"Cancelled callbacks stay cancelled")
		assert_eq(finishes.size(),0)
		for key in stage._homes: assert_eq(stage._visuals[key].position,stage._homes[key])
		assert_eq(session.battle.snapshot(),final_snapshot)
		assert_true(session.rewind_to(1))
		stage.set_state(session.battle.presentation_state())
		assert_eq(stage._state,initial,"Rewind restores presentation state")
		var replay := session.resolve_ally_action({"type":"skill","skill_id":"tank_hammer_smash"})
		assert_eq(replay,log,"Rewind reproduces damage and RNG log")
		stage.play_entry(replay[0])
		stage._tween.set_speed_scale(2.0)
		stage._tween.custom_step(1.5)
		assert_false(stage.is_playing(),"Whole finish follows tween playback speed")
		assert_eq(impacts.size(),impact_count+1)
		assert_eq(finishes.size(),1)
		assert_false(stage._tank_hammer.visible)
		assert_eq(session.battle.snapshot(),final_snapshot)
	await get_tree().process_frame
