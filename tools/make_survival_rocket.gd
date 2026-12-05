extends SceneTree
## 月面の迷子の耐久勝利「迎えのロケット」の絵を書き出す（2026-12-04）。
## 起動: godot --headless --path . -s res://tools/make_survival_rocket.gd
## 出力: assets_bossmaker/battle/astronaut/props/rocket_ride.png … 100×170 ドットのコマを横に7つ（扉の開き具合 0=閉じた … 6=開いた）。
## 扉は横へ滑って開く。各コマは「開いた絵」の開口の中にだけ、ずらした扉の板を描く（開口の丸い角の外へはみ出さない）。
## 絵を直す時は tools/survival_rocket_art.gd を直してこれを起動し、Godot で読み込み直す。
const Art = preload("res://tools/survival_rocket_art.gd")
const OUT_PATH := "res://assets_bossmaker/battle/astronaut/props/rocket_ride.png"
const STEPS := 6

func _init() -> void:
	var art: Dictionary = Art.build()
	var sheet := Image.create(Art.W * (STEPS + 1), Art.H, false, Image.FORMAT_RGBA8)
	for i in range(STEPS + 1):
		var shift := int(round(float(Art.DOOR.size.x) * i / STEPS))
		var img: Image = (art.open as Image).duplicate()
		var door: Image = art.door
		for y in range(Art.DOOR.size.y):
			for x in range(Art.DOOR.size.x - shift):
				var c := door.get_pixel(x, y)
				var ix := Art.DOOR.position.x + x + shift
				var iy := Art.DOOR.position.y + y
				if c.a > 0.5 and Art._in_door(ix, iy):
					img.set_pixel(ix, iy, c)
		sheet.blit_rect(img, Rect2i(0, 0, Art.W, Art.H), Vector2i(Art.W * i, 0))
	var err := sheet.save_png(OUT_PATH)
	print("SURVIVAL_ROCKET ", OUT_PATH, " err=", err, " size=", sheet.get_size())
	quit()
