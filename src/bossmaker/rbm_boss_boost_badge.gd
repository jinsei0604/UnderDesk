extends Control
## ボスの攻撃力が強くなっている間（自己強化の技・覚醒）、ボスの欄のすぐ下に出す札「▲攻撃力 3倍　あと2ターン」（2027-01-01）。表示専用。
## 値は RBMBattlePresenter.apply_boss_bar() が渡す「今表示している状態」だけ（演出で強化が見えた瞬間に出る）。

const P = preload("res://src/bossmaker/rbm_battle_hud_pixel.gd")
const HEIGHT := 34.0
const SLIDE := 0.12
const FLASH := 0.35

var multiplier := 1.0
var turns_left := 0
var _age := 99.0

func _init() -> void:
	name = "BossBoostBadge"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_meta(P.EDGE_META, P.U)
	visible = false
	set_process(false)

func apply_state(state: Dictionary, animate: bool) -> void:
	var effects: Dictionary = (state.get("boss", {}) as Dictionary).get("timed_effects", {})
	var turn := int(state.get("turn", 1))
	var mult := 1.0
	var left := 0
	if RBMConstants.timed_effect_active(effects, "atk_buff", turn):
		mult = float(RBMConstants.timed_effect_value(effects, "atk_buff", turn, 1.0))
		left = RBMBattleUiKit._remaining_turns(effects, "atk_buff", turn)
	var fresh := left > 0 and (not visible or not is_equal_approx(mult, multiplier))
	multiplier = mult
	turns_left = left
	visible = left > 0 and not is_equal_approx(mult, 1.0)
	size = Vector2(_text_width() + 52.0, HEIGHT)
	if fresh and visible and animate and is_inside_tree() and DisplayServer.get_name() != "headless":
		_age = 0.0
		set_process(true)
	queue_redraw()

func _parts() -> Array:
	return [RBMBattleUiKit.boost_text(multiplier), RBMPlural.fix(tr("あと%dターン") % turns_left)]

func _text_width() -> float:
	var p := _parts()
	return P.text_width(P.jp(), p[0], P.JP_SIZE) + 14.0 + P.text_width(P.small(), p[1], P.SMALL_SIZE)

func _process(delta: float) -> void:
	_age += delta
	if _age >= SLIDE + FLASH:
		set_process(false)
	queue_redraw()

func _draw() -> void:
	var p := _parts()
	var drop := roundf((1.0 - clampf(_age / SLIDE, 0.0, 1.0)) * HEIGHT / P.U) * P.U
	var up := multiplier >= 1.0
	draw_set_transform(Vector2(0, -drop))
	P.draw_window(get_canvas_item(), Rect2(Vector2.ZERO, size))
	var color := Color("ffb04a") if up else Color("9fc2ff")
	for i in 2:
		_arrow(Vector2(14.0, 9.0 + i * 8.0), up, color)
	var at := Vector2(36.0, 4.0 + P.jp().get_ascent(P.JP_SIZE))
	P.draw_text(self, P.jp(), at, p[0], P.JP_SIZE, color.lerp(Color.WHITE, 0.35))
	P.draw_text(self, P.small(), Vector2(at.x + P.text_width(P.jp(), p[0], P.JP_SIZE) + 14.0, at.y - 1.0), p[1], P.SMALL_SIZE, P.LIGHT)
	if _age < SLIDE + FLASH and _age >= SLIDE:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-P.U * 2.0), Color(1.0, 0.75, 0.4, 0.55 * (1.0 - (_age - SLIDE) / FLASH)))

func _arrow(at: Vector2, up: bool, color: Color) -> void:
	for i in 4:
		for s: int in ([1] if i == 0 else [-1, 1]):
			draw_rect(Rect2(at + Vector2(6.0 + s * i * P.U, (i if up else 3 - i) * P.U), Vector2(P.U, P.U * 2.0)), color)
