"""In cấu trúc một mô hình đã tải: python3 -I tools/nature/info.py <mã> ..."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *
for n in sys.argv[1:]:
    g = Gltf(n)
    print("==", n)
    for i, m in enumerate(g.j["materials"]):
        d = g.mat_info(i)
        print("  mat", i, d["name"], d["alpha"], os.path.basename(d["color"] or "-"), os.path.basename(d["normal"] or "-"))
    for nm, parts in g.nodes():
        for mi, v, nr, uv, f in parts:
            print("  node %-28s mat %d v=%d f=%d  min %s max %s uv %s..%s" % (nm, mi, len(v), len(f), v.min(0).round(2), v.max(0).round(2), uv.min(0).round(2), uv.max(0).round(2)))
