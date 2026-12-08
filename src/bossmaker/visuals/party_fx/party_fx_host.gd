extends Node2D
## 味方の大技のエフェクトの再生役（2026-12-02 採用。表示専用。戦闘の状態・乱数には触れない）。
## 体の動き・命中・音は今の技（rbm_<味方>_action.gd や決め技）のまま。ここは上に重ねるエフェクトだけを、
## 今の技の時刻 t で進める（advance(t) は今の技の _advance や決め技の進み具合から呼ぶ）。
## 竜の攻撃の再生役（dragon/rbm_dragon_attack_host.gd）と同じ作り: ワールド（ステージの半分の論理ドット）・層・暗さ・
## 戦場のカメラの揺れ・画面全体の処理（効果がある間だけ）・味方の光り。

const Camera := preload("res://src/bossmaker/visuals/rbm_battlefield_camera.gd")
const POST_MARGIN := 32.0
const POST_EFFECTS := ["flash", "impact", "vig", "desat", "chroma", "radial", "split_amt", "split_gap", "corrupt"]
const POST_DEFAULTS := {"chroma": 0.0, "radial": 0.0, "split_amt": 0.0, "split_head": 99.0, "split_soft": .18, "split_gap": 0.0, "corrupt": 0.0, "desat": 0.0, "tint": Color.WHITE, "vig": 0.0, "impact": 0.0, "flash": 0.0}

var age := -1.0
var active := false
var _stage: Control
var _fx: RBMPartyFxBase
var _world: Node2D
var _dim: ColorRect
var _post: ColorRect
## 画面全体の処理（_post）の直前に、その時点の画面を写し直す（2026-12-07）。
## Godot は BackBufferCopy を1回通ると、その後で画面を読む物に新しい写しを取らない。機械武者の墨（rbm_musha_ink_director.gd）は
## z 3 に BackBufferCopy を置くので、これが無いと _post（z 9）はエフェクトを描く前の古い画面を読み、エフェクトを塗りつぶしていた。
## ほかのボスでは、この写しは _post が最初に画面を読む時の写しと同じ所で取られるので、出す絵は前と同じ。
var _post_copy: BackBufferCopy
var _under: Node2D
var _back: Node2D
var _mid: Node2D
var _front: Node2D
var _camera: RefCounted
var _flashed := {}
var _modulated: Dictionary = {}
var _prev_age := -1.0
## 何回も当たる攻撃: 途中の当たりの時刻（fx.hits()）と、最後の一撃の時刻・ひるみを戻した所まで見た時刻
var _hit_times: Array = []
var _strike_at := 0.0
var _prev_flinch := -1.0

## stage の上にエフェクトを作る。fx_script は RBMPartyFxBase を継ぐスクリプト。attr は技の属性（段階色）。
func setup(stage: Control, fx_script: Script, attr: String) -> void:
	_stage = stage
	active = true
	z_index = 0
	_fx = fx_script.new()
	_fx.attr = attr
	_fx.actor_key = str(stage._actor)
	_fx.actor_home = stage._foot(stage._actor) * 0.5
	_fx.boss_foot = stage._foot("boss") * 0.5
	_fx.boss_chest = stage._chest("boss") * 0.5
	_fx.ally_feet = []
	_fx.ally_keys = []
	for key in stage._party_keys:
		_fx.ally_keys.append(str(key))
		_fx.ally_feet.append(stage._foot(key) * 0.5)
	_fx.home = _fx.actor_home
	_dim = ColorRect.new()
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.position = Vector2(-POST_MARGIN, -POST_MARGIN)
	_dim.size = stage.size + Vector2.ONE * POST_MARGIN * 2.0
	_dim.z_index = 1
	_dim.color = Color(0, 0, 0, 0)
	add_child(_dim)
	_world = Node2D.new()
	_world.scale = Vector2(2, 2)
	add_child(_world)
	# ボスの後ろ（ボスの絵は z 1。背景より上・ボスより下）
	_under = _layer("PartyFxUnder", 0)
	_back = _layer("PartyFxBack", 1)
	_mid = _layer("PartyFxMid", 3)
	_front = _layer("PartyFxFront", 8)
	_fx.mid = _mid
	_fx.under = _under
	_world.add_child(_fx)
	_fx.setup(_back, _front, [_fx.boss_foot])
	_post_copy = BackBufferCopy.new()
	_post_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_post_copy.z_index = 9
	_post_copy.visible = false
	add_child(_post_copy)
	_post = ColorRect.new()
	_post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post.position = Vector2(-POST_MARGIN, -POST_MARGIN)
	_post.size = stage.size + Vector2.ONE * POST_MARGIN * 2.0
	_post.z_index = 9
	_post.visible = false
	var pm := ShaderMaterial.new()
	pm.shader = RBMHeroFx.shader("post")
	_post.material = pm
	add_child(_post)
	_camera = Camera.new()
	_camera.attach(stage)
	# 何回も当たる攻撃（ボス側と同じ stage.begin_multi_hit()）: 途中の当たりのたびに小さな数字、最後の一撃で合計
	var hit_times: Array = _fx.hits()
	if not hit_times.is_empty() and stage._targets.has("boss"):
		_hit_times = hit_times
		_strike_at = _fx.strike_time()
		stage.begin_multi_hit({"boss": hit_times}, _fx.final_share())

func _layer(layer_name: String, z: int) -> Node2D:
	var n := Node2D.new()
	n.name = layer_name
	n.z_index = z
	_world.add_child(n)
	return n

func duration() -> float:
	return _fx.duration() if _fx != null else 0.0

func advance(t: float) -> void:
	if not active or not is_instance_valid(_stage):
		return
	age = t
	_fx.cue_prev = _prev_age
	_fx.cues.clear()
	_fx.advance(t, "", _fx.actor_home)
	_prev_age = t
	if not _hit_times.is_empty():
		_stage.advance_multi_hit(t)
		_flinch(t)
	var view: Dictionary = _fx.view
	# エフェクトが求めた音（この技の音に足す。第3版 2026-11-30）
	if is_instance_valid(_stage._sound):
		for c in _fx.cues:
			_stage._sound.play_sound(str(c[0]), float(c[1]))
	var dc: Color = view.get("dim_col", Color(0.05, 0.06, 0.12))
	dc.a = float(view.get("dim", 0.0))
	_dim.color = dc
	_allies(view)
	var shake: Vector2 = view.get("shake", Vector2.ZERO)
	_camera._offset = (shake * 2.0 * _camera.shake_strength()).snapped(Vector2(2, 2))
	_camera.apply()
	_apply_post(view, t)

## 途中の当たり: ボスが一瞬ひるむ（光らせない。速く続く光りは目に負担）。元の姿勢へ戻すのは最後の一撃より前だけ
func _flinch(t: float) -> void:
	for h in _hit_times:
		var at := float(h)
		if _prev_flinch < at and t >= at:
			_stage._pose("boss", 11)
		var back := at + 0.07
		if _prev_flinch < back and t >= back and back < _strike_at - 0.01:
			_stage._pose("boss", 0)
	_prev_flinch = t

## 味方（と行動している本人）を、fx の view["allies"][i] の lit（光の色）・flash で光らせる。位置・姿勢は今の技に任せる。
func _allies(view: Dictionary) -> void:
	var ally_views: Array = view.get("allies", [])
	for i in range(_fx.ally_keys.size()):
		var key: String = _fx.ally_keys[i]
		var visual: Control = _stage._visuals.get(key)
		if not is_instance_valid(visual):
			continue
		var v: Dictionary = ally_views[i] if i < ally_views.size() else {}
		var lit := float(v.get("lit", 0.0))
		if lit > 0.0:
			var c: Color = Color.WHITE.lerp(Color(v.get("lit_col", Color.WHITE)) * 1.25, lit * 0.45)
			c.a = 1.0
			visual.self_modulate = c
			_modulated[key] = true
		elif _modulated.get(key, false):
			visual.self_modulate = Color.WHITE
			_modulated[key] = false
		if float(v.get("flash", 0.0)) > 0.45:
			if not _flashed.get(key, false):
				_flashed[key] = true
				_stage._flash(key)
		else:
			_flashed[key] = false

static func post_active(view: Dictionary) -> bool:
	if not (view.get("rings", []) as Array).is_empty():
		return true
	var post_values: Dictionary = view.get("post", {})
	for k in POST_EFFECTS:
		if float(post_values.get(k, 0.0)) > 0.0:
			return true
	return post_values.has("tint") and Color(post_values["tint"]) != Color.WHITE

func _apply_post(view: Dictionary, t: float) -> void:
	_post.visible = post_active(view)
	_post_copy.visible = _post.visible
	if not _post.visible:
		return
	var pm := _post.material as ShaderMaterial
	pm.set_shader_parameter("time", t)
	for k in POST_DEFAULTS:
		pm.set_shader_parameter(k, POST_DEFAULTS[k])
	pm.set_shader_parameter("focus", Vector2(0.5, 0.5))
	var post_values: Dictionary = view.get("post", {})
	for k in post_values:
		var value: Variant = post_values[k]
		if k == "focus_world":
			pm.set_shader_parameter("focus", _uv(value))
		elif k == "split_world":
			pm.set_shader_parameter("split_p", _uv(value))
		else:
			pm.set_shader_parameter(k, value)
	var rings := PackedVector4Array()
	var screen := get_viewport_rect().size
	var scale_y := 2.0 * _stage.get_global_transform_with_canvas().get_scale().y / maxf(screen.y, 1.0)
	for ring in view.get("rings", []):
		var ruv := _uv(Vector2(ring.x, ring.y))
		rings.append(Vector4(ruv.x, ruv.y, ring.z * scale_y, ring.w))
		if rings.size() >= 6:
			break
	var count := rings.size()
	while rings.size() < 6:
		rings.append(Vector4.ZERO)
	pm.set_shader_parameter("rings", rings)
	pm.set_shader_parameter("ring_count", count)

func _uv(p: Vector2) -> Vector2:
	var canvas := _stage.get_global_transform_with_canvas() * (p * 2.0)
	return canvas / get_viewport_rect().size

func stop() -> void:
	if not active:
		return
	active = false
	if _camera != null:
		_camera.reset()
	if is_instance_valid(_stage):
		for key in _modulated:
			var visual: Control = _stage._visuals.get(key)
			if is_instance_valid(visual):
				visual.self_modulate = Color.WHITE
	visible = false
	queue_free()
