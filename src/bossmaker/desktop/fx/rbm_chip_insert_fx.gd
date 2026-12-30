class_name RBMChipInsertFx
extends RBMDeskFx
## 行動を追加した時（承認された動画 05）: 基板の下の段が場所を空け、行動のチップが右下から飛んできて、差し込み口に「カチッ」とはまる。
## はまったら光が基板のふちを走って、左のカセットへ届く（約0.9秒）。
## 行動は、押した時にもう足されている（一覧も新しい並び）。ここでは新しい行を隠し、ほかの行の見た目の場所を動かすだけ。
## はまるまでは、使用率・合計・左の札の「行動」の数も前のまま見せる。
## 続けて足す時の邪魔にならないよう、始まった直後を過ぎたら、押した操作はそのまま後ろの画面に届く（動きはすぐ終わる）。

const OPEN := 9.0
const HIT := 17.0
const GOLD := Color("ffe38a")
const GREEN := Color("9dff8f")

## 一覧の並び（この子が下へずれる）・新しい行・その中の差しこむ物（行の全体なら同じ物）
var _view: Control
var _line: Control
var _chip: Control
var _board: Control
var _cassette: RBMCassette
var _before := {}
var _late: Array = []
var _rect := Rect2()
var _picture: SubViewport
var _sprite: RBMDotSprite
var _lights: Control
var _scrolled := false

## 足す前に呼ぶ: 一覧の並びの高さと、はまった時に替える字・バー（names で始まる名前の Label と UsageBar）の今の値を覚える。
static func remember(view: Control, profile: Control, names: Array) -> Dictionary:
	var out := {"top": {}, "old": {}, "names": names, "profile": profile}
	for child in view.get_children():
		if child is Control and child.visible:
			out.top[child] = (child as Control).position.y
	for node in _late_nodes([view, profile], names):
		out.old[str(node.name)] = _value(node)
	return out

## before = remember() の値、view = 一覧、line = 新しい行、chip = 差しこむ物、board = 緑の基板
static func play(host: Control, before: Dictionary, view: Control, line: Control, chip: Control, board: Control, cassette: RBMCassette) -> RBMChipInsertFx:
	var fx := RBMChipInsertFx.new()
	fx.z_index = 20  # 設定の紙（RBMDesktop.Z_SHEET）より手前、ガイド（Z_GUIDE）より後ろ
	fx.passes_after_start = true
	fx._before = before
	fx._view = view
	fx._line = line
	fx._chip = chip
	fx._board = board
	fx._cassette = cassette
	fx.length = HIT + 38.0
	fx.cues = [[0.0, "desk_chip_air"], [HIT, "desk_chip_in"], [HIT + 5.0, "desk_trace"], [HIT + 22.0, "desk_cart_glow"]]
	fx.start(host)
	return fx

static func _late_nodes(roots: Array, names: Array) -> Array:
	var out := []
	for root: Control in roots:
		for node in root.find_children("*", "Control", true, false):
			if (node is Label or node is RBMDesktopBoard.UsageBar) and names.any(func(n: String) -> bool: return str(node.name).begins_with(n)):
				out.append(node)
	return out

static func _value(node: Control) -> Variant:
	return [(node as Label).text, node.get_theme_color("font_color")] if node is Label else node.get("value")

static func _show_value(node: Control, v: Variant) -> void:
	if node is Label:
		(node as Label).text = v[0]
		node.add_theme_color_override("font_color", v[1])
	else:
		node.set("value", v)
		node.queue_redraw()

func _begin() -> void:
	for node in _late_nodes([_view, _before.profile], _before.names):
		var key := str(node.name)
		if _before.old.has(key):
			var now: Variant = _value(node)
			if now != _before.old[key]:
				_late.append([node, now])
				_show_value(node, _before.old[key])
	_sprite = RBMDotSprite.new()
	_sprite.per_dot = K
	_sprite.visible = false
	add_child(_sprite)
	_lights = Control.new()
	_lights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lights.draw.connect(_draw_lights)
	add_child(_lights)
	# 並べ直しはこのコマの終わりに行われる。並べ直すたびに、描く前に動かした場所へ合わせる（一瞬だけ先の場所に出ないように）
	for box_node in [_view, _line.get_parent()]:
		if box_node is Container:
			(box_node as Container).sort_children.connect(_place)

func _place() -> void:
	# 途中で一覧が作り直されると、新しい行はもう外れている（次の _step で終わる）
	if not is_playing() or not is_instance_valid(_line) or not _line.is_inside_tree():
		return
	var k := 1.0 - io(p(frame, 0.0, OPEN))
	var rows := _line.get_parent() as Control
	var step := _line.get_combined_minimum_size().y + float(rows.get_theme_constant("separation"))
	for i in range(_line.get_index() + 1, rows.get_child_count()):
		shift(rows.get_child(i) as Control, Vector2(0, -step * k / K))
	for child in _before.top:
		if is_instance_valid(child) and child.visible:
			shift(child, Vector2(0, (float(_before.top[child]) - child.position.y) * k / K))

func _step(f: float) -> void:
	if not is_instance_valid(_line) or not _line.is_visible_in_tree():
		stop()
		return
	_place()
	var landed := f >= HIT
	for child in _line.get_children() if _chip != _line else []:
		if child != _chip:
			fade(child, 1.0 if landed else 0.0)
	fade(_chip, 1.0 if landed else 0.0)
	_lights.queue_redraw()
	if f < 1.0:
		return
	if not _scrolled:
		_scrolled = true
		_show_line()
	if not landed:
		_rect = Rect2(_chip.get_global_rect().position / K, _chip.size / K)
		if _picture == null:
			_take_picture()
	else:
		_settle_values()
		shift(_chip, Vector2(0, [2.0, 1.0, -1.0, -1.0, 0.0][clampi(int(f - HIT), 0, 4)]))
	_sprite.visible = not landed
	if landed:
		return
	# 右下から来て、口の上で一度止まり、押しこむ
	var k := ou(p(f, 1.0, HIT - 4.0))
	var h := lerpf(60.0, 13.0, k) if f < HIT - 4.0 else 13.0 * (1.0 - iq(p(f, HIT - 4.0, HIT)))
	var at := _rect.get_center() + Vector2(2, 1) + Vector2(250.0, 150.0) * (1.0 - k)
	_sprite.shadow_offset = Vector2(h * 0.60, h * 1.15 + 2.0)
	_sprite.shadow_alpha = 0.36
	_sprite.place(at + Vector2(-h * 0.15, -h * 0.55), (1.0 - k) * 0.22, Vector2.ONE * (1.0 + h * 0.0045))

## 新しい行が一覧の見えない所にある時は、見える所まで送る
func _show_line() -> void:
	var node: Node = _view
	while node != null and not (node is ScrollContainer):
		node = node.get_parent()
	if node is ScrollContainer and not (node as Control).get_global_rect().encloses(_line.get_global_rect()):
		(node as ScrollContainer).ensure_control_visible(_line)

## 飛ばす絵: 差しこむ物の写し（字も絵も同じ物をもう1つ作って描く）
func _take_picture() -> void:
	var copy := _chip.duplicate(Node.DUPLICATE_SCRIPTS) as Control
	_same_look(_chip, copy)
	copy.modulate = Color.WHITE
	copy.offset_transform_enabled = false
	copy.position = Vector2(0, 4) * K
	_picture = SubViewport.new()
	var dots := (_chip.size / K + Vector2(4, 10)).ceil()
	_picture.size = Vector2i(dots + Vector2(int(dots.x) % 2, int(dots.y) % 2)) * int(K)
	_picture.transparent_bg = true
	_picture.disable_3d = true
	_picture.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_picture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_picture.add_child(copy)
	add_child(_picture)
	copy.size = _chip.size
	_sprite.texture = _picture.get_texture()

static func _same_look(from: Node, to: Node) -> void:
	if from is RBMDesktopBoard.Chip:
		for key in ["color", "icon", "icon_color", "element", "plain"]:
			to.set(key, from.get(key))
	for i in mini(from.get_child_count(), to.get_child_count()):
		_same_look(from.get_child(i), to.get_child(i))

func _settle_values() -> void:
	for e: Array in _late:
		if is_instance_valid(e[0]):
			_show_value(e[0], e[1])
	_late.clear()

func _restore() -> void:
	super()
	_settle_values()

# --- 絵 ---
func _paint(f: float) -> void:
	if f < 4.0 or f >= HIT or not _rect.has_area():
		return
	# 差し込み口（金の足が並ぶ）
	var a := p(f, 4.0, 10.0)
	var r := _rect
	var hole := Color(0.09, 0.03, 0.16) if _board is RBMDesktopBoard.Board and _board.back else Color(0.04, 0.14, 0.08)
	box(self, r.position.x + 4, r.position.y + 2, r.size.x - 8, r.size.y - 5, Color(hole, 0.60 * a))
	box(self, r.position.x + 4, r.position.y + 2, r.size.x - 8, 2, Color(0, 0, 0, 0.35 * a))
	for i in int((r.size.x - 12) / 8.0):
		box(self, r.position.x + 8 + i * 8, r.position.y - 1, 4, 3, Color(0.88, 0.74, 0.36, a))
		box(self, r.position.x + 8 + i * 8, r.end.y - 3, 4, 3, Color(0.88, 0.74, 0.36, a))

func _draw_lights() -> void:
	var f := frame
	if f < HIT or not is_instance_valid(_cassette) or not is_instance_valid(_board):
		return
	if f < HIT + 7.0:
		var step := (_rect.size.x - 20.0) / 8.0
		for i in 18:
			var side := -1.0 if i < 9 else 1.0
			var u := (f - HIT) * (1.6 + rnd(i, 1) * 1.8)
			var z := 3.0 if f < HIT + 3.0 else 2.0
			box(_lights, _rect.position.x + 10 + (i % 9) * step + (rnd(i, 2) - 0.5) * u * 2.0, _rect.get_center().y - 1 + side * (_rect.size.y / 2.0 + u), z, z, GOLD)
	# 光が基板のふちを走って、カセットへ
	var cart := _cassette.get_global_rect().position / K
	var edge := _board.get_global_rect().position.x / K - 2.0
	var from := Vector2(_rect.position.x + 2.0, _rect.get_center().y - 1.0)
	var g := f - HIT - 4.0
	if g >= 0.0 and g < 30.0:
		_run([from, Vector2(edge, from.y), Vector2(edge, cart.y + 156), Vector2(cart.x + 86, cart.y + 156), Vector2(cart.x + 86, cart.y + 138)], g / 19.3, 60.0, GREEN)
		_run([from - Vector2(0, 6), Vector2(edge, from.y - 6), Vector2(edge, cart.y + 4), Vector2(cart.x + 134, cart.y + 4)], g / 16.5, 46.0, GOLD)
	if f >= HIT + 20.0 and f < HIT + 36.0:
		var a := 1.0 - p(f, HIT + 21.0, HIT + 35.0)
		var l: Array = RBMCassette.LABEL_RECTS[75]
		var label := Rect2(cart + Vector2(l[0], l[1]), Vector2(l[2], l[3]))
		for e in 4:
			var r := label.grow(e + 1.0)
			var c := Color(1.0, 0.93, 0.6, a * (0.95 - e * 0.24))
			box(_lights, r.position.x, r.position.y, r.size.x, 1, c)
			box(_lights, r.position.x, r.end.y - 1, r.size.x, 1, c)
			box(_lights, r.position.x, r.position.y + 1, 1, r.size.y - 2, c)
			box(_lights, r.end.x - 1, r.position.y + 1, 1, r.size.y - 2, c)
		box(_lights, label.position.x, label.position.y, label.size.x, label.size.y, Color(1, 1, 0.85, a * 0.22))

## 折れた線の上を、光が走る（k = 1 で頭が終わりに着く。tail = 尾の長さ）
func _run(points: Array, k: float, tail: float, col: Color) -> void:
	var total := 0.0
	for i in points.size() - 1:
		total += (points[i + 1] - points[i]).length()
	var head := total * k
	var d := 0.0
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var n := int((b - a).length())
		for s in n:
			var u := d + s
			if u <= head and u > head - tail:
				var q := a.lerp(b, s / float(n))
				var v := 1.0 - (head - u) / tail
				if v > 0.35:
					box(_lights, q.x - 2, q.y - 2, 5, 5, Color(col, 0.16 * v))
				var z := 3.0 if v > 0.5 else 2.0
				box(_lights, q.x - 1, q.y - 1, z, z, Color(col.lerp(Color.WHITE, v * 0.75), v))
		d += n
