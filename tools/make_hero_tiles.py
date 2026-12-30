#!/usr/bin/env python3
"""トップの冒頭の図（static/img/hero-tiles.svg）を作る。ふだんは実行しなくてよい（図を変えたいときだけ）。

周波数が上がっていく信号を離散ウェーブレット変換（Daubechies，4タップ）し，
係数の大きさを，時間（横）と周波数（縦，上が高い）のタイルの色の濃さで表す。左側は文章の邪魔にならないよう薄くする。
使い方： python3 tools/make_hero_tiles.py   （numpy が必要）
"""
from pathlib import Path
import numpy as np

N = 1024
t = np.arange(N) / N
x = (np.cos(2*np.pi*(8*t + 150*t**3)) * np.exp(-((t - .62)/.42)**4)
     + .8*np.cos(2*np.pi*12*t) * np.exp(-((t - .8)/.22)**2)
     + .9*np.cos(2*np.pi*200*t) * np.exp(-((t - .45)/.04)**2))

r = 3**.5
h = np.array([1 + r, 3 + r, 3 - r, 1 - r]) / (4*2**.5)   # 低域フィルタ
g = h[::-1] * [1, -1, 1, -1]                             # 高域フィルタ
a, details = x, []
for _ in range(6):
    n = len(a)
    i = (2*np.arange(n//2)[:, None] + np.arange(4)) % n
    details.append(np.abs((a[i]*g).sum(1)))
    a = (a[i]*h).sum(1)

PALE, DEEP = (0xe3, 0xea, 0xf1), (0x5d, 0x86, 0xad)      # いちばん淡い色（#e3eaf1）と濃い色（#5d86ad）
W, H = 720, 240
rows = details[1:]                                       # いちばん細かい段は省く
rh = H / len(rows)
out = []
for k, d in enumerate(rows):
    if len(d) > 64:                                      # 細かすぎる段は 64 個にまとめる
        d = d.reshape(64, -1).max(1)
    m = len(d)
    w = W / m
    d = (d / d.max())**.8 * (1 - .06*k)
    for i, v in enumerate(d):
        f = np.clip(((i + .5)/m - .12) / .68, 0, 1)      # 左ほど薄く
        q = f*f*(3 - 2*f)
        s = .04 + .96*v
        # 係数が小さいほど淡い水色にする（青を透かして重ねると，生成りの地と混ざって緑や灰色に濁るため）
        c = "#%02x%02x%02x" % tuple(round(lo + (hi - lo)*s) for lo, hi in zip(PALE, DEEP))
        if q > .02:
            out.append(f'<rect x="{i*w + .75:.2f}" y="{k*rh + .75:.2f}" width="{w - 1.5:.2f}" height="{rh - 1.5:.2f}" fill="{c}" opacity="{q:.2f}"/>')

p = Path(__file__).resolve().parent.parent / "static/img/hero-tiles.svg"
p.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" preserveAspectRatio="none">'
             + "".join(out) + "</svg>\n", encoding="utf-8")
print(p, p.stat().st_size, "バイト")
