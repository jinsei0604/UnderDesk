extends "res://src/bossmaker/visuals/encounter/rbm_intro_choreo.gd"
## 本体をキーポーズの絵で描くボス（金環の聖獣・白磁のカラー・熔鉱炉の番人・振り子の給仕長・ヒーロー）の登場の共通部分
## （2026-12-27。表示専用）。演出の中身は各ボスの rbm_<ボス>_fx_intro.gd。流れ・時刻・音は今までと同じ。
## エフェクトの部品（床に当たる光・割れる床・煙・岩・味方に届く風と光）は戦闘の技と同じ。
const World = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_world.gd")
const StageFx = preload("res://src/bossmaker/visuals/encounter/rbm_encounter_stage_fx.gd")
const POST_MARGIN := 32.0
const POST_DEFAULTS := {"chroma": 0.0, "radial": 0.0, "split_amt": 0.0, "split_head": 99.0, "split_soft": .18, "split_gap": 0.0, "corrupt": 0.0, "desat": 0.0, "tint": Color.WHITE, "vig": 0.0, "impact": 0.0, "flash": 0.0}

var _world: Node2D
var _dim: ColorRect
var _post: ColorRect
var _body: Sprite2D
var _body_mat: ShaderMaterial
var _fx: RBMHeroFxBase
var _offset := Vector2.ZERO
var _pushed := false
var _brace_on := false
var _brace_back := 0.0

# --- ボスごとに決める ---------------------------------------------------------

func make_fx() -> RBMHeroFxBase:
	return null

func home_foot() -> Vector2:
	return Vector2(390, 237)

## 演出の0秒（画面が黒から出る所）
func lead() -> float:
	return 0.36

## 専用の音（名前・鳴らし始める秒・音量）
func track() -> Array:
	return ["", 0.36, 1.0]

func title_at() -> float:
	return 4.0

func accent() -> Color:
	return Color.WHITE

## 演出の秒（登場の再生の秒から。ヒットストップの間は止まる）
func fx_time(t: float) -> float:
	return maxf(0.0, t - lead())

func advance_fx(_te: float) -> void:
	pass

## 今のポーズの絵を _body へ入れる
func apply_pose(_info: Dictionary) -> void:
	pass

func rim_side() -> float:
	return 0.0

## 味方の身構えなど
func cues(_t: float) -> void:
	pass

# --- 共通 ----------------------------------------------------------------------

func prepare() -> void:
	super.prepare()
	_offset = p.boss_foot() - home_foot() * 2.0
	_dim = _full_rect("EncounterIntroDim", 1)
	_dim.color = Color(0, 0, 0, 0)
	p.stage.move_child(_dim, 1)
	_world = World.new()
	_world.name = "EncounterIntroWorld"
	_world._stage = p.stage
	_world._offset = _offset
	_world.scale = Vector2(2, 2)
	_world.position = _offset
	p.stage.add_child(_world)
	var back := _layer("EncounterIntroBack", 1)
	var actor := _layer("EncounterIntroBody", 3)
	var front := _layer("EncounterIntroFront", 5)
	_body = Sprite2D.new()
	_body.centered = false
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_body_mat = ShaderMaterial.new()
	_body_mat.shader = RBMHeroFx.shader("actor")
	_body.material = _body_mat
	actor.add_child(_body)
	_fx = make_fx()
	_fx.mid = back
	_world.add_child(_fx)
	var feet: Array = []
	for key in p.ally_keys():
		feet.append((p.ally_foot(key) - _offset) * 0.5)
	_fx.setup(back, front, feet)
	# 道具箱（k）で作った部品も、出だしに1つずつ先に描いておく
	var kit: Variant = _fx.get("k")
	if kit is RBMHeroFxBase:
		_fx._warm.append_array((kit as RBMHeroFxBase)._warm)
		(kit as RBMHeroFxBase)._warm = []
	StageFx.soften(_fx)
	_post = _full_rect("EncounterIntroPost", 6)
	var pm := ShaderMaterial.new()
	pm.shader = RBMHeroFx.shader("post")
	_post.material = pm
	_post.visible = false
	# 登場の再生が終わる・やめる時に、ここで作った物も消す
	p.tree_exiting.connect(_cleanup, CONNECT_ONE_SHOT)
	bs = {}

func _full_rect(node_name: String, z: int) -> ColorRect:
	var q := ColorRect.new()
	q.name = node_name
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q.position = Vector2(-POST_MARGIN, -POST_MARGIN)
	q.size = p.stage.size + Vector2.ONE * POST_MARGIN * 2.0
	q.z_index = z
	p.stage.add_child(q)
	return q

func _layer(layer_name: String, z: int) -> Node2D:
	var n := Node2D.new()
	n.name = layer_name
	n.z_index = z
	_world.add_child(n)
	return n

func _cleanup() -> void:
	if _only_moved(p):
		# 戦闘画面の配置の移動でステージごと木から外れただけ（登場は続いている）。次に外れる時にもう一度確かめる。
		# player を直接つかむと、つなぐ前に消えた時（登場の途中で窓を閉じた時など）に「Lambda capture was freed」が出るので、弱い参照で持つ。
		var player_ref: WeakRef = weakref(p)
		(func():
			var player: Node = player_ref.get_ref() as Node
			if is_instance_valid(player) and not player.tree_exiting.is_connected(_cleanup):
				player.tree_exiting.connect(_cleanup, CONNECT_ONE_SHOT)).call_deferred()
		return
	for n in [_world, _dim, _post]:
		if is_instance_valid(n):
			n.queue_free()
	if not is_instance_valid(p.stage):
		return
	var visuals: Dictionary = p.stage.get("_visuals")
	for key in p.stage.get("_party_keys"):
		var v: Control = visuals.get(str(key))
		if is_instance_valid(v):
			v.self_modulate = Color.WHITE

## n が消されるのではなく、配置の移動で木から外れただけか（n か祖先のどれかが消される予定なら false）。
static func _only_moved(n: Node) -> bool:
	if not is_instance_valid(n):
		return false
	while n != null:
		if n.is_queued_for_deletion():
			return false
		n = n.get_parent()
	return true

func advance(t: float, _dt: float) -> void:
	fade_in(t, 0.36, 0.25)
	bars(t, 0.30)
	var tr := track()
	p.se(float(tr[1]), str(tr[0]), float(tr[2]))
	var te := fx_time(t)
	advance_fx(te)
	var view: Dictionary = _fx.view
	var body: Dictionary = view.get("body", {})
	var hero_info: Dictionary = view.get("hero", {})
	var dc: Color = view.get("dim_col", Color(0.02, 0.02, 0.05))
	dc.a = float(view.get("dim", 0.0))
	_dim.color = dc
	apply_pose(body)
	_body.visible = not bool(body.get("hidden", false))
	# 本体のシェーダーは modulate を読まないので、濃さは ghost で渡す
	_body_mat.set_shader_parameter("ghost", float(body.get("alpha", 1.0)))
	_body_mat.set_shader_parameter("rim_amt", float(hero_info.get("lit", 0.0)))
	_body_mat.set_shader_parameter("rim_col", hero_info.get("lit_col", Color.WHITE))
	_body_mat.set_shader_parameter("rim_side", rim_side())
	_body_mat.set_shader_parameter("flash", float(hero_info.get("flash", 0.0)))
	_body_mat.set_shader_parameter("flash_col", hero_info.get("flash_col", Color.WHITE))
	# 揺れ（戦場のカメラ。強さの設定を掛ける）
	var shake: Vector2 = view.get("shake", Vector2.ZERO)
	p.camera._offset = (shake * 2.0 * p.camera.shake_strength()).snapped(Vector2(2, 2))
	p.camera.apply()
	_apply_post(view, te)
	cues(t)
	ally_tint(Color.WHITE.lerp(Color(0.55, 0.55, 0.62), float(view.get("dim", 0.0))))
	_apply_allies()
	title_card(t, title_at(), accent())

func allies_brace(on: bool, back: float = 0.0) -> void:
	_brace_on = on
	_brace_back = back
	super.allies_brace(on, back)

## 味方に届く光と爆風（エフェクトの view["allies"] の lit・force）
func _apply_allies() -> void:
	var views: Array = _fx.view.get("allies", [{}, {}, {}, {}])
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

func _apply_post(view: Dictionary, t: float) -> void:
	# 閃光・周辺減光・色抜け・屈折の輪が無い間は画面全体の処理を止める（何もしない時は画面を写すだけで、見た目は同じ）
	var post_values: Dictionary = view.get("post", {})
	var on := not (view.get("rings", []) as Array).is_empty()
	for k in ["vig", "flash", "desat", "chroma"]:
		on = on or float(post_values.get(k, 0.0)) > 0.001
	_post.visible = on
	if not on:
		return
	var pm := _post.material as ShaderMaterial
	pm.set_shader_parameter("time", t)
	for k in POST_DEFAULTS:
		pm.set_shader_parameter(k, POST_DEFAULTS[k])
	for k in post_values:
		if k != "focus_world":
			pm.set_shader_parameter(k, post_values[k])
	var rings := PackedVector4Array()
	var screen := _post.get_viewport_rect().size
	var scale_y: float = 2.0 * p.stage.get_global_transform_with_canvas().get_scale().y / maxf(screen.y, 1.0)
	for ring in view.get("rings", []):
		var c: Vector2 = p.stage.get_global_transform_with_canvas() * (Vector2(ring.x, ring.y) * 2.0 + _offset)
		var ruv := c / screen
		rings.append(Vector4(ruv.x, ruv.y, ring.z * scale_y, ring.w))
		if rings.size() >= 6:
			break
	var count := rings.size()
	while rings.size() < 6:
		rings.append(Vector4.ZERO)
	pm.set_shader_parameter("rings", rings)
	pm.set_shader_parameter("ring_count", count)
