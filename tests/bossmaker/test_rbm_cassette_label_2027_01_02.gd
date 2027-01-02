extends GutTest

## カセットのラベルの絵の置き方（2027-01-02）: 顔を真ん中に寄せる決まりで、窓に全身が入る竜・狼・獅子のしっぽが反対側で切れていた。
## 全ボス（覚醒後も）× 大きさ6つ × ふつう・挑戦状の裏と表の全部で、窓に入る体は切れない・頭はいつも窓の中、を確かめる。

class Probe:
	extends RBMCassette
	var drawn: Array = []
	func _boss_in(view: Rect2, k: float) -> void:
		drawn.append([view, k])
		super._boss_in(view, k)
	## 絵の中の横の範囲（ドット）が、窓の左右の端からどれだけ内側にあるか [左, 右]
	func inside(part: Array) -> Vector2:
		var view: Rect2 = drawn[0][0]
		var k: float = drawn[0][1]
		var x := _place(view, _boss_texture(), k).x
		return Vector2(x + float(part[0]) * k - view.position.x, view.end.x - (x + float(part[1]) * k))
	func key() -> String:
		return boss_id + "_aw" if awakened and HEADS.has(boss_id + "_aw") else boss_id
	func body() -> Array:
		return BODIES.get(key(), [0, _boss_texture().get_width()])

func _all() -> Array:
	var made: Array = []
	for size: int in [26, 36, 50, 60, 75, 100]:
		for mode: String in ["SIMPLE", "AUTHOR", "FRONT"]:
			for id: String in RBMVisualAssets.BOSS_IDS:
				for awake in [false, true]:
					if awake and not RBMCassette.HEADS.has(id + "_aw"):
						continue
					var cart := Probe.new()
					cart.setup(id, "竜", mode, size)
					cart.awakened = awake
					add_child_autofree(cart)
					made.append(cart)
	return made

func _name(cart: Probe) -> String:
	return "%s %s %d" % [cart.key(), cart.mode, cart.cart_size]

func test_a_body_that_fits_the_label_is_never_cut() -> void:
	var carts := _all()
	await wait_process_frames(3)
	var fitting := 0
	var cut: Array = []
	for cart: Probe in carts:
		if cart.drawn.is_empty():
			cut.append(_name(cart) + " 絵が描かれていない")
			continue
		var view: Rect2 = cart.drawn[0][0]
		var wide: float = (float(cart.body()[1]) - float(cart.body()[0])) * float(cart.drawn[0][1])
		if view.size.x - wide < 4.0:
			continue
		fitting += 1
		var edge := cart.inside(cart.body())
		if minf(edge.x, edge.y) < 1.0:
			cut.append("%s 左%d 右%d" % [_name(cart), edge.x, edge.y])
	assert_gt(fitting, 250, "窓に全身が入る組み合わせ %d" % fitting)
	assert_eq(cut, [], "窓に入る体が切れている")

func test_the_head_is_always_inside_the_label() -> void:
	var carts := _all()
	await wait_process_frames(3)
	var out: Array = []
	for cart: Probe in carts:
		var head: Array = RBMCassette.HEADS[cart.key()]
		if (float(head[2]) - float(head[0])) * float(cart.drawn[0][1]) > (cart.drawn[0][0] as Rect2).size.x:
			continue
		var edge := cart.inside([head[0], head[2]])
		if minf(edge.x, edge.y) < 0.0:
			out.append("%s 左%d 右%d" % [_name(cart), edge.x, edge.y])
	assert_eq(out, [], "頭が窓の外へ出ている")
