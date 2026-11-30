# Nguồn giọng hô (`audio/voice/`)

Các khẩu lệnh được **tạo bằng máy** bằng [Piper](https://github.com/OHF-Voice/piper1-gpl) với giọng
`vi_VN-vais1000-medium` (https://huggingface.co/rhasspy/piper-voices, thư mục `vi/vi_VN/vais1000/medium`),
rồi xử lý (hạ giọng, nén, vọng) bằng `tools/build_voice.py`.

**Ghi công bắt buộc (CC BY 4.0):**

- Dữ liệu giọng: *VAIS-1000: Vietnamese Speech Synthesis Corpus*, IEEE DataPort,
  https://ieee-dataport.org/documents/vais-1000-vietnamese-speech-synthesis-corpus —
  giấy phép [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Đã sửa đổi: tạo câu mới và xử lý âm thanh.
- Model được tinh chỉnh từ một giọng tiếng Anh huấn luyện trên *Hi-Fi TTS* (CC BY 4.0).

Đây là ngoại lệ duy nhất so với quy tắc "asset chỉ CC0", do chủ dự án chọn ngày 29/11.
Chuông báo chiến đấu (`audio/combat_bell.wav`) do `tools/build_voice.py` tự tổng hợp.

## Giọng hô tiếng Anh (`audio/voice/en/`)

Tạo bằng Piper với giọng `en_US-joe-medium` (https://huggingface.co/rhasspy/piper-voices, thư mục `en/en_US/joe/medium`),
xử lý cùng cách bằng `tools/build_voice.py --lang en`.

- Dữ liệu giọng: OHF-Voice voice-datasets, **CC0** (https://github.com/OHF-Voice/voice-datasets).
- Model gốc để tinh chỉnh: `rdh` (nl_BE), **CC0**.

Không cần ghi công; ghi lại để biết nguồn.
