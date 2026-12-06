extends RefCounted
## 戦闘背景の小さな動き（2026-12-05 ユーザーが動画で採用。試作 prototypes/bg_anim_2026-12-05、第2版）の台本。表示専用。
## 座標は背景の絵のドット（640×360）。ボスの専用背景（backgrounds/<boss_id>/background.png）にだけ使う。
##
## - shader: rbm_battle_background_anim.gdshader の値（流れの帯など）。
## - clouds: 雲の層を横へ流す速さ（ドット/秒）。雲を抜いた空 anim/sky.png と雲だけの層 anim/cloud.png を使う。
## - rigid: 振り子だけを切り出した絵（anim/rig.png）を支点 pivot のまわりに ±degrees 度、周期 period 秒で振る。後ろは anim/rigbase.png。
## - groups: 光の組（anim/light.png の R が組の番号×16、G が効き）の明るさの動き。
##   flicker = 炎の揺らぎ、breathe = ゆっくり強まり弱まる、blink = 点滅、twinkle = ドットごとにまたたく、sweep = 帯が通り過ぎる、wave = 風の帯・しわの陰影。
## - fx: 絵の上に足す物（粉雪・ほこり・火の粉・光の輪・光の筋・霧・煙・鳥・ちょうちょ・葉・小石・流れ星・飛行機）。
##   光の筋（beam）と霧（fog）の点描の絵は、戦闘の開始で作らないよう前もって anim/beam_<番号>.png・anim/fog_<番号>.png にしてある
##   （番号は fx の並びの位置）。
##
## 2026-12-05 ユーザーの判断: 元の絵をずらして揺らす動き（草・旗・陽炎など）は不自然なのでしない。明るさの変化・層に分けた新しい動き（雲・振り子）・
## 世界観に合う足す物だけ。
## 印（anim/light.png・motion.png・sky.png・cloud.png・rig.png・rigbase.png）の作り方の決まりは試作の specs.gd の "masks" にあり、
## prototypes/bg_anim_2026-12-05/make_masks.gd で作る。作った印を本番へ写し、光の筋・霧の絵を作り直すのは tools/make_battle_background_anim.gd。
## ここ（fx の beam・fog の値）を変えたら、その道具を流し直す。

const BOSSES := ["slime", "wolf", "knight", "dragon", "ghost", "golem", "musha", "astronaut", "gentleman", "plush", "hero_boss", "lion", "flower", "lava", "clock"]

## boss_id（覚醒後の印は付けない）の台本。無ければ空。
static func spec(boss: String) -> Dictionary:
	match boss:
		"ghost": return GHOST
		"slime": return SLIME
		"wolf": return WOLF
		"knight": return KNIGHT
		"dragon": return DRAGON
		"golem": return GOLEM
		"musha": return MUSHA
		"astronaut": return ASTRONAUT
		"gentleman": return GENTLEMAN
		"plush": return PLUSH
		"hero_boss": return HERO
		"lion": return LION
		"flower": return FLOWER
		"lava": return LAVA
		"clock": return CLOCK
	return {}

# 幽霊: 雨戸の窓から差す月明かりが、雲が流れるように強まったり弱まったりする。光の筋の中をほこりが漂う。
const GHOST := {
	"shader": {},
	"groups": {1: {"mode": "breathe", "amp": 0.22, "speed": 0.55, "phase": 0.0, "slow": 0.13}},
	"fx": [
		{"type": "beam", "points": [[40, 40], [66, 36], [210, 196], [70, 206]], "color": Color(0.55, 0.65, 1.0), "alphas": [0.10, 0.10, 0.02, 0.02], "group": 1, "gain": 1.6},
		{"type": "particles", "rect": [44, 50, 200, 200], "count": 22, "colors": [Color(0.75, 0.82, 1.0)], "alpha": [0.25, 0.7], "vel": [3, -1.5], "jitter": [3, 3], "wobble": [3, 0.6], "life": [4, 8], "twinkle": 1.5, "glow": true, "clip": "beam"},
	],
}

# スライム: 雲がゆっくり流れる。風の帯が草原を渡る（明るさの帯）。遠くの空を鳥が渡る。綿毛が漂う。花のそばにちょうちょ。
const SLIME := {
	"shader": {},
	"clouds": {"speed": 1.0},
	"groups": {1: {"mode": "wave", "amp": 0.14, "speed": 0.12, "dir": Vector2(0.94, 0.34), "wavelength": 170.0, "sharp": 2.5, "noise": 0.35}},
	"fx": [
		{"type": "flyers", "kind": "bird", "rect": [150, 18, 600, 70], "count": 3, "colors": [Color(0.18, 0.22, 0.32)], "speed": 8.0},
		{"type": "particles", "rect": [-20, 150, 660, 330], "count": 9, "colors": [Color(1.0, 1.0, 0.95)], "alpha": [0.45, 0.85], "vel": [7, -2], "jitter": [3, 2], "wobble": [4, 0.6], "life": [6, 10], "twinkle": 0.5},
		{"type": "flyers", "kind": "butterfly", "rect": [8, 286, 110, 345], "count": 1, "colors": [Color(1.0, 1.0, 0.92)], "speed": 10.0},
		{"type": "flyers", "kind": "butterfly", "rect": [540, 290, 636, 345], "count": 1, "colors": [Color(1.0, 0.92, 0.45)], "speed": 9.0},
	],
}

# 狼: 夕暮れの筋雲がゆっくり流れる。峠に粉雪が風に流れて降る。月がかすかに明るくなったり暗くなったりする。
const WOLF := {
	"shader": {},
	"clouds": {"speed": 0.6},
	"groups": {1: {"mode": "breathe", "amp": 0.12, "speed": 0.5}},
	"fx": [
		{"type": "particles", "rect": [-40, -10, 660, 360], "count": 46, "colors": [Color(0.85, 0.88, 1.0)], "alpha": [0.35, 0.65], "vel": [9, 14], "jitter": [4, 4], "wobble": [4, 0.5], "life": [6, 12], "respawn": "top"},
		{"type": "particles", "rect": [-40, -10, 660, 360], "count": 14, "colors": [Color(1.0, 1.0, 1.0)], "alpha": [0.7, 0.95], "vel": [16, 26], "jitter": [5, 6], "wobble": [6, 0.7], "life": [4, 8], "respawn": "top", "size": 2},
	],
}

# 騎士: 嵐の雲がゆっくり流れる。旗に風のしわの陰影が走る（明るい所と暗い所が旗の先へ流れる）。カラスが空を渡り、遠くの廃墟の塔のまわりを回る。練兵場の床を砂ぼこりが流れる。
const KNIGHT := {
	"shader": {},
	"clouds": {"speed": 1.0},
	"groups": {1: {"mode": "wave", "amp": 0.2, "speed": 0.9, "dir": Vector2(0.96, 0.28), "wavelength": 34.0, "noise": 0.15, "bipolar": true},
		2: {"mode": "wave", "amp": 0.2, "speed": 1.0, "dir": Vector2(0.96, 0.28), "wavelength": 26.0, "noise": 0.15, "bipolar": true}},
	"fx": [
		{"type": "flyers", "kind": "bird", "rect": [130, 14, 460, 56], "count": 3, "colors": [Color(0.1, 0.09, 0.11)], "speed": 10.0},
		{"type": "flyers", "kind": "circler", "center": [388, 46], "radius": 20.0, "ry": 0.4, "period": 9.0, "count": 2, "colors": [Color(0.1, 0.09, 0.11)]},
		{"type": "particles", "rect": [-20, 150, 660, 350], "count": 16, "colors": [Color(0.85, 0.7, 0.5)], "alpha": [0.15, 0.4], "vel": [22, -1], "jitter": [8, 2], "wobble": [2, 0.8], "life": [3, 6]},
	],
}

# 竜: 夜空の雲がゆっくり流れる。かがり火の炎が揺らぎ、まわりと床の照り返しも揺れる。火の粉が上がる。城の窓がまたたく。
const DRAGON := {
	"shader": {},
	"clouds": {"speed": 0.5},
	"groups": {1: {"mode": "flicker", "amp": 0.28, "speed": 6.0, "phase": 0.0}, 2: {"mode": "flicker", "amp": 0.28, "speed": 6.0, "phase": 7.3}, 3: {"mode": "twinkle", "amp": 0.35, "speed": 0.8}},
	"fx": [
		{"type": "glow", "pos": [24, 96], "radius": 34, "color": Color(1.0, 0.55, 0.2), "alpha": 0.16, "group": 1, "gain": 2.0},
		{"type": "glow", "pos": [614, 96], "radius": 34, "color": Color(1.0, 0.55, 0.2), "alpha": 0.16, "group": 2, "gain": 2.0},
		{"type": "particles", "rect": [16, 84, 32, 94], "count": 6, "colors": [Color(1.0, 0.75, 0.3), Color(1.0, 0.5, 0.15)], "alpha": [0.6, 1.0], "vel": [0, -16], "jitter": [5, 6], "wobble": [3, 1.5], "life": [1.2, 2.4], "glow": true, "fade": 0.6},
		{"type": "particles", "rect": [606, 84, 622, 94], "count": 6, "colors": [Color(1.0, 0.75, 0.3), Color(1.0, 0.5, 0.15)], "alpha": [0.6, 1.0], "vel": [0, -16], "jitter": [5, 6], "wobble": [3, 1.5], "life": [1.2, 2.4], "glow": true, "fade": 0.6},
	],
}

# ゴーレム: 夕焼けの雲がゆっくり流れる。クレーンに吊った石の箱が小さく揺れる。採石場の上を鷹がゆっくり輪を描く。床を砂ぼこりが流れ、崖から小石がときどき落ちる。
const GOLEM := {
	"shader": {},
	"clouds": {"speed": 0.5},
	"rigid": {"rect": [94, 11, 120, 58], "pivot": [106, 10], "degrees": 2.4, "period": 3.4},
	"groups": {},
	"fx": [
		{"type": "flyers", "kind": "circler", "center": [330, 30], "radius": 46.0, "ry": 0.32, "period": 16.0, "count": 1, "colors": [Color(0.26, 0.18, 0.15)], "big": true},
		{"type": "particles", "rect": [-20, 140, 660, 340], "count": 18, "colors": [Color(0.95, 0.78, 0.5)], "alpha": [0.15, 0.4], "vel": [18, -1], "jitter": [6, 2], "wobble": [2, 0.7], "life": [3, 6]},
		{"type": "pebbles", "spawn": [[230, 70], [330, 60], [420, 52], [520, 64], [600, 78]], "floor": 136, "every": [2.5, 5.0], "color": Color(0.62, 0.55, 0.5), "dust": Color(0.85, 0.75, 0.6)},
	],
}

# 機械武者: 竹林を風が渡る（明るさの帯が竹の上を流れる）。石灯籠と屋敷の灯りが揺らぐ。蛍が漂い、竹の葉がときどき舞い落ちる。
const MUSHA := {
	"shader": {},
	"groups": {1: {"mode": "flicker", "amp": 0.25, "speed": 3.5, "phase": 0.0}, 2: {"mode": "flicker", "amp": 0.25, "speed": 3.5, "phase": 11.0}, 3: {"mode": "flicker", "amp": 0.12, "speed": 1.4, "phase": 5.0},
		4: {"mode": "wave", "amp": 0.2, "speed": 0.16, "dir": Vector2(0.97, 0.24), "wavelength": 110.0, "sharp": 2.5, "noise": 0.45}},
	"fx": [
		{"type": "glow", "pos": [39, 102], "radius": 26, "color": Color(1.0, 0.7, 0.3), "alpha": 0.13, "group": 1, "gain": 2.0},
		{"type": "glow", "pos": [608, 107], "radius": 26, "color": Color(1.0, 0.7, 0.3), "alpha": 0.13, "group": 2, "gain": 2.0},
		{"type": "particles", "rect": [10, 60, 630, 200], "count": 12, "colors": [Color(0.85, 1.0, 0.45)], "alpha": [0.0, 1.0], "vel": [0, 0], "jitter": [5, 4], "wobble": [6, 0.35], "life": [5, 9], "twinkle": 0.7, "glow": true, "halo": true},
		{"type": "leaves", "rect": [0, -6, 640, 4], "count": 3, "colors": [Color(0.55, 0.7, 0.3), Color(0.75, 0.72, 0.35)], "fall": [8, 13], "drift": [-4, 8], "floor": 360},
	],
}

# 宇宙飛行士: 地平線の青い灯りが順番に光る。星がまたたく。基地のアンテナの先の青い灯りが点滅する。ときどき流れ星。人工衛星がゆっくり空を横切る。
const ASTRONAUT := {
	"shader": {},
	"groups": {1: {"mode": "sweep", "amp": 0.9, "speed": 0.22, "dir": Vector2(1.0, 0.0)}, 2: {"mode": "twinkle", "amp": 0.45, "speed": 1.2}, 3: {"mode": "blink", "amp": 0.6, "speed": 0.6, "duty": 0.5}},
	"fx": [
		{"type": "shooting_star", "rect": [300, 4, 640, 60], "every": [6.0, 10.0]},
		{"type": "plane", "rect": [60, 8, 600, 40], "y": 22, "speed": 5.0, "start": 330, "color": Color(0.85, 0.9, 1.0), "alpha": 0.7, "blink": 0.0},
	],
}

# 異形紳士: 月のまわりの夜の雲がゆっくり流れる。ガス灯が静かに揺らぎ、濡れた石畳の照り返しも一緒に揺らぐ。低い霧が通りを流れる。
const GENTLEMAN := {
	"shader": {},
	"clouds": {"speed": 0.4},
	"groups": {1: {"mode": "flicker", "amp": 0.14, "speed": 2.2, "phase": 0.0}, 2: {"mode": "flicker", "amp": 0.14, "speed": 2.2, "phase": 4.0}, 3: {"mode": "flicker", "amp": 0.12, "speed": 2.0, "phase": 9.0}, 4: {"mode": "flicker", "amp": 0.12, "speed": 2.0, "phase": 13.0}},
	"fx": [
		{"type": "fog", "rect": [0, 92, 640, 150], "color": Color(0.62, 0.66, 0.78), "alpha": 0.16, "speed": 6.0, "scale": 40.0},
		{"type": "fog", "rect": [0, 280, 640, 360], "color": Color(0.55, 0.6, 0.72), "alpha": 0.10, "speed": 9.0, "scale": 56.0},
	],
}

# ぬいぐるみ: 窓の外の夜の雲がゆっくり流れる。ランプの炎が揺らぎ、床の照り返しも揺れる。窓からの月明かりが強まったり弱まったりし、光の筋の中をほこりが漂う。
const PLUSH := {
	"shader": {},
	"clouds": {"speed": 0.6},
	"groups": {1: {"mode": "flicker", "amp": 0.22, "speed": 3.0, "phase": 0.0}, 2: {"mode": "breathe", "amp": 0.2, "speed": 0.5, "slow": 0.11}},
	"fx": [
		{"type": "glow", "pos": [528, 40], "radius": 40, "color": Color(1.0, 0.68, 0.3), "alpha": 0.14, "group": 1, "gain": 2.0},
		{"type": "beam", "points": [[366, 60], [400, 86], [440, 168], [250, 168]], "color": Color(0.55, 0.65, 1.0), "alphas": [0.08, 0.08, 0.02, 0.02], "group": 2, "gain": 1.6},
		{"type": "particles", "rect": [270, 70, 440, 168], "count": 16, "colors": [Color(0.78, 0.85, 1.0)], "alpha": [0.25, 0.7], "vel": [-2, 1.5], "jitter": [3, 3], "wobble": [3, 0.6], "life": [4, 8], "twinkle": 1.5, "glow": true, "clip": "beam"},
	],
}

# ヒーロー: 夕焼けの雲がゆっくり流れる。照射器の塔の先の灯りが点滅する。街の窓がまたたく。屋上の灯りがゆっくり明るくなったり暗くなったりする。夕焼けの空を鳥と飛行機の灯りが渡る。
const HERO := {
	"shader": {},
	"clouds": {"speed": 0.6},
	"groups": {1: {"mode": "blink", "amp": 0.7, "speed": 0.7, "duty": 0.45}, 2: {"mode": "breathe", "amp": 0.18, "speed": 1.1}, 3: {"mode": "twinkle", "amp": 0.45, "speed": 0.6}},
	"fx": [
		{"type": "flyers", "kind": "bird", "rect": [190, 20, 500, 64], "count": 2, "colors": [Color(0.12, 0.09, 0.13)], "speed": 9.0},
		{"type": "plane", "rect": [175, 8, 515, 40], "y": 18, "speed": 6.0, "start": 230, "color": Color(1.0, 0.95, 0.9), "alpha": 0.55, "blink": 1.3, "blink_color": Color(1.0, 0.25, 0.2)},
	],
}

# 金環の聖獣: 夕焼けの空の雲がゆっくり流れる。雲海の上を薄い霧が流れる。台地の草原を風の帯が渡る（明るさの帯）。遠くを鳥が渡る。
const LION := {
	"shader": {},
	"clouds": {"speed": 0.5},
	"groups": {1: {"mode": "wave", "amp": 0.13, "speed": 0.1, "dir": Vector2(0.94, 0.34), "wavelength": 170.0, "sharp": 2.5, "noise": 0.35}},
	"fx": [
		{"type": "fog", "rect": [0, 96, 640, 152], "color": Color(1.0, 0.97, 0.96), "alpha": 0.13, "speed": 5.0, "scale": 36.0},
		{"type": "flyers", "kind": "bird", "rect": [120, 24, 520, 70], "count": 3, "colors": [Color(0.35, 0.3, 0.38)], "speed": 7.0},
	],
}

# 白磁のカラー: ガラスの屋根から差す光の筋がゆっくり動く。屋根のガラスを光が走る。花粉が漂う。花のまわりにちょうちょ。
const FLOWER := {
	"shader": {},
	"groups": {1: {"mode": "sweep", "amp": 0.28, "speed": 0.12, "dir": Vector2(1.0, 0.6)}, 4: {"mode": "breathe", "amp": 0.4, "speed": 0.35}, 5: {"mode": "breathe", "amp": 0.4, "speed": 0.29, "phase": 2.0}},
	"fx": [
		{"type": "beam", "points": [[150, 0], [190, 0], [300, 300], [230, 300]], "color": Color(1.0, 0.92, 0.85), "alphas": [0.07, 0.07, 0.0, 0.0], "group": 4, "gain": 1.0, "sway": 10.0},
		{"type": "beam", "points": [[330, 0], [380, 0], [470, 300], [390, 300]], "color": Color(1.0, 0.92, 0.85), "alphas": [0.06, 0.06, 0.0, 0.0], "group": 5, "gain": 1.0, "sway": 12.0},
		{"type": "flyers", "kind": "butterfly", "rect": [8, 60, 120, 130], "count": 1, "colors": [Color(1.0, 1.0, 0.95)], "speed": 9.0},
		{"type": "flyers", "kind": "butterfly", "rect": [450, 80, 630, 135], "count": 1, "colors": [Color(1.0, 0.85, 0.9)], "speed": 9.0},
		{"type": "particles", "rect": [60, 40, 600, 300], "count": 22, "colors": [Color(1.0, 0.95, 0.8)], "alpha": [0.2, 0.65], "vel": [1.5, -1], "jitter": [2, 2], "wobble": [4, 0.4], "life": [5, 10], "twinkle": 0.9, "glow": true},
	],
}

# 熔鉱炉の番人: 注がれる溶けた鉄の光が流れ下る。炉の口と溶岩の川の火が揺らぐ。煙突から煙が立ちのぼる。火の粉が上がる。
const LAVA := {
	"shader": {"flow_amp": 0.22, "flow_speed": 18.0, "flow_period": 12.0, "flow_dir": Vector2(-0.15, 1.0)},
	"groups": {1: {"mode": "flicker", "amp": 0.15, "speed": 4.0}, 2: {"mode": "flicker", "amp": 0.22, "speed": 3.2, "phase": 3.0}, 3: {"mode": "flicker", "amp": 0.2, "speed": 3.6, "phase": 8.0}, 4: {"mode": "flicker", "amp": 0.15, "speed": 1.5, "phase": 1.0}},
	"fx": [
		{"type": "puffs", "pos": [323, 40], "every": [0.9, 1.4], "rise": 14.0, "drift": 6.0, "radius": [4, 11], "life": 3.2, "color": Color(0.72, 0.68, 0.7), "alpha": 0.35},
		{"type": "puffs", "pos": [377, 34], "every": [0.9, 1.4], "rise": 14.0, "drift": 7.0, "radius": [4, 11], "life": 3.2, "color": Color(0.72, 0.68, 0.7), "alpha": 0.35},
		{"type": "particles", "rect": [440, 70, 640, 120], "count": 10, "colors": [Color(1.0, 0.7, 0.25), Color(1.0, 0.45, 0.15)], "alpha": [0.6, 1.0], "vel": [-2, -14], "jitter": [5, 6], "wobble": [3, 1.3], "life": [1.5, 3.0], "glow": true, "fade": 0.6},
		{"type": "particles", "rect": [40, 80, 120, 108], "count": 6, "colors": [Color(1.0, 0.8, 0.3)], "alpha": [0.6, 1.0], "vel": [2, -12], "jitter": [4, 5], "wobble": [2, 1.2], "life": [1.2, 2.4], "glow": true, "fade": 0.6},
	],
}

# 振り子の給仕長: 柱時計の振り子が左右に振れる（振り子だけを切り出して支点のまわりに回す）。丸窓の外の夕焼けの雲がゆっくり流れる。壁の灯りが揺らぎ、床の照り返しも揺れる。ほこりが光の中を漂う。
const CLOCK := {
	"shader": {},
	"clouds": {"speed": 0.6},
	"rigid": {"rect": [74, 22, 108, 110], "pivot": [90, 21], "degrees": 3.0, "period": 2.0},
	"groups": {1: {"mode": "flicker", "amp": 0.18, "speed": 2.6}, 2: {"mode": "flicker", "amp": 0.18, "speed": 2.6, "phase": 5.0}, 3: {"mode": "flicker", "amp": 0.18, "speed": 2.6, "phase": 10.0}},
	"fx": [
		{"type": "glow", "pos": [182, 74], "radius": 22, "color": Color(1.0, 0.75, 0.4), "alpha": 0.12, "group": 1, "gain": 2.0},
		{"type": "glow", "pos": [298, 80], "radius": 22, "color": Color(1.0, 0.75, 0.4), "alpha": 0.12, "group": 2, "gain": 2.0},
		{"type": "glow", "pos": [404, 88], "radius": 20, "color": Color(1.0, 0.75, 0.4), "alpha": 0.11, "group": 3, "gain": 2.0},
		{"type": "particles", "rect": [130, 40, 520, 220], "count": 16, "colors": [Color(1.0, 0.88, 0.65)], "alpha": [0.15, 0.55], "vel": [1.5, -0.8], "jitter": [2, 2], "wobble": [3, 0.5], "life": [5, 9], "twinkle": 1.0, "glow": true},
	],
}
