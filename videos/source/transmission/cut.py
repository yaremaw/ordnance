"""Joins the pictures of film.gd into the video. python cut.py FOLDER_WITH_PICTURES OUT.mp4"""
import glob, json, subprocess, sys, wave
from pathlib import Path

import imageio_ffmpeg
import numpy as np
from PIL import Image

src, out = Path(sys.argv[1]), sys.argv[2]
root = Path(__file__).resolve().parents[3]
FPS, W, H, RATE = 30, 1080, 1920, 32000
log = json.loads((src / "log.json").read_text())[:450]   # 15 s
N = len(log)
FF = imageio_ffmpeg.get_ffmpeg_exe()

# ---- sound: engine and tracks of the game follow the tank in the picture
def load(n):
    w = wave.open(str(root / "assets/audio" / (n + ".wav")))
    return np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float32) / 32768


total = int(N / FPS * RATE)
t = np.arange(total) / RATE * FPS


def curve(f, soft=3):
    v = np.array([f(e) for e in log], np.float32)
    v = np.convolve(np.pad(v, soft, mode="edge"), np.ones(2 * soft + 1) / (2 * soft + 1), "valid")
    return np.interp(t, np.arange(N), v)


def loop(name, pitch, vol):
    s = load(name)
    p = np.cumsum(pitch) % (len(s) - 1)
    i = p.astype(int)
    return (s[i] * (1 - p + i) + s[i + 1] * (p - i)) * vol


mix = loop("engine_heavy", curve(lambda e: (0.55 + 0.95 * (e["rpm"] - 800) / 1200) * (0.5 + 0.5 * e["slow"])), curve(lambda e: 0.34 + 0.3 * e["load"]))
mix += loop("tracks", curve(lambda e: (0.45 + abs(e["v"]) * 0.075) * (0.5 + 0.5 * e["slow"])), curve(lambda e: min(1, abs(e["v"]) / 9 + 0.3 * e["shot"].startswith("a_turn")) * 0.5))


def put(sound, frame, vol, pitch=1.0):
    s = np.interp(np.arange(0, len(sound) - 1, pitch), np.arange(len(sound)), sound) * vol
    a = int(frame / FPS * RATE)
    s = s[max(0, -a):]
    a = max(0, a)
    n = min(len(s), total - a)
    mix[a:a + n] += s[:n]


rnd = np.random.default_rng(3)
L = int(0.5 * RATE)
noise = rnd.standard_normal(L)
spec, fr = np.fft.rfft(noise), np.fft.rfftfreq(L, 1 / RATE)
air = np.fft.irfft(spec * (fr / 500) / (1 + (fr / 900) ** 2.4), L)
x = np.linspace(0, 1, L)
whoosh = (air / np.abs(air).max() * np.exp(-((x - 0.5) / 0.15) ** 2)).astype(np.float32)
y = np.arange(int(0.22 * RATE)) / RATE
thump = (np.sin(2 * np.pi * (62 * y + 2.2 * (1 - np.exp(-y * 30)))) * np.exp(-y * 20)).astype(np.float32)
cuts = [i for i in range(1, N) if log[i]["shot"] != log[i - 1]["shot"]]
whips = {"b_bumps", "a_bumps", "a_load", "both"}
for c in cuts:
    if log[c]["shot"] in whips:
        put(whoosh, c - 0.25 * FPS, 0.75)
    put(thump, c, 0.35)
for i in range(2, N):
    if log[i]["shot"] == log[i - 1]["shot"] and log[i - 1]["air"] > 0.12 and log[i]["air"] == 0:
        put(load("hit_dirt"), i, 0.9, 0.8)
        put(load("hit_metal"), i, 0.22, 0.6)
mix *= np.minimum(1, np.minimum(np.arange(total) / (0.04 * RATE), (total - np.arange(total)) / (0.3 * RATE)))
mix = np.tanh(mix * 1.1)
w = wave.open(str(src / "sound.wav"), "wb")
w.setparams((1, 2, RATE, 0, "NONE", ""))
w.writeframes((mix * 30000).astype(np.int16).tobytes())
w.close()

# ---- pictures
p = subprocess.Popen([FF, "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-i", str(src / "sound.wav"),
    "-vf", "scale=in_range=pc:out_color_matrix=bt709:out_range=tv", "-c:v", "libx264", "-preset", "slow", "-crf", "16", "-pix_fmt", "yuv420p",
    "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-af", "loudnorm=I=-15:TP=-1.5", "-ar", "48000", "-ac", "2", "-c:a", "aac", "-b:a", "192k",
    "-movflags", "+faststart", "-t", f"{N / FPS:.3f}", out], stdin=subprocess.PIPE)
for i in range(N):
    fs = sorted(glob.glob(str(src / f"f{i:04d}_*.jpg")))
    a = sum(np.asarray(Image.open(f).convert("RGB"), np.float32) for f in fs) / len(fs)
    a = (a - 110) * 1.07 + 112
    p.stdin.write(np.clip(a + 0.5, 0, 255).astype(np.uint8).tobytes())
p.stdin.close()
print("ffmpeg", p.wait(), N / FPS, "s")
