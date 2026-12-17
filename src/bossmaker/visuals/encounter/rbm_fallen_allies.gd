extends Node2D
## 挑戦で全滅した時、味方の立ち絵を横に倒してその場に寝かせる（表示専用。2026-12-17 ユーザーが動画で決めた「テレビのエンディング」の負け）。
## 決着した命中の瞬間に RBMEncounterDirector が作り、戦闘をやり直す・画面を出る時に restore() で元へ戻す。
## 絵は本番のポーズをそのまま90度倒すだけ（描き直さない）。戦闘の状態は変えない。

## 倒す絵: [ポーズ, 絵の見えている範囲]（frames/<ポーズ>.png。範囲は test_rbm_tv_ending.gd が絵と同じことを確かめる）。
const POSES := {
	"hero": [6, Rect2(292, 92, 192, 372)],
	"butler": [0, Rect2(272, 96, 204, 368)],
	"healer": [3, Rect2(176, 176, 160, 288)],
	"samurai": [6, Rect2(268, 92, 240, 372)],
	"tank": [6, Rect2(284, 108, 208, 356)],
}
## 倒れてくる時間と、床で小さく弾む時間。
const FALL := 0.12
const BOUNCE := 0.05

var _stage: Control
var _sprites: Array = []   # [Sprite2D, 床に着いた場所]
var _age := 0.0

## この戦闘の味方を倒す絵の場所（事前読み込み用）。
static func paths(party: Array) -> Array[String]:
	var out: Array[String] = []
	for id in party:
		if POSES.has(str(id)):
			out.append(RBMVisualAssets.frame_path(str(id), POSES[str(id)][0]))
	return out

func setup(stage: Control) -> void:
	name = "FallenAllies"
	_stage = stage
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.add_child(self)
	for key in stage.get("_party_keys"):
		var id := str(stage.get("_asset_ids")[key])
		if not POSES.has(id):
			continue
		var used: Rect2 = POSES[id][1]
		var k := RBMVisualAssets.display_height(id) / used.size.y
		var s := Sprite2D.new()
		s.texture = RBMVisualAssets.texture(id, POSES[id][0])
		s.region_enabled = true
		s.region_rect = used
		s.rotation = -PI / 2.0
		s.scale = Vector2(k, k)
		var size := Vector2(used.size.y, used.size.x) * k
		var foot: Vector2 = stage.call("_foot", key)
		var home := (foot - Vector2(size.x * 0.5, size.y - 4.0)).round() + size * 0.5
		add_child(s)
		_sprites.append([s, home])
	_pose()

func _process(delta: float) -> void:
	_age += delta
	_pose()

func _pose() -> void:
	var off := Vector2.ZERO
	if _age < FALL:
		off = Vector2(-10, -22) * (1.0 - pow(_age / FALL, 2.0))
	elif _age < FALL + BOUNCE * 2.0:
		off.y = -5.0 * (1.0 - absf(_age - FALL - BOUNCE) / BOUNCE)
	for e in _sprites:
		(e[0] as Sprite2D).position = e[1] + off.round()
	_show_standing(false)

## 立っている味方の絵（ステージの部品）を隠す・戻す。
func _show_standing(on: bool) -> void:
	if not is_instance_valid(_stage):
		return
	var visuals: Dictionary = _stage.get("_visuals")
	for key in _stage.get("_party_keys"):
		if visuals.has(key) and is_instance_valid(visuals[key]) and POSES.has(str(_stage.get("_asset_ids")[key])):
			(visuals[key] as Control).visible = on

func restore() -> void:
	set_process(false)
	_show_standing(true)
	queue_free()
