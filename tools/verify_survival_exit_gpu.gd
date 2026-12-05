extends "res://tools/verify_encounter_gpu.gd"
## 耐久勝利（HARDCORE の勝利条件「指定ターンを生き残る」で勝った時）のボスごとの退場（2026-12-04 覚醒前15体を採用・本番実装、
## 2026-12-05 覚醒後10体の「力尽きる」を採用・本番実装）の実GPU検証。
## 本物の RBMGameRoot で、本物のクリアチェックを最後まで進める（保存したボス戦を開く → クリアチェック → 開始 → 登場 →
## 味方は防御だけで耐える → 耐久成功 → 退場 → 味方の反応・「耐久成功！」→ 結果パネル）。通信はしない。保存先は出力フォルダの中だけ。
## 確かめること（ボスごと）:
##   本番の表（RBMVictoryPlayer.SURVIVAL）のそのボスの退場が流れる / 退場の間は Engine.time_scale が 1 のまま /
##   結果パネルは演出の間は出ず、後に出る / 演出の前後で戦闘の状態が変わらない / 決着の音（victory）は鳴らない /
##   退場が作った物（粒の層・吹き出し・武者の溶ける体）が結果パネルまで残る（配置の移動で途中で消えない）/
##   覚醒後の最後のせりふが今の言語で出る（--locale=en なら英語）/ 覚醒後の機械武者は結果パネルの時も地面に墨が残る /
##   実時間のフレーム時間（最後のコマンドを入れた時から結果パネルまで。平均fps・最悪・20ms超・33ms超）/ マスターの音の最大
## 引数: --bosses=slime,golem,...（省略時は15体）--forms=normal,awakened（省略時は normal。覚醒後は「2ターン目から覚醒・2ターン耐える」。覚醒後の姿がある10体だけに使う）
##       --locale=en（英語で。覚醒後の吹き出しが英語になる）
##       --repeat=2（同じ起動の中で2回ずつ。初回だけの停止か毎回の重さかを分ける）--1080（1920×1080 の全画面）
##       --shots=1（要所の画面を保存。読み出しで止まるので、計測の時は付けない）
## 起動: godot --path . res://tools/gpu_runner.tscn -- --tool=res://tools/verify_survival_exit_gpu.gd --output=<dir> [--repeat=2] [--1080]
const VictoryPlayer = preload("res://src/bossmaker/visuals/encounter/rbm_victory_player.gd")
const BOSSES15 := ["slime", "golem", "wolf", "knight", "dragon", "ghost", "astronaut", "gentleman", "musha",
	"hero_boss", "lion", "flower", "lava", "clock", "plush"]
const NAMES15 := {"slime": "紅玉スライム", "wolf": "蒼牙の狼", "knight": "黒鉄の騎士団長", "dragon": "翠鱗の竜", "ghost": "宵闇の亡霊",
	"golem": "岩窟の番人", "musha": "朽ちた機械武者・零式", "astronaut": "月面の迷子", "gentleman": "霧の紳士",
	"hero_boss": "鋼鉄のヒーロー", "lion": "金環の聖獣", "flower": "白磁のカラー", "lava": "熔鉱炉の番人", "clock": "振り子の給仕長",
	"plush": "ぬいぐるみ"}
## 5人全員が勝利の動きに出るよう、ボスごとに入れ替える（試作の撮影と同じ組み合わせ）。
const PARTY15 := {
	"slime": ["hero", "butler", "healer", "samurai"], "wolf": ["tank", "hero", "healer", "samurai"],
	"knight": ["hero", "butler", "healer", "tank"], "dragon": ["hero", "butler", "healer", "samurai"],
	"ghost": ["tank", "butler", "healer", "samurai"], "golem": ["tank", "hero", "healer", "samurai"],
	"musha": ["hero", "butler", "healer", "samurai"], "astronaut": ["hero", "tank", "healer", "butler"],
	"gentleman": ["hero", "butler", "tank", "samurai"], "hero_boss": ["hero", "butler", "healer", "tank"],
	"lion": ["hero", "samurai", "healer", "tank"], "flower": ["butler", "hero", "healer", "samurai"],
	"lava": ["tank", "hero", "healer", "butler"], "clock": ["butler", "hero", "healer", "samurai"],
	"plush": ["healer", "hero", "tank", "samurai"],
}
var awakened_case := false
var audio_peak_db := -200.0

func run_gpu_verification(scene_tree: SceneTree, directory: String) -> int:
	tree = scene_tree
	out = directory
	tree.root.mode = Window.MODE_WINDOWED
	tree.root.size = Vector2i(1280, 720)
	if "--1080" in OS.get_cmdline_user_args():
		tree.root.mode = Window.MODE_FULLSCREEN
		tree.root.size = Vector2i(1920, 1080)
	DirAccess.make_dir_recursive_absolute(out)
	TranslationServer.set_locale(_arg("locale", "ja"))
	var repeat := maxi(1, int(_arg("repeat", "1")))
	tree.process_frame.connect(_observe_audio)
	for b in _arg("bosses", ",".join(BOSSES15)).split(","):
		for form in _arg("forms", "normal").split(","):
			awakened_case = form == "awakened"
			for i in repeat:
				await _one(str(b), i + 1)
	tree.process_frame.disconnect(_observe_audio)
	var bad := checks.filter(func(c): return not c.ok).size()
	var f := FileAccess.open(out.path_join("survival-report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks": checks, "failed": bad, "perf": perf_results, "window": [tree.root.size.x, tree.root.size.y],
		"adapter": RenderingServer.get_video_adapter_name(), "audio_peak_db": snappedf(audio_peak_db, 0.01)}, "  "))
	f.close()
	print("SURVIVAL_GPU_DONE checks=", checks.size(), " failed=", bad, " window=", tree.root.size, " peak_db=", snappedf(audio_peak_db, 0.01))
	_gpu_verification_completed = true
	return 0 if bad == 0 else 1

func _observe_audio() -> void:
	audio_peak_db = maxf(audio_peak_db, maxf(AudioServer.get_bus_peak_volume_left_db(0, 0), AudioServer.get_bus_peak_volume_right_db(0, 0)))

func _draft(boss: String, _hp: int) -> RBMCreatorDraft:
	var d := RBMCreatorDraft.new()
	d.boss_name = NAMES15.get(boss, boss)
	d.appearance_id = "appearance_" + boss
	d.set_creator_mode(RBMCreatorDraft.CREATOR_MODE_ADVANCED)
	d.hp = 99999
	d.atk = 40
	d.spd = 1
	d.author_name = "verify"
	var hit := d.add_skill({"name": "強襲", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	d.add_turn_action({"mode": "fixed", "entries": [{"skill_id": hit}]})
	if awakened_case:
		d.set_awakening({"conditions": [{"type": "turn_at_least", "turn": 2}], "condition_logic": "AND", "buff": {}, "heal": {}})
		d.set_victory_survive_turns(2)
	else:
		d.set_victory_survive_turns(1)
	for c in PARTY15.get(boss, ["hero", "butler", "healer", "samurai"]):
		d.add_party_character(c)
	return d

func _one(boss: String, round_no: int) -> void:
	var tag := "%s%s#%d" % [boss, "_awakened" if awakened_case else "", round_no]
	await _boot_clear_check(boss, 1)
	if director == null or view == null:
		_check(tag + " クリアチェックの画面が開く", false)
		await _shutdown()
		return
	_click_now(_start_button("clear_check").get_global_rect().get_center())
	# 登場が終わり、コマンドを押せるまで
	var waited := 0.0
	while (bool(director.call("is_playing")) or bool(view.call("_is_busy")) or not _any_enabled()) and waited < 30.0:
		await tree.process_frame
		waited += tree.root.get_process_delta_time()
	var battle: RBMBattle = view.get("session").battle
	var survive := 2 if awakened_case else 1
	var presenter: Node = view.get("_presenter")
	var audio: Node = RBMAudio_for(view)
	var outcome: Control = view.get("_outcome_area")
	var v := {"t": 0.0, "finished": -1.0, "result": -1.0, "survived_seen": false, "state_begin": "", "time_scale_ok": true,
		"outcome_hidden": true, "script": null, "exit_started": -1.0, "made": [], "line": "", "exit": null}
	presenter.connect("entry_impact", func(entry: Dictionary):
		if str(entry.get("action", "")) == "survived":
			v.survived_seen = true)
	presenter.connect("finished", func():
		if battle.battle_over and v.finished < 0.0:
			v.finished = v.t
			v.state_begin = _state_json())
	director.connect("victory_result_shown", func(): v.result = v.t)
	var history_before: int = audio.get("history").size() if audio != null else 0
	var guard := 0
	var measuring := false
	while v.result < 0.0 and v.t < 40.0 and guard < 4000:
		guard += 1
		var ally := int(view.get("session").pending_ally_id())
		if not battle.battle_over and ally >= 0 and not bool(view.call("_is_busy")) and _any_enabled():
			if battle.current_turn >= survive and not measuring:
				# 最後のターンの最後のコマンドの前から、結果パネルまでを測る
				measuring = true
				await _perf_start()
			view.act_defend(ally)
		await tree.process_frame
		if measuring:
			v.t += tree.root.get_process_delta_time()
			_perf_sample()
			if _arg("trace", "") == "1":
				_trace(tag, v.t)
		if not is_equal_approx(Engine.time_scale, 1.0):
			v.time_scale_ok = false
		var vp = director.get("_victory")
		if v.script == null and is_instance_valid(vp) and vp.get("defeat") != null and str(director.get("_victory_state")) == "playing":
			v.script = vp.get("defeat").get_script()
			v.exit_started = v.t
			# 退場が作った物（粒の層・吹き出し・武者の溶ける体）。結果パネルまで残るかを後で確かめる
			v.exit = vp.get("defeat")
			for key in ["host", "_bubble", "_body"]:
				var n = v.exit.get(key)
				if typeof(n) == TYPE_OBJECT and is_instance_valid(n):
					v.made.append([key, n])
		if v.exit != null and str(v.line).is_empty() and "line_text" in v.exit:
			v.line = str(v.exit.get("line_text"))
		if v.finished >= 0.0 and v.result < 0.0 and str(director.get("_victory_state")) != "shown" and outcome.visible:
			v.outcome_hidden = false
	var dts_all: Array = (_perf.get("dts", []) as Array).duplicate()
	var perf := _perf_result() if measuring else {}
	var exit_perf := _window_stats(dts_all, v.finished, v.result)
	perf_results.append({"tag": tag, "perf": perf, "exit_perf": exit_perf, "exit_started_s": snappedf(v.exit_started, 0.01), "finished_s": snappedf(v.finished, 0.01),
		"result_s": snappedf(v.result, 0.01)})
	print("SURVIVAL_PERF ", tag, " turn=", JSON.stringify(perf), " exit_only=", JSON.stringify(exit_perf), " exit=", snappedf(v.exit_started, 0.01), " result=", snappedf(v.result, 0.01))
	await _frames(3)
	var expected: Script = VictoryPlayer.survival_script(boss + ("_awakened" if awakened_case else ""))
	_check(tag + " 耐久成功で勝つ", battle.battle_over and battle.winner == "ally" and v.survived_seen, "turn %d" % battle.current_turn)
	_check(tag + " 本番の表のそのボスの退場が流れる", v.script == expected, str(v.script.resource_path if v.script != null else "なし"))
	_check(tag + " 退場の間もゲーム全体の時間は 1 のまま", v.time_scale_ok and is_equal_approx(Engine.time_scale, 1.0))
	_check(tag + " 結果パネルは演出の間は出ない", v.outcome_hidden)
	_check(tag + " 演出の後に結果パネルが出る", v.result >= 0.0 and outcome.visible, "最後の行動の終わりから結果まで %.2f 秒" % (v.result - v.finished))
	_check(tag + " 演出の前後で戦闘の状態が変わらない", v.state_begin != "" and v.state_begin == _state_json())
	_check(tag + " 決着の音（victory / クリアチェック成功）は鳴らない", audio == null or not _history_has(audio, history_before, ["victory", "ui_clear_check_success"]))
	# 決着の後の配置の移動（ステージごと木から外れて戻る）で、退場が作った物を途中で消さない（2026-12-05 の不具合）
	var lost: Array = []
	for pair in v.made:
		var n = pair[1]
		if not (is_instance_valid(n) and not n.is_queued_for_deletion() and n.is_inside_tree()):
			lost.append(pair[0])
	_check(tag + " 退場が作った物（粒の層・吹き出し・武者の溶ける体）が結果パネルまで残る", lost.is_empty(),
		("消えた: " + ", ".join(lost)) if not lost.is_empty() else "%d 個" % v.made.size())
	if awakened_case and boss in ["musha", "hero_boss", "lion", "flower", "clock", "gentleman"]:
		var english := not TranslationServer.get_locale().begins_with("ja")
		var japanese := false
		for c in str(v.line):
			if c.unicode_at(0) >= 0x3040 and c.unicode_at(0) <= 0x9FFF:
				japanese = true
		_check(tag + " 最後のせりふが今の言語で出る", not str(v.line).is_empty() and (v.line == "……" or japanese != english), str(v.line).c_escape())
	if awakened_case and boss == "musha":
		var ink: Node = (director.call("stage") as Node).get("_musha_ink")
		_check(tag + " 結果パネルの時も地面に墨が残る（墨のオーラは消えたまま）", is_instance_valid(ink) and not ink.is_processing()
			and is_equal_approx(float(ink.get("em_pool")), 1.0) and is_equal_approx(float(ink.get("em_aura")), 0.0))
	await _shot(tag.replace("#", "_") + "_result")
	await _shutdown()

## 退場だけ（最後の行動の演出が終わった時＝退場の始まり 〜 結果パネル）のフレーム時間。dts は計測の始まりからの各コマの経過（ms）。
func _window_stats(dts: Array, from_s: float, to_s: float) -> Dictionary:
	if from_s < 0.0 or to_s <= from_s:
		return {}
	var t := 0.0
	var picked: Array = []
	for d in dts:
		t += float(d) / 1000.0
		if t > from_s and t <= to_s + 0.0001:
			picked.append(float(d))
	if picked.size() < 3:
		return {}
	var total := 0.0
	var worst := 0.0
	var over20 := 0
	var over33 := 0
	for d in picked:
		total += d
		worst = maxf(worst, d)
		if d > 20.0: over20 += 1
		if d > 33.4: over33 += 1
	return {"frames": picked.size(), "avg_fps": snappedf(1000.0 * picked.size() / total, 0.1), "worst_ms": snappedf(worst, 0.1), "over20": over20, "over33": over33}

## --trace=1: 25ms を超えたコマの時刻と、その時の勝利演出の状態・物の数・テクスチャのメモリの増え方（読み込み・転送の手がかり）。
var _last_res := -1.0
var _last_tex := -1.0
var _last_obj := -1.0
var _last_us := 0
func _trace(tag: String, t: float) -> void:
	var now := Time.get_ticks_usec()
	var res := Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	var tex := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	var obj := Performance.get_monitor(Performance.OBJECT_COUNT)
	var dt := (now - _last_us) / 1000.0
	if _last_us > 0 and dt > 25.0:
		var vp = director.get("_victory")
		var vstate := str(vp.get("state")) if is_instance_valid(vp) else "-"
		var age := float(vp.get("age")) if is_instance_valid(vp) else -1.0
		var tl: Array = vp.get("timeline_log") if is_instance_valid(vp) else []
		print("SURVIVAL_SLOW %s t=%.2f dt=%.1f dir=%s vp=%s age=%.2f last=%s proc=%.1fms res%+d tex%+.0fKB obj%+d" % [tag, t, dt, str(director.get("_victory_state")), vstate, age,
			str(tl.slice(maxi(0, tl.size() - 2))), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, int(res - _last_res), (tex - _last_tex) / 1024.0, int(obj - _last_obj)])
	_last_us = now
	_last_res = res
	_last_tex = tex
	_last_obj = obj
