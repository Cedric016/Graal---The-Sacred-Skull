"""Découpe et normalise les planches du gardien, de l'homme mystérieux et des portes.

Les planches de l'équipe n'ont pas toutes la même échelle ni des images de même
largeur. Ce script :
  - repère chaque image de la planche (colonnes transparentes entre les images) ;
  - retire la bulle « … » des planches de discussion ;
  - met chaque planche à la même taille de personnage (pieds alignés en bas) ;
  - écrit des bandes régulières dans <personnage>/normalized/ et une SpriteFrames .tres.

Comme pour Mark (tools/normaliser_sprites.py) : pieds à 8 px du bas de la case.

Utilisation : python tools/normaliser_pnj.py
"""

from pathlib import Path

from PIL import Image

RACINE = Path(__file__).resolve().parent.parent
SPR = RACINE / "assets" / "images" / "sprites"

# personnage : (dossier, hauteur visée en px, case (l, h), {animation: (fichier, fps)})
PERSONNAGES = {
    "gardien": ("guardian", 124, (128, 144), {
        "idle": ("guardian_idle_front", 4),
        "parle": ("guardian_discussion", 5),
        "idle_left": ("guardian_idle_left", 4),
        "idle_right": ("guardian_idle_right", 4),
    }),
    "homme_mysterieux": ("mysterious_man", 100, (96, 128), {
        "idle": ("mysterious_man_idle_front", 4),
        "parle": ("mysterious_man_talking", 5),
        "idle_left": ("mysterious_man_idle_left", 4),
        "idle_right": ("mysterious_man_idle_right", 4),
        "walk_down": ("mysterious_man_walk_down", 6),
    }),
}


def segments(im):
    """Plages de colonnes non transparentes : une par image de la planche."""
    a = im.split()[3]
    largeur, hauteur = im.size
    pleines = [any(a.getpixel((x, y)) > 10 for y in range(0, hauteur, 2)) for x in range(largeur)]
    out, debut = [], None
    for x, plein in enumerate(pleines + [False]):
        if plein and debut is None:
            debut = x
        elif not plein and debut is not None:
            if x - debut > 4:          # ignore les poussières d'un pixel
                out.append((debut, x))
            debut = None
    return out


def composantes(im):
    """Composantes connexes du masque alpha (sur une grille réduite de moitié)."""
    a = im.split()[3].resize((im.width // 2, im.height // 2))
    w, h = a.size
    px = a.load()
    vu = [[False] * w for _ in range(h)]
    out = []
    for y0 in range(h):
        for x0 in range(w):
            if vu[y0][x0] or px[x0, y0] <= 10:
                continue
            pile, pts = [(x0, y0)], []
            vu[y0][x0] = True
            while pile:
                x, y = pile.pop()
                pts.append((x, y))
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= nx < w and 0 <= ny < h and not vu[ny][nx] and px[nx, ny] > 10:
                        vu[ny][nx] = True
                        pile.append((nx, ny))
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]
            out.append(dict(n=len(pts), boite=(min(xs) * 2, min(ys) * 2, max(xs) * 2 + 2, max(ys) * 2 + 2)))
    return out


def couper_bulle(im):
    """La bulle « … » touche parfois la tête par sa pointe : on coupe à la ligne la plus
    étroite entre la bulle et le haut de la tête (dans le premier tiers de l'image)."""
    a = im.split()[3]
    largeurs = [sum(1 for x in range(im.width) if a.getpixel((x, y)) > 10) for y in range(im.height // 3)]
    debut = next((y for y, l in enumerate(largeurs) if l), None)
    if debut is None:
        return im
    haut_bulle = max(largeurs[debut:debut + 40])
    y_coupe = min(range(debut + 10, len(largeurs)), key=lambda y: largeurs[y])
    if largeurs[y_coupe] > 0.5 * haut_bulle:
        return im
    im = im.copy()
    im.paste((0, 0, 0, 0), (0, 0, im.width, y_coupe + 1))
    return im


def sans_bulle(im):
    """Efface les petites formes posées au-dessus de la tête (bulle de dialogue)."""
    comps = composantes(im)
    if not comps:
        return im
    corps = max(comps, key=lambda c: c["n"])
    haut, hauteur = corps["boite"][1], corps["boite"][3] - corps["boite"][1]
    im = im.copy()
    for c in comps:
        if c is not corps and c["boite"][3] <= haut + 0.15 * hauteur and c["n"] < 0.2 * corps["n"]:
            im.paste((0, 0, 0, 0), c["boite"])
    return im


def images(fichier):
    planche = Image.open(SPR / fichier).convert("RGBA")
    out = []
    for x0, x1 in segments(planche):
        im = sans_bulle(planche.crop((x0, 0, x1, planche.height)))
        if "discussion" in fichier:
            im = couper_bulle(im)
        out.append(im.crop(im.getbbox()))
    return out


def ecrire_frames(nom, dossier, case, anims):
    lignes = ['[gd_resource type="SpriteFrames" format=3]', ""]
    subs, blocs = [], []
    for i, (anim, (n, fps)) in enumerate(anims.items()):
        lignes.append(f'[ext_resource type="Texture2D" path="res://assets/images/sprites/{dossier}/normalized/{anim}.png" id="{i + 1}"]')
        ids = []
        for k in range(n):
            ids.append(f"{anim}_{k}")
            subs.append(f'[sub_resource type="AtlasTexture" id="{anim}_{k}"]\natlas = ExtResource("{i + 1}")\n'
                        f"region = Rect2({k * case[0]}, 0, {case[0]}, {case[1]})\n")
        cadres = ", ".join('{\n"duration": 1.0,\n"texture": SubResource("%s")\n}' % s for s in ids)
        blocs.append('{\n"frames": [' + cadres + f'],\n"loop": true,\n"name": &"{anim}",\n"speed": {float(fps)}\n}}')
    texte = "\n".join(lignes) + "\n\n" + "\n".join(subs) + "\n[resource]\nanimations = [" + ", ".join(blocs) + "]\n"
    (SPR / dossier / f"{nom}_frames.tres").write_text(texte, encoding="utf-8", newline="\n")


def normaliser(nom, dossier, hauteur, case, anims):
    sortie = SPR / dossier / "normalized"
    sortie.mkdir(exist_ok=True)
    resume = {}
    for anim, (fichier, fps) in anims.items():
        ims = images(f"{dossier}/{fichier}.png")
        k = hauteur / max(im.height for im in ims)   # une échelle par planche
        bande = Image.new("RGBA", (case[0] * len(ims), case[1]), (0, 0, 0, 0))
        for i, im in enumerate(ims):
            im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
            if im.width > case[0]:  # ne dépasse jamais la case
                r = case[0] / im.width
                im = im.resize((case[0], max(1, round(im.height * r))), Image.LANCZOS)
            bande.alpha_composite(im, (i * case[0] + (case[0] - im.width) // 2, case[1] - 8 - im.height))
        bande.save(sortie / f"{anim}.png")
        resume[anim] = (len(ims), fps)
    ecrire_frames(nom, dossier, case, resume)
    return resume


def portes():
    """Porte de pierre de l'équipe : image fermée et image ouverte, recadrées."""
    sortie = SPR / "doors" / "normalized"
    sortie.mkdir(exist_ok=True)
    for fichier in ("stone_door", "wooden_door"):
        ims = images(f"doors/{fichier}.png")
        ims[0].save(sortie / f"{fichier}_closed.png")
        ims[1].save(sortie / f"{fichier}_open.png")


if __name__ == "__main__":
    for nom, (dossier, hauteur, case, anims) in PERSONNAGES.items():
        print(nom, normaliser(nom, dossier, hauteur, case, anims))
    portes()
    print("portes OK")
