extends CanvasLayer
## Boîte de dialogue globale (autoload « Dialogue »).
##
## Usage :
##   await Dialogue.jouer("id_du_dialogue")        # lit res://dialogues/dialogues.json
##   await Dialogue.dire("Nom", "Une réplique")    # réplique rapide, sans fichier
##
## Les répliques se modifient dans dialogues/dialogues.json, sans toucher au code.
##
## Habillage : la boîte dialogue_box.png (préparée par tools/preparer_dialogue.py dans
## assets/images/ui/dialogue/jeu/), avec le portrait de celui qui parle dans le cadre
## de gauche, son nom sur la plaque et une flèche animée quand la réplique est finie.
## Portrait choisi d'après le nom (Mark, homme mystérieux, gardien, stèle), sinon
## le médaillon du narrateur. On peut forcer un portrait : "portrait": "mark" dans le JSON.

signal dialogue_fini

const FICHIER := "res://dialogues/dialogues.json"
const DOSSIER_UI := "res://assets/images/ui/dialogue/jeu/"
const FLECHE := "res://assets/images/ui/dialogue/dialogue_arrow.png"
const OR := Color("f2c45a")
const CREME := Color("f3efe6")
const SOMBRE := Color("120c08")
## Ancien nom de portrait dans le JSON -> portrait du jeu
const ALIAS := {"informateur": "homme"}

## Vrai pendant qu'un dialogue est affiché : le joueur ne peut pas bouger.
var actif := false

var _donnees: Dictionary = {}
var _lignes: Array = []
var _index := 0
var _effets: Dictionary = {}
var _nom_dialogue := ""
var _panneau: Control          # la boîte entière (image + portrait + textes)
var _label_nom: Label
var _label_texte: Label
var _portrait: TextureRect
var _fleche: TextureRect
var _tween: Tween
var _dispo: Dictionary = {}
var _portraits: Dictionary = {}   # nom -> Texture2D
var _portrait_actuel := ""
var _portrait_json := ""
var _temps := 0.0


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
	_portrait_json = str(effets.get("portrait", ""))
	_portrait_actuel = ""
	_panneau.visible = true
	# la boîte monte du bas de l'écran
	_panneau.modulate.a = 0.0
	_panneau.position.y = _y_boite() + 30
	var t := create_tween().set_parallel()
	t.tween_property(_panneau, "modulate:a", 1.0, 0.18)
	t.tween_property(_panneau, "position:y", _y_boite(), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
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
	_label_nom.text = nom if nom != "" else "…"
	_ajuster_nom()
	_changer_portrait(_choisir_portrait(nom, ligne is Dictionary))
	_fleche.visible = false
	_label_texte.text = texte
	_label_texte.visible_ratio = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_label_texte, "visible_ratio", 1.0, maxf(0.2, texte.length() * 0.02))
	_tween.tween_callback(func(): _fleche.visible = true)


func _process(delta: float) -> void:
	if actif and _fleche.visible:
		# la flèche « suite » se balance doucement
		_temps += delta
		_fleche.position.y = _dispo["fleche"][1] - _fleche.size.y / 2.0 + absf(sin(_temps * 4.0)) * 5.0


## Portrait de celui qui parle : d'après son nom, sinon le portrait indiqué dans le JSON.
func _choisir_portrait(nom: String, replique_isolee: bool) -> String:
	var n := nom.to_lower()
	if n == "mark":
		return "mark"
	if "homme" in n or "informateur" in n:
		return "homme"
	if "gardien" in n:
		return "gardien"
	if "stèle" in n or "stele" in n:
		return "stele"
	if not replique_isolee and _portrait_json != "":
		var p: String = ALIAS.get(_portrait_json, _portrait_json)
		if _portraits.has(p):
			return p
	return "narrateur"


func _changer_portrait(nom: String) -> void:
	if nom == _portrait_actuel:
		return
	_portrait_actuel = nom
	_portrait.texture = _portraits.get(nom)
	# petite apparition quand l'interlocuteur change
	_portrait.modulate.a = 0.0
	_portrait.scale = Vector2(0.9, 0.9)
	var t := create_tween().set_parallel()
	t.tween_property(_portrait, "modulate:a", 1.0, 0.15)
	t.tween_property(_portrait, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Réduit le nom s'il dépasse de la plaque (« L'homme mystérieux »).
func _ajuster_nom() -> void:
	var police := _label_nom.get_theme_font("font")
	var taille := 26
	while taille > 16 and police.get_string_size(_label_nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > _label_nom.size.x - 8:
		taille -= 1
	_label_nom.add_theme_font_size_override("font_size", taille)


func _y_boite() -> float:
	return 720.0 - _dispo["taille"][1] - 6.0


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
	_fleche.visible = false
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
	_dispo = JSON.parse_string(FileAccess.get_file_as_string(DOSSIER_UI + "disposition.json"))
	for nom in _dispo["portraits"]:
		_portraits[nom] = load(DOSSIER_UI + "portrait_%s.png" % nom)
	var taille := Vector2(_dispo["taille"][0], _dispo["taille"][1])

	_panneau = Control.new()
	_panneau.size = taille
	_panneau.position = Vector2((1280.0 - taille.x) / 2.0, _y_boite())
	_panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panneau)

	var fond := TextureRect.new()
	fond.texture = load(DOSSIER_UI + "boite.png")
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panneau.add_child(fond)

	var p: Array = _dispo["portrait"]
	_portrait = TextureRect.new()
	_portrait.position = Vector2(p[0], p[1])
	_portrait.size = Vector2(p[2], p[3])
	_portrait.pivot_offset = _portrait.size / 2.0
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panneau.add_child(_portrait)

	var n: Array = _dispo["nom"]
	_label_nom = Label.new()
	_label_nom.theme_type_variation = &"Titre"
	_label_nom.position = Vector2(n[0], n[1])
	_label_nom.size = Vector2(n[2] - n[0], n[3] - n[1])
	_label_nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_nom.add_theme_color_override("font_color", OR)
	_label_nom.add_theme_color_override("font_outline_color", SOMBRE)
	_label_nom.add_theme_constant_override("outline_size", 6)
	_panneau.add_child(_label_nom)

	var r: Array = _dispo["texte"]
	_label_texte = Label.new()
	_label_texte.position = Vector2(r[0], r[1])
	_label_texte.size = Vector2(r[2] - r[0], r[3] - r[1])
	_label_texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_texte.add_theme_font_size_override("font_size", 28)
	_label_texte.add_theme_color_override("font_color", CREME)
	_label_texte.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_label_texte.add_theme_constant_override("shadow_offset_y", 2)
	_label_texte.add_theme_constant_override("line_spacing", -2)
	_panneau.add_child(_label_texte)

	_fleche = TextureRect.new()
	_fleche.texture = load(FLECHE)
	_fleche.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fleche.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_fleche.size = Vector2(26, 26)
	_fleche.position = Vector2(_dispo["fleche"][0] - 13, _dispo["fleche"][1] - 13)
	_fleche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fleche.visible = false
	_panneau.add_child(_fleche)

	var aide := Label.new()
	aide.text = "E / Espace / Entrée"
	aide.add_theme_font_size_override("font_size", 17)
	aide.add_theme_color_override("font_color", Color(CREME, 0.45))
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	aide.size = Vector2(200, 22)
	aide.position = Vector2(_dispo["fleche"][0] - 222, _dispo["fleche"][1] - 11)
	aide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panneau.add_child(aide)
