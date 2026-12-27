extends RefCounted
## 登場と HP での撃破のテストの補助（2026-12-27 の作り直しから）。
## 本物の挑戦の戦闘画面を開き（撃破は本当に倒した後の状態）、1つの場面だけをテストの手で進める。実時間は待たない。
const VictoryPlayer = preload("res://src/bossmaker/visuals/encounter/rbm_victory_player.gd")
const IntroPlayer = preload("res://src/bossmaker/visuals/encounter/rbm_intro_player.gd")
const PARTY := ["hero", "butler", "healer", "samurai"]
const STEP := 1.0 / 30.0

var view: RBMChallengeBattleView
var stage: Control
## 登場（IntroPlayer）か勝利（VictoryPlayer）の進行役
var player: Node
## 素材の名前（覚醒後は "<ボス>_awakened"）
var asset := ""
var battle_before := ""
## この場面がステージに足した層
var added: Array = []

static func _definition(boss: String, hp: int) -> Dictionary:
	var draft := RBMCreatorDraft.new()
	draft.appearance_id = "appearance_" + boss
	draft.boss_name = "Scene QA"
	draft.hp = hp
	draft.atk = 1
	draft.spd = 1
	for id in PARTY:
		draft.add_party_character(id)
	var id := draft.add_skill({"name": "QA attack", "type": "attack", "target": "single", "attribute": "NEUTRAL", "atk_multiplier": 1.0})
	draft.normal_actions_enabled = true
	draft.normal_action_percentages[id] = 100.0
	return draft.to_definition()

func _open(test: GutTest, boss: String, hp: int) -> void:
	view = RBMChallengeBattleView.new()
	test.add_child_autofree(view)
	view.presentation_enabled = false
	view.start_battle(_definition(boss, hp), RBMBattleUiKit.ALL_VISIBLE, "appearance_" + boss)
	stage = view._battlefield_ally_row.get_meta("visual_stage")
	# 裏の読み込みは止めておく（ヘッドレスのダミーの描画は、2つのスレッドが同時に絵を作るとぶつかる。使う物はその場で読む）
	stage._presentation_warmup.release()
	stage._presentation_warmup.set_process(false)

func _hud() -> Control:
	return stage.get_meta("battle_hud") if stage.has_meta("battle_hud") else null

## とどめの命中の瞬間まで進めた撃破
static func defeat(test: GutTest, boss: String, awakened: bool) -> RefCounted:
	var r = new()
	r._open(test, boss, 1)
	if awakened:
		r.view.session.battle.is_awakened = true
		r.stage.set_state(r.view.session.battle.presentation_state())
		r.stage._apply_awakened_appearance()
	for i in 20:
		if r.view.session.battle.battle_over:
			break
		r.view.act_attack(r.view.session.pending_ally_id())
	r.asset = str(r.stage._asset_ids.boss)
	r.battle_before = JSON.stringify(r.view.session.battle.presentation_state())
	r.player = VictoryPlayer.new()
	r.player.boss = r.asset
	r.player.setup(r.stage, r.view, r._hud(), r.view._encounter.audio)
	r._track(r.player.on_final_impact)
	r.player.set_process(false)
	r.stage.set_state(r.view.session.battle.presentation_state())
	return r

## 始まったばかりの登場
static func intro(test: GutTest, boss: String) -> RefCounted:
	var r = new()
	r._open(test, boss, 3000)
	r.asset = str(r.stage._asset_ids.boss)
	r.battle_before = JSON.stringify(r.view.session.battle.presentation_state())
	r.player = IntroPlayer.new()
	r.player.boss = boss
	r.player.boss_name = "Scene QA"
	r.player.author = "QA"
	r.player.setup(r.stage, r.view, r._hud(), r.view._encounter.audio)
	r._track(r.player.play)
	r.player.set_process(false)
	return r

## work の間にステージへ足された層を覚える
func _track(work: Callable) -> void:
	var before := stage.get_children()
	work.call()
	for n in stage.get_children():
		if not before.has(n):
			added.append(n)

func _advance(dt: float) -> void:
	_track(func() -> void: player._process(dt))

## とどめのスローを終えて、撃破の本体を始める
func begin(each_step: Callable = Callable()) -> void:
	while player._final_age < 1.1:
		_advance(STEP)
		if each_step.is_valid():
			each_step.call()
	_track(player.begin)
	player.set_process(false)

## 場面の秒 t まで進める
func to(t: float, each_step: Callable = Callable()) -> void:
	while is_instance_valid(player) and player.age < t - 0.0005 and str(player.state) != "done":
		_advance(minf(STEP, t - player.age))
		if each_step.is_valid():
			each_step.call()

## この場面で、その音を鳴らしたか
func played(key: String) -> bool:
	for line: Array in view._encounter.audio.history:
		if str(line[1]) == key:
			return true
	return false

func battle_untouched() -> bool:
	return JSON.stringify(view.session.battle.presentation_state()) == battle_before

## この場面が足した層のうち、まだステージに残っている物の名前
func leftovers() -> Array:
	var out: Array = []
	for n in added:
		if is_instance_valid(n) and not (n as Node).is_queued_for_deletion() and (n as Node).is_inside_tree():
			out.append(str(n.name))
	return out

## 味方の位置と色が、ふだんのままか
func allies_at_home() -> bool:
	for key in stage._party_keys:
		var v: Control = stage._visuals[key]
		if v.position != Vector2(stage._homes[key]) or v.self_modulate != Color.WHITE:
			return false
	return true

## 撃破のエフェクトのうち、今も画面に出ている部品の名前（とどめの火花などの共通の部品も含む）
func showing() -> Array:
	var out: Array = []
	var fx: RBMHeroFxBase = player.defeat.fx if "fx" in player.defeat else null
	if fx == null:
		return out
	for table in [fx.parts, player.defeat._bits if "_bits" in player.defeat else {}]:
		for key in table:
			if _shows(table[key]):
				out.append(str(key))
	# 体から切り出した欠片（岩の山・帽子・刀など）
	for n in player.defeat.host.find_children("*", "Node2D", true, false):
		if "pieces" in n and _shows(n) and not out.has("pieces"):
			out.append("pieces")
	out.sort()
	return out

static func _shows(part: Variant) -> bool:
	if part is Array:
		for x in part:
			if _shows(x):
				return true
		return false
	if part is Dictionary:
		for k in part:
			if _shows(part[k]):
				return true
		return false
	if part is RBMFxLiquid:
		return not (part as RBMFxLiquid).field._p.is_empty()
	if not part is CanvasItem or not (part as CanvasItem).is_visible_in_tree():
		return false
	if "_c" in part:
		for c: Color in part._c:
			if c.a > 0.03:
				return true
		return false
	return part is ColorRect and (part as ColorRect).size.x > 4.0
