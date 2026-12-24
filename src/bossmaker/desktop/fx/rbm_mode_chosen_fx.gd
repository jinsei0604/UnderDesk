class_name RBMModeChosenFx
extends RBMDeskFx
## SIMPLE／HARDCORE を選んだ時（承認された動画 07）: 選んだカセットが札から浮いて、くるっと回りながら作業台の左上へ。
## 表に返ると、まっさらなラベル。残った札と見出しはどき、工程の札・右の紙・左下の表・下のボタンが順に入ってくる（約0.6秒）。
## 作成の画面は、押した時にもう始まっている（RBMCreatorMain）。ここではその部品の見た目の場所を動かし、前の画面の写しを奥に重ねるだけ。

const T := 2.0
const FLY := 16.0
const LIFT := 30.0
## カセットの札の場所（札の中のドット）
const CASSETTE := Vector2(12, 14)

var _main: RBMCreatorMain
var _shot: RBMScreenShot
var _mode := "SIMPLE"
## 選んだ札・選ばなかった札の四角（ドット）と、選んだ札の紙の色
var _chosen := Rect2()
var _other := Rect2()
var _paper := Color.WHITE
var _under: Control
var _pieces := {}
var _turn: RBMCassetteTurn
var _labels: RBMCassetteTurn.Labels
var _bar: Control
var _scroll: ScrollContainer
var _sheets: Array = []

## chosen・other = 2枚の札（押した時の場所を覚えるだけ）
static func play(main: RBMCreatorMain, shot: RBMScreenShot, mode_name: String, chosen: RBMCreatorTopChoice.Card, other: RBMCreatorTopChoice.Card) -> RBMModeChosenFx:
	main._refresh_world_ui()  # 工程の札などは次のコマに作られるので、動かす前に先に作っておく（2回呼んでも同じ）
	var fx := RBMModeChosenFx.new()
	fx._main = main
	fx._shot = shot
	fx._mode = mode_name
	fx._chosen = Rect2(chosen.position / K, chosen.size / K)
	fx._other = Rect2(other.position / K, other.size / K)
	fx._paper = RBMDesktop.PAPER_HI if chosen.glow > 0.5 else RBMDesktop.PAPER
	fx.length = T + 34.0
	fx.cues = [[T, "desk_pickup"], [T + 12.0, "desk_card_up", -4.0], [T + 15.0, "desk_set_down"], [T + 17.0, "desk_tabs"]]
	fx.start(main)
	return fx

## モードを選ぶ画面を開いた時に、使う絵とシェーダーを先に用意する（押した時に止まらないように）
static func warm(host: Node) -> void:
	RBMCassetteTurn.warm(["mode"])
	RBMDeskFx.warm_shaders(host, [RBMCassetteTurn.SHADER, RBMScreenShot.CUT, RBMDotSprite.SHADER])

func _begin() -> void:
	# 奥: どいていく前の画面（地と同じ色の所は抜いてある）
	_under = Control.new()
	_under.name = "LeavingModeChoice"
	_under.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_under.set_meta("desktop_skip", true)
	_under.set_meta("world_skip", true)
	for e: Array in [["other", _other.grow_individual(4, 4, 8, 6)], ["chosen", _chosen.grow_individual(4, 4, 8, 6)]]:
		var card: Rect2 = e[1]
		_pieces[e[0]] = _shot.piece(card, true, Rect2(4, 4, card.size.x - 12, card.size.y - 10))
	_pieces["head"] = _shot.piece(Rect2(0, 19, 640, 52), true)
	_pieces["foot"] = _shot.piece(Rect2(0, 318, 640, 42), true)
	for piece in _pieces.values():
		_under.add_child(piece)
	# カセットを取った後の紙
	var cart := RBMCassette.new().setup("", "", _mode, 60)
	var hole := Rect2(Vector2(4, 4) + CASSETTE, cart.cart_texture().get_size() + Vector2(2, 2))
	cart.free()
	var patch := Control.new()
	patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	patch.draw.connect(func(): box(patch, hole.position.x, hole.position.y, hole.size.x, hole.size.y, _paper))
	_pieces["chosen"].add_child(patch)
	_main.add_child(_under)
	var ground := _main.get_node_or_null("DesktopGround")
	_main.move_child(_under, ground.get_index() + 1 if ground != null else 0)
	# 回るカセット: 表は今出ているラベル（モードの名前入り）、裏へ回った後はまっさらなラベル
	_labels = RBMCassetteTurn.Labels.new().build([["", "", _mode, 75]])
	add_child(_labels)
	_turn = RBMCassetteTurn.new().setup("mode", _mode, _shot.get_texture(), _labels.get_texture())
	var r: Array = RBMCassette.LABEL_RECTS[60]
	_turn.region_a = Rect2((_chosen.position + CASSETTE + Vector2(r[0], r[1])) / RBMScreenShot.DOTS, Vector2(r[2], r[3]) / RBMScreenShot.DOTS)
	_turn.shadow_alpha = 0.28
	add_child(_turn)
	_bar = _shot.piece(Rect2(0, 0, 640, 18))
	add_child(_bar)
	_scroll = _main._boss_profile_panel.get_node_or_null("BossProfileScroll")
	if _scroll != null:
		_scroll.clip_contents = false  # 左下の表が、画面の下から上がってくるように
	var view := _main._current_view() as Node
	for node_name in ["NameCard", "AppearanceCard"]:
		_sheets.append(view.find_child(node_name, true, false))

func _step(f: float) -> void:
	var g := maxf(0.0, f - T)
	_pieces["other"].move(Vector2(0, g * g * 1.9))
	_pieces["chosen"].move(Vector2(0, iq(maxf(0.0, g - 2.0)) * 1.7))
	_pieces["head"].move(Vector2(0, -g * g * 0.8))
	_pieces["foot"].move(Vector2(0, g * g * 0.8))
	_bar.visible = f < T + 14.0
	# 工程の札は左から順に上から、右の紙は右から、左下の表と下のボタンは下から
	var tabs := (_main._header.get_meta("desktop_tabs") as RBMDesktopParts.StepTabs).buttons() if _main._header.has_meta("desktop_tabs") else []
	for i in tabs.size():
		var at := T + 14.0 + i * 2.0
		shift(tabs[i], Vector2(0, -(1.0 - back(p(f, at, at + 8.0), 2.0)) * 26.0))
		fade(tabs[i], 1.0 if f >= at else 0.0)
	for i in _sheets.size():
		shift(_sheets[i], Vector2((1.0 - ou4(p(f, T + 9.0 + i * 2.0, T + 24.0 + i * 3.0))) * 450.0, 0))
	shift(_main._boss_profile_panel._card, Vector2(0, (1.0 - ou4(p(f, T + 12.0, T + 27.0))) * 170.0))
	shift(_main._nav_row, Vector2(0, (1.0 - ou(p(f, T + 20.0, T + 30.0))) * 46.0))
	# カセット
	var cart := _main._boss_profile_panel.cassette
	var k := p(f, T, T + FLY)
	var landed := k >= 1.0
	fade(cart, 1.0 if landed else 0.0)
	shift(cart, Vector2(0, -[2.0, 1.0, 0.0][clampi(int(f - T - FLY), 0, 2)] if landed else 0.0))
	_turn.visible = not landed
	if not landed:
		var e := RBMCassetteTurn.turn_ease(k)
		var h := sin(k * PI)
		var from := _chosen.position + CASSETTE + RBMCassetteTurn.CENTER[60]
		var to := cart.get_global_rect().position / K + RBMCassetteTurn.CENTER[75]
		_turn.shadow_offset = Vector2(4.0 + h * 8.0, 6.0 + h * 14.0)
		_turn.show_frame(int(roundf(k * 15.0)), from.lerp(to, e) - Vector2(0, h * LIFT), e >= 0.5)

func _restore() -> void:
	super()
	if is_instance_valid(_under):
		_under.queue_free()
	if is_instance_valid(_scroll):
		_scroll.clip_contents = true
