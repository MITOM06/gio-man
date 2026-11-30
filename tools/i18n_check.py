"""Kiểm bản dịch: tìm chuỗi tiếng Việt (có dấu) trong scripts/*.gd chưa có msgid trong i18n/*.po.
    python3 tools/i18n_check.py [file.gd ...]
In ra từng chuỗi còn thiếu (file:dòng). Chuỗi trong dòng chú thích bị bỏ qua.
Chuỗi không cần dịch (key nội bộ, tên riêng) thêm "# no-tr" ở cuối dòng.
"""
import glob, re, sys

_LOW = "àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ"
VI = re.compile("[" + _LOW + _LOW.upper() + "]")
STR = re.compile(r'"((?:[^"\\]|\\.)*)"')

def po_ids():
    ids = set()
    for p in glob.glob("i18n/*.po"):
        cur = None
        for line in open(p, encoding="utf-8"):
            if line.startswith("msgid "):
                cur = line[6:].strip()[1:-1]
            elif line.startswith('"') and cur is not None and cur != "":
                cur += line.strip()[1:-1]
            elif line.startswith("msgstr"):
                if cur:
                    ids.add(cur)
                cur = None
    return ids

def main():
    ids = po_ids()
    files = sys.argv[1:] or sorted(glob.glob("scripts/*.gd"))
    missing = 0
    for f in files:
        for n, line in enumerate(open(f, encoding="utf-8"), 1):
            code = line.split("#", 1)[0] if not line.lstrip().startswith("#") else ""
            if "no-tr" in line or not code.strip():
                continue
            for m in STR.finditer(line):
                s = m.group(1)
                if VI.search(s) and s not in ids:
                    print(f"{f}:{n}: {s}")
                    missing += 1
    print(f"MISSING {missing}")

main()
