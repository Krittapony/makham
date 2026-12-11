#!/usr/bin/env python3
"""สร้าง texture (PNG) และเสียง (WAV) ของเกมป้อนข้าวมะขามเวอร์ชัน Godot

ของเดิมวาดทุกอย่างด้วย canvas และสังเคราะห์เสียงด้วย WebAudio ตอนรันเกม
ใน Godot เราอบ (bake) เป็นไฟล์ไว้ใน godot/assets แทน
จะแก้ลาย/เสียงก็แก้สคริปต์นี้แล้วรันใหม่:  python3 tools/gen_assets.py
หรือจะเปิดไฟล์ PNG ไปวาดทับเองในโปรแกรมวาดรูปก็ได้เลย
"""
import colorsys
import math
import os
import random
import wave

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'assets')
TEX = os.path.join(ROOT, 'textures')
SND = os.path.join(ROOT, 'sounds')
os.makedirs(TEX, exist_ok=True)
os.makedirs(SND, exist_ok=True)

random.seed(7)
np.random.seed(7)
rand = random.uniform


def hexrgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def hsl(h, s, l):
    r, g, b = colorsys.hls_to_rgb(h / 360, l / 100, s / 100)
    return (int(r * 255), int(g * 255), int(b * 255))


def bezier(p0, p1, p2, p3, n=24):
    pts = []
    for i in range(n + 1):
        t = i / n
        a = (1 - t) ** 3
        b = 3 * (1 - t) ** 2 * t
        c = 3 * (1 - t) * t ** 2
        d = t ** 3
        pts.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return pts


def quad(p0, p1, p2, n=20):
    pts = []
    for i in range(n + 1):
        t = i / n
        pts.append(((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0], (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]))
    return pts


def heart_poly(x, y, s):
    pts = bezier((x, y + s * 0.9), (x - s * 1.6, y - s * 0.2), (x - s * 0.6, y - s * 1.4), (x, y - s * 0.4))
    pts += bezier((x, y - s * 0.4), (x + s * 0.6, y - s * 1.4), (x + s * 1.6, y - s * 0.2), (x, y + s * 0.9))
    return pts


def over(base, layer):
    """alpha-composite RGBA layer over RGB(A) numpy float image"""
    a = layer[..., 3:4]
    base[..., :3] = base[..., :3] * (1 - a) + layer[..., :3] * a
    return base


def save_rgb(arr, name, roll=0):
    img = np.clip(arr[..., :3], 0, 255).astype(np.uint8)
    if roll:
        img = np.roll(img, roll, axis=1)
    Image.fromarray(img, 'RGB').save(os.path.join(TEX, name))


def fur_noise(draw, w, h, n=3000):
    for _ in range(n):
        x, y = rand(0, w), rand(0, h)
        col = (255, 250, 240, 18) if random.random() < 0.5 else (40, 30, 20, 20)
        draw.rectangle([x, y, x + 1.5, y + 4], fill=col)


def soft_blob(arr, x, y, rx, ry, rgb, wrap_w):
    h, w = arr.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    for off in (0, -wrap_w, wrap_w):
        d = np.sqrt(((xx - x - off) / rx) ** 2 + ((yy - y) / ry) ** 2)
        a = np.clip((1 - d) / 0.4, 0, 1)[..., None]
        layer = np.concatenate([np.broadcast_to(np.array(rgb, np.float32), (h, w, 3)), a], axis=2)
        over(arr, layer)


def pil_layer(w, h, fn):
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im, 'RGBA')
    fn(d)
    return np.asarray(im).astype(np.float32) / np.array([1, 1, 1, 255], np.float32)


def rgb_canvas(w, h, fn):
    """วาดแบบผสมสี (alpha blend) บนพื้นทึบ"""
    im = Image.new('RGB', (w, h))
    fn(ImageDraw.Draw(im, 'RGBA'))
    return np.asarray(im).astype(np.float32)


# ---------------------------------------------------------------- textures
def wood():
    w = h = 512
    im = Image.new('RGB', (w, h))
    d = ImageDraw.Draw(im, 'RGBA')
    n, ph = 8, h / 8
    for i in range(n):
        d.rectangle([0, i * ph, w, (i + 1) * ph], fill=hsl(30 + rand(-3, 3), 56 + rand(-5, 5), 64 + rand(-4, 4)))
        for _ in range(7):
            y = i * ph + rand(6, ph - 6)
            pts = bezier((0, y), (w * 0.33, y + rand(-5, 5)), (w * 0.66, y + rand(-5, 5)), (w, y))
            d.line(pts, fill=(150, 95, 45, int(255 * rand(0.06, 0.14))), width=max(1, int(rand(1, 2.5))))
        d.rectangle([0, i * ph, w, i * ph + 2], fill=(110, 65, 30, 71))
        x = rand(40, w - 40)
        d.rectangle([x, i * ph, x + 2, (i + 1) * ph], fill=(110, 65, 30, 71))
    im.save(os.path.join(TEX, 'wood.png'))


def wall():
    w = h = 256
    im = Image.new('RGB', (w, h), hexrgb('#fff4e8'))
    d = ImageDraw.Draw(im)
    for y in range(4):
        for x in range(4):
            cx = (x * 64 + (32 if y % 2 else 0) + 32) % w
            d.polygon(heart_poly(cx, y * 64 + 32, 7), fill=hexrgb('#ffd6b3'))
    im.save(os.path.join(TEX, 'wall.png'))


def sky():
    w = h = 256
    top, bot = np.array(hexrgb('#8fd0f5'), np.float32), np.array(hexrgb('#ffe7d1'), np.float32)
    t = np.linspace(0, 1, h)[:, None, None]
    arr = np.broadcast_to(top * (1 - t) + bot * t, (h, w, 3)).copy()
    layer = pil_layer(w, h, lambda d: [d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 255, 235))
                                       for x, y, r in [(60, 80, 22), (90, 72, 28), (120, 84, 20), (180, 150, 18), (205, 142, 24), (228, 152, 16)]])
    over(arr, layer)
    save_rgb(arr, 'sky.png')


GREY, DARK, ORANGE = '#8a7c6c', '#3f342c', '#dc8f4a'
# SphereMesh ของ Godot เริ่มมุม u ต่างจาก three.js 90° → เลื่อนลายไป 1/4 รอบ
ROLL = -128


def fur_body():
    w, h = 512, 256
    arr = np.zeros((h, w, 3), np.float32) + np.array(hexrgb(GREY), np.float32)
    for _ in range(7):
        soft_blob(arr, rand(300, 450), rand(165, 240), rand(40, 70), rand(22, 38), (220, 143, 74), w)
    for _ in range(4):
        soft_blob(arr, rand(-30, 40), rand(20, 80), rand(30, 50), rand(16, 28), (220, 143, 74), w)
    # ลายเสือ (multiply)
    stripes = Image.new('L', (w, h), 255)
    sd = ImageDraw.Draw(stripes)
    for i in range(10):
        by = 14 + i * 24 + rand(-4, 4)
        prev = None
        for x in range(200, 569, 6):
            p = (x - 200) / 368
            y = by + math.sin(x * 0.04 + i * 1.7) * 6
            lw = 2 + 9 * math.sin(p * math.pi)
            if prev:
                for off in (0, -w):
                    sd.line([(prev[0] + off, prev[1]), (x + off, y)], fill=int(255 * 0x6a / 255 * 0.0 + 0x6a), width=int(lw))
                    r = lw / 2
                    sd.ellipse([x + off - r, y - r, x + off + r, y + r], fill=0x6a)
            prev = (x, y)
    sd.rectangle([377, 8, 391, h - 8], fill=0x7a)
    mul = np.asarray(stripes).astype(np.float32)[..., None] / 255.0
    arr = arr * mul
    # แถบขาว อก/ท้อง
    xs = np.arange(w) / w
    a = np.interp(xs, [0, 0.06, 0.17, 0.33, 0.43, 1], [0, 0, 1, 1, 0, 0])[None, :, None]
    arr = arr * (1 - a) + np.array(hexrgb('#f8f4ee'), np.float32) * a
    arr = over(np.concatenate([arr, np.zeros((h, w, 1), np.float32)], 2), pil_layer(w, h, lambda d: fur_noise(d, w, h)))
    save_rgb(arr, 'fur_body.png', ROLL)


def fur_head():
    w, h = 512, 256

    def draw(d):
        d.rectangle([0, 0, w, h], fill=hexrgb(GREY) + (255,))
        for y in range(h):
            b1 = 128 + math.sin(y * 0.06) * 4
            b2 = 384 + math.sin(y * 0.05) * 8
            d.rectangle([0, y, b1, y], fill=hexrgb(ORANGE) + (255,))
            d.rectangle([b2, y, w, y], fill=hexrgb(ORANGE) + (255,))
        for a, b, c, e in [(146, 34, 143, 92), (162, 30, 162, 94), (180, 36, 186, 88)]:
            d.line([(a, b), (c, e)], fill=hexrgb(DARK) + (255,), width=6)
        x = 215
        while x < 370:
            d.line(quad((x, 18), (x + 10, 60), (x + 4, 108)), fill=hexrgb(DARK) + (255,), width=8, joint='curve')
            x += 28
        for a, b, c, e in [(110, 34, 113, 90), (94, 32, 92, 86)]:
            d.line([(a, b), (c, e)], fill=(176, 98, 40, 191), width=6)
        fur_noise(d, w, h, 2500)
    save_rgb(rgb_canvas(w, h, draw), 'fur_head.png', ROLL)


def fur_leg():
    w, h = 64, 128

    def draw(d):
        d.rectangle([0, 0, w, h], fill=hexrgb(GREY) + (255,))
        for y in range(18, h - 14, 22):
            d.rectangle([0, y, w, y + 8], fill=(63, 52, 44, 217))
        fur_noise(d, w, h, 300)
    save_rgb(rgb_canvas(w, h, draw), 'fur_leg.png')


def iris():
    w = h = 128
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    r = np.clip((np.hypot(xx - 64, yy - 64) - 6) / 58, 0, 1)
    stops = [0, 0.5, 0.82, 1]
    cols = [hexrgb(c) for c in ('#f6e98a', '#ddc548', '#a99a2c', '#4f4712')]
    arr = np.stack([np.interp(r, stops, [c[i] for c in cols]) for i in range(3)], -1)

    def draw(d):
        for _ in range(110):
            a = rand(0, math.tau)
            col = (255, 250, 200, 89) if random.random() < 0.5 else (110, 90, 20, 89)
            d.line([(64 + math.cos(a) * 12, 64 + math.sin(a) * 12), (64 + math.cos(a) * 60, 64 + math.sin(a) * 60)], fill=col, width=1)
    arr = over(np.concatenate([arr, np.zeros((h, w, 1), np.float32)], 2), pil_layer(w, h, draw))
    save_rgb(arr, 'iris.png')


def normal_from_height(hgt, strength, name):
    gx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * strength
    gy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * strength
    n = np.stack([-gx, gy, np.ones_like(hgt)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), 'RGB').save(os.path.join(TEX, name))


def fur_normal():
    w = h = 256
    im = Image.new('L', (w, h), 128)
    d = ImageDraw.Draw(im)
    for _ in range(9000):
        x, y, l = rand(0, w), rand(0, h), rand(3, 8)
        d.line([(x, y), (x + rand(-1.5, 1.5), y + l)], fill=(200 if random.random() < 0.5 else 56), width=1)
    normal_from_height(np.asarray(im).astype(np.float32) / 255, 1.6, 'fur_normal.png')


def kibble_normal():
    w = h = 64
    im = Image.new('L', (w, h), 128)
    d = ImageDraw.Draw(im)
    for _ in range(500):
        x, y, r = rand(0, w), rand(0, h), rand(0.5, 2)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(190 if random.random() < 0.5 else 66))
    normal_from_height(np.asarray(im).astype(np.float32) / 255, 2.2, 'kibble_normal.png')


# ---------------------------------------------------------------- sounds
SR = 44100


def save_wav(name, x):
    x = np.clip(x, -1, 1)
    data = (x * 32767).astype('<i2').tobytes()
    with wave.open(os.path.join(SND, name), 'wb') as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(data)


def biquad(x, kind, f0, q):
    """RBJ cookbook filter; f0 may be an array (time-varying)"""
    f0 = np.broadcast_to(np.asarray(f0, np.float64), x.shape)
    y = np.zeros_like(x)
    x1 = x2 = y1 = y2 = 0.0
    for i in range(len(x)):
        w0 = 2 * math.pi * f0[i] / SR
        al = math.sin(w0) / (2 * q)
        cw = math.cos(w0)
        if kind == 'bp':
            b0, b1, b2 = al, 0.0, -al
        else:  # low-pass
            b0, b1, b2 = (1 - cw) / 2, 1 - cw, (1 - cw) / 2
        a0, a1, a2 = 1 + al, -2 * cw, 1 - al
        yi = (b0 * x[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1, y2, y1 = x1, x[i], y1, yi
        y[i] = yi
    return y


def t_(dur):
    return np.arange(int(SR * dur)) / SR


def exp_env(n, vol, dur_to_001):
    t = np.arange(n) / SR
    return vol * np.power(0.001 / max(vol, 1e-6), np.clip(t / dur_to_001, 0, 1)) * (t <= dur_to_001)


def noise_hit(freq, q, vol, dur):
    n = int(SR * (dur + 0.02))
    x = np.random.uniform(-1, 1, n)
    return biquad(x, 'bp', freq, q) * exp_env(n, vol, dur)


def mix(*parts):
    n = max(len(p) for _, p in parts)
    out = np.zeros(n)
    for off, p in parts:
        o = int(off * SR)
        if o + len(p) > len(out):
            out = np.pad(out, (0, o + len(p) - len(out)))
        out[o:o + len(p)] += p
    return out


def tone(f0, f1, dur, typ='sine', vol=0.2):
    t = t_(dur + 0.02)
    f = f0 * np.power(f1 / f0, np.clip(t / dur, 0, 1))
    ph = np.cumsum(2 * math.pi * f / SR)
    if typ == 'sine':
        w = np.sin(ph)
    elif typ == 'triangle':
        w = 2 / math.pi * np.arcsin(np.sin(ph))
    else:
        w = 2 * ((ph / (2 * math.pi)) % 1) - 1
    return w * exp_env(len(t), vol, dur)


def meow_one(seed, dur, base, bright):
    """เมี้ยวแบบ formant: เสียงจากลำคอ (ฮาร์มอนิก) ผ่านช่องปากที่เปลี่ยนรูปจาก ม → เอ → อ → ว"""
    rng = np.random.default_rng(seed)
    t = t_(dur)
    u = t / dur
    # ระดับเสียง: ขึ้นตอน "เมี้ย" แล้วตกตอน "ว" + สั่นเล็กน้อย
    f0 = base * np.interp(u, [0, 0.12, 0.45, 1.0], [0.78, 1.12, 1.22, 0.8])
    f0 *= 1 + 0.015 * np.sin(2 * math.pi * 5.5 * t) + 0.006 * np.cumsum(rng.normal(0, 1, len(t))) / np.sqrt(len(t))
    ph = np.cumsum(2 * math.pi * f0 / SR)
    # ช่องปาก (formant): ปิด (ม) → อี/เอ → อ → อู (ว)
    F = [np.interp(u, [0, 0.12, 0.45, 0.8, 1], [380, 750, 980, 680, 450]),
         np.interp(u, [0, 0.12, 0.45, 0.8, 1], [1300, 2200 * bright, 1750, 1150, 900]),
         np.full(len(t), 3100.0)]
    B = [130.0, 190.0, 320.0]
    A = [1.0, 0.7, 0.25]
    x = np.zeros(len(t))
    for k in range(1, 40):
        fk = k * f0
        amp = np.zeros(len(t))
        for Fi, Bi, Ai in zip(F, B, A):
            amp += Ai / (1 + ((fk - Fi) / Bi) ** 2)
        amp *= (fk < 9000) / k ** 0.6
        x += amp * np.sin(k * ph)
    # ลมหายใจปน + เสียงขึ้นจมูกตอนต้น
    breath = biquad(rng.uniform(-1, 1, len(t)), 'bp', 2400, 0.8) * 0.06
    nasal = np.interp(u, [0, 0.1, 0.16, 1], [0.45, 0.45, 1, 1])
    env = np.interp(u, [0, 0.05, 0.15, 0.7, 1], [0, 0.55, 1, 0.85, 0])
    y = (x * nasal + breath) * env
    return y / np.max(np.abs(y)) * 0.8


def meows():
    for i, (dur, base, bright) in enumerate([(0.72, 620, 1.0), (0.58, 700, 1.1), (0.85, 560, 0.92)]):
        save_wav(f'meow_{i}.wav', meow_one(10 + i, dur, base, bright))


def sounds():
    for i in range(4):   # ชามเซรามิก
        n = int(SR * 0.1)
        o = np.sin(2 * math.pi * rand(2600, 3800) * np.arange(n) / SR) * exp_env(n, 0.25 * 0.6, 0.09)
        save_wav(f'tick_bowl_{i}.wav', mix((0, o), (0, noise_hit(rand(3500, 5000), 8, 0.6, 0.03))) * 2.2)
    for i in range(3):
        save_wav(f'tick_kib_{i}.wav', noise_hit(rand(2200, 3200), 5, 0.5, 0.025) * 2.2)
        save_wav(f'tick_floor_{i}.wav', noise_hit(rand(1200, 1800), 3, 0.55, 0.035) * 2.2)
    save_wav('crunch.wav', mix(*[(i * 0.045 + rand(0, 0.02), noise_hit(rand(1100, 2200), 1.2, 0.35, 0.045)) for i in range(3)]) * 2.5)
    meows()
    # ครืดด (purr)
    t = t_(2.0)
    x = biquad(np.random.uniform(-1, 1, len(t)), 'lp', 220, 0.7)
    am = 0.5 * np.sin(2 * math.pi * 24 * t)
    env = np.interp(t, [0, 0.2, 1.6, 2.0], [0, 2.5, 2.5, 0])
    save_wav('purr.wav', x * am * env * 1.4)
    save_wav('squeak.wav', mix((0, tone(2600, 3500, 0.07, 'sine', 0.14)), (0.09, tone(3200, 2500, 0.08, 'sine', 0.12))) * 2.5)
    save_wav('boing.wav', tone(200, 520, 0.16, 'sine', 0.25) * 2.5)
    save_wav('combo.wav', tone(520, 900, 0.12, 'triangle', 0.15) * 3)
    save_wav('chime.wav', mix(*[(i * 0.08, tone(f, f * 1.01, 0.4, 'triangle', 0.16)) for i, f in enumerate([523, 659, 784, 1047, 1319])]) * 2.2)
    save_wav('collect.wav', tone(700, 1400, 0.12, 'triangle', 0.15) * 3)
    save_wav('scratch.wav', mix((0, noise_hit(3800, 1.4, 0.55, 0.16)), (0.05, noise_hit(2600, 1.2, 0.45, 0.16)), (0.1, noise_hit(3200, 1.3, 0.4, 0.14))) * 1.6)


if __name__ == '__main__':
    wood(); wall(); sky(); fur_body(); fur_head(); fur_leg(); iris(); fur_normal(); kibble_normal()
    sounds()
    print('done ->', os.path.normpath(ROOT))
