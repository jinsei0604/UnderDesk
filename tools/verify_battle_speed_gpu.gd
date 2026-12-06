extends "res://tools/verify_plush_gpu.gd"
## 戦闘の速さ（2倍）を選んだ時の実画面の確認（2026-12-07）。本番の挑戦の戦闘画面（RBMChallengeBattleView）・presenter・
## 登場と勝利（RBMEncounterDirector）・速さの切り替え（RBMBattleSpeed）を、ぬいぐるみの戦闘でそのまま動かし、
## 毎フレームの Engine.time_scale を「今流れている物」ごとに数える。
##   ボスの攻撃（戦闘の行動）… 2倍になる
##   ボスの覚醒・味方の覚醒・戦闘前の登場・決着の後の勝利（ボスの撃破）… 一度も2倍にならない
## 選んだ速さは保存せず（RBMGameSettings.battle_speed を直接変える）、終わったら元に戻す。
## 実行: godot --path . res://tools/gpu_runner.tscn -- --tool=res://tools/verify_battle_speed_gpu.gd --output=<出力先>
const Speed=preload("res://src/bossmaker/rbm_battle_speed.gd")
var _entry: Dictionary={}
var _samples: Dictionary={}
var _saved_speed:=1.0

func _save(_tag: String) -> void:
	pass # 画面の読み出しはフレームを止めるので撮らない

func _run() -> void:
	_saved_speed=RBMGameSettings.battle_speed
	RBMGameSettings.battle_speed=2.0
	_tree().process_frame.connect(_sample)
	await _case("challenge","aoe",true)
	await _awakening()
	await _ally_awakening()
	await _defeat(false)
	await _defeat(true)
	_tree().process_frame.disconnect(_sample)
	RBMGameSettings.battle_speed=_saved_speed
	report.speed_samples=_samples
	var fast:=func(phase: String) -> int:return int(_samples.get(phase,{}).get("fast",0))
	var count:=func(phase: String) -> int:return int(_samples.get(phase,{}).get("frames",0))
	if fast.call("action")==0:_fail("A battle action never ran at 2x (the setting was not applied)")
	for phase in ["intro","boss_awakening","ally_awakening","victory"]:
		if count.call(phase)==0:_fail(phase+": never observed")
		elif fast.call(phase)>0:_fail(phase+": ran at 2x in %d of %d frames"%[fast.call(phase),count.call(phase)])
	if not is_equal_approx(Engine.time_scale,1.0):_fail("Engine.time_scale was left at %.2f"%Engine.time_scale)
	print("SPEED_SAMPLES ",JSON.stringify(_samples))

func _expected_case_count() -> int:
	return 5

func _open_view(mode: String,definition: Dictionary) -> bool:
	_entry={}
	var ok: bool=await super._open_view(mode,definition)
	if ok and not view._presenter.entry_started.is_connected(_on_entry):view._presenter.entry_started.connect(_on_entry)
	if ok and view.find_children("*","RBMBattleSpeed",true,false).is_empty():_fail("No RBMBattleSpeed in the production battle view")
	return ok

func _on_entry(entry: Dictionary) -> void:
	_entry=entry

## 今流れている物（このフレームの時間の速さがどれに使われるか）
func _phase() -> String:
	if not is_instance_valid(view):return ""
	var director=view.get("_encounter")
	if is_instance_valid(director):
		var victory:=str(director.get("_victory_state"))
		if victory=="playing":return "victory"
		if victory in ["final","waiting"]:return "" # とどめの命中から勝利の演出が始まるまで（速さが切り替わる境目）
		if director.is_playing():return "intro"
	if not view._presenter.is_playing():return ""
	if Speed.keeps_normal_speed(_entry):
		return "boss_awakening" if str(_entry.get("action",""))=="awakening" else "ally_awakening"
	return "action"

func _sample() -> void:
	var phase:=_phase()
	if phase.is_empty():return
	if not _samples.has(phase):_samples[phase]={"frames":0,"fast":0}
	_samples[phase]["frames"]+=1
	if Engine.time_scale>1.01:_samples[phase]["fast"]+=1

## 味方の覚醒（最初に番が来た味方が覚醒のスキルを使う）。続くボスの行動も同じ流れで再生する。
func _ally_awakening() -> void:
	var definition:=_definition_for();definition.boss.hp=4000;definition.boss.atk=1;definition.boss.boss_name="ぬいぐるみ"
	if not await _open_view("challenge",definition):return
	var before: Dictionary={};var entries: Array=[];var found:=false
	for attempt in range(8):
		var pending: int=view.session.pending_ally_id()
		var character_id:=""
		for unit in view.session.battle.party:
			if unit.id==pending:character_id=unit.character_id
		before=view.session.battle.presentation_state().duplicate(true)
		entries=view.session.resolve_ally_action({"type":"skill","skill_id":character_id+"_awakening","target_id":-1})
		for e in entries:
			if Speed.keeps_normal_speed(e) and str(e.get("action",""))=="skill":found=true
		if found:break
	if not found:_fail("ally awakening was not resolved");await _close_view();return
	stage.set_state(before);RBMBattlePresenter.apply_status_snapshot(view,before)
	view._present_batch(entries,before)
	var observed:=false
	for i in range(2400):
		await _tree().process_frame
		if view._presenter.is_playing():observed=true
		elif observed:break
	report.cases.append({"id":"ally_awakening","entries":entries.size(),"observed":observed})
	await _close_view()
