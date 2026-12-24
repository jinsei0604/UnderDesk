class_name RBMShelfFlipFx
extends RBMDeskFx
## 挑戦の棚の SIMPLE ⇔ HARDCORE（承認された動画 08）: 押した看板が揺れ、棚のカセットが波のように裏返って、次の並びになる。
## 値札は縦にひっくり返る。新しい一覧が届くまでは、今のカセットをそのまま並べておく（通信の長さは分からないので）。
## 操作は止めない: 途中で何かを押したら、動きを終わらせて、その操作をそのまま画面へ渡す。

const TURN := 11.0
const SWING := 34.0
## 一覧が届くのを待つ間、「読み込み中...」を出し始めるコマ（すぐ届く時は出さない）
const NOTICE_FROM := 30.0
const PIN_Y := 14.0
const SIGN_ART := Vector2(132, 46)

var _view: RBMOnlineBossListView
var _old_rows: Control
var _signs: Array = []       # [看板, 揺れの大きさ（度）, 絵]
var _to_hard := false
var _at := -1.0              # 裏返り始めるコマ（-1 = 一覧を待っている）
var _slots: Array = []       # 棚の10か所 {old, new, delay, turn, region}
var _old_labels: RBMCassetteTurn.Labels
var _new_labels: RBMCassetteTurn.Labels
var _old_ids: Dictionary = {}
var _quiet: Array = []       # 待っている間は出さない物（読み込み中の影・字）

## old_rows = 今のカセットの入れ物（view から外さず、ここが最後に片付ける）。null なら看板が揺れるだけ。
static func play(view: RBMOnlineBossListView, old_rows: Control, signs: Array, pressed: Control, quiet: Array) -> RBMShelfFlipFx:
	var fx := RBMShelfFlipFx.new()
	fx._view = view
	fx._old_rows = old_rows
	fx._quiet = quiet
	fx._to_hard = view.current_mode() == RBMCreatorDraft.CREATOR_MODE_ADVANCED
	for s in signs:
		fx._signs.append([s, 2.4 if s == pressed else 1.1])
	fx.blocks_input = false
	fx.length = SWING + 1.0 if old_rows == null else 1.0e9
	fx.cues = [[0, "desk_sign"]]
	fx.start(view)
	return fx

func _begin() -> void:
	for s in _signs:
		var v := SubViewport.new()
		v.size = Vector2i(SIGN_ART * K)
		v.transparent_bg = true
		v.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		var copy: Button = s[0].copy()
		copy.position = Vector2(2, 2) * K
		v.add_child(copy)
		add_child(v)
		var sprite := RBMDotSprite.new(v.get_texture(), K)
		add_child(sprite)
		s.append(sprite)
	for i in 10:
		_slots.append({"old": null, "new": null})
	if _old_rows == null:
		return
	var specs: Array = []
	for card in _old_rows.get_children():
		if not (card is RBMOnlineBossCard) or not (card as Control).visible:
			continue
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.focus_mode = Control.FOCUS_NONE
		_slots[card.shelf_slot()].old = card
		_slots[card.shelf_slot()].old_region = specs.size()
		specs.append((card as RBMOnlineBossCard).cassette_label() + [50])
	if not specs.is_empty():
		_old_labels = RBMCassetteTurn.Labels.new().build(specs)
		add_child(_old_labels)

## 新しい一覧が棚に並んだ。cards = 今のページの札（無ければ空。今のカセットは横を向いて消える）
func arrive(cards: Array) -> void:
	if not is_playing() or _at >= 0.0:
		return
	_at = maxf(2.0, frame + 1.0)
	var specs: Array = []
	for card in cards:
		var slot: Dictionary = _slots[card.shelf_slot()]
		slot.new = card
		slot.new_region = specs.size()
		specs.append((card as RBMOnlineBossCard).cassette_label() + [50])
	if not specs.is_empty():
		_new_labels = RBMCassetteTurn.Labels.new().build(specs)
		add_child(_new_labels)
	var last := 0.0
	var mode_new := "HARDCORE" if _to_hard else "SIMPLE"
	var mode_old := "SIMPLE" if _to_hard else "HARDCORE"
	# 右下から作る（左上のカセットほど手前）
	for n in 10:
		var i := 9 - n
		var slot: Dictionary = _slots[i]
		if slot.old == null and slot.new == null:
			continue
		var col := i % 5
		var delay := (absf(col - 1.0) if _to_hard else float(col)) * 1.7 + (i / 5) * 2.0
		slot.delay = delay
		last = maxf(last, delay)
		var a: Texture2D = _old_labels.get_texture() if slot.old != null else _new_labels.get_texture()
		var b: Texture2D = _new_labels.get_texture() if slot.new != null else a
		var turn := RBMCassetteTurn.new().setup("flip", mode_old, a, b)
		if slot.old != null:
			turn.region_a = _old_labels.region(slot.old_region)
		if slot.new != null:
			turn.region_b = _new_labels.region(slot.new_region)
		turn.shadow_alpha = 0.28
		turn.visible = false
		add_child(turn)
		slot.turn = turn
		slot.modes = [mode_old, mode_new]
	add_cue(_at, "desk_flip10")
	length = maxf(_at + last + TURN + 4.0, SWING + 1.0)

func _step(f: float) -> void:
	for s in _signs:
		_swing(s[0], s[1], s[2], f)
	if _old_rows == null:
		return
	for node in _quiet:
		fade(node, 0.0)
	if _at < 0.0:
		return
	for i in 10:
		if _slots[i].has("turn"):
			_flip(i, _slots[i], f - _at - float(_slots[i].delay))

func _paint(f: float) -> void:
	if _old_rows != null and _at < 0.0 and f >= NOTICE_FROM:
		notice(self, tr("読み込み中..."))

func _swing(plaque: Control, amp: float, sprite: RBMDotSprite, f: float) -> void:
	if f >= SWING:
		fade(plaque, 1.0)
		sprite.visible = false
		return
	fade(plaque, 0.0)
	var angle := deg_to_rad(amp * exp(-f / 9.0) * sin(f * 0.55))
	# 釘（看板の真上）を中心に揺れる
	var pin := Vector2(plaque.position.x / K + 63.0, PIN_Y)
	sprite.place(pin + (plaque.position / K - Vector2(2, 2) + SIGN_ART / 2.0 - pin).rotated(angle), angle)

func _flip(i: int, slot: Dictionary, t: float) -> void:
	var at := Vector2(5 + 126 * (i % 5), 80 + 134 * (i / 5))
	var old: RBMOnlineBossCard = slot.old
	var fresh: RBMOnlineBossCard = slot.new
	var turn: RBMCassetteTurn = slot.turn
	var half := t >= TURN * 0.5
	turn.visible = t >= 0.0 and t < TURN and not (half and fresh == null) and not (not half and old == null)
	if t < 0.0:
		if fresh != null: fade(fresh, 0.0)
		return
	if t >= TURN:
		if old != null: fade(old, 0.0)
		if fresh != null:
			_bare(fresh, 1.0)
			squash(fresh, 1.0, Vector2.ZERO)
			shift(fresh, Vector2(0, -[2, 1, 0, 0][mini(3, int(t - TURN))]))
			fade(fresh, 1.0)
		return
	var k := int(t)
	turn.set_mode(slot.modes[0] if k < 5 else slot.modes[1])
	var lift := sin(t / TURN * PI) * 7.0
	turn.shadow_offset = Vector2(4.0, 6.0 + lift)
	turn.show_frame(k if k < 5 else (9 if k < 6 else 15 - k), at + RBMOnlineBossCard.CART + RBMCassetteTurn.CENTER[50] - Vector2(0, lift), k >= 5)
	# 値札は縦にひっくり返る（カセット・順位の丸は、裏返る間は出さない）
	var q := roundf(27.0 * absf(1.0 - t / TURN * 2.0)) / 27.0
	if old != null:
		fade(old, 0.0 if half else 1.0)
		_bare(old, 0.0)
		squash(old, q, RBMOnlineBossCard.tag_center())
	if fresh != null:
		fade(fresh, 1.0 if half else 0.0)
		_bare(fresh, 0.0)
		squash(fresh, q, RBMOnlineBossCard.tag_center())

## 値札だけにする（alpha = 0）・元に戻す（1）
func _bare(card: RBMOnlineBossCard, alpha: float) -> void:
	card.hide_selection = alpha < 1.0
	for node_name in ["Cassette", "RankDisc", "RankBadge"]:
		var node := card.get_node_or_null(node_name) as CanvasItem
		if node != null:
			fade(node, alpha)

func _end() -> void:
	for slot in _slots:
		if is_instance_valid(slot.new):
			slot.new.hide_selection = false
	_drop_old()

func _drop_old() -> void:
	if is_instance_valid(_old_rows):
		_old_rows.queue_free()
	_old_rows = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		_drop_old()
