class_name RBMBoardFlipFx
extends RBMDeskFx
## 「行動」の基板を裏返す動き（2026-12-30 ユーザーが動画 A で確定）: 板が持ち上がって縦の軸でくるりと回り、もう片方の面が出て机に置かれる。
## 横を向いた瞬間に、左のカセットの絵も覚醒した姿（表へ戻る時は元の姿）に替わる。
## 表と裏の絵は、今の画面の部品（札と一覧）だけを別の小さな画面（SubViewport、同じ World2D）に描いた物。部品は動かしも作り直しもしない。
## 面の切り替え（apply）は前の面の絵を取った次のコマに行う。途中で終わる時は、まだなら終わる前に必ず切り替える。

const SHADER := preload("res://src/bossmaker/desktop/fx/rbm_board_flip.gdshader")
const AREA := Rect2(-170, -90, 1180, 760)  # 板の左上からの、描く範囲
const CARD := Vector2(840, 604)            # 板と下の札
const START := 5.0
const TURN := 34.0
const DOWN := START + TURN
## 絵を取る間だけ使う描画の層（ふだんの部品は全部 1）
const LAYER := 1 << 19

var _parts: Array[Control] = []
var _to_back := false
var _apply: Callable
var _applied := false
var _drawn := false  # 前の面の絵を取り終わった
var _half := false
var _origin := Vector2.ZERO
var _pictures: Array[SubViewport] = []
var _card: ColorRect
var _material: ShaderMaterial
var _layers: Dictionary = {}
var _hidden := false

## tab = 下の札、views = 基板と一覧、to_back = 裏へ返すか、apply(to_back) = 面の切り替え
static func play(host: Control, tab: Control, views: Control, to_back: bool, apply: Callable) -> RBMBoardFlipFx:
	var fx := RBMBoardFlipFx.new()
	fx.name = "BoardFlipFx"
	fx.z_index = 20
	fx._parts = [tab, views]
	fx._to_back = to_back
	fx._apply = apply
	fx._origin = views.get_global_rect().position
	fx.length = DOWN + 6.0
	# 持ち上げる音 → 横を向く瞬間に札の音 → 置いた音、裏なら最後に光る音（時刻は動画と同じになるよう、LEAD の分を足し引きした値）
	fx.cues = [[0.0, "desk_pickup"], [START + 13.0, "desk_card_move"], [DOWN, "desk_set_down", 2.0]]
	if to_back:
		fx.cues.append([DOWN + 1.0, "desk_cart_glow", -4.0])
	fx.start(host)
	return fx

func _begin() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("area", AREA.size)
	_material.set_shader_parameter("card", Vector4(-AREA.position.x, -AREA.position.y, CARD.x, CARD.y))
	_card = ColorRect.new()
	_card.material = _material
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.position = _origin - global_position + AREA.position
	_card.size = AREA.size
	_card.visible = false
	add_child(_card)
	_give_layer()
	_material.set_shader_parameter("ta", _picture(SubViewport.UPDATE_ONCE).get_texture())
	RenderingServer.frame_post_draw.connect(func(): _drawn = true, CONNECT_ONE_SHOT)

## 札と一覧だけを描く小さな画面（画面と同じ World2D を、その場所だけ見る）。
func _picture(update: SubViewport.UpdateMode) -> SubViewport:
	var screen := get_viewport()
	var k := screen.get_final_transform().get_scale().x
	var v := SubViewport.new()
	v.size = Vector2i((CARD * k).ceil())
	v.canvas_cull_mask = LAYER
	v.transparent_bg = true
	v.disable_3d = true
	v.canvas_item_default_texture_filter = screen.canvas_item_default_texture_filter
	v.render_target_update_mode = update
	v.world_2d = screen.world_2d
	add_child(v)
	v.canvas_transform = Transform2D(0.0, Vector2(k, k), 0.0, -_origin * k)
	_pictures.append(v)
	return v

## 札と一覧（中の部品も全部）と、その親たちに LAYER を足す。
func _give_layer() -> void:
	for part in _parts:
		_add_layer(part)
		var up := part.get_parent()
		while up is CanvasItem:
			_remember(up)
			up = up.get_parent()

func _add_layer(node: Node) -> void:
	if node is CanvasItem:
		_remember(node)
	for child in node.get_children(true):
		_add_layer(child)

func _remember(item: CanvasItem) -> void:
	if not _layers.has(item):
		_layers[item] = item.visibility_layer
		item.visibility_layer |= LAYER

func _step(f: float) -> void:
	for part in _parts:
		if not is_instance_valid(part) or not part.is_visible_in_tree():
			stop()
			return
	if not _drawn:
		return
	if not _applied:
		_do_apply()
		_give_layer()  # 作り直した部品にも
		_material.set_shader_parameter("tb", _picture(SubViewport.UPDATE_ALWAYS).get_texture())
		_hide_parts(true)
		_card.visible = true
	var t := p(f, START, DOWN)
	if t >= 1.0:
		_card.visible = false
		_hide_parts(false)
		for part in _parts:
			shift(part, Vector2(0, [2.0, 1.0, 0.0][clampi(int((f - DOWN) / 2.0), 0, 2)]))
		return
	var e := lerpf(sm(t), ou(t), 0.25)
	_material.set_shader_parameter("ang", PI * e)
	_material.set_shader_parameter("lift", sin(PI * t))
	if e >= 0.5 and not _half:
		_half = true
		_show_cassette()

func _do_apply() -> void:
	if _applied:
		return
	_applied = true
	if not _apply.is_valid():
		return
	var cassette: RBMCassette = _cassette()
	var before := cassette.awakened if cassette != null else false
	_apply.call(_to_back)
	if cassette != null and is_playing():
		_cassette_after = cassette.awakened
		cassette.awakened = before  # 横を向く瞬間まで、前の姿のまま

var _cassette_after: Variant = null

func _cassette() -> RBMCassette:
	var panel: Variant = get_parent().get("_boss_profile_panel") if get_parent() != null else null
	return panel.cassette if panel != null else null

func _show_cassette() -> void:
	var cassette := _cassette()
	if cassette != null and _cassette_after != null:
		cassette.awakened = _cassette_after
	_cassette_after = null

## 本物の札と一覧を、画面には出さない（絵を取る小さな画面にだけ出す）。
func _hide_parts(on: bool) -> void:
	if _hidden == on:
		return
	_hidden = on
	for part in _parts:
		if is_instance_valid(part):
			part.visibility_layer = LAYER if on else 1 | LAYER
	var screen := get_viewport()
	if screen != null:
		screen.canvas_cull_mask = screen.canvas_cull_mask & ~LAYER if on else screen.canvas_cull_mask | LAYER

func _restore() -> void:
	super()
	_do_apply()
	_show_cassette()
	_hide_parts(false)
	for item in _layers:
		if is_instance_valid(item):
			(item as CanvasItem).visibility_layer = _layers[item]
	_layers.clear()
