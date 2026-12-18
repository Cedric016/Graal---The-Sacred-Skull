"""Prépare le puzzle de la clé (minijeu du laboratoire), à partir de la clé de l'équipe.

  - redresse la clé (assets/images/sprites/relics/key_complete.png) à l'horizontale, x4 ;
  - la découpe en 6 pièces aux bords cassés (dents de scie), contour sombre ;
  - fabrique 2 faux fragments en fer rouillé (pièges) ;
  - dessine l'établi du laboratoire (bois + tapis de velours) ;
  - écrit assets/images/cartes/puzzle/pieces.json (position de chaque pièce dans la clé).

Utilisation : python tools/preparer_puzzle.py [dossier d'aperçu]
"""

import json
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

RACINE = Path(__file__).resolve().parent.parent
SOURCE = RACINE / "assets/images/sprites/relics/key_complete.png"
SORTIE = RACINE / "assets/images/cartes/puzzle"
CONTOUR = (40, 26, 14, 255)

# Découpe le long de la clé (fractions de sa longueur, du panneton vers l'anneau)
COUPES = [0.27, 0.41, 0.54, 0.65]
DENTS = 7      # amplitude des dents de scie (px)
PAS = 15       # largeur d'une dent (px)


def cle_redressee():
    im = Image.open(SOURCE).convert("RGBA")
    a = im.split()[3]
    pts = [(x, y) for y in range(im.height) for x in range(im.width) if a.getpixel((x, y)) > 200]
    mx = sum(p[0] for p in pts) / len(pts)
    my = sum(p[1] for p in pts) / len(pts)
    sxx = sum((p[0] - mx) ** 2 for p in pts)
    syy = sum((p[1] - my) ** 2 for p in pts)
    sxy = sum((p[0] - mx) * (p[1] - my) for p in pts)
    angle = math.degrees(0.5 * math.atan2(2 * sxy, sxx - syy))
    grande = im.resize((im.width * 4, im.height * 4), Image.LANCZOS)
    r = grande.rotate(angle, resample=Image.BICUBIC, expand=True)
    # Halo lumineux retiré pour les pièces (bords nets), gardé pour la clé finale
    avec_halo = r.crop(r.getbbox())
    alpha = r.split()[3].point(lambda v: 255 if v > 185 else 0)
    nette = r.copy()
    nette.putalpha(alpha)
    boite = nette.getbbox()
    marge = 10
    boite = (boite[0] - marge, boite[1] - marge, boite[2] + marge, boite[3] + marge)
    # décalage de la clé nette par rapport à la clé lumineuse (pour les superposer)
    hb = r.getbbox()
    decalage = (boite[0] - hb[0], boite[1] - hb[1])
    return nette.crop(boite), avec_halo, decalage


def zigzag(a, b, vertical, rng):
    """Points d'une coupe en dents de scie entre a et b (coupe verticale ou horizontale)."""
    pts = []
    if vertical:
        x, y0, y1 = a[0], a[1], b[1]
        y = y0
        while y < y1:
            pts.append((x + rng.randint(-DENTS, DENTS), y))
            y += PAS
        pts.append((x, y1))
    else:
        y, x0, x1 = a[1], a[0], b[0]
        x = x0
        while x < x1:
            pts.append((x, y + rng.randint(-DENTS, DENTS)))
            x += PAS
        pts.append((x1, y))
    return pts


def masques(taille, rng):
    """Polygones des 6 pièces dans l'image de la clé redressée."""
    w, h = taille
    xs = [0] + [int(w * f) for f in COUPES] + [w]
    coupes = [zigzag((x, -5), (x, h + 5), True, rng) for x in xs[1:-1]]
    polys = []
    for i in range(len(xs) - 1):
        # bord gauche (de haut en bas) puis bord droit (de bas en haut)
        gauche = [(-5, -5), (-5, h + 5)] if i == 0 else coupes[i - 1]
        droite = [(w + 5, -5), (w + 5, h + 5)] if i == len(xs) - 2 else coupes[i]
        polys.append(gauche + list(reversed(droite)))
    # L'anneau (dernière tranche) est coupé en deux : haut et bas
    anneau = polys.pop()
    milieu = zigzag((xs[-2] - 10, h // 2), (w + 5, h // 2), False, rng)
    masque_anneau = Image.new("L", taille, 0)
    ImageDraw.Draw(masque_anneau).polygon(anneau, fill=255)
    haut = Image.new("L", taille, 0)
    ImageDraw.Draw(haut).polygon([(xs[-2] - 10, -5)] + milieu + [(w + 5, -5)], fill=255)
    bas = ImageChops.subtract(masque_anneau, haut)
    haut = ImageChops.multiply(masque_anneau, haut)
    out = []
    for poly in polys:
        m = Image.new("L", taille, 0)
        ImageDraw.Draw(m).polygon(poly, fill=255)
        out.append(m)
    return out + [haut, bas]


def avec_contour(im):
    """Ajoute un contour sombre de 2 px autour de la pièce."""
    a = im.split()[3]
    gros = a.filter(ImageFilter.MaxFilter(5))
    fond = Image.new("RGBA", im.size, CONTOUR)
    fond.putalpha(gros)
    fond.alpha_composite(im)
    return fond


def rouille(im, rng):
    """Faux fragment : même métal, mais en fer rouillé (gris-brun, taches orange)."""
    gris = im.convert("LA").convert("RGBA")
    px = gris.load()
    for y in range(gris.height):
        for x in range(gris.width):
            r, g, b, a = px[x, y]
            if a:
                v = r / 255
                c = (int(70 + 80 * v), int(62 + 66 * v), int(58 + 56 * v))
                if rng.random() < 0.12:
                    c = (int(150 * v + 40), int(80 * v + 30), int(30 * v + 15))
                px[x, y] = c + (a,)
    return gris


def etabli():
    """Établi du laboratoire (640 x 360, affiché x2) : planches, tapis de velours, taches."""
    rng = random.Random(8)
    W, H = 640, 360
    im = Image.new("RGBA", (W, H))
    px = im.load()
    bois = [(84, 54, 34), (98, 64, 40), (112, 74, 46), (126, 86, 54)]
    for y in range(H):
        planche = y // 30
        for x in range(W):
            veine = math.sin((x + planche * 57) * 0.045 + math.sin(y * 0.3 + planche) * 1.5)
            t = 0.5 + 0.35 * veine + rng.uniform(-0.12, 0.12)
            c = bois[min(3, max(0, int(t * 4)))]
            if y % 30 in (0, 29):
                c = (52, 32, 20)
            px[x, y] = c + (255,)
    d = ImageDraw.Draw(im)
    for planche in range(12):  # clous
        for x in (18, W - 18):
            d.point((x, planche * 30 + 15), fill=(170, 170, 176))
    # Tapis de velours vert avec bordure dorée (zone d'assemblage)
    tapis = (162, 80, 478, 262)
    d.rectangle(tapis, fill=(30, 66, 50), outline=(18, 34, 26))
    for i in range(3, 160, 6):  # texture du velours
        d.line((tapis[0] + 2, tapis[1] + i, tapis[2] - 2, tapis[1] + i), fill=(34, 72, 55))
    d.rectangle((tapis[0] + 5, tapis[1] + 5, tapis[2] - 5, tapis[3] - 5), outline=(201, 161, 59))
    for x in range(tapis[0] + 8, tapis[2] - 8, 6):
        d.point((x, tapis[1] + 8), fill=(150, 112, 36))
        d.point((x, tapis[3] - 8), fill=(150, 112, 36))
    # Taches de réactifs et brûlures
    for _ in range(9):
        x, y = rng.randint(20, W - 20), rng.randint(20, H - 20)
        if tapis[0] - 10 < x < tapis[2] + 10 and tapis[1] - 10 < y < tapis[3] + 10:
            continue
        r = rng.randint(4, 10)
        c = rng.choice(((60, 40, 26), (64, 90, 50), (90, 60, 90)))
        d.ellipse((x - r, y - r * 0.6, x + r, y + r * 0.6), fill=c)
    return im


def main():
    rng = random.Random(4)
    SORTIE.mkdir(parents=True, exist_ok=True)
    cle, cle_halo, decalage = cle_redressee()
    cle.save(SORTIE / "cle_entiere.png")
    cle_halo.save(SORTIE / "cle_lumineuse.png")
    # Silhouette : la forme de la clé, en creux sombre
    sil = Image.new("RGBA", cle.size, (0, 0, 0, 0))
    a = cle.split()[3]
    sil.putalpha(a.point(lambda v: 120 if v else 0))
    bord = a.filter(ImageFilter.MaxFilter(5))
    liseré = Image.new("RGBA", cle.size, (201, 161, 59, 0))
    liseré.putalpha(ImageChops.subtract(bord, a).point(lambda v: 150 if v else 0))
    sil.alpha_composite(liseré)
    sil.save(SORTIE / "silhouette.png")

    infos = {"taille": list(cle.size), "decalage_halo": list(decalage), "pieces": [], "faux": []}
    for i, m in enumerate(masques(cle.size, rng)):
        piece = cle.copy()
        piece.putalpha(ImageChops.multiply(cle.split()[3], m))
        boite = piece.getbbox()
        boite = (max(0, boite[0] - 3), max(0, boite[1] - 3), min(cle.width, boite[2] + 3), min(cle.height, boite[3] + 3))
        piece = avec_contour(piece.crop(boite))
        piece.save(SORTIE / f"piece_{i + 1}.png")
        # position du centre de la pièce dans la clé
        infos["pieces"].append({"fichier": f"piece_{i + 1}.png",
                                "centre": [(boite[0] + boite[2]) / 2, (boite[1] + boite[3]) / 2]})
    # Faux fragments : formes inspirées des vraies pièces, mais en fer rouillé
    for j, (source, retourner) in enumerate(((1, True), (2, False))):
        p = Image.open(SORTIE / f"piece_{source}.png").convert("RGBA")
        if retourner:
            p = p.transpose(Image.FLIP_TOP_BOTTOM)
        else:
            p = p.resize((int(p.width * 1.25), p.height), Image.LANCZOS)
        p = rouille(p, rng)
        p.save(SORTIE / f"faux_{j + 1}.png")
        infos["faux"].append({"fichier": f"faux_{j + 1}.png"})
    (SORTIE / "pieces.json").write_text(json.dumps(infos, indent=2), encoding="utf-8")
    etabli().save(SORTIE / "etabli.png")

    if len(sys.argv) > 1:  # aperçu : pièces éclatées + clé
        apercu = Image.new("RGBA", (cle.width + 40, cle.height * 3), (40, 50, 45, 255))
        apercu.alpha_composite(sil, (20, 10))
        for k, inf in enumerate(infos["pieces"]):
            p = Image.open(SORTIE / inf["fichier"])
            cx, cy = inf["centre"]
            apercu.alpha_composite(p, (int(20 + cx - p.width / 2 + (k - 2.5) * 8), int(cle.height + 20 + cy - p.height / 2)))
        x = 20
        for inf in infos["faux"]:
            p = Image.open(SORTIE / inf["fichier"])
            apercu.alpha_composite(p, (x, cle.height * 2 + 20))
            x += p.width + 20
        apercu.save(Path(sys.argv[1]) / "puzzle_apercu.png")
    print(len(infos["pieces"]), "pièces,", len(infos["faux"]), "faux fragments, clé", cle.size)


if __name__ == "__main__":
    main()
