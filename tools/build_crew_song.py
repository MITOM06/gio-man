"""Dựng bài hò của thuỷ thủ (audio/crew_song.ogg) từ hai bản thu CC0 của cùng một tác giả: bản có lời và bản không lời.

Trừ bản không lời ra khỏi bản có lời để còn riêng giọng hát, rồi chép thành nhiều giọng lệch nhau chút ít: đoạn đầu một
người hát, hai người hát đệm; điệp khúc cả nhóm hùa vào. Chạy trong một venv có numpy, soundfile:
    python -I tools/build_crew_song.py <rocky.mp3 có lời> <rocky_i.mp3 không lời> <thư mục repo>
Nguồn và giấy phép: licenses/audio-SOURCES.md.
"""
import os
import sys

import numpy as np
import soundfile as sf

SR = 44100
LAG = 15120          # bản có lời chậm hơn bản không lời chừng này mẫu (0,343 s)
CHORUS = 24.3        # giây bắt đầu điệp khúc
END = 36.2
N, H = 4096, 1024
WIN = np.hanning(N + 1)[:N]


def resample(x, s0, s1):
    if s0 == s1:
        return x
    n = int(round(len(x) * s1 / s0))
    f = np.fft.rfft(x, axis=0)
    g = np.zeros((n // 2 + 1,) + x.shape[1:], complex)
    k = min(len(g), len(f))
    g[:k] = f[:k]
    return np.fft.irfft(g, n, axis=0) * n / len(x)


def stft(x):
    x = np.pad(x, (N, N))
    return np.array([np.fft.rfft(WIN * x[i:i + N]) for i in range(0, len(x) - N, H)])


def istft(frames, n):
    out = np.zeros(n + 3 * N)
    w = np.zeros_like(out)
    for i, f in enumerate(frames):
        out[i * H:i * H + N] += WIN * np.fft.irfft(f, N)
        w[i * H:i * H + N] += WIN ** 2
    return (out / np.maximum(w, 1e-3))[N:N + n]


def smooth(x, k, ax):
    c = np.cumsum(np.concatenate([np.zeros_like(np.take(x, [0], ax)), x], ax), ax)
    n = x.shape[ax]
    return np.take(c, np.clip(np.arange(n) + k + 1, 0, n), ax) - np.take(c, np.clip(np.arange(n) - k, 0, n), ax)


def voice_only(full, inst):
    b = np.zeros_like(full)
    m = min(len(full) - LAG, len(inst))
    b[LAG:LAG + m] = inst[:m]
    out = []
    for ch in range(2):
        x, y = stft(full[:, ch]), stft(b[:, ch])
        gain = smooth(smooth(x * np.conj(y), 86, 0), 6, 1) / (smooth(smooth(np.abs(y) ** 2, 86, 0), 6, 1) + 1e-9)
        r = x - gain * y
        pr, pn = np.abs(r) ** 2, 0.25 * np.abs(gain * y) ** 2
        out.append(istft(r * (pr / (pr + pn + 1e-12)) ** 0.8, len(full)))
    return np.mean(out, 0)


def eq(x, fn):
    f = np.fft.rfft(x)
    return np.fft.irfft(f * fn(np.fft.rfftfreq(len(x), 1 / SR)), len(x))


def walk(n, step_s, rng):
    """Đường ngẫu nhiên trơn trong -1..1, đổi hướng mỗi step_s giây."""
    k = int(n / (step_s * SR)) + 3
    p = rng.uniform(-1, 1, k)
    t = np.arange(n) / (step_s * SR)
    i = t.astype(int)
    u = t - i
    u = u * u * (3 - 2 * u)
    return p[i] * (1 - u) + p[i + 1] * u


def singer(x, rng, late_ms, wander_ms, tilt):
    """Một người hát khác: trễ nhịp chút ít, cao độ trôi nhẹ (trễ thay đổi dần), màu giọng tối hoặc sáng hơn."""
    d = (late_ms + wander_ms * walk(len(x), 0.9, rng)) * SR / 1000.0
    pos = np.arange(len(x)) - np.maximum(d, 0.0)
    y = np.interp(pos, np.arange(len(x)), x, left=0.0)
    y *= 1.0 + 0.18 * walk(len(x), 1.7, rng)
    return eq(y, lambda f: (np.maximum(f, 60.0) / 700.0) ** tilt)


def main():
    full, s0 = sf.read(sys.argv[1], always_2d=True)
    inst, s1 = sf.read(sys.argv[2], always_2d=True)
    v = voice_only(resample(full, s0, SR), resample(inst, s1, SR))[:int(END * SR)]
    v = eq(v, lambda f: 1 / (1 + (110 / np.maximum(f, 1)) ** 6) / (1 + (f / 9000.0) ** 4))
    v /= np.sqrt((v ** 2).mean())
    rng = np.random.default_rng(1716)
    t = np.arange(len(v)) / SR
    join = np.clip((t - (CHORUS - 0.25)) / 0.3, 0, 1)
    mix = v * 1.0
    for late, wander, tilt, verse, chorus in [(34, 9, -0.22, 0.20, 0.75), (52, 11, 0.12, 0.14, 0.62), (21, 8, -0.38, 0.0, 0.70),
                                              (68, 13, 0.02, 0.0, 0.55), (43, 10, -0.12, 0.0, 0.55)]:
        mix = mix + singer(v, rng, late, wander, tilt) * (verse + (chorus - verse) * join)
    mix /= np.where(t < CHORUS, 1.0, 1.0) * np.sqrt((mix ** 2).mean())
    mix = np.tanh(mix * 10 ** (-16 / 20) * 1.3) / 1.3
    f = int(0.05 * SR)
    mix[:f] *= np.linspace(0, 1, f)
    f = int(0.6 * SR)
    mix[-f:] *= np.linspace(1, 0, f)
    path = os.path.join(sys.argv[3], "audio", "crew_song.ogg")
    with sf.SoundFile(path, "w", SR, 1, format="OGG", subtype="VORBIS") as o:
        for i in range(0, len(mix), SR):       # ghi từng khúc: libsndfile hỏng khi đưa cả bài dài vào một lần
            o.write(mix[i:i + SR])
    print("%s %.1f s, rms %.1f dB, đỉnh %.2f, %d KB" % (path, len(mix) / SR, 20 * np.log10(np.sqrt((mix ** 2).mean())), np.abs(mix).max(), os.path.getsize(path) / 1024))


if __name__ == "__main__":
    main()
