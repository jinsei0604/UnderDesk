class_name RBMGuidePages
extends RefCounted

## ガイドの本（RBMDemoGuide）の中身（2026-12-22、「パソコンとカセットの世界」試作 19）。1ページ＝見開き（左と右）。
## image: ページの名前（ボス作成の各画面の「ガイド」が、この名前でページを開く。page_index_of()）。
## 段の中身は上から順に並べる: {"h": 見出し, "c": 色}・{"t": 文}・{"p": [絵の名前]}（assets_bossmaker/ui/guide_book/<名前>_<ja|en>.png、
## 本物のゲームの画面を同じ大きさで切り抜いた物）・{"d": その場で描く絵}（RBMDemoGuide.Drawing）。
## 文は日本語をキーに localization/ui_strings.csv で訳す（本の中だけ訳が違う言葉は context「guide」。RBMGuideBook.say）。
## 2026-12-30: 最初のページは、押すとそのページへ飛ぶ「もくじ」。挑戦の部に、戦闘画面の見方・スキルとSP・仲間の覚醒・HAMALからの挑戦状を足した。

## もくじの行: [言葉, 開くページ（image の名前）]。3つ目に "R" があれば、右の頁の番号を出す。1つの話は1つの行（頁をまたぐ書き方はしない）。
const INDEX_PLAY := [["カセットの選び方", "online"], ["戦闘画面の見方", "battle_screen"], ["戦い方", "battle"], ["勝ち負けと弱点", "battle", "R"], ["スキルとSP", "battle_sp"], ["仲間の覚醒", "battle_awaken"]]
const INDEX_MAKE := [["外見と名前", "make_step1"], ["能力", "make_step2"], ["行動", "make_step3"], ["指定行動", "make_scripted"], ["覚醒", "make_awakened_actions"], ["攻略パーティ", "make_step4"], ["ステータス編集", "make_status_skills"], ["テストと公開", "make_step5"], ["せつめいしょ", "make_step5_settings"]]
const INDEX := {"section": "index", "title": "もくじ", "image": "index", "left": [], "right": [], "plate_at": Vector2(188, 260),
	"index_left": [{"head": "挑戦", "tab": "play", "icon": "icon_tv", "rows": INDEX_PLAY + [["HAMALからの挑戦状", "author"]]}],
	"index_right": [
		{"head": "ボス作成", "tab": "make", "icon": "icon_cart", "rows": [["モードの違い", "make_mode"]] + INDEX_MAKE},
		{"head": "HARDCORE", "tab": "hard", "two": true, "rows": [["毎ターンの行動", "hard_turns"], ["ターンの決め方", "hard_turn_setting"], ["追加の行動", "hard_extra"], ["勝利条件", "hard_victory"]]}]}
const INDEX_DEMO := {"section": "index", "title": "もくじ", "image": "index", "left": [], "right": [], "plate_at": Vector2(452, 264),
	"index_left": [
		{"head": "挑戦", "tab": "play", "icon": "icon_tv", "rows": INDEX_PLAY},
		{"head": "体験版", "tab": "trial", "rows": [["体験版でできること", "trial"]]}],
	"index_right": [{"head": "ボス作成", "tab": "make", "icon": "icon_cart", "rows": [["作る順番", "make_mode_demo"]] + INDEX_MAKE}]}

const PICK := {"section": "play", "title": "カセットの選び方", "image": "online",
	"left": [
		{"h": "棚から選ぶ", "c": "blue"},
		{"t": "世界中の人が作ったボス戦が並んでいます。"},
		{"p": ["shelf_a"]}],
	"right": [
		{"h": "はこのうら", "c": "blue"},
		{"t": "作者のメッセージや使う仲間が書いてあります。"},
		{"p": ["box"]},
		{"t": "「このカセットで挑戦する」でテレビに入れて戦います。"},
		{"d": "play"}]}
const SCREEN := {"section": "play", "title": "戦闘画面の見方", "image": "battle_screen",
	"left": [
		{"h": "上はボス", "c": "red"},
		{"t": "ボスのHPです。0にすると勝ちです。"},
		{"p": ["battle_c"]},
		{"h": "行動の順番", "c": "red"},
		{"t": "左から順に動きます。"},
		{"p": ["hud_order"]}],
	"right": [
		{"h": "下は仲間", "c": "blue"},
		{"t": "赤いバーがHPで青いバーがSPです。"},
		{"p": ["hud_party"]},
		{"h": "速さとログ", "c": "ink"},
		{"t": "速さは2倍にできます。ログで前の行動を見返せます。"},
		{"p": ["hud_menu"]}]}
const SP := {"section": "play", "title": "スキルとSP", "image": "battle_sp",
	"left": [
		{"h": "スキル", "c": "blue"},
		{"t": "強い技ほどSPをたくさん使います。右の数字が使うSPです。"},
		{"p": ["skill_list"]}],
	"right": [
		{"h": "SPをためる", "c": "blue"},
		{"t": "通常攻撃をするとSPが10もどります。"},
		{"p": ["cmd_attack"]},
		{"h": "防御", "c": "green"},
		{"t": "受けるダメージが半分になります。大技が来そうな時に使います。"},
		{"p": ["cmd_defend"]}]}
const ALLY := {"section": "play", "title": "仲間の覚醒", "image": "battle_awaken",
	"left": [
		{"h": "覚醒する", "c": "purple"},
		{"t": "スキルの一番下にあります。すべての能力が上がります。"},
		{"p": ["skill_awaken"]}],
	"right": [
		{"h": "続く長さ", "c": "purple"},
		{"t": "札の数字が残りのターンです。0になると元に戻ります。"},
		{"p": ["card_awaken"]},
		{"t": "SPをたくさん使うので使い時が大事です。"}]}
const LETTERS := {"section": "play", "title": "HAMALからの挑戦状", "image": "author",
	"left": [
		{"h": "15体のボス", "c": "red"},
		{"t": "作者のHAMALが作った手ごわいボスと戦えます。"},
		{"p": ["author_a"]},
		{"t": "表をすべて倒すと裏の挑戦状に挑めます。"}],
	"right": [
		{"h": "称号", "c": "purple"},
		{"t": "倒すと称号がもらえます。アカウントで付けかえられます。"},
		{"p": ["author_b"]},
		{"t": "ネットにつながっていなくても遊べます。"}]}

const BATTLE := {"section": "play", "title": "戦闘の遊び方", "image": "battle",
	"left": [
		{"h": "自分の番", "c": "blue"},
		{"t": "味方の番になったら通常攻撃・スキル・防御から1つ選びます。"},
		{"p": ["battle_a"]},
		{"t": "スキルを使うとSPが減ります。"}],
	"right": [
		{"h": "勝ちと負け", "c": "red"},
		{"t": "ボスのHPを0にすると勝ちです。味方が全員倒れると負けです。"},
		{"p": ["battle_c"]},
		{"h": "弱点", "c": "purple"},
		{"t": "弱点の属性で攻撃するとダメージが増えます。"},
		{"d": "seals"}]}
const MAKE_MODE_DEMO := {"section": "make", "title": "カセットを選ぶ", "image": "make_mode_demo",
	"left": [
		{"h": "SIMPLE", "c": "blue"},
		{"t": "使用率と指定ターンを決めるだけで手軽に作れます。"},
		{"p": ["mode_a"]}],
	"right": [
		{"h": "STEP の順に作ります", "c": "green"},
		{"t": "画面の下の「次へ」で次の STEP へ進みます。上の番号を押すと前の STEP に戻れます。"},
		{"p": ["tabs"]},
		{"t": "全部できたらカセットの完成です。"}]}
const MAKE_MODE := {"section": "make", "title": "カセットを選ぶ", "image": "make_mode",
	"left": [
		{"h": "SIMPLE", "c": "blue"},
		{"t": "使用率と指定ターンを決めるだけで手軽に作れます。はじめての人向けです。"},
		{"p": ["mode_a"]}],
	"right": [
		{"h": "HARDCORE", "c": "red"},
		{"t": "ターンごとの行動や条件や勝利条件まで作り込めます。"},
		{"p": ["mode_b"]},
		{"t": "作り始めた後はモードを変えられません。"}]}
const MAKE_STEP1 := {"section": "make", "title": "STEP1 外見と基本情報", "image": "make_step1",
	"left": [
		{"h": "ボスの名前", "c": "red"},
		{"t": "「編集」で名前を決めます。名前はカセットのラベルに印刷されます。"},
		{"p": ["step1_a"]}],
	"right": [
		{"h": "ボスの外見", "c": "red"},
		{"t": "シールを選ぶとカセットに貼られます。星のついたボスは覚醒できます。"},
		{"p": ["step1_b"]},
		{"t": "技の動きも見られます。"},
		{"p": ["step1_c"]}]}
## 体験版: 選べる外見は4体なので、シートの絵も体験版の画面の物
const MAKE_STEP1_DEMO := {"section": "make", "title": "STEP1 外見と基本情報", "image": "make_step1",
	"left": [
		{"h": "ボスの名前", "c": "red"},
		{"t": "「編集」で名前を決めます。名前はカセットのラベルに印刷されます。"},
		{"p": ["step1_a"]}],
	"right": [
		{"h": "ボスの外見", "c": "red"},
		{"t": "シールを選ぶとカセットに貼られます。星のついたボスは覚醒できます。"},
		{"p": ["step1_b_demo"]},
		{"t": "技の動きも見られます。"},
		{"p": ["step1_c"]}]}
const MAKE_STEP2 := {"section": "make", "title": "STEP2 能力", "image": "make_step2",
	"left": [
		{"h": "強さ", "c": "ink"},
		{"t": "HP・ATK（攻撃力）・SPD（素早さ）を決めます。つまみでも数字でも決められます。"},
		{"p": ["step2_a", "step2_a2"]}],
	"right": [
		{"h": "弱点と耐性", "c": "ink"},
		{"t": "弱点の属性は受けるダメージが増えます。耐性の属性は減ります。"},
		{"p": ["step2_b"]},
		{"t": "シールを押すと貼られます。もう一度押すとはがせます。"}]}
const MAKE_STEP3 := {"section": "make", "title": "行動の決めかた", "image": "make_step3",
	"left": [
		{"t": "毎ターン、ボスは「通常行動」から1つ選んで使います。"},
		{"d": "actions"},
		{"t": "数字は「使用率」です。大きいほどよく使います。合計が100%になるように決めます。"}],
	"right": [
		{"h": "指定行動", "c": "red"},
		{"t": "「3ターン目は必ずこの技」と決められます。"},
		{"d": "turns"},
		{"h": "覚醒", "c": "purple"},
		{"t": "覚醒は条件を設定してその条件を満たすと姿と強さを変えることができます。"},
		{"d": "change"}]}
const MAKE_ACTION_NEW := {"section": "make", "title": "行動の作り方", "image": "make_action_new",
	"left": [
		{"h": "技の中身", "c": "green"},
		{"t": "種類（攻撃・自己強化・自己回復）を選びます。攻撃なら対象と属性も決めます。"},
		{"p": ["new_a"]}],
	"right": [
		{"h": "威力", "c": "red"},
		{"t": "ATK倍率で決まります。右の基準ダメージが目安です。"},
		{"p": ["new_b"]},
		{"h": "使用率", "c": "green"},
		{"t": "その行動を使う割合です。0%の行動は使われません。"},
		{"p": ["new_c"]}]}
const MAKE_SCRIPTED := {"section": "make", "title": "指定行動", "image": "make_scripted",
	"left": [
		{"h": "使うターン", "c": "red"},
		{"t": "何ターン目に使うかを決めます。そのターンに1回だけ使います。"},
		{"p": ["scripted_a"]},
		{"t": "12ターン目からは数字の欄に入れます。"}],
	"right": [
		{"h": "使い方", "c": "red"},
		{"t": "3つの中から選びます。"},
		{"p": ["scripted_b"]},
		{"t": "「追加で使う」は通常行動とは別にもう1回動きます。"}]}
const MAKE_AWAKENED_ACTIONS := {"section": "make", "title": "覚醒後の行動", "image": "make_awakened_actions",
	"left": [
		{"h": "裏返す", "c": "purple"},
		{"t": "覚醒の条件と覚醒した後の行動は裏で決めます。下の札を押すと裏返ります。"},
		{"p": ["flip_a"]},
		{"t": "もう一度押すと表に戻ります。"},
		{"d": "change"}],
	"right": [
		{"h": "行動を入れる", "c": "purple"},
		{"p": ["flip_b"]},
		{"t": "コピーすると表と同じ行動から直していけます。"},
		{"t": "空のままなら覚醒しても表の行動を使います。"},
		{"h": "ターンの数え方", "c": "red"},
		{"t": "裏のターンは覚醒してから数えます。"},
		{"p": ["flip_c"]}]}
const MAKE_AWAKENING := {"section": "make", "title": "覚醒した時の効果", "image": "make_awakening",
	"left": [
		{"h": "自己強化", "c": "purple"},
		{"t": "覚醒した時にATKを上げます。倍率と続くターンを決めます。"},
		{"p": ["awake_a"]},
		{"t": "覚醒できるのは星のついた外見だけです。"},
		{"p": ["awake_c"]}],
	"right": [
		{"h": "HP回復", "c": "purple"},
		{"t": "覚醒した時にHPを回復します。最大HPの割合か決まった量で決めます。"},
		{"p": ["awake_b"]},
		{"t": "どちらもつけずに姿だけ変えることもできます。"}]}
const MAKE_AWAKENING_CONDITION := {"section": "make", "title": "覚醒する条件", "image": "make_awakening_condition",
	"left": [
		{"h": "条件を決める", "c": "purple"},
		{"t": "ボスHP・ターン・生存人数・仲間の状態から選んで数字を決めます。"},
		{"p": ["cond_a"]},
		{"t": "この例はボスのHPが半分になると覚醒します。"}],
	"right": [
		{"h": "条件を足す", "c": "purple"},
		{"t": "「＋ 条件を足す」で増やせます。2つ以上の時は「すべて満たす」か「いずれかを満たす」を選びます。"},
		{"p": ["cond_b"]}]}
const MAKE_STEP4 := {"section": "make", "title": "STEP4 攻略パーティ", "image": "make_step4",
	"left": [
		{"h": "仲間を選ぶ", "c": "blue"},
		{"t": "挑戦する人はここで決めた仲間で戦います。4人まで選べます。"},
		{"p": ["party_a"]}],
	"right": [
		{"h": "控え", "c": "blue"},
		{"t": "「入れる」で仲間に加わります。「編成から外す」で控えに戻ります。"},
		{"p": ["party_b"]},
		{"h": "並びかえ", "c": "blue"},
		{"t": "仲間を押してから別の場所を押すと入れ替わります。"}]}
const MAKE_STATUS_SKILLS := {"section": "make", "title": "ステータス編集：使える技", "image": "make_status_skills",
	"left": [
		{"h": "使える技", "c": "blue"},
		{"t": "チェックを外した技は挑戦する人が使えなくなります。"},
		{"p": ["skills_a"]}],
	"right": [
		{"h": "開き方", "c": "ink"},
		{"t": "仲間を選んで「ステータス編集」を押します。"},
		{"p": ["status_open"]},
		{"h": "まとめて切り替え", "c": "blue"},
		{"p": ["skills_b"]},
		{"t": "最後に「決定」を押します。「やめる」で元に戻ります。"},
		{"p": ["decide"]}]}
const MAKE_STATUS_STATS := {"section": "make", "title": "ステータス編集：能力", "image": "make_status_stats",
	"left": [
		{"h": "能力", "c": "blue"},
		{"t": "仲間のHP・ATK・SPD・最大SPを変えられます。"},
		{"p": ["stats_a"]},
		{"t": "強いボスには強い仲間が向いています。弱くして難しくするのも自由です。"}],
	"right": [
		{"h": "全員まとめて", "c": "blue"},
		{"t": "左上の「全員」を選ぶと全員を同じ数値にできます。"},
		{"p": ["stats_d"]},
		{"h": "元に戻す", "c": "blue"},
		{"t": "「標準値へ戻す」でその仲間を元に戻します。"},
		{"p": ["stats_b"]},
		{"t": "「全員を標準に戻す」で全員をまとめて元に戻します。"},
		{"p": ["stats_c"]}]}
const MAKE_STATUS_SKILL_PERF := {"section": "make", "title": "ステータス編集：技の強さ", "image": "make_status_skill_perf",
	"left": [
		{"h": "技の強さ", "c": "blue"},
		{"t": "技ごとに倍率・続くターン・消費SPを変えられます。"},
		{"p": ["perf_a"]}],
	"right": [
		{"h": "1つだけ戻す", "c": "blue"},
		{"t": "変えた技には「戻す」が出ます。押すとその技だけ元に戻ります。"},
		{"p": ["perf_b"]}]}
const MAKE_STEP5 := {"section": "make", "title": "最終確認", "image": "make_step5",
	"left": [
		{"h": "ためす", "c": "purple"},
		{"t": "テストバトルは何度でも試せます。"},
		{"p": ["step5_a"]},
		{"t": "クリアチェックで作者が勝つと公開できるようになります。"},
		{"p": ["step5_b"]}],
	"right": [
		{"h": "保存と公開", "c": "purple"},
		{"t": "「保存する」でカセットを保存します。「オンラインに公開する」で世界中の人が遊べるようになります。"},
		{"p": ["step5_c"]},
		{"t": "保存だけして後から公開することもできます。"}]}
const MAKE_STEP5_SETTINGS := {"section": "make", "title": "せつめいしょ", "image": "make_step5_settings",
	"left": [
		{"h": "作者メッセージ", "c": "blue"},
		{"t": "挑戦する人へのメッセージを200文字まで書けます。"},
		{"p": ["set_a"]}],
	"right": [
		{"h": "公開する情報", "c": "blue"},
		{"t": "HPや弱点や技を挑戦する前に見せるか選べます。"},
		{"p": ["set_b"]},
		{"t": "チェックを外した情報は挑戦する人には見えません。"}]}
const HARD_TURNS := {"section": "hard", "title": "HARDCORE：ターンごとの行動", "image": "hard_turns",
	"left": [
		{"h": "1ターンずつ決める", "c": "red"},
		{"t": "最後のターンの次は1ターン目に戻ります。"},
		{"p": ["turns_a"]}],
	"right": [
		{"h": "ターンを足す", "c": "red"},
		{"p": ["turns_b"]},
		{"t": "えんぴつのボタンでそのターンの設定を開きます。"},
		{"p": ["turns_d"]},
		{"h": "始めと終わり", "c": "red"},
		{"t": "ターンの始めや終わりに足す行動も作れます。"},
		{"p": ["turns_c"]}]}
const HARD_TURN_SETTING := {"section": "hard", "title": "HARDCORE：ターンの決め方", "image": "hard_turn_setting",
	"left": [
		{"h": "決め方は3つ", "c": "red"},
		{"p": ["mode_seg"]},
		{"t": "「確定」は毎回同じ技を使います。「使用率で抽選」は割合で1つ選びます。"},
		{"p": ["cand"]}],
	"right": [
		{"h": "条件で分岐", "c": "red"},
		{"t": "条件に合う技を使います。上の条件から順に見て、どれも合わない時は「それ以外」の技を使います。"},
		{"p": ["branch"]}]}
const HARD_EXTRA := {"section": "hard", "title": "HARDCORE：追加の行動", "image": "hard_extra",
	"left": [
		{"h": "発動ターン", "c": "red"},
		{"t": "何ターン目に使うかを決めます。"},
		{"p": ["extra_a"]},
		{"t": "そのターンの行動とは別にもう1回動きます。"}],
	"right": [
		{"h": "発動タイミング", "c": "red"},
		{"t": "ターンの始めか終わりを選びます。"},
		{"p": ["extra_b"]},
		{"p": ["extra_c"]}]}
const HARD_VICTORY := {"section": "hard", "title": "HARDCORE：勝利条件", "image": "hard_victory",
	"left": [
		{"h": "ボスを撃破する", "c": "red"},
		{"t": "ボスのHPを0にすると勝ちです。"},
		{"p": ["win_a"]}],
	"right": [
		{"h": "指定ターンを生き残る", "c": "purple"},
		{"t": "決めたターンの終わりまで味方が1人でも残れば勝ちです。ボスのHPを0にしても戦いは続きます。"},
		{"p": ["win_b"]},
		{"p": ["win_c"]}]}
const ONLINE_DEMO := {"section": "trial", "title": "体験版でできること", "image": "trial",
	"left": [
		{"h": "みんなのカセットで遊ぶ", "c": "blue"},
		{"t": "世界中の人が作ったボス戦が並んでいます。"},
		{"p": ["shelf_demo"]}],
	"right": [
		{"h": "遊べる数", "c": "red"},
		{"t": "オンラインでは異なるボス15体に挑戦できます。同じボスには何度でも挑戦できます。"},
		{"h": "作れる数", "c": "green"},
		{"t": "外見は4種類です。保存は5体、公開は2体までです。"},
		{"h": "製品版では", "c": "purple"},
		{"t": "HARDCOREでも作れます。体験版のデータは同じPCの製品版に引き継げます。"}]}

## 部（本の上の見出しの札。押すとその部の最初のページへ）: [id, 名前]
const DEMO_SECTIONS := [["index", "もくじ"], ["play", "挑戦"], ["make", "ボス作成"], ["trial", "体験版"]]
const PRODUCT_SECTIONS := [["index", "もくじ"], ["play", "挑戦"], ["make", "ボス作成"], ["hard", "HARDCORE"]]

## 体験版のページ（ボスの作り方は SIMPLE だけ。最後に体験版の説明）と、製品版のページ（SIMPLE と HARDCORE。体験版の説明は無い）。
const MAKE_REST := [MAKE_STEP2, MAKE_STEP3, MAKE_ACTION_NEW, MAKE_SCRIPTED, MAKE_AWAKENED_ACTIONS, MAKE_AWAKENING, MAKE_AWAKENING_CONDITION, MAKE_STEP4, MAKE_STATUS_SKILLS, MAKE_STATUS_STATS, MAKE_STATUS_SKILL_PERF, MAKE_STEP5, MAKE_STEP5_SETTINGS]
const MAKE := [MAKE_STEP1] + MAKE_REST
const DEMO := [INDEX_DEMO, PICK, SCREEN, BATTLE, SP, ALLY, MAKE_MODE_DEMO, MAKE_STEP1_DEMO] + MAKE_REST + [ONLINE_DEMO]
const PRODUCT := [INDEX, PICK, SCREEN, BATTLE, SP, ALLY, LETTERS, MAKE_MODE] + MAKE + [HARD_TURNS, HARD_TURN_SETTING, HARD_EXTRA, HARD_VICTORY]
