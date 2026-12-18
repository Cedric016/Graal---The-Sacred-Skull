"""Normalise les planches de sprites du joueur sur une grille uniforme.

Chaque planche source contient 4 frames côte à côte, avec des tailles et des
espacements irréguliers. Ce script :
  - supprime les pixels parasites (quasi transparents ou isolés) ;
  - détecte les 4 personnages ;
  - les recolle dans 4 cases de CELL_W x CELL_H, centrés horizontalement
    et posés sur la même ligne de pieds (FEET_Y) ;
  - réduit les planches trop grandes (SCALE) en plus proche voisin.

Utilisation : python tools/normaliser_sprites.py
Les originaux ne sont pas modifiés ; le résultat va dans normalized/.
"""

from collections import deque
from pathlib import Path

from PIL import Image

RACINE = Path(__file__).resolve().parent.parent
SOURCE = RACINE / "assets" / "images" / "sprites" / "player"
SORTIE = SOURCE / "normalized"

CELL_W, CELL_H = 96, 128
FEET_Y = 120          # ligne des pieds dans la case (en pixels depuis le haut)
FRAMES = 4
ALPHA_MIN = 32        # en dessous : pixel considéré comme vide
TAILLE_MIN = 40       # composante plus petite : parasite

PLANCHES = {
    "player_walk_front.png": 1.0,
    "player_walk_back.png": 1.0,
    "player_walk_left.png": 1.0,
    "player_walk_right.png": 1.0,
    "player_idle_front.png": 103 / 141,  # dessinée environ 1,37x trop grande
    "player_idle_back.png": 1.0,
    "player_idle_left.png": 1.0,
    "player_idle_right.png": 1.0,
}


def composantes(img):
    """Composantes connexes (8-voisinage) des pixels opaques."""
    w, h = img.size
    a = img.getchannel("A").load()
    vu = [[False] * w for _ in range(h)]
    res = []
    for y in range(h):
        for x in range(w):
            if vu[y][x] or a[x, y] < ALPHA_MIN:
                continue
            pile, pts = deque([(x, y)]), []
            vu[y][x] = True
            while pile:
                cx, cy = pile.popleft()
                pts.append((cx, cy))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and not vu[ny][nx] and a[nx, ny] >= ALPHA_MIN:
                            vu[ny][nx] = True
                            pile.append((nx, ny))
            res.append(pts)
    return res


def nettoyer(img):
    """Image ne gardant que les grosses composantes ; renvoie aussi leurs bornes x."""
    propre = Image.new("RGBA", img.size, (0, 0, 0, 0))
    src, dst = img.load(), propre.load()
    bornes = []
    for pts in composantes(img):
        if len(pts) < TAILLE_MIN:
            continue
        for p in pts:
            dst[p] = src[p]
        xs = [p[0] for p in pts]
        bornes.append((min(xs), max(xs), len(pts)))
    return propre, bornes


def decouper(img, bornes):
    """Regroupe les composantes en FRAMES colonnes de personnages."""
    w = img.size[0]
    bornes.sort()
    groupes = []
    for x0, x1, _ in bornes:
        if groupes and x0 <= groupes[-1][1] + 4:
            groupes[-1][1] = max(groupes[-1][1], x1)
        else:
            groupes.append([x0, x1])
    if len(groupes) == FRAMES:
        return [(g[0], g[1] + 1) for g in groupes]
    # Personnages qui se touchent : on coupe l'étendue totale en parts égales.
    x0, x1 = groupes[0][0], groupes[-1][1] + 1
    pas = (x1 - x0) / FRAMES
    print(f"    {len(groupes)} groupe(s) trouvé(s) : découpe régulière (pas {pas:.1f} px)")
    return [(round(x0 + i * pas), round(x0 + (i + 1) * pas)) for i in range(FRAMES)]


def traiter(nom, echelle):
    img = Image.open(SOURCE / nom).convert("RGBA")
    if echelle != 1.0:
        w, h = img.size
        img = img.resize((round(w * echelle), round(h * echelle)), Image.NEAREST)
    img, bornes = nettoyer(img)
    planche = Image.new("RGBA", (CELL_W * FRAMES, CELL_H), (0, 0, 0, 0))
    tailles = []
    for i, (x0, x1) in enumerate(decouper(img, bornes)):
        frame = img.crop((x0, 0, x1, img.size[1]))
        bb = frame.getbbox()
        frame = frame.crop(bb)
        fw, fh = frame.size
        tailles.append((fw, fh))
        if fw > CELL_W - 8 or fh > FEET_Y:
            raise ValueError(f"{nom} frame {i} trop grande : {fw}x{fh}")
        # Centrage sur la tête (40 % du haut) : les jambes qui bougent
        # ne font pas trembler le personnage d'une frame à l'autre.
        tete = frame.crop((0, 0, fw, max(1, int(fh * 0.4)))).getbbox()
        centre = (tete[0] + tete[2]) / 2
        px = i * CELL_W + round(CELL_W / 2 - centre)
        py = FEET_Y - fh
        planche.alpha_composite(frame, (px, py))
    planche.save(SORTIE / nom)
    print(f"  {nom}: frames {tailles}")


# Pose de mort (Mark allongé) : une seule image, dessinée bien plus grande que les
# autres planches. Réduite pour que la tête garde la taille qu'elle a debout, puis
# posée dans une case plus large (le corps est couché) avec la même ligne de sol.
MORT = "player_death.png"
MORT_ECHELLE = 0.6
MORT_W = 144


def traiter_mort():
    img = Image.open(SOURCE / MORT).convert("RGBA")
    img = img.resize((round(img.width * MORT_ECHELLE), round(img.height * MORT_ECHELLE)), Image.NEAREST)
    img, _ = nettoyer(img)
    img = img.crop(img.getbbox())
    if img.width > MORT_W - 4 or img.height > FEET_Y:
        raise ValueError(f"{MORT} trop grande : {img.size}")
    case = Image.new("RGBA", (MORT_W, CELL_H), (0, 0, 0, 0))
    case.alpha_composite(img, ((MORT_W - img.width) // 2, FEET_Y - img.height))
    case.save(SORTIE / MORT)
    print(f"  {MORT}: {img.size} dans une case de {MORT_W}x{CELL_H}")


def main():
    SORTIE.mkdir(exist_ok=True)
    for nom, echelle in PLANCHES.items():
        traiter(nom, echelle)
    traiter_mort()


if __name__ == "__main__":
    main()
