# /// script
# dependencies = ["numpy"]
# ///
"""Animated rounded camera frame: a Tokyo Night gradient running around the border, with alpha (VP9 WebM).
Run: uv run cam-frame-anim.py OUT.webm"""
import subprocess, sys
import numpy as np

W, H = 820, 1080            # half of the camera size after Crop/Pad (1640x2160): 4x cheaper to decode
R, B = 65, 10              # outer corner radius, border width
FPS, PERIOD, TURNS = 30, 8, 4   # seconds per turn, turns in the file
COLORS = ["#0db9d7", "#7aa2f7", "#bb9af7", "#f7768e", "#ff9e64", "#f7768e", "#bb9af7", "#7aa2f7"]

# Alpha: antialiased ring between the outer edge and B pixels inside it.
y, x = np.mgrid[0:H, 0:W].astype(np.float32)
px, py = x + .5 - W / 2, y + .5 - H / 2
qx, qy = np.abs(px) - (W / 2 - R), np.abs(py) - (H / 2 - R)
d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - R
alpha = (np.clip(.5 - d, 0, 1) - np.clip(.5 - (d + B), 0, 1)) * 255

# Position along the perimeter for every direction, so the colors run at an even speed.
t = np.linspace(-np.pi, np.pi, 20001)
c, s = np.cos(t), np.sin(t)
lo, hi = np.zeros_like(t), np.full_like(t, np.hypot(W, H))
for _ in range(40):
    m = (lo + hi) / 2
    ax, ay = np.abs(m * c) - (W / 2 - R), np.abs(m * s) - (H / 2 - R)
    dd = np.hypot(np.maximum(ax, 0), np.maximum(ay, 0)) + np.minimum(np.maximum(ax, ay), 0) - R + B / 2
    lo, hi = np.where(dd < 0, m, lo), np.where(dd < 0, hi, m)
arc = np.concatenate([[0], np.cumsum(np.hypot(np.diff(lo * c), np.diff(lo * s)))])
pos = np.interp(np.arctan2(py, px), t, arc / arc[-1])

N = 4096
rgb = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in COLORS + COLORS[:1]], float)
u = np.arange(N) / N * len(COLORS)
lut = np.stack([np.interp(u, range(len(rgb)), rgb[:, k]) for k in range(3)], 1)
lut = np.concatenate([lut, np.full((N, 1), 255)], 1).round().astype(np.uint8)
idx = (pos * N).astype(np.int32)
# Outside the ring (plus a margin against color bleed) a constant color: invisible, and much cheaper to decode.
hidden = (d > 16) | (d < -B - 16)
a8 = alpha.round().astype(np.uint8)

ff = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgba", "-s", f"{W}x{H}",
    "-r", str(FPS), "-i", "-", "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuva420p",
    "-c:v", "libvpx-vp9", "-crf", "24", "-b:v", "0", "-row-mt", "1", "-cpu-used", "4", "-tile-columns", "2",
    "-auto-alt-ref", "0", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
    "-color_range", "tv", sys.argv[1]], stdin=subprocess.PIPE)
n = FPS * PERIOD
for f in range(n * TURNS):
    frame = lut[(idx - (f % n) * N // n) % N]
    frame[hidden] = lut[0]
    frame[..., 3] = a8
    ff.stdin.write(frame.tobytes())
ff.stdin.close()
sys.exit(ff.wait())
