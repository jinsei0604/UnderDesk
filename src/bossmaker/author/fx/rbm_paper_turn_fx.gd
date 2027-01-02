extends RBMDeskFx
## 手紙と名簿が裏返る（12コマ、表示専用）。
var _from: Control
var _to: Control

static func play(host: Control, from: Control, to: Control) -> void:
	var fx := new()
	fx._from = from
	fx._to = to
	fx.start(host)

func _init() -> void:
	length = 16.0
	blocks_input = false
	cues = [[1, "desk_turn_page"]]

func _step(f: float) -> void:
	var q := io(p(f, 0, 16))
	var side := cos(PI * q)
	var m := lerpf(1.0, 0.7, sin(PI * q))
	_from.visible = side > 0.0
	_to.visible = side <= 0.0
	for n in [_from, _to]:
		tint(n, Color(m, m, m))
		press_flat(n, Vector2(maxf(0.01, absf(side)), 1.0), RBMAuthorLetter.SIZE / 2.0, Vector2(0, -6.0 * sin(PI * q)))

func _end() -> void:
	_from.visible = false
	_to.visible = true
