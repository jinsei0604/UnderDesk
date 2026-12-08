extends "res://tools/verify_battle_visuals_gpu.gd"
## 味方の大技のエフェクト（2026-12-02 採用。src/bossmaker/visuals/party_fx/）の実 GPU 確認と実時間の計測。
## 本物の挑戦の戦闘画面（RBMChallengeBattleView）で、エフェクトのある技を1つずつ流し、同じ起動の中で2回ずつ測る
## （1回目＝初めて使う時の停止があるか、2回目＝毎回の重さ）。録画モードでは測らない（実時間でだけ意味がある）。
## 起動: godot --path . -s res://tools/verify_party_fx_gpu.gd [-- --1080] [--only=hero_burst_slash,...] [--once] [--boss=appearance_musha] [--pixels]
## --once: 1回ずつだけ流す（--write-movie で確認用の動画を撮る時。録画モードの数値は性能の判断に使わない）
## --boss=<外見>: 相手のボス（既定は騎士）。--pixels: 画面全体の処理（_post）が出ている最初のコマで時間を止め、エフェクトの層を
##   消した画面と比べて、エフェクトが本当に画面に出ているかを画素で確かめる（2026-12-07。機械武者の墨の BackBufferCopy の後で
##   _post が古い画面を読み、エフェクトを塗りつぶしていた不具合）。比べるのは命中の後で _post が出ている最初のコマ。
##   直す前の形（_post の直前の写し直しを止めた画面）と今の画面の差（fix）も出す（機械武者では大きく、他のボスでは0）。
##   時間を止めて比べるので、--pixels の時の実時間の数値は使わない。
## --no-post-copy: _post の直前の写し直しを止める（直す前の形。重さを前と比べる時だけ）。
## 出力: PARTY_FX_CASE <技> run=<1|2> fx=<エフェクトが出たか> impacts=<命中の数> partials=<小さな数字の回数> avg=… worst=… over20=… over33=… n=…
##       PARTY_FX_PIXELS <技> shown=<エフェクトで変わった画素> fix=<直す前の形との差の画素> OK|NG
##       PARTY_FX_GPU_DONE passed=<true|false>

var APPEARANCE := "appearance_knight"
## --pixels: エフェクトが出ているとみなす、変わった画素の最小の数（1280×720 の戦場の帯の中。背景の小さな動きは数百画素まで）
const MIN_FX_PIXELS := 2000
var _pixels := false
var _pixel_checked := false
var _no_post_copy := false
## エフェクトのある技（party_fx.gd の ACTION_FX と、決め技の層の3つ）と、何回も当たる技の小さな数字の回数
const CASES := {
	"hero_blaze_all": 0, "hero_burst_slash": 6, "butler_ice_storm": 4, "butler_grand_ice": 2,
	"healer_shock": 0, "healer_heal_all": 0, "healer_sp_all": 0, "samurai_slash_all": 3,
	"samurai_counter_hit": 0, "tank_iron_wall": 0,
}
## 比べる用（--control）: エフェクトの無い技。同じ測り方で、エフェクトの無い時の重さ・止まる所を見る
const CONTROL := {"hero_slash": 0, "butler_ice_bolt": 0}
var _fx_seen := false
var _impacts := 0
var _partials := 0
var _ms: Array = []
## 毎フレームの画像のメモリ（MB）と描画の回数（止まったコマで描画先の確保・描画の増えを見る）
var _tex: Array = []
var _draws: Array = []
var _proc: Array = []
var _passed := true

func _run() -> void:
	var big := "--1080" in OS.get_cmdline_user_args()
	root.size = Vector2i(1920, 1080) if big else Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	TranslationServer.set_locale("ja")
	_pixels = "--pixels" in OS.get_cmdline_user_args()
	_no_post_copy = "--no-post-copy" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boss="):
			APPEARANCE = a.substr(7)
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
	print("PARTY_FX_GPU renderer=%s adapter=%s window=%s boss=%s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(), str(root.size), APPEARANCE])
	var cases: Dictionary = CONTROL if "--control" in OS.get_cmdline_user_args() else CASES
	for tag in cases:
		if not only.is_empty() and not only.has(tag):
			continue
		for run in ([1] if "--once" in OS.get_cmdline_user_args() else [1, 2]):
			if tag == "samurai_counter_hit":
				await _counter_hit(run)
			else:
				await _ally_action(tag, run)
	print("PARTY_FX_GPU_DONE passed=%s" % str(_passed))
	quit(0 if _passed else 1)

func _frames(n: int) -> void:
	for i in range(n):
		await process_frame

func _open(definition: Dictionary) -> bool:
	view = RBMChallengeBattleView.new()
	root.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.set_boss_appearance(APPEARANCE)
	view.start_battle(definition, RBMBattleUiKit.ALL_VISIBLE, APPEARANCE)
	await _frames(8)
	stage = view._battlefield_ally_row.get_meta("visual_stage", null)
	if stage == null:
		_fail("no visual stage")
		_passed = false
		return false
	for i in range(1200):
		await process_frame
		if not view._is_busy() and not stage.is_playing():
			break
	return true

func _ally_of(tag: String) -> String:
	return tag.split("_")[0]

func _ally_action(tag: String, run: int) -> void:
	var ally := _ally_of(tag)
	var definition := _definition_for(ally)
	definition["boss"]["hp"] = 99999
	definition["boss"]["atk"] = 10
	definition["boss"]["spd"] = 1
	if not await _open(definition):
		return
	var actor_id := _actor_id(ally)
	var steps := 0
	while view.session.pending_ally_id() != actor_id and steps < 8:
		view.session.resolve_ally_action({"type": "defend"})
		steps += 1
	for unit in view.session.battle.party:
		unit.hp = maxi(1, unit.max_hp - 180)
		unit.sp = unit.max_sp if unit.id == actor_id else maxi(0, unit.max_sp - 60)
	view.session.battle.boss.hp = 99999
	view.refresh()
	var before: Dictionary = view.session.battle.presentation_state().duplicate(true)
	stage.set_state(before)
	RBMBattlePresenter.apply_status_snapshot(view, before)
	var target_id := 0 if actor_id != 0 else 1
	var mine: Array = []
	for e in view.session.resolve_ally_action({"type": "skill", "skill_id": tag, "target_id": target_id}):
		var actor: Variant = e.get("actor")
		if typeof(actor) != TYPE_STRING and int(actor) == actor_id:
			mine.append(e)
	await _frames(40)
	_listen()
	print("PARTY_FX_START %s frame=%d" % [tag, Engine.get_frames_drawn()])
	view._present_batch(mine, before)
	await _until_quiet()
	print("PARTY_FX_END %s frame=%d" % [tag, Engine.get_frames_drawn()])
	_report(tag, run)
	await _frames(20)
	await _close_view()

## 侍のカウンター: 構えた侍（1人だけのパーティー）へボスが単体攻撃 → 反撃の演出（風神十文字）
func _counter_hit(run: int) -> void:
	var definition := _definition_for("samurai")
	definition["party"] = [definition["party"][3]]
	definition["boss"]["hp"] = 99999
	definition["boss"]["atk"] = 10
	definition["boss"]["spd"] = 1
	definition["boss"]["skills"] = [{"skill_id": "boss_claw", "name": "爪", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0}]
	if not await _open(definition):
		return
	for unit in view.session.battle.party:
		unit.sp = unit.max_sp
	view.refresh()
	var before: Dictionary = view.session.battle.presentation_state().duplicate(true)
	var entries: Array = view.session.resolve_ally_action({"type": "skill", "skill_id": "samurai_counter"})
	stage.set_state(before)
	RBMBattlePresenter.apply_status_snapshot(view, before)
	await _frames(40)
	_listen()
	print("PARTY_FX_START samurai_counter_hit frame=%d" % Engine.get_frames_drawn())
	view._present_batch(entries, before)
	await _until_quiet()
	print("PARTY_FX_END samurai_counter_hit frame=%d" % Engine.get_frames_drawn())
	_report("samurai_counter_hit", run)
	await _frames(20)
	await _close_view()

func _listen() -> void:
	_fx_seen = false
	_pixel_checked = false
	_shown_px = -1
	_stale_px = -1
	_impacts = 0
	_partials = 0
	stage.impact.connect(func(_e): _impacts += 1)
	stage.partial_hits.connect(func(_e, _l): _partials += 1)

## 再生が終わるまでの毎フレームの実時間（読み出し・保存・print はしない）
func _until_quiet() -> void:
	_ms.clear()
	_tex.clear()
	_draws.clear()
	_proc.clear()
	var last := Time.get_ticks_usec()
	for frame in range(MAX_MOTION_FRAMES * 2):
		await process_frame
		var now := Time.get_ticks_usec()
		_ms.append((now - last) / 1000.0)
		_tex.append(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0)
		_draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		_proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		last = now
		for c in stage.get_children():
			if str(c.name).begins_with("PartyFx_"):
				_fx_seen = true
				if _no_post_copy and is_instance_valid(c._post_copy):
					c._post_copy.copy_mode = BackBufferCopy.COPY_MODE_DISABLED
				if _pixels and not _pixel_checked and _impacts >= 1 and is_instance_valid(c._post) and c._post.visible:
					_pixel_checked = true
					await _pixel_check(c)
					last = Time.get_ticks_usec()
		if frame > 30 and not view._is_presenting() and not stage.is_playing():
			break

## 時間を止めて（Engine.time_scale=0。エフェクトは技の時刻で進むので止まる）、今のコマ（A）・エフェクトの層を消したコマ（B）・
## _post の直前の写し直しを止めたコマ（C、直す前の形）を撮り、A と B・A と C で変わった画素を数える。
func _pixel_check(host: Node) -> void:
	var saved := Engine.time_scale
	Engine.time_scale = 0.0
	var a := await _grab()
	host._world.visible = false
	var b := await _grab()
	host._world.visible = true
	host._post_copy.visible = false
	var c := await _grab()
	host._post_copy.visible = true
	await _frames(1)
	Engine.time_scale = saved
	_shown_px = _changed(a, b)
	_stale_px = _changed(c, a)

var _shown_px := -1
var _stale_px := -1

func _grab() -> Image:
	for i in range(2):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img

## 戦場の帯（1280×720 の座標で y 120〜560）で、色の差の合計が 48 を超えた画素の数（1080 は 1280×720 の座標へ直して数える）
func _changed(x: Image, y: Image) -> int:
	var k := float(x.get_width()) / 1280.0
	var n := 0
	for py in range(int(120 * k), int(560 * k), 2):
		for px in range(0, x.get_width(), 2):
			var p := x.get_pixel(px, py)
			var q := y.get_pixel(px, py)
			if (absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)) * 255.0 > 48.0:
				n += 1
	return int(n * 4 / (k * k))

func _report(tag: String, run: int) -> void:
	var total := 0.0
	var worst := 0.0
	var over20 := 0
	var over33 := 0
	for m in _ms:
		total += m
		worst = maxf(worst, m)
		if m > 20.0: over20 += 1
		if m > 33.0: over33 += 1
	# 20ms を超えたコマの位置（再生を始めてから何コマ目か・その長さ）
	var spikes: Array = []
	var elapsed := 0.0
	for i in range(_ms.size()):
		if float(_ms[i]) > 20.0:
			var dtex := float(_tex[i]) - float(_tex[i - 1]) if i > 0 else 0.0
			spikes.append("%d@%.2fs:%.1fms(cpu=%.1fms,tex%+.1fMB,draws=%d)" % [i, elapsed, float(_ms[i]), float(_proc[i]), dtex, int(_draws[i])])
		elapsed += float(_ms[i]) / 1000.0
	var control := CONTROL.has(tag)
	var want_partials: int = CONTROL[tag] if control else CASES[tag]
	var ok := (control or _fx_seen) and _impacts >= 1 and _partials == want_partials
	if _pixels and not control:
		# 画面全体の処理（_post）を使わない技は数えない（-1）。使う技は、エフェクトで変わった画素が MIN_FX_PIXELS 以上
		var pixels_ok := _shown_px < 0 or _shown_px >= MIN_FX_PIXELS
		print("PARTY_FX_PIXELS %s shown=%d fix=%d %s" % [tag, _shown_px, _stale_px, "OK" if pixels_ok else "NG"])
		ok = ok and pixels_ok
	if not ok:
		_passed = false
	print("PARTY_FX_CASE %s run=%d fx=%s impacts=%d partials=%d/%d avg=%.2f worst=%.2f over20=%d over33=%d n=%d %s spikes=%s" % [tag, run, str(_fx_seen), _impacts, _partials, want_partials, total / maxf(1, _ms.size()), worst, over20, over33, _ms.size(), "OK" if ok else "NG", ",".join(spikes)])
