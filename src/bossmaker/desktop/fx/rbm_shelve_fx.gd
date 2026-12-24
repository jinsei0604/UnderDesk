class_name RBMShelveFx
extends RBMDeskFx
## 保存した時（承認された動画 02）: 作業台のマットが巻き上がって木の棚が下から出てきて、大きなカセットが飛んで行って棚に「コトン」と入る。
## 右の「保存」は右へどき、「保存しました」が1字ずつはずんで、状態の紙やボタンが右から順に入ってくる（約0.8秒）。
## 保存は、押した時にもう済んでいる。画面もできた後の物に替わっていて、ここではその部品の見た目の場所を動かすだけ。
## 押したボタンと同じ所に「オンラインに公開する」が来るので、動いている間のクリックは後ろへ通さない（すぐ終わりまで進めるだけ）。

const T := 3.0
const FLY := T + 4.0
const IN := T + 24.0
const DUST := Color(0.95, 0.85, 0.65)

var _view: RBMCreatorSaveView
var _shelf: RBMSavedShelf
var _shot: RBMScreenShot
var _under: Control
var _right: RBMScreenShot.Piece
var _bottom: RBMScreenShot.Piece
var _turn: RBMCassetteTurn
var _labels: RBMCassetteTurn.Labels
var _letters: Array[Label] = []
var _dust: Control
var _title_y := 0.0

## shot = 保存する前の画面
static func play(view: RBMCreatorSaveView, shot: RBMScreenShot) -> RBMShelveFx:
	var fx := RBMShelveFx.new()
	fx._view = view
	fx._shelf = view._shelf
	fx._shot = shot
	fx.length = maxf(IN + 28.0, IN + view._success_title.text.length() * 2.0 + 10.0)
	fx.cues = [[T, "desk_shelf_up"], [T + 6.0, "desk_pickup", -2.0], [IN, "desk_slot_in"], [IN + 5.0, "ui_save"]]
	fx.start(view)
	return fx

## 保存の画面を開いた時に、使う絵とシェーダーを先に用意する（押した時に止まらないように）
static func warm(host: Node) -> void:
	RBMCassetteTurn.warm(["shelve"])
	RBMDeskFx.warm_shaders(host, [RBMCassetteTurn.SHADER, RBMScreenShot.CUT])

func _begin() -> void:
	# 奥: どいていく前の画面の右側と、下の「戻る」
	_under = Control.new()
	_under.name = "LeavingSaveChoice"
	_under.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right = _shot.piece(Rect2(344, 24, 296, 300), true)
	_bottom = _shot.piece(Rect2(0, 326, 340, 34), true)
	_under.add_child(_right)
	_under.add_child(_bottom)
	_bottom.move(Vector2.ZERO)
	_view.add_child(_under)
	_view.move_child(_under, 1)  # 机の地のすぐ上
	# 飛ぶカセット: 大きいラベルは今出ている画面から、棚の小さいラベル（名前なしの大きな顔）はこの場で写す
	var cart := _view._cart
	_labels = RBMCassetteTurn.Labels.new().build([[cart.boss_id, "", cart.mode, 36]])
	add_child(_labels)
	_turn = RBMCassetteTurn.new().setup("shelve", cart.mode, _shot.get_texture(), _labels.get_texture())
	var r: Array = RBMCassette.LABEL_RECTS[100]
	_turn.region_a = Rect2((_cart_at() + Vector2(r[0], r[1])) / RBMScreenShot.DOTS, Vector2(r[2], r[3]) / RBMScreenShot.DOTS)
	add_child(_turn)
	# 題は1字ずつの札にして、はずませる（字の形は題と同じ）
	var title := _view._success_title
	var font := title.get_theme_font("font")
	var px := title.get_theme_font_size("font_size")
	_title_y = title.position.y
	for i in title.text.length():
		var one := title.duplicate(0) as Label
		one.text = title.text[i]
		one.position.x = title.position.x + font.get_string_size(title.text.left(i), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		add_child(one)
		_letters.append(one)
	_dust = Control.new()
	_dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dust.draw.connect(_draw_dust)
	add_child(_dust)

## 大きいカセットの左上（ドット）
func _cart_at() -> Vector2:
	return (_view._cart.get_parent() as Control).get_global_rect().position / K + _view._cart.position / K

func _step(f: float) -> void:
	if not is_instance_valid(_view) or not _view._success_panel.visible:
		stop()
		return
	# 左: 棚が下から出てくる。カセットは少し遅れて落ち着き、新しい1本が入ると、となりが少しゆれる
	var last := _shelf.cassettes.size() - 1
	var row := last / RBMSavedShelf.COLUMNS
	for i in last:
		var lift := (1.0 - ou(p(f, T + 2.0, T + 17.0 + i))) * 16.0 if f >= T else 0.0
		if f >= IN and f < IN + 9.0:
			lift += [0.0, 2.0, 3.0, 2.0, 1.0, 0.0, 1.0, 0.0, 0.0][int(f - IN)] * (1.0 if i / RBMSavedShelf.COLUMNS == row else 0.5)
		_shelf.lifts[i] = lift
	_shelf.lifts[last] = [0.0, 3.0, 4.0, 3.0, 0.0, 1.0, 0.0][clampi(int(f - IN), 0, 6)]
	_shelf.rise = ou4(p(f, T, T + 15.0))
	_shelf.mine().visible = f >= IN
	# 飛ぶカセット
	_turn.visible = f < IN
	if _turn.visible:
		var k := p(f, FLY, IN)
		var h := sin(k * PI) * 12.0
		var from := _cart_at() + RBMCassetteTurn.CENTER[100]
		var to := _shelf.get_global_rect().position / K + RBMSavedShelf.spot(last) + RBMCassetteTurn.CENTER[36]
		_turn.shadow_alpha = 0.30 if f >= T else 0.0
		_turn.shadow_offset = Vector2(4.0 + h, 6.0 + h * 1.4)
		var i := int(roundf(k * 15.0))
		_turn.show_frame(i, from.lerp(to, io(k)) - Vector2(0, sin(k * PI) * 34.0), RBMCassetteTurn.turn_ease(i / 15.0) >= 0.5)
	# 右: 前の物がどいて、できた後の物が順に入る
	var g := maxf(0.0, f - T)
	_right.move(Vector2(g * g * 1.1, 0))
	_right.visible = f < IN
	fade(_view._success_title, 0.0)
	for i in _letters.size():
		var q := p(f, IN + i * 2.0, IN + i * 2.0 + 9.0)
		_letters[i].visible = q > 0.0
		_letters[i].position.y = _title_y - roundf(sin(q * PI) * 9.0) * K
	for e: Array in _arrivals():
		shift(e[0], Vector2((1.0 - ou4(p(f, IN + e[1], IN + e[1] + 12.0))) * 310.0, 0))
		fade(e[0], 1.0 if f >= IN else 0.0)
	var up := ou(p(f, IN + 14.0, IN + 24.0))
	_bottom.visible = up < 1.0
	for b: Control in [_view._success_return_button, _view._home_button]:
		shift(b, Vector2(0, (1.0 - up) * 34.0))
	_dust.queue_redraw()

## 右から入ってくる部品と、始まる時刻（棚に入ってからのコマ）。上から順
func _arrivals() -> Array:
	var out := [[_view._success_sub, 3.0], [_view._success_rows.get_parent(), 6.0]]
	if _view._publish_button.visible:
		out.append_array([[_view._publish_button, 10.0], [_view._publish_hint_label, 11.0], [_view._test_battle_button, 13.0], [_view._edit_button, 13.0]])
	else:
		out.append_array([[_view._test_battle_button, 10.0], [_view._test_battle_note, 11.0], [_view._edit_button, 13.0], [_view._edit_note, 14.0]])
	return out

func _draw_dust() -> void:
	var f := frame
	if f < IN or f >= IN + 8.0 or not is_instance_valid(_shelf):
		return
	var o := _shelf.get_global_rect().position / K + RBMSavedShelf.spot(_shelf.cassettes.size() - 1) + Vector2(41, 74)
	var q := floorf(f - IN)
	for i in 12:
		var g := PI + PI * (i + 0.5) / 12.0
		var r := 40.0 + q * 2.6
		box(_dust, o.x + cos(g) * r, o.y + sin(g) * r * 0.35, 2, 2, Color(DUST, 1.0 - q / 9.0))

func _restore() -> void:
	super()
	if is_instance_valid(_shelf):
		_shelf.lifts.fill(0.0)
		_shelf.rise = 1.0
		if _shelf.mine() != null:
			_shelf.mine().visible = true
	if is_instance_valid(_under):
		_under.queue_free()
