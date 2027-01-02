extends RBMDeskFx
## 表の箱と裏の箱が入れ替わる（表示専用）。今の箱が横へすべって出ていき、次の箱が反対側から来て、紙が下から上がる。
const SLIDE := 30.0

var _from: Control
var _to: Control
var _paper: Control
var _way := 1.0

## from・to = 箱、paper = 右に出る紙、way = 1 なら新しい箱が右から来る
static func play(host: Control, from: Control, to: Control, paper: Control, way: float) -> RBMDeskFx:
	var fx := new()
	fx._from = from
	fx._to = to
	fx._paper = paper
	fx._way = way
	fx.length = SLIDE
	fx.cues = [[1, "desk_paper_slide"], [SLIDE - 6.0, "desk_set_down"]]
	fx.blocks_input = false
	fx.start(host)
	return fx

func _step(f: float) -> void:
	_from.visible = f < SLIDE - 1.0
	_to.visible = true
	shift(_from, Vector2(-_way * 380.0 * iq(p(f, 0, SLIDE - 8.0)), 0))
	shift(_to, Vector2(_way * 640.0 * (1.0 - ou(p(f, 4, SLIDE))), 0))
	shift(_paper, Vector2(0, 340.0 * (1.0 - ou(p(f, 8, SLIDE)))))

func _end() -> void:
	_from.visible = false
	_to.visible = true
