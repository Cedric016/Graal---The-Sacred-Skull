"""Construit les 5 salles de GRAAL en TileMap, avec des tuiles dessinées de zéro.

  donjon.tscn       salle principale : relie toutes les pièces
  reservoir.tscn    minijeu des explosifs     (clé 1)
  armurerie.tscn    minijeu de l'armurerie    (clé 2)
  laboratoire.tscn  minijeu de la clé brisée  (clé 3)
  relique.tscn      le crâne sacré (fin du jeu)

Principe (pour que Mark ne traverse rien) :
  - sol, murs et eau = tuiles ; murs et eau ont une collision ;
  - portes, piliers, statues… = sprites séparés, collision à leur base,
    triés en profondeur avec Mark (y_sort).

Grille : 20 x 11 tuiles de 64 px (tuiles de 32 px affichées x2).
  ligne 0 : dessus du mur du fond · ligne 1 : face de briques
  lignes 2 à 9 : sol · ligne 10 : mur du bas · colonnes 0 et 19 : murs latéraux

Utilisation :
  python tools/construire_cartes.py <dossier des aperçus>
"""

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
OBJ_0X72 = "assets/images/donjon/objets"
T, E = 32, 64
COLS, LIGNES = 20, 11

CLE1, CLE2, CLE3 = ("minijeu_explosifs_reussi", "minijeu_armurerie_reussi",
                    "minijeu_laboratoire_reussi")
CLAIR, SOMBRE = "F3EFE6", "14161F"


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


def retour_donjon(repere):
    return [dict(nom="SortieDonjon", centre=(640, 690), taille=(128, 40), libelle="Donjon", drapeau="",
                 message="", destination="res://scenes/donjon.tscn", repere=repere)]


ETIQUETTE_RETOUR = [("EtiquetteRetour", "Retour au donjon", (490, 600), 300)]

MSG = {
    "armurerie": "La grille de l'armurerie est verrouillée. Il faut la clé du réservoir.",
    "relique": "La grille de la relique a trois serrures. Il te manque des clés.",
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
        portes=porte_fond("Relique", 9, "porte_grille", CLE3)
        + grille_cote("GrilleArmurerie", 0, 7, CLE1) + grille_cote("GrilleLabo", 19, 5, CLE2),
        decor=[
            torche("Torche1", 352), torche("Torche2", 928),
            torche("Torche3", 160), torche("Torche4", 1120),
            equipe("StatueGauche", "decorations/statue_knight.png", (520, 178), ech=0.8, obstacle=(44, 18)),
            equipe("StatueDroite", "decorations/statue_knight.png", (760, 178), ech=0.8, obstacle=(44, 18)),
            pilier("Pilier1", 352, 300), pilier("Pilier2", 928, 300),
            pilier("Pilier3", 352, 560), pilier("Pilier4", 928, 560),
            equipe("SocleVide", "relics/pedestal_empty.png", (640, 400), (CLE3, False), obstacle=(116, 34)),
            equipe("SocleActif", "relics/pedestal_active.png", (640, 400), (CLE3, True)),
            equipe("Cle1", "relics/key_complete.png", (604, 401), (CLE1, True), ech=0.32, dec=64),
            equipe("Cle2", "relics/key_complete.png", (640, 401), (CLE2, True), ech=0.32, dec=70),
            equipe("Cle3", "relics/key_complete.png", (676, 401), (CLE3, True), ech=0.32, dec=64),
            equipe("Tonneau", "decorations/barrel_wood.png", (110, 632), obstacle=(52, 20)),
            equipe("Caisse", "decorations/crate_wood.png", (1170, 632), obstacle=(52, 20)),
            equipe("Amphore", "decorations/amphora_intact.png", (1170, 200), obstacle=(44, 16)),
        ],
        pieges=[piege(4, 6), piege(15, 8), piege(12, 3), piege(7, 8)],
        cercles=[],
        gardien=(540, 620),
        sorties=[
            dict(nom="SortieReservoir", centre=(24, 256), taille=(48, 128), libelle="Réservoir", drapeau="",
                 message="", destination="res://scenes/reservoir.tscn", repere="Depart"),
            dict(nom="SortieArmurerie", centre=(24, 512), taille=(48, 128), libelle="Armurerie", drapeau=CLE1,
                 message=MSG["armurerie"], destination="res://scenes/armurerie.tscn", repere="Depart"),
            dict(nom="SortieLaboratoire", centre=(1256, 384), taille=(48, 128), libelle="Laboratoire",
                 drapeau=CLE2, message=MSG["labo"], destination="res://scenes/laboratoire.tscn", repere="Depart"),
            dict(nom="SortieRelique", centre=(640, 150), taille=(128, 44), libelle="Relique", drapeau=CLE3,
                 message=MSG["relique"], destination="res://scenes/relique.tscn", repere="Depart"),
        ],
        reperes={"Depart": (640, 610), "DepuisReservoir": (130, 256), "DepuisArmurerie": (130, 512),
                 "DepuisLaboratoire": (1150, 384), "DepuisRelique": (640, 230)},
        etiquettes=[("EtiquetteReservoir", "Réservoir", (70, 200), 140),
                    ("EtiquetteArmurerie", "Armurerie", (70, 456), 140),
                    ("EtiquetteLaboratoire", "Laboratoire", (1070, 328), 140),
                    ("EtiquetteRelique", "Relique", (570, 96), 140)],
        apercus=[(), (CLE1, CLE2, CLE3)],
    ),
    dict(
        fichier="reservoir", racine="Reservoir", nom_lieu="reservoir", titre="Le réservoir",
        couleur_fond="3B2A1E", teinte=(0.93, 0.96, 1.0), dialogue_arrivee="reservoir_arrivee",
        minijeu_scene="res://scenes/minijeux/minijeu_explosifs.tscn", minijeu_nom="explosifs",
        dialogue_reussite="reservoir_reussi",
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
        dialogue_reussite="armurerie_reussi",
        plan=dict(sol_de=sol_armurerie, graine=13),
        portes=[], pieges=[], cercles=[],
        decor=[
            equipe("BanniereRoyale", "decorations/banner_royal.png", (640, 2), dec=-128, ech=0.75),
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
        dialogue_reussite="labo_reussi",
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
            equipe("Fragment1", "relics/key_fragment_1.png", (604, 331), (CLE3, False), ech=0.3, dec=62),
            equipe("Fragment2", "relics/key_fragment_2.png", (640, 331), (CLE3, False), ech=0.3, dec=68),
            equipe("Fragment3", "relics/key_fragment_3.png", (676, 331), (CLE3, False), ech=0.3, dec=62),
            equipe("CleReconstituee", "relics/key_complete.png", (640, 331), (CLE3, True), ech=0.35, dec=66),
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

    def frames(self, chemin, w, h, n, fps):
        if chemin not in self._frames:
            tex, k, ids = self.res("Texture2D", chemin), len(self._frames), []
            for i in range(n):
                ids.append(f"Atlas_{k}_{i}")
                self.sub.append(f'[sub_resource type="AtlasTexture" id="{ids[-1]}"]\n'
                                f'atlas = ExtResource("{tex}")\nregion = Rect2({i * w}, 0, {w}, {h})\n')
            cadres = ", ".join('{\n"duration": 1.0,\n"texture": SubResource("%s")\n}' % s for s in ids)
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
                   f'dialogue_reussite = "{L["dialogue_reussite"]}"\n')
    sc.noeuds.append(racine + f"couleur_hud = {couleur(CLAIR)}\n")

    # Carte : sol + murs (tuiles x2), portes et grilles dessinées
    t = L.get("teinte")
    sc.noeuds.append('[node name="Carte" type="Node2D" parent="."]\nz_index = -10\ntexture_filter = 1\n'
                     + (f"modulate = Color({t[0]}, {t[1]}, {t[2]}, 1)\n" if t else ""))
    tileset = sc.res("TileSet", f"res://{CARTES}/tuiles.tres")
    for nom, cellules in (("Sol", sol), ("Murs", murs)):
        sc.noeuds.append(f'[node name="{nom}" type="TileMapLayer" parent="Carte"]\nscale = Vector2(2, 2)\n'
                         f"tile_map_data = {donnees_tilemap(cellules, coords)}\n"
                         f'tile_set = ExtResource("{tileset}")\n')
    for (x, y), teinte in L["cercles"]:
        sc.noeuds.append(f'[node name="CercleRunes" type="Sprite2D" parent="Carte"]\n'
                         f"modulate = Color({teinte[0]}, {teinte[1]}, {teinte[2]}, {teinte[3]})\n"
                         f"position = Vector2({x}, {y})\nscale = Vector2(2, 2)\n"
                         f'texture = ExtResource("{sc.res("Texture2D", f"res://{CARTES}/objets/cercle_runes.png")}")\n')
    for i, (x, y) in enumerate(L["pieges"]):
        fr = sc.frames(f"res://{CARTES}/objets/piege.png", 32, 32, 3, 2)
        sc.noeuds.append(f'[node name="Piege{i + 1}" type="AnimatedSprite2D" parent="Carte"]\n'
                         f"position = Vector2({x:g}, {y:g})\nscale = Vector2(2, 2)\n"
                         f'sprite_frames = SubResource("{fr}")\nautoplay = "default"\n')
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
                         f'libelle = "Défi"\ncouleur_texte = {couleur(CLAIR)}\nhauteur_texte = 130.0\n')
        for nom, fichier, vis in (("Sprite", "pedestal_empty", False), ("SpriteActif", "pedestal_active", True)):
            sprite_pied(sc, eq(nom, f"{SPR}/relics/{fichier}.png", (0, 0), (b["drapeau"], vis)), "Borne", (0, 0))
        obstacles.append(((b["pos"][0] - 58, b["pos"][1] - 34), (116, 34)))

    if "relique" in L:
        r = L["relique"]
        cercle = sc.forme("CircleShape2D", radius="44.0")
        sc.noeuds.append(f'[node name="Relique" type="Area2D" parent="."]\nposition = Vector2({r["pos"][0]}, {r["pos"][1]})\n'
                         f'script = ExtResource("{sc.res("Script", "res://scripts/relique.gd")}")\n'
                         f'libelle = "Relique"\ncouleur_texte = {couleur(CLAIR)}\nhauteur_texte = 175.0\n')
        sc.noeuds.append(f'[node name="Forme" type="CollisionShape2D" parent="Relique"]\nshape = SubResource("{cercle}")\n')
        sprite_pied(sc, eq("Sprite", r["sprite"], (0, 0)), "Relique", (0, 0))
        obstacles.append(((r["pos"][0] - 55, r["pos"][1] - 30), (110, 30)))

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

    if "gardien" in L:
        fr = sc.frames(f"res://{OBJ_0X72}/gardien_idle.png", 16, 28, 4, 5)
        sc.noeuds.append(f'[node name="Gardien" parent="." instance=ExtResource("{sc.res("PackedScene", "res://scenes/pnj.tscn")}")]\n'
                         f'position = Vector2({L["gardien"][0]}, {L["gardien"][1]})\nnom_affiche = "Le gardien"\n'
                         f'dialogue_id = "gardien_accueil"\nhauteur_texte = 100.0\ncouleur_texte = {couleur(CLAIR)}\n')
        sc.noeuds.append('[node name="Sprite" type="AnimatedSprite2D" parent="Gardien"]\n'
                         "texture_filter = 1\nposition = Vector2(0, -40)\nscale = Vector2(4, 4)\n"
                         f'sprite_frames = SubResource("{fr}")\nautoplay = "default"\n')

    d = L["reperes"]["Depart"]
    sc.noeuds.append(f'[node name="Joueur" parent="." instance=ExtResource("{sc.res("PackedScene", "res://scenes/joueur.tscn")}")]\n'
                     f"position = Vector2({d[0]}, {d[1]})\n")

    sc.noeuds.append('[node name="Etiquettes" type="Node2D" parent="."]\nz_index = 5\n')
    for nom, texte, (x, y), largeur in L["etiquettes"]:
        sc.noeuds.append(f'[node name="{nom}" type="Label" parent="Etiquettes"]\n'
                         f"offset_left = {x}\noffset_top = {y}\noffset_right = {x + largeur}\noffset_bottom = {y + 28}\n"
                         f"theme_override_colors/font_color = {couleur(CLAIR)}\n"
                         f"theme_override_colors/font_outline_color = {couleur(SOMBRE)}\n"
                         "theme_override_constants/outline_size = 6\ntheme_override_font_sizes/font_size = 18\n"
                         f'text = "{texte}"\nhorizontal_alignment = 1\n')

    (RACINE / "scenes" / f"{L['fichier']}.tscn").write_text(sc.texte(), encoding="utf-8", newline="\n")


# --- Aperçus -------------------------------------------------------------------------

def ecrire_apercus(L, sol, murs, coords, solides):
    atlas = Image.open(RACINE / CARTES / "tuiles.png").convert("RGBA")
    tuile = lambda n: atlas.crop((coords[n][0] * T, coords[n][1] * T, coords[n][0] * T + T, coords[n][1] * T + T))
    for i, poses in enumerate(L["apercus"]):
        vis = lambda dr: not dr or not dr[0] or (dr[0] in poses) == dr[1]
        carte = Image.new("RGBA", (COLS * T, 23 * T // 2), tuple(int(L["couleur_fond"][j:j + 2], 16) for j in (0, 2, 4)) + (255,))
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
            fichier = "pedestal_active" if b["drapeau"] in poses else "pedestal_empty"
            objets.append(eq("Socle", f"{SPR}/relics/{fichier}.png", b["pos"]))
        if "relique" in L:
            objets.append(eq("Relique", L["relique"]["sprite"], L["relique"]["pos"]))
        objets.append(eq("Mark", f"{SPR}/player/normalized/player_idle_front.png",
                         (L["reperes"]["Depart"][0], L["reperes"]["Depart"][1] - 48 + 64 - 8), nb=4))
        if "gardien" in L:
            objets.append(eq("Gardien", f"{OBJ_0X72}/gardien_idle.png", (L["gardien"][0], L["gardien"][1] + 16),
                             ech=4.0, nb=4, net=True))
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
        nom = L["fichier"] + ("" if i == 0 else "_3cles")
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
    for L in LIEUX:
        sol, murs = plan(**L["plan"])
        ecrire_scene(L, sol, murs, coords)
        ecrire_apercus(L, sol, murs, coords, solides)
        print("OK :", L["fichier"])


if __name__ == "__main__":
    main()
