"""Bakes everything ui.lua can't make itself out of the design (404.html) into assets/.
   python tools/bake.py <404.html>      needs fonttools, brotli, pillow, numpy"""
import base64, io, json, os, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
os.makedirs(OUT, exist_ok=True)
html = open(sys.argv[1], encoding="utf8").read()
woff = base64.b64decode(re.search(r"font/woff2;base64,([A-Za-z0-9+/=]+)", html).group(1))
fog = Image.open(io.BytesIO(base64.b64decode(re.search(r"image/png;base64,([A-Za-z0-9+/=]+)", html).group(1)))).convert("L")
out = lambda n: os.path.join(OUT, n)

# ---------------------------------------------------------------- fonts
# Roblox's TextSize is the height of a line, so the line is made one em high (TextSize = CSS px) with the
# letters where CSS centres them. Positions here are plain sums of advances, so kerning is folded into them:
# each letter gets the kerning it has on average with the letters that follow it in English.
FREQ = dict(zip("etaoinshrdlcumwfgypbvk", (12.7, 9.1, 8.2, 7.5, 7, 6.7, 6.3, 6.1, 6, 4.3, 4, 2.8, 2.8, 2.4, 2.4, 2.2, 2, 2, 1.9, 1.5, 1, .8)))
def kern(f):
    t = f["GPOS"].table; subs = []
    for i in {i for r in t.FeatureList.FeatureRecord if r.FeatureTag == "kern" for i in r.Feature.LookupListIndex}:
        subs += [getattr(s, "ExtSubTable", s) for s in t.LookupList.Lookup[i].SubTable]
    def of(a, b):
        for s in subs:
            if a not in s.Coverage.glyphs: continue
            if s.Format == 1:
                for p in s.PairSet[s.Coverage.glyphs.index(a)].PairValueRecord:
                    if p.SecondGlyph == b: return (p.Value1 and p.Value1.XAdvance) or 0
            else:
                v = s.Class1Record[s.ClassDef1.classDefs.get(a, 0)].Class2Record[s.ClassDef2.classDefs.get(b, 0)].Value1
                return (v and getattr(v, "XAdvance", 0)) or 0
        return 0
    return of
def cut(weight, tnum=False, only=None):
    f = instantiateVariableFont(TTFont(io.BytesIO(woff)), {"wght": weight})
    of, c = kern(f), f.getBestCmap()
    for ch in range(65, 123):
        if ch in c and chr(ch).isalpha():
            w, l = f["hmtx"][c[ch]]
            f["hmtx"][c[ch]] = (w + round(sum(p * of(c[ch], c[ord(n)]) for n, p in FREQ.items()) / sum(FREQ.values())), l)
    if tnum:
        gsub = f["GSUB"].table
        i = next(r.Feature.LookupListIndex[0] for r in gsub.FeatureList.FeatureRecord if r.FeatureTag == "tnum")
        st = gsub.LookupList.Lookup[i].SubTable[0]
        m = getattr(st, "mapping", None) or st.ExtSubTable.mapping
        for t in f["cmap"].tables:
            for k, g in list(t.cmap.items()): t.cmap[k] = m.get(g, g)
    up = f["head"].unitsPerEm; a, d = f["hhea"].ascent, f["hhea"].descent
    asc = round(up * .5 + (a + d) / 2)
    f["hhea"].ascent, f["hhea"].descent, f["hhea"].lineGap = asc, asc - up, 0
    o = f["OS/2"]; o.sTypoAscender, o.sTypoDescender, o.sTypoLineGap, o.usWinAscent, o.usWinDescent = asc, asc - up, 0, asc, up - asc
    for t in ("GSUB", "GPOS", "GDEF", "STAT", "avar", "MVAR", "HVAR"):
        if t in f: del f[t]
    f.flavor = None
    return f, asc / up
def save(f, name, family):
    for n in f["name"].names:
        if n.nameID in (1, 4, 16): n.string = family
        if n.nameID == 6: n.string = family.replace(" ", "")
    f.save(out(name))
def adv(f):
    c, u, h = f.getBestCmap(), f["head"].unitsPerEm, f["hmtx"]
    return {k: round(h[g][0] / u, 4) for k, g in c.items()}
sans, ASC = cut(400); save(sans, "sans.ttf", "Four Sans")
num, _ = cut(400, True); save(num, "num.ttf", "Four Num")

# ---------------------------------------------------------------- picture helpers
def white(alpha, name):
    a = np.clip(np.rint(np.asarray(alpha) * 255), 0, 255).astype(np.uint8)
    im = np.full(a.shape + (4,), 255, np.uint8); im[..., 3] = a
    Image.fromarray(im, "RGBA").save(out(name), optimize=True)
def soft(n, c, r):                                    # the shader's round dot: n px box, centre c, radius r
    y, x = np.mgrid[0:n, 0:n] + .5
    return np.clip(r - np.hypot(x - c, y - c) + .5, 0, 1)
def disc(n, c, r):                                    # a canvas arc: true pixel coverage
    k = 16; y, x = (np.mgrid[0:n * k, 0:n * k] + .5) / k
    return (np.hypot(x - c, y - c) <= r).reshape(n, k, n, k).mean((1, 3))

# ---------------------------------------------------------------- fog tiles
# One tile is 8x8 dots, one pixel each: every density (LEVELS) times every slope across the tile.
b2 = lambda x, y: np.modf(np.floor(x) / 2 + np.floor(y) ** 2 * .75)[0]
bayer = lambda x, y: ((b2(.25 * x, .25 * y) * .25 + b2(.5 * x, .5 * y)) * .25 + b2(x, y)) + .0078
Y, X = np.mgrid[0:8, 0:8].astype(float)
TH = bayer(X, Y)
SLOPES = [-.42, -.29, -.19, -.12, -.07, -.03, 0, .03, .07, .12, .19, .29, .42]
LO, HI, LEVELS = -.06, .96, 96
ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
sheet = np.zeros((1024, 1024)); i = 0
for l in range(LEVELS):
    for gy in SLOPES:
        for gx in SLOPES:
            d = LO + (HI - LO) * l / (LEVELS - 1) + gx * (X - 3.5) / 8 + gy * (Y - 3.5) / 8
            sheet[i // 128 * 8:i // 128 * 8 + 8, i % 128 * 8:i % 128 * 8 + 8] = .54 * ss(TH - .02, TH + .02, np.minimum(d, .945) - .024)
            i += 1
white(sheet, "fog.png")
for c in range(3, 13):                                # black with round holes, laid over the tiles
    n = 1024 // (8 * c) * 8
    a = np.tile(np.rint((1 - soft(c, c / 2, c * .24)) * 255).astype(np.uint8), (n, n))
    im = np.zeros(a.shape + (4,), np.uint8); im[..., 3] = a
    Image.fromarray(im, "RGBA").save(out("mask_%d.png" % c), optimize=True)

# ---------------------------------------------------------------- dots: controls (c), reveal (s) and its half filled stage (h)
W = 512; dots = np.zeros((W, W)); where = {}; x = y = row = 0
def put(key, a):
    global x, y, row
    n = len(a)
    if x + n + 1 > W: x, y, row = 0, y + row + 1, 0
    dots[y:y + n, x:x + n] = a; where[key] = [x, y]; x += n + 1; row = max(row, n)
for s in range(54, 1, -1): put("s%d" % s, soft(s, s / 2, s * .36))
for c in range(3, 13): put("c%d" % c, disc(c, c / 2, max(1, int(c * .24 + .5))))
for s in range(2, 11): put("h%d" % s, soft(s, s / 2, s * .36) * (1 - ss(.7, 1, 5 / 6)) + ss(.7, 1, 5 / 6))
dots[510, ::2] = 1                                    # a dotted line, for links under the mouse
white(dots, "dots.png")
k = 8; cur = Image.new("RGBA", (64, 32))              # the arrow set in dots: normal, and filled over buttons
for on in (0, 1):
    g = np.zeros((32, 32)); w = np.zeros((32, 32)); Yc, Xc = (np.mgrid[0:32 * k, 0:32 * k] + .5) / k
    cov = lambda cx, cy, r: (np.hypot(Xc - cx, Yc - cy) <= r).reshape(32, k, 32, k).mean((1, 3))
    for r, line in enumerate(["1", "11", "1x1", "1xx1", "1xxx1", "1xxxx1", "1xx111", "111"]):
        for c, ch in enumerate(line):
            p = (3 + c * 3.4, 3 + r * 3.4); g = np.maximum(g, cov(*p, 2.9))
            if ch == "1" or on: w = np.maximum(w, cov(*p, 1.45 if on else 1.25))
    a = np.maximum(g, w); rgb = np.where(a > 0, w / np.maximum(a, 1e-6), 0)
    cur.paste(Image.fromarray(np.dstack([np.rint(rgb * 255)] * 3 + [np.rint(a * 255)]).astype(np.uint8), "RGBA"), (on * 32, 0))
cur.save(out("cursor.png"), optimize=True)

# ---------------------------------------------------------------- the big 404: ten weights from 200 to 400
EM, CW, CH, UPB = 300, 204, 232, 222                  # em, cell, baseline inside the cell
big = Image.new("L", (1024, 1024)); tadv = []
rast = {}
for i in range(10):
    f, _ = cut(200 + 200 * i / 9, True); b = io.BytesIO(); f.save(b); tadv.append(adv(f)[ord("4")])
    fnt = lambda px: ImageFont.truetype(io.BytesIO(b.getvalue()), px, layout_engine=ImageFont.Layout.BASIC)
    for j, ch in enumerate("40"):
        n = i * 2 + j; cell = Image.new("L", (CW, CH)); ImageDraw.Draw(cell).text((4, UPB), ch, 255, fnt(EM), anchor="ls")
        big.paste(cell, (n % 5 * CW, n // 5 * CH))
        if i == 0: rast[ch] = fnt(96)
white(np.asarray(big) / 255, "title.png")

# ---------------------------------------------------------------- glyph pictures for the reveal, 4 bits a pixel, and the fog map
def bits(font, ch):
    l, t, r, b = font.getbbox(ch, anchor="ls")
    if r <= l or b <= t: return None
    im = Image.new("L", (r - l, b - t)); ImageDraw.Draw(im).text((-l, -t), ch, 255, font, anchor="ls")
    a = np.rint(np.asarray(im) / 17).astype(int)
    return [l, t, r - l, b - t, "".join("%x" % v for v in a.ravel())]
f15 = ImageFont.truetype(out("sans.ttf"), 15, layout_engine=ImageFont.Layout.BASIC)
AB = [c for c in range(35, 127) if c != 92]           # 91 greys as plain characters
m = np.asarray(fog.resize((200, 125), Image.BOX), float) / 255
data = {
    "asc": ASC, "adv": {str(k): v for k, v in adv(sans).items()}, "nadv": {str(k): v for k, v in adv(num).items() if 48 <= k < 58},
    "tadv": tadv, "slopes": SLOPES, "lo": LO, "hi": HI, "levels": LEVELS, "dots": where,
    "glyphs": {str(k): g for k in sans.getBestCmap() if (g := bits(f15, chr(k)))},
    "big": {k: bits(v, k) for k, v in rast.items()},
    "map": [200, 125, "".join(chr(AB[int(v * 90 + .5)]) for v in m.ravel())],
}
json.dump(data, open(out("data.json"), "w"), separators=(",", ":"))
print("asc", ASC, "4 =", tadv[0], tadv[-1])
