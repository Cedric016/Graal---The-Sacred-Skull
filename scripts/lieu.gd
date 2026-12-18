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
##   - une petite barre d'information (clés et objets) ;
##   - le nom du lieu, affiché quelques secondes en bas à droite à l'entrée.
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
var _couche_hud: CanvasLayer

## Nom du lieu à l'entrée, en bas à droite : apparition, maintien, disparition (secondes).
const NOM_APPARITION := 0.4
const NOM_MAINTIEN := 2.0
const NOM_DISPARITION := 1.0

## Musique de fond par lieu : celle du donjon dans toutes ses salles, rien dans la forêt.
const MUSIQUE_DONJON := "res://assets/audio/music/music_dungeon.ogg"
const MUSIQUES := {
	"donjon": MUSIQUE_DONJON, "reservoir": MUSIQUE_DONJON, "armurerie": MUSIQUE_DONJON,
	"laboratoire": MUSIQUE_DONJON, "relique": MUSIQUE_DONJON,
}
## Salles plongées dans la pénombre (lampe de Mark, torches) : voir obscurite.gd.
const LIEUX_SOMBRES := ["donjon", "reservoir", "armurerie", "laboratoire", "relique"]
## Lieux extérieurs : bruits de pas dans l'herbe (voir joueur.gd).
const LIEUX_HERBE := ["foret"]


func _ready() -> void:
	RenderingServer.set_default_clear_color(couleur_fond)
	_creer_murs()
	_creer_hud()
	_placer_joueur()
	GameState.entrer_lieu(scene_file_path, titre)
	# Les noms écrits près des portes sont masqués : le nom du lieu s'affiche à l'entrée.
	if has_node("Etiquettes"):
		get_node("Etiquettes").visible = false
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
	var arrivee := dialogue_arrivee != "" and not GameState.a_drapeau("vu_" + nom_lieu)
	var reussite := dialogue_reussite != "" and GameState.minijeu_reussi(minijeu_nom) \
			and not GameState.a_drapeau("vu_reussite_" + nom_lieu)
	_annoncer_lieu(arrivee or reussite)
	if arrivee:
		GameState.poser_drapeau("vu_" + nom_lieu)
		await Dialogue.jouer(dialogue_arrivee)
	if reussite:
		GameState.poser_drapeau("vu_reussite_" + nom_lieu)
		await Dialogue.jouer(dialogue_reussite)


## Affiche le nom du lieu en bas à droite, puis l'efface progressivement.
## avec_dialogue : placé au-dessus de la boîte de dialogue, qui occupe le bas de l'écran.
func _annoncer_lieu(avec_dialogue: bool) -> void:
	var nom := Label.new()
	nom.name = "NomLieu"
	nom.text = titre
	nom.theme_type_variation = &"Titre"
	nom.add_theme_font_size_override("font_size", 40)
	nom.add_theme_color_override("font_color", Color("F2C45A"))
	nom.add_theme_color_override("font_outline_color", Color("14161F"))
	nom.add_theme_constant_override("outline_size", 10)
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nom.size = Vector2(700, 56)
	var place := Vector2(taille_ecran.x - 40 - nom.size.x, 410.0 if avec_dialogue else 636.0)
	nom.position = place + Vector2(30, 0)
	nom.modulate.a = 0.0
	_couche_hud.add_child(nom)
	var t := nom.create_tween()
	t.tween_property(nom, "modulate:a", 1.0, NOM_APPARITION)
	t.parallel().tween_property(nom, "position", place, NOM_APPARITION) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_interval(NOM_MAINTIEN)
	t.tween_property(nom, "modulate:a", 0.0, NOM_DISPARITION)
	t.tween_callback(nom.queue_free)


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
	joueur.pas_herbe = nom_lieu in LIEUX_HERBE
	var repere := GameState.point_arrivee
	if repere != "" and has_node(repere):
		joueur.position = get_node(repere).position
	elif has_node("Depart"):
		joueur.position = get_node("Depart").position
	if GameState.position_reprise != null:     # partie reprise avec « Continuer »
		joueur.position = GameState.position_reprise
	GameState.point_arrivee = ""
	GameState.position_reprise = null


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
	_couche_hud = couche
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
	var texte := "Clés sur l'autel : " + str(GameState.cles_posees()) + " / 3"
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
