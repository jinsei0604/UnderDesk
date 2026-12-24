class_name RBMPickUpFx
extends RBMDeskFx
## 挑戦の棚のカセットを手に取る（承認された動画 01）: 棚から浮いて、くるっと1回転しながら左の大きい場所へ。
## 棚は暗くなり、「はこのうら」の紙はカセットの後ろから右へ、ボタンは下から出る。
## くわしい画面（RBMOnlineBossDetailPanel）は、押した時にもう開いている。ここではその部品の見た目の場所だけを動かす。
## 読み込みの途中で中身が作り直されても、毎コマその時の部品へ当て直す。

const FLY := 15.0
const TAIL := 26.0
const LEFT_NODES := ["DetailPrevButton", "DetailNextButton", "DetailNavLabel", "DetailRerollButton", "DetailBackButton", "DetailMoreButton"]

var _panel: RBMOnlineBossDetailPanel
var _card: Control
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _label: Array = []
## 手に取り始めるコマと、棚が暗くなり始めるコマ
var _pick := 2.0
var _dim_at := 2.0
var _dim_time := 9.0
var _turn: RBMCassetteTurn
var _labels: Array = []

## view = 棚の画面、card = 手に取るカセットの札（棚の上の部品）、from = そのカセットの中心（ドット）、label = [ボスの絵の ID, 名前, モード]
static func play(view: Control, panel: RBMOnlineBossDetailPanel, card: Control, from: Vector2, label: Array, pick := 2.0, dim_at := 2.0, dim_time := 9.0) -> RBMPickUpFx:
	var fx := RBMPickUpFx.new()
	fx._panel = panel
	fx._card = card
	fx._from = from
	fx._label = label
	fx._pick = pick
	fx._dim_at = dim_at
	fx._dim_time = dim_time
	fx._to = Vector2(34, 54) + RBMCassetteTurn.CENTER[100]
	fx.length = pick + TAIL
	fx.cues = [[pick, "desk_pickup"], [pick + 8.0, "desk_paper_slide"], [pick + 14.0, "desk_set_down"]]
	fx.start(view)
	return fx

func _begin() -> void:
	for spec in [[_label[0], _label[1], _label[2], 50], [_label[0], _label[1], _label[2], 100]]:
		var l := RBMCassetteTurn.Labels.new().build([spec])
		add_child(l)
		_labels.append(l)
	_turn = RBMCassetteTurn.new().setup("pick", _label[2], _labels[0].get_texture(), _labels[1].get_texture())
	_turn.visible = false
	add_child(_turn)

func _step(f: float) -> void:
	if not is_instance_valid(_panel) or not _panel.visible:
		stop()
		return
	var t := f - _pick
	_panel.dim_amount = p(f, _dim_at, _dim_at + _dim_time)
	# 紙はカセットの後ろから右へ、ボタンは下から
	var paper := Vector2(lerpf(-238.0, 0.0, ou4(p(t, 8.0, 21.0))), 0.0)
	var buttons := Vector2(0.0, (1.0 - ou(p(t, 14.0, 23.0))) * 80.0)
	var cart := _panel.cassette()
	for node in _panel.parts():
		if node == cart:
			fade(node, 1.0 if t >= FLY else 0.0)
		elif LEFT_NODES.has(str(node.name)):
			fade(node, 1.0 if t >= 14.0 else 0.0)
			shift(node, buttons)
		else:
			fade(node, 1.0 if t >= 8.0 else 0.0)
			shift(node, paper)
	# 棚に残る札は、暗くなってから戻る
	if is_instance_valid(_card):
		fade(_card, p(t, 19.0, 26.0) if t >= 0.0 else 1.0)
	_turn.visible = t >= 0.0 and t < FLY
	if _turn.visible:
		var k := p(t, 0.0, FLY)
		var e := RBMCassetteTurn.turn_ease(k)
		var h := sin(k * PI) * 10.0
		_turn.shadow_offset = Vector2(5.0 + h, 7.0 + h * 1.6)
		_turn.show_frame(int(roundf(k * 15.0)), _from.lerp(_to, e) - Vector2(0.0, sin(k * PI) * 26.0), e >= 0.5)

func _end() -> void:
	if is_instance_valid(_panel):
		_panel.dim_amount = 1.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE and is_instance_valid(_panel):
		_panel.dim_amount = 1.0
