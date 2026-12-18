"""Détoure le logo du jeu pour le menu principal.

assets/images/logos/graal_logo.png est une image RGB sans transparence : le damier
gris/blanc « transparent » y est dessiné. Ce script retire ce damier (pixels gris clair,
peu saturés, reliés au bord de l'image ou en grandes zones fermées comme le trou du A),
adoucit le bord et réduit le logo à la taille du menu.

Résultat : assets/images/logos/graal_logo_menu.png (RGBA).
Utilisation : python tools/preparer_logo.py
"""

from collections import deque
from pathlib import Path

from PIL import Image, ImageFilter

RACINE = Path(__file__).resolve().parent.parent
SOURCE = RACINE / "assets/images/logos/graal_logo.png"
SORTIE = RACINE / "assets/images/logos/graal_logo_menu.png"
LARGEUR = 860          # largeur finale (le menu fait 1280 px de large)
ZONE_MIN = 400         # une zone de damier fermée plus petite est gardée (reflet doré)


def est_damier(p):
    r, g, b = p[:3]
    return min(r, g, b) > 165 and max(r, g, b) - min(r, g, b) < 20


def main():
    im = Image.open(SOURCE).convert("RGB")
    w, h = im.size
    px = im.load()
    fond = bytearray(w * h)          # 1 = pixel du damier
    vu = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if vu[i] or not est_damier(px[x, y]):
                continue
            # zone connexe de damier
            pile, zone, bord = deque([(x, y)]), [], False
            vu[i] = 1
            while pile:
                cx, cy = pile.popleft()
                zone.append(cy * w + cx)
                if cx in (0, w - 1) or cy in (0, h - 1):
                    bord = True
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        j = ny * w + nx
                        if not vu[j] and est_damier(px[nx, ny]):
                            vu[j] = 1
                            pile.append((nx, ny))
            if bord or len(zone) >= ZONE_MIN:
                for j in zone:
                    fond[j] = 1
    alpha = Image.frombytes("L", (w, h), bytes(0 if f else 255 for f in fond))
    # Bord : on grignote 1 px (liseré clair du damier) puis on adoucit
    alpha = alpha.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    logo = im.convert("RGBA")
    logo.putalpha(alpha)
    logo = logo.crop(logo.getbbox())
    hauteur = round(logo.height * LARGEUR / logo.width)
    logo = logo.resize((LARGEUR, hauteur), Image.LANCZOS)
    logo.save(SORTIE)
    print("logo détouré :", logo.size)


if __name__ == "__main__":
    main()
