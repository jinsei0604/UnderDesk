extends RefCounted
## テスト用: 上に重ねて出した窓（ガイド・確かめる窓・設定の紙など）が、本当に一番手前にあるかを調べる（2026-12-24）。
##
## Godot では、描く順（層 → z_index → 木の順）と、押した時に受け取る順（層 → 木の順。top_level の部品はほかより先）が別に
## 決まる。z_index・top_level を付けた部品は、後から上に重ねた窓より手前に描かれたり、先に押されたりする。
##
## problems(画面, 窓) は、窓の中の見えているボタンの真ん中で
##   1. 一番手前に描かれている物が、窓の中の物か
##   2. 押した時に受け取る物が、窓の中の物か
## を調べ、違う物を文で返す（空なら問題なし）。

class Item:
	var node: CanvasItem
	var layer := 0
	var z := 0
	var root := 0        # top_level の部品は、木の順でそれより後のまとまりになる
	var at := 0          # 木の順番
	var rect := Rect2()  # 画面の上の場所（はみ出しを隠す親で切った後）
	func over(o: Item) -> bool:
		if layer != o.layer: return layer > o.layer
		if z != o.z: return z > o.z
		if root != o.root: return root > o.root
		return at > o.at

const EVERYWHERE := Rect2(-1e6, -1e6, 2e6, 2e6)

static func problems(view: Viewport, front: Control) -> Array:
	var out: Array = []
	if front == null or not front.is_visible_in_tree():
		return ["窓が見えていない"]
	var items := collect(view)
	var screen := view.get_visible_rect()
	var buttons := 0
	for b: Item in items:
		if not (b.node is BaseButton) or not front.is_ancestor_of(b.node) or b.rect.size.x < 4 or b.rect.size.y < 4:
			continue
		var at: Vector2 = b.rect.get_center()
		if not screen.has_point(at):
			continue
		buttons += 1
		var top: Item = null
		for i: Item in items:
			if i.node is Control and i.rect.has_point(at) and _draws(i.node) and _alpha(i.node) > 0.3 and (top == null or i.over(top)):
				top = i
		if top != null and top.node != front and not front.is_ancestor_of(top.node):
			out.append("「%s」が %s の後ろに描かれている" % [b.node.name, view.get_path_to(top.node)])
		var got := pick(view, at)
		if got == null or (got != front and not front.is_ancestor_of(got)):
			out.append("「%s」を押すと %s が受け取る" % [b.node.name, "何も無い" if got == null else str(view.get_path_to(got))])
	if buttons == 0:
		out.append("窓の中にボタンが見つからない")
	return out

## 見えている部品を、描く順がくらべられる形で全部集める。
static func collect(view: Viewport) -> Array:
	var items: Array = []
	var count := {"root": 0, "at": 0}
	for c in view.get_children(true):
		_walk(c, items, count, 0, 0, 0, EVERYWHERE, false)
	return items

static func _walk(node: Node, items: Array, count: Dictionary, layer: int, z: int, root: int, clip: Rect2, inside: bool) -> void:
	if node is Viewport:
		return  # 別の画面の中身（絵として1枚で出る）
	if node is CanvasLayer:
		if (node as CanvasLayer).visible:
			for c in node.get_children(true):
				_walk(c, items, count, (node as CanvasLayer).layer, 0, 0, EVERYWHERE, false)
		return
	if not (node is CanvasItem):
		for c in node.get_children(true):
			_walk(c, items, count, layer, 0, 0, clip, false)
		return
	var ci := node as CanvasItem
	if not ci.visible:
		return
	var it := Item.new()
	it.node = ci
	it.layer = layer
	count.at += 1
	it.at = count.at
	if ci.top_level or not inside:
		count.root += 1
		root = count.root
		z = 0
		clip = EVERYWHERE
	it.root = root
	it.z = ci.z_index + (z if ci.z_as_relative else 0)
	if ci is Control:
		it.rect = (ci as Control).get_global_rect().intersection(clip)
		if (ci as Control).clip_contents:
			clip = it.rect
	items.append(it)
	for c in ci.get_children(true):
		_walk(c, items, count, layer, it.z, root, clip, true)

## 何かを描く部品か（入れ物だけの部品は数えない）
static func _draws(n: CanvasItem) -> bool:
	if n.self_modulate.a < 0.05:
		return false
	if n is Label:
		return not (n as Label).text.strip_edges().is_empty()
	return n is Button or n is LineEdit or n is TextEdit or n is Range or n is TextureRect or n is ColorRect or n is Panel or n is PanelContainer or n is NinePatchRect or n.has_method("_draw")

static func _alpha(n: CanvasItem) -> float:
	var a := 1.0
	var x: Node = n
	while x is CanvasItem:
		a *= (x as CanvasItem).modulate.a
		if (x as CanvasItem).top_level:
			break
		x = x.get_parent()
	return a

## その場所を押した時に受け取る部品（Godot と同じ順: 層 → 後から足した top_level・一番上の部品 → その中は後ろの子から）。
static func pick(view: Viewport, at: Vector2) -> Control:
	var roots: Array = []
	_roots(view, 0, false, roots, {"n": 0})
	roots.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1] if a[1] != b[1] else a[2] > b[2])
	for r in roots:
		var c := _pick_in(r[0], at)
		if c != null:
			return c
	return null

static func _roots(node: Node, layer: int, inside: bool, roots: Array, count: Dictionary) -> void:
	for c in node.get_children(true):
		if c is Viewport:
			continue
		count.n += 1
		if c is CanvasLayer:
			if (c as CanvasLayer).visible:
				_roots(c, (c as CanvasLayer).layer, false, roots, count)
			continue
		if c is CanvasItem and not (c as CanvasItem).visible:
			continue
		if c is Control and (not inside or (c as Control).top_level):
			roots.append([c, layer, count.n])
		_roots(c, layer, c is Control, roots, count)

static func _pick_in(c: Control, at: Vector2) -> Control:
	if not c.visible:
		return null
	var inside: bool = c._has_point(c.get_global_transform().affine_inverse() * at) if c.has_method("_has_point") else c.get_global_rect().has_point(at)
	if not c.clip_contents or inside:
		var kids := c.get_children(true)
		for k in range(kids.size() - 1, -1, -1):
			if kids[k] is Control and not (kids[k] as Control).top_level:
				var got := _pick_in(kids[k], at)
				if got != null:
					return got
	return c if inside and c.mouse_filter != Control.MOUSE_FILTER_IGNORE else null
