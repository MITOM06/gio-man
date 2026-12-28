"""Tạo khẩu lệnh hô (giọng Piper) và chuông tàu báo chiến đấu.

Chạy trong một venv có piper-tts (>= 1.5), numpy, soundfile (cần Python <= 3.13):
    python -I tools/build_voice.py <vi_VN-vais1000-medium.onnx> <thư mục repo>            # tiếng Việt -> audio/voice/
    python -I tools/build_voice.py <en_US-joe-medium.onnx> <thư mục repo> --lang en       # tiếng Anh  -> audio/voice/en/
Model tải ở https://huggingface.co/rhasspy/piper-voices (vi/vi_VN/vais1000/medium, en/en_US/joe/medium); không đưa vào repo.
Giấy phép giọng: licenses/voice-SOURCES.md.
"""
import io
import os
import sys
import wave

import numpy as np
import soundfile as sf
from piper import PiperVoice, SynthesisConfig

LINES = {
    "sail_full": "Căng buồm! Hết cỡ!",
    "sail_half": "Nửa buồm!",
    "sail_down": "Hạ buồm!",
    "anchor_up": "Nhổ neo!",
    "anchor_down": "Thả neo!",
    "fire_left": "Mạn trái! Khai hỏa!",
    "fire_right": "Mạn phải! Khai hỏa!",
    "fire_chase": "Súng mũi! Bắn!",
    "mortar": "Pháo cối! Bắn!",
    "combat_on": "Báo động! Tất cả vào vị trí chiến đấu!",
    "combat_off": "Hết báo động! Nghỉ tay!",
    "boarding": "Áp mạn! Xung phong!",
    "fire": "Cháy! Dập lửa mau!",
    "leak": "Thủng mạn! Bịt lại ngay!",
    "surrender": "Chúng đầu hàng rồi!",
    "sunk": "Tàu địch chìm rồi!",
    "helm": "Rõ! Để tôi cầm lái!",
    "hit": "Trúng đạn! Giữ vững!",
    "need_combat": "Chưa vào vị trí chiến đấu!",
    "course": "Rõ! Theo hải trình!",
    "arrive": "Đã tới nơi! Thả neo!",
    "brace": "Cúi xuống! Nấp!",
    "ammo_round": "Nạp đạn tròn!",
    "ammo_chain": "Nạp đạn xích!",
    "ammo_heavy": "Nạp đạn nặng!",
    "barrel": "Thả thùng thuốc nổ!",
    "spout": "Vòi rồng! Tránh xa ra!",
    "rogue": "Sóng lớn! Quay mũi đón sóng!",
    "jump": "Nhảy! Nhảy xuống mau!",
    "order_follow": "Theo sau tôi!",
    "order_hold": "Đứng yên tại chỗ!",
    "order_attack": "Đánh chỗ kia!",
    "order_scatter": "Tản ra, chạy đi!",
    "order_boat": "Rút về xuồng!",
    "order_guard": "Bảo vệ thuyền trưởng!",
    "order_spread": "Chia ra! Giữ lấy các ngả!",
    "order_ambush": "Rón rén thôi! Nấp hai bên, chờ lệnh tôi!",
    "order_strike": "Xông lên!",
    "order_target": "Hạ tên kia cho tôi!",
    "order_ship": "Rút về tàu!",
}


# Cùng bộ key với LINES; giọng en_US-joe (CC0).
LINES_EN = {
    "sail_full": "Full sail! Let her run!",
    "sail_half": "Half sail!",
    "sail_down": "Strike the sails!",
    "anchor_up": "Weigh anchor!",
    "anchor_down": "Drop anchor!",
    "fire_left": "Port broadside! Fire!",
    "fire_right": "Starboard broadside! Fire!",
    "fire_chase": "Bow chasers! Fire!",
    "mortar": "Mortar! Fire!",
    "combat_on": "Beat to quarters! All hands to battle stations!",
    "combat_off": "Stand down! Rest easy, lads!",
    "boarding": "Prepare to board! Charge!",
    "fire": "Fire on deck! Put it out!",
    "leak": "We're holed! Plug that leak!",
    "surrender": "They've struck their colors!",
    "sunk": "Enemy ship's going down!",
    "helm": "Aye! I have the helm!",
    "hit": "We're hit! Hold steady!",
    "need_combat": "We're not at battle stations!",
    "course": "Aye! Setting course!",
    "arrive": "We've arrived! Drop anchor!",
    "brace": "Get down! Take cover!",
    "ammo_round": "Load round shot!",
    "ammo_chain": "Load chain shot!",
    "ammo_heavy": "Load heavy shot!",
    "barrel": "Drop the powder keg!",
    "spout": "Waterspout! Steer clear!",
    "rogue": "Rogue wave! Bow into the wave!",
    "jump": "Jump! Over the side!",
    "order_follow": "Fall in behind me!",
    "order_hold": "Hold your ground!",
    "order_attack": "Attack over there!",
    "order_scatter": "Scatter! Run for it!",
    "order_boat": "Back to the boats!",
    "order_guard": "Guard your captain!",
    "order_spread": "Split up! Hold every side!",
    "order_ambush": "Quietly now! Hide on both sides and wait for my word!",
    "order_strike": "Charge!",
    "order_target": "Take that one down!",
    "order_ship": "Back to the ship!",
}

HUSHED = {"order_ambush"}


def resample(x: np.ndarray, factor: float) -> np.ndarray:
    """factor < 1: kéo dài và hạ giọng."""
    n = int(len(x) / factor)
    return np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)


def hush(x: np.ndarray, sr: int) -> np.ndarray:
    """Ra lệnh khẽ (lúc rón rén): trầm, nhỏ, không gào, không vọng."""
    x = resample(x / (np.max(np.abs(x)) + 1e-9), 0.95)
    x = x - 0.35 * np.concatenate(([0.0], x[:-1]))
    x = np.tanh(x * 1.5)
    return 0.5 * x / (np.max(np.abs(x)) + 1e-9)


def shout(x: np.ndarray, sr: int) -> np.ndarray:
    x = x / (np.max(np.abs(x)) + 1e-9)
    x = resample(x, 0.93)                                   # trầm và dày hơn một chút
    x = x - 0.55 * np.concatenate(([0.0], x[:-1]))          # nhấn tiếng cao: xuyên qua tiếng sóng
    x = x / (np.max(np.abs(x)) + 1e-9)
    x = np.tanh(x * 3.2) / np.tanh(3.2)                     # ép to, hơi vỡ như gào
    out = np.zeros(len(x) + int(0.25 * sr))
    out[: len(x)] += x
    for delay, gain in ((0.055, 0.22), (0.130, 0.10)):       # vọng lại từ buồm và mạn tàu
        d = int(delay * sr)
        out[d : d + len(x)] += x * gain
    return 0.92 * out / (np.max(np.abs(out)) + 1e-9)


def ship_bell(sr: int = 44100) -> np.ndarray:
    """Chuông tàu đổ ba hồi đôi."""
    total = int(sr * 4.2)
    out = np.zeros(total)
    partials = ((0.50, 0.30, 1.3), (1.0, 1.0, 1.5), (1.19, 0.45, 2.2), (1.50, 0.35, 2.8),
                (2.0, 0.55, 3.2), (2.66, 0.28, 4.5), (3.01, 0.20, 5.5), (4.10, 0.12, 7.0))
    base = 690.0
    rng = np.random.default_rng(7)
    for k, at in enumerate((0.0, 0.26, 0.86, 1.12, 1.72, 1.98)):
        i0 = int(at * sr)
        t = np.arange(total - i0) / sr
        tone = np.zeros_like(t)
        for ratio, amp, decay in partials:
            f = base * ratio * (1.0 + 0.0015 * (k % 2))
            tone += amp * np.sin(2 * np.pi * f * t + rng.random() * 6.28) * np.exp(-t * decay)
        clang = rng.standard_normal(len(t)) * np.exp(-t * 260.0) * 0.9     # tiếng quả lắc đập
        out[i0:] += (tone + clang) * (1.0 if k % 2 == 0 else 0.8)
    return 0.9 * out / np.max(np.abs(out))


def main() -> None:
    model, repo = sys.argv[1], sys.argv[2]
    voice = PiperVoice.load(model)
    en = "--lang" in sys.argv and sys.argv[sys.argv.index("--lang") + 1] == "en"
    lines = LINES_EN if en else LINES
    out_dir = os.path.join(repo, "audio", "voice", "en") if en else os.path.join(repo, "audio", "voice")
    os.makedirs(out_dir, exist_ok=True)
    cfg = SynthesisConfig(length_scale=0.86, noise_scale=0.55, noise_w_scale=0.35)
    for key, text in lines.items():
        # Piper sinh mỗi lần mỗi khác: chỉ tạo câu còn thiếu (thêm --all để làm lại hết).
        if "--all" not in sys.argv and os.path.exists(os.path.join(out_dir, key + ".wav")):
            continue
        buf = io.BytesIO()
        with wave.open(buf, "wb") as w:
            voice.synthesize_wav(text, w, syn_config=cfg)
        buf.seek(0)
        x, sr = sf.read(buf)
        y = (hush if key in HUSHED else shout)(np.asarray(x, dtype=np.float64), sr)
        sf.write(os.path.join(out_dir, key + ".wav"), y, sr, subtype="PCM_16")
        print(f"{key:12s} {len(y) / sr:4.2f}s rms={np.sqrt(np.mean(y * y)):.2f}  {text}")
    bell = ship_bell()
    if "--all" in sys.argv or not os.path.exists(os.path.join(repo, "audio", "combat_bell.wav")):
        sf.write(os.path.join(repo, "audio", "combat_bell.wav"), bell, 44100, subtype="PCM_16")
    print(f"combat_bell  {len(bell) / 44100:4.2f}s")


if __name__ == "__main__":
    main()
