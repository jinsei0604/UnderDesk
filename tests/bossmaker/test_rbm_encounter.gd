extends GutTest
## 戦闘開始前の登場演出・勝利演出（src/bossmaker/visuals/encounter/、RBMEncounterDirector）の契約テスト。
## 見た目・時間・音の良し悪しは実GPU（tools/verify_encounter_gpu.gd）と動画で確かめる。ここでは次を確かめる:
## - 宣言した素材がすべてあり、各スクリプトが鳴らす音はすべて宣言されている（再生中に初めて読まないため）
## - 9体すべてに登場と勝利があり、覚醒した後の形は正しい倒れ方へ振り分けられる
## - 操作の流れで頼まれない戦闘（テスト・ほかの検証）は今までどおり（すぐ開幕へ進み、結果パネル・記録も今までどおり）
## - 勝利演出の間だけ結果パネルと決着の音を止め、中断すれば元の見た目へ戻る。戦闘の状態とゲーム全体の時間は変えない
## - 事前読み込みは、挑戦・クリアチェックの画面の時だけ登場・勝利の素材を計画に加える
## - 前の画面が閉じる層は、閉じ終わった時に呼び出し元の処理を1回だけ呼び、外せば残らない
const IntroPlayer = preload("res://src/bossmaker/visuals/encounter/rbm_intro_player.gd")
const VictoryPlayer = preload("res://src/bossmaker/visuals/encounter/rbm_victory_player.gd")
const EncounterAssets = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_assets.gd")
const AllyFrames = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_ally_frames.gd")
const Overlay = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_overlay.gd")
const Banner = preload("res://src/bossmaker/visuals/encounter/rbm_victory_banner.gd")
const ScreenClose = preload("res://src/bossmaker/visuals/encounter/rbm_screen_close.gd")
const Warmup = preload("res://src/bossmaker/visuals/rbm_presentation_warmup.gd")
const BOSSES := ["slime", "wolf", "knight", "dragon", "ghost", "golem", "musha", "astronaut", "gentleman"]
const ALLIES := ["hero", "butler", "healer", "samurai", "tank"]

func after_each() -> void:
	Engine.time_scale = 1.0
	await get_tree().process_frame

func _definition(appearance: String, hp: int = 1) -> Dictionary:
	var draft := RBMCreatorDraft.new()
	draft.appearance_id = appearance
	draft.boss_name = "Encounter QA"
	draft.hp = hp
	draft.atk = 40
	draft.spd = 1
	for id in ["hero", "butler", "healer", "samurai"]:
		draft.add_party_character(id)
	var id := draft.add_skill({"name": "QA attack", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[id] = 100.0
	return draft.to_definition()

func test_every_declared_encounter_asset_exists() -> void:
	var count := 0
	for boss in BOSSES + ["dragon_awakened", "astronaut_awakened", "musha_awakened", "gentleman_awakened"]:
		for kind in ["intro", "final_blow", "victory"]:
			for path in EncounterAssets.warm_paths(boss, kind):
				assert_true(ResourceLoader.exists(path), "%s %s: %s" % [boss, kind, path])
				count += 1
	for ally in ALLIES:
		for kind in ["intro_ally", "victory_ally"]:
			var paths := EncounterAssets.warm_paths(ally, kind)
			# 勝利の動きの中割りのコマは、味方の技の演出のスクリプト（中割りのコマの定義）がある時だけ使う。
			# 無い版では1枚絵の場所が空で、その味方は本番の見た目のまま動かない（rbm_encounter_ally_frames.gd）。
			if kind == "victory_ally" and not ResourceLoader.exists(str(AllyFrames.CODEX_SCRIPTS[ally])):
				assert_eq(AllyFrames.sheet_path(ally), "", "%s: no intermediate frames without the definitions" % ally)
				continue
			assert_false(paths.is_empty(), "%s %s declares its frames" % [ally, kind])
			for path in paths:
				assert_true(ResourceLoader.exists(path), "%s %s: %s" % [ally, kind, path])
	assert_gt(count, 200)

func test_every_boss_has_an_intro_and_a_victory_and_awakened_forms_get_the_right_defeat() -> void:
	for boss in BOSSES:
		assert_true(IntroPlayer.has_intro(boss), boss + " intro")
		assert_true(VictoryPlayer.has_victory(boss), boss + " victory")
		assert_eq(VictoryPlayer.defeat_script(boss), VictoryPlayer.DEFEAT[boss])
	# 承認された覚醒4体は専用撃破。通常形の振り分けは保持する。
	assert_eq(VictoryPlayer.defeat_script("dragon_awakened"), VictoryPlayer.DEFEAT["dragon_awakened"])
	assert_ne(VictoryPlayer.defeat_script("dragon_awakened"), VictoryPlayer.DEFEAT["dragon"], "only the awakened dragon detonates")
	assert_eq(VictoryPlayer.defeat_script("astronaut_awakened"), VictoryPlayer.DEFEAT["astronaut_awakened"])
	assert_ne(VictoryPlayer.defeat_script("astronaut_awakened"), VictoryPlayer.DEFEAT["astronaut"])
	assert_eq(VictoryPlayer.defeat_script("musha_awakened"), VictoryPlayer.DEFEAT["musha_awakened"])
	assert_ne(VictoryPlayer.defeat_script("musha_awakened"), VictoryPlayer.DEFEAT["musha"])
	assert_eq(VictoryPlayer.defeat_script("gentleman_awakened"), VictoryPlayer.DEFEAT["gentleman_awakened"])
	assert_ne(VictoryPlayer.defeat_script("gentleman_awakened"), VictoryPlayer.DEFEAT["gentleman"])
	assert_null(VictoryPlayer.defeat_script(""))
	assert_false(IntroPlayer.has_intro(""))

## 大きな音（爆発など）は、鳴らす撃破だけが宣言する（2026-12-27 の作り直しで、覚醒前の竜・ぬいぐるみの覚醒後も爆発して消える）
func test_the_big_sounds_are_declared_only_where_they_are_played() -> void:
	var users := {
		"enc:dragon_detonation": ["dragon", "dragon_awakened", "plush_awakened"],
		"enc:musha_break": ["musha_awakened"],
		"enc:astro_collapse": ["astronaut_awakened"],
		"enc:gentleman_burst": ["gentleman_awakened", "plush_awakened"],
	}
	for sound: String in users:
		var path: String = IntroPlayer.Audio.path_of(sound)
		assert_true(ResourceLoader.exists(path), path)
		for asset: String in VictoryPlayer.DEFEAT:
			var plays: bool = users[sound].has(asset)
			assert_eq(VictoryPlayer.victory_keys(asset).has(sound), plays, "%s %s" % [asset, sound])
			assert_eq(VictoryPlayer.warm_paths(asset, ALLIES).has(path), plays, "%s reads %s" % [asset, sound])
			assert_false(VictoryPlayer.final_blow_paths(asset).has(path), "%s: %s is not played by the final-hit cue" % [asset, sound])

## 倒れる演出の部品はとどめの命中の瞬間に作るので、絵・シェーダーは「勝利」だけでなく「とどめ」の前にも読み終えておく
func test_every_defeat_reads_its_materials_before_the_final_blow() -> void:
	for asset: String in VictoryPlayer.DEFEAT:
		var scene: Array[String] = []
		RBMFxBook.add_warm(scene, "defeat:" + asset)
		var paths: Array = VictoryPlayer.defeat_script(asset).get_script_constant_map().get("VFX_PATHS", []) + scene
		if asset != "ghost":
			assert_gt(paths.size(), 0, asset)
		for path in paths:
			assert_true(ResourceLoader.exists(path), "%s: %s" % [asset, path])
			assert_true(VictoryPlayer.warm_paths(asset, ALLIES).has(path), "%s: %s" % [asset, path])
			assert_true(VictoryPlayer.final_blow_paths(asset).has(path), "%s: %s" % [asset, path])

func test_every_sound_a_script_plays_is_declared_for_the_warmup() -> void:
	var dirs := ["res://src/bossmaker/visuals/encounter/intro/", "res://src/bossmaker/visuals/encounter/defeat/"]
	var re := RegEx.create_from_string("\"((?:enc|game):[a-z_0-9]+)\"")
	for dir in dirs:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd"):
				continue
			var script: GDScript = load(dir + f)
			var declared: Array = script.get_script_constant_map().get("SOUNDS", [])
			for m in re.search_all(script.source_code):
				assert_true(declared.has(m.get_string(1)), "%s plays %s and declares it" % [f, m.get_string(1)])
	# 全ボス共通の音（題字・とどめ・ファンファーレ・味方の小さな音）
	for key in IntroPlayer.Choreo.COMMON_SOUNDS + VictoryPlayer.COMMON_SOUNDS:
		assert_true(ResourceLoader.exists(IntroPlayer.Audio.path_of(key)), key)

func test_the_title_fits_the_longest_boss_name_and_author() -> void:
	var font := Overlay.jp_font()
	var name := "あ".repeat(RBMCreatorDraft.MAX_BOSS_NAME_LENGTH)
	var author := "い".repeat(RBMCreatorDraft.MAX_AUTHOR_NAME_LENGTH)
	var size := Overlay.fit_size(font, name, author, "制作")
	var credit_w := 22.0 + font.get_string_size("制作  " + author, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	assert_lte(72.0 + font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + credit_w, 1280.0 - 40.0 + 1.0, "name + credit fit (size %d)" % size)
	assert_eq(Overlay.fit_size(font, "スライム", "mina", "制作"), 50, "short names keep the full size")

func test_clear_time_reads_minutes_and_seconds() -> void:
	assert_eq(Banner.time_text(0.4), "0:00")
	assert_eq(Banner.time_text(61.6), "1:02")
	assert_eq(Banner.time_text(600.0), "10:00")

func test_battles_started_without_a_request_behave_as_before() -> void:
	var view := RBMChallengeBattleView.new()
	add_child_autofree(view)
	view.presentation_enabled = false
	var wins := [0]
	view.challenge_won.connect(func(): wins[0] += 1)
	# 頼まれても、演出を見せない窓（テスト）では使わない。頼まれなければもちろん使わない。
	view.request_encounter({"boss_name": "QA", "author": "qa"})
	view.start_battle(_definition("appearance_golem"), RBMBattleUiKit.ALL_VISIBLE, "appearance_golem")
	assert_false(view._encounter.active)
	assert_false(view._is_busy())
	assert_eq(view._encounter_request, {}, "the request is used once")
	for i in 20:
		if view.session.battle.battle_over:
			break
		view.act_attack(view.session.pending_ally_id())
	assert_true(view.session.battle.battle_over)
	assert_true(view._outcome_area.visible, "the result shows at once as before")
	assert_eq(wins[0], 1)

## 決着の攻撃の間に開いたログ・メニューは、勝利演出やテレビの終わりの上に残り、その間は「×」も押せなかった（2026-12-26）。
func test_the_log_and_the_menu_close_when_the_battle_is_decided() -> void:
	var challenge := RBMChallengeBattleView.new()
	add_child_autofree(challenge)
	challenge.presentation_enabled = false
	challenge.start_battle(_definition("appearance_golem", 9999), RBMBattleUiKit.ALL_VISIBLE, "appearance_golem")
	var main := RBMCreatorMain.new()
	add_child_autofree(main)
	await get_tree().process_frame
	main._clear_check_view.open(main.draft)
	main._clear_check_view.presentation_enabled = false
	main._clear_check_view.start_battle(_definition("appearance_golem", 9999), 1)
	await get_tree().process_frame
	for view in [challenge, main._clear_check_view]:
		var tag := str((view.get_script() as Script).get_global_name())
		var log_window := view._log_window_overlay["overlay"] as Control
		(view.find_child("LogButton", true, false) as Button).pressed.emit()
		assert_true(log_window.visible, tag + ": sanity")
		assert_false(view.session.battle.battle_over, tag + ": sanity")
		view._on_presentation_finished()
		assert_true(log_window.visible, tag + ": 戦いの途中では、読んでいるログを閉じない")
		view._world_battle.toggle_menu()
		view.session.battle.boss.hp = 1
		for i in 20:
			if view.session.battle.battle_over:
				break
			view.session.resolve_ally_action({"type": "attack"})
		assert_true(view.session.battle.battle_over, tag + ": sanity")
		view._on_presentation_finished()
		assert_false(log_window.visible, tag + ": 決着でログが閉じる")
		assert_false(view._world_battle.close_menu(), tag + ": 決着でメニューも閉じる")

func test_a_victory_holds_only_the_result_and_cancel_restores_everything() -> void:
	var view := RBMChallengeBattleView.new()
	add_child_autofree(view)
	view.presentation_enabled = false
	view.start_battle(_definition("appearance_golem"), RBMBattleUiKit.ALL_VISIBLE, "appearance_golem")
	for i in 20:
		if view.session.battle.battle_over:
			break
		view.act_attack(view.session.pending_ally_id())
	assert_true(view.session.battle.battle_over)
	var director: RBMEncounterDirector = view._encounter
	var stage: Control = view._battlefield_ally_row.get_meta("visual_stage")
	var boss_visual: Control = stage._visuals["boss"]
	var state_before := JSON.stringify(view.session.battle.presentation_state())
	# 操作の流れで始めた戦闘として、決着の命中を受け取る（presenter の entry_impact と同じ形）
	director.begin_battle({"boss_name": "QA", "author": "qa"})
	director.on_impact({"visual_state": view.session.battle.presentation_state()})
	assert_true(director.holds_outcome())
	assert_true(director.is_playing())
	var audio := view.get_node_or_null("RBMAudio")
	var before: int = audio.history.size() if audio != null else 0
	view.refresh()
	assert_false(view._outcome_area.visible, "the result waits for the victory")
	if audio != null:
		assert_false(audio.history.slice(before).has("victory"), "no decisive victory jingle during the victory")
	assert_true(director.on_presentation_finished())
	assert_false(boss_visual.visible, "the defeat draws the boss itself")
	for i in 5:
		await get_tree().process_frame
	assert_eq(Engine.time_scale, 1.0, "the whole game's time is never changed")
	director.cancel()
	await get_tree().process_frame
	assert_false(director.holds_outcome())
	assert_false(director.is_playing())
	view.refresh()
	assert_true(view._outcome_area.visible)
	assert_true(boss_visual.visible)
	assert_eq(stage.scale, Vector2.ONE)
	assert_eq(stage.position, Vector2.ZERO)
	for n in stage.get_children():
		assert_false(str(n.name).begins_with("Victory"), "no victory layer remains: " + str(n.name))
	assert_eq(JSON.stringify(view.session.battle.presentation_state()), state_before, "the battle state is untouched")

func test_the_warmup_plans_encounter_assets_only_for_challenge_and_clear_check_stages() -> void:
	var session := RBMCreatorTestSession.new(_definition("appearance_golem", 3000), 5)
	var plans := {}
	for with_meta in [false, true]:
		var stage := RBMBattleStage.new()
		stage.size = Vector2(1280, 720)
		stage.set_meta("fullscreen_formation", true)
		if with_meta:
			stage.set_meta("encounter_presentations", true)
		add_child_autofree(stage)
		stage.configure(session.battle, "appearance_golem")
		var warm = stage._presentation_warmup
		plans[with_meta] = warm.plan_from({"battle": session.battle, "boss_id": "golem", "party": ["hero", "butler", "healer", "samurai"]})
	var intro := EncounterAssets.warm_paths("golem", "intro")
	var victory := EncounterAssets.warm_paths("golem", "victory")
	assert_false(plans[false].has(IntroPlayer.Audio.path_of("enc:golem_slam")), "TEST BATTLE does not read the intro")
	assert_false(plans[false].has(IntroPlayer.Audio.path_of("enc:fanfare_b")), "TEST BATTLE does not read the victory")
	for path in intro + victory:
		assert_true(plans[true].has(path), "challenge/clear check read " + path)
	# 登場は戦闘を開くと同時に流れるので先に読み、勝利は後に読む
	assert_lt(plans[true].find(IntroPlayer.Audio.path_of("enc:golem_slam")), plans[true].find(IntroPlayer.Audio.path_of("enc:fanfare_b")))

func test_the_screen_close_calls_back_once_and_is_released() -> void:
	var host := Node.new()
	add_child_autofree(host)
	var calls := [0]
	var layer = ScreenClose.start(host, func(): calls[0] += 1)
	await get_tree().process_frame
	assert_eq(ScreenClose.active_count(get_tree()), 1)
	layer._process(ScreenClose.DURATION * 0.5)
	assert_eq(calls[0], 0, "not before the close ends")
	layer._process(ScreenClose.DURATION)
	layer._process(0.1)
	assert_eq(calls[0], 1, "once when the close ends")
	ScreenClose.release_all(get_tree())
	await get_tree().process_frame
	assert_eq(ScreenClose.active_count(get_tree()), 0)

## 登場は、画面を閉じている層へ「待ってほしいか・後ろに見えているか・何秒待つか」をきく。ただの黒い幕でも、テレビの演出でも答えられる。
## 2026-12-25: 何秒待つかをきく関数が、層の側の関数と同じ名前だったため、ただの黒い幕（もう一度挑戦・クリアチェック）で
## 自分を引数なしで呼んでエラーになっていた。
func test_every_closing_layer_answers_what_the_intro_asks() -> void:
	var host := Node.new()
	add_child_autofree(host)
	ScreenClose.start(host, func(): pass)
	assert_false(ScreenClose.intro_held(get_tree()))
	assert_false(ScreenClose.intro_shown_behind(get_tree()))
	assert_eq(ScreenClose.longest_intro_wait(get_tree()), 0.0, "ただの黒い幕は待たせない")
	for path in ["res://src/bossmaker/visuals/encounter/rbm_screen_close.gd", "res://src/bossmaker/visuals/encounter/rbm_tv_entry.gd", "res://src/bossmaker/author/fx/rbm_author_tv.gd"]:
		for m: Dictionary in (load(path) as GDScript).get_script_method_list():
			if m.name in ["release", "holds_intro", "intro_wait"]:
				assert_eq((m.args as Array).size() - (m.default_args as Array).size(), 0, "%s の %s は引数なしで呼ばれる" % [path.get_file(), m.name])

## 登場の途中で窓を閉じた時など、ステージごと木から外れて、つなぎ直す前に消えても、消えた物をつかんだままの関数が残らない
## （2027-01-02: 「Lambda capture at index 0 was freed」がログに出ていた）。配置の移動だけなら、今までどおりつなぎ直す。
func test_an_intro_that_disappears_right_after_leaving_the_tree_leaves_no_error() -> void:
	for pair in [["rbm_intro_key_base.gd", "_cleanup"], ["rbm_intro_stage_base.gd", "_on_player_exiting"]]:
		for gone in [true, false]:
			var choreo: Object = (load("res://src/bossmaker/visuals/encounter/" + pair[0]) as GDScript).new()
			var player: Node2D = IntroPlayer.new()
			choreo.p = player
			Callable(choreo, pair[1]).call()
			if gone:
				player.free()
			await get_tree().process_frame
			assert_engine_error_count(0, "%s: 消えた後の片付けでエラーが出ない" % pair[0])
			if not gone:
				assert_true(player.tree_exiting.is_connected(Callable(choreo, pair[1])), "%s: 移動だけなら、次に外れる時にもう一度確かめる" % pair[0])
				player.free()

## 閉じる音は事前読み込みの宣言に入っている（再生中に初めて読まない）。登場は閉じ終わった所から始まる。
func test_the_screen_close_plays_its_declared_sound_and_the_intro_starts_where_it_ends() -> void:
	var source := (ScreenClose as GDScript).source_code
	for sound in IntroPlayer.Choreo.COMMON_SOUNDS:
		assert_true(ResourceLoader.exists(IntroPlayer.Audio.path_of(sound)), sound)
	assert_true(source.contains("\"enc:crt_off\""))
	assert_true(IntroPlayer.Choreo.COMMON_SOUNDS.has("enc:crt_off"), "declared for the warmup")
	var shader := load("res://src/bossmaker/visuals/encounter/rbm_screen_close.gdshader") as Shader
	assert_true(shader.code.contains("hint_screen_texture"), "reads the screen on the GPU only")
	assert_eq(ScreenClose.DURATION, IntroPlayer.START_AGE, "the intros start where the close ends")

## ドット絵の窓は挑戦だけ。クリアチェックは「まだ作っている」場面なので今までの見た目（ユーザーの決定 2026-12-16）。
func test_only_the_challenge_uses_the_pixel_title() -> void:
	for mode in ["challenge", "clear_check", "test"]:
		var view: Control
		match mode:
			"test": view = RBMCreatorTestBattleView.new()
			"clear_check": view = RBMCreatorClearCheckView.new()
			_: view = RBMChallengeBattleView.new()
		add_child_autofree(view)
		view.size = Vector2(1280, 720)
		if mode != "challenge":
			view.setup(null)
		await get_tree().process_frame
		assert_eq(IntroPlayer.is_pixel_battle(view), mode == "challenge", mode)
	assert_false(IntroPlayer.is_pixel_battle(null))

## 2026-12-16 ボス名の札も戦闘画面と同じ青い窓とドットの字。一番長い名前・作者名でも、画面と帯の間に収まる。
func test_the_pixel_title_window_fits_the_longest_names() -> void:
	var overlay := Overlay.new()
	add_child_autofree(overlay)
	for name in ["竜", "あ".repeat(RBMCreatorDraft.MAX_BOSS_NAME_LENGTH), "W".repeat(RBMCreatorDraft.MAX_BOSS_NAME_LENGTH)]:
		for author in ["", "い".repeat(RBMCreatorDraft.MAX_AUTHOR_NAME_LENGTH)]:
			var r: Rect2 = overlay.pixel_title_rect(name, author, "BOSS BATTLE")
			var size := Overlay.pixel_name_size(name)
			assert_true(Overlay.PX_NAME_SIZES.has(size), "a whole multiple of the 12 dot font")
			var inner := r.size.x - Overlay.PX_TITLE_PAD * 2.0
			assert_gte(inner, RBMBattleHudPixel.text_width(RBMBattleHudPixel.jp_regular(), name, size), "the name is inside the window")
			assert_lte(r.end.x, Overlay.SCREEN.x - 40.0)
			assert_lt(r.end.y, Overlay.SCREEN.y - Overlay.LETTERBOX_H, "above the bottom bar")
			assert_gt(r.position.y, Overlay.LETTERBOX_H)
			assert_eq(Vector2(fmod(r.position.x, 2.0), fmod(r.position.y, 2.0)), Vector2.ZERO, "on the dot grid")

func test_the_title_uses_the_pixel_window_only_in_pixel_battles() -> void:
	var overlay := Overlay.new()
	add_child_autofree(overlay)
	assert_false(overlay.pixel_style, "the victory screen and other users keep their look")
	assert_true((IntroPlayer as GDScript).source_code.contains("overlay.pixel_style = is_pixel_battle(view)"))

func test_the_stage_motion_speed_changes_only_the_current_motion() -> void:
	var stage := RBMBattleStage.new()
	add_child_autofree(stage)
	stage.set_motion_speed(0.3)   # 動きが無い時は何もしない
	var tw := stage.create_tween()
	tw.tween_interval(1.0)
	stage._tween = tw
	stage.set_motion_speed(0.3)
	assert_eq(Engine.time_scale, 1.0)
	stage.set_motion_speed(1.0)
	tw.kill()
	stage._tween = null

## 粒の煙のかたまり（puff）の円は、1つの三角形の並びにまとめて描く（2026-12-05、ぬいぐるみの覚醒後の
## 耐久勝利の退場で綿が噴き出す瞬間の停止の修正。2026-12-25 に残りの粒も同じまとめ描きにした）。画素が1つずつ描いた時と同じかは実GPU（tools/verify_encounter_fx_batch_gpu.gd）で比べる。
## ここでは、既定でまとめて描くこと・円がエンジンの draw_circle と同じ64角形の扇形の並びであること・描いて残らないことを確かめる。
func test_the_smoke_puffs_are_drawn_as_batched_circles_like_draw_circle() -> void:
	const FX = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_fx.gd")
	assert_true(FX.batch_shapes, "batched by default")
	var circle := FX.ShapeBatch.new()
	circle.circle(Vector2.ZERO, 1.0, Color.WHITE)
	var tris := PackedVector2Array()
	for i in circle._indices:
		tris.append(circle._points[i])
	assert_eq(tris.size(), 64 * 3, "64 fan triangles like draw_circle")
	for i in range(64):
		assert_eq(tris[i * 3], Vector2.ZERO, "every triangle starts at the centre")
		assert_eq(tris[i * 3 + 2], tris[(i + 1) * 3 + 1] if i < 63 else tris[i * 3 + 2], "neighbouring triangles share the rim point")
	assert_eq(tris[1], Vector2(1, 0))
	var fx: Node2D = FX.new()
	add_child_autofree(fx)
	fx.puff(Vector2(200, 200), 8, 60, Color(0.96, 0.95, 0.92, 0.95), 0.6, 0.5, 1.2)
	fx.sparks(Vector2(220, 180), 4, Color.WHITE, Color.ORANGE)
	fx.puff(Vector2(260, 200), 8, 60, Color(0.5, 0.48, 0.5, 0.7))
	for i in range(3):
		fx.advance(1.0 / 60.0)
		await get_tree().process_frame
	assert_true(fx._batch.is_empty(), "every batch is handed to the engine within the frame")
