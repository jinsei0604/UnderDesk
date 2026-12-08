extends GutTest
## 味方の大技のエフェクト（2026-12-02 採用。src/bossmaker/visuals/party_fx/）と、何回も当たる味方の大技の数字
## （2026-12-02 ユーザー「ボス側に連続の当たりがあるのにパーティー側に無いのはおかしい。ボス側と同じやり方で」）。
## 当たるたびに小さな数字（その回の分）、最後の一撃で合計。小さな数字を全部足すと合計。戦闘の計算・記録・乱数は変えない。
## 対象: 勇者の鳳炎爆（斬撃6回→爆発）・老執事の氷嵐（氷の槍4本→着弾）・老執事の氷獄晶（閉じ込める・ひび→砕ける）・侍の旋風乱れ斬り（三日月と刃2本→最後の刃）。
const PartyFx = preload("res://src/bossmaker/visuals/party_fx/party_fx.gd")
const HeroBurst = preload("res://src/bossmaker/visuals/rbm_hero_burst.gd")
const AssetsReady = preload("res://tests/bossmaker/presentation_assets_ready.gd")
var _held: Array = []

func before_all() -> void:
	_held = AssetsReady.hold([])

func after_all() -> void:
	_held.clear()

func _session(ally: String) -> RBMCreatorTestSession:
	var draft := RBMCreatorDraft.new()
	draft.boss_name = "味方の大技 QA"
	draft.hp = 99999
	draft.atk = 1
	draft.spd = 1
	draft.add_party_character(ally)
	var skill_id := draft.add_skill({"name": "攻撃", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[skill_id] = 100.0
	var session := RBMCreatorTestSession.new(draft.to_definition(), 31)
	session.battle.party[0].sp = session.battle.party[0].max_sp
	return session

func _stage(session: RBMCreatorTestSession, appearance: String = "appearance_golem") -> RBMBattleStage:
	var stage := RBMBattleStage.new()
	stage.size = Vector2(1280, 720)
	stage.set_meta("fullscreen_formation", true)
	add_child_autofree(stage)
	stage.configure(session.battle, appearance)
	stage.set_state(session.battle.presentation_state())
	return stage

## 味方の技を1回再生し、途中の当たり（partial_hits）・命中の時刻・小さな数字を記録する
func _play(ally: String, skill_id: String) -> Dictionary:
	var session := _session(ally)
	var stage := _stage(session)
	var log := session.resolve_ally_action({"type": "skill", "skill_id": skill_id})
	var entry: Dictionary = log[0]
	var snapshot: Dictionary = session.battle.snapshot().duplicate(true)
	var rec := {"partial_t": [], "landed": [], "impact_t": [], "parts": [], "rest": -1, "total": -1, "entry": entry, "stage": stage, "session": session, "snapshot": snapshot, "fx_seen": false}
	var clock := {"t": 0.0}
	stage.partial_hits.connect(func(_e: Dictionary, landed: Dictionary):
		rec.partial_t.append(clock.t)
		rec.landed.append(int(landed.get("boss", 0))))
	stage.impact.connect(func(_e: Dictionary):
		rec.impact_t.append(clock.t)
		for n in stage._damage_numbers._numbers:
			if bool(n.get("pending", false)):
				rec.total = int(n.text)
			elif bool(n.get("small", false)) and not n.has("qa_counted"):
				rec.rest = int(n.text)
				n["qa_counted"] = true)
	stage.play_entry(entry)
	for i in range(400):
		if not stage.is_playing():
			break
		stage._tween.custom_step(0.01)
		clock.t += 0.01
		for c in stage.get_children():
			if str(c.name).begins_with("PartyFx_"):
				rec.fx_seen = true
		for n in stage._damage_numbers._numbers:
			if bool(n.get("small", false)) and not n.has("qa_counted"):
				n["qa_counted"] = true
				rec.parts.append(int(n.text))
	return rec

func _amount(entry: Dictionary) -> int:
	return int(entry.get("amount", 0))

func _check_multi_hit(rec: Dictionary, small_hits: int, impact_at: float, label: String) -> void:
	var amount := _amount(rec.entry)
	assert_gt(amount, 0, "%s: the skill deals damage" % label)
	assert_true(rec.fx_seen, "%s: the party effect plays" % label)
	assert_eq(rec.partial_t.size(), small_hits, "%s: one small number per earlier hit" % label)
	assert_eq(rec.impact_t.size(), 1, "%s: one final blow" % label)
	if rec.impact_t.size() != 1 or rec.partial_t.size() != small_hits:
		return
	assert_almost_eq(float(rec.impact_t[0]), impact_at, 0.03, "%s: the final blow lands at the effect's last hit" % label)
	for t in rec.partial_t:
		assert_lt(float(t), float(rec.impact_t[0]), "%s: every small number comes before the final blow" % label)
	var landed: int = rec.landed.back()
	assert_lt(landed, amount, "%s: the final blow still has damage left" % label)
	assert_eq(rec.total, amount, "%s: the total appears at the final blow" % label)
	assert_eq(landed + int(rec.rest), amount, "%s: small numbers add up to the total" % label)
	var shown := 0
	for p in rec.parts:
		shown += int(p)
	assert_eq(shown, landed, "%s: every earlier hit showed its small number" % label)
	assert_eq(rec.session.battle.snapshot(), rec.snapshot, "%s: the presentation never changes battle state or RNG" % label)

func test_registry_covers_the_adopted_skills_and_finishes() -> void:
	assert_eq(PartyFx.ACTION_FX.keys(), ["hero_blaze_all", "hero_burst_slash", "butler_ice_storm", "healer_sp_all", "healer_heal_all", "samurai_slash_all", "tank_iron_wall"])
	assert_eq(PartyFx.FINISH_FX.keys(), ["healer", "butler", "samurai"], "the hammer smash keeps its current finish")
	for script in PartyFx.ACTION_FX.values() + PartyFx.FINISH_FX.values():
		var fx = (script as Script).new()
		assert_true(fx is RBMPartyFxBase, "%s extends the shared base" % (script as Script).resource_path)
		assert_gt(float(fx.duration()), 0.0)
		for t in fx.hits():
			assert_lt(float(t), float(fx.strike_time()), "%s: earlier hits come before the final blow" % (script as Script).resource_path)
		fx.free()

func test_hero_burst_slashes_show_small_numbers_then_the_explosion_shows_the_total() -> void:
	var rec := _play("hero", "hero_burst_slash")
	var motion: Node2D = HeroBurst.new()
	var impact_at: float = motion.impact_time
	motion.free()
	_check_multi_hit(rec, 6, impact_at, "hero_burst_slash")

func test_butler_ice_storm_spears_show_small_numbers_then_the_landing_shows_the_total() -> void:
	var rec := _play("butler", "butler_ice_storm")
	_check_multi_hit(rec, 4, 0.82, "butler_ice_storm")

func test_butler_grand_ice_lands_its_total_when_the_ice_shatters() -> void:
	var rec := _play("butler", "butler_grand_ice")
	# 詠唱と放つ所（0.48 + 0.34）の後、決め技の 1.78（砕ける）で合計。閉じ込める 0.72・ひび 1.5 で小さな数字
	_check_multi_hit(rec, 2, 0.82 + 1.78, "butler_grand_ice")

func test_samurai_slash_all_crescent_and_blades_show_small_numbers_then_the_last_blade_shows_the_total() -> void:
	var rec := _play("samurai", "samurai_slash_all")
	_check_multi_hit(rec, 3, 0.725, "samurai_slash_all")

func test_hero_blaze_all_stays_a_single_hit() -> void:
	var rec := _play("hero", "hero_blaze_all")
	assert_true(rec.fx_seen)
	assert_eq(rec.partial_t.size(), 0, "the flame wave hits once")
	assert_eq(rec.impact_t.size(), 1)
	assert_eq(rec.session.battle.snapshot(), rec.snapshot)

func test_cancel_during_the_slashes_removes_the_effect_and_restores_the_stage() -> void:
	for t in [0.3, 0.9, 1.7, 2.2]:
		var session := _session("hero")
		var stage := _stage(session)
		var log := session.resolve_ally_action({"type": "skill", "skill_id": "hero_burst_slash"})
		stage.play_entry(log[0])
		stage._tween.custom_step(t)
		stage.cancel()
		await get_tree().process_frame
		assert_false(stage.is_playing())
		for c in stage.get_children():
			assert_false(str(c.name).begins_with("PartyFx_") and not c.is_queued_for_deletion(), "no party effect left after cancel at %.2f" % t)
		for key in stage._homes:
			assert_eq(stage._visuals[key].position, stage._homes[key], "%s back home after cancel at %.2f" % [key, t])
			assert_true(stage._visuals[key].visible)
		assert_true(stage._multi.is_empty(), "no pending small numbers after cancel at %.2f" % t)

## 2026-12-07 ユーザーの報告「元から公開してあるボスに挑むとエフェクトが一切ない」（相手は機械武者）: 機械武者の墨は z 3 に
## BackBufferCopy を置く。Godot はそれを通った後、画面を読む物に新しい写しを取らないので、エフェクトの画面全体の処理（_post、z 9）が
## エフェクトを描く前の古い画面を読み、エフェクトを塗りつぶしていた。_post の直前（同じ z・木の順で1つ前）に写し直しを置き、
## _post を出している間だけ写す。画素で確かめるのは tools/verify_party_fx_gpu.gd --pixels --boss=appearance_musha。
func test_the_screen_pass_copies_the_screen_right_before_it_even_against_the_musha_boss() -> void:
	for skill in [["samurai", "samurai_slash_all"], ["healer", "healer_shock"]]:
		var session := _session(str(skill[0]))
		var stage := _stage(session, "appearance_musha")
		var musha_copy := false
		for c in stage.get_children():
			if c is BackBufferCopy and int(c.z_index) < 9:
				musha_copy = true
		assert_true(musha_copy, "the musha ink keeps its own screen copy below the party effect (the situation of the report)")
		var log := session.resolve_ally_action({"type": "skill", "skill_id": str(skill[1])})
		stage.play_entry(log[0])
		var host: Node = null
		var post_seen := false
		for i in range(400):
			if stage._tween == null or not stage._tween.is_valid():
				break
			stage._tween.custom_step(1.0 / 60.0)
			for c in stage.get_children():
				if str(c.name).begins_with("PartyFx_") and not c.is_queued_for_deletion():
					host = c
			if host == null or not is_instance_valid(host) or not host.active:
				continue
			var copy: BackBufferCopy = host._post_copy
			assert_eq(copy.copy_mode, BackBufferCopy.COPY_MODE_VIEWPORT, "%s: copies the whole screen" % skill[1])
			assert_eq(copy.z_index, host._post.z_index, "%s: the copy is drawn at the screen pass layer" % skill[1])
			assert_eq(copy.get_index(), host._post.get_index() - 1, "%s: the copy comes right before the screen pass" % skill[1])
			assert_eq(copy.visible, host._post.visible, "%s: the copy is taken only while the screen pass is shown" % skill[1])
			if host._post.visible:
				post_seen = true
		assert_true(post_seen, "%s: the screen pass was shown at some point" % skill[1])
		stage.cancel()
