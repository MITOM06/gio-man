"""Dựng âm nền theo vùng + nhạc mới cho Gió Mặn từ các file CC0 đã tải (xem licenses/audio-SOURCES.md).

Chạy (cần numpy + soundfile, libsndfile có MP3 và Vorbis):
    python3 -I tools/build_ambience.py <thư mục file gốc> <thư mục audio của dự án>

Tên file gốc cần có trong thư mục nguồn (giữ nguyên tên khi tải từ OpenGameArt):
    crowd_shouting_0.ogg, Forest_Ambience.mp3, birds-isaiah658_0.ogg, crickets_1.mp3,
    croak_01_0.mp3, croak_03.mp3, tree_creak_0.ogg, park_river.wav (park_ambience_river.wav),
    bubbles-loop1-amp.wav, gull1..4.wav ("Seagull Ambient 1..4.wav"), bell_ding3.wav,
    "Exploration Theme.ogg", deep_sea.mp3, "drunken sailor.wav", pirate_ship_in_game.ogg
và <audio>/ocean.wav của dự án.
"""
import os
import sys

import numpy as np
import soundfile as sf

SRC, OUT = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])


def load(name, mono=False):
    path = name if os.path.isabs(name) else os.path.join(SRC, name)
    d, sr = sf.read(path, always_2d=True, dtype="float64")
    if mono:
        d = d.mean(axis=1, keepdims=True)
    elif d.shape[1] == 1:
        d = np.repeat(d, 2, axis=1)
    return d, sr


def resample(d, sr, to):
    if sr == to:
        return d
    n = int(round(len(d) * to / sr))
    x = np.linspace(0, len(d) - 1, n)
    return np.stack([np.interp(x, np.arange(len(d)), d[:, c]) for c in range(d.shape[1])], axis=1)


def lowpass(d, sr, hz):
    a = 1.0 - np.exp(-2.0 * np.pi * hz / sr)
    out = np.empty_like(d)
    y = np.zeros(d.shape[1])
    for i in range(len(d)):
        y += a * (d[i] - y)
        out[i] = y
    return out


def lowpass_fft(d, sr, hz):
    """Lọc thông thấp bằng FFT (nhanh với file dài)."""
    out = np.empty_like(d)
    f = np.fft.rfftfreq(len(d), 1.0 / sr)
    g = 1.0 / (1.0 + (f / hz) ** 4)
    for c in range(d.shape[1]):
        out[:, c] = np.fft.irfft(np.fft.rfft(d[:, c]) * g, n=len(d))
    return out


def rms_db(d):
    return 20 * np.log10(np.sqrt(np.mean(d ** 2)) + 1e-12)


def norm_rms(d, target_db, peak_db=-1.0):
    g = 10 ** ((target_db - rms_db(d)) / 20)
    d = d * g
    pk = np.max(np.abs(d))
    lim = 10 ** (peak_db / 20)
    if pk > lim:
        d = d * (lim / pk)
    return d


def norm_peak(d, peak_db):
    return d * (10 ** (peak_db / 20) / (np.max(np.abs(d)) + 1e-12))


def loopify(d, sr, xfade=1.5):
    """Trộn đuôi vào đầu để lặp không nghe chỗ nối."""
    n = int(xfade * sr)
    n = min(n, len(d) // 3)
    head, body, tail = d[:n], d[n:-n] if n else d, d[-n:]
    k = np.linspace(0, 1, n)[:, None]
    mixed = tail * (1 - k) + head * k
    return np.concatenate([mixed, body], axis=0)


def tile(d, seconds, sr):
    reps = int(np.ceil(seconds * sr / len(d))) + 1
    return np.concatenate([d] * reps, axis=0)[: int(seconds * sr)]


def fade(d, sr, fin=0.01, fout=0.05):
    a, b = int(fin * sr), int(fout * sr)
    if a:
        d[:a] *= np.linspace(0, 1, a)[:, None]
    if b:
        d[-b:] *= np.linspace(1, 0, b)[:, None]
    return d


def trim(d, thresh_db=-50):
    t = 10 ** (thresh_db / 20)
    idx = np.where(np.max(np.abs(d), axis=1) > t)[0]
    if len(idx) == 0:
        return d
    return d[idx[0]: idx[-1] + 1]


def save_ogg(name, d, sr, q=0.4):
    """Ghi Ogg Vorbis theo từng khối 5 giây (ghi một lần cả bài dài làm libsndfile bị lỗi)."""
    path = os.path.join(OUT, name + ".ogg")
    d = np.clip(d, -1, 1)
    with sf.SoundFile(path, "w", sr, d.shape[1], format="OGG", subtype="VORBIS") as f:
        for i in range(0, len(d), sr * 5):
            f.write(d[i:i + sr * 5])
    return path


def save_wav(name, d, sr):
    path = os.path.join(OUT, name + ".wav")
    sf.write(path, np.clip(d, -1, 1), sr, subtype="PCM_16")
    return path


def report(path):
    i = sf.info(path)
    d, _ = sf.read(path, always_2d=True)
    print("%-26s %6.1fs %5d Hz %d ch  rms %.1f dB  peak %.1f dB  %5.0f KB" % (
        os.path.basename(path), i.duration, i.samplerate, i.channels, rms_db(d),
        20 * np.log10(np.max(np.abs(d)) + 1e-12), os.path.getsize(path) / 1024))


SR = 44100
made = []

# --- Âm nền lặp (stereo) ---
d, sr = load("crowd_shouting_0.ogg")
d = lowpass_fft(resample(d, sr, SR), SR, 3500)          # bớt chói, như vọng từ xa
made.append(save_ogg("amb_town", norm_rms(loopify(d, SR, 2.0), -24), SR))

f, sr = load("Forest_Ambience.mp3")
f = resample(f, sr, SR)
b, sr2 = load("birds-isaiah658_0.ogg")
b = tile(loopify(resample(b, sr2, SR), SR, 1.0), len(f) / SR, SR)
mix = norm_rms(f, -32) + norm_rms(b, -30)
made.append(save_ogg("amb_forest", norm_rms(loopify(mix, SR, 2.0), -27), SR))

c, sr = load("crickets_1.mp3")
c = loopify(resample(c, sr, SR), SR, 1.0)
c = tile(c, len(c) * 3 / SR, SR)
made.append(save_ogg("amb_night", norm_rms(c, -28), SR))

r, sr = load("park_river.wav")
r = resample(r[: int(40 * sr)], sr, SR)
o, sr3 = load(os.path.join(OUT, "ocean.wav"))
o = tile(resample(o, sr3, SR), len(r) / SR, SR)
hold = lowpass_fft(norm_rms(r, -30) + norm_rms(o, -26), SR, 380)   # nước vỗ mạn, nghe qua vỏ gỗ
made.append(save_ogg("amb_hold", norm_rms(loopify(hold, SR, 2.0), -27), SR))

bub, sr = load("bubbles-loop1-amp.wav")
bub = resample(bub, sr, SR)
rumble = lowpass_fft(tile(o, 24.0, SR), SR, 160)
bub_t = tile(bub, 24.0, SR) * np.clip(np.sin(np.linspace(0, 9 * np.pi, int(24 * SR)))[:, None] * 1.4 - 0.4, 0, 1)
under = norm_rms(rumble, -26) + norm_rms(bub_t, -34)
made.append(save_ogg("amb_underwater", norm_rms(loopify(under, SR, 2.0), -25), SR))

# --- Âm một lần (mono) ---
cr, sr = load("tree_creak_0.ogg", mono=True)
cr = resample(cr, sr, SR)
half = len(cr) // 2
made.append(save_wav("creak1", fade(norm_peak(trim(cr[:half]), -6), SR), SR))
made.append(save_wav("creak2", fade(norm_peak(trim(cr[half:]), -6), SR), SR))
for i, n in enumerate(["gull1.wav", "gull2.wav", "gull3.wav", "gull4.wav"]):
    g, sr = load(n, mono=True)
    made.append(save_wav("gull%d" % (i + 1), fade(norm_peak(trim(resample(g, sr, SR)), -4), SR), SR))
for i, n in enumerate(["croak_01_0.mp3", "croak_03.mp3"]):
    g, sr = load(n, mono=True)
    made.append(save_wav("frog%d" % (i + 1), fade(norm_peak(trim(resample(g, sr, SR), -60), -6), SR), SR))
bl, sr = load("bell_ding3.wav", mono=True)
bl = resample(bl, sr, int(SR * 1.5))                   # hạ tông ~ 7 cung: chuông cảng trầm
made.append(save_wav("bell", fade(norm_peak(trim(bl), -6), SR, 0.002, 0.3), SR))

# --- Nhạc ---
m, sr = load("Exploration Theme.ogg")
made.append(save_ogg("music_island", norm_rms(resample(m, sr, SR), -19), SR, 0.3))
m, sr = load("deep_sea.mp3")
made.append(save_ogg("music_dive", norm_rms(resample(m, sr, SR), -19), SR, 0.3))
m, sr = load("drunken sailor.wav")
made.append(save_ogg("music_shanty", norm_rms(resample(m, sr, SR), -19), SR, 0.3))
m, sr = load("pirate_ship_in_game.ogg")
made.append(save_ogg("music_sea2", norm_rms(resample(m, sr, SR), -19), SR, 0.3))

for p in made:
    report(p)
