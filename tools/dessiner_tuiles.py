"""Dessine de zéro les tuiles et les objets des cartes de GRAAL (aucune ressource externe).

Produit :
  assets/images/cartes/tuiles.png      atlas 32 x 32 px (sol, murs, eau, tapis…)
  assets/images/cartes/objets/*.png    portes, grilles, pilier, piège, cercle de runes

Palette choisie pour aller avec Mark et les sprites de l'équipe (pierre grise
chaude, contours sombres). Les tuiles sont affichées x2 dans Godot (64 px).

Utilisation : python tools/dessiner_tuiles.py
(appelé aussi automatiquement par tools/construire_cartes.py)
"""

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

RACINE = Path(__file__).resolve().parent.parent
SORTIE = RACINE / "assets" / "images" / "cartes"
T = 32

# --- Palette ------------------------------------------------------------------
SOL = (106, 101, 95)
SOL_CLAIR = (128, 122, 114)
SOL_SOMBRE = (84, 79, 74)
JOINT = (52, 48, 45)
MOUSSE = (88, 112, 64)
BRIQUE = (88, 82, 77)
BRIQUE_SOMBRE = (66, 61, 57)
MORTIER = (40, 37, 35)
CHAPERON = (122, 116, 107)
CHAPERON_CLAIR = (150, 143, 132)
CHAPERON_SOMBRE = (92, 87, 81)
CONTOUR = (30, 28, 27)
EAU = (44, 86, 130)
EAU_CLAIRE = (70, 122, 170)
EAU_REFLET = (128, 176, 214)
EAU_PROFONDE = (32, 64, 102)
METAL = (104, 110, 118)
METAL_CLAIR = (140, 146, 154)
METAL_SOMBRE = (72, 76, 84)
TAPIS = (122, 31, 36)
TAPIS_SOMBRE = (92, 22, 28)
OR = (201, 161, 59)
OR_SOMBRE = (150, 112, 36)
BOIS = (122, 78, 46)
BOIS_CLAIR = (150, 100, 60)
BOIS_SOMBRE = (86, 52, 30)
FER = (58, 60, 66)
FER_CLAIR = (110, 114, 122)
NOIR = (14, 15, 20)
VERT_TACHE = (70, 140, 60)


def varie(c, rng, a=5):
    d = rng.randint(-a, a)
    return tuple(max(0, min(255, v + d)) for v in c)


def melange(c1, c2, t):
    return tuple(round(a + (b - a) * t) for a, b in zip(c1, c2))


def tuile(fond=(0, 0, 0, 0)):
    return Image.new("RGBA", (T, T), fond)


# --- Sols -----------------------------------------------------------------------

def dalles(rng, base=SOL, clair=SOL_CLAIR, sombre=SOL_SOMBRE, fissure=False, mousse=False):
    """Dalles en appareil décalé : une dalle de 32 x 16 en haut, deux de 16 x 16 en bas.
    Posées côte à côte, les rangées se décalent d'une demi-dalle."""
    im = tuile()
    px = im.load()
    for y in range(T):
        for x in range(T):
            px[x, y] = varie(base, rng, 4) + (255,)
    for x0, y0, w, h in ((0, 0, 32, 16), (0, 16, 16, 16), (16, 16, 16, 16)):
        teinte = rng.randint(-6, 6)
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                r, g, b, a = px[x, y]
                px[x, y] = (max(0, r + teinte), max(0, g + teinte), max(0, b + teinte), a)
        for x in range(x0, x0 + w):       # joint + biseau
            px[x, y0] = JOINT + (255,)
            if y0 + 1 < T:
                px[x, y0 + 1] = varie(clair, rng, 3) + (255,)
            px[x, y0 + h - 1] = varie(sombre, rng, 3) + (255,)
        for y in range(y0, y0 + h):
            px[x0, y] = JOINT + (255,)
            if x0 + 1 < T and y > y0:
                px[x0 + 1, y] = varie(clair, rng, 3) + (255,)
            px[x0 + w - 1, y] = varie(sombre, rng, 3) + (255,)
    if fissure:
        x, y = rng.randint(6, 26), rng.randint(4, 12)
        for _ in range(rng.randint(6, 10)):
            px[x, y] = JOINT + (255,)
            x = max(2, min(29, x + rng.choice((-1, 0, 1))))
            y = min(29, y + 1)
    if mousse:
        for _ in range(rng.randint(6, 12)):
            x = rng.choice((0, 1, 16, 17)) if rng.random() < 0.5 else rng.randint(0, 31)
            y = rng.choice((0, 1, 16, 17)) if x not in (0, 1, 16, 17) else rng.randint(0, 31)
            px[x, y] = varie(MOUSSE, rng, 10) + (255,)
    return im


def ombre_haut(im, hauteur=12, force=0.55):
    """Ombre portée par le mur du fond sur le sol."""
    px = im.load()
    for y in range(min(hauteur, T)):
        t = force * (1 - y / hauteur)
        for x in range(T):
            r, g, b, a = px[x, y]
            px[x, y] = (round(r * (1 - t)), round(g * (1 - t)), round(b * (1 - t)), a)
    return im


def seuil(im, cote):
    """Passage vers l'extérieur : le sol s'assombrit vers le bord donné."""
    px = im.load()
    for y in range(T):
        for x in range(T):
            d = {"gauche": x, "droite": T - 1 - x, "bas": T - 1 - y, "haut": y}[cote]
            t = max(0.0, 1 - d / 22) * 0.9
            r, g, b, a = px[x, y]
            px[x, y] = (round(r * (1 - t) + NOIR[0] * t), round(g * (1 - t) + NOIR[1] * t),
                        round(b * (1 - t) + NOIR[2] * t), a)
    return im


def plaque_metal(rng):
    im = tuile(METAL + (255,))
    px = im.load()
    for y in range(T):
        for x in range(T):
            px[x, y] = varie(METAL, rng, 3) + (255,)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, T - 1, T - 1), outline=JOINT)
    d.line((1, 1, T - 2, 1), fill=METAL_CLAIR)
    d.line((1, 1, 1, T - 2), fill=METAL_CLAIR)
    d.line((1, T - 2, T - 2, T - 2), fill=METAL_SOMBRE)
    d.line((T - 2, 1, T - 2, T - 2), fill=METAL_SOMBRE)
    for cx, cy in ((4, 4), (27, 4), (4, 27), (27, 27)):
        d.point((cx, cy), fill=METAL_CLAIR)
        d.point((cx + 1, cy + 1), fill=METAL_SOMBRE)
    for _ in range(3):  # rayures
        x, y = rng.randint(6, 24), rng.randint(6, 24)
        d.line((x, y, x + rng.randint(3, 6), y + rng.randint(-1, 1)), fill=METAL_SOMBRE)
    return im


def taches_vertes(im, rng):
    px = im.load()
    for _ in range(rng.randint(1, 2)):
        cx, cy, r = rng.randint(6, 26), rng.randint(6, 26), rng.randint(3, 6)
        for y in range(T):
            for x in range(T):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r and rng.random() < 0.8:
                    px[x, y] = melange(px[x, y][:3], VERT_TACHE, 0.45) + (255,)
    return im


def tapis(cote):
    """Tapis rouge à bord doré. cote : 'g', 'd' (bords latéraux), 'hg', 'hd' (extrémité haute)."""
    rng = random.Random(len(cote))
    im = tuile()
    px = im.load()
    for y in range(T):
        for x in range(T):
            px[x, y] = varie(TAPIS, rng, 3) + (255,)
    d = ImageDraw.Draw(im)
    if "g" in cote:
        d.rectangle((0, 0, 3, T - 1), fill=OR)
        d.line((4, 0, 4, T - 1), fill=OR_SOMBRE)
    if "d" in cote:
        d.rectangle((T - 4, 0, T - 1, T - 1), fill=OR)
        d.line((T - 5, 0, T - 5, T - 1), fill=OR_SOMBRE)
    if "h" in cote:
        d.rectangle((0, 0, T - 1, 3), fill=OR)
        d.line((0, 4, T - 1, 4), fill=OR_SOMBRE)
    for y in range(8, T, 12):  # motif
        x = 16 if "g" in cote else 15
        d.point((x, y), fill=OR_SOMBRE)
        d.point((x - 1, y + 1), fill=OR_SOMBRE)
        d.point((x + 1, y + 1), fill=OR_SOMBRE)
    return im


# --- Murs -----------------------------------------------------------------------

def blocs_chaperon(im, rng, zone):
    """Gros blocs de pierre vus du dessus (dessus des murs)."""
    x0, y0, x1, y1 = zone
    px = im.load()
    for y in range(y0, y1):
        for x in range(x0, x1):
            px[x, y] = varie(CHAPERON, rng, 4) + (255,)
    d = ImageDraw.Draw(im)
    for by in range(y0, y1, 16):
        decal = 8 if (by // 16) % 2 else 0
        for bx in range(x0 - decal, x1, 16):
            l, r = max(bx, x0), min(bx + 15, x1 - 1)
            b = min(by + 15, y1 - 1)
            d.rectangle((l, by, r, b), outline=CHAPERON_SOMBRE)
            d.line((l + 1, by + 1, r - 1, by + 1), fill=CHAPERON_CLAIR)
            d.line((l + 1, by + 1, l + 1, b - 1), fill=CHAPERON_CLAIR)


def chaperon_haut(rng):
    """Dessus du mur du fond, avec l'arête qui surplombe la face de briques."""
    im = tuile()
    blocs_chaperon(im, rng, (0, 0, T, T))
    d = ImageDraw.Draw(im)
    d.line((0, T - 4, T - 1, T - 4), fill=CHAPERON_CLAIR)
    d.line((0, T - 3, T - 1, T - 3), fill=CHAPERON)
    d.rectangle((0, T - 2, T - 1, T - 1), fill=CONTOUR)
    return im


def face_briques(rng, ombre_bas=True):
    im = tuile(MORTIER + (255,))
    px = im.load()
    for rang in range(4):
        y0 = rang * 8
        decal = 8 if rang % 2 else 0
        for bx in range(-decal, T, 16):
            teinte = varie(BRIQUE, rng, 7)
            for y in range(y0 + 1, y0 + 8):
                for x in range(max(bx + 1, 0), min(bx + 16, T)):
                    c = teinte
                    if y == y0 + 1:
                        c = melange(teinte, CHAPERON_CLAIR, 0.25)
                    elif y == y0 + 7:
                        c = BRIQUE_SOMBRE
                    px[x, y] = varie(c, rng, 3) + (255,)
    if ombre_bas:
        for y in range(T - 5, T):
            t = (y - (T - 6)) / 6 * 0.6
            for x in range(T):
                r, g, b, a = px[x, y]
                px[x, y] = (round(r * (1 - t)), round(g * (1 - t)), round(b * (1 - t)), a)
    return im


def mur_lateral(rng, cote):
    """Mur gauche/droit vu du dessus : 20 px de mur côté extérieur, 12 px de sol à l'ombre.
    La marge de sol évite que Mark déborde visuellement sur le mur."""
    im = dalles(rng)
    px = im.load()
    for y in range(T):
        for x in range(T):
            d = x if cote == "gauche" else T - 1 - x
            if d >= 20:
                t = 0.45 * (1 - (d - 20) / 12)
                r, g, b, a = px[x, y]
                px[x, y] = (round(r * (1 - t)), round(g * (1 - t)), round(b * (1 - t)), a)
    zone = (0, 0, 20, T) if cote == "gauche" else (12, 0, T, T)
    blocs_chaperon(im, rng, zone)
    d = ImageDraw.Draw(im)
    xa = 19 if cote == "gauche" else 12
    d.line((xa, 0, xa, T - 1), fill=CONTOUR)
    d.line((xa - 1 if cote == "gauche" else xa + 1, 0, xa - 1 if cote == "gauche" else xa + 1, T - 1),
           fill=CHAPERON_CLAIR)
    return im


def mur_bas(rng):
    """Mur du bas vu du dessus : 12 px de sol en haut, 20 px de mur en bas."""
    im = dalles(rng)
    blocs_chaperon(im, rng, (0, 12, T, T))
    d = ImageDraw.Draw(im)
    d.line((0, 12, T - 1, 12), fill=CONTOUR)
    d.line((0, 13, T - 1, 13), fill=CHAPERON_CLAIR)
    return im


def coin(rng, cote):
    """Coin bas : mur plein sauf un carré de sol côté intérieur."""
    im = tuile()
    blocs_chaperon(im, rng, (0, 0, T, T))
    d = ImageDraw.Draw(im)
    if cote == "bas_gauche":
        d.line((19, 0, 19, 12), fill=CONTOUR)
        d.line((19, 12, T - 1, 12), fill=CONTOUR)
    else:
        d.line((12, 0, 12, 12), fill=CONTOUR)
        d.line((0, 12, 12, 12), fill=CONTOUR)
    return im


def escalier():
    im = tuile(NOIR + (255,))
    d = ImageDraw.Draw(im)
    for i, y in enumerate(range(0, T, 6)):
        c = melange(SOL_CLAIR, NOIR, i / 6)
        d.rectangle((0, y, T - 1, y + 3), fill=c)
        d.line((0, y + 4, T - 1, y + 4), fill=melange(JOINT, NOIR, i / 6))
    return im


# --- Eau (9 tuiles : centre + bords + coins) -----------------------------------

def eau(rng, haut=False, bas=False, gauche=False, droite=False):
    im = tuile()
    px = im.load()
    for y in range(T):
        for x in range(T):
            px[x, y] = varie(EAU, rng, 3) + (255,)
    d = ImageDraw.Draw(im)
    for _ in range(3):  # vaguelettes
        x, y = rng.randint(4, 22), rng.randint(6, 26)
        d.line((x, y, x + rng.randint(3, 6), y), fill=EAU_CLAIRE)
        if rng.random() < 0.5:
            d.point((x + 2, y - 1), fill=EAU_REFLET)
    bord = 5
    if haut:   # ombre de la margelle sur l'eau
        for y in range(bord, bord + 4):
            d.line((0, y, T - 1, y), fill=melange(EAU_PROFONDE, EAU, (y - bord) / 4))
    for actif, boite, arete in (
        (haut, (0, 0, T - 1, bord - 1), (0, bord - 1, T - 1, bord - 1)),
        (bas, (0, T - bord, T - 1, T - 1), (0, T - bord, T - 1, T - bord)),
        (gauche, (0, 0, bord - 1, T - 1), (bord - 1, 0, bord - 1, T - 1)),
        (droite, (T - bord, 0, T - 1, T - 1), (T - bord, 0, T - bord, T - 1)),
    ):
        if actif:
            d.rectangle(boite, fill=CHAPERON)
            d.line(arete, fill=CONTOUR)
    if haut:
        d.line((0, 0, T - 1, 0), fill=CHAPERON_CLAIR)
    if gauche:
        d.line((0, 0, 0, T - 1), fill=CHAPERON_CLAIR)
    return im


# --- Objets séparés ---------------------------------------------------------------

def porte(etat):
    """Porte dans le mur du fond : 64 x 64 (2 x 2 tuiles). etat : ouverte, bois, grille."""
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # Encadrement en pierre avec arc
    d.rectangle((4, 10, 59, 63), fill=CHAPERON_SOMBRE)
    d.pieslice((4, 2, 59, 40), 180, 360, fill=CHAPERON_SOMBRE)
    d.rectangle((10, 18, 53, 63), fill=NOIR)
    d.pieslice((10, 8, 53, 44), 180, 360, fill=NOIR)
    for a in range(180, 361, 20):  # claveaux de l'arc
        r = math.radians(a)
        x, y = 31.5 + 25 * math.cos(r), 23 + 17 * math.sin(r)
        d.line((x, y, 31.5 + 21 * math.cos(r), 23 + 14 * math.sin(r)), fill=CHAPERON_CLAIR)
    d.line((4, 63, 4, 18), fill=CHAPERON_CLAIR)
    d.line((59, 63, 59, 18), fill=CONTOUR)
    if etat == "ouverte":
        for y in range(18, 64):  # profondeur du passage
            t = (y - 18) / 46
            d.line((11, y, 52, y), fill=melange(NOIR, (30, 30, 36), t * 0.6))
    elif etat == "bois":
        d.rectangle((11, 18, 52, 63), fill=BOIS)
        d.pieslice((11, 9, 52, 43), 180, 360, fill=BOIS)
        for x in range(15, 52, 6):
            d.line((x, 14 if 20 < x < 44 else 20, x, 63), fill=BOIS_SOMBRE)
        d.line((31, 10, 31, 63), fill=CONTOUR)
        for y in (26, 50):
            d.rectangle((11, y, 52, y + 2), fill=FER)
            d.line((11, y, 52, y), fill=FER_CLAIR)
        d.ellipse((26, 38, 30, 42), outline=FER_CLAIR)
        d.ellipse((33, 38, 37, 42), outline=FER_CLAIR)
    elif etat == "grille":
        for x in range(13, 52, 5):
            d.line((x, 12 if 20 < x < 44 else 19, x, 63), fill=FER)
            d.line((x + 1, 12 if 20 < x < 44 else 19, x + 1, 63), fill=FER_CLAIR)
        for y in (30, 52):
            d.rectangle((11, y, 52, y + 2), fill=FER)
            d.line((11, y, 52, y), fill=FER_CLAIR)
        for x in range(13, 52, 5):
            d.point((x, 11 if 20 < x < 44 else 18), fill=FER_CLAIR)
    return im


def grille_laterale():
    """Grille qui ferme un passage dans un mur latéral, vue du dessus (32 x 64)."""
    im = Image.new("RGBA", (32, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((12, 0, 19, 63), fill=(0, 0, 0, 90))
    d.line((15, 0, 15, 63), fill=FER)
    d.line((16, 0, 16, 63), fill=FER_CLAIR)
    for y in range(2, 64, 6):
        d.rectangle((13, y, 18, y + 2), fill=FER)
        d.line((13, y, 18, y), fill=FER_CLAIR)
    for y in (0, 61):
        d.rectangle((10, y, 21, y + 2), fill=CHAPERON_SOMBRE)
    return im


def pilier():
    """Pilier de pierre (32 x 72) : socle, fût ombré, chapiteau."""
    im = Image.new("RGBA", (32, 72), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((2, 62, 29, 71), fill=(0, 0, 0, 80))                # ombre au sol
    d.rectangle((3, 58, 28, 67), fill=CHAPERON_SOMBRE, outline=CONTOUR)
    d.line((4, 59, 27, 59), fill=CHAPERON_CLAIR)
    for x in range(6, 26):                                        # fût
        t = (x - 6) / 19
        c = melange(CHAPERON_CLAIR, CHAPERON_SOMBRE, t)
        d.line((x, 12, x, 57), fill=c)
    d.line((5, 12, 5, 57), fill=CONTOUR)
    d.line((26, 12, 26, 57), fill=CONTOUR)
    for y in (24, 40):
        d.line((6, y, 25, y), fill=CHAPERON_SOMBRE)
    d.rectangle((3, 6, 28, 11), fill=CHAPERON, outline=CONTOUR)    # chapiteau
    d.line((4, 7, 27, 7), fill=CHAPERON_CLAIR)
    d.rectangle((1, 0, 30, 5), fill=CHAPERON_CLAIR, outline=CONTOUR)
    return im


def piege():
    """Piège à pics : 3 images (rentrés, à moitié, sortis), en bande 96 x 32."""
    bande = Image.new("RGBA", (96, 32), (0, 0, 0, 0))
    for i, h in enumerate((0, 4, 9)):
        im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        d.rectangle((3, 3, 28, 28), fill=METAL_SOMBRE, outline=CONTOUR)
        d.line((4, 4, 27, 4), fill=METAL)
        for cx in (9, 16, 23):
            for cy in (10, 18, 26):
                d.rectangle((cx - 1, cy - 1, cx + 1, cy), fill=NOIR)
                if h:
                    d.polygon(((cx - 2, cy), (cx + 2, cy), (cx, cy - h)), fill=METAL_CLAIR, outline=CONTOUR)
        bande.alpha_composite(im, (i * 32, 0))
    return bande


def bombe():
    """Baril de poudre avec sa mèche qui crépite : 2 images en bande 64 x 32 (minijeu du réservoir)."""
    bande = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    for i in range(2):
        im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        d.ellipse((5, 25, 27, 31), fill=(0, 0, 0, 90))                     # ombre
        d.ellipse((6, 9, 26, 29), fill=(38, 38, 44), outline=CONTOUR)      # corps
        d.ellipse((10, 12, 16, 17), fill=(92, 92, 104))                    # reflet
        d.point((11, 13), fill=(150, 150, 164))
        d.rectangle((13, 6, 19, 10), fill=FER, outline=CONTOUR)            # goulot
        d.line((16, 6, 18, 3), fill=BOIS_CLAIR)                            # mèche
        d.line((18, 3, 21, 2), fill=BOIS_CLAIR)
        etincelle = ((255, 214, 90), (255, 140, 40)) if i == 0 else ((255, 140, 40), (255, 240, 170))
        d.point((22, 1), fill=etincelle[0])
        for dx, dy in ((-1, 0), (1, 0), (0, 1), (0, -1)) if i == 0 else ((-1, -1), (1, 1), (1, -1), (-1, 1)):
            d.point((22 + dx, 1 + dy), fill=etincelle[1])
        d.rectangle((9, 18, 23, 21), fill=(150, 36, 30))                   # bande rouge « danger »
        d.line((9, 18, 23, 18), fill=(190, 60, 46))
        bande.alpha_composite(im, (i * 32, 0))
    return bande


# --- Forêt (extérieur du donjon) -------------------------------------------------

FEUILLE_SOMBRE = (30, 58, 36)
FEUILLE = (48, 92, 48)
FEUILLE_CLAIRE = (82, 132, 62)
FEUILLE_LUMIERE = (128, 170, 84)
ECORCE = (86, 60, 40)
ECORCE_SOMBRE = (58, 40, 28)
ECORCE_CLAIRE = (116, 84, 56)


def feuillage(im, cercles, rng, palette=(FEUILLE_SOMBRE, FEUILLE, FEUILLE_CLAIRE, FEUILLE_LUMIERE), baies=0):
    """Remplit une masse de feuilles (union de cercles) éclairée par le haut-gauche, avec contour."""
    px = im.load()
    w, h = im.size
    masque = set()
    for y in range(h):
        for x in range(w):
            for cx, cy, r in cercles:
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                    masque.add((x, y))
                    break
    for x, y in masque:
        # « hauteur » locale : la meilleure des bosses qui couvrent le pixel
        lum = -1.0
        for cx, cy, r in cercles:
            d2 = (x - cx) ** 2 + (y - cy) ** 2
            if d2 <= r * r:
                lum = max(lum, ((cx - r * 0.35 - x) * 0.6 + (cy - r * 0.35 - y)) / r * -1)
        t = max(0.0, min(1.0, 0.55 - lum * 0.45 + rng.uniform(-0.12, 0.12)))
        idx = 3 if t > 0.86 else 2 if t > 0.6 else 1 if t > 0.3 else 0
        px[x, y] = palette[idx] + (255,)
    for x, y in masque:  # contour sombre
        if any((x + dx, y + dy) not in masque for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            px[x, y] = CONTOUR + (255,)
    for _ in range(baies):
        x, y = rng.choice(sorted(masque))
        if all((x + dx, y + dy) in masque for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1))):
            px[x, y] = (186, 52, 60, 255)
            px[x + 1, y + 1] = (120, 30, 40, 255)


def ombre_sol(d, boite, alpha=80):
    d.ellipse(boite, fill=(0, 0, 0, alpha))


def arbre(graine):
    """Feuillu 64 x 84 : ombre, tronc avec racines, feuillage en grappes."""
    rng = random.Random(graine)
    im = Image.new("RGBA", (64, 84), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ombre_sol(d, (10, 72, 54, 83))
    d.polygon(((26, 79), (24, 82), (31, 78), (33, 78), (40, 82), (38, 79), (37, 54), (27, 54)), fill=ECORCE)
    d.line((27, 54, 27, 79), fill=ECORCE_SOMBRE)
    d.line((29, 56, 29, 76), fill=ECORCE_CLAIRE)
    d.line((36, 54, 36, 79), fill=ECORCE_SOMBRE)
    d.line((24, 82, 40, 82), fill=CONTOUR)
    cercles = [(32, 30, 20), (18, 38, 14), (46, 38, 14), (24, 20, 13), (41, 21, 13), (32, 48, 12)]
    cercles = [(cx + rng.randint(-2, 2), cy + rng.randint(-2, 2), r + rng.randint(-1, 1)) for cx, cy, r in cercles]
    feuillage(im, cercles, rng)
    return im


def sapin(graine):
    """Sapin 48 x 92 : étages de branches en triangles."""
    rng = random.Random(graine)
    im = Image.new("RGBA", (48, 92), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ombre_sol(d, (8, 81, 40, 91))
    d.rectangle((21, 70, 27, 87), fill=ECORCE, outline=CONTOUR)
    d.line((22, 71, 22, 86), fill=ECORCE_CLAIRE)
    palette = ((22, 50, 40), (34, 74, 54), (56, 104, 66), (92, 140, 84))
    for i, (haut, bas, demi) in enumerate(((2, 30, 10), (16, 48, 15), (30, 64, 19), (44, 78, 23))):
        pts = ((24, haut), (24 - demi, bas), (24 + demi, bas))
        couche = Image.new("RGBA", im.size, (0, 0, 0, 0))
        ImageDraw.Draw(couche).polygon(pts, fill=palette[1], outline=CONTOUR)
        cp = couche.load()
        for y in range(haut + 1, bas):
            for x in range(24 - demi, 24 + demi + 1):
                if cp[x, y][3] and cp[x, y][:3] != CONTOUR:
                    t = (x - (24 - demi)) / (2 * demi) + rng.uniform(-0.15, 0.15)
                    cp[x, y] = (palette[3] if t < 0.22 else palette[2] if t < 0.48 else
                                palette[1] if t < 0.8 else palette[0]) + (255,)
        for x in range(24 - demi + 1, 24 + demi, 3):  # dents du bas de l'étage
            cp[x, bas] = CONTOUR + (255,)
        im.alpha_composite(couche)
    return im


def buisson(graine):
    rng = random.Random(graine)
    im = Image.new("RGBA", (36, 26), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ombre_sol(d, (3, 18, 33, 25), 70)
    feuillage(im, [(11, 15, 8), (24, 15, 9), (17, 10, 8)], rng, baies=4)
    return im


def rocher(graine):
    rng = random.Random(graine)
    im = Image.new("RGBA", (30, 22), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ombre_sol(d, (2, 14, 28, 21), 70)
    pts = ((4, 17), (2, 11), (7, 4), (16, 2), (25, 6), (28, 13), (24, 18), (12, 19))
    d.polygon(pts, fill=(118, 116, 110), outline=CONTOUR)
    d.polygon(((7, 5), (16, 3), (22, 6), (14, 9), (6, 10)), fill=(150, 148, 140))
    d.line((15, 10, 24, 17), fill=(86, 84, 80))
    for _ in range(4):
        d.point((rng.randint(8, 22), rng.randint(9, 16)), fill=MOUSSE)
    return im


def souche():
    im = Image.new("RGBA", (28, 22), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ombre_sol(d, (2, 14, 26, 21), 70)
    d.rectangle((6, 8, 21, 17), fill=ECORCE, outline=CONTOUR)
    d.polygon(((3, 18), (6, 14), (6, 18)), fill=ECORCE_SOMBRE)
    d.polygon(((24, 18), (21, 14), (21, 18)), fill=ECORCE_SOMBRE)
    d.ellipse((5, 3, 22, 12), fill=(176, 136, 90), outline=CONTOUR)
    d.ellipse((9, 5, 18, 10), outline=(140, 102, 64))
    d.point((13, 7), fill=(140, 102, 64))
    return im


def facade_donjon():
    """Façade du donjon vue de face (320 x 140), avec un renfoncement pour la porte de pierre
    de l'équipe (posée par-dessus dans Godot), deux contreforts, créneaux, mousse et lierre."""
    rng = random.Random(9)
    W, H = 320, 140
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pierre, pierre_c, pierre_s, joint = (104, 98, 92), (132, 125, 116), (76, 71, 66), (46, 42, 40)

    def mur(x0, y0, x1, y1, base, decal=0):
        d.rectangle((x0, y0, x1, y1), fill=joint)
        for rang, y in enumerate(range(y0, y1, 10)):
            off = (rang % 2) * 11 + decal
            for x in range(x0 - off, x1, 22):
                l, r = max(x + 1, x0), min(x + 21, x1)
                if r <= l:
                    continue
                c = varie(base, rng, 7)
                d.rectangle((l, y + 1, r, min(y + 9, y1)), fill=c)
                d.line((l, y + 1, r, y + 1), fill=melange(c, (255, 255, 255), 0.18))
                d.line((l, min(y + 9, y1), r, min(y + 9, y1)), fill=melange(c, (0, 0, 0), 0.25))

    # Corps du mur + créneaux
    mur(0, 18, W - 1, H - 1, pierre)
    for x in range(0, W, 26):
        mur(x, 4, x + 15, 18, pierre)
        d.rectangle((x, 4, x + 15, 18), outline=CONTOUR)
    d.line((0, 18, W - 1, 18), fill=CONTOUR)
    d.line((0, 19, W - 1, 19), fill=pierre_c)
    # Contreforts
    for x0 in (0, W - 52):
        mur(x0, 0, x0 + 51, H - 1, pierre_c, 5)
        d.rectangle((x0, 0, x0 + 51, H - 1), outline=CONTOUR)
        cote = x0 + 51 if x0 == 0 else x0
        d.line((cote, 0, cote, H - 1), fill=pierre_s)
        d.rectangle((x0 + 18, 40, x0 + 33, 70), fill=NOIR)               # meurtrière
        d.rectangle((x0 + 18, 40, x0 + 33, 70), outline=pierre_s)
        d.line((x0 + 25, 42, x0 + 25, 68), fill=(36, 36, 44))
    # Renfoncement de la porte (arc) et marche
    cx = W // 2
    d.rectangle((cx - 40, 50, cx + 40, H - 1), fill=(30, 27, 26))
    d.pieslice((cx - 40, 26, cx + 40, 74), 180, 360, fill=(30, 27, 26))
    for a in range(180, 361, 15):
        r = math.radians(a)
        x, y = cx + 44 * math.cos(r), 50 + 28 * math.sin(r)
        d.line((x, y, cx + 40 * math.cos(r), 50 + 24 * math.sin(r)), fill=pierre_c, width=3)
    d.rectangle((cx - 46, 50, cx - 41, H - 1), fill=pierre_c, outline=CONTOUR)
    d.rectangle((cx + 41, 50, cx + 46, H - 1), fill=pierre_s, outline=CONTOUR)
    # Mousse au pied et lierre
    for _ in range(140):
        x = rng.randint(0, W - 1)
        y = H - 1 - int(abs(rng.gauss(0, 5)))
        if not (cx - 40 < x < cx + 40):
            d.point((x, y), fill=varie(MOUSSE, rng, 14))
    for x0 in (58, 236, 104):
        x, y = x0, 20
        while y < H - 10:
            d.point((x, y), fill=FEUILLE_SOMBRE)
            if rng.random() < 0.5:
                d.point((x + rng.choice((-1, 1)), y), fill=FEUILLE_CLAIRE)
            x += rng.choice((-1, 0, 0, 1))
            y += 1
    d.line((0, H - 1, W - 1, H - 1), fill=CONTOUR)
    return im


def coeur():
    """Cœur des points de vie : plein puis vide, en bande 32 x 16."""
    forme = ["  ##   ##  ",
             " #### #### ",
             "###########",
             "###########",
             "###########",
             " ######### ",
             "  #######  ",
             "   #####   ",
             "    ###    ",
             "     #     "]
    bande = Image.new("RGBA", (32, 16), (0, 0, 0, 0))
    for i, (fond, clair) in enumerate((((214, 48, 58), (255, 140, 140)), ((52, 40, 46), (88, 72, 80)))):
        im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        px = im.load()
        pts = {(x + 2, y + 3) for y, ligne in enumerate(forme) for x, c in enumerate(ligne) if c == "#"}
        for x, y in pts:
            bord = any((x + dx, y + dy) not in pts for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            px[x, y] = (CONTOUR if bord else fond) + (255,)
        for x, y in ((4, 5), (5, 5), (4, 6)):
            px[x, y] = clair + (255,)
        bande.alpha_composite(im, (i * 16, 0))
    return bande


def stele(active):
    """Stèle gravée de runes (44 x 80). Active : runes dorées lumineuses (défi réussi)."""
    im = Image.new("RGBA", (44, 80), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if active:  # halo
        for r, a in ((21, 40), (17, 60), (13, 80)):
            d.ellipse((22 - r, 36 - r * 1.5, 22 + r, 36 + r * 1.5), fill=(255, 210, 90, a))
    d.ellipse((4, 70, 40, 79), fill=(0, 0, 0, 90))                       # ombre
    d.rectangle((4, 64, 39, 75), fill=CHAPERON_SOMBRE, outline=CONTOUR)  # socle
    d.line((5, 65, 38, 65), fill=CHAPERON_CLAIR)
    d.rectangle((9, 18, 34, 64), fill=CHAPERON, outline=CONTOUR)        # dalle
    d.pieslice((9, 4, 34, 32), 180, 360, fill=CHAPERON, outline=CONTOUR)
    d.line((10, 19, 33, 19), fill=CHAPERON)
    for x in range(10, 15):                                              # volume : côté éclairé
        d.line((x, 18 if x > 11 else 20, x, 63), fill=melange(CHAPERON_CLAIR, CHAPERON, (x - 10) / 5))
    for x in range(29, 34):                                              # côté à l'ombre
        d.line((x, 18, x, 63), fill=melange(CHAPERON, CHAPERON_SOMBRE, (x - 29) / 4))
    rune = (255, 214, 96) if active else (62, 58, 56)
    lueur = (255, 246, 190) if active else (88, 84, 80)
    motifs = [((22, 10), (22, 16)), ((18, 13), (26, 13)),                # croix du sommet
              ((16, 24), (16, 31)), ((16, 24), (20, 27)), ((20, 27), (16, 31)),
              ((25, 24), (28, 31)), ((28, 24), (25, 31)),
              ((15, 37), (28, 37)), ((17, 42), (17, 48)), ((17, 45), (21, 42)), ((17, 45), (21, 48)),
              ((25, 42), (28, 48)), ((25, 48), (28, 42)), ((15, 54), (28, 54)), ((20, 57), (23, 57))]
    for a, b in motifs:
        d.line((a, b), fill=rune)
    if active:
        for a, b in motifs[:2]:
            d.point(a, fill=lueur)
    for _ in range(8):  # mousse
        rng = random.Random(len(motifs) + _)
        d.point((rng.randint(10, 33), rng.randint(56, 63)), fill=MOUSSE)
    return im


def cercle_runes():
    """Cercle de runes au sol (96 x 96), blanc : teinté dans Godot (vert, or…)."""
    im = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = (235, 235, 225, 170)
    d.ellipse((4, 4, 91, 91), outline=c, width=2)
    d.ellipse((14, 14, 81, 81), outline=c, width=1)
    rng = random.Random(3)
    for i in range(12):
        a = math.radians(i * 30)
        x, y = 48 + 39 * math.cos(a), 48 + 39 * math.sin(a)
        for _ in range(4):
            d.point((x + rng.randint(-2, 2), y + rng.randint(-2, 2)), fill=c)
    for i in range(4):  # quatre repères aux points cardinaux
        a = math.radians(i * 90)
        d.line((48 + 26 * math.cos(a), 48 + 26 * math.sin(a), 48 + 33 * math.cos(a), 48 + 33 * math.sin(a)),
               fill=c, width=2)
    d.ellipse((36, 36, 59, 59), outline=c, width=1)
    return im


# --- Atlas --------------------------------------------------------------------------

def construire():
    """Dessine tout. Renvoie {nom de tuile: (colonne, ligne)} et la liste des tuiles solides."""
    rng = random.Random(42)
    tuiles = {
        "sol_1": dalles(rng), "sol_2": dalles(rng), "sol_3": dalles(rng, fissure=True),
        "sol_4": dalles(rng, mousse=True), "sol_ombre": ombre_haut(dalles(rng)),
        "sol_ombre_2": ombre_haut(dalles(rng, fissure=True)),
        "seuil_gauche": seuil(dalles(rng), "gauche"), "seuil_droite": seuil(dalles(rng), "droite"),
        "seuil_bas": seuil(dalles(rng), "bas"),
        "metal": plaque_metal(rng), "metal_2": plaque_metal(rng),
        "sol_vert": taches_vertes(dalles(rng), rng), "sol_vert_2": taches_vertes(dalles(rng, fissure=True), rng),
        "tapis_g": tapis("g"), "tapis_d": tapis("d"), "tapis_hg": tapis("hg"), "tapis_hd": tapis("hd"),
        "chaperon": chaperon_haut(rng), "chaperon_2": chaperon_haut(rng),
        "briques": face_briques(rng), "briques_2": face_briques(rng),
        "mur_gauche": mur_lateral(rng, "gauche"), "mur_droite": mur_lateral(rng, "droite"),
        "mur_bas": mur_bas(rng), "coin_bas_gauche": coin(rng, "bas_gauche"),
        "coin_bas_droite": coin(rng, "bas_droite"), "escalier": escalier(),
    }
    for nom, (h, b, g, dr) in {
        "eau": (0, 0, 0, 0), "eau_h": (1, 0, 0, 0), "eau_b": (0, 1, 0, 0), "eau_g": (0, 0, 1, 0),
        "eau_d": (0, 0, 0, 1), "eau_hg": (1, 0, 1, 0), "eau_hd": (1, 0, 0, 1), "eau_bg": (0, 1, 1, 0),
        "eau_bd": (0, 1, 0, 1),
    }.items():
        tuiles[nom] = eau(rng, h, b, g, dr)
    # Suite du seuil du bas (ligne 11 des salles) : sa dernière rangée de pixels, étirée
    bas = tuiles["seuil_bas"]
    tuiles["seuil_bas_fin"] = bas.crop((0, T - 1, T, T)).resize((T, T), Image.NEAREST)

    colonnes = 8
    atlas = Image.new("RGBA", (colonnes * T, ((len(tuiles) + colonnes - 1) // colonnes) * T))
    coords = {}
    for i, (nom, im) in enumerate(tuiles.items()):
        c, r = i % colonnes, i // colonnes
        atlas.alpha_composite(im, (c * T, r * T))
        coords[nom] = (c, r)
    solides = {n for n in tuiles if n.startswith(("chaperon", "briques", "mur_", "coin_", "eau"))}

    (SORTIE / "objets").mkdir(parents=True, exist_ok=True)
    atlas.save(SORTIE / "tuiles.png")
    objets = {"porte_ouverte": porte("ouverte"), "porte_bois": porte("bois"), "porte_grille": porte("grille"),
              "grille_laterale": grille_laterale(), "pilier": pilier(), "piege": piege(), "bombe": bombe(),
              "cercle_runes": cercle_runes(),
              "arbre_1": arbre(1), "arbre_2": arbre(5), "sapin": sapin(3), "buisson": buisson(2),
              "rocher": rocher(4), "souche": souche(), "facade_donjon": facade_donjon(),
              "coeur": coeur(), "stele": stele(False), "stele_active": stele(True)}
    for nom, im in objets.items():
        im.save(SORTIE / "objets" / f"{nom}.png")
    return coords, solides


if __name__ == "__main__":
    coords, solides = construire()
    print(len(coords), "tuiles,", len(solides), "solides")
