extends Control
## 戦場の背景の絵の「続き」（表示専用、2026-12-14）。画面の外側の帯だけに、背景の絵を折り返して描く。ふだんは画面の外なので見えない。
## 揺れでずれた時も、画面全体の仕上げの処理が端の外を読んだ時も、暗い下地ではなく絵の続きになる。置く所は2つ:
## - 背景（rbm_fullscreen_battle_ui.gd の FullScreenBattleBackground）の子: 背景と絵だけが動く揺れ（rbm_hero_action.gd など）の分。
## - 戦場（ステージ）の後ろ: 戦場ごと動く揺れ（rbm_battlefield_camera.gd）の分。戦場は自分の枠の外を描かないので、別に要る。

## 外側へ描く幅。揺れの最大（竜の覚醒の46px）より大きく、背景の1ドット（2px）の倍数。
const MARGIN := 96.0
const NODE_NAME := "BattlefieldBleed"

var _background: TextureRect

## 背景の続きを描く部品を作る（置き場所・大きさは呼んだ側が決める）。
static func create(background: TextureRect) -> Control:
	var bleed := new()
	bleed.name = NODE_NAME
	bleed._background = background
	bleed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bleed.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bleed.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	# 背景の絵が変わると背景が描き直されるので、その時に一緒に描き直す
	background.draw.connect(bleed.queue_redraw)
	return bleed

## 背景の子として置く。
static func attach(background: TextureRect) -> void:
	var bleed := create(background)
	background.add_child(bleed)
	bleed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _draw() -> void:
	if not is_instance_valid(_background) or _background.texture == null:
		return
	var image := _background.texture.get_size()
	if size.x <= 0.0 or size.y <= 0.0 or image.x <= 0.0 or image.y <= 0.0:
		return
	# 背景と同じ置き方（画面いっぱい・はみ出しは切る＝STRETCH_KEEP_ASPECT_COVERED）
	var unit := maxf(size.x / image.x, size.y / image.y)
	var start := (image - size / unit) * 0.5
	for strip: Rect2 in [
		Rect2(-MARGIN, -MARGIN, size.x + MARGIN * 2.0, MARGIN), Rect2(-MARGIN, size.y, size.x + MARGIN * 2.0, MARGIN),
		Rect2(-MARGIN, 0.0, MARGIN, size.y), Rect2(size.x, 0.0, MARGIN, size.y)]:
		draw_texture_rect_region(_background.texture, strip, Rect2(start + strip.position / unit, strip.size / unit))
