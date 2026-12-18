class_name Polices
## Polices du jeu (dossier fonts/, licence OFL : voir fonts/OFL.txt).
##
## Le thème du projet (theme/graal.tres, réglé dans Projet > Paramètres > GUI > Thème)
## applique déjà Cormorant Garamond à tous les textes. Pour un titre :
##   label.theme_type_variation = &"Titre"       # MedievalSharp
## Pour du texte dessiné avec draw_string :
##   draw_string(Polices.TITRE, ...)

const TITRE: Font = preload("res://fonts/MedievalSharp-Regular.ttf")
const TEXTE: Font = preload("res://fonts/static/CormorantGaramond-SemiBold.ttf")
const TEXTE_GRAS: Font = preload("res://fonts/static/CormorantGaramond-Bold.ttf")
## Gothique, pour les moments solennels (écran de fin, malédiction).
const GOTHIQUE: Font = preload("res://fonts/UnifrakturCook-Bold.ttf")
