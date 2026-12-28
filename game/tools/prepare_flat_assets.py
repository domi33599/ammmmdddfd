#!/usr/bin/env python3
"""Turns raw generated flat art into game-ready FLAT sources (no pixelation or light here).

usage: prepare_flat_assets.py RAW_DIR GAME_DIR   (needs pillow, numpy, scipy)
Pixelation and lighting are done in the game by shaders/.
"""
import sys, json, os
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

RAW, GAME = sys.argv[1], sys.argv[2]
OUT = os.path.join(GAME, 'assets/flat')
CUST_K, HUMAN_K, PROP_K = 5, 10, 8   # source pixels per dot
# canvas (dots), character height (dots)
CUSTOMERS = {'cat': ((160, 192), 178), 'dog': ((224, 256), 198), 'fox': ((224, 256), 214),
             'rabbit': ((160, 192), 172), 'bear': ((224, 256), 212), 'deer': ((224, 256), 230)}

def load(n):
    return np.array(Image.open(f'{RAW}/{n}.png').convert('RGB')).astype(int)

def key_green(a):
    ex = a[..., 1] - np.maximum(a[..., 0], a[..., 2])
    alpha = ex < 38
    a = a.copy(); m = np.maximum(a[..., 0], a[..., 2])
    near = ndi.binary_dilation(~alpha, iterations=3)
    a[..., 1] = np.where(near, np.minimum(a[..., 1], m), a[..., 1])
    a[~alpha] = 0
    return np.dstack([a, alpha * 255]).astype(np.uint8)

def bbox(rgba, minsize=60):
    lab, n = ndi.label(rgba[..., 3] > 0)
    sizes = ndi.sum(rgba[..., 3] > 0, lab, range(1, n + 1))
    keep = np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s > minsize])
    ys, xs = np.where(keep)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1

def place(rgba, box, canvas, k, h):
    W, H = canvas[0] * k, canvas[1] * k
    s = h * k / (box[3] - box[1])
    cx = (box[0] + box[2]) / 2
    # output (x,y) -> source
    return Image.fromarray(rgba).transform((W, H), Image.AFFINE,
        (1 / s, 0, cx - W / 2 / s, 0, 1 / s, box[3] - H / s), Image.NEAREST)

for n, (canvas, h) in CUSTOMERS.items():
    box = bbox(key_green(load(n + '_neutral')))
    for e in ('neutral', 'happy', 'upset'):
        if not os.path.exists(f'{RAW}/{n}_{e}.png'): print('missing', n, e); continue
        place(key_green(load(f'{n}_{e}')), box, canvas, CUST_K, h).save(f'{OUT}/customers/{n}_{e}.png', optimize=True)

# Eye boxes in dots of the final 24x32 sprite, used by the shader for blinking.
EYES = {'humans_a': [[[8.6, 10.7, 10.0, 13.9], [14.4, 10.7, 15.7, 13.9]], [[8.8, 10.3, 10.2, 13.4], [14.5, 10.3, 15.9, 13.4]],
                     [[8.4, 10.5, 9.8, 13.8], [14.2, 10.5, 15.7, 13.8]], [[8.9, 11.4, 10.2, 14.6], [14.5, 11.4, 15.9, 14.6]], None],
        'humans_b': [[[8.6, 11.4, 10.1, 14.6], [14.6, 11.4, 16.1, 14.6]], [[7.5, 11.1, 9.0, 14.3], [13.4, 10.7, 15.2, 14.3]],
                     [[8.2, 10.9, 9.7, 14.1], [14.4, 10.9, 15.8, 14.1]], None, [[6.8, 11.8, 8.1, 14.9], [12.7, 11.8, 14.1, 14.9]]]}
# These two were measured on the sheet instead (x0, x1, x2, x3, y0, y1).
SHEET_EYES = {('humans_a', 4): (1883, 1914, 2011, 2041, 239, 308), ('humans_b', 3): (1438, 1468, 1563, 1593, 248, 314)}
hpath = os.path.join(GAME, 'data/humans.json'); hdoc = json.load(open(hpath)); idx = 0
for sheet, boxes in EYES.items():
    im = key_green(load(sheet)); W = im.shape[1]
    fill = (im[..., 3] > 0).sum(0)
    cuts = [0]
    for i in range(1, 5):   # neighbours may touch: cut at the emptiest column
        c = i * W // 5; r = W // 14
        cuts.append(c - r + int(np.argmin(fill[c - r:c + r])))
    cuts.append(W)
    for i, e in enumerate(boxes):
        c = im[:, cuts[i]:cuts[i + 1]].copy()
        lab, n = ndi.label(c[..., 3] > 0); big = 1 + int(np.argmax(ndi.sum(c[..., 3] > 0, lab, range(1, n + 1))))
        c[lab != big] = 0
        x0, y0, x1, y1 = bbox(c)
        s = min(31 * HUMAN_K / (y1 - y0), 24 * HUMAN_K / (x1 - x0))
        ox = 12 * HUMAN_K - (x0 + x1) / 2 * s; oy = 32 * HUMAN_K - y1 * s
        fx = lambda x: round(((x - cuts[i]) * s + ox) / HUMAN_K, 1); fy = lambda y: round((y * s + oy) / HUMAN_K, 1)
        h = hdoc['appearances'][idx]; idx += 1
        e = e or SHEET_EYES[(sheet, i)]
        h['eyes'] = e if len(e) == 2 else [[fx(e[0]), fy(e[4]), fx(e[1]), fy(e[5])], [fx(e[2]), fy(e[4]), fx(e[3]), fy(e[5])]]
        Image.fromarray(c).transform((24 * HUMAN_K, 32 * HUMAN_K), Image.AFFINE,
            (1 / s, 0, -ox / s, 0, 1 / s, -oy / s), Image.NEAREST).save(f'{OUT}/humans/{h["id"]}.png', optimize=True)
json.dump(hdoc, open(hpath, 'w'), ensure_ascii=False, indent=1)

im = key_green(load('props')); H, W = im.shape[:2]
for i, n in enumerate(['coin', 'lens', 'xylophone', 'crate', 'ledger', 'tag', 'sign', 'box']):
    r, c = divmod(i, 4)
    cell = im[r * H // 2:(r + 1) * H // 2, c * W // 4:(c + 1) * W // 4]
    x0, y0, x1, y1 = bbox(cell, 400); cell = cell[y0:y1, x0:x1]; k = 32 * PROP_K
    s = 31 * PROP_K / max(cell.shape[:2])
    ox, oy = (k - cell.shape[1] * s) / 2, (k - cell.shape[0] * s) / 2
    Image.fromarray(cell).transform((k, k), Image.AFFINE, (1 / s, 0, -ox / s, 0, 1 / s, -oy / s), Image.NEAREST).save(f'{OUT}/props/{n}.png', optimize=True)

def fit(rgba): return Image.fromarray(rgba).resize((1920, 1080), Image.NEAREST)
a = load('bg'); mag = (np.minimum(a[..., 0], a[..., 2]) - a[..., 1]) > 70
b = np.dstack([a, (~mag) * 255]).astype(np.uint8); b[mag] = 0
fit(b).save(f'{OUT}/scene/shop.png', optimize=True)
lab, n = ndi.label(np.array(fit(b))[..., 3] == 0)
print('windows', [(o[1].start, o[0].start, o[1].stop, o[0].stop) for i, o in enumerate(ndi.find_objects(lab)) if (lab[o] == i + 1).sum() > 5000])

a = load('city'); sky = (a[..., 1] - np.maximum(a[..., 0], a[..., 2])) > 70
yel = (np.minimum(a[..., 0], a[..., 1]) - a[..., 2] > 50) & (a[..., 0] > 215) & (a[..., 1] > 190)
yel = ndi.binary_dilation(ndi.binary_opening(yel), np.ones((3, 3)))
# neon: strongly saturated shapes. Lettering inside a sign belongs to that sign.
sat = (a.max(-1) - a.min(-1) > 105) & ~sky & ~yel
signs, n = ndi.label(ndi.binary_dilation(sat, iterations=5))
for i, o in enumerate(ndi.find_objects(signs)):
    part = signs[o] == i + 1
    signs[o][ndi.binary_fill_holes(part) & (signs[o] == 0)] = i + 1
neon_id = np.random.default_rng(3).integers(90, 255, n + 1); neon_id[0] = 0
big = np.isin(signs, [i + 1 for i, o in enumerate(ndi.find_objects(signs)) if o[1].stop - o[1].start > 80 and o[0].stop - o[0].start > 80])
letters = yel & big
neon = neon_id[signs] * (sat | letters)
lab, n = ndi.label(yel & ~letters); rnd = np.random.default_rng(7).integers(30, 255, n + 1); rnd[0] = 0

def skyline(img, empty):
    """The wall hides the middle, so each window gets its own half of the panorama."""
    W, H, y = 1200, 675, 77 * 3
    small = Image.fromarray(img.astype(np.uint8)).resize((W, H), Image.NEAREST)
    out = Image.new(small.mode, (1920, 1080), empty)
    out.paste(small.crop((0, 0, 915, H)), (45, y)); out.paste(small.crop((285, 0, W, H)), (960, y))
    return out
grey = lambda m: np.repeat(m[..., None], 3, 2)
b = np.dstack([a, (~sky) * 255]); b[sky] = 0
skyline(b, (0, 0, 0, 0)).save(f'{OUT}/scene/city.png', optimize=True)
skyline(grey(rnd[lab]), 0).save(f'{OUT}/scene/city_windows.png', optimize=True)
skyline(grey(neon), 0).save(f'{OUT}/scene/city_neon.png', optimize=True)

a = load('counter'); g = a[..., 1] - np.maximum(a[..., 0], a[..., 2]) > 38
top = int(np.argmax((~g).mean(1) > .95)); im = Image.fromarray(a.astype(np.uint8))
H = a.shape[0]; u = (H - top)
# deepen the tabletop so the humans can stand on it: outline / top / trim / planks
parts = [(top, top + 6, 6), (top + 8, top + 72, 162), (top + 73, top + 108, 33), (top + 112, H, 123)]
out = Image.new('RGB', (1920, 324)); y = 0
for t, bt, h in parts:
    out.paste(im.crop((0, t, im.width, bt)).resize((1920, h), Image.NEAREST), (0, y)); y += h
out.save(f'{OUT}/scene/counter.png', optimize=True)
