"""Construit les 5 salles de GRAAL en TileMap, avec des tuiles dessinées de zéro.

  foret.tscn        l'orée de la forêt : l'histoire commence ici, devant le donjon
  donjon.tscn       salle principale : relie toutes les pièces
  reservoir.tscn    minijeu des explosifs     (clé 1)
  armurerie.tscn    minijeu de l'armurerie    (clé 2)
  laboratoire.tscn  minijeu de la clé brisée  (clé 3)
  relique.tscn      le crâne sacré (fin du jeu)

Principe (pour que Mark ne traverse rien) :
  - sol, murs et eau = tuiles ; murs et eau ont une collision ;
  - portes, piliers, statues… = sprites séparés, collision à leur base,
    triés en profondeur avec Mark (y_sort).

Écran : 1280 x 720. Grille : 20 x 11 tuiles de 64 px (tuiles de 32 px affichées x2),
plus une ligne 11 coupée par le bord de l'écran (16 px visibles) : 11 x 64 = 704 seulement.
  ligne 0 : dessus du mur du fond · ligne 1 : face de briques
  lignes 2 à 9 : sol · lignes 10 et 11 : mur du bas · colonnes 0 et 19 : murs latéraux

Utilisation :
  python tools/construire_cartes.py <dossier des aperçus>
"""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import dessiner_tuiles  # noqa: E402

RACINE = Path(__file__).resolve().parent.parent
APERCUS = Path(sys.argv[1])
CARTES = "assets/images/cartes"
SPR = "assets/images/sprites"
T, E = 32, 64
COLS, LIGNES = 20, 11

CLE1, CLE2, CLE3 = ("minijeu_explosifs_reussi", "minijeu_armurerie_reussi",
                    "minijeu_laboratoire_reussi")
CLAIR, SOMBRE = "F3EFE6", "14161F"
AUTEL = "autel_complet"   # posé quand les trois clés sont sur l'autel (scripts/autel.gd)


def sprites_autel():
    """Autel vide / complet et les trois clés dans leurs empreintes (positions relatives)."""
    return [eq("Sprite", f"{SPR}/relics/pedestal_empty.png", (0, 0), (AUTEL, False)),
            eq("SpriteActif", f"{SPR}/relics/pedestal_active.png", (0, 0), (AUTEL, True)),
            eq("Cle1", f"{SPR}/relics/key_complete.png", (-36, 1), ("cle_1_posee", True), ech=0.32, dec=64),
            eq("Cle2", f"{SPR}/relics/key_complete.png", (0, 1), ("cle_2_posee", True), ech=0.32, dec=70),
            eq("Cle3", f"{SPR}/relics/key_complete.png", (36, 1), ("cle_3_posee", True), ech=0.32, dec=64)]


def px(c, r):
    """Coin haut-gauche d'une tuile, en pixels écran."""
    return c * E, r * E


def centre(c, r):
    return c * E + E / 2, r * E + E / 2


# --- Plans ----------------------------------------------------------------------

def plan(sol_de, gauche=(), droite=(), bas=(9, 10), escalier_bas=False, graine=1):
    """sol_de(c, r, rng) -> nom de tuile du sol (ou None pour le sol par défaut)."""
    rng = random.Random(graine)
    sol, murs = {}, {}

    def dalle(r):
        if r == 2:
            return "sol_ombre" if rng.random() < 0.8 else "sol_ombre_2"
        x = rng.random()
        return "sol_1" if x < 0.45 else "sol_2" if x < 0.8 else "sol_3" if x < 0.92 else "sol_4"

    for r in range(2, 10):
        for c in range(1, COLS - 1):
            sol[(c, r)] = sol_de(c, r, rng) or dalle(r)
    for c in range(COLS):
        murs[(c, 0)] = "chaperon" if c % 3 else "chaperon_2"
        murs[(c, 1)] = "chaperon" if c in (0, COLS - 1) else ("briques" if c % 2 else "briques_2")
    for r in range(2, 10):
        murs[(0, r)] = "mur_gauche"
        murs[(COLS - 1, r)] = "mur_droite"
    for c in range(1, COLS - 1):
        murs[(c, 10)] = "mur_bas"
    murs[(0, 10)] = "coin_bas_gauche"
    murs[(COLS - 1, 10)] = "coin_bas_droite"
    # Passages (sans collision : la sortie est juste derrière)
    for r in gauche:
        murs.pop((0, r))
        sol[(0, r)] = "seuil_gauche"
    for r in droite:
        murs.pop((COLS - 1, r))
        sol[(COLS - 1, r)] = "seuil_droite"
    for c in bas:
        murs.pop((c, 10))
        if escalier_bas:
            murs[(c, 10)] = "escalier"
        else:
            sol[(c, 10)] = "seuil_bas"
    # Ligne 11 : prolonge le mur et les passages jusqu'au bord de l'écran (720 px)
    for c in range(COLS):
        if c not in bas:
            murs[(c, 11)] = "chaperon" if c % 3 else "chaperon_2"
        else:
            sol[(c, 11)] = "seuil_bas_fin"
    return sol, murs


def bassin(c0, r0, c1, r1):
    """Bassin d'eau rectangulaire (bornes incluses) : renvoie {(c, r): tuile}."""
    out = {}
    for r in range(r0, r1 + 1):
        for c in range(c0, c1 + 1):
            h, b, g, d = r == r0, r == r1, c == c0, c == c1
            nom = "eau" + ("_" if h or b or g or d else "") + ("h" if h else "b" if b else "") + \
                  ("g" if g else "d" if d else "")
            out[(c, r)] = nom.replace("eau_", "eau_") if nom != "eau_" else "eau"
    return out


# --- Raccourcis d'objets ----------------------------------------------------------

def eq(nom, chemin, pied, drapeau=None, ech=1.0, nb=1, obstacle=None, rot=0.0, dec=0, net=False, fps=8):
    """Sprite posé par son pied (bas-centre de sa partie visible), coordonnées écran."""
    return dict(nom=nom, chemin=chemin, pied=pied, drapeau=drapeau, ech=ech, nb=nb,
                obstacle=obstacle, rot=rot, dec=dec, net=net, fps=fps)


def equipe(nom, fichier, pied, drapeau=None, **kw):
    return eq(nom, f"{SPR}/{fichier}", pied, drapeau, **kw)


def pilier(nom, x, y):
    return eq(nom, f"{CARTES}/objets/pilier.png", (x, y), ech=2.0, obstacle=(50, 22), net=True)


def torche(nom, x):
    return equipe(nom, "decorations/torch_lit.png", (x, 120), nb=4)


def porte_fond(nom, c, fermee, drapeau=None):
    """Porte dans le mur du fond (colonnes c et c+1). Fermée tant que le drapeau n'est pas posé."""
    out = [dict(nom=f"{nom}Ouverte", image="porte_ouverte", pos=px(c, 0), drapeau=(drapeau, True) if drapeau else None)]
    if drapeau:
        out.append(dict(nom=f"{nom}Fermee", image=fermee, pos=px(c, 0), drapeau=(drapeau, False)))
    return out


def grille_cote(nom, col, r, drapeau):
    return [dict(nom=nom, image="grille_laterale", pos=px(col, r), drapeau=(drapeau, False))]


def piege(c, r):
    return centre(c, r)


def personnage(nom, pos, nom_affiche, dialogue_id, frames, case, dialogue_apres="", drapeau_apres="", hauteur=140):
    """PNJ animé (sprites normalisés de l'équipe, voir tools/normaliser_pnj.py). pos = pieds."""
    return dict(nom=nom, pos=pos, nom_affiche=nom_affiche, dialogue_id=dialogue_id, frames=frames, case=case,
                dialogue_apres=dialogue_apres, drapeau_apres=drapeau_apres, hauteur=hauteur)


GARDIEN = dict(frames=f"{SPR}/guardian/gardien_frames.tres", case=(128, 144))
HOMME = dict(frames=f"{SPR}/mysterious_man/homme_mysterieux_frames.tres", case=(96, 128))


def retour_donjon(repere):
    return [dict(nom="SortieDonjon", centre=(640, 690), taille=(128, 40), libelle="Donjon", drapeau="",
                 message="", destination="res://scenes/donjon.tscn", repere=repere)]


ETIQUETTE_RETOUR = [("EtiquetteRetour", "Retour au donjon", (490, 600), 300)]

MSG = {
    "armurerie": "La grille de l'armurerie est verrouillée. Il faut la clé du réservoir.",
    "relique": "La grille de la relique est scellée. Dépose les trois clés sur l'autel pour l'ouvrir.",
    "labo": "La grille du laboratoire est verrouillée. Il faut d'abord réussir l'armurerie.",
}


# --- Les 5 salles -------------------------------------------------------------------

def sol_donjon(c, r, rng):
    if c in (9, 10) and r >= 2:  # allée centrale
        return "sol_1"
    return None


def sol_reservoir(c, r, rng):
    eau = {**bassin(1, 2, 6, 4), **bassin(13, 2, 18, 4), **bassin(1, 7, 4, 9), **bassin(15, 7, 18, 9)}
    return eau.get((c, r))


def sol_armurerie(c, r, rng):
    if 6 <= c <= 13 and 3 <= r <= 8:
        return "metal" if (c + r) % 2 else "metal_2"
    return None


def sol_labo(c, r, rng):
    if r > 2 and rng.random() < 0.3:
        return "sol_vert" if rng.random() < 0.6 else "sol_vert_2"
    return None


def sol_relique(c, r, rng):
    if c == 9 and r >= 5:
        return "tapis_hg" if r == 5 else "tapis_g"
    if c == 10 and r >= 5:
        return "tapis_hd" if r == 5 else "tapis_d"
    return None


LIEUX = [
    dict(
        fichier="donjon", racine="Donjon", nom_lieu="donjon", titre="Le donjon", couleur_fond="14161F",
        teinte=None, dialogue_arrivee="intro",
        plan=dict(sol_de=sol_donjon, gauche=(3, 4, 7, 8), droite=(5, 6), escalier_bas=True, graine=7),
        portes=porte_fond("Relique", 9, "porte_grille", AUTEL)
        + grille_cote("GrilleArmurerie", 0, 7, CLE1) + grille_cote("GrilleLabo", 19, 5, CLE2),
        decor=[
            torche("Torche1", 352), torche("Torche2", 928),
            torche("Torche3", 160), torche("Torche4", 1120),
            equipe("StatueGauche", "decorations/statue_knight.png", (520, 178), ech=0.8, obstacle=(44, 18)),
            equipe("StatueDroite", "decorations/statue_knight.png", (760, 178), ech=0.8, obstacle=(44, 18)),
            pilier("Pilier1", 352, 300), pilier("Pilier2", 928, 300),
            pilier("Pilier3", 352, 560), pilier("Pilier4", 928, 560),
            equipe("Tonneau", "decorations/barrel_wood.png", (110, 632), obstacle=(52, 20)),
            equipe("Caisse", "decorations/crate_wood.png", (1170, 632), obstacle=(52, 20)),
            equipe("Amphore", "decorations/amphora_intact.png", (1170, 200), obstacle=(44, 16)),
        ],
        pieges=[piege(4, 6), piege(15, 8), piege(12, 3), piege(7, 8)],
        cercles=[],
        pnjs=[personnage("Gardien", (520, 600), "Le gardien", "gardien_accueil", dialogue_apres="gardien_conseil",
                         drapeau_apres="vu_gardien", hauteur=150, **GARDIEN)],
        sorties=[
            dict(nom="SortieReservoir", centre=(24, 256), taille=(48, 128), libelle="Réservoir", drapeau="",
                 message="", destination="res://scenes/reservoir.tscn", repere="Depart"),
            dict(nom="SortieArmurerie", centre=(24, 512), taille=(48, 128), libelle="Armurerie", drapeau=CLE1,
                 message=MSG["armurerie"], destination="res://scenes/armurerie.tscn", repere="Depart"),
            dict(nom="SortieLaboratoire", centre=(1256, 384), taille=(48, 128), libelle="Laboratoire",
                 drapeau=CLE2, message=MSG["labo"], destination="res://scenes/laboratoire.tscn", repere="Depart"),
            dict(nom="SortieRelique", centre=(640, 150), taille=(128, 44), libelle="Relique", drapeau=AUTEL,
                 message=MSG["relique"], destination="res://scenes/relique.tscn", repere="Depart"),
            dict(nom="SortieForet", centre=(640, 692), taille=(128, 28), libelle="Forêt", drapeau="",
                 message="", destination="res://scenes/foret.tscn", repere="DepuisDonjon"),
        ],
        reperes={"Depart": (640, 610), "DepuisReservoir": (130, 256), "DepuisArmurerie": (130, 512),
                 "DepuisLaboratoire": (1150, 384), "DepuisRelique": (640, 230), "DepuisForet": (640, 600)},
        etiquettes=[("EtiquetteReservoir", "Réservoir", (70, 200), 140),
                    ("EtiquetteArmurerie", "Armurerie", (70, 456), 140),
                    ("EtiquetteLaboratoire", "Laboratoire", (1070, 328), 140),
                    ("EtiquetteRelique", "Relique", (570, 96), 140),
                    ("EtiquetteForet", "Sortie", (700, 652), 120)],
        autel=(640, 400),
        apercus=[(), ("cle_1_posee", "cle_2_posee", "cle_3_posee", AUTEL)],
    ),
    dict(
        fichier="reservoir", racine="Reservoir", nom_lieu="reservoir", titre="Le réservoir",
        couleur_fond="3B2A1E", teinte=(0.93, 0.96, 1.0), dialogue_arrivee="reservoir_arrivee",
        minijeu_scene="res://scenes/minijeux/minijeu_explosifs.tscn", minijeu_nom="explosifs",
        dialogue_reussite="reservoir_reussi", dialogue_regles="explosifs_regles",
        plan=dict(sol_de=sol_reservoir, graine=11),
        portes=[], pieges=[], cercles=[],
        decor=[
            torche("Torche1", 160), torche("Torche2", 1120), torche("Torche3", 512), torche("Torche4", 768),
            equipe("BlocRunique", "reservoir/block_runic.png", (500, 330), obstacle=(64, 24)),
            equipe("BlocLourd", "reservoir/block_heavy.png", (780, 330), obstacle=(76, 24)),
            equipe("CaisseFer1", "reservoir/crate_iron.png", (420, 560), obstacle=(66, 24)),
            equipe("CaisseFer2", "reservoir/crate_iron.png", (860, 560), obstacle=(66, 24)),
            equipe("Tonneau", "decorations/barrel_wood.png", (350, 630), obstacle=(52, 20)),
            equipe("Caisse", "decorations/crate_wood.png", (930, 630), obstacle=(52, 20)),
        ],
        borne=dict(pos=(640, 250), drapeau=CLE1),
        sorties=retour_donjon("DepuisReservoir"),
        reperes={"Depart": (640, 590)},
        etiquettes=ETIQUETTE_RETOUR,
        apercus=[()],
    ),
    dict(
        fichier="armurerie", racine="Armurerie", nom_lieu="armurerie", titre="L'armurerie",
        couleur_fond="3A3F47", teinte=(0.9, 0.93, 1.0), dialogue_arrivee="armurerie_arrivee",
        minijeu_scene="res://scenes/minijeux/minijeu_armurerie.tscn", minijeu_nom="armurerie",
        dialogue_reussite="armurerie_reussi", dialogue_regles="armurerie_regles",
        plan=dict(sol_de=sol_armurerie, graine=13),
        portes=[], pieges=[], cercles=[],
        decor=[
            torche("Torche1", 192), torche("Torche2", 1088),
            equipe("Arbalete1", "armory/crossbow_turret.png", (420, 124), ech=0.8),
            equipe("Arbalete2", "armory/crossbow_turret.png", (860, 124), ech=0.8),
            pilier("Pilier1", 288, 300), pilier("Pilier2", 992, 300),
            pilier("Pilier3", 288, 540), pilier("Pilier4", 992, 540),
            equipe("Ratelier1", "decorations/weapon_rack.png", (130, 210), obstacle=(64, 18)),
            equipe("Ratelier2", "decorations/weapon_rack.png", (1150, 210), obstacle=(64, 18)),
            equipe("Fleche1", "armory/arrow.png", (500, 470), rot=1.2),
            equipe("Fleche2", "armory/arrow.png", (790, 420), rot=-0.9),
            equipe("Fleche3", "armory/arrow.png", (1000, 620), rot=2.1),
            equipe("Tonneau", "decorations/barrel_wood.png", (120, 632), obstacle=(52, 20)),
            equipe("Caisse", "decorations/crate_wood.png", (1160, 632), obstacle=(52, 20)),
        ],
        borne=dict(pos=(640, 270), drapeau=CLE2),
        sorties=retour_donjon("DepuisArmurerie"),
        reperes={"Depart": (640, 590)},
        etiquettes=ETIQUETTE_RETOUR,
        apercus=[()],
    ),
    dict(
        fichier="laboratoire", racine="Laboratoire", nom_lieu="laboratoire", titre="Le laboratoire",
        couleur_fond="1F3B2F", teinte=(0.88, 1.0, 0.9), dialogue_arrivee="labo_arrivee",
        minijeu_scene="res://scenes/minijeux/minijeu_laboratoire.tscn", minijeu_nom="laboratoire",
        dialogue_reussite="labo_reussi", dialogue_regles="labo_regles",
        plan=dict(sol_de=sol_labo, graine=17),
        portes=[], pieges=[],
        cercles=[((640, 300), (0.45, 1.0, 0.5, 0.85))],
        decor=[
            torche("Torche1", 192), torche("Torche2", 1088),
            pilier("Pilier1", 256, 330), pilier("Pilier2", 1024, 330),
            equipe("Amphore1", "decorations/amphora_intact.png", (130, 210), obstacle=(44, 16)),
            equipe("Amphore2", "decorations/amphora_broken.png", (1150, 210)),
            equipe("Tonneau", "decorations/barrel_wood.png", (120, 632), obstacle=(52, 20)),
            equipe("Tonneau2", "decorations/barrel_wood.png", (190, 632), obstacle=(52, 20)),
            equipe("Caisse", "decorations/crate_wood.png", (1160, 632), obstacle=(52, 20)),
            equipe("Fragment1", "relics/key_fragment_1.png", (596, 392), (CLE3, False), ech=0.3, rot=0.5),
            equipe("Fragment2", "relics/key_fragment_2.png", (642, 400), (CLE3, False), ech=0.3, rot=-0.3),
            equipe("Fragment3", "relics/key_fragment_3.png", (686, 390), (CLE3, False), ech=0.3, rot=1.1),
            equipe("CleReconstituee", "relics/key_complete.png", (640, 396), (CLE3, True), ech=0.35, rot=1.57),
        ],
        borne=dict(pos=(640, 330), drapeau=CLE3),
        sorties=retour_donjon("DepuisLaboratoire"),
        reperes={"Depart": (640, 590)},
        etiquettes=ETIQUETTE_RETOUR,
        apercus=[()],
    ),
    dict(
        fichier="relique", racine="SalleRelique", nom_lieu="relique", titre="La salle de la relique",
        couleur_fond="2E1A3D", teinte=(0.96, 0.88, 1.0), dialogue_arrivee="relique_porte",
        plan=dict(sol_de=sol_relique, graine=19),
        portes=[], pieges=[],
        cercles=[((640, 250), (1.0, 0.82, 0.35, 0.9))],
        decor=[
            torche("Torche1", 192), torche("Torche2", 1088), torche("Torche3", 512), torche("Torche4", 768),
            equipe("Banniere1", "decorations/banner_royal.png", (352, 2), dec=-128, ech=0.75),
            equipe("Banniere2", "decorations/banner_royal.png", (928, 2), dec=-128, ech=0.75),
            equipe("Statue1", "decorations/statue_knight.png", (460, 330), obstacle=(48, 20)),
            equipe("Statue2", "decorations/statue_knight.png", (820, 330), obstacle=(48, 20)),
            pilier("Pilier1", 224, 300), pilier("Pilier2", 1056, 300),
            pilier("Pilier3", 224, 560), pilier("Pilier4", 1056, 560),
            equipe("Amphore1", "decorations/amphora_intact.png", (120, 632), obstacle=(44, 16)),
            equipe("Amphore2", "decorations/amphora_broken.png", (1160, 632)),
        ],
        relique=dict(pos=(640, 290), sprite=f"{SPR}/relics/the_sacred_relic.png"),
        sorties=retour_donjon("DepuisRelique"),
        reperes={"Depart": (640, 590)},
        etiquettes=ETIQUETTE_RETOUR,
        apercus=[()],
    ),
]


# --- La forêt (extérieur) -------------------------------------------------------------

OBJ = f"{CARTES}/objets"
CHEMIN_FORET = [(575, 740), (585, 640), (650, 560), (720, 480), (705, 400), (655, 330), (640, 285)]


def sol_foret():
    """Sol de la forêt (640 x 360, affiché x2) : herbe, chemin de terre, clairière devant la porte."""
    rng = random.Random(21)
    W, H = 640, 360
    im = Image.new("RGBA", (W, H))
    px = im.load()
    # bruit doux : grille grossière interpolée
    g = 12
    grille = [[rng.random() for _ in range(W // g + 2)] for _ in range(H // g + 2)]

    def bruit(x, y):
        gx, gy = x / g, y / g
        x0, y0 = int(gx), int(gy)
        fx, fy = gx - x0, gy - y0
        a = grille[y0][x0] * (1 - fx) + grille[y0][x0 + 1] * fx
        b = grille[y0 + 1][x0] * (1 - fx) + grille[y0 + 1][x0 + 1] * fx
        return a * (1 - fy) + b * fy

    pts = [(x / 2, y / 2) for x, y in CHEMIN_FORET]

    def dist_chemin(x, y):
        best = 1e9
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            dx, dy = bx - ax, by - ay
            t = max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
            best = min(best, math.hypot(x - ax - t * dx, y - ay - t * dy))
        return best

    herbes = [(52, 86, 42), (64, 102, 48), (76, 116, 54), (92, 132, 62)]
    terres = [(112, 86, 58), (138, 108, 72), (160, 128, 86)]
    for y in range(H):
        for x in range(W):
            n = bruit(x, y)
            d = dist_chemin(x, y)
            clairiere = ((x - 320) / 78) ** 2 + ((y - 150) / 30) ** 2
            largeur = 16 + 4 * n
            # ombre de la forêt sur les bords
            ombre = max(0.0, 1 - min(x, W - x) / 150) * 0.45 + max(0.0, 1 - (H - y) / 40) * 0.2
            if d < largeur or clairiere < 1 + 0.25 * n:
                t = n + rng.uniform(-0.2, 0.2)
                c = terres[0 if t < 0.35 else 1 if t < 0.75 else 2]
                bord = min(largeur - d, (1 + 0.25 * n - clairiere) * 20)
                if bord < 2.5 and rng.random() < 0.5:
                    c = herbes[1]
            else:
                t = n + rng.uniform(-0.18, 0.18) - ombre
                c = herbes[0 if t < 0.25 else 1 if t < 0.5 else 2 if t < 0.8 else 3]
            px[x, y] = c + (255,)
    d = ImageDraw.Draw(im)
    for _ in range(60):  # cailloux sur le chemin
        x, y = rng.randint(0, W - 1), rng.randint(0, H - 1)
        if dist_chemin(x, y) < 13:
            d.point((x, y), fill=(178, 166, 146))
            d.point((x + 1, y + 1), fill=(96, 78, 56))
    for i in range(9):  # dalles de la clairière
        a = math.pi * (0.1 + 0.8 * i / 8)
        cx, cy = 320 + 60 * math.cos(a), 150 - 4 + 22 * math.sin(a) * 0.6 + 8
        d.ellipse((cx - 7, cy - 4, cx + 7, cy + 4), fill=(140, 134, 124), outline=(78, 72, 66))
        d.line((cx - 5, cy - 3, cx + 4, cy - 3), fill=(168, 162, 150))
    for _ in range(900):  # touffes d'herbe et fleurs
        x, y = rng.randint(2, W - 3), rng.randint(2, H - 3)
        if dist_chemin(x, y) < 20 or ((x - 320) / 82) ** 2 + ((y - 150) / 34) ** 2 < 1:
            continue
        if rng.random() < 0.82:
            d.line((x, y, x, y - 2), fill=(40, 70, 34))
            d.point((x + 1, y - 1), fill=(104, 146, 70))
        else:
            c = rng.choice(((236, 232, 214), (240, 206, 84), (214, 120, 160), (140, 160, 230)))
            d.point((x, y), fill=c)
            d.point((x, y + 1), fill=(40, 70, 34))
    im.save(RACINE / CARTES / "foret_sol.png")


def arbre_f(nom, x, y, sorte="arbre_1"):
    if sorte == "sapin":
        return eq(nom, f"{OBJ}/sapin.png", (x, y), ech=2.0, net=True, obstacle=(26, 16))
    return eq(nom, f"{OBJ}/{sorte}.png", (x, y), ech=2.0, net=True, obstacle=(32, 16))


ARBRES = [
    (70, 150, "sapin"), (200, 120, "arbre_1"), (300, 230, "sapin"), (40, 300, "arbre_2"), (160, 270, "arbre_1"),
    (60, 430, "sapin"), (180, 400, "arbre_2"), (90, 570, "arbre_1"), (30, 720, "arbre_2"), (170, 740, "sapin"),
    (310, 720, "arbre_1"), (420, 760, "sapin"),
    (1210, 150, "sapin"), (1080, 120, "arbre_2"), (985, 230, "sapin"), (1240, 300, "arbre_1"), (1120, 270, "arbre_2"),
    (1220, 440, "sapin"), (1100, 420, "arbre_1"), (1250, 600, "arbre_2"), (1000, 720, "arbre_1"),
    (1130, 740, "sapin"), (1260, 740, "arbre_1"), (870, 760, "arbre_2"),
]

FORET = dict(
    fichier="foret", racine="Foret", nom_lieu="foret", titre="L'orée de la forêt", couleur_fond="1E2A1C",
    teinte=None, dialogue_arrivee="entree_arrivee",
    fond=f"{CARTES}/foret_sol.png",
    carte_objets=[dict(nom="Facade", chemin=f"{OBJ}/facade_donjon.png", pos=(320, -10))],
    portes=[], pieges=[], cercles=[],
    decor=[arbre_f(f"Arbre{i + 1}", x, y, s) for i, (x, y, s) in enumerate(ARBRES)] + [
        equipe("PorteFermee", "doors/normalized/stone_door_closed.png", (640, 270), ("parle_informateur", False),
               ech=0.42),
        equipe("PorteOuverte", "doors/normalized/stone_door_open.png", (640, 270), ("parle_informateur", True),
               ech=0.42),
        equipe("Torche1", "decorations/torch_lit.png", (530, 190), nb=4),
        equipe("Torche2", "decorations/torch_lit.png", (750, 190), nb=4),
        eq("Buisson1", f"{OBJ}/buisson.png", (390, 340), ech=2.0, net=True, obstacle=(56, 14)),
        eq("Buisson2", f"{OBJ}/buisson.png", (905, 345), ech=2.0, net=True, obstacle=(56, 14)),
        eq("Buisson3", f"{OBJ}/buisson.png", (260, 480), ech=2.0, net=True, obstacle=(56, 14)),
        eq("Buisson4", f"{OBJ}/buisson.png", (1030, 520), ech=2.0, net=True, obstacle=(56, 14)),
        eq("Buisson5", f"{OBJ}/buisson.png", (430, 650), ech=2.0, net=True, obstacle=(56, 14)),
        eq("Buisson6", f"{OBJ}/buisson.png", (850, 660), ech=2.0, net=True, obstacle=(56, 14)),
        eq("Rocher1", f"{OBJ}/rocher.png", (480, 560), ech=2.0, net=True, obstacle=(48, 14)),
        eq("Rocher2", f"{OBJ}/rocher.png", (980, 610), ech=2.0, net=True, obstacle=(48, 14)),
        eq("Rocher3", f"{OBJ}/rocher.png", (340, 580), ech=2.0, net=True, obstacle=(48, 14)),
        eq("Souche1", f"{OBJ}/souche.png", (880, 500), ech=2.0, net=True, obstacle=(40, 14)),
        eq("Souche2", f"{OBJ}/souche.png", (300, 400), ech=2.0, net=True, obstacle=(40, 14)),
    ],
    # façade (sauf la porte), porte fermée, et forêt dense au-dessus des côtés
    murs_rects=[(320, 0, 586, 262), (694, 0, 960, 262), (586, 0, 694, 250), (0, 0, 320, 190), (960, 0, 1280, 190)],
    pnjs=[personnage("HommeMysterieux", (800, 420), "Homme mystérieux", "informateur",
                     dialogue_apres="informateur_apres", drapeau_apres="parle_informateur", hauteur=130, **HOMME)],
    sorties=[dict(nom="SortieDonjon", centre=(640, 278), taille=(110, 34), libelle="Donjon",
                  drapeau="parle_informateur",
                  message="Avant d'entrer, je devrais écouter ce que cet homme mystérieux a à dire.",
                  destination="res://scenes/donjon.tscn", repere="DepuisForet")],
    reperes={"Depart": (590, 650), "DepuisDonjon": (640, 340)},
    etiquettes=[],
    apercus=[(), ("parle_informateur",)],
)
LIEUX.insert(0, FORET)


# --- Écriture des fichiers Godot -----------------------------------------------------

def couleur(hexa):
    r, g, b = (int(hexa[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return f"Color({r:.3f}, {g:.3f}, {b:.3f}, 1)"


def image(chemin, nb=1):
    im = Image.open(RACINE / chemin).convert("RGBA")
    if nb > 1:
        im = im.crop((0, 0, im.width // nb, im.height))
    return im


def ecrire_tileset(coords, solides):
    lignes = ['[gd_resource type="TileSet" load_steps=3 format=3]', "",
              f'[ext_resource type="Texture2D" path="res://{CARTES}/tuiles.png" id="1_tuiles"]', "",
              '[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_cartes"]',
              'texture = ExtResource("1_tuiles")', "texture_region_size = Vector2i(32, 32)"]
    for nom, (c, r) in sorted(coords.items(), key=lambda kv: (kv[1][1], kv[1][0])):
        lignes.append(f"{c}:{r}/0 = 0")
        if nom in solides:
            lignes.append(f"{c}:{r}/0/physics_layer_0/polygon_0/points = "
                          "PackedVector2Array(-16, -16, 16, -16, 16, 16, -16, 16)")
    lignes += ["", "[resource]", "tile_size = Vector2i(32, 32)", "physics_layer_0/collision_layer = 1",
               'sources/0 = SubResource("TileSetAtlasSource_cartes")', ""]
    (RACINE / CARTES / "tuiles.tres").write_text("\n".join(lignes), encoding="utf-8", newline="\n")


def donnees_tilemap(cellules, coords):
    """Format TileMapLayer : en-tête uint16 (0), puis 12 octets par cellule."""
    octets = bytearray((0, 0))
    for (c, r), nom in sorted(cellules.items(), key=lambda kv: (kv[0][1], kv[0][0])):
        ax, ay = coords[nom]
        for val in (c, r, 0, ax, ay, 0):
            octets += (val & 0xFFFF).to_bytes(2, "little")
    return "PackedByteArray(" + ", ".join(str(b) for b in octets) + ")"


class Scene:
    def __init__(self):
        self.ext, self.sub, self.noeuds, self._ids, self._frames = [], [], [], {}, {}

    def res(self, type_, chemin):
        if chemin not in self._ids:
            self._ids[chemin] = str(len(self.ext) + 1)
            self.ext.append(f'[ext_resource type="{type_}" path="{chemin}" id="{self._ids[chemin]}"]')
        return self._ids[chemin]

    def frames(self, chemin, w, h, n, fps, durees=None):
        if chemin not in self._frames:
            tex, k, ids = self.res("Texture2D", chemin), len(self._frames), []
            for i in range(n):
                ids.append(f"Atlas_{k}_{i}")
                self.sub.append(f'[sub_resource type="AtlasTexture" id="{ids[-1]}"]\n'
                                f'atlas = ExtResource("{tex}")\nregion = Rect2({i * w}, 0, {w}, {h})\n')
            durees = durees or [1.0] * n
            cadres = ", ".join('{\n"duration": %s,\n"texture": SubResource("%s")\n}' % (float(du), s)
                               for du, s in zip(durees, ids))
            self._frames[chemin] = f"Frames_{k}"
            self.sub.append(f'[sub_resource type="SpriteFrames" id="Frames_{k}"]\n'
                            'animations = [{\n"frames": [' + cadres + '],\n"loop": true,\n'
                            f'"name": &"default",\n"speed": {float(fps)}\n}}]\n')
        return self._frames[chemin]

    def forme(self, type_, **props):
        sid = f"Forme_{len(self.sub)}"
        self.sub.append(f'[sub_resource type="{type_}" id="{sid}"]\n'
                        + "".join(f"{k} = {val}\n" for k, val in props.items()))
        return sid

    def texte(self):
        return ("[gd_scene format=3]\n\n" + "\n".join(self.ext) + "\n\n" + "\n".join(self.sub)
                + "\n" + "\n".join(self.noeuds))


def script_drapeau(sc, drapeau):
    if not drapeau or not drapeau[0]:
        return ""
    return (f'script = ExtResource("{sc.res("Script", "res://scripts/selon_drapeau.gd")}")\n'
            f'drapeau = "{drapeau[0]}"\nvisible_si_pose = {"true" if drapeau[1] else "false"}\n')


def sprite_pied(sc, o, parent, position=None):
    im = image(o["chemin"], o["nb"])
    x0, y0, x1, y1 = im.getbbox()
    ech, rot, dec = o["ech"], o["rot"], o["dec"]
    ox, oy = -(x0 + x1) / 2, (-(y0 + y1) / 2 if rot else -y1 - dec / ech)
    p = position or o["pied"]
    corps = (f"position = Vector2({p[0]:g}, {p[1]:g})\n" + (f"rotation = {rot}\n" if rot else "")
             + (f"scale = Vector2({ech:g}, {ech:g})\n" if ech != 1.0 else "")
             + ("texture_filter = 1\n" if o["net"] else "")
             + f"centered = false\noffset = Vector2({ox:g}, {oy:g})\n")
    if o["nb"] == 1:
        tete = (f'[node name="{o["nom"]}" type="Sprite2D" parent="{parent}"]\n'
                f'texture = ExtResource("{sc.res("Texture2D", "res://" + o["chemin"])}")\n')
    else:
        fr = sc.frames("res://" + o["chemin"], im.width, im.height, o["nb"], o["fps"])
        tete = (f'[node name="{o["nom"]}" type="AnimatedSprite2D" parent="{parent}"]\n'
                f'sprite_frames = SubResource("{fr}")\nautoplay = "default"\n')
    sc.noeuds.append(tete + corps + script_drapeau(sc, o["drapeau"]))


def ecrire_scene(L, sol, murs, coords):
    sc = Scene()
    racine = (f'[node name="{L["racine"]}" type="Node2D"]\ny_sort_enabled = true\n'
              f'script = ExtResource("{sc.res("Script", "res://scripts/lieu.gd")}")\n'
              f'nom_lieu = "{L["nom_lieu"]}"\ntitre = "{L["titre"]}"\n'
              f'couleur_fond = {couleur(L["couleur_fond"])}\ndialogue_arrivee = "{L["dialogue_arrivee"]}"\n')
    if L.get("minijeu_scene"):
        racine += (f'minijeu_scene = "{L["minijeu_scene"]}"\nminijeu_nom = "{L["minijeu_nom"]}"\n'
                   f'dialogue_reussite = "{L["dialogue_reussite"]}"\ndialogue_regles = "{L["dialogue_regles"]}"\n')
    sc.noeuds.append(racine + f"couleur_hud = {couleur(CLAIR)}\n")

    # Carte : sol + murs (tuiles x2), portes et grilles dessinées
    t = L.get("teinte")
    sc.noeuds.append('[node name="Carte" type="Node2D" parent="."]\nz_index = -10\ntexture_filter = 1\n'
                     + (f"modulate = Color({t[0]}, {t[1]}, {t[2]}, 1)\n" if t else ""))
    if "fond" in L:   # extérieur : un sol dessiné d'un seul tenant
        sc.noeuds.append(f'[node name="Sol" type="Sprite2D" parent="Carte"]\nscale = Vector2(2, 2)\ncentered = false\n'
                         f'texture = ExtResource("{sc.res("Texture2D", "res://" + L["fond"])}")\n')
    for o in L.get("carte_objets", []):
        sc.noeuds.append(f'[node name="{o["nom"]}" type="Sprite2D" parent="Carte"]\n'
                         f"position = Vector2({o['pos'][0]}, {o['pos'][1]})\nscale = Vector2(2, 2)\ncentered = false\n"
                         f'texture = ExtResource("{sc.res("Texture2D", "res://" + o["chemin"])}")\n')
    tileset = sc.res("TileSet", f"res://{CARTES}/tuiles.tres") if sol or murs else None
    for nom, cellules in (("Sol", sol), ("Murs", murs)) if tileset else ():
        sc.noeuds.append(f'[node name="{nom}" type="TileMapLayer" parent="Carte"]\nscale = Vector2(2, 2)\n'
                         f"tile_map_data = {donnees_tilemap(cellules, coords)}\n"
                         f'tile_set = ExtResource("{tileset}")\n')
    for (x, y), teinte in L["cercles"]:
        sc.noeuds.append(f'[node name="CercleRunes" type="Sprite2D" parent="Carte"]\n'
                         f"modulate = Color({teinte[0]}, {teinte[1]}, {teinte[2]}, {teinte[3]})\n"
                         f"position = Vector2({x}, {y})\nscale = Vector2(2, 2)\n"
                         f'texture = ExtResource("{sc.res("Texture2D", f"res://{CARTES}/objets/cercle_runes.png")}")\n')
    for i, (x, y) in enumerate(L["pieges"]):
        # rentrés 1,6 s · alerte 0,6 s · sortis 0,7 s (les pics blessent : scripts/piege.gd)
        fr = sc.frames(f"res://{CARTES}/objets/piege.png", 32, 32, 3, 2, durees=[3.2, 1.2, 1.4])
        sc.noeuds.append(f'[node name="Piege{i + 1}" type="AnimatedSprite2D" parent="Carte"]\n'
                         f"position = Vector2({x:g}, {y:g})\nscale = Vector2(2, 2)\n"
                         f'sprite_frames = SubResource("{fr}")\n'
                         f'script = ExtResource("{sc.res("Script", "res://scripts/piege.gd")}")\n')
    for p in L["portes"]:
        sc.noeuds.append(f'[node name="{p["nom"]}" type="Sprite2D" parent="Carte"]\n'
                         f"position = Vector2({p['pos'][0]}, {p['pos'][1]})\nscale = Vector2(2, 2)\n"
                         f'texture = ExtResource("{sc.res("Texture2D", f"res://{CARTES}/objets/{p["image"]}.png")}")\n'
                         "centered = false\n" + script_drapeau(sc, p["drapeau"]))

    # Décor (sprites de l'équipe + piliers), trié en profondeur avec Mark
    sc.noeuds.append('[node name="Decor" type="Node2D" parent="."]\ny_sort_enabled = true\n')
    obstacles = []
    for o in L["decor"]:
        sprite_pied(sc, o, "Decor")
        if o["obstacle"]:
            w, h = o["obstacle"]
            obstacles.append(((o["pied"][0] - w / 2, o["pied"][1] - h), (w, h)))

    if "borne" in L:
        b = L["borne"]
        sc.noeuds.append(f'[node name="Borne" parent="." instance=ExtResource("{sc.res("PackedScene", "res://scenes/borne.tscn")}")]\n'
                         f"position = Vector2({b['pos'][0]}, {b['pos'][1]})\n"
                         f'libelle = "Stèle"\ncouleur_texte = {couleur(CLAIR)}\nhauteur_texte = 170.0\n')
        for nom, fichier, vis in (("Sprite", "stele", False), ("SpriteActif", "stele_active", True)):
            sprite_pied(sc, eq(nom, f"{CARTES}/objets/{fichier}.png", (0, 0), (b["drapeau"], vis), ech=2.0, net=True),
                        "Borne", (0, 0))
        obstacles.append(((b["pos"][0] - 30, b["pos"][1] - 22), (60, 22)))

    if "autel" in L:
        x, y = L["autel"]
        zone = sc.forme("CircleShape2D", radius="72.0")
        sc.noeuds.append(f'[node name="Autel" type="Area2D" parent="."]\nposition = Vector2({x}, {y})\n'
                         f'script = ExtResource("{sc.res("Script", "res://scripts/autel.gd")}")\n'
                         f'libelle = "Autel"\ncouleur_texte = {couleur(CLAIR)}\nhauteur_texte = 130.0\n')
        sc.noeuds.append(f'[node name="Forme" type="CollisionShape2D" parent="Autel"]\nposition = Vector2(0, -10)\n'
                         f'shape = SubResource("{zone}")\n')
        for o in sprites_autel():
            sprite_pied(sc, o, "Autel", o["pied"])
        obstacles.append(((x - 58, y - 34), (116, 34)))

    if "relique" in L:
        r = L["relique"]
        cercle = sc.forme("CircleShape2D", radius="44.0")
        sc.noeuds.append(f'[node name="Relique" type="Area2D" parent="."]\nposition = Vector2({r["pos"][0]}, {r["pos"][1]})\n'
                         f'script = ExtResource("{sc.res("Script", "res://scripts/relique.gd")}")\n'
                         f'libelle = "Relique"\ncouleur_texte = {couleur(CLAIR)}\nhauteur_texte = 175.0\n')
        sc.noeuds.append(f'[node name="Forme" type="CollisionShape2D" parent="Relique"]\nshape = SubResource("{cercle}")\n')
        sprite_pied(sc, eq("Sprite", r["sprite"], (0, 0)), "Relique", (0, 0))
        obstacles.append(((r["pos"][0] - 55, r["pos"][1] - 30), (110, 30)))

    for (x0, y0, x1, y1) in L.get("murs_rects", []):
        obstacles.append(((x0, y0), (x1 - x0, y1 - y0)))
    for p in L.get("pnjs", []):
        obstacles.append(((p["pos"][0] - 22, p["pos"][1] - 10), (44, 18)))

    sc.noeuds.append('[node name="Obstacles" type="StaticBody2D" parent="."]\n')
    for i, ((x, y), (w, h)) in enumerate(obstacles):
        f = sc.forme("RectangleShape2D", size=f"Vector2({w:g}, {h:g})")
        sc.noeuds.append(f'[node name="Forme{i + 1}" type="CollisionShape2D" parent="Obstacles"]\n'
                         f'position = Vector2({x + w / 2:g}, {y + h / 2:g})\nshape = SubResource("{f}")\n')

    for nom, (x, y) in L["reperes"].items():
        sc.noeuds.append(f'[node name="{nom}" type="Marker2D" parent="."]\nposition = Vector2({x}, {y})\n')

    id_sortie = sc.res("PackedScene", "res://scenes/sortie.tscn")
    for s in L["sorties"]:
        n = (f'[node name="{s["nom"]}" parent="." instance=ExtResource("{id_sortie}")]\n'
             f'position = Vector2({s["centre"][0]}, {s["centre"][1]})\ndestination = "{s["destination"]}"\n'
             f'point_arrivee = "{s["repere"]}"\nlibelle = "{s["libelle"]}"\n'
             f'taille = Vector2({s["taille"][0]}, {s["taille"][1]})\ndessiner_zone = false\n')
        if s["drapeau"]:
            n += f'drapeau_requis = "{s["drapeau"]}"\nmessage_bloque = "{s["message"]}"\n'
        sc.noeuds.append(n)

    for p in L.get("pnjs", []):
        n = (f'[node name="{p["nom"]}" parent="." instance=ExtResource("{sc.res("PackedScene", "res://scenes/pnj.tscn")}")]\n'
             f'position = Vector2({p["pos"][0]}, {p["pos"][1]})\nnom_affiche = "{p["nom_affiche"]}"\n'
             f'dialogue_id = "{p["dialogue_id"]}"\nhauteur_texte = {float(p["hauteur"])}\ncouleur_texte = {couleur(CLAIR)}\n')
        if p["dialogue_apres"]:
            n += f'dialogue_apres = "{p["dialogue_apres"]}"\ndrapeau_apres = "{p["drapeau_apres"]}"\n'
        sc.noeuds.append(n)
        # pieds du sprite à 8 px sous l'origine, comme Mark
        sc.noeuds.append(f'[node name="Sprite" type="AnimatedSprite2D" parent="{p["nom"]}"]\n'
                         f'position = Vector2(0, {-(p["case"][1] / 2 - 16):g})\n'
                         f'sprite_frames = ExtResource("{sc.res("SpriteFrames", "res://" + p["frames"])}")\n'
                         'animation = &"idle"\nautoplay = "idle"\n')

    d = L["reperes"]["Depart"]
    sc.noeuds.append(f'[node name="Joueur" parent="." instance=ExtResource("{sc.res("PackedScene", "res://scenes/joueur.tscn")}")]\n'
                     f"position = Vector2({d[0]}, {d[1]})\n")

    sc.noeuds.append('[node name="Etiquettes" type="Node2D" parent="."]\nz_index = 5\n')
    for nom, texte, (x, y), largeur in L["etiquettes"]:
        sc.noeuds.append(f'[node name="{nom}" type="Label" parent="Etiquettes"]\n'
                         f"offset_left = {x}\noffset_top = {y}\noffset_right = {x + largeur}\noffset_bottom = {y + 28}\n"
                         f"theme_override_colors/font_color = {couleur(CLAIR)}\n"
                         f"theme_override_colors/font_outline_color = {couleur(SOMBRE)}\n"
                         "theme_override_constants/outline_size = 6\ntheme_override_font_sizes/font_size = 21\n"
                         'theme_type_variation = &"Titre"\n'
                         f'text = "{texte}"\nhorizontal_alignment = 1\n')

    (RACINE / "scenes" / f"{L['fichier']}.tscn").write_text(sc.texte(), encoding="utf-8", newline="\n")


# --- Aperçus -------------------------------------------------------------------------

def ecrire_apercus(L, sol, murs, coords, solides):
    atlas = Image.open(RACINE / CARTES / "tuiles.png").convert("RGBA")
    tuile = lambda n: atlas.crop((coords[n][0] * T, coords[n][1] * T, coords[n][0] * T + T, coords[n][1] * T + T))
    for i, poses in enumerate(L["apercus"]):
        vis = lambda dr: not dr or not dr[0] or (dr[0] in poses) == dr[1]
        carte = Image.new("RGBA", (COLS * T, 23 * T // 2), tuple(int(L["couleur_fond"][j:j + 2], 16) for j in (0, 2, 4)) + (255,))
        if "fond" in L:
            carte.alpha_composite(image(L["fond"]))
        for o in L.get("carte_objets", []):
            carte.alpha_composite(image(o["chemin"]), (o["pos"][0] // 2, max(0, o["pos"][1] // 2)))
        for calque in (sol, murs):
            for (c, r), n in calque.items():
                carte.alpha_composite(tuile(n), (c * T, r * T))
        img = carte.resize((carte.width * 2, carte.height * 2), Image.NEAREST).crop((0, 0, 1280, 720))
        if L.get("teinte"):
            tr, tg, tb = L["teinte"]
            ca = img.split()
            img = Image.merge("RGBA", [ca[0].point(lambda x: x * tr), ca[1].point(lambda x: x * tg),
                                       ca[2].point(lambda x: x * tb), ca[3]])
        for (x, y), tc in L["cercles"]:
            cer = image(f"{CARTES}/objets/cercle_runes.png").resize((192, 192), Image.NEAREST)
            ca = cer.split()
            cer = Image.merge("RGBA", [ca[0].point(lambda v: v * tc[0]), ca[1].point(lambda v: v * tc[1]),
                                       ca[2].point(lambda v: v * tc[2]), ca[3].point(lambda v: v * tc[3])])
            img.alpha_composite(cer, (int(x - 96), int(y - 96)))
        for x, y in L["pieges"]:
            img.alpha_composite(image(f"{CARTES}/objets/piege.png", 3).resize((64, 64), Image.NEAREST),
                                (int(x - 32), int(y - 32)))
        for p in L["portes"]:
            if vis(p["drapeau"]):
                im = image(f"{CARTES}/objets/{p['image']}.png")
                img.alpha_composite(im.resize((im.width * 2, im.height * 2), Image.NEAREST), p["pos"])
        objets = [o for o in L["decor"] if vis(o["drapeau"])]
        if "borne" in L:
            b = L["borne"]
            fichier = "stele_active" if b["drapeau"] in poses else "stele"
            objets.append(eq("Stele", f"{CARTES}/objets/{fichier}.png", b["pos"], ech=2.0, net=True))
        if "relique" in L:
            objets.append(eq("Relique", L["relique"]["sprite"], L["relique"]["pos"]))
        if "autel" in L:
            for o in sprites_autel():
                if vis(o["drapeau"]):
                    o = dict(o, pied=(L["autel"][0] + o["pied"][0], L["autel"][1] + o["pied"][1]))
                    objets.append(o)
        objets.append(eq("Mark", f"{SPR}/player/normalized/player_idle_front.png",
                         (L["reperes"]["Depart"][0], L["reperes"]["Depart"][1] - 48 + 64 - 8), nb=4))
        for p in L.get("pnjs", []):
            dossier = p["frames"].rsplit("/", 1)[0]
            objets.append(eq(p["nom"], f"{dossier}/normalized/idle.png", (p["pos"][0], p["pos"][1] + 8),
                             nb=Image.open(RACINE / dossier / "normalized" / "idle.png").width // p["case"][0]))
        for o in sorted(objets, key=lambda o: o["pied"][1]):
            im = image(o["chemin"], o["nb"])
            im = im.crop(im.getbbox())
            if o["ech"] != 1.0:
                im = im.resize((max(1, round(im.width * o["ech"])), max(1, round(im.height * o["ech"]))),
                               Image.NEAREST if o["net"] else Image.LANCZOS)
            x, y = o["pied"]
            if o["rot"]:
                im = im.rotate(-o["rot"] * 57.2958, expand=True, resample=Image.BICUBIC)
                img.alpha_composite(im, (round(x - im.width / 2), round(y - im.height / 2)))
            else:
                img.alpha_composite(im, (round(x - im.width / 2), round(y - o["dec"] - im.height)))
        nom = L["fichier"] + ("" if i == 0 else "_apres")
        img.save(APERCUS / f"{nom}.png")

        dbg = img.copy()
        dr = ImageDraw.Draw(dbg, "RGBA")
        for (c, r), n in murs.items():
            if n in solides:
                dr.rectangle((c * E, r * E, c * E + E - 1, r * E + E - 1), fill=(255, 0, 0, 70))
        for (c, r), n in sol.items():
            if n in solides:
                dr.rectangle((c * E, r * E, c * E + E - 1, r * E + E - 1), fill=(255, 0, 0, 70))
        for o in L["decor"]:
            if o["obstacle"]:
                w, h = o["obstacle"]
                dr.rectangle((o["pied"][0] - w / 2, o["pied"][1] - h, o["pied"][0] + w / 2, o["pied"][1]),
                             fill=(255, 0, 0, 140))
        for (x0, y0, x1, y1) in L.get("murs_rects", []):
            dr.rectangle((x0, y0, x1, y1), fill=(255, 0, 0, 70))
        for p in L.get("pnjs", []):
            dr.rectangle((p["pos"][0] - 22, p["pos"][1] - 10, p["pos"][0] + 22, p["pos"][1] + 8), fill=(255, 0, 0, 140))
        for s in L["sorties"]:
            (cx, cy), (w, h) = s["centre"], s["taille"]
            dr.rectangle((cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2), fill=(0, 120, 255, 120))
        for x, y in L["reperes"].values():
            dr.ellipse((x - 7, y - 7, x + 7, y + 7), fill=(0, 255, 0, 255))
        dbg.save(APERCUS / f"{nom}_collisions.png")


def main():
    APERCUS.mkdir(parents=True, exist_ok=True)
    coords, solides = dessiner_tuiles.construire()
    ecrire_tileset(coords, solides)
    sol_foret()
    for L in LIEUX:
        sol, murs = plan(**L["plan"]) if "plan" in L else ({}, {})
        ecrire_scene(L, sol, murs, coords)
        ecrire_apercus(L, sol, murs, coords, solides)
        print("OK :", L["fichier"])


if __name__ == "__main__":
    main()
