#!/usr/bin/env python3
"""Genera le icone grafiche di PROJECT BOB (armi + oggetti).

Stile: sagome piatte originali su fondo trasparente, corpo scuro con
accento neon per arma (stessi colori dei modelli 3D in Config.lua).
Output: assets/icons/*.png + contact-sheet.png di anteprima.
Le icone vanno caricate in Roblox (Asset Manager) e gli ID incollati
in Config.Icons per farle apparire nell'HUD.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

SS = 3  # supersampling per bordi puliti
BODY = (30, 35, 50, 255)
BODY2 = (52, 60, 80, 255)
DARK = (16, 19, 28, 255)
OUTLINE = (225, 235, 250, 255)
GREY = (140, 152, 178, 255)

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "icons"


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def poly(self, pts, fill=BODY, outline=OUTLINE, width=5):
        p = [(x * SS, y * SS) for x, y in pts]
        self.d.polygon(p, fill=fill)
        if outline:
            self.d.line(p + [p[0]], fill=outline, width=width * SS, joint="curve")

    def rect(self, x, y, w, h, fill=BODY, outline=OUTLINE, width=5, radius=0):
        box = [x * SS, y * SS, (x + w) * SS, (y + h) * SS]
        if radius:
            self.d.rounded_rectangle(box, radius * SS, fill=fill,
                                     outline=outline, width=width * SS)
        else:
            self.d.rectangle(box, fill=fill, outline=outline, width=width * SS)

    def line(self, pts, fill=OUTLINE, width=6):
        self.d.line([(x * SS, y * SS) for x, y in pts], fill=fill,
                    width=width * SS, joint="curve")

    def circle(self, cx, cy, r, fill=BODY, outline=OUTLINE, width=5):
        box = [(cx - r) * SS, (cy - r) * SS, (cx + r) * SS, (cy + r) * SS]
        self.d.ellipse(box, fill=fill, outline=outline, width=width * SS)

    def shadow(self, cx, cy, w):
        self.d.ellipse([(cx - w / 2) * SS, (cy - 14) * SS,
                        (cx + w / 2) * SS, (cy + 14) * SS],
                       fill=(0, 0, 0, 70))

    def save(self, name):
        OUT.mkdir(parents=True, exist_ok=True)
        img = self.img.resize((self.w, self.h), Image.LANCZOS)
        img.save(OUT / name)
        print("icona:", name)
        return img


def rifle(accent, *, length=1.0, bulk=1.0, mag="curved", optic="reddot",
          bipod=False, suppressor=False, stock="solid", shroud=False):
    """Fucile generico di profilo, muso a destra. Canvas 1024x512."""
    c = Canvas(1024, 512)
    cx, cy = 512, 250
    L = 880 * length
    x0 = cx - L / 2          # calcio
    x1 = cx + L / 2          # volata
    top = cy - 42 * bulk
    bot = cy + 42 * bulk
    c.shadow(cx, 440, L * 0.85)
    # calcio
    if stock == "solid":
        c.poly([(x0, top + 6), (x0 + 150, top + 16), (x0 + 165, bot - 6),
                (x0 + 60, bot + 34), (x0 + 8, bot + 30)])
    elif stock == "skeleton":
        c.poly([(x0, top + 4), (x0 + 140, top + 14), (x0 + 150, top + 40),
                (x0 + 55, top + 44), (x0 + 48, bot + 26), (x0 + 6, bot + 26)])
        c.poly([(x0 + 58, top + 46), (x0 + 138, top + 42),
                (x0 + 142, bot - 8), (x0 + 62, bot + 2)], fill=(0, 0, 0, 0),
               outline=None)
    else:  # folding
        c.rect(x0, top + 22, 110, 20 * bulk)
        c.rect(x0, top + 22, 22, 78 * bulk)
    # castello / receiver
    rx = x0 + 140
    c.rect(rx, top, 300, bot - top, fill=BODY)
    c.rect(rx, top, 300, 16, fill=BODY2, outline=None)
    # asta / handguard
    hx = rx + 300
    hw = (x1 - 130) - hx
    c.rect(hx, top + 8, hw, (bot - top) - 22, fill=BODY2)
    if shroud:
        for i in range(5):
            c.circle(hx + 34 + i * (hw - 60) / 4, cy, 9, fill=DARK, outline=None)
    # canna + volata
    bx = x1 - 130
    c.rect(bx, cy - 11, 96, 22, fill=GREY)
    if suppressor:
        c.rect(bx + 30, cy - 24, 104, 48, fill=BODY, radius=12)
        c.rect(bx + 30, cy - 24, 18, 48, fill=accent, outline=None)
    else:
        c.rect(x1 - 44, cy - 20, 44, 40, fill=BODY)  # freno di bocca
        for i in range(3):
            c.line([(x1 - 34 + i * 12, cy - 20), (x1 - 34 + i * 12, cy + 20)],
                   fill=DARK, width=5)
    # mirino anteriore
    c.poly([(bx - 26, top + 8), (bx - 8, top + 8), (bx - 17, top - 34)])
    # ottica / maniglia
    if optic == "scope":
        c.rect(rx + 55, top - 66, 215, 46, fill=BODY, radius=18)
        c.circle(rx + 262, top - 43, 31, fill=BODY2)
        c.circle(rx + 262, top - 43, 17, fill=accent, outline=None)
        c.rect(rx + 105, top - 20, 22, 22, fill=DARK, outline=None)
        c.rect(rx + 205, top - 20, 22, 22, fill=DARK, outline=None)
    elif optic == "reddot":
        c.rect(rx + 120, top - 46, 74, 46, fill=BODY, radius=8)
        c.circle(rx + 157, top - 23, 13, fill=accent, outline=None)
    elif optic == "handle":
        c.poly([(rx + 60, top), (rx + 80, top - 44), (rx + 250, top - 44),
                (rx + 270, top), (rx + 238, top), (rx + 228, top - 22),
                (rx + 102, top - 22), (rx + 92, top)])
    # impugnatura
    gx = rx + 66
    c.poly([(gx, bot), (gx + 52, bot), (gx + 30, bot + 108), (gx - 16, bot + 100)])
    # grilletto
    c.line([(gx + 78, bot + 4), (gx + 128, bot + 4), (gx + 122, bot + 38),
            (gx + 84, bot + 38)], width=6)
    # caricatore
    mx = rx + 165
    if mag == "curved":
        c.poly([(mx, bot), (mx + 62, bot), (mx + 88, bot + 128),
                (mx + 34, bot + 140), (mx + 2, bot + 60)])
        c.line([(mx + 14, bot + 44), (mx + 70, bot + 40)], fill=accent, width=7)
    elif mag == "straight":
        c.poly([(mx, bot), (mx + 52, bot), (mx + 66, bot + 150),
                (mx + 14, bot + 150)])
        c.line([(mx + 8, bot + 52), (mx + 58, bot + 52)], fill=accent, width=7)
    elif mag == "box":
        c.rect(mx - 8, bot, 128, 118, fill=BODY2, radius=10)
        c.rect(mx - 8, bot + 34, 128, 16, fill=accent, outline=None)
        c.circle(mx + 56, bot + 82, 20, fill=DARK)
    elif mag == "small":
        c.poly([(mx, bot), (mx + 58, bot), (mx + 66, bot + 74),
                (mx + 10, bot + 74)])
    # bipiede
    if bipod:
        px = hx + hw - 40
        c.line([(px, bot - 8), (px - 58, bot + 128)], width=11)
        c.line([(px, bot - 8), (px + 66, bot + 128)], width=11)
        c.line([(px - 76, bot + 132), (px - 40, bot + 132)], width=9)
        c.line([(px + 48, bot + 132), (px + 84, bot + 132)], width=9)
    # striscia accento sul castello
    c.rect(rx + 14, cy - 8, 150, 15, fill=accent, outline=None)
    c.circle(rx + 262, cy + 16, 10, fill=accent, outline=None)
    return c


def pistol(accent, *, length=1.0, slim=1.0, suppressor=False):
    c = Canvas(1024, 512)
    cx, cy = 512, 215
    L = 540 * length
    x0, x1 = cx - L / 2, cx + L / 2
    top, bot = cy - 40 * slim, cy + 34 * slim
    c.shadow(cx, 445, L * 0.8)
    # carrello
    c.poly([(x0, top + 14), (x0 + 26, top), (x1 - 30, top), (x1, top + 26),
            (x1, bot - 14), (x0, bot - 14)])
    c.rect(x0 + 30, top + 12, L - 130, 13, fill=accent, outline=None)
    for i in range(4):  # zigrinatura
        c.line([(x0 + 44 + i * 20, top + 34), (x0 + 34 + i * 20, bot - 22)],
               fill=GREY, width=6)
    # mire
    c.rect(x0 + 34, top - 22, 16, 24, fill=BODY)
    c.rect(x1 - 66, top - 22, 14, 24, fill=BODY)
    c.circle(x1 - 59, top - 12, 6, fill=accent, outline=None)
    if suppressor:
        c.rect(x1 - 6, cy - 30, 130, 58, fill=BODY, radius=14)
        c.rect(x1 - 6, cy - 30, 20, 58, fill=accent, outline=None)
    # fusto + grilletto
    c.rect(x0 + 8, bot - 14, L * 0.62, 30, fill=BODY2)
    gx = x0 + 70
    c.line([(gx + 128, bot + 14), (gx + 220, bot + 14), (gx + 208, bot + 66),
            (gx + 140, bot + 66)], width=7)
    # impugnatura inclinata
    c.poly([(gx, bot + 8), (gx + 118, bot + 8), (gx + 82, bot + 196),
            (gx - 26, bot + 184)])
    c.line([(gx + 8, bot + 70), (gx + 102, bot + 70)], fill=accent, width=8)
    c.line([(gx - 2, bot + 122), (gx + 92, bot + 122)], fill=GREY, width=6)
    return c


def medikit():
    c = Canvas(512, 512)
    c.shadow(256, 448, 340)
    green = (70, 230, 140, 255)
    # maniglia
    c.line([(176, 118), (176, 76), (336, 76), (336, 118)], fill=BODY2, width=26)
    # valigetta
    c.rect(66, 118, 380, 300, fill=(238, 244, 252, 255), radius=34)
    c.rect(66, 118, 380, 58, fill=(0, 229, 255, 255), outline=None, radius=30)
    c.rect(66, 150, 380, 26, fill=(0, 229, 255, 255), outline=None)
    # chiusure
    c.rect(120, 158, 44, 52, fill=BODY, radius=8)
    c.rect(348, 158, 44, 52, fill=BODY, radius=8)
    # croce
    c.rect(226, 238, 60, 150, fill=green, outline=None, radius=10)
    c.rect(181, 283, 150, 60, fill=green, outline=None, radius=10)
    return c


def food():
    c = Canvas(512, 512)
    c.shadow(256, 448, 300)
    amber = (255, 205, 80, 255)
    c.poly([(116, 120), (396, 120), (420, 420), (92, 420)], fill=BODY2)
    c.rect(116, 120, 280, 54, fill=amber, outline=None)
    c.line([(116, 196), (404, 196)], fill=GREY, width=6)
    # fulmine energia
    c.poly([(278, 222), (206, 330), (252, 330), (232, 398), (318, 282),
            (268, 282)], fill=amber)
    return c


def armor():
    c = Canvas(512, 512)
    c.shadow(256, 452, 320)
    blue = (80, 160, 255, 255)
    # giubbotto
    c.poly([(156, 84), (216, 118), (296, 118), (356, 84), (404, 150),
            (376, 428), (136, 428), (108, 150)], fill=BODY)
    c.poly([(196, 150), (316, 150), (340, 300), (256, 352), (172, 300)],
           fill=BODY2)
    c.line([(172, 300), (256, 352), (340, 300)], fill=blue, width=10)
    c.rect(146, 368, 220, 26, fill=blue, outline=None)
    c.circle(256, 222, 26, fill=blue, outline=None)
    return c


ACCENTS = {
    "assault-rifle": (255, 70, 85, 255),
    "light-assault-rifle": (255, 205, 80, 255),
    "compact-smg": (70, 230, 170, 255),
    "light-machine-gun": (80, 160, 255, 255),
    "hecate-ii": (170, 110, 255, 255),
    "pistol": (0, 229, 255, 255),
    "compact-pistol": (170, 110, 255, 255),
    "light-pistol": (70, 230, 170, 255),
}

LABELS = {
    "assault-rifle": "ASSAULT RIFLE", "light-assault-rifle": "LIGHT ASSAULT RIFLE",
    "compact-smg": "COMPACT SMG", "light-machine-gun": "LIGHT MACHINE GUN",
    "hecate-ii": "HECATE II", "pistol": "PISTOL",
    "compact-pistol": "COMPACT PISTOL", "light-pistol": "LIGHT PISTOL",
    "medikit": "MEDIKIT", "food": "FOOD RATION", "armor": "ARMOR",
}


def main():
    icons = {}
    icons["assault-rifle"] = rifle(ACCENTS["assault-rifle"]).save("assault-rifle.png")
    icons["light-assault-rifle"] = rifle(
        ACCENTS["light-assault-rifle"], length=0.92, bulk=0.88,
        stock="skeleton").save("light-assault-rifle.png")
    icons["compact-smg"] = rifle(
        ACCENTS["compact-smg"], length=0.78, bulk=0.95, mag="straight",
        optic="reddot", suppressor=True, stock="folding").save("compact-smg.png")
    icons["light-machine-gun"] = rifle(
        ACCENTS["light-machine-gun"], length=1.0, bulk=1.18, mag="box",
        optic="handle", bipod=True, shroud=True).save("light-machine-gun.png")
    icons["hecate-ii"] = rifle(
        ACCENTS["hecate-ii"], length=1.06, bulk=0.92, mag="small",
        optic="scope", bipod=True).save("hecate-ii.png")
    icons["pistol"] = pistol(ACCENTS["pistol"]).save("pistol.png")
    icons["compact-pistol"] = pistol(
        ACCENTS["compact-pistol"], length=0.78, slim=0.95,
        suppressor=True).save("compact-pistol.png")
    icons["light-pistol"] = pistol(
        ACCENTS["light-pistol"], length=0.9, slim=0.82).save("light-pistol.png")
    icons["medikit"] = medikit().save("medikit.png")
    icons["food"] = food().save("food.png")
    icons["armor"] = armor().save("armor.png")

    # contact sheet su fondo scuro (anteprima stile HUD)
    cols, cell_w, cell_h = 3, 560, 340
    rows = (len(icons) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (16, 20, 34))
    d = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype(
            "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 30)
    except OSError:
        font = ImageFont.load_default()
    for i, (name, img) in enumerate(icons.items()):
        x, y = (i % cols) * cell_w, (i // cols) * cell_h
        thumb = img.copy()
        thumb.thumbnail((cell_w - 60, cell_h - 90))
        sheet.paste(thumb, (x + (cell_w - thumb.width) // 2, y + 16), thumb)
        label = LABELS[name]
        tw = d.textlength(label, font=font)
        d.text((x + (cell_w - tw) / 2, y + cell_h - 56), label,
               fill=(240, 246, 255), font=font)
    sheet.save(OUT / "contact-sheet.png")
    print("contact sheet:", sheet.size)


if __name__ == "__main__":
    main()
