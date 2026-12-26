extends Node2D
## 覚醒した後ずっと、宇宙を全身にまとう（rbm_astronaut_cosmos.gd: 足元から頭の上まで立ち上るガス・回る銀河・昇る星）。
const Cosmos = preload("res://src/bossmaker/visuals/rbm_astronaut_cosmos.gd")
var _stage: Control
var _far: Node2D
var _near: Node2D
var _cosmos: RefCounted
## 銀河の回った角度と、ガスの流れの時計
var age := 0.0
var clock := 0.0

func configure(stage: Control) -> void:
	_stage = stage
	z_index = 0
	refresh()

func refresh() -> void:
	if not is_instance_valid(_stage): return
	visible = str(_stage._asset_ids.get("boss","")) == "astronaut_awakened"
	if visible and _cosmos == null:
		_far = _half(0)
		_near = _half(2)
		_cosmos = Cosmos.new()
		_cosmos.setup(_far, _near)

## 技の揺れは _process の後（トゥイーン）で体の位置を変えるので、描く直前に体へそろえる（1コマ遅れて体からずれないように）
func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_follow)

func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_follow)

func _follow() -> void:
	if not visible or _cosmos == null or not is_instance_valid(_stage): return
	var place := _place()
	if _far.position != place:
		_far.position = place
		_near.position = place

## 体が、立ち位置からどれだけ動いているか（揺れ・のけぞり）
func _place() -> Vector2:
	return (_stage._visuals["boss"].position - Vector2(_stage._homes["boss"])).round()

func _half(z: int) -> Node2D:
	var n := Node2D.new()
	n.scale = Vector2(2,2)
	n.z_index = z
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(n)
	return n

func _process(delta: float) -> void:
	if not is_instance_valid(_stage): return
	var enabled: bool = str(_stage._asset_ids.get("boss","")) == "astronaut_awakened"
	if enabled != visible: refresh()
	if not visible or _cosmos == null: return
	age += delta * .55
	clock += delta
	var driver = _stage._skill_presentation
	var transforming: bool = is_instance_valid(driver) and driver.get("action_kind") == "awakening"
	if transforming:
		# 覚醒の間は演出の側が同じ物を描く。終わった時に回った角度と流れをそろえて引き継ぐ
		if driver.get("_fx") != null:
			age = float(driver._fx.galaxy_phase)
			clock = float(driver.age)
		_cosmos.hide()
		return
	var boss: Node = _stage._visuals["boss"]
	var place := _place()
	_far.position = place
	_near.position = place
	# 体のすぐ後ろに置く（同じ重なりの順なら、先に作られたこちらが体の後ろになる）。技の爆発に隠れない
	_far.z_index = boss.z_index
	_near.z_index = maxi(2, boss.z_index + 1)
	_cosmos.show(Vector2(_stage._foot("boss") - place)*.5, "%02d" % int(boss.get("pose")), clock, age)
