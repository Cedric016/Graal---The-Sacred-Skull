# Projet de départ : jeu d'exploration (Godot 4)

Projet de départ du projet de fin de semestre « Design et programmation ».
Il contient un jeu d'exemple complet et jouable : une carte, trois lieux, trois personnages, un minijeu modèle (le Tri) et des dialogues.
Votre travail : remplacer l'exemple par votre propre histoire, vos lieux, vos minijeux et votre habillage.

## Démarrage

1. Installer **Godot 4.3 ou plus récent** (version standard, sans .NET) : https://godotengine.org/download
2. Dans le gestionnaire de projets : **Importer**, puis choisir le fichier `project.godot`.
3. Lancer le jeu avec **F5**. Lancer la scène ouverte seule avec **F6**.

Si Godot propose de convertir le projet vers une version plus récente, acceptez.

## Touches

| Action | Touches |
|---|---|
| Se déplacer | Flèches ou ZQSD |
| Parler, agir, passer un dialogue | E, Espace ou Entrée |
| Minijeu Tri | Flèche gauche / droite (ou Q / D) |

## Organisation des dossiers

| Dossier ou fichier | Rôle |
|---|---|
| `scenes/carte.tscn` | Lieu central : relie les trois lieux |
| `scenes/lieu_1_marche.tscn` et suivants | Un lieu = un écran fixe de 1280 x 720 |
| `scenes/joueur.tscn`, `pnj.tscn`, `sortie.tscn`, `borne.tscn` | Briques à instancier dans les lieux |
| `scenes/minijeux/` | Un minijeu = une scène autonome |
| `scripts/` | Le code (voir ci-dessous) |
| `dialogues/dialogues.json` | Tous les textes des dialogues |

## Les briques de code

| Script | Rôle |
|---|---|
| `game_state.gd` (autoload GameState) | Mémoire du jeu : drapeaux, objets, résultats des minijeux, touches |
| `dialogue.gd` (autoload Dialogue) | Boîte de dialogue, lecture de `dialogues.json` |
| `transition.gd` (autoload Transition) | Changement de scène avec fondu |
| `lieu.gd` | Script commun à tous les lieux (murs, arrivée, minijeu, barre d'information) |
| `joueur.gd` | Déplacement et interaction |
| `interactif.gd`, `pnj.gd` | Objets et personnages avec lesquels on interagit |
| `sortie.gd` | Passage vers un autre lieu, éventuellement verrouillé |
| `minijeu.gd` | Classe de base des minijeux |
| `minijeu_tri.gd` | Minijeu modèle |

## Recettes

### Ajouter un lieu

1. Dupliquer `lieu_2_riviere.tscn` et renommer le fichier.
2. Dans l'Inspecteur de la racine, régler `nom_lieu` (unique), `titre`, `couleur_fond`, `dialogue_arrivee`, `minijeu_nom` (unique).
3. Ajouter une `Sortie` sur la carte (dupliquer `SortieRiviere`) et indiquer la nouvelle scène dans `destination`.
4. Ajouter un repère `Marker2D` sur la carte (par exemple `DepuisNouveauLieu`) et le nommer dans le `point_arrivee` de la sortie « Retour » du nouveau lieu.

### Ajouter un personnage

1. Instancier `pnj.tscn` dans le lieu (glisser la scène dans l'arbre).
2. Renseigner `nom_affiche`, `dialogue_id` et, si besoin, `dialogue_apres` avec `drapeau_apres`.
3. Écrire le dialogue dans `dialogues.json`.

### Écrire un dialogue

```json
"mon_dialogue": {
  "nom": "Rado",
  "lignes": ["Première réplique.", "Deuxième réplique."],
  "pose_drapeau": "a_parle_a_rado",
  "donne_objet": "Clé de bois"
}
```

Les clés `pose_drapeau` et `donne_objet` sont facultatives. Attention aux virgules : une virgule oubliée rend tout le fichier invalide (Godot affiche alors une erreur au lancement).

### Créer un minijeu

1. Créer une scène dont la racine est un `Node2D` et lui attacher un script qui commence par `extends Minijeu`.
2. Quand la partie est finie, appeler `terminer(reussi, score)`. Tout le reste (résultat, écran de fin, retour au lieu) est géré par la classe de base.
3. Dans le lieu, renseigner `minijeu_scene` (fichier de la scène) et `minijeu_nom` (nom unique).
4. Pour tester le minijeu seul, ouvrir sa scène et appuyer sur **F6**.

Les projets de départ des genres (Esquive, Clicker, Runner) peuvent servir de modèles : il suffit d'y ajouter l'appel à `terminer(...)`.

### Verrouiller un passage

Sur une `Sortie`, renseigner `drapeau_requis`. Un minijeu réussi pose automatiquement le drapeau `minijeu_<nom>_reussi` (par exemple `minijeu_tri_marche_reussi`).

## Conventions de travail en équipe

- Une scène a un seul propriétaire à la fois.
- Un commit par tâche terminée, avec un message clair (« Ajout du dialogue de Soa »).
- Une version jouable à la fin de chaque séance.
- Ne pas renommer ni déplacer un fichier sans prévenir l'équipe : les chemins `res://...` sont utilisés dans les scènes.
- Le dossier `.godot/` n'est jamais versionné (déjà exclu par `.gitignore`).

## Pistes pour aller plus loin

- Remplacer les dessins (`_draw`) par des sprites : `Sprite2D` ou `AnimatedSprite2D`.
- Ajouter un écran titre et un écran de fin (le drapeau `fin_jeu` est posé à la fin de l'exemple).
- Compléter `retour_succes()` et `retour_echec()` dans les minijeux (tweens, sons, particules).
- Ajouter de la musique et des sons de pas, d'interaction et de transition.
- Passer à une caméra qui suit le joueur dans un lieu plus grand (nœud `Camera2D`).
