extends CanvasLayer
## Boîte de dialogue globale (autoload « Dialogue »).
##
## Usage :
##   await Dialogue.jouer("id_du_dialogue")        # lit res://dialogues/dialogues.json
##   await Dialogue.dire("Nom", "Une réplique")    # réplique rapide, sans fichier
##
## Les répliques se modifient dans dialogues/dialogues.json, sans toucher au code.

signal dialogue_fini

const FICHIER := "res://dialogues/dialogues.json"

## Vrai pendant qu'un dialogue est affiché : le joueur ne peut pas bouger.
var actif := false

var _donnees: Dictionary = {}
var _lignes: Array = []
var _index := 0
var _effets: Dictionary = {}
var _nom_dialogue := ""
var _panneau: PanelContainer
var _label_nom: Label
var _label_texte: Label
var _tween: Tween


func _ready() -> void:
	layer = 50
	_charger()
	_construire()
	_panneau.visible = false


func jouer(id: String) -> void:
	if not _donnees.has(id):
		push_warning("Dialogue introuvable : " + id)
		return
	var d: Dictionary = _donnees[id]
	await _jouer_donnees(d.get("nom", ""), d.get("lignes", []), d)


func dire(nom: String, texte: String) -> void:
	await _jouer_donnees(nom, [texte], {})


func _jouer_donnees(nom: String, lignes: Array, effets: Dictionary) -> void:
	if actif or lignes.is_empty():
		return
	actif = true
	_lignes = lignes
	_effets = effets
	_index = 0
	_nom_dialogue = nom
	_label_nom.text = nom
	_label_nom.visible = nom != ""
	_panneau.visible = true
	_afficher_ligne()
	await dialogue_fini


func _afficher_ligne() -> void:
	# Une ligne peut être un simple texte, ou {"nom": ..., "texte": ...}
	# quand un autre personnage prend la parole au milieu du dialogue.
	var ligne = _lignes[_index]
	var texte := str(ligne)
	var nom := _nom_dialogue
	if ligne is Dictionary:
		texte = str(ligne.get("texte", ""))
		nom = str(ligne.get("nom", _nom_dialogue))
	_label_nom.text = nom
	_label_nom.visible = nom != ""
	_label_texte.text = texte
	_label_texte.visible_ratio = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_label_texte, "visible_ratio", 1.0, maxf(0.2, texte.length() * 0.02))


func _input(event: InputEvent) -> void:
	if not actif:
		return
	if event.is_action_pressed("interagir"):
		get_viewport().set_input_as_handled()
		if _label_texte.visible_ratio < 1.0:
			_tween.kill()
			_label_texte.visible_ratio = 1.0
		else:
			_index += 1
			if _index >= _lignes.size():
				_terminer()
			else:
				_afficher_ligne()


func _terminer() -> void:
	_panneau.visible = false
	actif = false
	# Effets facultatifs décrits dans le fichier JSON.
	if _effets.has("pose_drapeau"):
		GameState.poser_drapeau(str(_effets["pose_drapeau"]))
	if _effets.has("donne_objet"):
		GameState.ajouter_objet(str(_effets["donne_objet"]))
	dialogue_fini.emit()


func _charger() -> void:
	if not FileAccess.file_exists(FICHIER):
		push_warning("Fichier de dialogues introuvable : " + FICHIER)
		return
	var fichier := FileAccess.open(FICHIER, FileAccess.READ)
	var resultat = JSON.parse_string(fichier.get_as_text())
	if resultat is Dictionary:
		_donnees = resultat
	else:
		push_error("dialogues.json est invalide : vérifiez les virgules et les guillemets.")


func _construire() -> void:
	_panneau = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("222E76")
	style.set_corner_radius_all(14)
	style.set_content_margin_all(18)
	_panneau.add_theme_stylebox_override("panel", style)
	add_child(_panneau)
	_panneau.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_panneau.offset_left = 40
	_panneau.offset_right = -40
	_panneau.offset_top = -200
	_panneau.offset_bottom = -30
	_panneau.grow_vertical = Control.GROW_DIRECTION_BEGIN

	var boite := VBoxContainer.new()
	boite.add_theme_constant_override("separation", 6)
	_panneau.add_child(boite)

	_label_nom = Label.new()
	_label_nom.theme_type_variation = &"Titre"
	_label_nom.add_theme_font_size_override("font_size", 26)
	_label_nom.add_theme_color_override("font_color", Color("76B729"))
	boite.add_child(_label_nom)

	_label_texte = Label.new()
	_label_texte.add_theme_font_size_override("font_size", 29)
	_label_texte.add_theme_color_override("font_color", Color.WHITE)
	_label_texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_texte.custom_minimum_size = Vector2(1100, 70)
	boite.add_child(_label_texte)

	var aide := Label.new()
	aide.text = "Appuyez sur E, Espace ou Entrée"
	aide.add_theme_font_size_override("font_size", 18)
	aide.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	boite.add_child(aide)
