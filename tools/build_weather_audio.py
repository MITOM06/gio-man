import sys, numpy as np, soundfile as sf
src, out = sys.argv[1], sys.argv[2]
def mono(x): return x.mean(1) if x.ndim > 1 else x
def norm(y, peak_db=-1.0):
    return y / (np.abs(y).max() + 1e-9) * 10 ** (peak_db / 20)
def fade(y, sr, fi, fo):
    n = len(y); a = np.ones(n)
    i = int(sr*fi); o = int(sr*fo)
    if i: a[:i] = np.linspace(0, 1, i)
    if o: a[-o:] = np.minimum(a[-o:], np.linspace(1, 0, o))
    return y * a
def resample(y, f):
    idx = np.arange(0, len(y) - 1, f)
    return np.interp(idx, np.arange(len(y)), y)
x, sr = sf.read(src + "/rainthunder.ogg", always_2d=True); m = mono(x)
t1 = m[int(21.4*sr):int(31.0*sr)]
sf.write(out + "/thunder1.wav", norm(fade(t1, sr, 0.04, 2.0), -1.0).astype(np.float32), sr, subtype="PCM_16")
t2 = resample(m[int(24.2*sr):int(32.0*sr)], 0.82)  # trầm hơn, xa hơn
sf.write(out + "/thunder2.wav", norm(fade(t2, sr, 0.3, 2.0), -3.0).astype(np.float32), sr, subtype="PCM_16")
w, sw = sf.read(src + "/wind.wav", always_2d=True); w = mono(w)
xf = int(sw * 1.2)
seg = w
outw = seg.copy()
for k in range(3):
    s2 = resample(seg, [0.93, 1.07, 0.97][k])
    r = np.linspace(0, 1, xf)
    outw = np.concatenate([outw[:-xf], outw[-xf:] * (1 - r) + s2[:xf] * r, s2[xf:]])
# nối vòng: trộn đuôi vào đầu
r = np.linspace(0, 1, xf)
head = outw[:xf] * r + outw[-xf:] * (1 - r)
loop = np.concatenate([head, outw[xf:-xf]])
sf.write(out + "/wind.wav", norm(loop, -4.0).astype(np.float32), sw, subtype="PCM_16")
print("thunder1", len(t1)/sr, "thunder2", len(t2)/sr, "wind", len(loop)/sw)
