"""Room noise: pink-ish noise at about -52 dBFS, a little hum, added to the rendered WAV (mono, 44.1 kHz). usage: noise.py in.wav out.wav seed"""
import sys, numpy as np, soundfile as sf
x, sr = sf.read(sys.argv[1])
if x.ndim > 1: x = x.mean(axis=1)
rng = np.random.default_rng(int(sys.argv[3]))
white = rng.standard_normal(len(x))
pink = np.convolve(white, np.exp(-np.arange(64) / 12.0), mode="same")
pink /= np.abs(pink).max()
t = np.arange(len(x)) / sr
y = x / max(1e-9, np.abs(x).max()) * 0.8 + 10 ** (-52 / 20) * pink + 10 ** (-60 / 20) * np.sin(2 * np.pi * 50 * t)
sf.write(sys.argv[2], y.astype(np.float32), sr)
