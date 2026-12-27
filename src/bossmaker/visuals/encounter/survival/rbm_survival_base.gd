extends "res://src/bossmaker/visuals/encounter/rbm_defeat_base.gd"
## 耐久勝利（HARDCORE の「指定ターンを生き残る」で勝った時）のボス専用の退場の共通部分（2026-12-03 試作 → 2026-12-04 覚醒前15体を採用）。
## 表示専用。戦闘の状態・乱数・保存データには触れない。RBMVictoryPlayer.SURVIVAL から使う（各ボスは rbm_survival_<id>.gd）。
## 耐久勝利ではボスは倒れない。とどめのスロー・被弾の姿勢・白い光は使わず、立ち姿（ポーズ0）のまま退場の演技に入る。
## 本体の絵は戦闘と同じ大きさ・足元（伸縮・回転しない）。左右の向きを変える時だけ足元を軸に左右反転する（狼の跳躍と同じ）。
## エフェクトの部品はヒーロー・聖獣と同じ RBMHeroFxBase（RBMFxHost に載せる。座標はステージの半分の論理ドット）。

## 足元を軸に左右反転して描く（向きを変える時）
var flip := false
## 本体のエフェクト（RBMFxHost に載せた RBMHeroFxBase）。make_fx() で作る。
var host: RBMFxHost
var fx_node: RBMHeroFxBase
## 覚醒後の常時オーラ（ステージの物）。keep_aura() で見せ、fade_aura() で消す。
var aura: CanvasItem
var awake := false

func setup() -> void:
	super.setup()
	awake = asset.ends_with("_awakened")
	p.top.tree_exiting.connect(_on_top_exiting, CONNECT_ONE_SHOT)

## 勝利の層（top）が木から外れた時。消される時（結果を閉じて次へ・中断）だけ片付ける。
## 戦闘画面の配置の移動でステージごと木から外れただけなら（rbm_fullscreen_battle_ui.gd の reparent）、
## 退場は続いているので片付けず、次に外れる時にもう一度確かめる（HP での撃破の rbm_defeat_stage_base.gd と同じ。2026-12-05、
## テストの戦闘画面で決着の後に移動が起き、粒の層・吹き出し・武者の溶ける体が途中で消え、墨の層の止め方が戻らなかった）。
## 遅らせて繋ぐ間に top が消えていたら繋がない。top を直接つかむと、消えた後に「Lambda capture was freed」が出るので弱い参照で持つ。
func _on_top_exiting() -> void:
	if _only_moved(p.top):
		var top_ref: WeakRef = weakref(p.top)
		(func():
			var top: Node = top_ref.get_ref() as Node
			if is_instance_valid(top) and not top.tree_exiting.is_connected(_on_top_exiting):
				top.tree_exiting.connect(_on_top_exiting, CONNECT_ONE_SHOT)).call_deferred()
		return
	_cleanup()

## n が消されるのではなく、配置の移動で木から外れただけか（n か祖先のどれかが消される予定なら false）。
static func _only_moved(n: Node) -> bool:
	if not is_instance_valid(n):
		return false
	while n != null:
		if n.is_queued_for_deletion():
			return false
		n = n.get_parent()
	return true

## 退場で作った物を消し、ステージの物（オーラなど）を元へ戻す（各ボスは super._cleanup() を呼んで足す）。
func _cleanup() -> void:
	if is_instance_valid(host):
		host.queue_free()
	if is_instance_valid(aura):
		aura.modulate.a = 1.0

## 耐久勝利: 被弾の姿勢にしない（立ち姿のまま）。
func impact_pose() -> void:
	(p.stage.get("_visuals")["boss"] as Control).visible = false
	bs = {"pose": 0, "foot": home()}

## 決着（耐久成功の行）の瞬間。スロー・寄り・閃光は使わない。
func final_blow() -> void:
	impact_pose()

func final_advance(_t: float, _dt: float) -> void:
	pass

func begin() -> void:
	if bs.is_empty():
		impact_pose()

func duration() -> float:
	return 2.6

# --- 本体 ------------------------------------------------------------------
func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	var foot: Vector2 = (Vector2(bs.foot) + Vector2(0, sink)).round()
	if flip:
		ci.draw_set_transform(Vector2(2.0 * foot.x, 0), 0.0, Vector2(-1, 1))
	Sprites.draw(ci, asset, int(bs.get("pose", 0)), foot, mod, float(bs.get("ground", INF)))
	if flip:
		ci.draw_set_transform(Vector2.ZERO)

## 本体の絵の、ステージの y が [y0, y1) の帯だけを描く（上下で色を分ける時）。
func draw_sprite_band(ci: CanvasItem, mod: Color, y0: float, y1: float, pose: int = -1) -> void:
	var id := int(bs.get("pose", 0)) if pose < 0 else pose
	var tex := Sprites.texture(asset, id)
	if tex == null or mod.a <= 0.003:
		return
	var m := Sprites.meta(asset)
	var s: float = m.scale
	var foot: Vector2 = (Vector2(bs.foot) + Vector2(0, sink)).round()
	var o := Sprites.origin(asset, foot)
	var size: Vector2 = Vector2(m.canvas) * s
	var a := clampf(y0 - o.y, 0.0, size.y)
	var b := clampf(y1 - o.y, 0.0, size.y)
	if b <= a:
		return
	if flip:
		ci.draw_set_transform(Vector2(2.0 * foot.x, 0), 0.0, Vector2(-1, 1))
	ci.draw_texture_rect_region(tex, Rect2(Vector2(o.x, o.y + a), Vector2(size.x, b - a)), Rect2(0, a / s, m.canvas.x, (b - a) / s), mod)
	if flip:
		ci.draw_set_transform(Vector2.ZERO)

## 絵の1点（キャンバスの画素）→ ステージの座標（今の足元で）。
func canvas_to_stage(c: Vector2) -> Vector2:
	var m := Sprites.meta(asset)
	var foot: Vector2 = (Vector2(bs.get("foot", home())) + Vector2(0, sink)).round()
	var q := foot + (c - Vector2(m.foot)) * float(m.scale)
	if flip:
		q.x = 2.0 * foot.x - q.x
	return q.round()

## 絵の画素が不透明か（キャンバスの画素）。ポーズごとに最初に1回だけ画像を読む。
var _imgs := {}
func pose_image(pose: int) -> Image:
	if not _imgs.has(pose):
		var tex := Sprites.texture(asset, pose)
		_imgs[pose] = tex.get_image() if tex != null else null
	return _imgs[pose]

func opaque_at(c: Vector2, pose: int = -1) -> bool:
	var img := pose_image(int(bs.get("pose", 0)) if pose < 0 else pose)
	if img == null:
		return false
	var x := int(c.x)
	var y := int(c.y)
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return false
	return img.get_pixel(x, y).a > 0.5

## 絵の中で、色が近い画素の重心（キャンバスの画素。目の光など）。見つからなければ (-1,-1)。
func find_color(pose: int, col: Color, tol: float, region: Rect2) -> Vector2:
	var img := pose_image(pose)
	if img == null:
		return Vector2(-1, -1)
	var sum := Vector2.ZERO
	var n := 0
	for y in range(int(region.position.y), int(region.end.y)):
		for x in range(int(region.position.x), int(region.end.x)):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and absf(c.r - col.r) + absf(c.g - col.g) + absf(c.b - col.b) < tol:
				sum += Vector2(x, y)
				n += 1
	return sum / n if n > 0 else Vector2(-1, -1)

## ステージの座標 → 絵のキャンバスの画素。
func stage_to_canvas(q: Vector2) -> Vector2:
	var m := Sprites.meta(asset)
	var foot: Vector2 = (Vector2(bs.get("foot", home())) + Vector2(0, sink)).round()
	if flip:
		q.x = 2.0 * foot.x - q.x
	return (q - foot) / float(m.scale) + Vector2(m.foot)

## キーポーズの絵（聖獣・花・溶岩・給仕長。320×180、足元の原点 origin）を戦闘と同じ2倍・足元で描く。ground より下は描かない。
func draw_keypose(ci: CanvasItem, tex: Texture2D, origin: Vector2, foot: Vector2, mod: Color, ground: float = INF) -> void:
	if tex == null or mod.a <= 0.003:
		return
	var o := (foot - origin * 2.0).round()
	var size := tex.get_size() * 2.0
	if ground == INF or ground >= o.y + size.y:
		ci.draw_texture_rect(tex, Rect2(o, size), false, mod)
		return
	var vis := clampf(ground - o.y, 0.0, size.y)
	if vis <= 0.0:
		return
	ci.draw_texture_rect_region(tex, Rect2(o, Vector2(size.x, vis)), Rect2(0, 0, tex.get_size().x, vis / 2.0), mod)

func body_rect() -> Rect2:
	return Sprites.pose_rect(asset, int(bs.get("pose", 0)), Vector2(bs.get("foot", home())))

# --- エフェクト -------------------------------------------------------------
## 味方の足元（ステージの座標）。
func ally_feet() -> Array:
	var out: Array = []
	for key in p.stage.get("_party_keys"):
		out.append(p.stage.call("_foot", str(key)))
	return out

const SurvivalFx = preload("res://src/bossmaker/visuals/encounter/survival/rbm_survival_fx.gd")

## build(fx)・step(fx, t) を持つエフェクトを作って載せる。
func new_fx(build: Callable, step: Callable) -> void:
	var f = SurvivalFx.new()
	f.build_fn = build
	f.step_fn = step
	make_fx(f)

func make_fx(node: RBMHeroFxBase) -> void:
	fx_node = node
	host = RBMFxHost.new()
	host.name = "SurvivalFx"
	p.stage.add_child(host)
	# 後ろの層（z1）を本体（勝利の層の本体、同じ z1）より後ろに描くため、本体より前の順番へ
	p.stage.move_child(host, p.boss_body.get_index())
	host.setup(p.stage, node, ally_feet())

## エフェクトを t 秒の見た目にする（足元はボスの家の位置）。view の揺れ・暗さを返す。
func step_fx(t: float, foot: Vector2 = home()) -> Dictionary:
	if host == null:
		return {}
	host.advance(t, foot)
	var view: Dictionary = fx_node.view
	var shake: Vector2 = view.get("shake", Vector2.ZERO)
	if shake != Vector2.ZERO:
		p.camera._offset += (shake * 2.0 * p.camera.shake_strength()).snapped(Vector2(2, 2))
		p.camera.apply()
	return view

# --- 覚醒後のオーラ -----------------------------------------------------------
## 覚醒後の常時オーラを、退場が始まるまで見せる（勝利の入れ物は決着の瞬間に隠すので、それを外す）。
func keep_aura() -> void:
	if not awake:
		return
	var guard = p.get("_aura_guard")
	if guard != null:
		guard.release()
	aura = p.stage.get("_" + asset.trim_suffix("_awakened") + "_aura") as CanvasItem

func fade_aura(k: float) -> void:
	if is_instance_valid(aura):
		aura.modulate.a = clampf(k, 0.0, 1.0)
		aura.visible = k > 0.002

static func n1(i: int, k: int) -> float:
	return fposmod(sin(float(i) * 127.1 + float(k) * 311.7 + 17.3) * 43758.5453, 1.0)

static func ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - (1.0 - x) * (1.0 - x)

static func ease_in(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x
