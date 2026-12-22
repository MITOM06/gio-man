"""Sinh âm thanh DỰ PHÒNG cho game bằng tổng hợp số (không dùng file của ai khác).

Âm thanh chính thức trong audio/ giờ là bản thu thật giấy phép CC0 (xem
licenses/audio-SOURCES.md). Script này chỉ ghi file CÒN THIẾU; thêm --force nếu
thật sự muốn ghi đè bản CC0 bằng bản tổng hợp.
Chạy: python3 tools/make_audio.py <thư mục audio> [--force]"""
import math, os, random, struct, sys, wave

SR = 22050
random.seed(7)

def save(path, samples):
    peak = max(1e-6, max(abs(x) for x in samples))
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x / peak * 0.9)) * 32767)) for x in samples))

def lowpass(xs, cutoff):
    out, y = [], 0.0
    for i, x in enumerate(xs):
        c = cutoff(i / SR) if callable(cutoff) else cutoff
        a = 1.0 - math.exp(-2 * math.pi * c / SR)
        y += a * (x - y); out.append(y)
    return out

def noise(n):
    return [random.uniform(-1, 1) for _ in range(n)]

def cannon():
    n = int(SR * 1.1)
    body = lowpass(noise(n), lambda t: 2200 * math.exp(-t * 5) + 120)
    return [body[i] * math.exp(-i / SR * 4.2) * 1.4
            + math.sin(2 * math.pi * (58 - 18 * i / n) * i / SR) * math.exp(-i / SR * 6.5) * 0.9
            for i in range(n)]

def splash():
    n = int(SR * 0.7)
    raw = noise(n)
    lp = lowpass(raw, 900)
    hi = [raw[i] - lp[i] for i in range(n)]
    hi = lowpass(hi, 5000)
    return [hi[i] * min(1, i / (SR * 0.02)) * math.exp(-i / SR * 5.5) for i in range(n)]

def hit():
    n = int(SR * 0.45)
    body = lowpass(noise(n), lambda t: 3500 * math.exp(-t * 9) + 200)
    return [body[i] * math.exp(-i / SR * 11) * 1.3
            + math.sin(2 * math.pi * 170 * i / SR) * math.exp(-i / SR * 16) * 0.6 for i in range(n)]

def coin():
    n = int(SR * 0.45)
    out = []
    for i in range(n):
        t = i / SR
        a = math.sin(2 * math.pi * 1318 * t) * math.exp(-t * 14)
        b = math.sin(2 * math.pi * 1976 * max(0, t - 0.07)) * math.exp(-max(0, t - 0.07) * 11) if t > 0.07 else 0
        out.append(a * 0.6 + b * 0.7)
    return out

def ui():
    n = int(SR * 0.07)
    return [math.sin(2 * math.pi * 620 * i / SR) * math.exp(-i / SR * 60) for i in range(n)]

def sink():
    n = int(SR * 2.6)
    rum = lowpass(noise(n), 160)
    out, ph = [], 0.0
    for i in range(n):
        t = i / SR
        ph += 2 * math.pi * (130 - 35 * t) / SR
        creak = (2 * ((ph / (2 * math.pi)) % 1) - 1) * 0.12 * (0.5 + 0.5 * math.sin(2 * math.pi * 3 * t))
        out.append((rum[i] * 2.2 + creak) * min(1, t * 4) * math.exp(-t * 0.9))
    return out

def ocean():
    n = int(SR * 10)
    base = lowpass(noise(n + SR), 520)
    base = lowpass(base, 700)
    out = []
    for i in range(n + SR):
        t = i / SR
        swell = 0.55 + 0.30 * math.sin(2 * math.pi * t / 5.0) + 0.15 * math.sin(2 * math.pi * t / 2.5 + 1.3)
        out.append(base[i] * swell)
    # Trộn 1 giây cuối vào đầu để lặp không bị khựng.
    for i in range(SR):
        k = i / SR
        out[i] = out[i] * k + out[n + i] * (1 - k)
    return out[:n]

def whistle():
    """Hai nốt huýt sáo: trầm rồi vút lên."""
    out, ph = [], 0.0
    for i in range(int(SR * 0.62)):
        t = i / SR
        f, a = (1500 + 250 * t / 0.2, min(1, t * 30, (0.2 - t) * 30)) if t < 0.2 else \
               (1700 + 900 * min(1, (t - 0.27) / 0.2), min(1, (t - 0.27) * 30, (0.62 - t) * 9))
        ph += 2 * math.pi * f / SR
        out.append(math.sin(ph) * max(0.0, a) + random.uniform(-0.03, 0.03) * max(0.0, a))
    return out

if __name__ == "__main__":
    d = sys.argv[1]
    force = "--force" in sys.argv[2:]
    for name, fn in [("cannon", cannon), ("splash", splash), ("hit", hit), ("coin", coin), ("ui", ui), ("sink", sink), ("ocean", ocean), ("whistle", whistle)]:
        samples = fn()  # luôn sinh để chuỗi ngẫu nhiên (seed 7) không đổi dù bỏ qua file
        if not force and (os.path.exists(f"{d}/{name}.wav") or os.path.exists(f"{d}/{name}.ogg")):
            print("bỏ qua (đã có)", name)
            continue
        save(f"{d}/{name}.wav", samples)
        print("ok", name)
