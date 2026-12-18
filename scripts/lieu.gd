class_name Lieu
extends Node2D
## Scène de base d'un lieu : un écran fixe de 1280 x 720.
## Chaque lieu du jeu est une scène qui utilise ce script.
##
## Le script gère :
##   - les murs autour de l'écran ;
##   - le placement du joueur sur le bon repère à l'arrivée ;
##   - le dialogue d'arrivée (joué une seule fois) ;
##   - le lancement du minijeu quand Mark touche la stèle (après les règles) ;
##   - l'affichage des cœurs (points de vie) ;
##   - une petite barre d'information (titre du lieu et objets).
##
## Repères attendus dans la scène (noeuds nommés) :
##   Joueur  : instance de joueur.tscn
##   Depart  : Marker2D, position par défaut du joueur
##   Borne   : (facultatif) stèle qui lance le minijeu quand on la touche

@export var nom_lieu := "lieu"
@export var titre := "Lieu"
@export var couleur_fond := Color("F3EFE6")
@export var dialogue_arrivee := ""
@export_file("*.tscn") var minijeu_scene := ""
@export var minijeu_nom := ""
## Dialogue qui explique les règles, joué quand Mark touche la stèle.
@export var dialogue_regles := ""
## Dialogue joué au retour dans le lieu, une seule fois, quand le minijeu est réussi.
@export var dialogue_reussite := ""
@export var taille_ecran := Vector2(1280, 720)
## Couleur du texte en haut à gauche (claire sur un décor sombre).
@export var couleur_hud := Color("222E76")

var _label_hud: Label

## Musique de fond par lieu : celle du donjon dans toutes ses salles, rien dans la forêt.
const MUSIQUE_DONJON := "res://assets/audio/music/music_dungeon.ogg"
const MUSIQUES := {
	"donjon": MUSIQUE_DONJON, "reservoir": MUSIQUE_DONJON, "armurerie": MUSIQUE_DONJON,
	"laboratoire": MUSIQUE_DONJON, "relique": MUSIQUE_DONJON,
}
## Salles plongées dans la pénombre (lampe de Mark, torches) : voir obscurite.gd.
const LIEUX_SOMBRES := ["donjon", "reservoir", "armurerie", "laboratoire", "relique"]


func _ready() -> void:
	RenderingServer.set_default_clear_color(couleur_fond)
	_creer_murs()
	_creer_hud()
	_placer_joueur()
	Musique.jouer(MUSIQUES.get(nom_lieu, ""))
	if nom_lieu in LIEUX_SOMBRES:
		add_child(Obscurite.new())
	if has_node("Borne"):
		get_node("Borne").active.connect(lancer_minijeu)
	GameState.objet_ajoute.connect(_on_objet_ajoute)
	GameState.drapeau_pose.connect(_on_objet_ajoute)
	_sequence_arrivee()


func _sequence_arrivee() -> void:
	# Attend la fin du fondu d'ouverture avant de commencer.
	await get_tree().process_frame
	while Transition.occupe:
		await get_tree().process_frame
	if dialogue_arrivee != "" and not GameState.a_drapeau("vu_" + nom_lieu):
		GameState.poser_drapeau("vu_" + nom_lieu)
		await Dialogue.jouer(dialogue_arrivee)
	if dialogue_reussite != "" and GameState.minijeu_reussi(minijeu_nom) \
			and not GameState.a_drapeau("vu_reussite_" + nom_lieu):
		GameState.poser_drapeau("vu_reussite_" + nom_lieu)
		await Dialogue.jouer(dialogue_reussite)


## Lance le minijeu du lieu (appelée quand Mark touche la stèle) :
## explique d'abord les règles, puis démarre le défi.
func lancer_minijeu() -> void:
	if minijeu_scene == "" or Dialogue.actif or Transition.occupe or GameState.fin_de_partie:
		return
	if GameState.minijeu_reussi(minijeu_nom):
		Dialogue.dire("", "Les runes de la stèle brillent : ce défi est déjà réussi.")
		return
	if dialogue_regles != "":
		await Dialogue.jouer(dialogue_regles)
	if Transition.occupe or GameState.fin_de_partie:
		return
	GameState.minijeu_en_cours = minijeu_nom
	GameState.lieu_retour = scene_file_path
	Transition.aller_vers(minijeu_scene)


func _placer_joueur() -> void:
	var joueur := get_node_or_null("Joueur")
	if joueur == null:
		push_warning("Aucun noeud « Joueur » dans ce lieu.")
		return
	var repere := GameState.point_arrivee
	if repere != "" and has_node(repere):
		joueur.position = get_node(repere).position
	elif has_node("Depart"):
		joueur.position = get_node("Depart").position
	GameState.point_arrivee = ""


func _creer_murs() -> void:
	var murs := StaticBody2D.new()
	murs.name = "Murs"
	add_child(murs)
	var e := 60.0
	var l := taille_ecran.x
	var h := taille_ecran.y
	var definitions := [
		[Vector2(l / 2.0, -e / 2.0), Vector2(l, e)],
		[Vector2(l / 2.0, h + e / 2.0), Vector2(l, e)],
		[Vector2(-e / 2.0, h / 2.0), Vector2(e, h)],
		[Vector2(l + e / 2.0, h / 2.0), Vector2(e, h)],
	]
	for d in definitions:
		var forme := CollisionShape2D.new()
		var rectangle := RectangleShape2D.new()
		rectangle.size = d[1]
		forme.shape = rectangle
		forme.position = d[0]
		murs.add_child(forme)


func _creer_hud() -> void:
	var couche := CanvasLayer.new()
	couche.layer = 10
	add_child(couche)
	_label_hud = Label.new()
	_label_hud.position = Vector2(24, 14)
	_label_hud.theme_type_variation = &"Titre"
	_label_hud.add_theme_font_size_override("font_size", 22)
	_label_hud.add_theme_color_override("font_color", couleur_hud)
	_label_hud.add_theme_color_override("font_outline_color", Color("14161F"))
	_label_hud.add_theme_constant_override("outline_size", 6)
	couche.add_child(_label_hud)
	_maj_hud()

	# Cœurs en haut à droite
	var coeurs := CoeursHud.new()
	coeurs.position = Vector2(1280 - 24 - GameState.VIES_MAX * 38, 12)
	couche.add_child(coeurs)


func _maj_hud() -> void:
	var texte := titre + "   |   Clés sur l'autel : " + str(GameState.cles_posees()) + " / 3"
	var portees := GameState.cles_portees().size()
	if portees > 0:
		texte += "   |   En poche : " + str(portees)
	var autres := PackedStringArray()
	for objet in GameState.inventaire:
		if not objet.begins_with("cle"):
			autres.append(objet)
	if not autres.is_empty():
		texte += "   |   Objets : " + ", ".join(autres)
	_label_hud.text = texte


func _on_objet_ajoute(_nom: String) -> void:
	_maj_hud()
