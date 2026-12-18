class_name Minijeu
extends Node2D
## Classe de base de tous les minijeux.
##
## Contrat : un minijeu est une scène autonome qui hérite de cette classe et
## appelle terminer(reussi, score) quand la partie est finie.
## Le reste (enregistrement du résultat, écran de fin, retour au lieu) est géré ici.
##
## Pour tester un minijeu seul : ouvrez sa scène et lancez-la avec F6.

signal fini(reussi: bool, score: int)

## Nom utilisé si aucun lieu n'a fixé GameState.minijeu_en_cours (test seul).
@export var nom_minijeu := "minijeu"

var _termine := false


func _enter_tree() -> void:
	# le minijeu a sa propre musique : celle du lieu se met en pause (et reprendra au retour)
	Musique.suspendre()


func terminer(reussi: bool, score: int) -> void:
	# Mark est mort pendant le minijeu : GameState ramène déjà au début de l'aventure.
	if _termine or GameState.fin_de_partie:
		return
	_termine = true
	var nom := GameState.minijeu_en_cours
	if nom == "":
		nom = nom_minijeu
	GameState.enregistrer_minijeu(nom, reussi, score)
	fini.emit(reussi, score)
	_afficher_resultat(reussi, score)
	await get_tree().create_timer(1.6).timeout
	retour()


func retour() -> void:
	GameState.minijeu_en_cours = ""
	if GameState.lieu_retour != "":
		Transition.aller_vers(GameState.lieu_retour)
	else:
		get_tree().reload_current_scene()


func _afficher_resultat(reussi: bool, score: int) -> void:
	var couche := CanvasLayer.new()
	couche.layer = 20
	add_child(couche)
	var fond := ColorRect.new()
	if reussi:
		fond.color = Color(0.13, 0.18, 0.46, 0.88)
	else:
		fond.color = Color(0.45, 0.12, 0.12, 0.88)
	couche.add_child(fond)
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var texte := Label.new()
	if reussi:
		texte.text = "Défi réussi !"
	else:
		texte.text = "Défi raté…"
	texte.text += "\nScore : " + str(score)
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texte.theme_type_variation = &"Titre"
	texte.add_theme_font_size_override("font_size", 56)
	texte.add_theme_color_override("font_color", Color.WHITE)
	couche.add_child(texte)
	texte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
