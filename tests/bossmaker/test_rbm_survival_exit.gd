extends GutTest
## 耐久勝利（HARDCORE の「指定ターンを生き残る」で勝った時）のボスごとの退場（2026-12-04 覚醒前15体を採用、
## 2026-12-05 覚醒後10体の「力尽きる」を採用）の契約テスト。
## 見た目・時間・音の良し悪しは実GPU（tools/verify_survival_exit_gpu.gd）と動画で確かめる。ここでは次を確かめる:
## - 15体と覚醒後の10体すべてに専用の退場がある（知らない素材 ID だけ共通の演出）
## - 宣言した素材（絵・コマ・シェーダー・音）がすべてあり、各スクリプトが鳴らす音はすべて宣言されている
## - 事前読み込みは「指定ターンを生き残る」の戦闘だけ退場の素材を読む（撃破の戦闘は今までどおり倒れ方の素材）。覚醒後は覚醒後の退場の素材
## - 本番の流れ（"survived" の行 → presenter の finished）で25通りとも最後まで再生でき、中断すれば元の見た目へ戻る
##   （ボスの絵・勝利の層・背景の色・武者の墨の層と戦場の暗さ。戦闘の状態は変えない）
## - 覚醒後の最後のせりふ（吹き出し）は英語を選んでいれば英語（翻訳の表）
const VictoryPlayer = preload("res://src/bossmaker/visuals/encounter/rbm_victory_player.gd")
const EncounterAssets = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_assets.gd")
const IntroPlayer = preload("res://src/bossmaker/visuals/encounter/rbm_intro_player.gd")
const AwakenedBase = preload("res://src/bossmaker/visuals/encounter/survival/rbm_survival_awakened_base.gd")
const SURVIVAL_DIR := "res://src/bossmaker/visuals/encounter/survival/"
const BOSSES := ["slime", "golem", "wolf", "knight", "dragon", "ghost", "astronaut", "gentleman", "musha",
	"hero_boss", "lion", "flower", "lava", "clock", "plush"]
const AWAKENED := ["dragon", "astronaut", "gentleman", "musha", "hero_boss", "lion", "flower", "lava", "clock", "plush"]

var _locale_before := ""

func before_each() -> void:
	_locale_before = TranslationServer.get_locale()

func after_each() -> void:
	Engine.time_scale = 1.0
	TranslationServer.set_locale(_locale_before)
	await get_tree().process_frame

## 覚醒前の15体と覚醒後の10体の素材 ID。
func _asset_ids() -> Array:
	var out: Array = BOSSES.duplicate()
	for boss in AWAKENED:
		out.append(boss + "_awakened")
	return out

## 「指定ターンを生き残る」（1ターン）のボス。攻撃が弱いので、防御だけで1ターン目の終わりに勝つ。
func _survival_definition(appearance: String) -> Dictionary:
	var draft := RBMCreatorDraft.new()
	draft.creator_mode = RBMCreatorDraft.CREATOR_MODE_ADVANCED
	draft.appearance_id = appearance
	draft.boss_name = "Survival QA"
	draft.hp = 3000
	draft.atk = 1
	draft.spd = 1
	for id in ["hero", "butler", "healer", "samurai"]:
		draft.add_party_character(id)
	var id := draft.add_skill({"name": "QA attack", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[id] = 100.0
	draft.set_victory_survive_turns(1)
	return draft.to_definition()

func test_every_boss_and_awakened_form_has_its_own_survival_exit() -> void:
	for boss in BOSSES:
		var script: Script = VictoryPlayer.survival_script(boss)
		assert_ne(script, VictoryPlayer.SURVIVAL_GENERIC, boss + " has its own exit")
		assert_eq(script.resource_path, SURVIVAL_DIR + "rbm_survival_%s.gd" % boss)
	for boss in AWAKENED:
		var script: Script = VictoryPlayer.survival_script(boss + "_awakened")
		assert_eq(script.resource_path, SURVIVAL_DIR + "rbm_survival_%s_awakened.gd" % boss, boss + " awakened has its own exit (2026-12-05)")
		assert_ne(script, VictoryPlayer.survival_script(boss), boss + " awakened does not reuse the pre-awakening exit")
		assert_ne(script, VictoryPlayer.defeat_script(boss + "_awakened"), boss + " awakened never uses its defeat")
	assert_eq(VictoryPlayer.survival_script(""), VictoryPlayer.SURVIVAL_GENERIC)

func test_every_declared_survival_asset_exists() -> void:
	for asset in _asset_ids():
		var paths: Array = EncounterAssets.warm_paths(asset, "survival")
		assert_false(paths.is_empty(), asset)
		for path in paths:
			assert_true(ResourceLoader.exists(path), "%s survival: %s" % [asset, path])
		var consts: Dictionary = VictoryPlayer.survival_script(asset).get_script_constant_map()
		for path in consts.get("VFX_PATHS", []):
			assert_true(paths.has(path), "%s declares %s for the warmup" % [asset, path])
		for path in IntroPlayer.frame_paths_of(asset, consts.get("FRAMES", [])):
			assert_true(paths.has(path), "%s declares frame %s" % [asset, path])
	# 覚醒後の素材 ID ではコマの名前からコマの絵を引けないので、紳士・武者はコマの絵を VFX_PATHS に書いている
	var gentleman: Array = EncounterAssets.warm_paths("gentleman_awakened", "survival")
	for frame in ["legacy_dual_idle", "legacy_dual_aim", "legacy_idle", "legacy_aim"]:
		assert_true(gentleman.has("res://assets_bossmaker/battle/gentleman/motion_frames/%s.png" % frame), "gentleman awakened reads " + frame)
	var musha: Array = EncounterAssets.warm_paths("musha_awakened", "survival")
	assert_true(musha.has("res://assets_bossmaker/battle/musha_frames/a3.png"))
	assert_true(musha.has(SURVIVAL_DIR + "shaders/rbm_survival_musha_ink_melt.gdshader"))
	# 宇宙飛行士の迎えのロケット（扉の開き具合7段の横並び、100×170 ドット）
	var sheet: Texture2D = load("res://assets_bossmaker/battle/astronaut/props/rocket_ride.png")
	assert_eq(sheet.get_size(), Vector2(700, 170))

func test_every_sound_a_survival_script_plays_is_declared_for_the_warmup() -> void:
	var re := RegEx.create_from_string("\"((?:enc|game):[a-z_0-9/]+)\"")
	var count := 0
	var exits := 0
	for f in DirAccess.get_files_at(SURVIVAL_DIR):
		if not f.ends_with(".gd"):
			continue
		var script: GDScript = load(SURVIVAL_DIR + f)
		var consts: Dictionary = script.get_script_constant_map()
		if not consts.has("SOUNDS"):
			# 共通部分（rbm_survival_base・rbm_survival_awakened_base・rbm_survival_fx）は自分では宣言しない。
			# 共通部分が鳴らす音（覚醒後の吹き出しの文字の音など）は、それを継ぐ各ボスの退場の側で宣言を確かめる
			assert_false(VictoryPlayer.SURVIVAL.values().has(script), f + " is registered as an exit but declares no sounds")
			continue
		exits += 1
		var declared: Array = consts["SOUNDS"]
		# 自分と、継いでいる共通部分（このフォルダの物）が鳴らす音
		var s: Script = script
		while s != null and s.resource_path.begins_with(SURVIVAL_DIR):
			if s == AwakenedBase and not script.source_code.contains("say("):
				# 吹き出しの文字の音（共通部分の talk()）は、せりふを出す（say() を呼ぶ）退場だけが鳴らす
				s = s.get_base_script()
				continue
			for m in re.search_all(s.source_code):
				assert_true(declared.has(m.get_string(1)), "%s plays %s (in %s) and declares it" % [f, m.get_string(1), s.resource_path.get_file()])
				count += 1
			s = s.get_base_script()
		for key in declared:
			assert_true(ResourceLoader.exists(IntroPlayer.Audio.path_of(str(key))), "%s: %s" % [f, key])
	assert_eq(exits, 25, "the 15 exits and the 10 awakened exits are all checked")
	assert_gt(count, 100)

func test_the_warmup_reads_the_survival_exit_only_for_survival_battles() -> void:
	var rocket := "res://assets_bossmaker/battle/astronaut/props/rocket_ride.png"
	var plans := {}
	var survival_stage: Control = null
	var survival_session: RBMCreatorTestSession = null
	for survival in [false, true]:
		var definition := _survival_definition("appearance_astronaut")
		if not survival:
			(definition["boss"] as Dictionary).erase("victory_condition")
		var session := RBMCreatorTestSession.new(definition, 5)
		assert_eq(session.battle.survive_turns > 0, survival)
		var stage := RBMBattleStage.new()
		stage.size = Vector2(1280, 720)
		stage.set_meta("fullscreen_formation", true)
		stage.set_meta("encounter_presentations", true)
		add_child_autofree(stage)
		stage.configure(session.battle, "appearance_astronaut")
		plans[survival] = stage._presentation_warmup.plan_from({"battle": session.battle, "boss_id": "astronaut", "party": ["hero", "butler", "healer", "samurai"]})
		if survival:
			survival_stage = stage
			survival_session = session
	for path in EncounterAssets.warm_paths("astronaut", "survival"):
		assert_true(plans[true].has(path), "survival battle reads " + path)
	assert_false(plans[false].has(rocket), "a normal battle does not read the survival exit")
	assert_false(plans[true].has(IntroPlayer.Audio.path_of("enc:astro_static")), "a survival battle does not read the defeat")
	for path in EncounterAssets.warm_paths("astronaut", "victory"):
		assert_true(plans[false].has(path), "normal battle still reads " + path)
	# 覚醒した後は覚醒後の外見で計画し直す: 覚醒後の退場（力尽きる）の素材を読む
	var awakened: Array = survival_stage._presentation_warmup.plan_from({"battle": survival_session.battle, "boss_id": "astronaut_awakened", "party": ["hero", "butler", "healer", "samurai"]})
	for path in EncounterAssets.warm_paths("astronaut_awakened", "survival"):
		assert_true(awakened.has(path), "the awakened form reads " + path)
	assert_false(awakened.has(rocket), "the awakened form does not read the pre-awakening exit")

## 決着（耐久成功の行）から結果まで本番の流れで再生し、中断して元へ戻ることを確かめる。
## awakened なら覚醒して姿が変わった時と同じ（ステージ自身の切り替え）にしてから決着させる。english なら英語で再生する。
func _play_exit(boss: String, awakened: bool, english: bool) -> void:
	var appearance: String = "appearance_" + boss
	var asset: String = boss + ("_awakened" if awakened else "")
	var view := RBMChallengeBattleView.new()
	add_child_autofree(view)
	view.presentation_enabled = false
	view.start_battle(_survival_definition(appearance), RBMBattleUiKit.ALL_VISIBLE, appearance)
	var battle: RBMBattle = view.session.battle
	for i in 12:
		if battle.battle_over:
			break
		view.act_defend(view.session.pending_ally_id())
	assert_true(battle.battle_over, asset)
	assert_eq(battle.winner, "ally", asset + " survived")
	var director: RBMEncounterDirector = view._encounter
	var stage: Control = view._battlefield_ally_row.get_meta("visual_stage")
	if awakened:
		stage._set_boss_appearance(asset)
		assert_eq(director.boss_asset(), asset)
	var boss_visual: Control = stage._visuals["boss"]
	var bg := stage.find_child("FullScreenBattleBackground", true, false) as CanvasItem
	var bg_before: Color = bg.modulate if bg != null else Color.WHITE
	var state_before := JSON.stringify(battle.presentation_state())
	# 覚醒後の機械武者だけ、退場が墨の層と戦場の暗さを動かす
	var ink: Node = stage.get("_musha_ink") if awakened and boss == "musha" else null
	var musha_aura: Node = stage.get("_musha_aura") if awakened and boss == "musha" else null
	if english:
		TranslationServer.set_locale("en")
	director.begin_battle({"boss_name": "QA", "author": "qa"})
	director.on_impact({"action": "survived", "visual_state": battle.presentation_state()})
	assert_true(director.is_playing(), asset)
	# 決着（耐久成功の行）から本体を始めるまでの間も、退場の絵は描かれる（描画のエラーを見逃さないよう、本物のコマを進める）
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(director.on_presentation_finished(), asset)
	for i in 60:
		if director._victory_state == "playing":
			break
		director._process(0.05)
	assert_eq(director._victory_state, "playing", asset)
	var vp: Node2D = director._victory
	var exit: Object = vp.defeat
	assert_eq(exit.get_script(), VictoryPlayer.SURVIVAL[asset], asset + " plays its own exit")
	assert_false(boss_visual.visible, asset + ": the exit draws the boss itself")
	# 決着の後、戦闘画面の配置の移動でステージごと木から外れて戻る（rbm_fullscreen_battle_ui.gd の reparent と同じ）。
	# 退場は続くので、退場が作った物（粒の層・吹き出し・武者の溶ける体）は消さない（2026-12-05 の不具合の再発防止）
	var made: Array = []
	for key in ["host", "_bubble", "_body"]:
		var n = exit.get(key)
		if typeof(n) != TYPE_OBJECT:
			continue
		assert_true(is_instance_valid(n), "%s: %s is still there when the exit starts" % [asset, key])
		if is_instance_valid(n):
			made.append([key, n])
	var holder := stage.get_parent()
	var at := stage.get_index()
	holder.remove_child(stage)
	holder.add_child(stage)
	holder.move_child(stage, at)
	await get_tree().process_frame
	await get_tree().process_frame
	for pair in made:
		var n: Node = pair[1]
		assert_true(is_instance_valid(n) and not n.is_queued_for_deletion() and n.is_inside_tree(), "%s: %s survives a layout move" % [asset, pair[0]])
	if awakened and boss == "musha":
		assert_false(ink.is_processing(), asset + ": the exit keeps holding the ink layer after a layout move")
	if awakened and not str(exit.get("line_text")).is_empty():
		var line: String = exit.get("line_text")
		var japanese := false
		for c in line:
			if c.unicode_at(0) >= 0x3040 and c.unicode_at(0) <= 0x9FFF:
				japanese = true
		assert_eq(japanese, not english and line != "……", "%s: the last line follows the language (%s)" % [asset, line])
	for i in 600:
		if vp.state == "result" or vp.state == "done":
			break
		vp._process(1.0 / 30.0)
		if i % 15 == 0:
			await get_tree().process_frame
	assert_true(vp.state == "result" or vp.state == "done", "%s reaches the result (%s)" % [asset, vp.state])
	assert_eq(Engine.time_scale, 1.0)
	if is_instance_valid(ink):
		# 機械武者（覚醒後）: 結果パネルの間も、地面に墨が残り、墨のオーラと戦場の暗さは消えたまま（2026-12-05）
		assert_false(ink.is_processing(), asset + ": the exit holds the ink layer while the result is shown")
		assert_eq(float(ink.get("em_aura")), 0.0, asset + ": the ink aura is gone")
		assert_eq(float(ink.get("em_pool")), 1.0, asset + ": the ink pool stays on the ground")
		assert_eq(float(musha_aura.get("power_override")), 0.0, asset + ": the field is back to its normal colour")
	director.cancel()
	await get_tree().process_frame
	assert_true(boss_visual.visible, asset + ": the boss is back")
	assert_eq(stage.scale, Vector2.ONE)
	assert_eq(stage.position, Vector2.ZERO)
	if bg != null:
		assert_eq(bg.modulate, bg_before, asset + ": the background colour is restored")
	if is_instance_valid(ink):
		assert_true(ink.is_processing(), asset + ": the ink layer runs by itself again")
		assert_eq(float(musha_aura.get("power_override")), -1.0, asset + ": the field darkening is handed back to the aura")
	for n in stage.get_children():
		var n_name: String = str(n.name)
		assert_false(n_name.begins_with("Victory") or n_name.begins_with("Survival"), "%s: no exit layer remains: %s" % [asset, n_name])
	assert_eq(JSON.stringify(battle.presentation_state()), state_before, asset + ": the battle state is untouched")
	TranslationServer.set_locale(_locale_before)
	view.queue_free()
	await get_tree().process_frame

func test_each_survival_exit_plays_to_the_end_and_cancel_restores_the_stage() -> void:
	for boss in BOSSES:
		await _play_exit(boss, false, false)

## 覚醒後の「力尽きる」（2026-12-05 採用）。半分は英語で再生する（最後のせりふが英語になる）。
func test_each_awakened_survival_exit_plays_to_the_end_and_cancel_restores_the_stage() -> void:
	for i in AWAKENED.size():
		await _play_exit(AWAKENED[i], true, i % 2 == 1)

## 覚醒後の最後のせりふは、英語を選んでいれば英語で出す（翻訳の表 localization/ui_strings.csv）。「……」だけはそのまま。
func test_every_awakened_last_line_has_an_english_translation() -> void:
	var re := RegEx.create_from_string("say\\(\"([^\"]+)\"")
	var lines := 0
	for boss in AWAKENED:
		var script: GDScript = VictoryPlayer.survival_script(boss + "_awakened")
		for m in re.search_all(script.source_code):
			var text := m.get_string(1).replace("\\n", "\n")
			TranslationServer.set_locale("ja")
			assert_eq(AwakenedBase.line_for_locale(text), text, boss + ": Japanese as written")
			TranslationServer.set_locale("en")
			var en: String = AwakenedBase.line_for_locale(text)
			if text.replace("…", "").is_empty():
				assert_eq(en, text, boss + ": the silent line stays as it is")
			else:
				assert_ne(en, text, "%s: %s has an English line" % [boss, text.c_escape()])
				assert_eq(en.count("\n"), text.count("\n"), boss + ": the English line breaks where the Japanese does")
			lines += 1
	assert_eq(lines, 6, "musha, hero, lion, flower, clock and the gentleman's silence")

## 勝利の文字のフォント選び: 英字だけなら Oxanium、日本語なら既定のフォント。日本語で毎コマ「Unicode parsing error」を出さない（2026-12-04）。
func test_the_banner_picks_the_title_font_without_converting_japanese_to_ascii() -> void:
	var Banner = load("res://src/bossmaker/visuals/encounter/rbm_victory_banner.gd")
	assert_true(Banner._is_ascii("VICTORY!"))
	assert_true(Banner._is_ascii("SURVIVED!"))
	assert_false(Banner._is_ascii("耐久成功！"))
	assert_true(Banner._is_ascii(""))

## ゴーレムの目・騎士の兜の光の位置は、戦闘中に画像を数えず前もって数えた値を使う（2026-12-04。1ポーズ約11ms止まっていた）。
## 覚醒後の紳士の目・ヒーローの赤い灯・ぬいぐるみの赤い目も同じ（2026-12-05）。
## 絵を描き直したら、この値も数え直す（同じ数え方を元の画像で走らせて比べる）。
func test_the_precounted_eye_and_visor_points_match_the_pose_images() -> void:
	const Sprites = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_sprites.gd")
	var golem = load(SURVIVAL_DIR + "rbm_survival_golem.gd").new()
	for pose in golem.EYES:
		golem._imgs[pose] = Image.load_from_file(ProjectSettings.globalize_path(Sprites.pose_paths("golem")[pose]))
		var counted: Vector2 = golem.find_color(pose, golem.EYE_COLOR, golem.EYE_TOL, golem.EYE_REGION)
		assert_true(counted.x >= 0.0 and counted.is_equal_approx(golem.EYES[pose]), "golem pose %d: %s == %s" % [pose, counted, golem.EYES[pose]])
	var knight = load(SURVIVAL_DIR + "rbm_survival_knight.gd").new()
	knight._imgs[7] = Image.load_from_file(ProjectSettings.globalize_path(Sprites.pose_paths("knight")[7]))
	var visor: Vector2 = knight.find_color(7, knight.VISOR_COLOR, knight.VISOR_TOL, knight.VISOR_REGION)
	assert_true(visor.x >= 0.0 and visor.is_equal_approx(knight.VISOR_7), "knight visor: %s == %s" % [visor, knight.VISOR_7])
	# 覚醒後の紳士（legacy_idle の赤い目）
	var Gentleman = load(SURVIVAL_DIR + "rbm_survival_gentleman_awakened.gd")
	for frame in Gentleman.EYES:
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets_bossmaker/battle/gentleman/motion_frames/%s.png" % frame))
		var eyes: Array = Gentleman.count_eyes(img)
		assert_false(eyes.is_empty(), "gentleman " + frame)
		assert_eq(eyes, Gentleman.EYES[frame], "gentleman awakened eyes in " + frame)
	# 覚醒後のヒーロー（片膝の bridge2 の赤い灯）
	var Hero = load(SURVIVAL_DIR + "rbm_survival_hero_boss_awakened.gd")
	var sheet := Image.load_from_file(ProjectSettings.globalize_path(Hero.Motion.SHEET_PATH))
	for cel in Hero.REDS:
		var reds: Array = Hero.count_reds(sheet, cel)
		assert_false(reds.is_empty(), "hero " + cel)
		assert_eq(reds, Hero.REDS[cel], "hero awakened red lights in " + cel)
	# 覚醒後のぬいぐるみ（ポーズ0の赤い目の真ん中）
	var plush = load(SURVIVAL_DIR + "rbm_survival_plush_awakened.gd").new()
	plush._imgs[0] = Image.load_from_file(ProjectSettings.globalize_path(Sprites.pose_paths("plush_awakened")[0]))
	var eye: Vector2 = plush.find_color(0, plush.EYE_COLOR, plush.EYE_TOL, Rect2(0, 0, 9999, 9999))
	assert_true(eye.x >= 0.0 and eye.is_equal_approx(plush.EYE_RED_0), "plush awakened eye: %s == %s" % [eye, plush.EYE_RED_0])
