class_name RBMDemoGuide
extends Control

## ガイド（2026-10-28 体験版のガイドとして作り、2026-10-29 に作り直し）。ホーム左上の「ガイド」と、体験版の初めての起動の
## 歓迎画面（RBMDemoWelcome）の「はじめる」の後に出す。見た目は紺＋水色（RBMChallengeListStyle）。閉じる・前へ・次へ・Esc。
## 2026-12-08: ボスの作り方のページを足し、製品版にも置く（クラス名は前のまま）。体験版: 戦闘の遊び方・ボスの作り方（SIMPLE）・
## 体験版でできること。製品版: 戦闘の遊び方・SIMPLE の作り方・HARDCORE の作り方・オンライン。下の部のボタンで、その部の最初の
## ページへ飛べる。説明が画像の下に入らない時は、画像を小さくして入れる。
## 2026-12-09: ボス作成の中の画面（行動の作り方・指定行動・覚醒・ステータス編集・挑戦設定・HARDCORE の追加の行動）の
## 詳しいページを足した。ボス作成の画面の上の「ガイド」（RBMCreatorMain）も、この画面をその画面のページで開く。
##
## 2026-10-29 ユーザー確定: 文章中心をやめ、各ページに実際のゲームの画面（assets_bossmaker/ui/demo_guide/、体験版を
## 起動して撮って大事な所を切り抜いた画像。日本語・英語それぞれ）を大きく出し、番号の枠（Godot の UI として画像の上に
## 重ねる）と、番号に対応した短い説明を下に並べる。番号の枠の位置は、画像（切り抜いた後）の画素の座標で持つ。

signal closed

const S := preload("res://src/bossmaker/challenge/rbm_challenge_list_style.gd")
const Menu := preload("res://src/bossmaker/challenge/rbm_menu_ui.gd")
## 初めての起動で一度だけ自動で出したかを覚えるファイル（体験版の置き場の中）。
const SEEN_FILE := "demo_guide_seen.json"
const PANEL_SIZE := Vector2(1240, 700)
const IMAGE_DIR := "res://assets_bossmaker/ui/demo_guide/"
## 画像を出す枠（パネルの中）。画像は縦横比を保ってこの中に収め、上に寄せる（説明はその下から）。
const IMAGE_BOX := Rect2(20, 58, 1200, 474)
const BUTTON_ROW_Y := 646.0
## 番号の枠と丸の色（ゲームの水色の枠と見分けられる明るい黄色）。
const MARK_COLOR := Color("ffcc4d")
const MARK_TEXT := Color("10161c")

## 1ページの形: section: 部の id（下の部のボタン）。title: 見出し。image: 画像の名前（<image>_<ja|en>.png）。
## marks: 番号の枠（画像の画素の座標）。marks_en: 英語の画面で枠の位置が違う時だけ。lines: 番号の説明（marks と同じ順）。
## notes: 番号の無い小さな補足。badges: 番号の丸を枠の左上以外に置く時（画像の画素の座標、丸の左上。番号は0から）。
## badges_en: 英語の画面で丸の位置が違う時だけ。image の名前は、ページを指す名前にも使う（page_index_of()、ボス作成の「ガイド」）。
## ボスの作り方のページ（2026-12-08、ユーザー「体験版のガイドにボス作成の作り方を入れてほしい。今だとわからない。製品版にも
## シンプルだけじゃなくハードコアの作成方法もわかりやすく。体験版はシンプルだけ」）の画像は、本物のゲームで撮った画面
## （prototypes/creation_guide_2026-12-08/tools/capture_steps.gd）を build_guide_images.mjs で切り抜き、番号の枠の位置も
## 撮った時の部品の矩形から計算した物。
const PAGE_BATTLE := {"section": "play", "title": "戦闘の遊び方", "image": "battle",
	"marks": [Rect2(916, 452, 350, 252), Rect2(248, 652, 208, 32), Rect2(16, 12, 640, 70)],
	# ② の丸は枠の右（カードのすきま）に置く（左上だと HP の数字にかかる）。値は画像の画素の座標（丸の左上）。
	"badges": {1: Vector2(446, 640)},
	"lines": ["味方の番になったら通常攻撃・スキル・防御から行動を選ぼう", "スキルにはSPを使うよ", "ボスのHPを0にすれば勝利！ 味方が全滅すると敗北だよ"],
	"notes": ["弱点の属性で攻撃するとダメージが増えるよ"]}
## 体験版: 作り方を選ぶ画面（HARDCORE は製品版だけ）
const PAGE_MAKE_MODE_DEMO := {"section": "make", "title": "ボスを作ろう", "image": "make_mode_demo",
	"marks": [Rect2(20, 153, 608, 348), Rect2(20, 24, 1240, 52)],
	"lines": ["ホームの「ボス作成」→「新しいボス戦を作る」で SIMPLE を選んで作り始めよう", "作り始めた後は作り方を変えられないよ"],
	"notes": ["ボスは STEP1〜5 の順に作るよ。画面の下の「次へ」で次の STEP へ進もう"]}
## 製品版: SIMPLE と HARDCORE の違い
const PAGE_MAKE_MODE := {"section": "make", "title": "ボスを作ろう：SIMPLE と HARDCORE", "image": "make_mode",
	"marks": [Rect2(20, 153, 608, 348), Rect2(652, 153, 608, 348), Rect2(20, 24, 1240, 52)],
	"lines": ["SIMPLE：使用率と指定ターンで手軽にボスを作れるよ。はじめてならこちら", "HARDCORE：ターンごとの行動・条件・勝利条件まで細かく決められるよ", "作り始めた後は作り方を変えられないよ"],
	"notes": ["ホームの「ボス作成」→「新しいボス戦を作る」で選ぶよ。STEP の順に作ろう。画面の下の「次へ」で次の STEP へ進むよ"]}
const PAGE_STEP1 := {"section": "make", "title": "STEP1 外見と基本情報", "image": "make_step1",
	"marks": [Rect2(794, 75, 72, 47), Rect2(746, 385, 120, 47), Rect2(29, 13, 195, 276)],
	"marks_en": [Rect2(796, 75, 70, 47), Rect2(671, 357, 195, 47), Rect2(29, 13, 195, 276)],
	"lines": ["「編集」でボスの名前を決めよう", "「外見を変更」でボスの姿を選ぼう", "左の一覧で STEP を行き来できるよ"],
	"notes": []}
const PAGE_STEP2 := {"section": "make", "title": "STEP2 能力", "image": "make_step2",
	"marks": [Rect2(322, 75, 528, 223), Rect2(322, 334, 413, 47), Rect2(322, 417, 413, 47)],
	"marks_en": [Rect2(322, 75, 528, 223), Rect2(322, 334, 516, 47), Rect2(322, 417, 516, 47)],
	"lines": ["HP・ATK（攻撃力）・SPD（素早さ）を決めよう", "弱点：この属性の攻撃で受けるダメージが増えるよ", "耐性：この属性の攻撃で受けるダメージが減るよ"],
	"notes": []}
const PAGE_STEP3 := {"section": "make", "title": "STEP3 行動", "image": "make_step3",
	"marks": [Rect2(380, 47, 412, 214), Rect2(380, 299, 412, 134), Rect2(380, 475, 412, 47)],
	"marks_en": [Rect2(380, 47, 412, 240), Rect2(380, 325, 412, 155), Rect2(380, 522, 412, 47)],
	"lines": ["通常行動：ボスの技を作って使用率（使う割合）を決めよう。合計は100%", "指定行動：決めたターンに決めた技を使わせられるよ", "覚醒：条件を満たすとボスが覚醒して姿と力が変わるよ"],
	"notes": ["行動のカードを押すと技の名前・威力・属性・対象を変えられるよ"]}
## ボス作成の中の画面の詳しいページ（2026-12-09、ユーザー「ボス作成の1ページずつガイドを出してほしい。指定行動はどんな設定が
## できるのか、パーティー側のステータス編集は何ができるのかとか。実況してくれた人がガイドが無くて使ってくれなかった」）。
## ボス作成の各画面の「ガイド」から、その画面のページを開く（RBMCreatorMain.guide_page_id()）。画像は
## prototypes/creation_guide_2026-12-08/tools/capture_details.gd で本物のゲームを撮って作った物。
## 番号の丸は、枠が縦に続く所では枠の左の空いた所に置く（badges、英語で位置が違う時は badges_en）。
const PAGE_ACTION_NEW := {"section": "make", "title": "STEP3 行動の作り方", "image": "make_action_new",
	"marks": [Rect2(380, 66, 427, 43), Rect2(380, 105, 188, 47), Rect2(380, 148, 427, 156), Rect2(380, 300, 427, 92)],
	"marks_en": [Rect2(380, 66, 427, 43), Rect2(380, 105, 198, 47), Rect2(380, 148, 427, 156), Rect2(380, 300, 427, 92)],
	"badges": {0: Vector2(346, 73), 1: Vector2(346, 112), 2: Vector2(346, 155), 3: Vector2(346, 307)},
	"lines": ["行動名：技の名前をつけよう（空のままなら「無名」になるよ）", "種類：攻撃・自己回復・ATK自己強化から選ぼう",
		"攻撃なら対象（単体・全体）・属性・ATK倍率（威力）を決めるよ。基準ダメージで強さを確かめよう", "使用率：その行動を使う割合だよ。0%の行動は使われないよ"],
	"notes": ["「行動を追加」で一覧に入るよ。後から行動のカードを押すと、変えたり削除したりできるよ"]}
const PAGE_SCRIPTED := {"section": "make", "title": "STEP3 指定行動", "image": "make_scripted",
	"marks": [Rect2(380, 96, 187, 43), Rect2(380, 135, 366, 140), Rect2(672, 39, 120, 57)],
	"marks_en": [Rect2(380, 122, 202, 43), Rect2(380, 161, 409, 139), Rect2(679, 39, 113, 83)],
	"badges": {0: Vector2(346, 103), 1: Vector2(346, 142)},
	"badges_en": {0: Vector2(346, 129), 1: Vector2(346, 168)},
	"lines": ["発動ターン：何ターン目に使うかを決めよう。そのターンに1回だけ使うよ",
		"発動タイミング：通常行動の代わりに使う・ターン開始時に追加で使う・ターン終了時に追加で使うから選べるよ",
		"「性能を編集」で技の名前・威力・属性・対象を変えられるよ"],
	"notes": ["「追加で使う」は、そのターンの通常行動とは別にもう1回行動するよ"]}
const PAGE_AWAKENING := {"section": "make", "title": "STEP3 覚醒① 覚醒した時の効果", "image": "make_awakening",
	"marks": [Rect2(380, 136, 412, 152), Rect2(380, 284, 412, 222)],
	"marks_en": [Rect2(380, 136, 429, 152), Rect2(380, 284, 429, 222)],
	"badges": {0: Vector2(346, 143), 1: Vector2(346, 291)},
	"lines": ["自己強化：覚醒した時にATKを上げるよ。強化倍率と持続ターンを決めよう", "HP回復：覚醒した時にHPを回復するよ。固定値か最大HP割合で決めよう"],
	"notes": ["STEP3の「＋ 覚醒を追加する」から開くよ。効果は「＋ 自己強化を追加する」「＋ HP回復を追加する」で付けよう", "覚醒できるのは、覚醒に対応した外見のボスだけだよ"]}
const PAGE_AWAKENING_CONDITION := {"section": "make", "title": "STEP3 覚醒② 覚醒する条件", "image": "make_awakening_condition",
	"marks": [Rect2(380, 254, 412, 47), Rect2(380, 297, 412, 47), Rect2(380, 340, 412, 129)],
	"marks_en": [Rect2(380, 254, 429, 47), Rect2(380, 297, 429, 47), Rect2(380, 340, 429, 129)],
	"badges": {0: Vector2(346, 261), 1: Vector2(346, 304), 2: Vector2(346, 347)},
	"lines": ["付けた条件の一覧だよ。条件を満たすとボスが覚醒するよ", "「＋ 条件をつける」で条件を増やそう。2つ以上の時は「すべて満たす」か「いずれかを満たす」を選べるよ",
		"条件はボスHP・ターン・攻略側生存人数・特定キャラクターの状態から選んで、比較方法と数値を決めるよ"],
	"notes": ["例：ボスHPが50%以下になったら覚醒"]}
const PAGE_STEP4 := {"section": "make", "title": "STEP4 攻略パーティ", "image": "make_step4",
	"marks": [Rect2(260, 236, 652, 100), Rect2(268, 79, 636, 151), Rect2(747, 496, 149, 44)],
	"lines": ["味方を選んで「空き」か「編成に入れる」を押すと、挑戦する人が使うパーティに入るよ", "パーティは4人まで。並んだ味方を押してから別の位置を押すと、順番を入れ替えられるよ", "「ステータス編集」で味方の能力・技・覚醒も調整できるよ"],
	"notes": ["挑戦する人はここで決めたパーティで戦うよ"]}
const PAGE_STATUS_SKILLS := {"section": "make", "title": "STEP4 ステータス編集① 使えるスキル", "image": "make_status_skills",
	"marks": [Rect2(276, 79, 251, 42), Rect2(276, 121, 226, 47), Rect2(276, 164, 618, 174), Rect2(276, 481, 72, 47)],
	"marks_en": [Rect2(276, 79, 276, 42), Rect2(276, 121, 179, 47), Rect2(276, 164, 618, 174), Rect2(276, 481, 103, 47)],
	"badges": {0: Vector2(244, 86), 1: Vector2(244, 128), 2: Vector2(244, 171), 3: Vector2(244, 488)},
	"lines": ["「使用可能スキル」と「性能調整」をタブで切り替えるよ", "「すべてON」「すべてOFF」でまとめて切り替えられるよ",
		"チェックを外したスキルは、この戦闘で挑戦する人が使えなくなるよ", "「決定」で確定しよう"],
	"notes": ["STEP4で編成に入れた味方を選んで「ステータス編集」を押すと開くよ。スキルの一覧の「編集」でこの画面になるよ"]}
const PAGE_STATUS_STATS := {"section": "make", "title": "STEP4 ステータス編集② 能力", "image": "make_status_stats",
	"marks": [Rect2(423, 79, 104, 42), Rect2(276, 122, 618, 186), Rect2(276, 304, 618, 47)],
	"marks_en": [Rect2(425, 79, 127, 42), Rect2(276, 122, 618, 186), Rect2(276, 304, 618, 47)],
	"badges": {1: Vector2(244, 129), 2: Vector2(244, 311)},
	"lines": ["「性能調整」のタブを開こう", "味方のHP・ATK・SPD・Max SPを変えられるよ", "「キャラクターステータスを標準値へ戻す」で元の値に戻せるよ"],
	"notes": ["STEP4の「全員を標準に戻す」で、全員の変更をまとめて元に戻せるよ"]}
const PAGE_STATUS_SKILL_PERF := {"section": "make", "title": "STEP4 ステータス編集③ スキルの性能", "image": "make_status_skill_perf",
	"marks": [Rect2(298, 129, 574, 166), Rect2(298, 291, 574, 82), Rect2(298, 369, 574, 47)],
	"badges": {0: Vector2(266, 136), 1: Vector2(266, 298), 2: Vector2(266, 376)},
	"lines": ["下へ進むとスキルごとの性能が並ぶよ。基礎ダメージなど今の値を確かめよう", "倍率・SP消費・効果時間など、スキルに合わせた項目を変えられるよ",
		"「このスキルを標準値へ戻す」で元の値に戻せるよ"],
	"notes": []}
const PAGE_STEP5 := {"section": "make", "title": "STEP5 最終確認", "image": "make_step5",
	"marks": [Rect2(52, 271, 336, 47), Rect2(52, 425, 336, 47), Rect2(492, 508, 432, 52)],
	"marks_en": [Rect2(52, 271, 336, 47), Rect2(52, 425, 336, 47), Rect2(468, 508, 467, 52)],
	"lines": ["テストバトル：自分で戦って強さを確かめよう", "クリアチェック：決めたパーティで勝てたら突破。突破したボスだけオンラインに公開できるよ", "「保存」で保存して「オンライン公開」でみんなに挑戦してもらおう"],
	"notes": ["挑戦する人に見せる情報（HP・弱点など）もここで決められるよ"]}
const PAGE_STEP5_SETTINGS := {"section": "make", "title": "STEP5 挑戦設定", "image": "make_step5_settings",
	"marks": [Rect2(440, 56, 784, 141), Rect2(440, 200, 784, 245), Rect2(52, 55, 336, 176)],
	# ② の丸は枠の右上（左上だと ① の「0 / 200 文字」にかかる）
	"badges": {1: Vector2(1196, 186)},
	"lines": ["作者メッセージ：挑戦する人に見せるメッセージを書こう（200文字まで）", "情報公開設定：HP・弱点・ボスの技などを、挑戦する前に見せるかを選べるよ",
		"「編集」でその STEP に戻って直せるよ"],
	"notes": []}
## 製品版だけ: HARDCORE の作り方（能力・攻略パーティ・最終確認は SIMPLE と同じなので、違う所だけ）
const PAGE_HARD_TURNS := {"section": "hard", "title": "HARDCORE ① ターンごとの行動", "image": "hard_turns",
	"marks": [Rect2(380, 47, 412, 275), Rect2(380, 340, 412, 47), Rect2(380, 429, 412, 47)],
	"lines": ["通常行動はターンごとに決めるよ。最後のターンの次は1ターン目に戻るよ", "「ターンを追加する」でターンを増やそう。カードを押すとそのターンの設定を開くよ", "ターンの始め・終わりに追加で行動させることもできるよ"],
	"notes": ["能力・攻略パーティ・最終確認は SIMPLE と同じだよ。HARDCORE には「勝利条件」の STEP が増えるよ"]}
const PAGE_HARD_TURN_SETTING := {"section": "hard", "title": "HARDCORE ② ターンの決め方", "image": "hard_turn_setting",
	"marks": [Rect2(380, 74, 320, 47), Rect2(380, 117, 412, 178), Rect2(380, 291, 412, 47)],
	"marks_en": [Rect2(380, 74, 466, 47), Rect2(380, 117, 466, 178), Rect2(380, 291, 466, 47)],
	"lines": ["決め方を選ぼう：確定（いつも同じ技）・使用率で抽選・条件で分岐", "条件で分岐：条件を満たした時の技とそれ以外の時の技を決めるよ", "条件はボスのHP・ターン数・生き残っている味方の数・特定の味方の状態から選べるよ"],
	"notes": []}
const PAGE_HARD_EXTRA := {"section": "hard", "title": "HARDCORE ③ ターンの始め・終わりの行動", "image": "hard_extra",
	"marks": [Rect2(380, 100, 187, 43), Rect2(380, 139, 366, 113), Rect2(672, 39, 120, 57)],
	"marks_en": [Rect2(380, 100, 202, 43), Rect2(380, 139, 396, 113), Rect2(679, 39, 113, 57)],
	"badges": {0: Vector2(346, 107), 1: Vector2(346, 146), 2: Vector2(798, 53)},
	"lines": ["発動ターン：何ターン目に使うかを決めよう","発動タイミング：ターン開始時かターン終了時に、そのターンの行動とは別に追加で使うよ",
		"「性能を編集」で技の名前・威力・属性・対象を変えられるよ"],
	"notes": ["STEP3の「ターン開始・終了時に追加する行動」の「＋ 追加する」から作るよ"]}
const PAGE_HARD_VICTORY := {"section": "hard", "title": "HARDCORE ④ 勝利条件", "image": "hard_victory",
	"marks": [Rect2(322, 79, 528, 56), Rect2(322, 173, 528, 56), Rect2(462, 288, 148, 43)],
	"marks_en": [Rect2(322, 79, 528, 56), Rect2(322, 173, 528, 56), Rect2(460, 309, 148, 43)],
	"lines": ["ボスを撃破する：ボスのHPを0にすれば勝ち", "指定ターンを生き残る：決めたターンの終わりまで味方が1人でも残れば勝ち", "生き残るターン数を決めよう（1〜99ターン）"],
	"notes": ["生き残る勝利条件ではボスのHPを0にしても戦闘は終わらないよ"]}
const PAGE_TRIAL := {"section": "trial", "title": "体験版でできること", "image": "online",
	"marks": [Rect2(16, 140, 412, 116), Rect2(577, 10, 298, 46)],
	"lines": ["一覧から挑戦するボスを選ぼう", "オンラインでは異なるボス15体に挑戦可能！ 同じボスには何度でも挑戦できるよ"],
	"notes": ["体験版では4種類の外見からボスを作れるよ。ボスの保存は5体・オンライン公開は2体まで", "製品版ではHARDCOREが開放！ 体験版のデータも同じPCの製品版に引き継げるよ"]}
const PAGE_ONLINE := {"section": "online", "title": "オンラインで挑戦しよう", "image": "online_full",
	"marks": [Rect2(32, 54, 420, 124), Rect2(706, 544, 328, 60)],
	"lines": ["一覧から挑戦するボスを選ぼう", "「挑戦する」で戦闘開始！ 作者が決めたパーティで戦うよ"],
	"notes": ["ホームの「挑戦」から人気・高難度・新着・未挑戦の一覧も選べるよ"]}

## 体験版のページ（ボスの作り方は SIMPLE だけ）と、製品版のページ（SIMPLE と HARDCORE）。
const DEMO_PAGES := [PAGE_BATTLE, PAGE_MAKE_MODE_DEMO, PAGE_STEP1, PAGE_STEP2,
	PAGE_STEP3, PAGE_ACTION_NEW, PAGE_SCRIPTED, PAGE_AWAKENING, PAGE_AWAKENING_CONDITION,
	PAGE_STEP4, PAGE_STATUS_SKILLS, PAGE_STATUS_STATS, PAGE_STATUS_SKILL_PERF, PAGE_STEP5, PAGE_STEP5_SETTINGS, PAGE_TRIAL]
const PRODUCT_PAGES := [PAGE_BATTLE, PAGE_MAKE_MODE, PAGE_STEP1, PAGE_STEP2,
	PAGE_STEP3, PAGE_ACTION_NEW, PAGE_SCRIPTED, PAGE_AWAKENING, PAGE_AWAKENING_CONDITION,
	PAGE_STEP4, PAGE_STATUS_SKILLS, PAGE_STATUS_STATS, PAGE_STATUS_SKILL_PERF, PAGE_STEP5, PAGE_STEP5_SETTINGS,
	PAGE_HARD_TURNS, PAGE_HARD_TURN_SETTING, PAGE_HARD_EXTRA, PAGE_HARD_VICTORY, PAGE_ONLINE]
## 部（下の部のボタン。押すとその部の最初のページへ）: [id, 名前]
const DEMO_SECTIONS := [["play", "遊び方"], ["make", "ボスの作り方"], ["trial", "体験版でできること"]]
const PRODUCT_SECTIONS := [["play", "遊び方"], ["make", "SIMPLE の作り方"], ["hard", "HARDCORE の作り方"], ["online", "オンライン"]]
## 説明の行の字の大きさと、番号の丸の大きさ（説明の高さを見積もって、入らない時は画像を小さくする）
const LINE_FONT := 17
const NOTE_FONT := 13
const LINE_BADGE := 24.0
const BODY_GAP := 3.0

## 今の版（体験版／製品版）のページ。
static func pages() -> Array:
	return DEMO_PAGES if RBMEdition.is_demo() else PRODUCT_PAGES

static func sections() -> Array:
	return DEMO_SECTIONS if RBMEdition.is_demo() else PRODUCT_SECTIONS

var _page := 0
var _panel: Panel
var _title: Label
var _image: TextureRect
var _marks: Control
var _body: VBoxContainer
var _page_label: Label
var _prev: Button
var _next: Button
var _caption: Label
var _close: Button
## 下の部のボタン（id → Button）と、作った時の部（[id, 名前]。版は起動中に変わらないが、テストで版を切り替えても崩れないように持っておく）
var _section_buttons := {}
var _sections: Array = []

## 見出しの上の小さな文字（体験版は「体験版ガイド」、製品版は「ガイド」）。
static func caption_text() -> String:
	return TranslationServer.translate("体験版ガイド") if RBMEdition.is_demo() else TranslationServer.translate("ガイド")

static func seen_path() -> String:
	return RBMEdition.data_root() + "/" + SEEN_FILE

static func was_seen() -> bool:
	return FileAccess.file_exists(seen_path())

static func mark_seen() -> void:
	DirAccess.make_dir_recursive_absolute(RBMEdition.data_root())
	RBMLocalStageRepository._atomic_write(seen_path(), JSON.stringify({"seen": true}))

## そのページの画像（今の言語のもの。無ければ日本語のもの）。
static func image_path(page: int, locale: String) -> String:
	var base := IMAGE_DIR + str(pages()[page]["image"])
	var lang := "en" if locale.begins_with("en") else "ja"
	if ResourceLoader.exists(base + "_" + lang + ".png"):
		return base + "_" + lang + ".png"
	return base + "_ja.png"

func _ready() -> void:
	name = "DemoGuide"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_panel = Panel.new()
	_panel.name = "DemoGuidePanel"
	_panel.size = PANEL_SIZE
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.position = -PANEL_SIZE / 2.0
	_panel.add_theme_stylebox_override("panel", S.box(Color(S.PANEL, 0.98), S.ACCENT_SOFT))
	add_child(_panel)
	_caption = S.label(_panel, caption_text(), Rect2(24, 12, 300, 20), 13, S.MUTED, "DemoGuideCaption")
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_title = Menu.shadow(S.label(_panel, "", Rect2(24, 26, PANEL_SIZE.x - 200, 30), 24, S.TEXT, "DemoGuideTitle"))
	_page_label = S.label(_panel, "", Rect2(PANEL_SIZE.x - 140, 18, 116, 30), 16, S.MUTED, "DemoGuidePage")
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_image = TextureRect.new()
	_image.name = "DemoGuideImage"
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_SCALE
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_image)
	_marks = Control.new()
	_marks.name = "DemoGuideMarks"
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_marks)
	_body = VBoxContainer.new()
	_body.name = "DemoGuideBody"
	_body.add_theme_constant_override("separation", 3)
	_panel.add_child(_body)
	_prev = _button(_panel, tr("前へ"), Rect2(PANEL_SIZE.x - 420, BUTTON_ROW_Y, 120, 44), "DemoGuidePrevButton", func(): _show_page(_page - 1))
	_next = _button(_panel, tr("次へ"), Rect2(PANEL_SIZE.x - 290, BUTTON_ROW_Y, 120, 44), "DemoGuideNextButton", func(): _show_page(_page + 1))
	_close = _button(_panel, tr("閉じる"), Rect2(PANEL_SIZE.x - 160, BUTTON_ROW_Y, 136, 44), "DemoGuideCloseButton", close_guide, true)
	_close.focus_mode = Control.FOCUS_ALL
	# 部のボタン（左下。押すとその部の最初のページへ。今の部は水色の枠）
	_sections = sections()
	for s in _sections:
		var id := str(s[0])
		var b := _button(_panel, tr(str(s[1])), Rect2(24, BUTTON_ROW_Y, 120, 44), "DemoGuideSection_%s" % id, func(): _show_page(first_page_of(id)))
		b.add_theme_font_size_override("font_size", 15)
		_section_buttons[id] = b
	_layout_section_buttons()
	_show_page(0)

## その部の最初のページの番号。
static func first_page_of(section_id: String) -> int:
	var list := pages()
	for i in range(list.size()):
		if str(list[i].get("section", "")) == section_id:
			return i
	return 0

## そのページ（image の名前で指す）が今の版のページの何番目か。無ければ -1。
static func page_index_of(image_key: String) -> int:
	var list := pages()
	for i in range(list.size()):
		if str(list[i]["image"]) == image_key:
			return i
	return -1

## 部のボタンを左から並べる（文字の幅に合わせる。言語を切り替えた時も並べ直す）。
func _layout_section_buttons() -> void:
	var x := 24.0
	for s in _sections:
		var b: Button = _section_buttons[str(s[0])]
		b.size = Vector2(maxf(96.0, b.get_combined_minimum_size().x), 44)
		b.position = Vector2(x, BUTTON_ROW_Y)
		x += b.size.x + 8.0

## ホームの言語の切り替えの後に RBMGameRoot が呼ぶ。作った時の言語のまま残る固定の文字（見出し・前へ・次へ・閉じる）を
## 今の言語で付け直し、開いているページ（画像・番号の枠・説明）も今の言語で出し直す（2026-11-05）。
func refresh_locale() -> void:
	if not is_instance_valid(_panel):
		return
	_caption.text = caption_text()
	_prev.text = tr("前へ")
	_next.text = tr("次へ")
	_close.text = tr("閉じる")
	for s in _sections:
		(_section_buttons[str(s[0])] as Button).text = tr(str(s[1]))
	_layout_section_buttons()
	_show_page(_page)

func _button(parent: Control, text: String, rect: Rect2, node_name: String, on_pressed: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_size_override("font_size", 16)
	S.button_style(b, primary)
	b.pressed.connect(on_pressed)
	parent.add_child(b)
	return b

func open_guide() -> void:
	_show_page(0)
	visible = true
	_next.grab_focus()

## ボス作成の各画面の「ガイド」（2026-12-09）: その画面のページを開く（前へ・次へで他のページも見られる）。
## 今の版に無いページなら、ボスの作り方の部の最初のページ。
func open_guide_at(image_key: String) -> void:
	var index := page_index_of(image_key)
	_show_page(index if index >= 0 else first_page_of("make"))
	visible = true
	_next.grab_focus()

func close_guide() -> void:
	visible = false
	mark_seen()
	closed.emit()

func current_page() -> int:
	return _page

## 画像を出している矩形（パネルの中）。番号の枠の位置を確かめるテスト・撮影にも使う。
func image_rect() -> Rect2:
	return Rect2(_image.position, _image.size)

func _show_page(index: int) -> void:
	var list := pages()
	_page = clampi(index, 0, list.size() - 1)
	var page: Dictionary = list[_page]
	_title.text = tr(str(page["title"]))
	_page_label.text = "%d / %d" % [_page + 1, list.size()]
	_prev.disabled = _page == 0
	_next.disabled = _page == list.size() - 1
	# 今の部のボタンを水色の枠にする。
	for id in _section_buttons:
		S.button_style(_section_buttons[id] as Button, str(id) == str(page.get("section", "")))
	# 説明の高さを見積もり、画像はその上に入る大きさまで（縦横比を保って IMAGE_BOX に収め、左右は真ん中・上に寄せる）。
	var body_h := body_height(page)
	var max_h := minf(IMAGE_BOX.size.y, BUTTON_ROW_Y - 6.0 - body_h - 10.0 - IMAGE_BOX.position.y)
	var texture: Texture2D = load(image_path(_page, TranslationServer.get_locale()))
	_image.texture = texture
	var source := Vector2(texture.get_width(), texture.get_height()) if texture != null else IMAGE_BOX.size
	var scale := minf(IMAGE_BOX.size.x / source.x, max_h / source.y)
	var shown := (source * scale).round()
	_image.position = Vector2(IMAGE_BOX.position.x + roundf((IMAGE_BOX.size.x - shown.x) / 2.0), IMAGE_BOX.position.y)
	_image.size = shown
	# 番号の枠（画像の画素の座標 → パネルの中）。丸は枠の左上の角に重ね、画像の外へは出さない。
	for child in _marks.get_children():
		_marks.remove_child(child)
		child.queue_free()
	var english := TranslationServer.get_locale().begins_with("en") and _image.texture != null and _image.texture.resource_path.ends_with("_en.png")
	var marks: Array = page.get("marks_en", page["marks"]) if english else page["marks"]
	var badges: Dictionary = page.get("badges_en", page.get("badges", {})) if english else page.get("badges", {})
	for i in range(marks.size()):
		var r: Rect2 = marks[i]
		var at := Rect2(_image.position + r.position * scale, r.size * scale)
		var frame := Panel.new()
		frame.name = "DemoGuideMark%d" % (i + 1)
		frame.position = at.position.round()
		frame.size = at.size.round()
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.draw_center = false
		style.border_color = MARK_COLOR
		style.set_border_width_all(3)
		style.set_corner_radius_all(4)
		frame.add_theme_stylebox_override("panel", style)
		_marks.add_child(frame)
		var badge_pos := at.position - Vector2(14, 14)
		if badges.has(i):
			badge_pos = _image.position + (badges[i] as Vector2) * scale
		badge_pos = badge_pos.clamp(_image.position, _image.position + _image.size - Vector2(30, 30))
		_marks.add_child(_badge(i + 1, badge_pos, "DemoGuideMarkBadge%d" % (i + 1)))
	# 説明: 画像のすぐ下から。番号の丸＋1行（長い時は折り返す）、その後に小さな補足。
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_body.position = Vector2(40, _image.position.y + shown.y + 10)
	_body.size = Vector2(PANEL_SIZE.x - 80, BUTTON_ROW_Y - _body.position.y - 6)
	var lines: Array = page["lines"]
	for i in range(lines.size()):
		var row := HBoxContainer.new()
		row.name = "DemoGuideLine%d" % (i + 1)
		row.add_theme_constant_override("separation", 10)
		_body.add_child(row)
		var badge := _badge(i + 1, Vector2.ZERO, "DemoGuideLineBadge%d" % (i + 1))
		badge.custom_minimum_size = Vector2(LINE_BADGE, LINE_BADGE)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(badge)
		var text := Label.new()
		text.text = tr(str(lines[i]))
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_font_size_override("font_size", LINE_FONT)
		text.add_theme_color_override("font_color", S.TEXT)
		row.add_child(text)
	for note in page["notes"]:
		var n := Label.new()
		n.name = "DemoGuideNote"
		n.text = tr(str(note))
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.add_theme_font_size_override("font_size", NOTE_FONT)
		n.add_theme_color_override("font_color", S.MUTED)
		_body.add_child(n)

## 説明（番号の行と補足）の高さの見積もり（今の言語の文で、折り返しも数える）。画像の大きさを決めるのに使う。
func body_height(page: Dictionary) -> float:
	var font := get_theme_font("font", "Label")
	var spacing := float(get_theme_constant("line_spacing", "Label"))
	var total := 0.0
	var count := 0
	var line_width := PANEL_SIZE.x - 80.0 - LINE_BADGE - 10.0
	for line in page["lines"]:
		total += maxf(LINE_BADGE, _text_height(font, tr(str(line)), line_width, LINE_FONT, spacing))
		count += 1
	for note in page["notes"]:
		total += _text_height(font, tr(str(note)), PANEL_SIZE.x - 80.0, NOTE_FONT, spacing)
		count += 1
	return total + BODY_GAP * maxf(0.0, count - 1)

static func _text_height(font: Font, text: String, width: float, font_size: int, spacing: float) -> float:
	var one := font.get_height(font_size)
	var size := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, -1,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
	var rows := maxi(1, roundi(size.y / one))
	return rows * one + (rows - 1) * spacing

## 番号の丸（黄色の丸に暗い数字）。
func _badge(number: int, at: Vector2, node_name: String) -> Panel:
	var badge := Panel.new()
	badge.name = node_name
	badge.position = at.round()
	badge.size = Vector2(28, 28)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = MARK_COLOR
	style.set_corner_radius_all(14)
	style.border_color = MARK_TEXT
	style.set_border_width_all(2)
	badge.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = str(number)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", MARK_TEXT)
	label.add_theme_font_override("font", S.number_font())
	badge.add_child(label)
	return badge

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_guide()
