class_name RBMClearStampFx
extends RBMDeskFx
## クリアチェックに勝って、最終確認へ戻った時（承認された動画 01）: 木のはんこが落ちてきて、せつめいしょに「作者クリア」を押す。
## 左の「まだです」が裏返って「できました」になり、公開ボタンの錠がゆれて開いて落ち、ボタンが明るくなる。
## クリアチェックの記録もボタンの状態も、戻った時にもう変わっている。その時が来るまでの間だけ、前の見た目の部品を重ねておく。
## Steam につながっていない時は公開できないので、錠は出さない（はんこだけ）。押された跡は、せつめいしょに残る（ClearStampMark）。

const P := 34.0
const HIT := P + 11.0
const OFF := HIT + 7.0
const LOCK := HIT + 17.0
const OPEN := LOCK + 9.0
const TOOL := preload("res://assets_bossmaker/ui/desk/stamp_tool.png")
const LOCK_CLOSED := preload("res://assets_bossmaker/ui/desk/lock_closed.png")
const LOCK_OPEN := preload("res://assets_bossmaker/ui/desk/lock_open.png")
const SPARK := Color("ffe38a")
const DUST := Color(0.93, 0.86, 0.72)

var _view: RBMCreatorStep7Summary
var _unlocks := false
var _line: Control
var _old_line: Control
var _old_button: Button
var _old_hint: Control
var _lock: RBMDotSprite
var _ink: Control

static func play(main: RBMCreatorMain, view: RBMCreatorStep7Summary) -> RBMClearStampFx:
	main._refresh_world_ui()  # 色や枠の仕上げは次のコマに行われるので、写す前に済ませておく（2回呼んでも同じ）
	var fx := RBMClearStampFx.new()
	fx.passes_after_start = true
	fx._view = view
	fx._unlocks = not view._publish_online_button.disabled and not view.draft.is_online_published()
	if fx._unlocks:
		fx.length = OPEN + 22.0
		fx.cues = [[HIT, "desk_stamp"], [HIT + 27.0, "ui_clear_check_success"], [LOCK, "desk_lock_shake"], [OPEN, "desk_lock_open"], [OPEN + 14.0, "desk_lock_fall"]]
	else:
		fx.length = OFF + 13.0
		fx.cues = [[HIT, "desk_stamp"], [HIT + 9.0, "ui_clear_check_success"]]
	fx.start(main)
	return fx

func _begin() -> void:
	# 左の行の、勝つ前の見た目
	_line = _view._clear_check_status_label.get_parent()
	_old_line = _line.duplicate(0)
	(_old_line.get_child(0) as TextureRect).texture = RBMDesktop.icon_texture("lock", RBMDesktop.RED)
	var status := _old_line.get_child(2) as Label
	status.text = tr("まだです")
	RBMDesktop.style_label(status, RBMDesktop.RED, false)
	add_child(_old_line)
	if _unlocks:
		var real := _view._publish_online_button
		_old_button = Button.new()
		_old_button.text = real.text
		_old_button.disabled = true
		_old_button.focus_mode = Control.FOCUS_NONE
		_old_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		RBMDesktop.style_button(_old_button, "blue")
		_old_button.icon = RBMDesktop.icon_texture("lock", RBMDesktop.INK)
		RBMDesktop.icon_beside_text(_old_button)
		add_child(_old_button)
		_old_hint = _view._publish_hint_label.duplicate(0)
		_old_hint.visible = true
		add_child(_old_hint)
	_ink = Control.new()
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.draw.connect(_draw_ink)
	add_child(_ink)
	if _unlocks:
		_lock = RBMDotSprite.new(LOCK_CLOSED)
		_lock.shadow_offset = Vector2(2, 3)
		_lock.shadow_alpha = 0.3
		_lock.visible = false
		add_child(_lock)
	# 戻ったばかりの画面は、描く直前に並べ方が決まる。最初のコマから合った所に出す
	RenderingServer.frame_pre_draw.connect(_follow, CONNECT_ONE_SHOT)

## 重ねる部品を、本物の部品の場所に合わせる
func _follow() -> void:
	if not _playing or not is_instance_valid(_line):
		return
	_old_line.position = _line.get_global_rect().position
	if _unlocks:
		var real := _view._publish_online_button.get_global_rect()
		_old_button.position = real.position
		_old_button.size = real.size
		_old_hint.position = _view._online_status_label.get_global_rect().position

func _step(f: float) -> void:
	if not is_instance_valid(_line) or not _view.is_visible_in_tree():
		stop()
		return
	_follow()
	_ink.queue_redraw()
	fade(_view._clear_stamp, 1.0 if f >= HIT else 0.0)
	# 「まだです」→「できました」（札が裏返る）
	var k := p(f, HIT + 3.0, HIT + 9.0)
	var q := absf(1.0 - k * 2.0)
	var middle := Vector2(0, _line.size.y / 2.0 / K)
	_old_line.visible = k < 0.5
	fade(_line, 0.0 if k < 0.5 else 1.0)
	squash(_line, q if k >= 0.5 else 1.0, middle)
	squash(_old_line, q, middle)
	if not _unlocks:
		return
	var opened := f >= OPEN
	_old_button.visible = not opened
	_old_hint.visible = not opened
	fade(_view._publish_online_button, 1.0 if opened else 0.0)
	fade(_view._online_status_label, 1.0 if opened else 0.0)
	_lock.visible = f >= LOCK - 8.0
	if not _lock.visible:
		return
	var at := _button_area().position + Vector2(96, 11)
	if f < LOCK:
		var b := p(f, LOCK - 8.0, LOCK - 3.0)
		_lock.place(at + Vector2(0, -14.0 if b < 0.4 else -(1.0 - back(b)) * 14.0))
	elif not opened:
		_lock.place(at + Vector2(sin((f - LOCK) * 2.1) * 3.0, 0))
	else:
		var t := f - OPEN
		_lock.texture = LOCK_OPEN
		_lock.place(at + Vector2(1.6 * t, -5.2 * t + 0.62 * t * t), t * 0.07)

func _button_area() -> Rect2:
	var r := _view._publish_online_button.get_global_rect()
	return Rect2(r.position / K, r.size / K)

func _draw_ink() -> void:
	var f := frame
	if not is_instance_valid(_view):
		return
	var mark := _view._clear_stamp.get_global_rect()
	var at := (mark.position + mark.size / 2.0) / K
	var w := float(TOOL.get_width())
	if f >= P and f < OFF + 13.0:
		# 上から来て、押して、離れる
		var h := 0.0
		var dx := 0.0
		var press := 0.0
		if f < HIT:
			var k := p(f, P, HIT)
			h = 250.0 * (1.0 - k * k)
			dx = 36.0 * (1.0 - ou(k))
		elif f < OFF:
			press = [2.0, 2.0, 1.0, 1.0, 1.0, 0.0, 0.0][mini(6, int(f - HIT))]
		else:
			var k := p(f, OFF, OFF + 13.0)
			h = 300.0 * k * k
			dx = 40.0 * k * k
		var dark := clampf(0.42 - h * 0.0012, 0.10, 0.42)
		var gap := 4.0 + h * 0.10
		var left := at.x + dx - w / 2.0
		box(_ink, left + 6 + h * 0.10, at.y - 14 + h * 0.16, w - 6, 44, Color(0, 0, 0, dark * 0.55))
		box(_ink, left + 6 + gap * 0.5, at.y - 10 + gap * 0.6, w - 10, 38, Color(0, 0, 0, dark * 0.45))
		put(_ink, TOOL, left, at.y + 26.0 - TOOL.get_height() - h + press)
	if f >= HIT and f < HIT + 7.0:
		var q := floorf(f - HIT)
		for i in 16:
			var g := TAU * i / 16.0
			box(_ink, at.x + cos(g) * (82 + q * 5.0), at.y + sin(g) * (28 + q * 3.4), 3 if q < 4 else 2, 2, Color(DUST, 1.0 - q * 0.1))
	if _unlocks and f >= OPEN and f < OPEN + 16.0:
		var b := _button_area()
		var x := lerpf(-20.0, b.size.x + 23.0, p(f, OPEN, OPEN + 14.0))
		for y in int(b.size.y) - 2:
			var from := clampf(x - y * 0.6, 0.0, b.size.x - 2.0)
			var to := clampf(x - y * 0.6 + 14.0, 0.0, b.size.x - 2.0)
			box(_ink, b.position.x + 1 + from, b.position.y + 1 + y, to - from, 1, Color(1, 1, 1, 0.45))
		var q := floorf(f - OPEN)
		if q < 9.0:
			for i in 18:
				var g := TAU * i / 18.0
				box(_ink, b.get_center().x + cos(g) * (100 + q * 3.0), b.get_center().y + sin(g) * (15 + q * 2.6), 2, 2, SPARK)
