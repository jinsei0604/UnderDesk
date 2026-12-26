extends "res://src/bossmaker/visuals/rbm_musha_awakening.gd"
## 朽ちた機械武者の覚醒演出「封剣機構・解放」(承認済み 2026-09-27)。元の覚醒演出をそのまま再生し、毎コマの経過を
## 墨の層(rbm_musha_ink_director.gd。ステージから受け取る)へ渡す: ロックが外れた関節から墨が滲む → 足元に溜まり始める
## → 解放で墨が弾け、墨溜まりが広がる → 抜刀と同時に刀から墨が立ち昇る。表示専用。
const AwakeningFx = preload("res://src/bossmaker/visuals/rbm_musha_awakening_fx.gd")
var director
## 錠・溜めのエフェクト（奥の層・手前の層、2026-12-26）。姿が現れる瞬間の風圧と墨は元のまま
var _fx: Node2D
var _fx_nodes: Array = []

func play(stage: Control) -> Tween:
	if director == null and stage.has_method("musha_ink_director"):
		director = stage.musha_ink_director()
	var tw := super.play(stage)
	if is_instance_valid(director):
		for z in [-2, 2]:
			var n := Node2D.new()
			n.scale = Vector2(2, 2)
			n.z_index = z
			n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(n)
			_fx_nodes.append(n)
		_fx = AwakeningFx.new()
		_fx.set("home", _home * 0.5)
		_fx_nodes[0].add_child(_fx)
		_fx.setup(_fx_nodes[0], _fx_nodes[1], [])
		_advance(0.0)
	return tw

func _advance(t: float) -> void:
	super._advance(t)
	if is_instance_valid(director) and active:
		var shake := Motion.shake_offset(t, Motion.shake_force("awakening", t)).round()
		director.advance_awakening(t, shake)
		if _fx != null:
			_fx.advance(t, "normal", _home * 0.5)
			for n in _fx_nodes:
				n.position = shake

func _restore_transform() -> void:
	super._restore_transform()
	for n in _fx_nodes:
		if is_instance_valid(n):
			n.visible = false

func stop() -> void:
	if is_instance_valid(director):
		director.end_awakening()
	super.stop()
