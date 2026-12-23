extends "res://tools/verify_encounter_gpu.gd"
## 挑戦の戦闘の終わり「テレビのエンディング」（src/bossmaker/visuals/encounter/rbm_tv_ending.gd、2026-12-17）の実GPU検証。
## 本物の RBMGameRoot で、本物の操作の流れ（オンライン一覧 → 行を選ぶ → 「挑戦する」→ 登場 → 戦う → 終わり → メニュー）を確かめる。
## 通信はしない（一覧は RBMFakeBossApiAdapter、記録は受け取るだけの記録係）。保存先は出力フォルダの中だけ。
## 確かめること（場合ごと）:
##   勝ち: VICTORY! が出てから決まった時刻にテレビへ引き始める / 負け: 決着の命中で味方が倒れる・演出の終わりで始まる /
##   HUD が消える / 今までの決着の音（victory・defeat）は鳴らない / 文・数字が戦闘と同じ / メニューの2つのボタンがテレビの絵の中にあり、
##   出るまでは押せず、出たら先頭にフォーカスがある / 下キーで2つ目へ移り、消えている戦闘のボタンへは行かない /
##   「もう一度挑戦」で元の見た目（HUD・味方・音）に戻って登場から始まる / 「挑戦一覧へ」で戻る / 戦闘の状態が変わらない /
##   実時間のフレーム時間（決着の命中から、テレビの絵に替わってメニューが出るまで）
## 引数: --cases=win:dragon:hero+butler+healer+samurai,lose:musha,survive:lion:hero（勝敗:ボス:味方。味方は省略可）
##       --locale=en --1080 --time=night|day（部屋とテレビの朝・夜。省略=今の時刻） --name=<ボス名> --marks=2.4,4.0,8.0（終わりの時刻 t に画面を保存。計測の時は付けない）
## 起動: godot --path . res://tools/gpu_runner.tscn -- --tool=res://tools/verify_tv_ending_gpu.gd --output=<dir> [引数]
const Ending = preload("res://src/bossmaker/visuals/encounter/rbm_tv_ending.gd")
const Pictures = preload("res://src/bossmaker/visuals/encounter/rbm_tv_entry_pictures.gd")
const CASES := "win:dragon:hero+butler+healer+samurai,lose:musha:hero+butler+healer+samurai,survive:golem:tank+hero+healer,win:lion:tank,lose:clock:healer+tank"
const TITLES := {"slime": "紅玉スライム", "wolf": "蒼牙の狼", "knight": "黒鉄の騎士団長", "dragon": "翠鱗の竜", "ghost": "宵闇の亡霊",
	"golem": "岩窟の番人", "musha": "錆びた武者・零", "astronaut": "月面の迷子", "gentleman": "霧の紳士", "hero_boss": "鋼鉄のヒーロー",
	"lion": "黄金の審判", "flower": "白磁のカラー", "lava": "熔鉱炉の番人", "clock": "振り子の給仕長", "plush": "ぬいぐるみ"}

var kind := "win"
var members: Array = []
var awakened := false

func run_gpu_verification(scene_tree: SceneTree, directory: String) -> int:
	tree = scene_tree
	out = directory
	DirAccess.make_dir_recursive_absolute(out)
	if "--1080" in OS.get_cmdline_user_args():
		tree.root.size = Vector2i(1920, 1080)
	Pictures.forced_time = _arg("time", "")
	RBMSupabaseConfig.set_local_config_path_for_testing("res://__audit_no_supabase__.env")
	for entry in _arg("cases", CASES).split(","):
		var parts := entry.split(":")
		kind = parts[0]
		members = Array(parts[2].split("+")) if parts.size() > 2 and not parts[2].is_empty() else ["hero", "butler", "healer", "samurai"]
		awakened = parts[1].ends_with("_awakened")
		await _ending_case(parts[1].trim_suffix("_awakened"), "%s_%s_%d" % [kind, parts[1], members.size()])
	var bad := checks.filter(func(c): return not c.ok).size()
	var f := FileAccess.open(out.path_join("tv-ending-report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks": checks, "failed": bad, "perf": perf_results, "window": [tree.root.size.x, tree.root.size.y]}, "  "))
	f.close()
	print("TV_ENDING_GPU_DONE checks=", checks.size(), " failed=", bad, " window=", tree.root.size)
	_gpu_verification_completed = true
	return 0 if bad == 0 else 1

func _draft(boss: String, _hp: int) -> RBMCreatorDraft:
	TranslationServer.set_locale(_arg("locale", "ja"))
	var d := RBMCreatorDraft.new()
	d.boss_name = _arg("name", TITLES.get(boss, boss))
	d.appearance_id = "appearance_" + boss
	d.author_name = "mina"
	d.battle_background = "night"
	var lost := kind == "lose"
	d.set_creator_mode(RBMCreatorDraft.CREATOR_MODE_ADVANCED if kind == "survive" else RBMCreatorDraft.CREATOR_MODE_SIMPLE)
	d.hp = 1 if kind == "win" else 60000
	d.atk = 980 if lost else 40
	d.spd = 500 if lost else 1
	var hit := d.add_skill({"name": "終の一閃", "type": "attack", "target": "all" if lost else "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	if kind == "survive":
		d.add_turn_action({"mode": "fixed", "entries": [{"skill_id": hit}]})
		d.set_victory_survive_turns(2 if awakened else 1)
	else:
		d.normal_actions_enabled = true
		d.normal_action_percentages[hit] = 100.0
	if awakened:
		d.hp = 60000
		d.set_awakening({"conditions": [{"type": "turn_at_least", "turn": 1 if lost else 2}], "condition_logic": "AND", "buff": {}, "heal": {}})
	for c in members:
		d.add_party_character(c)
	d.record_clear_check_success()
	d.publish()
	return d

## 決着の前後に割り込みたい派生の道具（録画）用。
func _on_decided() -> void:
	pass

func _ending_case(boss: String, tag: String) -> void:
	await _boot_challenge(boss, 1)
	var presenter: Node = null
	var v := {"impact": -1.0, "finished": -1.0, "fallen": 0, "state": "", "t": 0.0}
	_click_now(_start_button("challenge").get_global_rect().get_center())
	while view.get("session") == null or not is_instance_valid(view.get("_presenter")):
		await tree.process_frame
	presenter = view.get("_presenter")
	presenter.connect("entry_impact", func(entry: Dictionary):
		if v.impact < 0.0 and bool((entry.get("visual_state", {}) as Dictionary).get("battle_over", false)):
			v.impact = v.t
			v.fallen = _stage().find_children("FallenAllies", "", false, false).size()
			_on_decided())
	presenter.connect("finished", func():
		if v.impact >= 0.0 and v.finished < 0.0:
			v.finished = v.t
			v.state = _state_json())
	var audio: Node = RBMAudio_for(view)
	var outcome: Control = view.get("_outcome_area")
	var measuring := false
	var marks := Array(_arg("marks", "").split(",", false)).map(func(m): return float(m))
	var seen := {"start": -1.0, "victory_t": -1.0, "hud_gone": false, "early": false, "age0": -1.0, "menu": -1.0, "slowest_t": -1.0, "slowest": 0.0}
	var guard := 0
	while seen.menu < 0.0 and guard < 9000:
		guard += 1
		var battle: RBMBattle = view.get("session").battle
		var ally := int(view.get("session").pending_ally_id())
		if not battle.battle_over and ally >= 0 and not bool(view.call("_is_busy")) and _any_enabled():
			if kind == "survive" or (awakened and battle.current_turn < 3):
				view.act_defend(ally)
			elif kind == "win":
				if awakened:
					battle.boss.hp = 1
				view.act_attack(ally)
			else:
				view.act_defend(ally)
		await tree.process_frame
		var dt := tree.root.get_process_delta_time()
		v.t += dt
		if v.impact >= 0.0 and not measuring:
			measuring = true
			await _perf_start()
		if measuring:
			_perf_sample()
		var ending: Control = outcome.get("_tv")
		if not is_instance_valid(ending) or not bool(ending.call("is_on")):
			continue
		var at := float(ending.get("t"))
		if seen.start < 0.0:
			seen.start = v.t
			seen.age0 = at
		if dt > seen.slowest:
			seen.slowest = dt
			seen.slowest_t = at
		if at < float(ending.call("_menu_at")) and (view.get("_retry_button") as Button).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			seen.early = true
		while not marks.is_empty() and at >= marks[0]:
			await RenderingServer.frame_post_draw
			tree.root.get_texture().get_image().save_png(out.path_join("%s_%05.2f.png" % [tag, marks.pop_front()]))
		if bool(ending.call("is_menu_ready")):
			seen.menu = at
	var perf := _perf_result()
	perf_results.append({"tag": tag, "perf": perf, "slowest_ms": snappedf(seen.slowest * 1000.0, 0.1), "slowest_at_t": snappedf(seen.slowest_t, 0.01)})
	print("PERF ", tag, " ", JSON.stringify(perf), " ending slowest ", snappedf(seen.slowest * 1000.0, 0.1), "ms at t=", snappedf(seen.slowest_t, 0.01))
	var ending: Control = outcome.get("_tv")
	if not is_instance_valid(ending) or seen.menu < 0.0:
		_check(tag + " 終わりの画面がメニューまで進む", false, v)
		await _shutdown()
		return
	var battle: RBMBattle = view.get("session").battle
	_check(tag + " 勝敗", battle.battle_over and battle.winner == ("boss" if kind == "lose" else "ally"))
	if kind == "lose":
		_check(tag + " 決着の命中で味方が倒れる", v.fallen == 1)
		_check(tag + " 演出の終わりで始まる", seen.age0 < 0.05 and seen.start - v.finished < 0.1, "t=%.2f" % seen.age0)
	else:
		_check(tag + " VICTORY! の決まった時刻にテレビへ引き始める", absf(seen.age0 - Ending.PULL_WON) < 0.06, "t=%.2f" % seen.age0)
		_check(tag + " 撃破の演出の層が、終わりの後ろに残っていてもテレビより上に出ない", not (director.get("_victory").get("overlay") as CanvasLayer).visible)
	_check(tag + " HUD が消えている", _hud_alpha() == 0.0, _hud_alpha())
	_check(tag + " 今までの決着の音は鳴らない", audio == null or not _history_has(audio, 0, ["victory", "defeat"]))
	_check(tag + " メニューが出るまで押せない", not seen.early)
	_check(tag + " 文", str(ending.call("message")).contains(battle.boss.display_name) or kind == "lose", ending.call("message"))
	var stats: PackedStringArray = ending.call("stat_texts")
	_check(tag + " ターンが戦闘と同じ", stats[0].ends_with(" %d" % (int(director.get("final_turn")) if kind != "lose" else battle.current_turn)), stats)
	_check(tag + " クリアタイムは勝った時だけ", stats.size() == (1 if kind == "lose" else 2))
	_check(tag + " 戦闘の状態が変わらない", v.state == _state_json())
	var retry := view.get("_retry_button") as Button
	var back := view.get("_return_button") as Button
	var screen: Rect2 = Ending.PICTURE
	_check(tag + " 2つのボタンがテレビの絵の中にある", screen.encloses(retry.get_global_rect()) and screen.encloses(back.get_global_rect()), [retry.get_global_rect(), back.get_global_rect()])
	await _frames(2)
	_check(tag + " 先頭のボタンにフォーカス", retry.has_focus())
	await _key(KEY_DOWN)
	_check(tag + " 下キーで2つ目", back.has_focus() and int(ending.call("selected_row")) == 1)
	await _key(KEY_DOWN)
	await _key(KEY_TAB)
	_check(tag + " キーはメニューの中だけを回る", retry.has_focus() or back.has_focus())
	while not marks.is_empty() and float(ending.get("t")) < marks[0] + 0.1:
		await tree.process_frame
		if float(ending.get("t")) >= marks[0]:
			await RenderingServer.frame_post_draw
			tree.root.get_texture().get_image().save_png(out.path_join("%s_%05.2f.png" % [tag, marks.pop_front()]))
			if marks.is_empty():
				break
	if _arg("after", "1") == "1":
		_click_now(retry.get_global_rect().get_center())
		var wait := 0.0
		while not is_instance_valid(director.get("_intro")) and wait < 8.0:
			await tree.process_frame
			wait += tree.root.get_process_delta_time()
		_check(tag + " もう一度挑戦: 登場から始まる", is_instance_valid(director.get("_intro")))
		_check(tag + " もう一度挑戦: 終わりの画面が消える", not outcome.visible and not ending.visible and not bool(ending.call("is_on")))
		_check(tag + " もう一度挑戦: 味方が立っている", _standing() and _stage().find_children("FallenAllies", "", false, false).is_empty())
		wait = 0.0
		while (bool(director.call("is_playing")) or bool(view.call("_is_busy")) or (kind != "lose" and not _any_enabled())) and wait < 12.0 and not battle_over():
			await tree.process_frame
			wait += tree.root.get_process_delta_time()
		_check(tag + " もう一度挑戦: HUD が戻る", battle_over() or _hud_alpha() == 1.0, _hud_alpha())
	await _shutdown()

func battle_over() -> bool:
	return bool(view.get("session").battle.battle_over)

func _standing() -> bool:
	var visuals: Dictionary = _stage().get("_visuals")
	for key in _stage().get("_party_keys"):
		if not (visuals[key] as Control).visible:
			return false
	return true

## 戦闘の情報（結果の画面・確認の窓を除く）の濃さ。ばらばらなら -1。
func _hud_alpha() -> float:
	var a := -2.0
	for c in _hud().get_children():
		if c is Control and not str(c.name) in ["OutcomeDialog", "RestartDialog", "QuitDialog"]:
			if a != -2.0 and not is_equal_approx(a, (c as Control).modulate.a):
				return -1.0
			a = (c as Control).modulate.a
	return a

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
		await tree.process_frame
	await tree.process_frame
