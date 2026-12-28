"""AQ4: tải, dựng và ghi nguồn cho mảng âm thanh.

  python3 -I tools/audio_aq4.py fetch     tải file gốc về build/tai/ (git bỏ qua)
  python3 -I tools/audio_aq4.py build     cắt, lọc, trộn, cân mức rồi ghi vào audio/   [tên ...] chỉ dựng vài tiếng
  python3 -I tools/audio_aq4.py sources   in bảng nguồn (Markdown) cho licenses/audio-SOURCES.md

Cần numpy, scipy, soundfile, pyloudnorm (uv venv build/venv && uv pip install --python build/venv/bin/python numpy scipy soundfile pyloudnorm).

Hiệu ứng: tập FSD50K (Hugging Face Fhrozen/FSD50k), chỉ nhận clip CC0 (script từ chối giấy phép khác). Hai tiếng cá voi, một
tiếng ngựa: Wikimedia Commons, phạm vi công cộng / CC0. Nhạc: CC BY 4.0 (Shane Ivers, Scott Buckley, Kevin MacLeod).
"""
import json, os, sys, time, urllib.parse, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "build", "tai")
FSD, COM, NHAC = (os.path.join(RAW, d) for d in ("fsd", "commons", "nhac"))
OUT = os.path.join(ROOT, "audio")
UA = {"User-Agent": "gm-asset-fetch/1.0"}
HF = "https://huggingface.co/datasets/Fhrozen/FSD50k/resolve/main/"
SR = 44100


def C(src, a=0.0, b=None, g=0.0, at=0.0, sp=1.0, lp=None, hp=None, fi=0.004, fo=0.04):
    """Một mảnh: file gốc, đoạn a..b (giây), g dB, đặt ở giây `at`, tốc độ sp (< 1: trầm và dài hơn), lọc lp / hp Hz, fade vào / ra."""
    return dict(src=str(src), a=a, b=b, g=g, at=at, sp=sp, lp=lp, hp=hp, fi=fi, fo=fo)


def rep(src, a, b, times, **k):
    """Lặp một mảnh ở nhiều mốc: times = [(giây, dB, tốc độ), ...]."""
    base = k.pop("g", 0.0)
    return [C(src, a, b, g=base + g, at=t, sp=s, **k) for t, g, s in times]


# Mức: (dB RMS của cửa sổ 100 ms to nhất, đỉnh tối đa dBFS). L tiếng lớn, M vừa, S nhỏ, X rất nhỏ (nền của tay chân).
LEVELS = {"L": (-9.0, -1.0), "M": (-12.0, -3.0), "S": (-16.5, -5.0), "X": (-21.0, -7.0)}

# tên: (mức, [mảnh], {rev: (độ ướt, giây tắt, lọc Hz), max: giây, lp: Hz})
SFX = {
    # --- Pháo ---
    "cannon1": ("L", [C(187767, .12, 3.2, fo=.9), C(418970, 0, 2.2, -7, lp=160, fo=.8)], {}),
    "cannon2": ("L", [C(187767, 6.36, 9.6, fo=.9), C(186949, 0, 2.6, -5, lp=400, fo=.8)], {}),
    "cannon3": ("L", [C(186929, 0, 2.2, 0, sp=.9, fo=.6), C(430977, 0, 3.0, -6, lp=250, fo=1.0)], {}),
    "cannon_small1": ("L", [C(186929, 0, 1.6, sp=1.15, fo=.5, hp=70)], {}),
    "cannon_small2": ("L", [C(186952, 0, 1.4, sp=1.05, fo=.4, hp=70), C(186925, 0, 1.3, -4, fo=.4)], {}),
    "cannon_big1": ("L", [C(187767, .12, 3.0, sp=.74, fo=1.0), C(418970, 0, 4.0, -3, lp=140, fo=1.4), C(401630, .1, 1.5, -2, at=.02, fo=.5)], {}),
    "cannon_big2": ("L", [C(187767, 6.36, 9.2, sp=.70, fo=1.0), C(430977, 0, 3.6, -4, lp=220, fo=1.2), C(388329, 0, 2.6, -9, sp=.8, lp=1500, fo=.8)], {}),
    "cannon_far1": ("M", [C(186951, 0, 1.3, lp=420, fo=.5), C(430977, 0, 3.2, -4, lp=170, fo=1.4)], {"rev": (.8, 2.6, 420)}),
    "cannon_far2": ("M", [C(186949, 0, 2.8, lp=330, sp=.9, fo=1.0)], {"rev": (.9, 3.0, 340)}),
    "cannon_far3": ("M", [C(186945, 0, .9, lp=380, sp=.85, fo=.3), C(418970, 0, 3.0, -5, lp=150, fo=1.2)], {"rev": (.8, 2.8, 380)}),
    "gunport1": ("S", [C(413284, 4.62, 5.5, lp=3500), C(386226, 0, .3, 2, at=.8, sp=.7), C(413274, .52, .95, -3, at=.82, sp=.8)], {}),
    # --- Đạn trúng gỗ, trúng nước ---
    "hit1": ("L", [C(388329, 0, 1.6, lp=2600, fo=.6), C(183453, .05, 1.55, 3, at=.02, sp=.85), C(367622, 0, 2.2, -2, at=.06, hp=300, fo=1.0)], {}),
    "hit2": ("L", [C(132929, 0, 1.5, lp=1800, fo=.6), C(109359, 1.02, 1.65, 2, at=.02, sp=.8), C(351422, .17, .4, 0, at=.10), C(351422, 1.05, 1.9, -4, at=.32)], {}),
    "hit3": ("L", [C(388329, 0, 1.3, sp=.85, lp=1600, fo=.5), C(164472, .06, .5, 6, at=.03, sp=.8), C(400653, .32, 1.5, 4, at=.12), C(349268, .3, .85, -2, at=.3)], {}),
    "wood_break1": ("M", [C(183453, .05, 1.55), C(183451, .46, 1.15, -4, at=.12)], {}),
    "wood_break2": ("M", [C(351422, .17, .4), C(164472, .06, .5, 2, at=.05), C(349268, .3, .85, -4, at=.25)], {}),
    "wood_break3": ("M", [C(109359, 1.02, 1.65), C(109359, .32, .36, 0, at=.1), C(351422, 1.05, 1.9, 0, at=.2)], {}),
    "splash_big1": ("L", [C(417752, .06, 3.0, sp=.82, fo=.8), C(316744, 0, 1.6, 0, at=.01, sp=.8, fo=.4), C(186945, 0, .7, -8, lp=200)], {}),
    "splash_big2": ("L", [C(417992, .06, 3.0, sp=.80, fo=.8), C(316744, 0, 1.6, -2, at=.05, sp=.7, fo=.4), C(186951, 0, 1.0, -9, lp=180)], {}),
    "splash_big3": ("L", [C(415670, .1, 3.8, sp=.85, fo=1.0), C(417786, .06, 2.8, -2, at=.08, sp=.75, fo=.8), C(186945, 0, .7, -8, sp=.8, lp=200)], {}),
    "splash1": ("M", [C(316744, 0, 1.7, fo=.4)], {}),
    "splash2": ("M", [C(320330, 2.28, 4.6, fo=1.0)], {}),
    "splash_small1": ("S", [C(166966, .02, .5)], {}),
    "splash_small2": ("S", [C(166971, .01, .4), C(166976, .02, .5, -3, at=.04)], {}),
    "splash_small3": ("S", [C(166970, 0, .7), C(166972, .01, .3, -2)], {}),
    # --- Buồm, dây, bánh lái, neo ---
    "sail1": ("M", [C(244976, 0, .6, -5), C("game:sail", 0, 1.3, 6, sp=.75), C(244978, .02, .38, -8, at=.42)], {}),
    "sail2": ("M", [C(244977, 0, .6, -6), C(280205, 3.86, 5.0, 4, hp=60), C("game:sail", .2, 1.3, 5, sp=.65, at=.05)], {}),
    "sail3": ("M", [C(244979, .02, .45, -5), C(244978, .02, .38, -7, at=.3, sp=.85), C("game:sail", 0, 1.0, 6, sp=.6, at=.02)], {}),
    "sail_set1": ("M", [C(349847, 6.85, 8.6, 4, hp=150), C("game:sail", 0, 1.3, 6, sp=.6, at=.9), C(244977, 0, .6, -5, at=1.5), C(280205, 6.9, 9.3, 3, hp=50, at=1.4, fo=.8), C(330247, .35, 1.3, -14, at=.4, sp=.7)], {}),
    "sail_set2": ("M", [C(349847, 8.6, 10.5, 4, hp=150), C("game:sail", .2, 1.3, 6, sp=.55, at=.8), C(244979, .02, .45, -4, at=1.6), C(280205, .05, 2.6, 3, hp=50, at=1.3, fo=.8), C(386203, 0, .2, -12, at=.2, sp=.7), C(386203, 0, .2, -12, at=.7, sp=.72)], {}),
    "rope1": ("S", [C(349847, 6.85, 8.0, hp=150, fo=.2)], {}),
    "rope2": ("S", [C(349847, 9.0, 10.4, hp=150, fo=.2), C(330247, .35, 1.1, -16, at=.3, sp=.65)], {}),
    "wheel1": ("S", [C(159645, .58, 2.25, sp=.72, lp=3200, fi=.05, fo=.2), C(386226, 0, .15, -10, at=1.6, sp=.8)], {}),
    "wheel2": ("S", [C(159645, 3.8, 6.1, sp=.80, lp=3200, fi=.05, fo=.3), C(386203, 0, .16, -14, at=.5, sp=.6)], {}),
    "anchor_down": ("M", [x for i, t in enumerate([0, .22, .41, .57, .71, .83, .94, 1.04, 1.13, 1.22, 1.30, 1.38, 1.46, 1.54, 1.62, 1.70])
        for x in [C([386172, 386213, 386173][i % 3], 0, .5, -2 + (4 if i % 3 == 2 else 0) - .15 * i, at=t, sp=.72 + .02 * (i % 5))]]
        + [C(417992, .06, 3.0, 2, at=1.75, sp=.75, fo=1.0), C(386226, 0, .2, 0, at=0, sp=.6)], {}),
    "anchor_up": ("M", [C([386202, 386203][i % 2], 0, .16, -2, at=.36 * i, sp=.62 + .02 * (i % 3)) for i in range(9)]
        + [C([386173, 386172][i % 2], 0, .5, -10, at=.36 * i + .14, sp=.75) for i in range(9)]
        + [C(159645, .58, 2.25, -8, at=.3, sp=.6, lp=2200, fi=.1, fo=.3), C(166976, .02, .5, -8, at=3.0)], {}),
    # --- Súng ---
    "pistol1": ("L", [C(34708, 4.125, 4.95, hp=60, fo=.3), C(186952, 0, .6, -10, sp=1.3, fo=.3)], {}),
    "pistol2": ("L", [C(34708, 8.025, 8.8, hp=60, sp=1.05, fo=.3)], {}),
    "pistol3": ("L", [C(34708, 14.735, 15.0, hp=60, sp=.95, fo=.1), C(186929, 0, .8, -9, sp=1.4, fo=.4)], {}),
    "musket1": ("L", [C(347647, 0, 2.0, fo=.8), C(34708, 11.425, 12.2, -6, sp=.8, fo=.3)], {}),
    "musket2": ("L", [C(347647, 0, 2.0, sp=.88, fo=.8), C(34708, 17.605, 18.4, -4, sp=.75, fo=.4)], {}),
    "load_bite": ("X", [C(389805, .48, .86, sp=1.2, fo=.06)], {}),
    "load_pour": ("X", [C(140715, .3, .75, sp=1.1, lp=6000, fi=.06, fo=.15), C("game:reload", 0, .12, -8)], {}),
    "load_ram1": ("S", [C(395042, 1.72, 2.1, sp=1.5, hp=600), C(386226, 0, .12, 0, at=.24, sp=1.3)], {}),
    "load_ram2": ("S", [C(395042, 5.12, 5.5, sp=1.6, hp=600), C(386226, 0, .12, 0, at=.22, sp=1.2)], {}),
    "load_cock": ("S", [C(164649, 0, .2, lp=8000), C("game:reload", 0, .3, 6, at=.05, sp=1.25)], {}),
    # --- Kiếm, đấm đá ---
    "sword_swing1": ("S", [C(395264, 0, .25, sp=1.1)], {}),
    "sword_swing2": ("S", [C(395265, 0, .3, sp=1.2, hp=200)], {}),
    "sword_swing3": ("S", [C(380488, 1.12, 1.44, hp=250, sp=1.15)], {}),
    "sword_swing4": ("S", [C(380488, 2.49, 2.82, hp=250, sp=1.25)], {}),
    "sword_clash1": ("M", [C(326800, 0, .5, fo=.25)], {}),
    "sword_clash2": ("M", [C(326838, 0, .7, fo=.3)], {}),
    "sword_clash3": ("M", [C(326848, 0, .6, fo=.25)], {}),
    "sword_hit1": ("M", [C("game:sword_hit", 0, .4), C(386226, 0, .18, 0, sp=.9)], {}),
    "sword_hit2": ("M", [C("game:sword_hit", 0, .4, 0, sp=.88), C(59992, .01, .25, 0, hp=80)], {}),
    "sword_draw": ("S", [C(336982, .1, .45, sp=.9), C(326838, .05, .5, -20, at=.12, sp=1.3, fo=.3)], {}),
    "punch1": ("M", [C(386226, 0, .18), C(59992, 0, .25, 0, hp=90)], {}),
    "punch2": ("M", [C(406277, 0, .15, 6), C(59992, 0, .25, 0, sp=.85, hp=80)], {}),
    "punch3": ("M", [C(386226, 0, .18, 0, sp=.82), C(406273, 0, .1, 4)], {}),
    "body_fall1": ("M", [C(386226, 0, .3, 0, sp=.6), C("game:sail", 0, .4, 0, sp=.9), C(406278, 0, .1, 4, at=.16, sp=.7)], {"lp": 2500}),
    "body_fall2": ("M", [C(386226, 0, .3, 0, sp=.55), C(349847, 3.0, 3.35, 6, at=.05), C(386226, 0, .3, -5, at=.2, sp=.75)], {"lp": 2500}),
    # --- Tiếng người ---
    "hurt1": ("M", [C(427972, 6.81, 7.2)], {}),
    "hurt2": ("M", [C(427972, 8.12, 8.42)], {}),
    "hurt3": ("M", [C(256603, .26, .92)], {}),
    "hurt4": ("M", [C(256603, 3.63, 4.22)], {}),
    "death1": ("M", [C(396799, 0, 1.95, fo=.2)], {}),
    "death2": ("M", [C(391362, 2.64, 3.8, fo=.15)], {}),
    "death3": ("M", [C(256603, 6.97, 7.6, 0, sp=.88, fo=.15)], {}),
    "scream_m1": ("M", [C(249791, .05, 1.5, fo=.4)], {}),
    "scream_m2": ("M", [C(391362, .07, .95, fo=.15)], {}),
    "scream_f1": ("M", [C(395736, .65, 2.1, fo=.4)], {}),
    "scream_f2": ("M", [C(222537, 0, 1.4, fi=.03, fo=.5)], {}),
    "cheer1": ("M", [C(274510, .1, 1.95, fo=.3), C(403057, .05, 2.8, -5, at=.1, fo=.8)], {}),
    "cheer2": ("M", [C(403057, .05, 3.9, fo=1.0), C(274510, .1, 1.95, -4, at=.25, sp=.93, fo=.3)], {}),
    "gasp": ("S", [C(157835, 14.42, 15.5, fo=.3)], {}),
    "laugh1": ("S", [C(403058, .27, 3.0, fo=.6)], {}),
    "laugh2": ("S", [C(401214, 8.09, 10.6, fo=.7)], {}),
    "clink1": ("S", [C(404477, 0, 1.0, fo=.3)], {}),
    "clink2": ("S", [C(118199, 0, .8, fo=.3)], {}),
    # --- Bước chân theo mặt đất ---
    "step_wood1": ("X", [C(405112, .13, .35)], {}), "step_wood2": ("X", [C(405112, 1.13, 1.36)], {}),
    "step_wood3": ("X", [C(405112, 3.14, 3.35)], {}), "step_wood4": ("X", [C(405112, 7.32, 7.52)], {}),
    "step_stone1": ("X", [C(422756, .03, .17)], {}), "step_stone2": ("X", [C(422756, .51, .62)], {}),
    "step_stone3": ("X", [C(422762, .03, .17)], {}), "step_stone4": ("X", [C(422762, .36, .47)], {}),
    "step_dirt1": ("X", [C(353799, .32, .72)], {}), "step_dirt2": ("X", [C(353799, 1.30, 1.70)], {}),
    "step_dirt3": ("X", [C(353799, 3.20, 3.6)], {}), "step_dirt4": ("X", [C(353799, 5.13, 5.55)], {}),
    "step_sand1": ("X", [C(382275, .60, 1.05, lp=1500, sp=1.1), C(353799, .32, .72, -8, lp=1200)], {}),
    "step_sand2": ("X", [C(382275, 1.76, 2.12, lp=1500, sp=1.1), C(353799, 1.3, 1.7, -8, lp=1200)], {}),
    "step_sand3": ("X", [C(382275, 5.42, 5.9, lp=1500, sp=1.15), C(353799, 3.2, 3.6, -9, lp=1200)], {}),
    "step_sand4": ("X", [C(382275, 6.66, 7.1, lp=1500, sp=1.15), C(353799, 5.13, 5.5, -9, lp=1200)], {}),
    "step_grass1": ("X", [C(48248, .06, .38, lp=7000)], {}), "step_grass2": ("X", [C(48248, 3.56, 3.88, lp=7000)], {}),
    "step_grass3": ("X", [C(48248, 4.48, 4.78, lp=7000)], {}), "step_grass4": ("X", [C(48248, .70, 1.08, lp=7000)], {}),
    "step_snow1": ("X", [C(382275, .60, 1.55, sp=1.3)], {}), "step_snow2": ("X", [C(382275, 5.38, 5.95)], {}),
    "step_snow3": ("X", [C(382275, 6.62, 7.15)], {}), "step_snow4": ("X", [C(382275, 7.30, 7.9)], {}),
    "step_water1": ("S", [C(249911, 1.38, 1.84)], {}), "step_water2": ("S", [C(249911, 5.82, 6.12), C(166975, .02, .3, -4)], {}),
    "step_water3": ("S", [C(166976, .02, .45), C(249911, 5.26, 5.34, 0)], {}), "step_water4": ("S", [C(249911, 3.11, 3.32), C(166972, .01, .26, 2)], {}),
    # --- Leo trèo, bắc ván ---
    "ladder_step1": ("X", [C(406278, 0, .12, 0, sp=.9), C(159645, .6, .85, -14, at=.03)], {}),
    "ladder_step2": ("X", [C(406277, 0, .14, 0, sp=.85), C(405112, 2.18, 2.3, 4)], {}),
    "ladder_step3": ("X", [C(406278, 0, .12, 0, sp=.8), C(159645, 4.0, 4.3, -15, at=.02)], {}),
    "ladder_step4": ("X", [C(406273, 0, .08, 0, sp=.8), C(349847, 7.0, 7.25, -6, at=.03)], {}),
    "climb1": ("X", [C(349847, 3.0, 3.6, 6, hp=120, fo=.1), C(406278, 0, .1, -4, at=.3)], {}),
    "climb2": ("X", [C(349847, 4.4, 5.1, 6, hp=120, fo=.1), C(422762, .03, .14, -8, at=.36)], {}),
    "plank_set": ("M", [C(398749, .1, .8, -8, sp=.8, lp=3000), C(386226, 0, .25, 0, at=.55, sp=.6), C(349268, .3, .85, 0, at=.55, sp=.8), C(386226, 0, .2, -7, at=.78, sp=.75)], {}),
    "plank_step1": ("S", [C(405112, 1.13, 1.36, 0), C(265754, 1.30, 1.5, -10, at=.04, sp=.8)], {}),
    "plank_step2": ("S", [C(405112, 7.32, 7.52, 0), C(265754, 5.34, 5.66, -16, at=.03, sp=.75)], {}),
    "plank_step3": ("S", [C(405112, .13, .35, 0), C(265754, 6.32, 6.76, -14, at=.03, sp=.8)], {}),
    # --- Cửa, khoá, tủ, tiền, đào ---
    "door_open1": ("S", [C(398749, .06, 1.6, sp=1.2, fo=.3)], {}),
    "door_open2": ("S", [C(376477, .08, .3, 4), C(376477, .68, 1.15, 0, at=.18, fo=.15)], {}),
    "door_open3": ("S", [C(216881, .02, 1.6, sp=1.1, fo=.4)], {}),
    "door_close1": ("M", [C(402465, 3.03, 3.4, lp=5000)], {}),
    "door_close2": ("M", [C(413274, .52, .95), C(386226, 0, .2, -4, sp=.7)], {}),
    "door_ram1": ("L", [C(181950, .80, 1.8, fo=.3), C(183453, .05, .5, -6, at=.02)], {}),
    "door_ram2": ("L", [C(181950, 14.28, 14.95, fo=.2), C(351422, .17, .4, -6, at=.02)], {}),
    "lock_pick1": ("X", [C(181160, 1.21, 1.55, fo=.08)], {}),
    "lock_pick2": ("X", [C(164649, 0, .3)], {}),
    "lock_pick3": ("X", [C(181160, 3.0, 3.35, fo=.08)], {}),
    "lock_open": ("S", [C(164649, 0, .3), C(181160, 6.87, 7.35, 2, at=.12)], {}),
    "drawer1": ("S", [C(413284, 4.58, 5.75, fo=.15)], {}),
    "drawer2": ("S", [C(119141, 0, 1.3, sp=1.1, fo=.3)], {}),
    "coin1": ("M", [C(395824, .18, 1.2, fo=.3)], {}), "coin2": ("M", [C(391951, 1.47, 2.36, fo=.2)], {}),
    "coin3": ("M", [C(187143, 1.03, 1.7, fo=.15)], {}),
    "coins_big": ("M", [C(187143, 1.03, 2.75, fo=.2), C(187143, 11.4, 12.6, -2, at=.5, fo=.3), C(395824, .18, 1.2, -4, at=.9, fo=.4)], {}),
    "dig1": ("S", [C(386145, .06, .6, hp=90, lp=6000), C(353799, 2.28, 2.8, 4, at=.18, sp=.85)], {}),
    "dig2": ("S", [C(386145, .06, .6, sp=.85, hp=90, lp=5000), C(353799, 5.13, 5.6, 6, at=.2, sp=.8)], {}),
    "dig3": ("S", [C(386145, .06, .6, sp=1.12, hp=90, lp=6000), C(353799, .32, .74, 6, at=.15, sp=.75)], {}),
    # --- Bơi, lặn, cá ---
    "swim1": ("S", [C(316570, 0, 1.4, fo=.3)], {}), "swim2": ("S", [C(316574, 0, 1.6, fo=.4)], {}),
    "swim3": ("S", [C(316586, 0, 1.5, fo=.3)], {}), "swim4": ("S", [C(316584, .03, 1.1, fo=.2)], {}),
    "oar1": ("S", [C(316579, 0, 1.4, sp=.9, fo=.4), C(159645, 1.0, 1.3, -14, sp=.9)], {}),
    "oar2": ("S", [C(316580, 0, 1.1, sp=.85, fo=.3), C(159645, 4.6, 4.9, -14, sp=.85)], {}),
    "bubbles1": ("S", [C(411761, 1.3, 3.2, fo=.5)], {}), "bubbles2": ("S", [C(411761, 8.4, 10.2, fo=.5)], {}),
    "fish_alert": ("M", [C(423959, .3, 2.4, 6, sp=.6, lp=700, fi=.15, fo=.9), C(417786, .3, 2.6, -8, sp=.6, lp=900, fi=.2, fo=1.0),
        C(373939, 0, 2.6, 4, sp=.7, lp=500, fi=.1, fo=.9), C(372860, 0, 2.4, 2, sp=.75, lp=900, fi=.2, fo=.9), C(373914, 0, 1.8, 4, at=1.0, sp=.8, fo=.9)], {"max": 3.6}),
    "fish_thrash1": ("M", [C(316744, 0, 1.6, sp=.9, fo=.4), C(166971, .01, .4, 2, at=.35), C(166972, .01, .3, 2, at=.62), C(417786, .06, 1.6, -4, at=.3, fo=.5)], {}),
    "fish_thrash2": ("M", [C(166966, .02, .5, 4, sp=.8), C(417752, .06, 2.0, 0, at=.05, fo=.6), C(166971, .01, .4, 3, at=.5, sp=.8), C(166976, .02, .5, 2, at=.8, sp=.8)], {}),
    "harpoon_throw1": ("S", [C(380488, 3.47, 3.8, hp=100), C(349847, 7.0, 8.2, -8, at=.1, sp=1.6, hp=300, fo=.3)], {}),
    "harpoon_throw2": ("S", [C(380488, 5.03, 5.3, hp=100), C(349847, 9.0, 10.3, -8, at=.1, sp=1.6, hp=300, fo=.3)], {}),
    "harpoon_hit1": ("M", [C(386226, 0, .25, 0, sp=.75), C(59992, 0, .25, 0), C("game:sword_hit", 0, .4, -2, sp=.7), C(166971, .01, .4, -6, at=.05)], {}),
    "harpoon_hit2": ("M", [C(386226, 0, .25, 0, sp=.65), C("game:sword_hit", 0, .4, -1, sp=.62), C(166966, .02, .5, -6, at=.06)], {}),
    "whale_blow1": ("M", [C("com:Humpback_whale_wheezeblow.ogg", 7.1, 9.2, hp=120, fi=.08, fo=.6), C(417992, .3, 2.2, -14, sp=1.3, hp=1500, fi=.1, fo=1.0)], {}),
    "whale_blow2": ("M", [C("com:Humpback_whale_wheezeblow.ogg", 9.5, 10.7, hp=120, sp=.85, fi=.08, fo=.4), C(417752, .3, 2.0, -14, sp=1.3, hp=1500, fi=.1, fo=1.0)], {}),
    "whale_call1": ("M", [C("com:Humpbackwhale2.ogg", 14.8, 18.1, hp=60, lp=3000, fi=.15, fo=.5)], {"rev": (.5, 2.5, 1500)}),
    "whale_call2": ("M", [C("com:Humpbackwhale2.ogg", 28.3, 30.9, hp=60, lp=3000, fi=.15, fo=.5)], {"rev": (.5, 2.5, 1500)}),
    # --- Lửa, thùng, gõ cửa ---
    "fire": ("M", [C(386379, 0, .5, -4), C(249809, .9, 3.1, 2, hp=50, fo=.9), C(418274, 2.0, 3.6, -10, at=.4, fo=.5)], {}),
    "match": ("S", [C(423809, .04, .85, fo=.2)], {}),
    "barrel1": ("S", [C(389798, .05, .25), C(386226, 0, .2, -4, sp=.7)], {}),
    "barrel2": ("S", [C(389798, .5, .7), C(386226, 0, .2, -4, sp=.75)], {}),
    "knock": ("S", [C(389798, .05, .25), C(389798, .5, .7, 0, at=.24), C(389798, .05, .25, -1, at=.48)], {}),
    # --- Con vật ---
    "dog1": ("M", [C(390805, 12.89, 13.25)], {}), "dog2": ("M", [C(390805, 15.10, 15.5)], {}),
    "dog3": ("M", [C(390805, 16.38, 16.75), C(390805, 13.97, 14.3, 0, at=.5)], {}), "dog4": ("M", [C(420448, 0, .35)], {}),
    "rooster1": ("M", [C(200334, .57, 2.5, fo=.1)], {}), "rooster2": ("M", [C(200334, 5.08, 6.95, fo=.1)], {}),
    "rooster3": ("M", [C(391313, 0, 2.05, fo=.1)], {}),
    "hen1": ("S", [C(155145, 1.07, 3.4, fo=.2)], {}), "hen2": ("S", [C(118960, .1, 2.8, hp=250, fo=.4)], {}),
    "hen3": ("S", [C(200330, 7.9, 9.65, hp=250, fo=.2)], {}),
    "horse1": ("M", [C(149024, .12, 2.7, fo=.2)], {}), "horse2": ("M", [C("com:Wiehern.ogg", 0, 2.1, 8, fo=.2)], {}),
    "goat1": ("M", [C(385913, 2.47, 3.9, hp=200, fo=.2)], {}), "goat2": ("M", [C(385913, 4.0, 5.7, hp=200, fo=.2)], {}),
    "pig1": ("M", [C(233171, .23, 1.1, hp=120)], {}), "pig2": ("M", [C(233147, .32, .55), C(233147, .32, .55, -2, at=.3, sp=.9)], {}),
    # --- Giao diện, báo hiệu ---
    "map_open": ("S", [C(112579, 1.24, 2.6, fo=.2)], {}),
    "paper1": ("S", [C(398898, .1, 1.1, fo=.3)], {}), "paper2": ("S", [C(112579, 9.5, 10.1, fo=.1)], {}),
    "map_reveal": ("S", [C(382654, 6.8, 7.7, 0, fo=.3), C(373562, 0, 2.0, 0, at=.15, fo=.8), C(373567, 0, 2.0, 0, at=.33, fo=.8), C(373570, 0, 2.2, 0, at=.51, fo=1.0)], {"max": 2.8}),
    "rare_loot": ("M", [C(187143, 1.03, 1.7, -8), C(415438, 0, 2.6, 0, at=.1, fo=.9), C(373244, 0, 2.2, -6, at=.5, fi=.1, fo=.9), C(373914, 0, 1.6, -4, at=.5, fo=.8)], {"max": 3.4}),
    "armory": ("M", [C(164649, 0, .3, -8), C(386226, 0, .25, -4, at=.12, sp=.7), C(336982, .1, .45, 4, at=.3, sp=.85), C(326838, 0, .7, -12, at=.42, fo=.3), C(386173, 0, .5, -8, at=.25)], {}),
    "bounty": ("M", [C(424927, 0, 1.3, -4, fi=.05, fo=.15), C(373935, 0, 1.8, 2, at=1.2, sp=.85, fo=.9), C(373244, 0, 2.0, -2, at=1.2, sp=.75, fi=.05, fo=.9)], {"max": 3.4}),
    "victory": ("M", [C(373942, 0, 1.4, 0, fi=.1, fo=.2), C(373244, 0, 2.4, 0, at=1.2, fo=1.0), C(373914, 0, 2.0, 2, at=1.2, fo=1.0), C(274510, .1, 1.95, -6, at=1.3, fo=.4)], {"max": 4.0}),
    "church_bell1": ("M", [C(405029, 0, 5.0, fo=2.0)], {}), "church_bell2": ("M", [C(402382, 0, 5.0, fo=2.0)], {}),
}

# Nền lặp: tên: (LUFS, [mảnh dài], giây trộn chéo). Bản gốc mono: kênh phải là vòng lặp dịch nửa vòng cho rộng.
LOOPS = {
    "amb_market": (-23, [C(346960, 0, 12.3), C(244947, 0, 12.3, 3)], 2.0),
    # Quán rượu: bốn đoạn đám đông gối đầu nhau thành 28 giây, đỡ nghe ra chỗ lặp.
    "amb_tavern": (-23, [C(421168, 0, 8.6, fi=1.2, fo=1.4), C(346960, 0, 11.0, -1, at=7.2, sp=.95, lp=2800, fi=1.4, fo=1.4), C(421168, .4, 8.4, 0, at=17.2, sp=.93, fi=1.4, fo=1.4),
        C(244947, 0, 16.5, -5, lp=2200, fi=1.0, fo=1.0), C(244947, .5, 15.0, -5, at=15.0, sp=1.04, lp=2200, fi=1.2, fo=1.0)], 1.5),
    "amb_fire": (-24, [C(394754, 0, 18.0, -6, hp=60, lp=3500), C(418274, 0, 18.0, -7, hp=200, lp=5000)], 2.0),
    "amb_rain_in": (-24, [C(420469, 0, 25.0, 0, lp=900, hp=60)], 3.0),
    "amb_rough": (-20, [C(376799, 0, 23.0, 6, hp=50), C(392647, 0, 23.0, 0, hp=50, lp=5000)], 4.0),
    "amb_harbor": (-26, [C(55041, 0, 19.5, 0, hp=80, lp=6000), C(254130, .5, 20.0, 6, hp=80)], 3.0),
    "amb_cave": (-28, [C(392668, 0, 19.5, 0, hp=150, lp=7000), C(433887, 0, 19.5, 0, hp=300, lp=5000)], 3.0),
}

# Nhạc: tên trong game: (nguồn, tên bài, tác giả, trang, LUFS). Cắt lặng hai đầu, chỉ chỉnh mức, không đổi nội dung bài.
_SS = ("Shane Ivers", "https://www.silvermansound.com/free-music/")
_SB = ("Scott Buckley", "https://www.scottbuckley.com.au/library/")
_KM = ("Kevin MacLeod", "https://incompetech.com/music/royalty-free/music.html")
MUSIC = {
    "music_main": ("ss", "the-buccaneers-haul", "The Buccaneer's Haul", -16),        # màn hình chính
    "music_sea": ("sb", "the-great-sea", "The Great Sea", -17),                      # đi biển
    "music_sea2": ("ss", "voyage-of-discovery", "Voyage of Discovery", -17),
    "music_sea3": ("sb", "three-sheets-to-the-wind", "Three Sheets To The Wind", -17),
    "music_sea4": ("sb", "into-the-wilds", "Into the Wilds", -17),
    "music_combat": ("sb", "hunted", "Hunted", -15),                                 # hải chiến
    "music_combat2": ("km", "Five_Armies", "Five Armies", -15),
    "music_combat3": ("sb", "legionnaire-2022", "Legionnaire (2022)", -15),
    "music_climax": ("sb", "fate-and-fortune", "Fate and Fortune", -14),             # trận gay go
    "music_boss": ("ss", "the-krakens-pursuit", "The Kraken's Pursuit", -14),        # gặp trùm
    "music_board": ("km", "Clenched_Teeth", "Clenched Teeth", -15),                  # áp mạn
    "music_storm": ("km", "Stormfront", "Stormfront", -17),                          # bão
    "music_stealth": ("km", "Hidden_Agenda", "Hidden Agenda", -20),                  # rón rén, trộm nhà
    "music_stealth2": ("km", "Mysterioso_March", "Mysterioso March", -20),
    "music_victory": ("sb", "jubilee", "Jubilee", -16),                              # thắng trận
    "music_town2": ("km", "Minstrel_Guild", "Minstrel Guild", -18),
    "music_tavern": ("ss", "rum-n-the-barrel", "Rum 'n' the Barrel", -18),
}


def slug_url(kind, slug):
    return {"ss": _SS[1] + slug, "sb": _SB[1] + slug + "/", "km": _KM[1]}[kind]


# ---------- Tải ----------

def _get(url, path, tries=3):
    if os.path.exists(path) and os.path.getsize(path) > 0:
        return
    os.makedirs(os.path.dirname(path), exist_ok=True)
    for t in range(tries):
        try:
            data = urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120).read()
            open(path, "wb").write(data)
            return
        except Exception as e:
            err = e
            time.sleep(4)
    raise SystemExit("KHÔNG TẢI ĐƯỢC %s: %s" % (url, err))


def fsd_db():
    db = {}
    for sp in ("dev", "eval"):
        p = os.path.join(FSD, "meta", sp + "_clips_info_FSD50K.json")
        _get(HF + "metadata/%s_clips_info_FSD50K.json" % sp, p)
        for k, v in json.load(open(p)).items():
            db[k] = (sp, v)
    return db


def all_parts():
    for t in list(SFX.values()) + list(LOOPS.values()):
        yield from t[1]


def used():
    ids, com = [], []
    for c in all_parts():
        s = c["src"]
        if s.startswith("com:"):
            com.append(s[4:])
        elif not s.startswith("game:"):
            ids.append(s)
    return sorted(set(ids), key=int), sorted(set(com))


def commons(name):
    u = "https://commons.wikimedia.org/w/api.php?action=query&format=json&prop=imageinfo&iiprop=url%7Cextmetadata&titles=" \
        + urllib.parse.quote("File:" + name.replace("_", " "))
    j = json.loads(urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=60).read())
    i = next(iter(j["query"]["pages"].values()))["imageinfo"][0]
    lic = i["extmetadata"].get("LicenseShortName", {}).get("value", "")
    if lic not in ("Public domain", "CC0"):
        raise SystemExit("%s: giấy phép %s, không dùng" % (name, lic))
    return i["url"]


def fetch():
    db = fsd_db()
    ids, com = used()
    for i in ids:
        sp, v = db[i]
        if "zero" not in v["license"]:
            raise SystemExit("%s không phải CC0: %s" % (i, v["license"]))
        _get(HF + "clips/%s/%s.wav" % (sp, i), os.path.join(FSD, "clips", i + ".wav"))
    for n in com:
        p = os.path.join(COM, n)
        if not os.path.exists(p):
            _get(commons(n), p)
            time.sleep(6)
    import re
    for name, (kind, slug, title, lufs) in MUSIC.items():
        p = os.path.join(NHAC, kind, slug + ".mp3")
        if os.path.exists(p):
            continue
        if kind == "km":
            url = "https://incompetech.com/music/royalty-free/mp3-royaltyfree/" + urllib.parse.quote(title) + ".mp3"
        else:
            page = urllib.request.urlopen(urllib.request.Request(slug_url(kind, slug), headers=UA), timeout=60).read().decode("utf-8", "ignore")
            url = re.search(r'https?://[^"\' <]+\.mp3', page).group(0)
        _get(url, p)
    print("đủ: %d clip FSD50K, %d Commons, %d bài nhạc" % (len(ids), len(com), len(MUSIC)))


# ---------- Dựng ----------

def build(only):
    import numpy as np
    import pyloudnorm as pyln
    import soundfile as sf
    from scipy import signal

    cache = {}
    rng = np.random.default_rng(4)

    def load(src):
        if src not in cache:
            if src.startswith("game:"):
                p = os.path.join(OUT, src[5:] + ".wav")
            elif src.startswith("com:"):
                p = os.path.join(COM, src[4:])
            else:
                p = os.path.join(FSD, "clips", src + ".wav")
            x, sr = sf.read(p, always_2d=True)
            x = x.mean(1)
            if sr != SR:
                x = signal.resample_poly(x, SR, sr)
            cache[src] = x
        return cache[src]

    def filt(x, hz, kind):
        return signal.sosfilt(signal.butter(2, hz, kind, fs=SR, output="sos"), x)

    def part(c):
        x = load(c["src"])
        b = len(x) if c["b"] is None else min(len(x), int(c["b"] * SR))
        x = x[int(c["a"] * SR):b].copy()
        if len(x) < 64:
            raise SystemExit("mảnh rỗng: %s" % c)
        if c["sp"] != 1.0:
            n = int(len(x) / c["sp"])
            x = np.interp(np.arange(n) * c["sp"], np.arange(len(x)), x)
        if c["hp"]:
            x = filt(x, c["hp"], "highpass")
        if c["lp"]:
            x = filt(x, c["lp"], "lowpass")
        fi, fo = min(len(x) // 3, int(c["fi"] * SR)), min(len(x) // 2, int(c["fo"] * SR))
        x[:fi] *= np.linspace(0, 1, fi)
        x[len(x) - fo:] *= np.cos(np.linspace(0, np.pi / 2, fo)) ** 1.5
        return x

    def rms100(x):
        w = SR // 10
        y = np.pad(x, (0, max(0, w - len(x))))
        s = np.cumsum(np.r_[0, y ** 2])
        return 10 * np.log10(((s[w:] - s[:-w]) / w).max() + 1e-12)

    def norm_part(x):
        """Mỗi mảnh về cùng độ to (-12 dB, cửa sổ 100 ms) trước khi trộn: g trong bảng là tương quan thật giữa các lớp."""
        return x * 10 ** ((-12 - rms100(x)) / 20)

    def limit(x, ceil_db):
        """Nén đỉnh: hạ mức quanh chỗ vượt trần (nhìn trước 3 ms, nhả 60 ms), không cắt vuông."""
        c = 10 ** (ceil_db / 20)
        pk = np.abs(x) if x.ndim == 1 else np.abs(x).max(1)
        if pk.max() <= c:
            return x
        need = np.minimum(1.0, c / np.maximum(pk, 1e-9))
        la = int(.003 * SR)
        need = -signal.lfilter([1], [1], -need)
        from scipy.ndimage import minimum_filter1d
        g = minimum_filter1d(need, 2 * la + 1)
        r = np.exp(-1 / (.06 * SR))
        out, cur = np.empty_like(g), 1.0
        for i, v in enumerate(g):
            cur = v if v < cur else 1 - (1 - cur) * r if 1 - (1 - cur) * r < v else v
            out[i] = cur
        k = np.hanning(la + 2)[1:-1]
        out = np.minimum(np.convolve(np.pad(out, (la, la), "edge"), k / k.sum(), "same")[la:-la], need)
        return x * (out if x.ndim == 1 else out[:, None])

    def write(name, x, ogg=False, q=.5):
        p = os.path.join(OUT, name + (".ogg" if ogg else ".wav"))
        if not ogg:
            sf.write(p, x, SR, subtype="PCM_16")
        else:       # ghi từng khối: libsndfile vỡ ngăn xếp khi mã hoá Vorbis một mảng dài
            with sf.SoundFile(p, "w", SR, 1 if x.ndim == 1 else x.shape[1], format="OGG", subtype="VORBIS", compression_level=1 - q) as f:
                for i in range(0, len(x), 65536):
                    f.write(x[i:i + 65536])
        return p

    def mix(parts):
        L = [(int(c["at"] * SR), norm_part(part(c)) * 10 ** (c["g"] / 20)) for c in parts]
        x = np.zeros(max(a + len(y) for a, y in L))
        for a, y in L:
            x[a:a + len(y)] += y
        return x

    total = 0
    for name, (lvl, parts, o) in SFX.items():
        if only and name not in only:
            continue
        x = mix(parts)
        if "rev" in o:
            wet, sec, hz = o["rev"]
            n = int(sec * SR)
            ir = filt(rng.standard_normal(n) * np.exp(-6.9 * np.arange(n) / n), hz, "lowpass")
            y = signal.fftconvolve(x, ir / np.sqrt((ir ** 2).sum()))
            x = np.pad(x, (0, len(y) - len(x))) + wet * y
        if "lp" in o:
            x = filt(x, o["lp"], "lowpass")
        x = filt(x, 25, "highpass")
        if "max" in o and len(x) > o["max"] * SR:
            x = x[:int(o["max"] * SR)]
            x[-int(.5 * SR):] *= np.linspace(1, 0, int(.5 * SR)) ** 1.5
        # cắt đuôi đã lặng
        env = np.abs(x) > np.abs(x).max() * 10 ** (-46 / 20)
        x = x[:min(len(x), np.nonzero(env)[0][-1] + int(.02 * SR))]
        k = int(.01 * SR)
        x[-k:] *= np.linspace(1, 0, k)
        tgt, pk = LEVELS[lvl]
        for _ in range(3):
            x = limit(x * 10 ** ((tgt - rms100(x)) / 20), pk)
        total += os.path.getsize(write(name, x))
    for name, (lufs, parts, xf) in LOOPS.items():
        if only and name not in only:
            continue
        seq = any(c["at"] > 0 for c in parts)       # ghép nối tiếp: giữ fade của từng đoạn
        ps = parts if seq else [dict(c, fi=.001, fo=.001) for c in parts]
        x = mix(ps)
        n = int(25.0 * SR) if seq else min(len(part(c)) for c in ps)
        x, k = x[:n], int(xf * SR)
        t = np.linspace(0, np.pi / 2, k)
        y = x[:n - k].copy()
        y[:k] = x[:k] * np.sin(t) + x[n - k:] * np.cos(t)
        st = np.stack([y, np.roll(y, len(y) // 2)], 1)
        st *= 10 ** ((lufs - pyln.Meter(SR).integrated_loudness(st)) / 20)
        total += os.path.getsize(write(name, limit(st, -2.0), True, .4))
    for name, (kind, slug, title, lufs) in MUSIC.items():
        if only and name not in only:
            continue
        x, sr = sf.read(os.path.join(NHAC, kind, slug + ".mp3"), always_2d=True)
        if x.shape[1] == 1:
            x = np.repeat(x, 2, 1)
        if sr != SR:
            x = signal.resample_poly(x, SR, sr, axis=0)
        on = np.nonzero(np.abs(x).max(1) > 10 ** (-54 / 20))[0]
        x = x[max(0, on[0] - int(.02 * SR)):on[-1] + int(.3 * SR)]
        x = x * 10 ** ((lufs - pyln.Meter(SR).integrated_loudness(x)) / 20)
        x = limit(x, -1.0)
        total += os.path.getsize(write(name, x, True, .5))
    print("ghi %.1f MB vào audio/" % (total / 1e6))


# ---------- Nguồn ----------

def sources():
    db = fsd_db()
    by = {}
    for name, t in list(SFX.items()) + list(LOOPS.items()):
        for c in t[1]:
            s = c["src"]
            if not s.startswith("game:"):
                by.setdefault(s, []).append(name)
    print("| Clip | Tên gốc | Tác giả | Dùng cho |\n|---|---|---|---|")
    for i in used()[0]:
        v = db[i][1]
        print("| [%s](https://freesound.org/s/%s/) | %s | %s | %s |" % (i, i, v["title"].replace("|", "/"), v["uploader"], ", ".join("`%s`" % n for n in sorted(set(by[i])))))
    for n in used()[1]:
        print("| [%s](https://commons.wikimedia.org/wiki/File:%s) | | Wikimedia Commons | %s |" % (n, n, ", ".join("`%s`" % k for k in sorted(set(by["com:" + n])))))
    print("\n| File | Bài | Tác giả | Trang | Giấy phép |\n|---|---|---|---|---|")
    for name, (kind, slug, title, lufs) in MUSIC.items():
        print("| `%s.ogg` | %s | %s | %s | CC BY 4.0 |" % (name, title, {"ss": _SS, "sb": _SB, "km": _KM}[kind][0], slug_url(kind, slug)))


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    {"fetch": fetch, "build": lambda: build(set(sys.argv[2:])), "sources": sources}.get(cmd, lambda: print(__doc__))()
