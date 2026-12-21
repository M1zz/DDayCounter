#!/usr/bin/env python3
"""앱 클립 카드 그림(1800×1200, 글자 없음) — 앱 아이콘의 밤하늘 · 달력 카드 · 초승달 · 별을 넓게 펼쳤다.
카드 옆에 링크로 건너간 같은 날의 카드를 두어 '가족에게 보내는 날' 을 그린다.
다시 그리려면: python3 docs/app-clip/make-card.py"""
from pathlib import Path
from PIL import Image, ImageDraw

W, H, S = 1800, 1200, 2
OUT = Path(__file__).with_name("card.png")
top, bottom = (39, 53, 138), (18, 26, 78)        # 아이콘 바탕 (display-p3 값을 그대로)
paper, red, ring, moon = (251, 246, 234), (232, 91, 85), (58, 46, 42), (255, 210, 94)

img = Image.new("RGB", (W * S, H * S))
d = ImageDraw.Draw(img)
for y in range(H * S):
    t = y / (H * S)
    d.line([(0, y), (W * S, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))

def p(x, y): return (round(x * S), round(y * S))

for x, y, r in [(170, 180, 8), (1620, 150, 7), (1700, 620, 8), (120, 760, 7), (1560, 1060, 9), (260, 1080, 6), (900, 110, 6)]:
    d.ellipse([p(x - r, y - r), p(x + r, y + r)], fill=(214, 218, 236))

def calendar(cx, cy, size, with_moon, alpha=255):
    """아이콘의 달력 카드: 크림색 종이, 빨간 머리, 고리 둘, 가운데 초승달"""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    c = ImageDraw.Draw(layer)
    k = size / 520
    x0, y0 = cx - size / 2, cy - size / 2
    q = lambda x, y: p(x0 + x * k, y0 + y * k)
    c.rounded_rectangle([q(0, 0), q(520, 520)], radius=92 * k * S, fill=paper + (alpha,))
    c.rounded_rectangle([q(0, 0), q(520, 184)], radius=92 * k * S, fill=red + (alpha,))
    c.rectangle([q(0, 92), q(520, 128)], fill=red + (alpha,))
    c.rectangle([q(0, 128), q(520, 184)], fill=paper + (alpha,))
    for rx in (120, 366):
        c.rounded_rectangle([q(rx, -40), q(rx + 34, 56)], radius=17 * k * S, fill=ring + (alpha,))
    if with_moon:
        m = Image.new("L", img.size, 0)
        md = ImageDraw.Draw(m)
        mx, my, r1 = x0 + 248 * k, y0 + 348 * k, 130 * k
        md.ellipse([p(mx - r1, my - r1), p(mx + r1, my + r1)], fill=255)
        ox, oy, r2 = mx + 62 * k, my - 44 * k, 112 * k
        md.ellipse([p(ox - r2, oy - r2), p(ox + r2, oy + r2)], fill=0)
        layer.paste(moon + (alpha,), mask=m)
    img.paste(layer, (0, 0), layer)

calendar(1260, 660, 420, True)            # 링크로 건너간 같은 날
calendar(640, 600, 560, True)             # 보낸 날

# 두 카드 사이의 점 세 개 — 건너가는 길
for x in (950, 985, 1020):
    d.ellipse([p(x - 9, 660 - 9), p(x + 9, 660 + 9)], fill=moon)

img.resize((W, H), Image.LANCZOS).save(OUT)
print(OUT)
