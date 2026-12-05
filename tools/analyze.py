#!/usr/bin/env python3
# Analyse a raw ADC capture: int16 samples (adc-snap output, or .npy).
# usage: analyze.py file fs_hz bits [fullscale_dbm]
import sys
import numpy as np

fn, fs, bits = sys.argv[1], float(sys.argv[2]), int(sys.argv[3])
fs_dbm = float(sys.argv[4]) if len(sys.argv) > 4 else None
x = (np.load(fn) if fn.endswith(".npy") else np.fromfile(fn, dtype="<i2")).astype(np.int16)
code = x.astype(np.int64) & ((1 << bits) - 1)
x = x.astype(np.float64)
N = len(x); FS = 2 ** (bits - 1)

med = np.median(x); d = x - med
print("N %d  median %.0f  MAD %.1f  rms %.2f LSB  min %d  max %d" % (N, med, np.median(np.abs(d)), x.std(), x.min(), x.max()))

w = np.blackman(N)
X = np.fft.rfft((x - x.mean()) * w) / (w.sum() / 2) / FS
P = 20 * np.log10(np.abs(X) + 1e-20); fr = np.fft.rfftfreq(N, 1 / fs)
enbw = fs / N * 1.73
k0 = int(np.argmax(P[8:])) + 8
tone = P[k0] > -40
pw = np.abs(X) ** 2
mask = np.ones(len(P), bool); mask[:8] = False
if tone:
    for h in range(1, 8):
        fh = (h * fr[k0]) % fs; fh = fs - fh if fh > fs / 2 else fh
        kh = int(round(fh / fs * N)); mask[max(kh - 8, 0):kh + 9] = False
noise_dens = 10 * np.log10(pw[mask].mean() / enbw)  # dBFS/Hz re full-scale sine power
print("noise density %.1f dBFS/Hz%s" % (noise_dens, "  (= %.1f dBm/Hz, %.1f dBm in 500 Hz)" % (noise_dens + fs_dbm, noise_dens + fs_dbm + 27) if fs_dbm is not None else ""))
if tone:
    sig = pw[k0 - 8:k0 + 9].sum()
    nz = pw[mask].sum() * len(P) / mask.sum()
    print("tone %.4f MHz  %.1f dBFS  SNR %.1f dB" % (fr[k0] / 1e6, 10 * np.log10(sig / 1.73), 10 * np.log10(sig / nz)))
spur = np.argsort(P * mask - 1e3 * (~mask))[::-1]; sp = []
for k in spur:
    if all(abs(k - j) > 10 for j in sp): sp.append(k)
    if len(sp) == 6: break
print("largest spurs: " + ", ".join("%.3f MHz %.1f dBFS" % (fr[k] / 1e6, P[k]) for k in sorted(sp)))

print("bit   ones%  toggle%  corr-with-MSB")
B = np.array([(code >> k) & 1 for k in range(bits)], float)
for k in range(bits - 1, -1, -1):
    c = np.corrcoef(B[k], B[bits - 1])[0, 1] if B[k].std() > 0 and B[bits - 1].std() > 0 else float("nan")
    print("D%-3d %6.1f  %6.1f   %+.2f" % (k, 100 * B[k].mean(), 100 * np.mean(B[k, 1:] != B[k, :-1]), c))

if not tone:
    lo, hi = np.percentile(x, [0.5, 99.5])
    h = np.bincount((x[(x >= lo) & (x <= hi)] - lo).astype(int))
    hs = np.convolve(h, np.ones(9) / 9, mode="same")
    m = hs > 20
    print("histogram roughness (rms of count / smoothed - 1): %.2f  (Poisson alone ~ %.2f)" %
          (np.sqrt(np.mean((h[m] / hs[m] - 1) ** 2)), np.sqrt(np.mean(1 / hs[m]))))

tog = np.array([bin(int(v)).count("1") for v in (code[1:] ^ code[:-1])])
dev = np.abs(d[1:])
print("deviation vs number of bits that toggled k samples earlier:")
for k in range(0, 7):
    a = dev[k:]; b = tog[:len(tog) - k]
    print("  lag %d: corr %+.3f" % (k, np.corrcoef(a, b)[0, 1]))
