#!/usr/bin/env python3
"""Mappa tattica dall'alto di ASHFALL DISTRICT (PROJECT BOB).

Layout pensato per Duel/Squad Jam: spawn simmetrici ovest/est, tre rotte
(market a nord, plaza al centro, subway/canal a sud), ferrovia elevata
diagonale come linea di tiro sniper. Misure di riferimento: 240x180 stud.
Output: assets/maps/ashfall-district-tactical.png
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "maps" / "ashfall-district-tactical.png"

W, H = 1800, 1350
BG = (13, 17, 29)
ROAD = (34, 41, 60)
BLOCK = (24, 30, 46)
BUILDING = (44, 53, 76)
BUILDING2 = (58, 68, 94)
CYAN = (0, 229, 255)
MAGENTA = (255, 45, 120)
WHITE = (240, 246, 255)
GREY = (165, 178, 205)
GREEN = (70, 230, 140)
AMBER = (255, 205, 80)
WATER = (10, 60, 86)

img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img, "RGBA")


def font(size, bold=True):
    name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    try:
        return ImageFont.truetype(f"/usr/share/fonts/truetype/dejavu/{name}", size)
    except OSError:
        return ImageFont.load_default()


def rect(x, y, w, h, fill, outline=None, width=3, radius=0):
    box = [x, y, x + w, y + h]
    if radius:
        d.rounded_rectangle(box, radius, fill=fill, outline=outline, width=width)
    else:
        d.rectangle(box, fill=fill, outline=outline, width=width)


def label(x, y, text, size=30, color=WHITE, anchor="mm"):
    d.text((x, y), text, fill=color, font=font(size), anchor=anchor,
           stroke_width=4, stroke_fill=BG)


# griglia di riferimento (ogni 20 stud ~ 150 px)
for gx in range(0, W, 150):
    d.line([(gx, 0), (gx, H)], fill=(255, 255, 255, 14), width=1)
for gy in range(0, H, 150):
    d.line([(0, gy), (W, gy)], fill=(255, 255, 255, 14), width=1)

# strade principali: anello + croce centrale
rect(120, 150, 1560, 1050, ROAD)                    # piattaforma urbana
rect(120, 590, 1560, 170, (40, 48, 70))             # viale est-ovest
rect(815, 150, 170, 1050, (40, 48, 70))             # viale nord-sud
for x in range(160, 1660, 90):                      # mezzerie
    rect(x, 668, 44, 8, (200, 210, 230, 90))
for y in range(190, 1180, 90):
    rect(896, y, 8, 44, (200, 210, 230, 90))

# isolati / edifici distrutti (coperture)
buildings = [
    (170, 200, 300, 210), (520, 200, 240, 170), (1040, 200, 250, 180),
    (1340, 200, 290, 150), (170, 950, 280, 200), (520, 980, 240, 170),
    (1050, 960, 230, 180), (1360, 930, 270, 220), (170, 450, 200, 110),
    (1430, 450, 200, 110), (520, 420, 200, 130), (1080, 420, 200, 130),
]
for i, (x, y, w, h) in enumerate(buildings):
    rect(x, y, w, h, BUILDING if i % 2 else BUILDING2, outline=(90, 104, 140), width=3)
    rect(x + 18, y + 18, w - 36, h - 36, (30, 37, 56), outline=(70, 82, 112), width=2)
    # finestre neon sparse
    for k in range(6):
        wx = x + 30 + (k * 67 + i * 31) % max(60, w - 60)
        wy = y + 28 + (k * 43 + i * 17) % max(50, h - 56)
        rect(wx, wy, 16, 8, CYAN if (k + i) % 2 else MAGENTA)

# canale sud-est con ponti
rect(1010, 1010, 670, 190, WATER, outline=CYAN, width=3)
for bx in (1120, 1470):
    rect(bx, 985, 110, 240, (52, 60, 82), outline=GREY, width=3)
label(1345, 1115, "CANAL", 34, CYAN)
label(1175, 1040, "BRIDGE", 22, GREY)
label(1525, 1170, "BRIDGE", 22, GREY)

# plaza centrale con cratere e monumento
d.ellipse([640, 430, 1160, 920], fill=(46, 54, 78), outline=MAGENTA, width=5)
d.ellipse([700, 490, 1100, 860], outline=(120, 132, 165), width=3)
d.ellipse([790, 565, 1010, 785], fill=(22, 27, 42), outline=CYAN, width=4)
d.polygon([(900, 585), (945, 675), (900, 765), (855, 675)], fill=(70, 82, 112),
          outline=WHITE, width=3)
label(900, 845, "CRATER PLAZA", 36, WHITE)
label(900, 675, "", 20)

# ferrovia elevata diagonale (rotta sniper), interrotta al centro
d.line([(90, 240), (720, 560)], fill=(90, 104, 140), width=34)
d.line([(1080, 790), (1720, 1120)], fill=(90, 104, 140), width=34)
d.line([(90, 240), (720, 560)], fill=CYAN, width=5)
d.line([(1080, 790), (1720, 1120)], fill=CYAN, width=5)
for t in range(0, 11):
    x, y = 90 + t * 63, 240 + t * 32
    d.line([(x - 14, y + 22), (x + 14, y - 22)], fill=GREY, width=5)
    x, y = 1080 + t * 64, 790 + t * 33
    d.line([(x - 14, y + 22), (x + 14, y - 22)], fill=GREY, width=5)
label(330, 330, "ELEVATED RAIL", 28, CYAN)
label(1420, 1010, "", 20)

# zone
label(1485, 285, "NEON MARKET", 34, MAGENTA)
for i in range(5):  # bancarelle
    rect(1370 + (i % 3) * 105, 385 + (i // 3) * 70, 84, 48,
         (86, 40, 72), outline=MAGENTA, width=3)
label(320, 1010, "SUBWAY", 34, CYAN)
rect(225, 1045, 190, 95, (16, 40, 56), outline=CYAN, width=4)
for i in range(4):
    d.line([(245, 1065 + i * 20), (395, 1065 + i * 20)], fill=CYAN, width=4)
label(320, 300, "RUINED TOWERS", 30, GREY)
label(640, 1035, "DEPOT", 30, GREY)
label(1165, 290, "HOTEL RUINS", 30, GREY)

# torre sniper ovest
d.ellipse([245, 455, 395, 605], fill=(30, 38, 58), outline=CYAN, width=5)
d.ellipse([280, 490, 360, 570], fill=BUILDING2, outline=WHITE, width=3)
label(320, 530, "S", 40, CYAN)
label(320, 635, "SNIPER TOWER", 24, CYAN)
# postazione sniper est (speculare, tetto hotel)
d.ellipse([1405, 455, 1555, 605], fill=(30, 38, 58), outline=MAGENTA, width=5)
d.ellipse([1440, 490, 1520, 570], fill=BUILDING2, outline=WHITE, width=3)
label(1480, 530, "S", 40, MAGENTA)
label(1480, 635, "ROOFTOP", 24, MAGENTA)

# spawn simmetrici
for x, color, name in ((150, CYAN, "SPAWN A"), (1560, MAGENTA, "SPAWN B")):
    rect(x, 600, 130, 150, (16, 22, 38), outline=color, width=6, radius=14)
    label(x + 65, 660, name, 28, color)
    label(x + 65, 700, "◆", 34, color)

# rotte consigliate (tratteggiate)
def route(points, color):
    for (x1, y1), (x2, y2) in zip(points, points[1:]):
        steps = 26
        for i in range(steps):
            if i % 2 == 0:
                xa = x1 + (x2 - x1) * i / steps
                ya = y1 + (y2 - y1) * i / steps
                xb = x1 + (x2 - x1) * (i + 1) / steps
                yb = y1 + (y2 - y1) * (i + 1) / steps
                d.line([(xa, ya), (xb, yb)], fill=color + (170,), width=6)

route([(300, 600), (520, 470), (760, 430), (1040, 430), (1330, 470), (1500, 600)], AMBER)
route([(300, 750), (520, 900), (760, 950), (1040, 950), (1330, 900), (1500, 750)], GREEN)
label(900, 395, "NORTH ROUTE · MARKET", 24, AMBER)
label(900, 985, "SOUTH ROUTE · SUBWAY / CANAL", 24, GREEN)

# punti loot / copertura
for x, y in ((620, 675), (1180, 675), (900, 300), (900, 1050), (470, 675), (1330, 675)):
    d.ellipse([x - 17, y - 17, x + 17, y + 17], fill=AMBER, outline=BG, width=3)
    label(x, y, "+", 30, BG)

# titolo e legenda
rect(0, 0, W, 118, (10, 13, 24))
label(48, 58, "ASHFALL DISTRICT", 54, WHITE, anchor="lm")
label(665, 58, "PROJECT BOB · DYSTOPIAN CITY MAP · 240 × 180 STUDS", 28, GREY, anchor="lm")
label(1752, 58, "N ↑", 36, CYAN, anchor="rm")
rect(0, H - 92, W, 92, (10, 13, 24))
legend = [("◆ SPAWN", CYAN), ("S SNIPER PERCH", MAGENTA), ("+ LOOT / COVER", AMBER),
          ("— ELEVATED RAIL", CYAN), ("- - ROUTES", GREEN)]
x = 48
for text, color in legend:
    label(x, H - 46, text, 27, color, anchor="lm")
    x += int(d.textlength(text, font=font(27))) + 70
label(1752, H - 46, "DUEL · SQUAD JAM", 27, GREY, anchor="rm")

OUT.parent.mkdir(parents=True, exist_ok=True)
img.save(OUT)
print("mappa:", OUT, img.size)
