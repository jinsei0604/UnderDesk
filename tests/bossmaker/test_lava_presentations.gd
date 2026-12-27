extends GutTest
## 熔鉱炉の番人／噴界炉の巨神（lava）の本番の演出の契約（2026-11-14〜16 に確認動画で採用した5技・登場・支援・撃破・常時のオーラ）。
## 表示だけで戦闘を変えない・命中は1回・途中の当たりの小さな数字・後始末・覚醒で外見が替わる・選択と保存。作りは test_lion_presentations.gd と同じ。
const Driver = preload("res://src/bossmaker/visuals/lava/rbm_lava_presentation.gd")
const Visual = preload("res://src/bossmaker/visuals/lava/rbm_lava_visual.gd")
const AudioCatalog = preload("res://src/bossmaker/rbm_audio_catalog.gd")
const AssetsReady = preload("res://tests/bossmaker/presentation_assets_ready.gd")
const VictoryPlayer = preload("res://src/bossmaker/visuals/encounter/rbm_victory_player.gd")
const IntroPlayer = preload("res://src/bossmaker/visuals/encounter/rbm_intro_player.gd")
const Intro = preload("res://src/bossmaker/visuals/encounter/intro/rbm_intro_lava.gd")
const Defeat = preload("res://src/bossmaker/visuals/encounter/defeat/rbm_defeat_lava.gd")
const Support = preload("res://src/bossmaker/visuals/lava/rbm_lava_support.gd")
const IntroFx = preload("res://src/bossmaker/visuals/lava/rbm_lava_fx_intro.gd")
const Runner = preload("res://tests/bossmaker/encounter_scene_runner.gd")
var _ready_assets: Array = []

func before_all() -> void:
	_ready_assets = AssetsReady.hold(["lava"])

func after_all() -> void:
	_ready_assets.clear()

func _fixture(kind: String, awakened: bool = false, counter: bool = false) -> Dictionary:
	var draft := RBMCreatorDraft.new()
	draft.appearance_id = "appearance_lava"
	draft.boss_name = "Furnace QA"
	draft.hp = 3000
	draft.atk = 40
	draft.spd = 1
	var ids: Array = ["samurai"] if counter and kind == "single" else (["samurai", "hero", "healer", "butler"] if counter else ["hero", "butler", "healer", "samurai"])
	for id in ids: draft.add_party_character(id)
	var id := draft.add_skill({"name": "Furnace QA skill", "type": "attack", "target": "all" if kind == "aoe" else "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[id] = 100.0
	var session := RBMCreatorTestSession.new(draft.to_definition(), 5)
	session.battle.boss.hp = 1500
	session.battle.is_awakened = awakened
	var stage := RBMBattleStage.new()
	stage.size = Vector2(1280, 720)
	stage.set_meta("fullscreen_formation", true)
	add_child_autofree(stage)
	stage.configure(session.battle, "appearance_lava")
	stage.set_state(session.battle.presentation_state())
	var entry: Dictionary = {}
	for attempt in range(12):
		var action: Dictionary = {"type": "skill", "skill_id": "samurai_counter"} if counter and session.pending_ally_id() == 0 else {"type": "defend"}
		for e in session.resolve_ally_action(action):
			if str(e.get("actor")) == "boss": entry = e
		if not entry.is_empty(): break
	var skill := RBMBattleUiKit.find_skill_for_actor("boss", id, session.battle)
	return {"stage": stage, "session": session, "entry": entry, "skill": skill}

## エフェクトだけを木に入れて動かす（つなぎなし）
func _fx_in_tree(script: GDScript) -> Node:
	var fx = script.new()
	var back := Node2D.new()
	var front := Node2D.new()
	add_child_autofree(back)
	add_child_autofree(front)
	fx.mid = back
	add_child_autofree(fx)
	fx.setup(back, front, [])
	return fx

func _assert_no_zoom() -> void:
	var src := FileAccess.get_file_as_string((Intro as Script).resource_path)
	for call in ["camera.cut(", "\tcut(", "\tpan("]:
		assert_false(src.contains(call), "no zoom (shake only): " + call)

func test_registered_like_the_other_bosses() -> void:
	assert_true(RBMCreatorAppearanceCatalog.supports_awakening("appearance_lava"))
	assert_eq(RBMCreatorAppearanceCatalog.display_name("appearance_lava"), TranslationServer.translate("熔鉱炉の番人"))
	assert_eq(RBMVisualAssets.boss_asset("appearance_lava"), "lava")
	assert_true(RBMVisualAssets.has_awakened_design("lava"))
	assert_true(RBMVisualAssets.has_pose_frames("lava"))
	assert_true(RBMVisualAssets.has_pose_frames("lava_awakened"))
	assert_eq(RBMVisualAssets.display_height("lava"), 190.0)
	assert_eq(RBMVisualAssets.display_height("lava_awakened"), 220.0)
	for key in ["lava_single", "lava_all", "lava_awakening", "lava_awakened_single", "lava_awakened_all", "lava_heal", "lava_buff", "lava_awakened_heal", "lava_awakened_buff"]:
		assert_true(ResourceLoader.exists(str(AudioCatalog.FILES[key])), key)
	assert_eq(VictoryPlayer.defeat_script("lava"), Defeat)
	assert_eq(VictoryPlayer.defeat_script("lava_awakened"), Defeat)
	assert_true(IntroPlayer.has_intro("lava"))
	assert_eq(IntroPlayer.CHOREO["lava"], Intro)
	var stage := RBMBattleStage.new()
	assert_eq(stage.BOSS_SUPPORT_PRESENTATIONS["lava"], Support)
	assert_eq(stage.BOSS_SUPPORT_PRESENTATIONS["lava_awakened"], Support)
	stage.free()
	for script in [Intro, Defeat]:
		var consts: Dictionary = script.get_script_constant_map()
		for key in consts.get("SOUNDS", []):
			assert_true(ResourceLoader.exists("res://assets_bossmaker/audio/%s.wav" % str(key).trim_prefix("game:")), str(key))
		for path in consts.get("EXTRA_PATHS", []) + consts.get("VFX_PATHS", []):
			assert_true(ResourceLoader.exists(str(path)), str(path))

## 本体はキーポーズをそのまま切り替えるだけ（中割りなし）。ポーズの番号・位置・オーラの距離がそろっている。借りるポーズは番号9など、技の絵と重ならない。
func test_key_poses_and_their_data_line_up() -> void:
	for move in RBMLavaMotion.MOVES:
		var n := RBMLavaMotion.pose_count(move)
		assert_gt(n, 0, move)
		assert_eq((RBMLavaMotion.anchors()[move] as Array).size(), n, move + ": anchors for every pose")
		for i in range(1, n + 1):
			var tex := load(RBMLavaMotion.pose_path(move, i)) as Texture2D
			assert_eq(tex.get_size(), Vector2(320, 180), "%s %d keeps the key pose canvas" % [move, i])
		var fx: RBMLavaFxBase = (Driver.FX_SCRIPTS[move] as GDScript).new()
		var extra: Dictionary = fx.extra_poses()
		for k in fx.pose_keys():
			var p := int(k[1])
			assert_true((p >= 0 and p <= n) or extra.has(p), "%s uses only its own poses, the stance (0) or borrowed ones" % move)
		for k in extra:
			assert_gt(int(k), n, move + ": a borrowed pose never hides one of its own")
			assert_true(ResourceLoader.exists(RBMLavaMotion.pose_path(str(extra[k][0]), int(extra[k][1]))), str(extra[k]))
		var last := -1.0
		for s in fx.stops():
			assert_gt(float(s[0]), last, move + ": hit stops in order")
			last = float(s[0])
		assert_lt(fx.impact(), fx.duration(), move)
		fx.free()
	for move in RBMLavaMotion.AURA_POSES:
		for i in RBMLavaMotion.AURA_POSES[move]:
			assert_true(ResourceLoader.exists(RBMLavaMotion.field_path(move, i)), "baked aura field %s %d" % [move, i])

func test_every_warm_path_exists() -> void:
	for asset_id in ["lava", "lava_awakened"]:
		for kind in ["single", "all", "awakening", "support"]:
			for path in Driver.warm_paths(asset_id, kind):
				assert_true(ResourceLoader.exists(path), path)

## 支援: 立ち姿 → 支援のポーズ（回復＝全体の2枚目・強化＝3枚目）→ 立ち姿（切り替えは1回だけ）。回復・強化とも命中（数字）は1回、戦闘は変えず、終わると元へ戻る。
## 覚醒後は支援のポーズの間もオーラが消えない（2026-11-15 ユーザー「覚醒後のときオーラ消えてるときある」）。
func test_support_changes_pose_once_and_shows_one_number() -> void:
	for aw in [false, true]:
		for mode in ["heal", "buff"]:
			var f := _support_fixture(mode, aw)
			assert_false(f.entry.is_empty(), "%s %s: a real support entry" % [aw, mode])
			if f.entry.is_empty(): continue
			var snapshot: Dictionary = f.session.battle.snapshot().duplicate(true)
			var seen: Array = []
			f.stage.impact.connect(func(e): seen.append(e))
			f.stage.play_entry(f.entry, f.skill)
			var d = f.stage._skill_presentation
			assert_true(d is Support, "the boss's own support")
			if not d is Support: continue
			var form := "post" if aw else "pre"
			assert_eq(d.move, form + "_support")
			assert_eq(d._fx.heal, mode == "heal")
			assert_eq(d._fx.awakened, aw)
			assert_eq(d._audio.stream.resource_path, str(AudioCatalog.FILES[("lava_awakened_" if aw else "lava_") + mode]))
			var keys: Array = d._fx.pose_keys()
			assert_eq(keys.size(), 3)
			assert_eq([int(keys[0][1]), int(keys[2][1])], [0, 0], "starts and ends in the stance")
			var borrowed := int(keys[1][1])
			assert_eq(d._extra_src[borrowed], Driver.SUPPORT_POSES[d.move][mode], "borrows the pose the warm-up reads ahead")
			assert_true(d._textures.has(borrowed), "the borrowed pose is loaded")
			f.stage._tween.custom_step(d._fx.unwarp(float(keys[1][0])) + 0.1)
			assert_eq(int(d._fx.body.pose), borrowed)
			assert_eq(d._aura.visible, aw, "the awakened aura stays on in the borrowed pose")
			f.stage._tween.custom_step(d.impact_time - d.age - .01)
			assert_eq(seen.size(), 0)
			f.stage._tween.custom_step(.02)
			assert_eq(seen.size(), 1)
			f.stage._tween.custom_step(20)
			assert_eq(seen.size(), 1)
			assert_null(f.stage._skill_presentation)
			assert_eq(f.session.battle.snapshot(), snapshot)
			assert_true(f.stage._visuals.boss.visible)
			for key in f.stage._homes:
				assert_eq(f.stage._visuals[key].position, f.stage._homes[key])
			f.stage.queue_free()
			await get_tree().process_frame

func _support_fixture(mode: String, awakened: bool) -> Dictionary:
	var draft := RBMCreatorDraft.new()
	draft.appearance_id = "appearance_lava"
	draft.boss_name = "Furnace QA"
	draft.hp = 3000
	draft.spd = 1
	for id in ["hero", "butler", "healer", "samurai"]: draft.add_party_character(id)
	var id := draft.add_skill({"name": "Support", "type": "self_heal" if mode == "heal" else "atk_self_buff", "heal_amount": 200, "buff_multiplier": 1.3, "duration_turns": 3})
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[id] = 100.0
	var session := RBMCreatorTestSession.new(draft.to_definition(), 5)
	session.battle.boss.hp = 1500
	session.battle.is_awakened = awakened
	var stage := RBMBattleStage.new()
	stage.size = Vector2(1280, 720)
	stage.set_meta("fullscreen_formation", true)
	add_child_autofree(stage)
	stage.configure(session.battle, "appearance_lava")
	stage.set_state(session.battle.presentation_state())
	var entry: Dictionary = {}
	for attempt in range(12):
		for e in session.resolve_ally_action({"type": "defend"}):
			if str(e.get("actor")) == "boss": entry = e
		if not entry.is_empty(): break
	return {"stage": stage, "session": session, "entry": entry, "skill": RBMBattleUiKit.find_skill_for_actor("boss", id, session.battle)}

## 登場（2026-11-14 ユーザーの案）: 右上から溶岩の塊が降る → 震え始める → 一気に爆発 → 巨人が出る → 構え。カメラは寄らない（揺れだけ）。
func test_intro_falls_trembles_bursts_and_reveals() -> void:
	var t_map: Dictionary = (IntroFx as Script).get_script_constant_map()["T"]
	var order := ["fall0", "land", "tremble", "boom", "stance", "end"]
	for i in range(1, order.size()):
		assert_lt(float(t_map[order[i - 1]]), float(t_map[order[i]]), order[i])
	var fx: RBMLavaFxBase = _fx_in_tree(IntroFx)
	fx.advance_pose(float(t_map.boom) - 0.1)
	assert_true(bool(fx.view.body.get("hidden", false)), "the giant is not there before the blast")
	fx.advance_pose(float(t_map.boom) + 0.2)
	assert_false(bool(fx.view.body.get("hidden", false)))
	assert_eq(int(fx.view.body.pose), int(IntroFx.REVEAL), "appears with the arms spread")
	assert_eq(fx.extra_poses()[IntroFx.REVEAL], ["pre_all", 3])
	fx.advance_pose(float(t_map.stance) + 0.1)
	assert_eq(int(fx.view.body.pose), 0, "then takes the stance")
	_assert_no_zoom()

## 撃破（2026-11-14〜16。2026-12-27 エフェクトを作り直し）: 冷えて崩れ、岩の山が残る。覚醒後は最後の大噴火（炎の柱は最後に消える）の後に岩の山。
func test_defeat_leaves_a_rock_pile_and_the_awakened_one_erupts() -> void:
	for pair in [[Defeat.T, ["cool", "crack", "melt", "gone", "end"]], [Defeat.TA, ["surge", "erupt", "gone", "end"]]]:
		var tm: Dictionary = pair[0]
		var order: Array = pair[1]
		for i in range(1, order.size()):
			assert_lt(float(tm[order[i - 1]]), float(tm[order[i]]), str(order[i]))
	assert_gt(float(Defeat.TA.end), float(Defeat.T.end), "the awakened defeat lasts longer")
	for aw in [false, true]:
		var tm: Dictionary = Defeat.TA if aw else Defeat.T
		var r = Runner.defeat(self, "lava", aw)
		r.begin()
		var d = r.player.defeat
		assert_eq(d.duration(), float(tm.end))
		assert_eq(d.fx.parts.has("col_b"), aw, "only the awakened defeat erupts")
		var tall: float = d.pose_area(0, d.stand()).size.y * 0.5
		if aw:
			r.to(float(tm.erupt) + 0.3)
			assert_true(d.fx.parts["col_b"].visible and d.fx.parts["col_f"].visible, "the last eruption sends up a column around the crater")
		r.to(float(tm.end))
		assert_true(d.gone, "the body is gone")
		if aw:
			assert_false(d.fx.parts["col_b"].visible or d.fx.parts["col_f"].visible, "and the column has died down by the end")
		# 岩の山: 体のかけらが床に積もったまま、結果の画面まで残る
		r.to(float(tm.end) + 1.0)
		assert_has(r.showing(), "pieces", "the rock pile stays until the victory layer is cleared")
		var box := _box_of(d.sh)
		assert_gt(box.size.x, box.size.y, "a pile, not a standing body")
		assert_gt(box.end.y, d.ground().y - 6.0, "it lies on the floor")
		assert_lt(box.size.y, tall * 0.75, "the body has collapsed")
		assert_true(r.played("game:lava/defeat_awakened" if aw else "game:lava/defeat"), "each form has its own sound")
		assert_false(r.played("game:lava/defeat" if aw else "game:lava/defeat_awakened"))
		r.player.cancel()

static func _box_of(shards: Node2D) -> Rect2:
	var box := Rect2(shards._p[0], Vector2.ZERO)
	for q in shards._p:
		box = box.expand(q)
	return box

func test_actions_show_partial_and_total_numbers_once_without_battle_mutation() -> void:
	for aw in [false, true]:
		for kind in ["single", "aoe"]:
			var f := _fixture(kind, aw)
			assert_false(f.entry.is_empty())
			var snapshot: Dictionary = f.session.battle.snapshot().duplicate(true)
			var seen: Array = []
			f.stage.impact.connect(func(e): seen.append(e))
			f.stage.play_entry(f.entry, f.skill)
			var d = f.stage._skill_presentation
			assert_true(d is Driver)
			if not d is Driver: continue
			var expected: String = ("post" if aw else "pre") + ("_single" if kind == "single" else "_all")
			assert_eq(d.move, expected)
			assert_false(f.stage._visuals.boss.visible, "The presentation draws the body itself")
			f.stage._tween.custom_step(d.impact_time - .01)
			assert_eq(seen.size(), 0, "No impact before the final blow")
			if not d._fx.hits().is_empty():
				assert_gt(f.stage._damage_numbers._numbers.size(), 0, "Earlier hits show small numbers")
			f.stage._tween.custom_step(.02)
			assert_eq(seen.size(), 1)
			f.stage._tween.custom_step(20)
			assert_eq(seen.size(), 1)
			assert_false(f.stage.is_playing())
			assert_null(f.stage._skill_presentation)
			assert_eq(f.session.battle.snapshot(), snapshot)
			assert_true(f.stage._visuals.boss.visible)
			assert_eq(f.stage.scale, Vector2.ONE)
			for key in f.stage._homes:
				assert_eq(f.stage._visuals[key].position, f.stage._homes[key])
				assert_eq(f.stage._visuals[key].self_modulate, Color.WHITE)
			f.stage.queue_free()
			await get_tree().process_frame

func test_single_attacks_aim_at_the_resolved_target() -> void:
	for aw in [false, true]:
		var f := _fixture("single", aw)
		f.stage.play_entry(f.entry, f.skill)
		var d = f.stage._skill_presentation
		var target: String = f.stage._targets[0]
		var world: Vector2 = (f.stage._foot(target) - d._offset) * 0.5
		assert_eq(d._slot_keys[Driver.SINGLE_SLOT], target)
		assert_eq(d._focus_delta, world - Driver.PARTY[Driver.SINGLE_SLOT])
		assert_eq(d._fx.focus_delta, d._focus_delta, "the effect moves with the target")
		f.stage._tween.custom_step(30)
		f.stage.queue_free()
		await get_tree().process_frame

func test_cancel_and_counter_restore_the_stage() -> void:
	for aw in [false, true]:
		for kind in ["single", "aoe"]:
			for fraction in [.1, .55, .9]:
				var f := _fixture(kind, aw)
				f.stage.play_entry(f.entry, f.skill)
				var d = f.stage._skill_presentation
				f.stage._tween.custom_step(d.duration * fraction)
				f.stage.cancel()
				await get_tree().process_frame
				assert_false(is_instance_valid(d))
				assert_true(f.stage._visuals.boss.visible)
				assert_eq(f.stage.scale, Vector2.ONE)
				assert_false(f.stage.is_playing())
				for key in f.stage._party_keys:
					assert_eq(f.stage._visuals[key].self_modulate, Color.WHITE)
				f.stage.queue_free()
				await get_tree().process_frame
	for aw in [false, true]:
		for kind in ["single", "aoe"]:
			var f := _fixture(kind, aw, true)
			var seen: Array = []
			f.stage.impact.connect(func(e): seen.append(e))
			f.stage.play_entry(f.entry, f.skill)
			assert_false(f.stage._counters.is_empty())
			f.stage._tween.custom_step(30)
			assert_eq(seen.size(), 1)
			assert_false(f.stage.is_playing())
			f.stage.queue_free()
			await get_tree().process_frame

func test_awakening_turns_into_the_awakened_form_with_the_aura() -> void:
	var f := _fixture("single")
	var seen: Array = []
	f.stage.impact.connect(func(e): seen.append(e))
	f.stage.play_entry({"actor": "boss", "action": "awakening"})
	var d = f.stage._skill_presentation
	assert_true(d is Driver)
	assert_eq(d.move, "awaken")
	f.stage._tween.custom_step(d.duration * 0.5)
	f.stage._tween.custom_step(d.duration)
	assert_eq(seen.size(), 1)
	assert_eq(f.stage._asset_ids.boss, "lava_awakened")
	assert_true(f.stage._visuals.boss.visible)
	assert_true(f.stage._visuals.boss is Visual)
	assert_not_null(f.stage._visuals.boss.find_child("LavaSunAura", false, false), "Awakened idle wears the aura")
	assert_eq(f.stage.scale, Vector2.ONE)
	# 巻き戻しで覚醒前へ戻るとオーラも消える
	var before: Dictionary = f.stage._state.duplicate(true)
	before.is_awakened = false
	f.stage.set_state(before)
	assert_eq(f.stage._asset_ids.boss, "lava")
	await get_tree().process_frame
	assert_null(f.stage._visuals.boss.find_child("LavaSunAura", false, false))

# 性能（2026-12-04）: 単体攻撃の叩きつけの衝撃波の輪3枚（画面のほぼ全体を覆う矩形）は、爆炎と同じく半分の解像度の描画先で描き、
# 2倍に拡大して元の層の同じ順番の所へ重ねる（1920×1080 でこの区間の描画の約45%だった）。画素の比較は tools/verify_blast_half_res_gpu.gd の RING_CASES。
## 単体攻撃の衝撃の波（2026-12-26 の作り直し）: 前の版は、画面全体を計算する輪が3枚あり、1080p で重いため半分の解像度で描いていた。
## 今は小さな煙の粒を、奥の半分・手前の半分とも1回の描画にまとめる。画面全体を計算する輪・爆炎は使わない。重なりの順は
## 奥の半分 → 爆発・岩 → 体 → 溶岩のしぶき → 手前の半分 → 岩・火花。
func test_single_attack_waves_are_puffs_in_one_call_each_and_keep_their_order() -> void:
	for move in ["pre_single", "post_single"]:
		var fx = _fx_in_tree(Driver.FX_SCRIPTS[move])
		fx.targets = [Vector2(105, 178), Vector2(173, 200), Vector2(108, 238), Vector2(173, 256)]
		for layer: Node in [fx.back, fx.front]:
			for q in layer.find_children("*", "ColorRect", true, false):
				if (q as ColorRect).material is ShaderMaterial:
					var used: String = ((q as ColorRect).material as ShaderMaterial).shader.resource_path.get_file()
					assert_false(used in ["ring.gdshader", "blast.gdshader"], "%s: no full-screen %s" % [move, used])
		assert_eq((fx.ring_b as Node).get_parent(), fx.back, move)
		assert_eq((fx.ring_f as Node).get_parent(), fx.front, move)
		assert_lt((fx.ring_b as Node).get_index(), (fx.boom as Node).get_index(), move + ": the far half is under the burst")
		assert_lt((fx.ring_b as Node).get_index(), (fx.rk_back as Node).get_index(), move + ": and under the rocks behind the body")
		assert_gt((fx.ring_f as Node).get_index(), (fx.crown_f as Node).get_index(), move + ": the near half is over the lava splash")
		assert_lt((fx.ring_f as Node).get_index(), (fx.rk_front as Node).get_index(), move + ": and under the rocks in front")
		# 火花は、キャラのドットと同じ大きさの画素で描いてから重ねる（rbm_fx_pixel_layer.gd）ので、重ねる絵の順番で比べる
		var sparks: Sprite2D = null
		for n in fx.front.get_children():
			if n is Sprite2D and (n as Sprite2D).texture == (fx.b_add as Node).get_viewport().get_texture():
				sparks = n
		assert_not_null(sparks, move)
		if sparks != null:
			assert_lt((fx.ring_f as Node).get_index(), sparks.get_index(), move + ": and under the sparks")
		fx.advance_pose(fx.impact() + 0.18)
		for half: ColorRect in [fx.ring_b, fx.ring_f]:
			assert_true(half.visible, move)
			assert_eq(half.get_child_count(), 1, move + ": one layer, drawn with one call")
			var puffs: RBMFxSprites = half.get_child(0)
			assert_between(puffs._p.size() / 6, 10, 54, move + ": small puffs along the floor")
			var size_ := 0.0
			for i in range(0, puffs._p.size(), 6):
				size_ = maxf(size_, puffs._p[i].distance_to(puffs._p[i + 2]))
			assert_lt(size_, 120.0, move + ": each one is much smaller than the screen (640 dots)")

func test_selection_save_and_reload() -> void:
	RBMLocalStageRepository.set_stages_dir_for_testing("user://lava_integration_roundtrip")
	var creator := RBMCreatorMain.new()
	add_child_autofree(creator)
	var d = creator.draft
	d.appearance_id = "appearance_lava"; d.boss_name = "熔鉱炉の番人本番統合"; d.hp = 400; d.atk = 17; d.spd = 1
	d.add_party_character("hero")
	d.add_skill({"name": "QA攻撃", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.2})
	d.set_awakening({"conditions": [{"type": "hp_at_most", "percent": 50.0}], "condition_logic": "AND", "buff": {"buff_multiplier": 1.5, "duration_turns": 3}, "heal": {"heal_mode": "fixed", "heal_fixed_amount": 50, "heal_percent": 0.0}})
	var before: Dictionary = d.to_definition().duplicate(true)
	var saved: Dictionary = creator.press_save_as_new()
	assert_true(saved.get("ok", false))
	var loaded := RBMCreatorMain.new(); add_child_autofree(loaded)
	assert_true(loaded.start_loaded(str(saved.stage_id)).get("ok", false))
	assert_eq(loaded.draft.appearance_id, "appearance_lava")
	assert_eq(loaded.draft.to_definition(), before)
	var picker := RBMCreatorAppearancePicker.new(); add_child_autofree(picker)
	picker.open("")
	assert_true(picker._entry_buttons.has("appearance_lava"))
	picker._entry_buttons["appearance_lava"].pressed.emit()
	var toggle := picker.find_child("AwakenedPreviewToggle", true, false) as Button
	assert_not_null(toggle)
	if toggle != null:
		assert_true(toggle.visible)
		assert_false(toggle.disabled)
	RBMLocalStageRepository.set_stages_dir_for_testing("")
