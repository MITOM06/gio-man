"""Chuẩn hoá âm thanh CC0 đã tải về -> thư mục out. Chạy: venv/bin/python -I build.py <dl> <work> <out>"""
import os, subprocess, sys
import numpy as np, soundfile as sf

DL, WORK, OUT = sys.argv[1:4]
SR = 44100
K = "{}/x/Audio/".format
SRC = {
    "cannon": "oga-battle-at-sea/cannon_fire_1.ogg",
    "splash": "oga-battle-at-sea/cannon_miss_1.ogg",
    "hit": "oga-battle-at-sea/cannon_hit_ship_short.ogg",
    "sink": "oga-battle-at-sea/ship_destroyed_short.ogg",
    "board": "oga-battle-at-sea/ship_ram_ship_shortened.ogg",
    "wave1": "oga-beach-ocean-waves/wave_01_cc0-18363__jasinski__alkaibeach.flac",
    "wave2": "oga-beach-ocean-waves/wave_02_cc0-18363__jasinski__alkaibeach.flac",
    "wave3": "oga-beach-ocean-waves/wave_03_cc0-18363__jasinski__alkaibeach.flac",
    "wave4": "oga-beach-ocean-waves/wave_04_cc0-18363__jasinski__alkaibeach.flac",
    "coin": "oga-rpg-sound-pack/x-rpg_sound_pack/RPG Sound Pack/inventory/coin.wav",
    "swing": "oga-rpg-sound-pack/x-rpg_sound_pack/RPG Sound Pack/battle/swing.wav",
    "clash": "oga-sword-starninjas/x-sword_clash_-_starninjas_0/sword_clash.2.ogg",
    "powder": "oga-gunshots-kurt/Black_Powder.wav",
    "grunts": "oga-grunts-bard/death_pain_grunts.wav",
    "arr": "oga-arr/arrr.wav",
    "ui": K("ui-audio") + "click2.ogg",
    "slice": K("rpg-audio") + "knifeSlice.ogg",
    "slice2": K("rpg-audio") + "knifeSlice2.ogg",
    "draw": K("rpg-audio") + "drawKnife3.ogg",
    "mclick": K("rpg-audio") + "metalClick.ogg",
    "latch": K("rpg-audio") + "metalLatch.ogg",
    "dooropen": K("rpg-audio") + "doorOpen_1.ogg",
    "creak": K("rpg-audio") + "creak2.ogg",
    "cloth1": K("rpg-audio") + "cloth1.ogg",
    "cloth2": K("rpg-audio") + "cloth2.ogg",
    "cloth3": K("rpg-audio") + "cloth3.ogg",
    "punch": K("impact-sounds") + "impactPunch_medium_000.ogg",
    "soft0": K("impact-sounds") + "impactSoft_heavy_000.ogg",
    "soft3": K("impact-sounds") + "impactSoft_heavy_003.ogg",
    "step1": K("impact-sounds") + "footstep_wood_000.ogg",
    "step2": K("impact-sounds") + "footstep_wood_001.ogg",
    "step3": K("impact-sounds") + "footstep_wood_002.ogg",
    "step4": K("impact-sounds") + "footstep_wood_003.ogg",
    "m_sea": "oga-m-sailors-chant/oga_jam_menu_music_loopable_0.ogg",
    "m_combat": "oga-m-determined-pursuit/determined_pursuit_loop.wav",
    "m_town": "oga-m-merchants/merchants_and_sea_salt.wav",
}

def db(v): return 20 * np.log10(max(float(v), 1e-9))
def lin(d): return 10 ** (d / 20)

def load(key, mono=True):
    """Giải mã bằng libsndfile (afconvert giải mã hỏng vài file .ogg ngắn); afconvert chỉ dùng đổi tần số lấy mẫu WAV->WAV."""
    x, sr = sf.read(os.path.join(DL, SRC[key]), dtype="float64", always_2d=True)
    if sr != SR:
        raw = os.path.join(WORK, "src", key + ".orig.wav"); dst = os.path.join(WORK, "src", key + ".wav")
        sf.write(raw, x, sr, subtype="FLOAT")
        subprocess.run(["/usr/bin/afconvert", "-f", "WAVE", "-d", "LEF32@%d" % SR, "--src-quality", "127", raw, dst], check=True)
        y, sr2 = sf.read(dst, dtype="float64", always_2d=True)
        assert sr2 == SR and abs(len(y) / SR - len(x) / sr) < 0.01, key
        r0 = np.sqrt((x ** 2).mean()); r1 = np.sqrt((y ** 2).mean())
        assert abs(db(r0) - db(r1)) < 0.3, (key, db(r0), db(r1))
        x = y
    return x.mean(axis=1) if mono else x

def env(x, win=0.005):
    w = max(1, int(SR * win)); n = len(x) // w
    return np.sqrt((x[:n * w].reshape(n, w) ** 2).mean(axis=1)), w

def trim(x, head_db=-40.0, tail_db=-48.0, pre=0.004, post=0.03, fade_in=0.002, fade_out=0.03):
    e, w = env(x); pk = e.max()
    on = np.nonzero(e > pk * lin(head_db))[0]; off = np.nonzero(e > pk * lin(tail_db))[0]
    a = max(0, on[0] * w - int(pre * SR)); b = min(len(x), (off[-1] + 1) * w + int(post * SR))
    return fades(x[a:b].copy(), fade_in, fade_out)

def fades(y, fade_in=0.002, fade_out=0.03):
    fi = min(len(y), int(fade_in * SR)); fo = min(len(y), int(fade_out * SR))
    if fi: y[:fi] *= np.linspace(0, 1, fi)
    if fo: y[-fo:] *= np.linspace(1, 0, fo)
    return y

def loud(x, win=0.1):
    """Độ to = RMS lớn nhất trên cửa sổ 100 ms (dBFS)."""
    w = min(len(x), int(SR * win)); h = max(1, w // 4)
    c = np.concatenate([[0.0], np.cumsum(x ** 2)])
    idx = np.arange(0, len(x) - w + 1, h)
    return db(np.sqrt(((c[idx + w] - c[idx]) / w).max()))

def norm_peak(x, d=-1.0): return x * (lin(d) / np.abs(x).max())

def level(x, peak_db, loud_db):
    g = min(peak_db - db(np.abs(x).max()), loud_db - loud(x))
    return x * lin(g)

def mix(parts, tail=0.0):
    n = max(int(t * SR) + len(p) for t, g, p in parts) + int(tail * SR)
    y = np.zeros(n)
    for t, g, p in parts:
        a = int(t * SR); y[a:a + len(p)] += g * p
    return y

def drive(x, gain_db):
    """Bão hoà mềm (tanh): nâng thân âm của tiếng nổ quá nhọn."""
    y = norm_peak(x, 0.0) * lin(gain_db)
    return np.tanh(y)

def piece(key): return norm_peak(trim(load(key)))

def cut(key, t0, t1, fade_out=0.03):
    x = load(key)
    return fades(x[int(t0 * SR):int(t1 * SR)].copy(), 0.003, fade_out)

def ocean():
    """Ghép 4 con sóng (2 lượt, 2 lớp lệch pha) trên bộ đệm vòng: mọi mối nối, kể cả điểm lặp, đều là crossfade đẳng công suất."""
    xf = int(0.6 * SR)
    waves = {}
    for i in (1, 2, 3, 4):
        w = load("wave%d" % i); e, hop = env(w, 0.02)
        waves[i] = w / np.sqrt((w ** 2).mean()) # cân RMS giữa các con sóng
    def layer(order):
        segs = [waves[i] for i in order]
        L = sum(len(s) for s in segs) - xf * len(segs)
        buf = np.zeros(L); pos = 0
        for s in segs:
            s = s.copy(); r = np.sin(np.linspace(0, np.pi / 2, xf))
            s[:xf] *= r; s[-xf:] *= r[::-1]
            idx = (pos + np.arange(len(s))) % L
            np.add.at(buf, idx, s)
            pos += len(s) - xf
        return buf
    a = layer([1, 3, 2, 4, 3, 1, 4, 2]); b = layer([4, 2, 1, 3, 2, 4, 3, 1])
    y = a + 0.8 * np.roll(b, len(a) // 2 + int(1.3 * SR))
    y -= y.mean()
    y *= lin(-17.0) / np.sqrt((y ** 2).mean())          # RMS -17 dBFS
    lim = lin(-1.5); knee = lim * 0.7                      # nén mềm các đỉnh lẻ
    over = np.abs(y) > knee
    y[over] = np.sign(y[over]) * (knee + (lim - knee) * np.tanh((np.abs(y[over]) - knee) / (lim - knee)))
    return y

LEGACY = (-1.0, -9.0); BIG = (-1.0, -9.0); MED = (-3.0, -12.0); SMALL = (-7.0, -17.0)
P = piece
fx = {
    "cannon": (trim(load("cannon"), tail_db=-55, fade_out=0.2), LEGACY, "wav"),
    "splash": (trim(load("splash"), fade_out=0.1), LEGACY, "wav"),
    "hit": (trim(load("hit"), tail_db=-55, fade_out=0.2), LEGACY, "wav"),
    "coin": (trim(load("coin")), LEGACY, "wav"),
    "ui": (trim(load("ui"), fade_out=0.01), LEGACY, "wav"),
    "sink": (trim(load("sink"), tail_db=-55, fade_out=0.5), LEGACY, "wav"),
    "board": (trim(load("board"), tail_db=-55, fade_out=0.3), BIG, "ogg"),
    "pistol": (drive(trim(cut("powder", 3.45, 4.02, 0.12), head_db=-30, tail_db=-90), 10.0), BIG, "wav"),
    "sword_swing": (trim(load("swing")), MED, "wav"),
    "sword_clash": (trim(load("clash")), MED, "wav"),
    "sword_hit": (mix([(0, 1.0, P("slice")), (0.05, 0.8, P("punch"))]), MED, "wav"),
    "hurt": (trim(cut("grunts", 29.76, 30.45)), MED, "wav"),
    "death": (trim(cut("grunts", 35.85, 37.50, 0.1)), MED, "wav"),
    "stealth_kill": (mix([(0, 0.5, P("draw")), (0.32, 1.0, P("slice2")), (0.62, 0.6, P("soft0"))]), MED, "wav"),
    "alert": (trim(load("arr")), MED, "wav"),
    "chest_open": (mix([(0, 0.7, P("latch")), (0.2, 1.0, P("dooropen"))]), MED, "wav"),
    "reload": (mix([(0, 0.8, P("mclick")), (0.42, 1.0, P("latch"))]), (-4.0, -17.0), "wav"),
    "footstep1": (trim(load("step1")), SMALL, "wav"),
    "footstep2": (trim(load("step2")), SMALL, "wav"),
    "footstep3": (trim(load("step3")), SMALL, "wav"),
    "jump_land": (mix([(0, 1.0, P("soft3")), (0.0, 0.7, P("step4"))]), (-4.0, -14.0), "wav"),
    "climb": (trim(load("creak")), SMALL, "wav"),
    "sail": (mix([(0, 1.0, P("cloth1")), (0.5, 0.8, P("cloth2")), (0.85, 0.7, P("cloth3"))]), (-4.0, -17.0), "wav"),
}

def write_ogg(path, y, q):
    with sf.SoundFile(path, "w", samplerate=SR, channels=1 if y.ndim == 1 else y.shape[1],
                      format="OGG", subtype="VORBIS", compression_level=1.0 - q) as f:
        for i in range(0, len(y), SR):
            f.write(y[i:i + SR])

os.makedirs(OUT, exist_ok=True)
for name, (x, (pk, ld), ext) in fx.items():
    y = level(x, pk, ld)
    path = os.path.join(OUT, name + "." + ext)
    if ext == "wav": sf.write(path, y, SR, subtype="PCM_16")
    else: write_ogg(path, y, 0.4)
    print(f"{name:13s} {ext} {len(y)/SR:6.2f}s peak {db(np.abs(y).max()):6.1f} loud {loud(y):6.1f} rms {db(np.sqrt((y**2).mean())):6.1f} {os.path.getsize(path)/1024:7.0f} KB")

y = ocean()
sf.write(os.path.join(OUT, "ocean.wav"), y, SR, subtype="PCM_16")
d = np.abs(np.diff(y)); wrap = abs(y[0] - y[-1])
print(f"ocean         wav {len(y)/SR:6.2f}s peak {db(np.abs(y).max()):6.1f} loud {loud(y):6.1f} rms {db(np.sqrt((y**2).mean())):6.1f} | wrap-step {wrap:.5f} vs median-step {np.median(d):.5f} p99 {np.percentile(d,99):.5f}")

for key, name in (("m_sea", "music_sea"), ("m_combat", "music_combat"), ("m_town", "music_town")):
    x = load(key, mono=False)
    m = x.mean(axis=1); r = np.sqrt((m ** 2).mean())
    g = min(-18.5 - db(r), -1.0 - db(np.abs(x).max()))
    y = x * lin(g)
    path = os.path.join(OUT, name + ".ogg"); write_ogg(path, y, 0.45)
    s = SR
    print(f"{name:13s} ogg {len(y)/SR:6.2f}s ch{y.shape[1]} gain {g:+.1f} peak {db(np.abs(y).max()):6.1f} rms {db(r)+g:6.1f} head1s {db(np.sqrt((m[:s]**2).mean()))+g:6.1f} tail1s {db(np.sqrt((m[-s:]**2).mean()))+g:6.1f} last50ms {db(np.sqrt((m[-s//20:]**2).mean()))+g:6.1f} {os.path.getsize(path)/1024:7.0f} KB")
