"""Kiểu dáng: mỗi kiểu = một tổ hợp món đồ dựng sẵn thành một lưới. Màu, vải, mũ, tóc chọn lúc chạy (scripts/human_look.gd)."""
import numpy as np
import do, phu, than
from do import May, doc

# tên → (giới, món, phụ kiện, chân, dáng người dùng được)
D3 = ("m_thuong", "m_gay", "m_vam")
D4 = D3 + ("m_bung",)
D5 = D4 + ("m_gia",)
KIEU = {
    "tt_xan": ("m", ["so_mi_xan", "quan_ong"], ["dai"], "tran", D5 + ("m_tre",)),
    "tt_ho": ("m", ["so_mi_ho", "quan_ong"], ["khan_that"], "giay", D3),
    "tt_ngan": ("m", ["so_mi", "ao_ngan", "quan_dai"], ["khan_co", "dai"], "giay", D3),
    "tt_gile": ("m", ["so_mi_ho_xan", "ghi_le_mo", "quan_tum", "tat"], ["dai"], "giay", D5),
    "dan_gile": ("m", ["so_mi", "ghi_le", "quan_tum", "tat"], ["khan_co"], "giay", D5),
    "dan_ao": ("m", ["so_mi_xan", "quan_tum", "tat"], ["dai"], "giay", D5 + ("m_tre",)),
    "tho": ("m", ["so_mi_xan", "quan_dai"], ["yem_da"], "bot_tron", ("m_thuong", "m_vam", "m_bung")),
    "dan_khoac": ("m", ["so_mi", "ghi_le", "khoac_dan", "quan_tum", "tat"], ["ca_vat"], "giay", D5),
    "linh": ("m", ["so_mi", "ghi_le", "khoac_linh", "quan_tum", "tat"], ["ca_vat", "hai_day"], "giay", D3),
    "ngu_lam": ("m", ["so_mi", "ghi_le", "khoac_linh", "quan_tum"], ["ca_vat", "mot_day", "cau_vai"], "bot_tron", D3),
    "si_quan": ("m", ["so_mi", "ghi_le", "khoac_sq", "quan_tum"], ["ca_vat", "khan_that_ngoai", "cau_vai"], "bot_tron", D4),
    "thong_doc": ("m", ["so_mi", "ghi_le", "khoac_sq", "quan_tum", "tat"], ["ca_vat", "cau_vai"], "giay", ("m_thuong", "m_bung", "m_gia")),
    "cuop_xan": ("m", ["so_mi_ho_xan", "quan_ong"], ["khan_that", "day_kiem"], "tran", D4),
    "cuop_gile": ("m", ["so_mi_ho", "ghi_le_mo", "quan_tum"], ["khan_that", "day_kiem"], "bot", D3),
    "cuop_tran": ("m", ["ghi_le_mo", "quan_ong"], ["khan_that"], "tran", D4),
    "cuop_khoac": ("m", ["so_mi_ho", "khoac_dan", "quan_tum"], ["khan_that", "day_kiem"], "bot", D4),
    "cuop_ngan": ("m", ["so_mi_ho", "ao_ngan", "quan_dai"], ["khan_that", "khan_co"], "giay", D3),
    "truong": ("m", ["so_mi_ho", "ghi_le_mo", "khoac_sq", "quan_tum"], ["khan_that", "day_kiem"], "bot", ("m_thuong", "m_vam", "m_gay")),
    "long": ("m", ["ao_long", "quan_long"], ["dai"], "bot_tron", ("m_thuong", "m_vam", "m_gia")),
    "nu_dan": ("f", ["ao_lot", "yem", "vay"], ["tap_de"], "giay", ("f_thuong", "f_gay", "f_day", "f_gia")),
    "nu_khan": ("f", ["ao_lot", "yem", "vay", "khan_choang"], [], "giay", ("f_thuong", "f_gay", "f_day", "f_gia")),
    "nu_giau": ("f", ["ao_lot", "yem", "vay_rong"], ["khan_co_nu"], "giay", ("f_thuong", "f_gay", "f_day")),
    "nu_bien": ("f", ["so_mi_ho", "ghi_le_mo", "quan_tum"], ["khan_that"], "bot", ("f_thuong", "f_gay")),
    "nu_ngan": ("f", ["so_mi_ho", "ao_ngan", "quan_tum"], ["dai"], "bot", ("f_thuong", "f_gay")),
    "nu_long": ("f", ["ao_long", "quan_long"], ["dai"], "bot_tron", ("f_thuong", "f_gia")),
}


def bo_day(ten):
    """Cả bộ ở độ phân giải dày (để xem thử)."""
    g, mon, pk, chan, dg = KIEU[ten]
    s = May(g); bo = []
    for m in mon:
        bo += doc(g, m)
    bo += {"giay": lambda: phu.giay(g), "bot": lambda: phu.bot(g), "bot_tron": lambda: phu.bot(g, "tron"), "tran": lambda: []}[chan]()
    return s, bo + phu_kien(s, bo, pk)


def phu_kien(s, bo, pk):
    out = []
    for p in pk:
        if p == "khan_that_ngoai":
            q = phu.khan_that(s, bo + out)
        elif p == "khan_co_nu":
            q = []
        elif p in ("khan_that", "dai"):
            # Nằm dưới áo khoác (thắt ngoài sơ mi / ghi-lê).
            q = phu.MON_PHU[p](s, [x for x in bo if x.ten not in ("khoac", "ao_ngan", "ve", "tui", "vat_lat", "co_tayL", "co_tayR", "nut")] if any(x.ten in ("khoac",) and x.kenh == do.K["khoac"] for x in bo) and "ao_long" not in p and s.g == "m" and not any(x.ten == "vien_gau" for x in bo) else bo)
        else:
            q = phu.MON_PHU[p](s, bo + out)
        out += q
    return out


if __name__ == "__main__":
    import sys, os
    from PIL import Image
    ims = []
    for t in sys.argv[2:] or list(KIEU):
        s, bo = bo_day(t)
        p = sys.argv[1] + ".tmp.png"
        do.xem(s.g, bo, p, goc=((0.9, 1.2, 3.4), (-2.2, 1.3, -2.6)), size=(420, 780), fov=30)
        ims.append(Image.open(p).convert("RGB").copy()); os.remove(p)
        print(t, sum(len(q.m.f) for q in bo), flush=True)
    c = 4; w, h = ims[0].size
    o = Image.new("RGB", (w * c, (len(ims) + c - 1) // c * h))
    for k, i in enumerate(ims):
        o.paste(i, (k % c * w, k // c * h))
    if o.width > 2000:
        o = o.resize((2000, o.height * 2000 // o.width))
    o.save(sys.argv[1])
