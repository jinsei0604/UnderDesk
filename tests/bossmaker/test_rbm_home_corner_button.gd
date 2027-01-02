extends GutTest
## ホームの右の列のボタン（RBMHomeCornerButton の5つと QuitGameButton）。2026-12-21 ユーザー決定のホーム案A で、
## 右上の横並びのタイルから、パソコンのデスクトップのアイコンの列（絵の下に字）になった。
## - どれも同じ大きさ・同じ左端（文字の種類で大きさが変わらない）
## - 上から アカウント・（製品版は挑戦状）・図鑑・BGM・設定・言語・（離して）終了（2026-12-30 に「図鑑」を足した）。どれも画面の中で、重ならない
## - 絵は種類ごとに違う画像、文字は text のまま（言語の切り替えで変わる）

var _saved_locale := "ja"

func before_each() -> void:
	_saved_locale = RBMLocale.current_locale()

func after_each() -> void:
	RBMLocale.set_locale(_saved_locale)

const ORDER := ["AccountButton", "BossBookButton", "MusicRoomButton", "SettingsButton", "LocaleToggleButton", "QuitGameButton"]
const DESKTOP_KINDS := ["account", "book", "bgm", "gear", "lang", "power"]
const KINDS := ["globe", "gear", "note", "person"]

func _root() -> RBMGameRoot:
	var root := RBMGameRoot.new()
	add_child_autofree(root)
	await get_tree().process_frame
	return root

func test_the_four_tiles_have_the_same_size_in_both_languages() -> void:
	for locale in ["ja", "en", "zh"]:
		RBMLocale.set_locale(locale)
		var root := await _root()
		await get_tree().process_frame
		var above := 0.0
		for i in ORDER.size():
			var b := root.find_child(ORDER[i], true, false) as Button
			assert_not_null(b, ORDER[i])
			if b == null:
				continue
			if ORDER[i] != "QuitGameButton":
				assert_true(b is RBMHomeCornerButton, "%s は RBMHomeCornerButton" % ORDER[i])
			var rect := b.get_global_rect()
			assert_eq(rect, RBMDesktopHome.icon_rect(DESKTOP_KINDS[i]), "%s %s: 決めた場所と大きさ（文字で変わらない）" % [locale, ORDER[i]])
			assert_true(Rect2(0, 0, 1280, 720).encloses(rect), "%s %s: 画面の中" % [locale, ORDER[i]])
			assert_gte(rect.position.y, above, "%s %s: 上のアイコンと重ならない" % [locale, ORDER[i]])
			assert_false(rect.intersects(RBMGameRoot.HOME_MONITOR_CREATE_RECT), "窓と重ならない")
			var art := b.get_node_or_null("DesktopIcon") as RBMDesktopHome.IconArt
			assert_not_null(art, "%s の絵" % ORDER[i])
			assert_eq(art.kind, DESKTOP_KINDS[i], "%s のアイコン" % ORDER[i])
			assert_not_null(art._tex, "%s の絵の画像がある" % ORDER[i])
			assert_false(b.text.is_empty(), "%s %s: 文字がある" % [locale, ORDER[i]])
			above = rect.end.y
		root.queue_free()
		await get_tree().process_frame

func test_each_icon_is_a_different_picture() -> void:
	var seen := {}
	for kind in KINDS:
		var tex := RBMHomeCornerButton.icon_texture(kind)
		assert_eq(tex.get_size(), Vector2(RBMHomeCornerButton.ICON_PX, RBMHomeCornerButton.ICON_PX))
		var img := tex.get_image()
		var lit := 0
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.5:
					lit += 1
		assert_gt(lit, 60, "%s の絵が描かれている" % kind)
		var key := img.get_data().hex_encode()
		assert_false(seen.has(key), "%s は他のアイコンと違う絵" % kind)
		seen[key] = true
	assert_same(RBMHomeCornerButton.icon_texture("gear"), RBMHomeCornerButton.icon_texture("gear"), "同じ種類は1回だけ作る")

func test_the_labels_follow_the_language() -> void:
	RBMLocale.set_locale("ja")
	var root := await _root()
	var labels := {}
	for n in ORDER:
		labels[n] = (root.find_child(n, true, false) as Button).text
	assert_eq(labels["SettingsButton"], "設定")
	assert_eq(labels["MusicRoomButton"], "BGM")
	assert_eq(labels["AccountButton"], "アカウント")
	assert_eq(labels["LocaleToggleButton"], "日本語", "言語のアイコンの字は今の言語（試作 01）")
	RBMLocale.set_locale("en")
	await get_tree().process_frame
	assert_eq((root.find_child("SettingsButton", true, false) as Button).text, "Settings")
	assert_eq((root.find_child("MusicRoomButton", true, false) as Button).text, "Music")
	assert_eq((root.find_child("AccountButton", true, false) as Button).text, "Account")
	assert_eq((root.find_child("LocaleToggleButton", true, false) as Button).text, "English")
