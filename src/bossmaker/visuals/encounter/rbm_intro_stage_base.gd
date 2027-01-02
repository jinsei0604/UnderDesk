extends "res://src/bossmaker/visuals/encounter/rbm_intro_choreo.gd"
## 登場の、床・光・霧・岩・煙まで動く版の共通部分（2026-12-27。表示専用。戦闘の状態・乱数・保存データには触れない）。
## 各ボスは build(f)（部品を作る）・act(t, dt)（本体・カメラ・音。流れと時刻は今までと同じ）・step(f, t)（エフェクト）を書く。
## エフェクトの座標は論理ドット（ステージの半分）。
const StageFx = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_stage_fx.gd")
const StageHost = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_stage_host.gd")

var host: RBMFxHost
var fx: RBMHeroFxBase
var _brace_on := false
var _brace_back := 0.0
var _pushed := false

func prepare() -> void:
	super.prepare()
	fx = StageFx.new()
	fx.boss = p.boss
	fx.build_fn = build
	fx.step_fn = step
	var feet: Array = []
	for key in p.ally_keys():
		feet.append(p.ally_foot(key))
	host = StageHost.make(p.stage, p.fx_back, fx, feet)
	p.tree_exiting.connect(_on_player_exiting, CONNECT_ONE_SHOT)

func build(_f: RBMHeroFxBase) -> void:
	pass

func act(_t: float, _dt: float) -> void:
	pass

func step(_f: RBMHeroFxBase, _t: float) -> void:
	pass

func advance(t: float, dt: float) -> void:
	act(t, dt)
	host.advance(t, p.boss_foot())
	host.visible = t < duration()
	var shake: Vector2 = fx.view.get("shake", Vector2.ZERO)
	if shake != Vector2.ZERO:
		p.camera._offset += (shake * 2.0 * p.camera.shake_strength()).snapped(Vector2(2, 2))
		p.camera.apply()
	_apply_allies()

## 終わりに向けて消えていく量（題字が抜けて通常の戦闘へ戻る前に、残りのエフェクトを無くす）
func tail(t: float) -> float:
	return 1.0 - smoothstep(duration() - 0.75, duration() - 0.12, t)

# --- 味方 --------------------------------------------------------------------

func allies_brace(on: bool, back: float = 0.0) -> void:
	_brace_on = on
	_brace_back = back
	super.allies_brace(on, back)

## 爆風: a 秒前に起きた風が、手前の味方から順に届く
func gust(f: RBMHeroFxBase, a: float, power: float, life: float = 0.7) -> void:
	for i in range(4):
		var b := a - 0.05 - 0.03 * i
		var cur: Dictionary = f.view["allies"][i]
		cur["force"] = maxf(float(cur.get("force", 0.0)), power * RBMHeroFx.env(b, 0.0, 0.06, life * 0.35, life))

func ally_glow(f: RBMHeroFxBase, col: Color, power: float, only: int = -1) -> void:
	for i in range(4):
		if only >= 0 and only != i:
			continue
		var cur: Dictionary = f.view["allies"][i]
		if power > float(cur.get("lit", 0.0)):
			cur["lit"] = power
			cur["lit_col"] = col

func _apply_allies() -> void:
	var views: Array = fx.view.get("allies", [{}, {}, {}, {}])
	var keys: Array = p.ally_keys()
	var visuals: Dictionary = p.stage.get("_visuals")
	var any := false
	for i in range(mini(keys.size(), views.size())):
		var v: Control = visuals.get(keys[i])
		if not is_instance_valid(v):
			continue
		var a: Dictionary = views[i]
		var lit := float(a.get("lit", 0.0))
		var c := Color.WHITE
		if lit > 0.0:
			c = c.lerp(Color(a.get("lit_col", Color.WHITE)) * 1.35, lit * 0.45)
			c.a = 1.0
		v.self_modulate = c
		var force := float(a.get("force", 0.0))
		if force > 0.02 or _pushed:
			any = any or force > 0.02
			v.position = (Vector2(p.stage.get("_homes")[keys[i]]) + Vector2(-(_brace_back if _brace_on else 0.0) - 24.0 * force, 0.0)).snapped(Vector2(2, 2))
	_pushed = any

# --- 片付け ------------------------------------------------------------------

func _on_player_exiting() -> void:
	if _moved_only(p):
		# 弱い参照で持つ理由は rbm_intro_key_base.gd の _cleanup と同じ（登場の途中で窓を閉じた時の「Lambda capture was freed」）
		var player_ref: WeakRef = weakref(p)
		(func():
			var player: Node = player_ref.get_ref() as Node
			if is_instance_valid(player) and not player.tree_exiting.is_connected(_on_player_exiting):
				player.tree_exiting.connect(_on_player_exiting, CONNECT_ONE_SHOT)).call_deferred()
		return
	if is_instance_valid(host):
		host.queue_free()
	if not is_instance_valid(p.stage):
		return
	var visuals: Dictionary = p.stage.get("_visuals")
	for key in p.stage.get("_party_keys"):
		var v: Control = visuals.get(str(key))
		if is_instance_valid(v):
			v.self_modulate = Color.WHITE

static func _moved_only(n: Node) -> bool:
	if not is_instance_valid(n):
		return false
	while n != null:
		if n.is_queued_for_deletion():
			return false
		n = n.get_parent()
	return true

# --- 道具 --------------------------------------------------------------------

static func dot(v: Vector2) -> Vector2:
	return v * 0.5

static func n1(i: int, k: int) -> float:
	return RBMHeroFx.r(i, k)

static func hexes(cols: Array) -> PackedVector3Array:
	return RBMHeroFx.pal(cols)

## 割れてめくれた床を出し、hold 秒の後にすっと元の床へ戻す
func floor_slab(q: ColorRect, c: Vector2, a: float, hold: float, opt: Dictionary = {}) -> void:
	var o := opt.duplicate()
	o["fade"] = 1.0 - smoothstep(hold - 0.25, hold + 0.50, a)
	fx.show_slab(q, c, a, o)
	# 背景を暗くしている間は、割れた床の板も同じだけ暗くする
	if q.visible:
		fx.sp(q, {"dim": dark_bg, "dim_col": Vector3(dark_bg_color.r, dark_bg_color.g, dark_bg_color.b)})

func beam(b: RBMHeroFxBatch, src: Vector2, to: Vector2, w0: float, w1: float, col: Color, t: float, top_k: float = 0.4, seed_: float = 0.0) -> void:
	fx.beam(b, src, to, w0, w1, col, t, top_k, seed_)

func motes(b: RBMHeroFxBatch, area: Rect2, t: float, n: int, seed_: int, col: Color, fall: float = 0.06) -> void:
	fx.motes(b, area, t, n, seed_, col, fall)

func flame_edge(b: RBMHeroFxBatch, lo: Vector2, tip: Vector2, wide: float, t: float, power: float, cols: Array, seed_: float = 0.0, base_k: float = 0.45) -> void:
	fx.flame_edge(b, lo, tip, wide, t, power, cols, seed_, base_k)

func dust_run(pf: RBMFxSprites, g: Vector2, a: float, n: int, seed_: int, reach: float, size_: float, from: float = 16.0, life: float = 0.75, up: float = 9.0, light: float = 0.95) -> void:
	fx.dust_run(pf, g, a, n, seed_, reach, size_, from, life, up, light)

func leaves(b: RBMHeroFxBatch, a: float, n: int, seed_: int, area: Rect2, vel: Vector2, life: float, cols: Array, size_: float = 3.2, swirl: float = 10.0) -> void:
	fx.leaves(b, a, n, seed_, area, vel, life, cols, size_, swirl)
