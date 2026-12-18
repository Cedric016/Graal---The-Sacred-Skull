"""Prépare la boîte de dialogue du jeu à partir de assets/images/ui/dialogue/dialogue_box.png.

L'image d'origine (2140 x 735) est trop haute une fois mise à la largeur de l'écran.
Ce script :
  - efface la flèche dessinée dans la boîte (elle est affichée à part, animée) ;
  - allonge la zone de texte (en répétant un morceau du milieu) puis réduit le tout,
    pour obtenir une boîte de LARGEUR px de large aux bordures nettes ;
  - découpe chaque portrait à la forme du cadre octogonal de gauche ;
  - écrit ui/dialogue/jeu/disposition.json : position du portrait, du nom, du texte
    et de la flèche dans la boîte finale (lue par scripts/dialogue.gd).

Utilisation : python tools/preparer_dialogue.py [dossier d'aperçu]
"""

import json
import sys
from collections import deque
from pathlib import Path

from PIL import Image, ImageFilter

RACINE = Path(__file__).resolve().parent.parent
UI = RACINE / "assets/images/ui/dialogue"
SORTIE = UI / "jeu"
SPR = RACINE / "assets/images/sprites"

ECHELLE = 0.36        # réduction de la boîte d'origine
LARGEUR = 1200        # largeur finale à l'écran

# Repères mesurés dans l'image d'origine
FENETRE_PORTRAIT = (123, 121, 446, 575)    # intérieur du cadre du portrait
PLAQUE_NOM = (545, 160, 1012, 257)         # intérieur de la plaque du nom
TEXTE = (560, 282, 2010, 580)              # zone du texte (sous la plaque)
FLECHE = (1922, 532, 2008, 584)            # flèche dessinée à effacer
PLAQUE_BANDE = (90, 300)                   # lignes occupées par la plaque du nom
PLAQUE_MILIEU = (610, 960)                 # briques du milieu de la plaque (répétées)
PLAQUE_POINTE = (980, 1150)                # pointe droite de la plaque (déplacée)
PLAQUE_AJOUT = 260                         # allongement de la plaque (« L'homme mystérieux »)
MILIEU = (1170, 1700)                      # morceau répété (après le losange du bas, x 1078-1150)

# Portraits : nom -> (fichier, part gardée en haut de l'image : on cadre le visage)
PORTRAITS = {
    "mark": (SPR / "player/player_portrait.png", 1.0),
    "homme": (SPR / "mysterious_man/mysterious_man_portrait.png", 1.0),
}


def effacer_fleche(im):
    """Recouvre la flèche par la texture de pierre située juste à gauche."""
    x0, y0, x1, y1 = FLECHE
    patch = im.crop((x0 - 130, y0, x1 - 130, y1))
    im.paste(patch, (x0, y0))


def meilleure_fin(im, m0, m1):
    """Fin du morceau répété (autour de m1) qui se raccorde le mieux au début m0 :
    la colonne m1 - 1 doit ressembler à la colonne m0 - 1 (bordures haut et bas)."""
    px = im.load()
    def ecart(x):
        total = 0
        for y in list(range(200, 300)) + list(range(560, 650)):
            a, b = px[x, y], px[m0 - 1, y]
            total += sum(abs(a[k] - b[k]) for k in range(4))
        return total
    return min(range(m1 - 80, m1 + 1), key=ecart) + 1


def allonger(im, largeur_source):
    """Allonge la boîte jusqu'à largeur_source en répétant MILIEU (raccord sur les bordures)."""
    m0, m1 = MILIEU
    m1 = meilleure_fin(im, m0, m1)
    gauche = im.crop((0, 0, m0, im.height))
    droite = im.crop((m1, 0, im.width, im.height))
    morceau = im.crop((m0, 0, m1, im.height))
    reste = largeur_source - gauche.width - droite.width
    out = Image.new("RGBA", (largeur_source, im.height))
    out.paste(gauche, (0, 0))
    x = gauche.width
    while reste > 0:
        part = morceau if reste >= morceau.width else morceau.crop((morceau.width - reste, 0, morceau.width, im.height))
        out.paste(part, (x, 0))
        x += part.width
        reste -= part.width
    out.paste(droite, (x, 0))
    return out, largeur_source - im.width


def allonger_plaque(im):
    """Allonge la plaque du nom de PLAQUE_AJOUT px : pointe droite décalée, briques répétées.
    (À faire après allonger() : la plaque déborde alors sur la zone qui n'est plus répétée.)"""
    y0, y1 = PLAQUE_BANDE
    p0, p1 = PLAQUE_POINTE
    pointe = im.crop((p0, y0, p1, y1))
    m0, m1 = PLAQUE_MILIEU
    briques = im.crop((m0, y0, m1, y1))
    x = m1
    while x < m1 + PLAQUE_AJOUT + (p0 - m1):
        im.paste(briques, (x, y0))
        x += briques.width
    im.paste(pointe, (p0 + PLAQUE_AJOUT, y0))


def masque_fenetre(im):
    """Forme exacte de l'intérieur du cadre du portrait (octogone), dans l'image d'origine."""
    x0, y0, x1, y1 = FENETRE_PORTRAIT
    px = im.load()
    sombre = lambda p: p[3] > 200 and max(p[:3]) < 75
    depart = ((x0 + x1) // 2, (y0 + y1) // 2)
    vu = {depart}
    pile = deque([depart])
    while pile:
        x, y = pile.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if x0 - 4 <= nx <= x1 + 4 and y0 - 4 <= ny <= y1 + 4 and (nx, ny) not in vu and sombre(px[nx, ny]):
                vu.add((nx, ny))
                pile.append((nx, ny))
    masque = Image.new("L", (x1 - x0 + 9, y1 - y0 + 9), 0)
    m = masque.load()
    # remplit chaque ligne entre ses extrêmes (bouche les craquelures claires)
    lignes = {}
    for x, y in vu:
        a, b = lignes.get(y, (x, x))
        lignes[y] = (min(a, x), max(b, x))
    for y, (a, b) in lignes.items():
        for x in range(a, b + 1):
            m[x - x0 + 4, y - y0 + 4] = 255
    bb = masque.getbbox()
    masque = masque.crop(bb)
    return masque, (x0 - 4 + bb[0], y0 - 4 + bb[1])


def portrait(fichier, masque, couvrir=True, halo=(96, 74, 46)):
    """Portrait découpé à la forme de la fenêtre.
    couvrir : le portrait remplit la fenêtre, cadré en haut (visage) ;
    sinon il est réduit pour tenir entier, centré (icône, objet)."""
    src = Image.open(fichier).convert("RGBA")
    src = src.crop(src.getbbox())
    w, h = masque.size
    if couvrir:
        e = max(w / src.width, h / src.height) * 1.04
        r = src.resize((round(src.width * e), round(src.height * e)), Image.LANCZOS)
        x = (r.width - w) // 2
        r = r.crop((x, 0, x + w, h))
        pos = (0, 0)
    else:
        e = min(w * 0.78 / src.width, h * 0.7 / src.height)
        r = src.resize((round(src.width * e), round(src.height * e)), Image.LANCZOS)
        pos = ((w - r.width) // 2, (h - r.height) // 2)
    fond = Image.new("RGBA", (w, h), (34, 28, 26, 255))   # fond de la fenêtre (pierre sombre)
    lueur = Image.radial_gradient("L").resize((w, h)).point(lambda v: int((255 - v) * 0.35))
    fond.paste(halo + (255,), (0, 0), lueur)              # halo derrière le personnage
    fond.alpha_composite(r, pos)
    # ombre intérieure sur les bords du cadre
    bord = masque.filter(ImageFilter.MinFilter(9)).filter(ImageFilter.GaussianBlur(5))
    ombre = Image.new("RGBA", (w, h), (0, 0, 0, 150))
    ombre.putalpha(Image.eval(bord, lambda v: 150 - v * 150 // 255))
    fond.alpha_composite(ombre)
    fond.putalpha(masque)
    return fond


def portrait_gardien(masque):
    """Le gardien n'a pas de portrait : buste agrandi depuis son sprite (pixel art net)."""
    planche = SPR / "guardian/normalized/idle.png"
    if not planche.exists():
        return None
    src = Image.open(planche).convert("RGBA").crop((0, 0, 128, 144))
    bb = src.getbbox()
    buste = src.crop((bb[0], bb[1], bb[2], bb[1] + int((bb[3] - bb[1]) * 0.55)))
    tmp = SORTIE / "_gardien_tmp.png"
    e = max(masque.size[0] / buste.width, masque.size[1] / buste.height) * 1.05
    buste.resize((round(buste.width * e), round(buste.height * e)), Image.NEAREST).save(tmp)
    p = portrait(tmp, masque)
    tmp.unlink()
    return p


def main():
    SORTIE.mkdir(exist_ok=True)
    boite = Image.open(UI / "dialogue_box.png").convert("RGBA")
    masque, (mx, my) = masque_fenetre(boite)
    effacer_fleche(boite)
    largeur_source = round(LARGEUR / ECHELLE)
    boite, ajout = allonger(boite, largeur_source)
    allonger_plaque(boite)
    finale = boite.resize((LARGEUR, round(boite.height * ECHELLE)), Image.LANCZOS)
    finale.save(SORTIE / "boite.png")

    s = ECHELLE
    rect = lambda r, dx=0: [round(r[0] * s), round(r[1] * s), round((r[2] + dx) * s), round(r[3] * s)]
    masque_final = masque.resize((round(masque.width * s), round(masque.height * s)), Image.LANCZOS)
    dispo = {
        "taille": list(finale.size),
        "portrait": [round(mx * s), round(my * s), masque_final.width, masque_final.height],
        "nom": rect((PLAQUE_NOM[0], PLAQUE_NOM[1], PLAQUE_NOM[2] + PLAQUE_AJOUT, PLAQUE_NOM[3])),
        "texte": rect(TEXTE, ajout),
        "fleche": [round(((FLECHE[0] + FLECHE[2]) / 2 + ajout) * s), round((FLECHE[1] + FLECHE[3]) / 2 * s)],
        "portraits": [],
    }
    for nom, (fichier, _) in PORTRAITS.items():
        if fichier.exists():
            portrait(fichier, masque_final).save(SORTIE / f"portrait_{nom}.png")
            dispo["portraits"].append(nom)
    g = portrait_gardien(masque_final)
    if g:
        g.save(SORTIE / "portrait_gardien.png")
        dispo["portraits"].append("gardien")
    # La stèle (son sprite, runes allumées) et le narrateur (icône de dialogue)
    stele = RACINE / "assets/images/cartes/objets/stele_active.png"
    if stele.exists():
        portrait(stele, masque_final, couvrir=False, halo=(40, 90, 60)).save(SORTIE / "portrait_stele.png")
        dispo["portraits"].append("stele")
    portrait(UI / "dialogue_icon.png", masque_final, couvrir=False).save(SORTIE / "portrait_narrateur.png")
    dispo["portraits"].append("narrateur")
    (SORTIE / "disposition.json").write_text(json.dumps(dispo, indent=2), encoding="utf-8")
    print("boîte", finale.size, "| portraits :", ", ".join(dispo["portraits"]))

    if len(sys.argv) > 1:   # aperçu : la boîte avec chaque portrait
        ap = Image.new("RGBA", (LARGEUR + 40, (finale.height + 20) * len(dispo["portraits"]) + 20), (60, 70, 60, 255))
        for i, nom in enumerate(dispo["portraits"]):
            y = 20 + i * (finale.height + 20)
            ap.alpha_composite(finale, (20, y))
            p = Image.open(SORTIE / f"portrait_{nom}.png")
            ap.alpha_composite(p, (20 + dispo["portrait"][0], y + dispo["portrait"][1]))
        ap.save(Path(sys.argv[1]) / "dialogue_apercu.png")


if __name__ == "__main__":
    main()
