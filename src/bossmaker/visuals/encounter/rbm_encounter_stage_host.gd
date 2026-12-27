extends RBMFxHost
## 登場・撃破のエフェクト（rbm_encounter_stage_fx.gd）の入れ物（2026-12-27。表示専用）。
## エフェクトの部品（割れる床・床に当たる光）が今の戦闘の背景の絵を見つけられるよう、ステージを覚えておく。

var _stage: Control
var _offset := Vector2.ZERO

## before の手前（後ろの層がボスの本体より後ろに描かれる順）へ置いて、エフェクトを作る。feet は味方の足元（ステージの座標）。
static func make(stage: Control, before: Node, fx_node: RBMHeroFxBase, feet: Array) -> RBMFxHost:
	var h = new()
	h.name = "EncounterStageFx"
	h._stage = stage
	stage.add_child(h)
	if is_instance_valid(before) and before.get_parent() == stage:
		stage.move_child(h, before.get_index())
	h.setup(stage, fx_node, feet)
	return h
