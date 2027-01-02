extends Node
## 矢印キー（十字キー）で、見た目どおりの隣へ移る（2027-01-02）。RBMGameRoot が1つ持つ。
## Godot の標準の選び方は「その向きにある、縁どうしが一番近い物」なので、札や棚が詰まった画面では、
## 「→」で隣の札ではなく上の看板や下の帯へ飛んでいた。ここでは同じ段・同じ列にある物を先に選ぶ
## （左右は同じ段をいつも優先。上下は、同じ列の物が遠すぎて、近くにずれの小さい物がある時だけ、そちらを選ぶ）。
## 矢印を押した時に行き先を教えるだけで、移るのは標準の仕組みのまま。だから、矢印を自分で使う部品（文字の欄・つまみ）と、
## 行き先を自分で決めている部品（focus_neighbor_*）は今までどおりに動く。

const SIDES := {"ui_left": SIDE_LEFT, "ui_right": SIDE_RIGHT, "ui_up": SIDE_TOP, "ui_down": SIDE_BOTTOM}
## 同じ並びとみなす、重なりの幅（px）。枠の影が触れているだけの物は入れない
const TOUCH := 2.0

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	for action: String in SIDES:
		if event.is_action_pressed(action, true):
			_aim(get_viewport().gui_get_focus_owner(), SIDES[action])
			return

func _aim(from: Control, side: Side) -> void:
	if from == null or not get_parent().is_ancestor_of(from) or not from.get_focus_neighbor(side).is_empty():
		return
	var to := neighbor(from, side, get_parent())
	from.set_focus_neighbor(side, from.get_path_to(to) if to != null else NodePath("."))  # 行き先が無ければ動かない
	from.set_focus_neighbor.call_deferred(side, NodePath())

## from から side の向きにある、次に選ぶ物（無ければ null）。top = この中だけから選ぶ（省くと画面の全部）。
static func neighbor(from: Control, side: Side, top: Node = null) -> Control:
	var usual := from.find_valid_focus_neighbor(side)
	if usual is BaseButton and (usual as BaseButton).disabled or usual != null and top != null and not top.is_ancestor_of(usual):
		usual = null
	var a := from.get_global_rect()
	if usual != null:
		var r := usual.get_global_rect()
		if a.grow(TOUCH).encloses(r) or r.grow(TOUCH).encloses(a):
			return usual  # 札と、その上に乗った小さなボタン
	var lists: Array[Node] = []
	var node := from.get_parent()
	while node != null:
		if node is ScrollContainer:
			lists.append(node)
		node = node.get_parent()
	var choices: Array[Control] = []
	_collect(top if top != null else from.get_viewport(), Rect2(Vector2(-1e6, -1e6), Vector2(2e6, 2e6)), lists, choices)
	var best: Control = null
	for c in choices:
		if c != from and _ahead(a, c.get_global_rect(), side) and (best == null or _better(a, c.get_global_rect(), best.get_global_rect(), side)):
			best = c
	return best if best != null else usual

## 見えていて選べる物を集める。スクロールする一覧の中は見えている物だけ（from のいる一覧は、隠れている次の行も）。
static func _collect(node: Node, clip: Rect2, lists: Array[Node], choices: Array[Control]) -> void:
	for child in node.get_children(true):
		if child is Viewport or child is CanvasItem and not (child as CanvasItem).visible or child is CanvasLayer and not (child as CanvasLayer).visible:
			continue
		var inner := clip
		var c := child as Control
		if c != null:
			var rect := c.get_global_rect()
			if c.get_focus_mode_with_override() == Control.FOCUS_ALL and not (c is BaseButton and (c as BaseButton).disabled) and clip.intersects(rect):
				choices.append(c)
			if c is ScrollContainer and not lists.has(c):
				inner = clip.intersection(rect)
		_collect(child, inner, lists, choices)

static func _across(side: Side) -> bool:
	return side == SIDE_LEFT or side == SIDE_RIGHT

## b が a の side の側にあるか（少し重なっていてもよい）。
static func _ahead(a: Rect2, b: Rect2, side: Side) -> bool:
	match side:
		SIDE_LEFT: return (a.end.x > b.end.x or a.position.x >= b.end.x) and a.position.x > b.position.x
		SIDE_RIGHT: return (a.position.x < b.position.x or a.end.x <= b.position.x) and a.end.x < b.end.x
		SIDE_TOP: return (a.end.y > b.end.y or a.position.y >= b.end.y) and a.position.y > b.position.y
	return (a.position.y < b.position.y or a.end.y <= b.position.y) and a.end.y < b.end.y

## 進む向きの、手前の縁までの距離（重なっていれば負）。
static func _gap(a: Rect2, b: Rect2, side: Side) -> float:
	match side:
		SIDE_LEFT: return a.position.x - b.end.x
		SIDE_RIGHT: return b.position.x - a.end.x
		SIDE_TOP: return a.position.y - b.end.y
	return b.position.y - a.end.y

## 左右なら同じ段・上下なら同じ列か。
static func _in_line(a: Rect2, b: Rect2, side: Side) -> bool:
	if _across(side):
		return minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y) > TOUCH
	return minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x) > TOUCH

## b が c より良い行き先か。
static func _better(a: Rect2, b: Rect2, c: Rect2, side: Side) -> bool:
	if _line_wins(a, b, c, side):
		return true
	if _line_wins(a, c, b, side):
		return false
	return _far(a, b, side) < _far(a, c, side)

## b だけが同じ並びにあって、それが c より良いか。
static func _line_wins(a: Rect2, b: Rect2, c: Rect2, side: Side) -> bool:
	if _in_line(a, c, side) or not _in_line(a, b, side):
		return false
	if _across(side) or _gap(a, c, side) < 0.0:
		return true
	var aside := maxf(a.position.x - c.end.x, c.position.x - a.end.x)
	return maxf(0.0, _gap(a, b, side)) < _gap(a, c, side) + c.size.y + aside

## 遠さ（進む向きの距離を、横のずれより重く見る）。
static func _far(a: Rect2, b: Rect2, side: Side) -> float:
	var ahead := maxf(0.0, _gap(a, b, side))
	var off := a.get_center() - b.get_center()
	var aside := off.y if _across(side) else off.x
	return 13.0 * ahead * ahead + aside * aside
